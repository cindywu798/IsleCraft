import Foundation

public enum LLMAgentError: LocalizedError, Sendable {
    case missingAPIKey
    case invalidURL
    case httpError(statusCode: Int, message: String)
    case invalidResponseFormat(String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "API Key not configured in Keychain."
        case .invalidURL:
            return "Invalid endpoint URL."
        case .httpError(let code, let msg):
            return "HTTP \(code): \(msg)"
        case .invalidResponseFormat(let detail):
            return "Unexpected LLM response: \(detail)"
        }
    }
}

public struct LLMDecisionPayload: Codable, Sendable {
    public let choice: String
    public let tableTalk: String?
    public let reasoning: String?
}

public struct LLMTradePayload: Codable, Sendable {
    public let decision: String // "accept", "decline", "counter"
    public let tableTalk: String?
    public let reasoning: String?
    public let counterOffer: [String: Int]?
    public let counterRequest: [String: Int]?
}

/// Pure URLSession LLM client supporting Gemini, OpenAI, Claude, and Custom OpenAI-compatible APIs (e.g., Ollama).
public enum LLMAgentClient {

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 14
        config.timeoutIntervalForResource = 18
        return URLSession(configuration: config)
    }()

    // MARK: - Live Connection Test

    public static func testConnection(config: LLMAgentConfig, apiKey: String) async throws -> String {
        let systemPrompt = "You are a helpful board-game AI assistant. Respond briefly with valid JSON: {\"status\":\"ok\",\"greeting\":\"short greeting\"}."
        let userPrompt = "Confirm you are ready to play IsleCraft."
        let raw = try await completeJSON(config: config, apiKey: apiKey, systemPrompt: systemPrompt, userPrompt: userPrompt)
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Choose Turn Action

    @MainActor
    public static func chooseAction(
        engine: GameEngine,
        playerId: Int,
        candidates: [CandidateActionOption]
    ) async throws -> AgentDecision {
        let player = engine.players[playerId]
        let config = player.llmConfig
        let apiKey = KeychainStore.load(account: config.keychainAccountID) ?? ""
        if config.provider != .customOpenAI && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw LLMAgentError.missingAPIKey
        }

        let langInstruction = engine.language == .zh
            ? "Reply with tableTalk and reasoning in concise, vivid Simplified Chinese."
            : "Reply with tableTalk and reasoning in concise, vivid English."

        let personaPrompt = config.customPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? player.persona.defaultLLMSystemPrompt
            : config.customPrompt

        let systemPrompt = """
        \(personaPrompt)
        You are playing IsleCraft (a 19-hex island strategy game with Wood, Brick, Wool, Grain, Ore; Outpost=1VP, Citadel=2VP, Longest Route>=5=+2VP, Largest Guard>=3=+2VP; first to \(engine.targetVP) VP wins).
        \(langInstruction)
        You MUST respond ONLY with a single JSON object matching:
        {"choice":"<one exact candidate ID>","tableTalk":"<short fun in-character table remark, max 28 words, or empty string>","reasoning":"<1 sentence tactical rationale>"}
        Never invent an action ID outside the provided list.
        """

        let stateSummary = buildCompactStateSummary(engine: engine, playerId: playerId)
        let candidateLines = candidates.map { "- \($0.id): \($0.summary)" }.joined(separator: "\n")
        let userPrompt = """
        \(stateSummary)

        Choose ONE legal action ID from the list below:
        \(candidateLines)
        """

        let rawText = try await completeJSON(
            config: config,
            apiKey: apiKey,
            systemPrompt: systemPrompt,
            userPrompt: userPrompt
        )

        let payload: LLMDecisionPayload = try decodeJSON(from: rawText)
        let normalizedChoice = payload.choice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let matched = candidates.first(where: { $0.id.caseInsensitiveCompare(normalizedChoice) == .orderedSame }) else {
            throw LLMAgentError.invalidResponseFormat("Unknown choice ID '\(normalizedChoice)'")
        }

        return AgentDecision(
            action: matched.action,
            dialogue: payload.tableTalk ?? "",
            reasoning: payload.reasoning ?? matched.summary,
            usedLLM: true
        )
    }

    // MARK: - Evaluate Trade Offer with Natural-Language Diplomacy

    @MainActor
    public static func evaluateTradeOffer(
        engine: GameEngine,
        responderId: Int,
        offer: TradeOffer
    ) async throws -> AgentTradeReply {
        let responder = engine.players[responderId]
        if !offer.requesting.isEmpty && !responder.canAfford(offer.requesting) {
            return LocalStrategyAgent.evaluateTradeOffer(engine: engine, responderId: responderId, offer: offer)
        }

        let config = responder.llmConfig
        let apiKey = KeychainStore.load(account: config.keychainAccountID) ?? ""
        if config.provider != .customOpenAI && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw LLMAgentError.missingAPIKey
        }

        let langInstruction = engine.language == .zh
            ? "Reply with tableTalk and reasoning in natural, in-character Simplified Chinese."
            : "Reply with tableTalk and reasoning in natural, in-character English."

        let personaPrompt = config.customPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? responder.persona.defaultLLMSystemPrompt
            : config.customPrompt

        let openInstruction: String
        switch offer.mode {
        case .fixed:
            openInstruction = "Should you accept, decline, or counter?"
        case .openRequest:
            openInstruction = "THIS IS AN OPEN-ENDED REQUEST: the proposer left what they will give UNSPECIFIED and wants YOU to name your price! Use decision \"counter\" with counterOffer (containing what they requested that you own) and counterRequest (what you want in return), or \"decline\"."
        case .openOffer:
            openInstruction = "THIS IS AN OPEN-ENDED OFFER: the proposer left what they want UNSPECIFIED and invites YOU to make a bid! Use decision \"counter\" with counterOffer (what YOU will give from your hand) and counterRequest (what they offered), or \"decline\"."
        }

        let systemPrompt = """
        \(personaPrompt)
        You are negotiating a resource trade in IsleCraft.
        \(langInstruction)
        Respond ONLY with valid JSON:
        {"decision":"accept"|"decline"|"counter","tableTalk":"<in-character reply to proposer>","reasoning":"<1 sentence why>","counterOffer":{"wood":0,"brick":0,"wool":0,"grain":0,"ore":0},"counterRequest":{"wood":0,"brick":0,"wool":0,"grain":0,"ore":0}}
        Only include non-empty counterOffer (what YOU give) and counterRequest (what YOU want) when decision is "counter".
        """

        let proposer = engine.players[offer.fromPlayerId]
        let stateSummary = buildCompactStateSummary(engine: engine, playerId: responderId)
        let offerText = offer.offering.isEmpty ? "(UNSPECIFIED — name your price!)" : engine.formatResourceBundle(offer.offering)
        let reqText = offer.requesting.isEmpty ? "(UNSPECIFIED — make your bid!)" : engine.formatResourceBundle(offer.requesting)
        let userPrompt = """
        \(stateSummary)

        Incoming Trade Inquiry from \(proposer.name) (\(engine.visibleVP(for: proposer.id)) visible VP, \(proposer.totalResourceCount) cards in hand):
        - They OFFER to give you: \(offerText)
        - They REQUEST from you: \(reqText)
        - Their message to you: "\(offer.message.isEmpty ? "(no note)" : offer.message)"

        \(openInstruction)
        """

        let rawText = try await completeJSON(
            config: config,
            apiKey: apiKey,
            systemPrompt: systemPrompt,
            userPrompt: userPrompt
        )
        let payload: LLMTradePayload = try decodeJSON(from: rawText)
        let normalized = payload.decision.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let finalDecision: AgentResponseDecision
        if normalized == "accept" && offer.mode == .fixed {
            finalDecision = .accept
        } else if normalized == "counter",
                  let cOff = parseResourceDict(payload.counterOffer),
                  let cReq = parseResourceDict(payload.counterRequest),
                  !cOff.isEmpty, !cReq.isEmpty,
                  responder.canAfford(cOff) {
            finalDecision = .counter(offering: cOff, requesting: cReq)
        } else {
            finalDecision = .decline
        }

        return AgentTradeReply(
            responderId: responderId,
            decision: finalDecision,
            dialogue: payload.tableTalk ?? "",
            reasoning: payload.reasoning ?? "LLM trade evaluation",
            usedLLM: true
        )
    }

    // MARK: - Provider Transport

    private static func completeJSON(
        config: LLMAgentConfig,
        apiKey: String,
        systemPrompt: String,
        userPrompt: String
    ) async throws -> String {
        let base = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let model = config.modelName.trimmingCharacters(in: .whitespacesAndNewlines)

        switch config.provider {
        case .gemini:
            guard var comps = URLComponents(string: "\(base)/models/\(model):generateContent") else {
                throw LLMAgentError.invalidURL
            }
            comps.queryItems = [URLQueryItem(name: "key", value: apiKey)]
            guard let url = comps.url else { throw LLMAgentError.invalidURL }

            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body: [String: Any] = [
                "systemInstruction": ["parts": [["text": systemPrompt]]],
                "contents": [["role": "user", "parts": [["text": userPrompt]]]],
                "generationConfig": [
                    "temperature": config.temperature,
                    "responseMimeType": "application/json"
                ]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, resp) = try await session.data(for: req)
            try validateHTTP(resp: resp, data: data)

            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let cands = root["candidates"] as? [[String: Any]],
                  let content = cands.first?["content"] as? [String: Any],
                  let parts = content["parts"] as? [[String: Any]],
                  let text = parts.first?["text"] as? String else {
                throw LLMAgentError.invalidResponseFormat("Missing Gemini candidate text")
            }
            return text

        case .openai, .customOpenAI:
            let endpoint = base.hasSuffix("/chat/completions") ? base : "\(base)/chat/completions"
            guard let url = URL(string: endpoint) else { throw LLMAgentError.invalidURL }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedKey.isEmpty {
                req.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
            }
            var body: [String: Any] = [
                "model": model,
                "temperature": config.temperature,
                "messages": [
                    ["role": "system", "content": systemPrompt],
                    ["role": "user", "content": userPrompt]
                ]
            ]
            if config.provider == .openai {
                body["response_format"] = ["type": "json_object"]
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, resp) = try await session.data(for: req)
            try validateHTTP(resp: resp, data: data)

            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = root["choices"] as? [[String: Any]],
                  let msg = choices.first?["message"] as? [String: Any],
                  let text = msg["content"] as? String else {
                throw LLMAgentError.invalidResponseFormat("Missing OpenAI choice content")
            }
            return text

        case .claude:
            let endpoint = base.hasSuffix("/messages") ? base : "\(base)/messages"
            guard let url = URL(string: endpoint) else { throw LLMAgentError.invalidURL }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let body: [String: Any] = [
                "model": model,
                "max_tokens": 360,
                "temperature": config.temperature,
                "system": systemPrompt,
                "messages": [
                    ["role": "user", "content": userPrompt]
                ]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, resp) = try await session.data(for: req)
            try validateHTTP(resp: resp, data: data)

            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let content = root["content"] as? [[String: Any]],
                  let text = content.first?["text"] as? String else {
                throw LLMAgentError.invalidResponseFormat("Missing Claude content text")
            }
            return text
        }
    }

    private static func validateHTTP(resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            let bodySnippet = String(data: data.prefix(240), encoding: .utf8) ?? ""
            throw LLMAgentError.httpError(statusCode: http.statusCode, message: bodySnippet)
        }
    }

    private static func decodeJSON<T: Decodable>(from rawText: String) throws -> T {
        let cleaned = extractJSONObject(from: rawText)
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMAgentError.invalidResponseFormat("Non-UTF8 output")
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw LLMAgentError.invalidResponseFormat(error.localizedDescription)
        }
    }

    private static func extractJSONObject(from raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}") {
            return String(trimmed[start...end])
        }
        return trimmed
    }

    private static func parseResourceDict(_ raw: [String: Int]?) -> [ResourceType: Int]? {
        guard let raw else { return nil }
        var out: [ResourceType: Int] = [:]
        for (k, v) in raw where v > 0 {
            if let r = ResourceType(rawValue: k.lowercased()) {
                out[r] = v
            }
        }
        return out
    }

    @MainActor
    private static func buildCompactStateSummary(engine: GameEngine, playerId: Int) -> String {
        let me = engine.players[playerId]
        let myHand = ResourceType.allCases.map { "\($0.rawValue):\(me.count(of: $0))" }.joined(separator: ", ")
        let myHarbors = engine.playerHarbors(for: playerId).map { $0.label(.en) }.joined(separator: ", ")
        let scoreboard = engine.players.map { p in
            let lr = engine.longestRoadHolderId == p.id ? " [LongestRoute]" : ""
            let la = engine.largestArmyHolderId == p.id ? " [LargestGuard]" : ""
            return "\(p.name)(\(p.id == playerId ? "YOU" : p.controller.badgeText)): \(engine.visibleVP(for: p.id))VP, \(p.totalResourceCount) cards, \(p.settlementsBuilt) outposts, \(p.citiesBuilt) citadels, roadLen=\(p.longestRoadLength), guards=\(p.knightsPlayed)\(lr)\(la)"
        }.joined(separator: "\n")

        let recentEvents = engine.feed.prefix(5).map { "[\($0.speakerName)] \($0.message)" }.joined(separator: "\n")

        return """
        Turn \(engine.turnNumber) | Target VP: \(engine.targetVP) | Dev deck left: \(engine.devDeck.count)
        Your Hand: {\(myHand)} | Your hidden VP cards: \(me.hiddenVPCardsCount) | Your Harbors: \(myHarbors.isEmpty ? "None" : myHarbors)
        Scoreboard:
        \(scoreboard)
        Recent table events:
        \(recentEvents)
        """
    }
}
