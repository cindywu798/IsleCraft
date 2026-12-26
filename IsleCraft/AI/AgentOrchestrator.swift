import Combine
import Foundation

/// Coordinates automated AI Agent turns (both offline Strategy AI and online LLM Agents)
/// plus multi-agent trade negotiation without ever blocking the SwiftUI MainActor.
@MainActor
public final class AgentOrchestrator: ObservableObject {
    @Published public var isPaused: Bool = false
    @Published public var isEvaluatingTrade: Bool = false
    @Published public var isEvaluatingCounter: Bool = false
    @Published public var incomingCounterReply: AgentTradeReply? = nil
    @Published public var lastSubmittedCounterOffer: TradeOffer? = nil

    private var loopTask: Task<Void, Never>?
    private var tradeProposalsThisTurn: Int = 0
    private var lastTrackedTurnKey: String = ""
    private var consecutiveMainActionsThisTurn: Int = 0

    public init() {}

    public func stop() {
        loopTask?.cancel()
        loopTask = nil
        isEvaluatingTrade = false
        isEvaluatingCounter = false
        incomingCounterReply = nil
        lastSubmittedCounterOffer = nil
    }

    public func scheduleStepIfNeeded(for engine: GameEngine) {
        guard !isPaused, !engine.isGameOver else {
            engine.thinkingPlayerId = nil
            return
        }
        // Pause AI progression while a human is responding to an AI trade proposal
        if engine.incomingAITradeOffer != nil {
            return
        }

        // Determine who needs to act right now
        guard let actorId = activeAIActorId(for: engine) else {
            engine.thinkingPlayerId = nil
            return
        }

        // Reset per-turn trade counter when turn or active player changes
        let turnKey = "\(engine.turnNumber)-\(engine.currentPlayerIndex)"
        if turnKey != lastTrackedTurnKey {
            lastTrackedTurnKey = turnKey
            tradeProposalsThisTurn = 0
            consecutiveMainActionsThisTurn = 0
        }

        // Don't start duplicate concurrent tasks
        if loopTask != nil { return }

        loopTask = Task { [weak self, weak engine] in
            guard let self, let engine else { return }
            defer {
                self.loopTask = nil
                engine.thinkingPlayerId = nil
            }

            engine.thinkingPlayerId = actorId
            let delayNs = UInt64(engine.agentSpeed.stepDelaySeconds * 1_000_000_000)
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled, !self.isPaused, !engine.isGameOver else { return }

            // Re-verify actor is still expected to move
            guard self.activeAIActorId(for: engine) == actorId else { return }

            let player = engine.players[actorId]
            let allowTrade = self.tradeProposalsThisTurn < 1 && self.consecutiveMainActionsThisTurn < 5

            // Safeguard against infinite main-phase loops
            if engine.phase == .mainActions && self.consecutiveMainActionsThisTurn >= 8 {
                engine.endTurn()
                self.scheduleStepIfNeeded(for: engine)
                return
            }

            let decision = await self.computeDecision(
                engine: engine,
                player: player,
                allowPlayerTradeProposal: allowTrade
            )
            guard !Task.isCancelled, !self.isPaused, !engine.isGameOver else { return }

            if !decision.dialogue.isEmpty {
                engine.appendAgentDialogue(
                    playerId: actorId,
                    dialogue: decision.dialogue,
                    thoughtProcess: decision.reasoning,
                    usedLLM: decision.usedLLM
                )
            } else if decision.usedLLM && !decision.reasoning.isEmpty {
                engine.appendAgentDialogue(
                    playerId: actorId,
                    dialogue: decision.reasoning,
                    thoughtProcess: nil,
                    usedLLM: true
                )
            }

            await self.applyDecision(decision, by: actorId, on: engine)

            // Chain next step cleanly if another AI turn/action is pending
            self.loopTask = nil
            self.scheduleStepIfNeeded(for: engine)
        }
    }

    // MARK: - Human -> AI Multi-Agent Trade Negotiation

    public func submitHumanTradeProposal(_ offer: TradeOffer, on engine: GameEngine) {
        guard offer.isValid, engine.phase == .mainActions else { return }
        engine.activeTradeOffer = offer
        engine.pendingTradeReplies = []
        isEvaluatingTrade = true

        let proposer = engine.players[offer.fromPlayerId]
        let pitchSuffix = offer.message.isEmpty ? "" : " — \"\(offer.message)\""
        let summaryMsg: String
        switch offer.mode {
        case .openRequest:
            summaryMsg = engine.language.t(
                "发起开放求购：想要 \(engine.formatResourceBundle(offer.requesting))（请各位 AI 报价）\(pitchSuffix)",
                "Open request for \(engine.formatResourceBundle(offer.requesting)) (inviting AI bids)\(pitchSuffix)"
            )
        case .openOffer:
            summaryMsg = engine.language.t(
                "发起开放出售：愿意出 \(engine.formatResourceBundle(offer.offering))（请各位 AI 出价）\(pitchSuffix)",
                "Open offer of \(engine.formatResourceBundle(offer.offering)) (inviting AI bids)\(pitchSuffix)"
            )
        case .fixed:
            summaryMsg = engine.language.t(
                "发起交易提议：出 \(engine.formatResourceBundle(offer.offering)) 换 \(engine.formatResourceBundle(offer.requesting))\(pitchSuffix)",
                "Proposed trade: \(engine.formatResourceBundle(offer.offering)) for \(engine.formatResourceBundle(offer.requesting))\(pitchSuffix)"
            )
        }
        engine.appendFeed(
            speakerId: proposer.id,
            speakerName: proposer.name,
            speakerColor: proposer.color,
            category: .trade,
            message: summaryMsg
        )

        let targets: [Int]
        if let specific = offer.targetPlayerId {
            targets = [specific]
        } else {
            targets = engine.players.indices.filter { $0 != offer.fromPlayerId && engine.players[$0].isAI }
        }

        Task { [weak self, weak engine] in
            guard let self, let engine else { return }
            var replies: [AgentTradeReply] = []

            for tid in targets {
                let responder = engine.players[tid]
                let reply: AgentTradeReply
                if responder.controller == .llmAgent {
                    do {
                        reply = try await LLMAgentClient.evaluateTradeOffer(
                            engine: engine,
                            responderId: tid,
                            offer: offer
                        )
                    } catch {
                        var fallback = LocalStrategyAgent.evaluateTradeOffer(
                            engine: engine,
                            responderId: tid,
                            offer: offer
                        )
                        fallback = AgentTradeReply(
                            responderId: fallback.responderId,
                            decision: fallback.decision,
                            dialogue: fallback.dialogue,
                            reasoning: "\(fallback.reasoning) (Local Fallback)",
                            usedLLM: false
                        )
                        reply = fallback
                    }
                } else {
                    try? await Task.sleep(nanoseconds: 220_000_000)
                    reply = LocalStrategyAgent.evaluateTradeOffer(
                        engine: engine,
                        responderId: tid,
                        offer: offer
                    )
                }

                replies.append(reply)
                engine.pendingTradeReplies = replies
                engine.appendAgentDialogue(
                    playerId: tid,
                    dialogue: reply.dialogue,
                    thoughtProcess: reply.reasoning,
                    usedLLM: reply.usedLLM
                )
            }
            self.isEvaluatingTrade = false
        }
    }

    public func respondToIncomingAITrade(accept: Bool, on engine: GameEngine) {
        guard let offer = engine.incomingAITradeOffer else { return }
        let humanId = offer.targetPlayerId ?? engine.players.first(where: { $0.isHuman })?.id ?? 0

        if accept {
            _ = engine.executePlayerTrade(
                from: offer.fromPlayerId,
                to: humanId,
                offering: offer.offering,
                requesting: offer.requesting
            )
        } else {
            let human = engine.players[humanId]
            engine.appendFeed(
                speakerId: humanId,
                speakerName: human.name,
                speakerColor: human.color,
                category: .trade,
                message: engine.language.t("婉拒了 \(engine.players[offer.fromPlayerId].name) 的交易提议。", "Declined \(engine.players[offer.fromPlayerId].name)'s trade offer.")
            )
        }
        engine.incomingAITradeOffer = nil
        incomingCounterReply = nil
        lastSubmittedCounterOffer = nil
        isEvaluatingCounter = false
        scheduleStepIfNeeded(for: engine)
    }

    /// Human submits a counter-offer (fixed or open-ended!) in response to an incoming AI trade proposal.
    public func submitCounterToIncomingAITrade(
        humanGives: [ResourceType: Int],
        humanWants: [ResourceType: Int],
        message: String,
        on engine: GameEngine
    ) {
        guard let incoming = engine.incomingAITradeOffer else { return }
        let aiId = incoming.fromPlayerId
        let humanId = incoming.targetPlayerId ?? engine.players.first(where: { $0.isHuman })?.id ?? 0

        let counterOffer = TradeOffer(
            fromPlayerId: humanId,
            targetPlayerId: aiId,
            offering: humanGives,
            requesting: humanWants,
            message: message
        )
        guard counterOffer.isValid else { return }

        lastSubmittedCounterOffer = counterOffer
        incomingCounterReply = nil
        isEvaluatingCounter = true

        let human = engine.players[humanId]
        let ai = engine.players[aiId]
        let pitchSuffix = message.isEmpty ? "" : " — \"\(message)\""
        let logMsg: String
        switch counterOffer.mode {
        case .openRequest:
            logMsg = engine.language.t(
                "向 \(ai.name) 还价（开放求购）：我要 \(engine.formatResourceBundle(counterOffer.requesting))，你重新开价吧\(pitchSuffix)",
                "Countered \(ai.name) (open request): want \(engine.formatResourceBundle(counterOffer.requesting)) — name your price\(pitchSuffix)"
            )
        case .openOffer:
            logMsg = engine.language.t(
                "向 \(ai.name) 还价（开放出售）：我出 \(engine.formatResourceBundle(counterOffer.offering))，你能给什么？\(pitchSuffix)",
                "Countered \(ai.name) (open offer): offering \(engine.formatResourceBundle(counterOffer.offering)) — what will you give?\(pitchSuffix)"
            )
        case .fixed:
            logMsg = engine.language.t(
                "向 \(ai.name) 还价：我出 \(engine.formatResourceBundle(counterOffer.offering)) 换你的 \(engine.formatResourceBundle(counterOffer.requesting))\(pitchSuffix)",
                "Countered \(ai.name): offering \(engine.formatResourceBundle(counterOffer.offering)) for your \(engine.formatResourceBundle(counterOffer.requesting))\(pitchSuffix)"
            )
        }
        engine.appendFeed(
            speakerId: humanId,
            speakerName: human.name,
            speakerColor: human.color,
            category: .trade,
            message: logMsg
        )

        Task { [weak self, weak engine] in
            guard let self, let engine else { return }
            let reply: AgentTradeReply
            if ai.controller == .llmAgent {
                do {
                    reply = try await LLMAgentClient.evaluateTradeOffer(
                        engine: engine,
                        responderId: aiId,
                        offer: counterOffer
                    )
                } catch {
                    let local = LocalStrategyAgent.evaluateTradeOffer(
                        engine: engine,
                        responderId: aiId,
                        offer: counterOffer
                    )
                    reply = AgentTradeReply(
                        responderId: local.responderId,
                        decision: local.decision,
                        dialogue: local.dialogue,
                        reasoning: "\(local.reasoning) (Local Fallback)",
                        usedLLM: false
                    )
                }
            } else {
                try? await Task.sleep(nanoseconds: 280_000_000)
                reply = LocalStrategyAgent.evaluateTradeOffer(
                    engine: engine,
                    responderId: aiId,
                    offer: counterOffer
                )
            }

            guard engine.incomingAITradeOffer != nil else {
                self.isEvaluatingCounter = false
                return
            }

            engine.appendAgentDialogue(
                playerId: aiId,
                dialogue: reply.dialogue,
                thoughtProcess: reply.reasoning,
                usedLLM: reply.usedLLM
            )
            self.incomingCounterReply = reply
            self.isEvaluatingCounter = false
        }
    }

    /// Finalizes a negotiated deal resulting from countering an incoming AI trade proposal.
    public func acceptNegotiatedIncomingDeal(
        humanGives: [ResourceType: Int],
        aiGives: [ResourceType: Int],
        on engine: GameEngine
    ) {
        guard let incoming = engine.incomingAITradeOffer else { return }
        let aiId = incoming.fromPlayerId
        let humanId = incoming.targetPlayerId ?? engine.players.first(where: { $0.isHuman })?.id ?? 0

        _ = engine.executePlayerTrade(
            from: aiId,
            to: humanId,
            offering: aiGives,
            requesting: humanGives
        )
        engine.incomingAITradeOffer = nil
        incomingCounterReply = nil
        lastSubmittedCounterOffer = nil
        isEvaluatingCounter = false
        scheduleStepIfNeeded(for: engine)
    }

    // MARK: - Internal Helpers

    private func activeAIActorId(for engine: GameEngine) -> Int? {
        switch engine.phase {
        case .discarding(let pending):
            guard let first = pending.first, engine.players[first].isAI else { return nil }
            return first
        case .gameOver:
            return nil
        default:
            return engine.currentPlayer.isAI ? engine.currentPlayerIndex : nil
        }
    }

    private func computeDecision(
        engine: GameEngine,
        player: PlayerState,
        allowPlayerTradeProposal: Bool
    ) async -> AgentDecision {
        // LLM Agent delegates strategic choices to LLM, while trivial roll/discard uses local engine for snappy pace
        let shouldQueryLLM: Bool
        if player.controller == .llmAgent {
            switch engine.phase {
            case .setupSettlement, .movingRobber, .choosingRobberVictim, .mainActions:
                shouldQueryLLM = true
            default:
                shouldQueryLLM = false
            }
        } else {
            shouldQueryLLM = false
        }

        if shouldQueryLLM {
            let candidates = LocalStrategyAgent.buildCandidatesForLLM(
                engine: engine,
                playerId: player.id,
                allowPlayerTradeProposal: allowPlayerTradeProposal
            )
            if candidates.count > 1 {
                do {
                    return try await LLMAgentClient.chooseAction(
                        engine: engine,
                        playerId: player.id,
                        candidates: candidates
                    )
                } catch {
                    let fallback = LocalStrategyAgent.decideNextAction(
                        engine: engine,
                        playerId: player.id,
                        allowPlayerTradeProposal: allowPlayerTradeProposal
                    )
                    let fallbackNote = engine.language.t(
                        "\(fallback.reasoning)（LLM 暂不可用，自动切换本地策略：\(error.localizedDescription)）",
                        "\(fallback.reasoning) (LLM unavailable, local fallback: \(error.localizedDescription))"
                    )
                    return AgentDecision(
                        action: fallback.action,
                        dialogue: fallback.dialogue,
                        reasoning: fallbackNote,
                        usedLLM: false
                    )
                }
            }
        }

        return LocalStrategyAgent.decideNextAction(
            engine: engine,
            playerId: player.id,
            allowPlayerTradeProposal: allowPlayerTradeProposal
        )
    }

    private func applyDecision(_ decision: AgentDecision, by actorId: Int, on engine: GameEngine) async {
        switch decision.action {
        case .placeSetupSettlement(let vid):
            _ = engine.placeSetupSettlement(vertexId: vid)
        case .placeSetupRoad(let eid):
            _ = engine.placeSetupRoad(edgeId: eid)
        case .rollDice:
            _ = engine.rollDice()
            let dicePauseNs: UInt64 = engine.agentSpeed == .fast ? 450_000_000 : 950_000_000
            try? await Task.sleep(nanoseconds: dicePauseNs)
        case .discard(let cards):
            _ = engine.submitDiscard(playerId: actorId, cards: cards)
        case .moveRobber(let hid):
            _ = engine.moveRobber(to: hid)
            if engine.lastRobberSteal != nil {
                let robberPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_100_000_000
                try? await Task.sleep(nanoseconds: robberPauseNs)
            }
        case .stealFrom(let vid):
            _ = engine.stealResource(from: vid)
            let robberPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_100_000_000
            try? await Task.sleep(nanoseconds: robberPauseNs)
        case .buildCity(let vid):
            consecutiveMainActionsThisTurn += 1
            _ = engine.buildCity(vertexId: vid)
        case .buildSettlement(let vid):
            consecutiveMainActionsThisTurn += 1
            _ = engine.buildSettlement(vertexId: vid)
        case .buildRoad(let eid, let free):
            if !free { consecutiveMainActionsThisTurn += 1 }
            _ = engine.buildRoad(edgeId: eid, free: free)
        case .buyDevCard:
            consecutiveMainActionsThisTurn += 1
            _ = engine.buyDevCard()
        case .playKnight:
            consecutiveMainActionsThisTurn += 1
            _ = engine.playKnight()
            let cardPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_200_000_000
            try? await Task.sleep(nanoseconds: cardPauseNs)
        case .playRoadBuilding:
            consecutiveMainActionsThisTurn += 1
            _ = engine.playRoadBuilding()
            let cardPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_100_000_000
            try? await Task.sleep(nanoseconds: cardPauseNs)
        case .playYearOfPlenty(let r1, let r2):
            consecutiveMainActionsThisTurn += 1
            _ = engine.playYearOfPlenty(first: r1, second: r2)
            let cardPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_200_000_000
            try? await Task.sleep(nanoseconds: cardPauseNs)
        case .playMonopoly(let r):
            consecutiveMainActionsThisTurn += 1
            _ = engine.playMonopoly(resource: r)
            let cardPauseNs: UInt64 = engine.agentSpeed == .fast ? 500_000_000 : 1_300_000_000
            try? await Task.sleep(nanoseconds: cardPauseNs)
        case .bankTrade(let give, let receive):
            consecutiveMainActionsThisTurn += 1
            _ = engine.executeBankTrade(give: give, receive: receive)
        case .proposeTrade(let targetPlayerId, let offering, let requesting, let message):
            tradeProposalsThisTurn += 1
            consecutiveMainActionsThisTurn += 1
            let offer = TradeOffer(
                fromPlayerId: actorId,
                targetPlayerId: targetPlayerId,
                offering: offering,
                requesting: requesting,
                message: message
            )
            if let tid = targetPlayerId, engine.players[tid].isHuman {
                // Present sleek incoming AI trade popup to human player and wait for their reply
                engine.incomingAITradeOffer = offer
                engine.appendAgentDialogue(
                    playerId: actorId,
                    dialogue: message,
                    thoughtProcess: decision.reasoning,
                    usedLLM: decision.usedLLM
                )
            } else {
                // AI-to-AI live trade negotiation!
                let aiTargets = engine.players.indices.filter {
                    $0 != actorId && engine.players[$0].isAI && (targetPlayerId == nil || targetPlayerId == $0)
                }
                for tid in aiTargets {
                    let reply = LocalStrategyAgent.evaluateTradeOffer(engine: engine, responderId: tid, offer: offer)
                    if reply.decision == .accept {
                        engine.appendAgentDialogue(
                            playerId: tid,
                            dialogue: reply.dialogue,
                            thoughtProcess: reply.reasoning,
                            usedLLM: false
                        )
                        _ = engine.executePlayerTrade(
                            from: actorId,
                            to: tid,
                            offering: offering,
                            requesting: requesting
                        )
                        break
                    }
                }
            }
        case .endTurn:
            _ = engine.endTurn()
        }
    }
}
