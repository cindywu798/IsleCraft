import Foundation

// MARK: - Unified Legal Action Representation (Shared by Local AI & LLM Agents)

public enum AgentAction: Equatable, Sendable {
    case placeSetupSettlement(vertexId: Int)
    case placeSetupRoad(edgeId: Int)
    case rollDice
    case discard(cards: [ResourceType: Int])
    case moveRobber(hexId: Int)
    case stealFrom(victimId: Int)
    case buildCity(vertexId: Int)
    case buildSettlement(vertexId: Int)
    case buildRoad(edgeId: Int, free: Bool)
    case buyDevCard
    case playKnight
    case playRoadBuilding
    case playYearOfPlenty(first: ResourceType, second: ResourceType)
    case playMonopoly(resource: ResourceType)
    case bankTrade(give: ResourceType, receive: ResourceType)
    case proposeTrade(targetPlayerId: Int?, offering: [ResourceType: Int], requesting: [ResourceType: Int], message: String)
    case endTurn
}

public struct AgentDecision: Sendable {
    public let action: AgentAction
    public let dialogue: String
    public let reasoning: String
    public let usedLLM: Bool

    public init(action: AgentAction, dialogue: String = "", reasoning: String = "", usedLLM: Bool = false) {
        self.action = action
        self.dialogue = dialogue
        self.reasoning = reasoning
        self.usedLLM = usedLLM
    }
}

public struct CandidateActionOption: Sendable {
    public let id: String
    public let action: AgentAction
    public let summary: String
    public let heuristicScore: Double
}

// MARK: - Local Multi-Persona Strategy Engine

@MainActor
public enum LocalStrategyAgent {

    // MARK: - Main Decision Entry

    public static func decideNextAction(
        engine: GameEngine,
        playerId: Int,
        allowPlayerTradeProposal: Bool
    ) -> AgentDecision {
        let player = engine.players[playerId]
        let lang = engine.language

        switch engine.phase {
        case .setupSettlement(let round):
            let candidates = rankedSetupSettlements(engine: engine, playerId: playerId, round: round)
            let pick = pickWithDifficulty(candidates, difficulty: player.difficulty)
            let vid = pick.0
            let pips = engine.board.totalPips(at: vid)
            let resources = engine.board.resourcesAdjacent(to: vid).map(\.emoji).joined()
            let reasoning = lang.t(
                "顶点 #\(vid) 产出点数 \(pips)（\(resources)），符合\(player.persona.defaultName(lang))的开局策略。",
                "Vertex #\(vid) yields \(pips) pips (\(resources)), fitting \(player.persona.defaultName(lang))'s opening plan."
            )
            let talk = round == 1
                ? setupDialogue(persona: player.persona, resources: resources, lang: lang)
                : ""
            return AgentDecision(action: .placeSetupSettlement(vertexId: vid), dialogue: talk, reasoning: reasoning)

        case .setupRoad(_, let anchorVertexId):
            let candidates = rankedSetupRoads(engine: engine, playerId: playerId, anchorVertexId: anchorVertexId)
            let eid = pickWithDifficulty(candidates, difficulty: player.difficulty).0
            let reasoning = lang.t(
                "选择道路边 #\(eid) 朝向高价值扩张顶点延伸。",
                "Pointing starting road #\(eid) toward the highest-value expansion site."
            )
            return AgentDecision(action: .placeSetupRoad(edgeId: eid), reasoning: reasoning)

        case .preRoll:
            // Consider playing a Knight before rolling if the robber sits on one of our productive hexes
            if let knightCard = player.playableDevCards(currentTurn: engine.turnNumber).first(where: { $0.type == .knight }),
               engine.canPlayDevCard(knightCard, by: playerId),
               shouldPlayKnightPreRoll(engine: engine, playerId: playerId) {
                let talk = lang.t("海盗挡了我的财路，卫兵出动！", "The Bandit is blocking my harvest — Guards, move out!")
                let reasoning = lang.t("海盗当前封锁己方高产地形，先用卫兵驱离再掷骰。", "Bandit blocks a high-yield friendly hex; clearing it before rolling.")
                return AgentDecision(action: .playKnight, dialogue: talk, reasoning: reasoning)
            }
            return AgentDecision(action: .rollDice, reasoning: lang.t("进入回合掷骰。", "Rolling dice to start the turn."))

        case .discarding:
            let discardBundle = chooseDiscardCards(engine: engine, playerId: playerId)
            let reasoning = lang.t("保留最接近升级城堡或建据点的核心资源，弃去冗余手牌。", "Kept cards closest to next build target and shed surplus.")
            return AgentDecision(action: .discard(cards: discardBundle), reasoning: reasoning)

        case .movingRobber:
            let ranked = rankedRobberHexes(engine: engine, playerId: playerId)
            let chosenHex = pickWithDifficulty(ranked, difficulty: player.difficulty).0
            let hex = engine.board.hexes[chosenHex]
            let talk = robberDialogue(persona: player.persona, terrain: hex.terrain.name(lang), lang: lang)
            let reasoning = lang.t(
                "封锁 \(hex.terrain.name(lang))（点数 \(hex.numberToken ?? 0)）以最大程度延缓领先对手产出。",
                "Blocking \(hex.terrain.name(lang)) (token \(hex.numberToken ?? 0)) to slow down the leading rival."
            )
            return AgentDecision(action: .moveRobber(hexId: chosenHex), dialogue: talk, reasoning: reasoning)

        case .choosingRobberVictim(let candidates):
            let victim = candidates.max { a, b in
                let sa = engine.visibleVP(for: a) * 10 + engine.players[a].totalResourceCount
                let sb = engine.visibleVP(for: b) * 10 + engine.players[b].totalResourceCount
                return sa < sb
            } ?? candidates[0]
            return AgentDecision(
                action: .stealFrom(victimId: victim),
                reasoning: lang.t("优先抽取分数更高的对手 \(engine.players[victim].name)。", "Targeting higher-scoring rival \(engine.players[victim].name).")
            )

        case .roadBuildingFree:
            let ranked = rankedRoadEdges(engine: engine, playerId: playerId)
            if let best = ranked.first {
                return AgentDecision(
                    action: .buildRoad(edgeId: best.0, free: true),
                    reasoning: lang.t("利用拓路令延伸关键商道 #\(best.0)。", "Extending strategic route via free edge #\(best.0).")
                )
            }
            return AgentDecision(action: .endTurn)

        case .mainActions:
            let options = buildMainActionCandidates(
                engine: engine,
                playerId: playerId,
                allowPlayerTradeProposal: allowPlayerTradeProposal
            )
            let sorted = options.sorted { $0.heuristicScore > $1.heuristicScore }
            guard let top = sorted.first else {
                return AgentDecision(action: .endTurn)
            }

            // Pick among top candidates depending on difficulty
            let chosen: CandidateActionOption
            if player.difficulty == .casual && sorted.count > 1 && sorted[1].heuristicScore > 0 && Int.random(in: 0..<4) == 0 {
                chosen = sorted[1]
            } else {
                chosen = top
            }

            let talk = mainActionDialogue(action: chosen.action, persona: player.persona, lang: lang)
            return AgentDecision(
                action: chosen.action,
                dialogue: talk,
                reasoning: chosen.summary
            )

        case .gameOver:
            return AgentDecision(action: .endTurn)
        }
    }

    // MARK: - Candidate Builder (Also Used by LLM Agents!)

    public static func buildCandidatesForLLM(
        engine: GameEngine,
        playerId: Int,
        allowPlayerTradeProposal: Bool
    ) -> [CandidateActionOption] {
        let lang = engine.language
        switch engine.phase {
        case .setupSettlement(let round):
            let ranked = rankedSetupSettlements(engine: engine, playerId: playerId, round: round)
            return ranked.prefix(8).enumerated().map { idx, item in
                let v = engine.board.vertices[item.0]
                let hexDesc = v.adjacentHexIds.map { hid in
                    let h = engine.board.hexes[hid]
                    return "\(h.terrain.name(lang))(\(h.numberToken.map(String.init) ?? "-"))"
                }.joined(separator: "+")
                let portDesc = v.harbor.map { " [\($0.label(lang))]" } ?? ""
                return CandidateActionOption(
                    id: "S\(idx)",
                    action: .placeSetupSettlement(vertexId: item.0),
                    summary: "Place starting outpost at vertex #\(item.0): \(hexDesc)\(portDesc) (total pips: \(engine.board.totalPips(at: item.0)))",
                    heuristicScore: item.1
                )
            }

        case .setupRoad(_, let anchorVertexId):
            let ranked = rankedSetupRoads(engine: engine, playerId: playerId, anchorVertexId: anchorVertexId)
            return ranked.enumerated().map { idx, item in
                CandidateActionOption(
                    id: "R\(idx)",
                    action: .placeSetupRoad(edgeId: item.0),
                    summary: "Place starting road on edge #\(item.0) (expansion value \(String(format: "%.1f", item.1)))",
                    heuristicScore: item.1
                )
            }

        case .movingRobber:
            let ranked = rankedRobberHexes(engine: engine, playerId: playerId)
            return ranked.prefix(8).enumerated().map { idx, item in
                let h = engine.board.hexes[item.0]
                let victims = engine.robberVictims(on: item.0, excluding: playerId).map { engine.players[$0].name }
                let vicStr = victims.isEmpty ? "no victims" : "rivals: \(victims.joined(separator: ", "))"
                return CandidateActionOption(
                    id: "B\(idx)",
                    action: .moveRobber(hexId: item.0),
                    summary: "Move Bandit to hex #\(item.0) \(h.terrain.name(lang)) (token \(h.numberToken ?? 0), \(vicStr))",
                    heuristicScore: item.1
                )
            }

        case .choosingRobberVictim(let candidates):
            return candidates.enumerated().map { idx, vid in
                let p = engine.players[vid]
                return CandidateActionOption(
                    id: "V\(idx)",
                    action: .stealFrom(victimId: vid),
                    summary: "Steal 1 card from \(p.name) (\(engine.visibleVP(for: vid)) VP, \(p.totalResourceCount) cards)",
                    heuristicScore: Double(engine.visibleVP(for: vid) * 10 + p.totalResourceCount)
                )
            }

        case .roadBuildingFree:
            let ranked = rankedRoadEdges(engine: engine, playerId: playerId)
            return ranked.prefix(6).enumerated().map { idx, item in
                CandidateActionOption(
                    id: "F\(idx)",
                    action: .buildRoad(edgeId: item.0, free: true),
                    summary: "Build free road on edge #\(item.0) (score \(String(format: "%.1f", item.1)))",
                    heuristicScore: item.1
                )
            }

        case .mainActions:
            return buildMainActionCandidates(
                engine: engine,
                playerId: playerId,
                allowPlayerTradeProposal: allowPlayerTradeProposal
            )

        default:
            return []
        }
    }

    private static func buildMainActionCandidates(
        engine: GameEngine,
        playerId: Int,
        allowPlayerTradeProposal: Bool
    ) -> [CandidateActionOption] {
        let player = engine.players[playerId]
        let lang = engine.language
        let weights = personaWeights(for: player.persona)
        var options: [CandidateActionOption] = []
        var counter = 0
        func nextId(_ prefix: String) -> String {
            defer { counter += 1 }
            return "\(prefix)\(counter)"
        }

        // 1. Upgrade Settlement -> City
        if player.canAfford(BuildCost.city) {
            let cityVerts = engine.legalCityVertices(for: playerId)
            let ranked = cityVerts.map { vid -> (Int, Double) in
                let pips = Double(engine.board.totalPips(at: vid))
                let score = 90.0 * weights.city + pips * 3.5
                return (vid, score)
            }.sorted { $0.1 > $1.1 }

            for (vid, score) in ranked.prefix(3) {
                options.append(CandidateActionOption(
                    id: nextId("C"),
                    action: .buildCity(vertexId: vid),
                    summary: lang.t("将顶点 #\(vid) 升级为城堡（产出翻倍，+1 分）", "Upgrade outpost #\(vid) to Citadel (2x yield, +1 VP)"),
                    heuristicScore: score
                ))
            }
        }

        // 2. Build Settlement
        if player.canAfford(BuildCost.settlement) {
            let settVerts = engine.legalSettlementVertices(for: playerId)
            let ranked = settVerts.map { vid -> (Int, Double) in
                let base = scoreVertex(engine: engine, vertexId: vid, playerId: playerId, round: 2)
                return (vid, 82.0 * weights.settlement + base * 2.2)
            }.sorted { $0.1 > $1.1 }

            for (vid, score) in ranked.prefix(3) {
                options.append(CandidateActionOption(
                    id: nextId("O"),
                    action: .buildSettlement(vertexId: vid),
                    summary: lang.t("在顶点 #\(vid) 建造新据点（+1 分）", "Build new Outpost at vertex #\(vid) (+1 VP)"),
                    heuristicScore: score
                ))
            }
        }

        // 3. Play Progress Cards
        if !engine.devCardPlayedThisTurn {
            let playable = player.playableDevCards(currentTurn: engine.turnNumber)
            if playable.contains(where: { $0.type == .roadBuilding }), !engine.legalRoadEdges(for: playerId).isEmpty {
                options.append(CandidateActionOption(
                    id: nextId("D"),
                    action: .playRoadBuilding,
                    summary: lang.t("打出【拓路令】免费修 2 条道路", "Play [Road Charter] for 2 free roads"),
                    heuristicScore: 68.0 * weights.road
                ))
            }
            if playable.contains(where: { $0.type == .yearOfPlenty }) {
                let (r1, r2) = bestTwoNeededResources(engine: engine, playerId: playerId)
                options.append(CandidateActionOption(
                    id: nextId("D"),
                    action: .playYearOfPlenty(first: r1, second: r2),
                    summary: lang.t("打出【丰年恩赐】领取 \(r1.emoji) 与 \(r2.emoji)", "Play [Harvest Bounty] for \(r1.emoji) & \(r2.emoji)"),
                    heuristicScore: 65.0
                ))
            }
            if playable.contains(where: { $0.type == .monopoly }) {
                if let (bestRes, totalCount) = bestMonopolyTarget(engine: engine, playerId: playerId), totalCount >= 2 {
                    options.append(CandidateActionOption(
                        id: nextId("D"),
                        action: .playMonopoly(resource: bestRes),
                        summary: lang.t("打出【商贸独占】征收全岛 \(bestRes.name(lang))（预计 +\(totalCount) 张）", "Play [Trade Decree] on \(bestRes.name(lang)) (est. +\(totalCount))"),
                        heuristicScore: 62.0 + Double(totalCount) * 8.0
                    ))
                }
            }
            if playable.contains(where: { $0.type == .knight }) {
                let chasingArmy = player.knightsPlayed >= 2 && engine.largestArmyHolderId != playerId
                let score = (chasingArmy ? 66.0 : 42.0) * weights.devCard
                options.append(CandidateActionOption(
                    id: nextId("D"),
                    action: .playKnight,
                    summary: lang.t("打出【巡岛卫兵】调动海盗并争抢最大卫队", "Play [Island Guard] to move Bandit & chase Largest Guard"),
                    heuristicScore: score
                ))
            }
        }

        // 4. Build Road
        if player.canAfford(BuildCost.road) {
            let rankedRoads = rankedRoadEdges(engine: engine, playerId: playerId)
            let canSettleSoon = engine.legalSettlementVertices(for: playerId).isEmpty
            let chasingLongestRoad = player.longestRoadLength >= 3 && engine.longestRoadHolderId != playerId
            let roadBonus: Double = (canSettleSoon ? 22.0 : 0.0) + (chasingLongestRoad ? 24.0 : 0.0)

            for (eid, edgeVal) in rankedRoads.prefix(3) {
                let score = (36.0 + roadBonus + edgeVal) * weights.road
                options.append(CandidateActionOption(
                    id: nextId("R"),
                    action: .buildRoad(edgeId: eid, free: false),
                    summary: lang.t("在道路边 #\(eid) 修建道路", "Build Road on edge #\(eid)"),
                    heuristicScore: score
                ))
            }
        }

        // 5. Buy Progress Card
        if !engine.devDeck.isEmpty && player.canAfford(BuildCost.devCard) {
            let score = 50.0 * weights.devCard
            options.append(CandidateActionOption(
                id: nextId("P"),
                action: .buyDevCard,
                summary: lang.t("购买 1 张进步卡（争夺卫队或隐藏胜利点）", "Buy 1 Progress Card (Guard / VP / Utility)"),
                heuristicScore: score
            ))
        }

        // 6. Smart Maritime / Bank Trade (only when it unlocks a build OR avoids >7 card robber risk)
        if let bankTrade = bestBankTrade(engine: engine, playerId: playerId) {
            let rate = engine.bestBankTradeRate(for: playerId, giving: bankTrade.give)
            options.append(CandidateActionOption(
                id: nextId("B"),
                action: .bankTrade(give: bankTrade.give, receive: bankTrade.receive),
                summary: lang.t(
                    "港口兑换：\(rate)\(bankTrade.give.emoji) → 1\(bankTrade.receive.emoji)（\(bankTrade.reason)）",
                    "Harbor trade: \(rate)\(bankTrade.give.emoji) → 1\(bankTrade.receive.emoji) (\(bankTrade.reason))"
                ),
                heuristicScore: bankTrade.score * weights.trade
            ))
        }

        // 7. Propose Player/Agent Trade (max once per turn)
        if allowPlayerTradeProposal, let proposal = craftTradeProposal(engine: engine, playerId: playerId) {
            options.append(CandidateActionOption(
                id: nextId("T"),
                action: .proposeTrade(
                    targetPlayerId: proposal.targetPlayerId,
                    offering: proposal.offering,
                    requesting: proposal.requesting,
                    message: proposal.message
                ),
                summary: lang.t(
                    "发起交易谈判：出 \(engine.formatResourceBundle(proposal.offering)) 换 \(engine.formatResourceBundle(proposal.requesting))",
                    "Propose trade: offer \(engine.formatResourceBundle(proposal.offering)) for \(engine.formatResourceBundle(proposal.requesting))"
                ),
                heuristicScore: proposal.score * weights.trade
            ))
        }

        // 8. End Turn (baseline score 10)
        options.append(CandidateActionOption(
            id: "END",
            action: .endTurn,
            summary: lang.t("结束本回合，保留当前手牌。", "End turn and keep current hand."),
            heuristicScore: 10.0
        ))

        return options
    }

    // MARK: - Trade Evaluation (Responding to Human or Other AI Agents)

    public static func evaluateTradeOffer(
        engine: GameEngine,
        responderId: Int,
        offer: TradeOffer
    ) -> AgentTradeReply {
        let responder = engine.players[responderId]
        let proposer = engine.players[offer.fromPlayerId]
        let lang = engine.language
        let needs = resourceNeedWeights(engine: engine, playerId: responderId)
        let proposerVP = engine.visibleVP(for: proposer.id)
        let leaderPenalty: Double = proposerVP >= engine.targetVP - 2 ? 1.45 : (proposerVP >= engine.targetVP - 3 ? 0.55 : 0.0)

        // Open-Ended Case A: Proposer specifies only what they WANT; AI proposes what it wants in exchange!
        if offer.mode == .openRequest {
            guard responder.canAfford(offer.requesting) else {
                return AgentTradeReply(
                    responderId: responderId,
                    decision: .decline,
                    dialogue: lang.t("我手头正好没有你要的这批货，爱莫能助。", "I don't have what you're looking for right now."),
                    reasoning: lang.t("库存不足，无法提供对方求购的资源。", "Insufficient stock for open request."),
                    usedLLM: false
                )
            }
            let reqTotal = offer.requesting.values.reduce(0, +)
            let giveValue = offer.requesting.reduce(0.0) { $0 + Double($1.value) * (needs[$1.key] ?? 1.0) }
            // Hardliners or leader-caution ask for +1 extra card; diplomats offer fair 1:1!
            let askExtra = (leaderPenalty >= 0.55 || responder.persona == .islandCorsair || giveValue >= Double(reqTotal) * 1.45) ? 1 : 0
            let askCount = max(1, reqTotal + (responder.persona == .harborDiplomat ? 0 : askExtra))

            // Pick resources this AI needs most (excluding what it's giving away), preferring affordable cards if available
            let candidateRes = ResourceType.allCases
                .filter { (offer.requesting[$0] ?? 0) == 0 }
                .sorted { (needs[$0] ?? 0) > (needs[$1] ?? 0) }

            var askedBundle: [ResourceType: Int] = [:]
            var remaining = askCount
            // First pick needed resources the proposer holds (so bids are realistic & immediately playable)
            for res in candidateRes where remaining > 0 {
                let proposerHas = proposer.count(of: res)
                if proposerHas > 0 {
                    let take = min(remaining, proposerHas)
                    askedBundle[res, default: 0] += take
                    remaining -= take
                }
            }
            // If proposer has fewer cards than asked, still express what the AI genuinely wants
            if remaining > 0, let topNeed = candidateRes.first {
                askedBundle[topNeed, default: 0] += remaining
            }

            let giveStr = engine.formatResourceBundle(offer.requesting)
            let askStr = engine.formatResourceBundle(askedBundle)
            let talk: String
            switch responder.persona {
            case .harborDiplomat:
                talk = lang.t("我有 \(giveStr)！你给我 \(askStr) 就成交，很公道吧？", "I have \(giveStr)! Give me \(askStr) and it's a deal!")
            case .roadBaron:
                talk = lang.t("想要 \(giveStr)？拿 \(askStr) 来换，助我早日修成最长商道！", "Want \(giveStr)? Trade me \(askStr) to fuel my road empire!")
            case .islandCorsair:
                talk = lang.t("哼，我这儿确实有 \(giveStr)，开价 \(askStr)，接不接？", "Heh, I've got \(giveStr) — my price is \(askStr). Take it or leave it!")
            default:
                talk = lang.t("我可以出 \(giveStr)，换你的 \(askStr)，意下如何？", "I can offer \(giveStr) in exchange for your \(askStr) — deal?")
            }
            return AgentTradeReply(
                responderId: responderId,
                decision: .counter(offering: offer.requesting, requesting: askedBundle),
                dialogue: talk,
                reasoning: lang.t(
                    "响应开放求购：评估出货价值 \(String(format: "%.1f", giveValue))，主动报出急需资源 \(askStr)。",
                    "Open-request bid: valued outgoing at \(String(format: "%.1f", giveValue)), bidding for needed \(askStr)."
                ),
                usedLLM: false
            )
        }

        // Open-Ended Case B: Proposer specifies only what they OFFER; AI proposes what it will give in return!
        if offer.mode == .openOffer {
            let offTotal = offer.offering.values.reduce(0, +)
            let gainValue = offer.offering.reduce(0.0) { $0 + Double($1.value) * (needs[$1.key] ?? 1.0) }
            // Check what spare/lower-need cards responder has to pay
            let payCandidates = ResourceType.allCases
                .filter { (offer.offering[$0] ?? 0) == 0 && responder.count(of: $0) > 0 }
                .sorted { (needs[$0] ?? 0) < (needs[$1] ?? 0) } // lowest need first

            let payCount = max(1, min(offTotal, responder.persona == .harborDiplomat ? offTotal : max(1, offTotal - (leaderPenalty > 0.5 ? 1 : 0))))
            var bidGiving: [ResourceType: Int] = [:]
            var rem = payCount
            for res in payCandidates where rem > 0 {
                let avail = responder.count(of: res)
                let give = min(rem, avail)
                bidGiving[res, default: 0] += give
                rem -= give
            }

            guard !bidGiving.isEmpty, gainValue >= 0.85 else {
                return AgentTradeReply(
                    responderId: responderId,
                    decision: .decline,
                    dialogue: lang.t("这批物资我现在不太缺（或没闲货可换），先观望一下。", "I don't really need those right now or have spare cards to bid."),
                    reasoning: lang.t("对对方出售资源需求较低或无多余手牌出价。", "Low demand for offered resources or no spare cards."),
                    usedLLM: false
                )
            }

            let giveStr = engine.formatResourceBundle(bidGiving)
            let wantStr = engine.formatResourceBundle(offer.offering)
            let talk = lang.t(
                "我正好收 \(wantStr)！我出 \(giveStr) 跟你换，成交吗？",
                "I'll take your \(wantStr)! I bid \(giveStr) in return — deal?"
            )
            return AgentTradeReply(
                responderId: responderId,
                decision: .counter(offering: bidGiving, requesting: offer.offering),
                dialogue: talk,
                reasoning: lang.t(
                    "响应开放出售：评估收货价值 \(String(format: "%.1f", gainValue))，用冗余资源 \(giveStr) 出价。",
                    "Open-offer bid: valued incoming at \(String(format: "%.1f", gainValue)), bidding surplus \(giveStr)."
                ),
                usedLLM: false
            )
        }

        // Fixed Trade: Cannot afford what proposer is requesting
        guard responder.canAfford(offer.requesting) else {
            return AgentTradeReply(
                responderId: responderId,
                decision: .decline,
                dialogue: lang.t("我手头正好缺这批货，下次再谈吧。", "I don't have those resources on hand right now."),
                reasoning: lang.t("手牌不足，无法满足对方请求的资源。", "Insufficient resources to fulfill request."),
                usedLLM: false
            )
        }

        let gainValue = offer.offering.reduce(0.0) { $0 + Double($1.value) * (needs[$1.key] ?? 1.0) }
        let giveValue = offer.requesting.reduce(0.0) { $0 + Double($1.value) * (needs[$1.key] ?? 1.0) }

        let generosity: Double
        switch responder.persona {
        case .harborDiplomat: generosity = 0.45
        case .expansionist: generosity = 0.25
        case .roadBaron: generosity = 0.05
        case .citadelScholar: generosity = 0.0
        case .cardShark: generosity = -0.15
        case .islandCorsair: generosity = -0.35
        }

        let netScore = gainValue - giveValue + generosity - leaderPenalty

        if netScore >= 0.0 {
            let talk: String
            switch responder.persona {
            case .harborDiplomat:
                talk = lang.t("这笔买卖很公道，成交！愿海风护佑双方。", "A fair bargain indeed — deal! Fair winds to us both.")
            case .roadBaron:
                talk = lang.t("爽快！这批物资正好帮我扩建商道，成交！", "Splendid! That speeds up my road network — deal!")
            case .islandCorsair:
                talk = lang.t("嘿，算你开价够诚意，我就收下了。", "Heh, fair enough price. You've got yourself a deal.")
            default:
                talk = lang.t("正合我意，同意这笔交易！", "That works nicely for my plans — accepted!")
            }
            return AgentTradeReply(
                responderId: responderId,
                decision: .accept,
                dialogue: talk,
                reasoning: lang.t(
                    "净收益估值 +\(String(format: "%.1f", netScore))，有助于推进下一建造目标。",
                    "Net utility +\(String(format: "%.1f", netScore)), advancing next build target."
                ),
                usedLLM: false
            )
        }

        // Try crafting a counter-offer if reasonably close and proposer has something we really want
        if netScore > -1.8,
           let desiredRes = ResourceType.allCases
                .filter({ proposer.count(of: $0) > (offer.offering[$0] ?? 0) })
                .max(by: { (needs[$0] ?? 0) < (needs[$1] ?? 0) }),
           (needs[desiredRes] ?? 0) >= 1.3 {
            var counterOffering = offer.requesting // what responder gives
            var counterRequesting = offer.offering // what responder wants from proposer
            counterRequesting[desiredRes, default: 0] += 1
            if proposer.canAfford(counterRequesting) && responder.canAfford(counterOffering) {
                let talk = lang.t(
                    "条件差点火候，如果你愿意再多加 1\(desiredRes.emoji)，我马上成交！",
                    "Close, but sweeten it with +1\(desiredRes.emoji) and we have a deal!"
                )
                return AgentTradeReply(
                    responderId: responderId,
                    decision: .counter(offering: counterOffering, requesting: counterRequesting),
                    dialogue: talk,
                    reasoning: lang.t("原报价略亏，提出加价 1 张急需资源的反提案。", "Initial offer slightly unfavorable; countering for +1 needed resource."),
                    usedLLM: false
                )
            }
        }

        let declineTalk: String
        if leaderPenalty > 1.0 {
            declineTalk = lang.t("你分数太高了，这时候我可不能资敌！", "You're too close to victory — I can't fund your win right now!")
        } else {
            declineTalk = lang.t("这笔交易对我不太划算，先婉拒了。", "Not quite the trade I need right now — I'll pass.")
        }
        return AgentTradeReply(
            responderId: responderId,
            decision: .decline,
            dialogue: declineTalk,
            reasoning: lang.t(
                "净收益估值 \(String(format: "%.1f", netScore))（含领跑警惕修正），选择婉拒。",
                "Net utility \(String(format: "%.1f", netScore)) (including leader caution), declining."
            ),
            usedLLM: false
        )
    }

    // MARK: - Scoring Helpers

    private struct PersonaWeights {
        let road: Double
        let settlement: Double
        let city: Double
        let devCard: Double
        let trade: Double
        let woodBrickBias: Double
        let oreGrainBias: Double
        let harborBias: Double
        let leaderHunt: Double
    }

    private static func personaWeights(for persona: AIPersona) -> PersonaWeights {
        switch persona {
        case .roadBaron:
            return PersonaWeights(road: 1.35, settlement: 1.05, city: 0.95, devCard: 0.85, trade: 1.05, woodBrickBias: 1.35, oreGrainBias: 0.9, harborBias: 1.0, leaderHunt: 1.0)
        case .harborDiplomat:
            return PersonaWeights(road: 1.0, settlement: 1.1, city: 1.0, devCard: 0.95, trade: 1.35, woodBrickBias: 1.0, oreGrainBias: 1.0, harborBias: 1.5, leaderHunt: 0.85)
        case .citadelScholar:
            return PersonaWeights(road: 0.85, settlement: 1.0, city: 1.35, devCard: 1.25, trade: 1.0, woodBrickBias: 0.85, oreGrainBias: 1.4, harborBias: 1.0, leaderHunt: 1.05)
        case .islandCorsair:
            return PersonaWeights(road: 1.05, settlement: 1.05, city: 1.05, devCard: 1.2, trade: 0.95, woodBrickBias: 1.05, oreGrainBias: 1.1, harborBias: 1.1, leaderHunt: 1.5)
        case .expansionist:
            return PersonaWeights(road: 1.15, settlement: 1.3, city: 1.0, devCard: 0.9, trade: 1.05, woodBrickBias: 1.2, oreGrainBias: 1.0, harborBias: 1.1, leaderHunt: 1.0)
        case .cardShark:
            return PersonaWeights(road: 0.9, settlement: 0.95, city: 1.15, devCard: 1.4, trade: 1.05, woodBrickBias: 0.9, oreGrainBias: 1.25, harborBias: 1.05, leaderHunt: 1.15)
        }
    }

    private static func rankedSetupSettlements(engine: GameEngine, playerId: Int, round: Int) -> [(Int, Double)] {
        let legal = engine.legalSetupSettlementVertices()
        return legal.map { vid in
            (vid, scoreVertex(engine: engine, vertexId: vid, playerId: playerId, round: round))
        }.sorted { $0.1 > $1.1 }
    }

    private static func scoreVertex(engine: GameEngine, vertexId: Int, playerId: Int, round: Int) -> Double {
        let board = engine.board
        let v = board.vertices[vertexId]
        let weights = personaWeights(for: engine.players[playerId].persona)

        // Existing resources covered by this player's settlements
        var existingResources: Set<ResourceType> = []
        for (existingVid, b) in engine.buildings where b.playerId == playerId {
            for r in board.resourcesAdjacent(to: existingVid) {
                existingResources.insert(r)
            }
        }

        var score = 0.0
        var localResources: Set<ResourceType> = []
        for hid in v.adjacentHexIds {
            let hex = board.hexes[hid]
            let pips = Double(hex.pipCount)
            guard let res = hex.terrain.resource else { continue }
            localResources.insert(res)

            var resMult = 1.0
            switch res {
            case .wood, .brick: resMult = weights.woodBrickBias
            case .ore, .grain: resMult = weights.oreGrainBias
            case .wool: resMult = 0.95
            }
            // Extra bonus for filling a missing resource in Round 2
            if !existingResources.contains(res) {
                resMult += (round == 2 ? 0.55 : 0.2)
            }
            score += pips * 2.4 * resMult
        }

        // Diversity bonus across the vertex itself
        score += Double(localResources.count) * 3.0

        // Harbor bonus
        if let harbor = v.harbor {
            switch harbor {
            case .generic3to1:
                score += 4.2 * weights.harborBias
            case .specific2to1(let hRes):
                let matchesOwn = localResources.contains(hRes) || existingResources.contains(hRes)
                score += (matchesOwn ? 6.5 : 2.5) * weights.harborBias
            }
        }

        return score
    }

    private static func rankedSetupRoads(engine: GameEngine, playerId: Int, anchorVertexId: Int) -> [(Int, Double)] {
        let legal = engine.legalSetupRoadEdges(from: anchorVertexId)
        return legal.map { eid in
            let edge = engine.board.edges[eid]
            let otherV = edge.otherVertex(than: anchorVertexId) ?? edge.v1
            // Look 1 step further from otherV to find best legal future settlement site
            var bestNext = 0.0
            for nextV in engine.board.vertices[otherV].adjacentVertexIds where nextV != anchorVertexId {
                if engine.buildings[nextV] == nil &&
                    !engine.board.vertices[nextV].adjacentVertexIds.contains(where: { engine.buildings[$0] != nil }) {
                    bestNext = max(bestNext, scoreVertex(engine: engine, vertexId: nextV, playerId: playerId, round: 2))
                }
            }
            let coastalBonus = edge.isCoastal ? 1.0 : 2.5 // Slight preference for inland connectivity
            return (eid, bestNext + coastalBonus)
        }.sorted { $0.1 > $1.1 }
    }

    private static func rankedRoadEdges(engine: GameEngine, playerId: Int) -> [(Int, Double)] {
        let legal = engine.legalRoadEdges(for: playerId)
        return legal.map { eid -> (Int, Double) in
            let e = engine.board.edges[eid]
            var score = 0.0
            for v in [e.v1, e.v2] {
                if engine.buildings[v] == nil &&
                    !engine.board.vertices[v].adjacentVertexIds.contains(where: { engine.buildings[$0] != nil }) {
                    score = max(score, scoreVertex(engine: engine, vertexId: v, playerId: playerId, round: 2) * 0.65)
                }
                for n in engine.board.vertices[v].adjacentVertexIds {
                    if engine.buildings[n] == nil &&
                        !engine.board.vertices[n].adjacentVertexIds.contains(where: { engine.buildings[$0] != nil }) {
                        score = max(score, scoreVertex(engine: engine, vertexId: n, playerId: playerId, round: 2) * 0.35)
                    }
                }
            }
            // Prefer extending tips of existing road chain (increases longest road!)
            let v1OwnRoads = engine.board.vertices[e.v1].adjacentEdgeIds.filter { engine.roads[$0] == playerId }.count
            let v2OwnRoads = engine.board.vertices[e.v2].adjacentEdgeIds.filter { engine.roads[$0] == playerId }.count
            if (v1OwnRoads == 1 && v2OwnRoads == 0) || (v2OwnRoads == 1 && v1OwnRoads == 0) {
                score += 9.5
            }
            return (eid, score)
        }.sorted { $0.1 > $1.1 }
    }

    private static func shouldPlayKnightPreRoll(engine: GameEngine, playerId: Int) -> Bool {
        let robbedHex = engine.board.hexes[engine.robberHexId]
        guard robbedHex.pipCount >= 4 else { return false }
        return robbedHex.vertexIds.contains { engine.buildings[$0]?.playerId == playerId }
    }

    private static func rankedRobberHexes(engine: GameEngine, playerId: Int) -> [(Int, Double)] {
        let weights = personaWeights(for: engine.players[playerId].persona)
        return engine.legalRobberHexes().map { hid -> (Int, Double) in
            let hex = engine.board.hexes[hid]
            var score = 0.0
            for vid in hex.vertexIds {
                guard let b = engine.buildings[vid] else { continue }
                let mult = b.kind == .city ? 2.0 : 1.0
                if b.playerId == playerId {
                    score -= Double(hex.pipCount) * mult * 8.0
                } else {
                    let oppVP = Double(engine.visibleVP(for: b.playerId))
                    let cardBonus = engine.players[b.playerId].totalResourceCount > 0 ? 3.5 : 0.0
                    let threat = 1.0 + (oppVP / max(1.0, Double(engine.targetVP))) * 1.8 * weights.leaderHunt
                    score += Double(hex.pipCount) * mult * 3.5 * threat + cardBonus
                }
            }
            return (hid, score)
        }.sorted { $0.1 > $1.1 }
    }

    private static func chooseDiscardCards(engine: GameEngine, playerId: Int) -> [ResourceType: Int] {
        let player = engine.players[playerId]
        let mustDiscard = player.totalResourceCount / 2
        let needs = resourceNeedWeights(engine: engine, playerId: playerId)

        var hand = player.resources
        var discarded: [ResourceType: Int] = [:]

        for _ in 0..<mustDiscard {
            // Discard the card with lowest need weight (tiebreak by highest count in hand)
            let chosen = ResourceType.allCases
                .filter { (hand[$0] ?? 0) > 0 }
                .min { a, b in
                    let scoreA = (needs[a] ?? 1.0) - Double(hand[a] ?? 0) * 0.25
                    let scoreB = (needs[b] ?? 1.0) - Double(hand[b] ?? 0) * 0.25
                    return scoreA < scoreB
                }
            if let res = chosen {
                hand[res, default: 0] -= 1
                discarded[res, default: 0] += 1
            }
        }
        return discarded
    }

    private static func resourceNeedWeights(engine: GameEngine, playerId: Int) -> [ResourceType: Double] {
        let player = engine.players[playerId]
        let weights = personaWeights(for: player.persona)
        var scores: [ResourceType: Double] = [
            .wood: 1.0 * weights.woodBrickBias,
            .brick: 1.0 * weights.woodBrickBias,
            .wool: 0.9,
            .grain: 1.15 * weights.oreGrainBias,
            .ore: 1.15 * weights.oreGrainBias
        ]

        // Boost resources that are 1 card away from unlocking a City or Settlement
        let targets: [([ResourceType: Int], Double)] = [
            (BuildCost.city, engine.legalCityVertices(for: playerId).isEmpty ? 0.2 : 2.1),
            (BuildCost.settlement, engine.legalSettlementVertices(for: playerId).isEmpty ? 0.7 : 1.9),
            (BuildCost.devCard, engine.devDeck.isEmpty ? 0.0 : 1.1),
            (BuildCost.road, engine.legalRoadEdges(for: playerId).isEmpty ? 0.0 : 1.0)
        ]

        for (cost, priority) in targets {
            var missing: [ResourceType] = []
            for (r, amt) in cost {
                let deficit = amt - player.count(of: r)
                if deficit > 0 {
                    missing += Array(repeating: r, count: deficit)
                }
            }
            if missing.count == 1, let keyRes = missing.first {
                scores[keyRes, default: 1.0] += 1.5 * priority
            } else if missing.count == 2 {
                for r in missing {
                    scores[r, default: 1.0] += 0.55 * priority
                }
            }
        }

        // Diminish weight of abundant resources
        for r in ResourceType.allCases {
            let count = player.count(of: r)
            if count >= 4 {
                scores[r, default: 1.0] *= 0.65
            } else if count >= 3 {
                scores[r, default: 1.0] *= 0.82
            }
        }
        return scores
    }

    private static func bestTwoNeededResources(engine: GameEngine, playerId: Int) -> (ResourceType, ResourceType) {
        let needs = resourceNeedWeights(engine: engine, playerId: playerId)
        let sorted = ResourceType.allCases.sorted { (needs[$0] ?? 0) > (needs[$1] ?? 0) }
        return (sorted[0], sorted.count > 1 ? sorted[1] : sorted[0])
    }

    private static func bestMonopolyTarget(engine: GameEngine, playerId: Int) -> (ResourceType, Int)? {
        let counts: [(ResourceType, Int)] = ResourceType.allCases.map { res in
            let sum = engine.players.indices
                .filter { $0 != playerId }
                .reduce(0) { $0 + engine.players[$1].count(of: res) }
            return (res, sum)
        }
        return counts.max(by: { $0.1 < $1.1 })
    }

    private static func bestBankTrade(
        engine: GameEngine,
        playerId: Int
    ) -> (give: ResourceType, receive: ResourceType, score: Double, reason: String)? {
        let player = engine.players[playerId]
        let lang = engine.language
        let needs = resourceNeedWeights(engine: engine, playerId: playerId)

        var bestCandidate: (ResourceType, ResourceType, Double, String)? = nil

        for give in ResourceType.allCases {
            let rate = engine.bestBankTradeRate(for: playerId, giving: give)
            guard player.count(of: give) >= rate else { continue }

            for receive in ResourceType.allCases where receive != give {
                var simulated = player.resources
                simulated[give, default: 0] -= rate
                simulated[receive, default: 0] += 1

                func canSimAfford(_ cost: [ResourceType: Int]) -> Bool {
                    cost.allSatisfy { (simulated[$0.key] ?? 0) >= $0.value }
                }

                var score = 0.0
                var reason = ""
                if !player.canAfford(BuildCost.city), canSimAfford(BuildCost.city), !engine.legalCityVertices(for: playerId).isEmpty {
                    score = 72.0 - Double(rate) * 2.0
                    reason = lang.t("凑齐城堡资源", "unlocks Citadel")
                } else if !player.canAfford(BuildCost.settlement), canSimAfford(BuildCost.settlement), !engine.legalSettlementVertices(for: playerId).isEmpty {
                    score = 66.0 - Double(rate) * 2.0
                    reason = lang.t("凑齐据点资源", "unlocks Outpost")
                } else if !player.canAfford(BuildCost.devCard), canSimAfford(BuildCost.devCard), !engine.devDeck.isEmpty, rate <= 3 {
                    score = 44.0
                    reason = lang.t("凑齐进步卡资源", "unlocks Progress Card")
                } else if !player.canAfford(BuildCost.road), canSimAfford(BuildCost.road), !engine.legalRoadEdges(for: playerId).isEmpty, rate <= 3 {
                    score = 38.0
                    reason = lang.t("凑齐道路资源", "unlocks Road")
                } else if player.totalResourceCount >= 8 && (needs[receive] ?? 1.0) > (needs[give] ?? 1.0) {
                    score = 34.0
                    reason = lang.t("压缩手牌防 7 点海盗", "reduces hand size below 8")
                }

                if score > (bestCandidate?.2 ?? 0.0) {
                    bestCandidate = (give, receive, score, reason)
                }
            }
        }
        return bestCandidate
    }

    private static func craftTradeProposal(
        engine: GameEngine,
        playerId: Int
    ) -> (targetPlayerId: Int?, offering: [ResourceType: Int], requesting: [ResourceType: Int], message: String, score: Double)? {
        let player = engine.players[playerId]
        let lang = engine.language
        guard player.totalResourceCount >= 2 else { return nil }

        // Look for a single missing resource that unlocks City / Settlement / Road
        let buildGoals: [([ResourceType: Int], String, Double)] = [
            (BuildCost.city, lang.t("升级城堡", "a Citadel"), engine.legalCityVertices(for: playerId).isEmpty ? 0 : 60.0),
            (BuildCost.settlement, lang.t("建造据点", "an Outpost"), engine.legalSettlementVertices(for: playerId).isEmpty ? 0 : 56.0),
            (BuildCost.road, lang.t("修建道路", "a Road"), engine.legalRoadEdges(for: playerId).isEmpty ? 0 : 34.0)
        ]

        for (cost, goalName, baseScore) in buildGoals where baseScore > 0 {
            var missing: [ResourceType] = []
            for (r, amt) in cost {
                let deficit = amt - player.count(of: r)
                if deficit > 0 { missing += Array(repeating: r, count: deficit) }
            }
            guard missing.count == 1, let wanted = missing.first else { continue }

            // Surplus resource we can spare without breaking this build goal
            let spareResources = ResourceType.allCases.filter { res in
                res != wanted && player.count(of: res) > (cost[res] ?? 0)
            }
            guard let spare = spareResources.max(by: { player.count(of: $0) < player.count(of: $1) }) else { continue }

            // Check if any opponent actually owns `wanted`
            let eligibleOpponents = engine.players.indices.filter {
                $0 != playerId && engine.players[$0].count(of: wanted) >= 1
            }
            guard !eligibleOpponents.isEmpty else { continue }

            // Prefer proposing to human player sometimes for fun interactive diplomacy!
            let preferredTarget = eligibleOpponents.first(where: { engine.players[$0].isHuman }) ?? eligibleOpponents[0]
            let msg = lang.t(
                "各位，我愿意用 1\(spare.emoji)\(spare.name(lang)) 换 1\(wanted.emoji)\(wanted.name(lang)) 来\(goalName)，有兴趣合作吗？",
                "Anyone willing to trade 1\(wanted.emoji) \(wanted.name(lang)) for my 1\(spare.emoji) \(spare.name(lang))? I'm working toward \(goalName)!"
            )
            return (
                targetPlayerId: preferredTarget,
                offering: [spare: 1],
                requesting: [wanted: 1],
                message: msg,
                score: baseScore
            )
        }
        return nil
    }

    private static func pickWithDifficulty(_ ranked: [(Int, Double)], difficulty: AIDifficulty) -> (Int, Double) {
        guard !ranked.isEmpty else { return (0, 0) }
        switch difficulty {
        case .master:
            return ranked[0]
        case .tactician:
            if ranked.count >= 2 && Double.random(in: 0...1) < 0.2 {
                return ranked[1]
            }
            return ranked[0]
        case .casual:
            let pool = Array(ranked.prefix(min(3, ranked.count)))
            return pool.randomElement() ?? ranked[0]
        }
    }

    // MARK: - In-Character Dialogue Flavor

    private static func setupDialogue(persona: AIPersona, resources: String, lang: AppLanguage) -> String {
        switch persona {
        case .roadBaron:
            return lang.t("这片\(resources)正适合作为我商道帝国的起点！", "This \(resources) spot is the foundation of my road empire!")
        case .harborDiplomat:
            return lang.t("好地段！等港口建好，欢迎各位来谈合作。", "Prime real estate! Come trade with me once the ships arrive.")
        case .citadelScholar:
            return lang.t("综合概率与资源均衡，此处为最优落点。", "Balancing probability and yield, this intersection is optimal.")
        case .islandCorsair:
            return lang.t("先占下这块宝地，看谁敢挡我的航线！", "Claiming this prime turf first — let's see who dares cross me!")
        case .expansionist:
            return lang.t("丰富的物产组合，准备全速扩张啦！", "Great resource variety — ready to expand across the island!")
        case .cardShark:
            return lang.t("稳步布局，真正的好戏还在后头。", "A quiet start — the real surprises come later.")
        }
    }

    private static func robberDialogue(persona: AIPersona, terrain: String, lang: AppLanguage) -> String {
        switch persona {
        case .islandCorsair:
            return lang.t("哈哈，海盗就驻扎在\(terrain)啦，别介意！", "Ha! The Bandit sets camp on \(terrain) — nothing personal!")
        case .citadelScholar:
            return lang.t("出于局势平衡，不得不暂时封锁\(terrain)。", "For strategic balance, I must temporarily halt \(terrain).")
        case .harborDiplomat:
            return lang.t("抱歉啦，为了岛上均势，海盗只好去\(terrain)小住。", "Apologies — to keep the island balanced, the Bandit visits \(terrain).")
        default:
            return lang.t("海盗移防至\(terrain)，领跑者小心了！", "Sending the Bandit to \(terrain) — watch out, leaders!")
        }
    }

    private static func mainActionDialogue(action: AgentAction, persona: AIPersona, lang: AppLanguage) -> String {
        switch action {
        case .buildCity:
            return lang.t("宏伟城堡拔地而起，产量翻倍！", "A new Citadel rises — double harvests ahead!")
        case .buildSettlement:
            return lang.t("又一座新据点落成，海岛版图再扩大！", "Another Outpost established on the island!")
        case .buyDevCard:
            return persona == .cardShark
                ? lang.t("抽一张秘密谋略卡，猜猜是什么？", "Drawing a secret Progress Card — care to guess what it is?")
                : ""
        default:
            return ""
        }
    }
}
