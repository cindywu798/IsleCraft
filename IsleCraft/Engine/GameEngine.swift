import Combine
import Foundation

@MainActor
public final class GameEngine: ObservableObject {
    // MARK: - Published Game State

    @Published public private(set) var board: IslandBoard
    @Published public private(set) var players: [PlayerState] = []
    @Published public private(set) var currentPlayerIndex: Int = 0
    @Published public private(set) var turnNumber: Int = 0
    @Published public private(set) var phase: TurnPhase = .setupSettlement(round: 1)
    @Published public private(set) var robberHexId: Int = 18
    @Published public private(set) var buildings: [Int: PlacedBuilding] = [:]
    @Published public private(set) var roads: [Int: Int] = [:] // edgeId -> playerId
    @Published public private(set) var devDeck: [DevCardType] = []
    @Published public private(set) var devCardPlayedThisTurn: Bool = false
    @Published public private(set) var lastDice: (Int, Int)? = nil
    @Published public private(set) var diceRollEventId: Int = 0
    @Published public private(set) var lastRollPlayerId: Int? = nil
    @Published public private(set) var lastPayouts: [RollPayoutEvent] = []
    @Published public private(set) var lastPayoutHexAmounts: [Int: Int] = [:]
    @Published public private(set) var lastRobberSteal: RobberStealEvent? = nil
    @Published public private(set) var robberStealEventId: Int = 0
    @Published public private(set) var lastDevCardPlay: DevCardPlayEvent? = nil
    @Published public private(set) var devCardPlayEventId: Int = 0
    @Published public private(set) var longestRoadHolderId: Int? = nil
    @Published public private(set) var largestArmyHolderId: Int? = nil
    @Published public private(set) var targetVP: Int = 10

    // Interactive UI & Diplomacy State
    @Published public var buildToolMode: BuildToolMode = .none
    @Published public var activeTradeOffer: TradeOffer? = nil
    @Published public var pendingTradeReplies: [AgentTradeReply] = []
    @Published public var incomingAITradeOffer: TradeOffer? = nil
    @Published public var thinkingPlayerId: Int? = nil
    @Published public private(set) var feed: [FeedEntry] = []

    // Preferences
    @Published public var language: AppLanguage = AppLanguage.systemDefault
    @Published public var soundEnabled: Bool = true
    @Published public var agentSpeed: AgentSpeed = .normal

    // Internal flow tracking
    private var setupOrder: [Int] = []
    private var setupStepIndex: Int = 0
    private var returnToPreRollAfterRobber: Bool = false
    private var returnToPreRollAfterFreeRoads: Bool = false
    private var rng: SeededGenerator
    public var onSoundEffect: ((IsleSoundEffect) -> Void)?

    public init(settings: MatchSettings? = nil, seed: UInt64? = nil, language: AppLanguage = AppLanguage.systemDefault) {
        self.language = language
        let initialSeed = seed ?? UInt64.random(in: 1...UInt64.max)
        self.rng = SeededGenerator(seed: initialSeed)
        self.board = IslandBoard.generate(preset: settings?.boardPreset ?? .fairRandom, seed: initialSeed)
        self.robberHexId = self.board.desertHexId
        if let settings {
            startNewGame(settings: settings, seed: initialSeed)
        }
    }

    // MARK: - Convenience Accessors

    public var currentPlayer: PlayerState {
        players[currentPlayerIndex]
    }

    public var isGameOver: Bool {
        if case .gameOver = phase { return true }
        return false
    }

    public var isInSetup: Bool {
        switch phase {
        case .setupSettlement, .setupRoad: return true
        default: return false
        }
    }

    public func player(by id: Int) -> PlayerState {
        players[id]
    }

    public func visibleVP(for playerId: Int) -> Int {
        let p = players[playerId]
        var vp = p.settlementsBuilt + p.citiesBuilt * 2
        if longestRoadHolderId == playerId { vp += 2 }
        if largestArmyHolderId == playerId { vp += 2 }
        return vp
    }

    public func totalVP(for playerId: Int) -> Int {
        visibleVP(for: playerId) + players[playerId].hiddenVPCardsCount
    }

    public func playerHarbors(for playerId: Int) -> Set<HarborType> {
        var result: Set<HarborType> = []
        for (vid, building) in buildings where building.playerId == playerId {
            if let harbor = board.vertices[vid].harbor {
                result.insert(harbor)
            }
        }
        return result
    }

    public func bestBankTradeRate(for playerId: Int, giving resource: ResourceType) -> Int {
        let harbors = playerHarbors(for: playerId)
        if harbors.contains(.specific2to1(resource)) { return 2 }
        if harbors.contains(.generic3to1) { return 3 }
        return 4
    }

    public func expectedPips(for playerId: Int, resource: ResourceType) -> Int {
        var total = 0
        for (vid, building) in buildings where building.playerId == playerId {
            let mult = building.kind == .city ? 2 : 1
            for hid in board.vertices[vid].adjacentHexIds {
                let hex = board.hexes[hid]
                if hex.terrain.resource == resource && hid != robberHexId {
                    total += hex.pipCount * mult
                }
            }
        }
        return total
    }

    // MARK: - New Game Setup

    public func startNewGame(settings: MatchSettings, seed: UInt64? = nil) {
        let actualSeed = seed ?? UInt64.random(in: 1...UInt64.max)
        self.rng = SeededGenerator(seed: actualSeed)
        self.board = IslandBoard.generate(preset: settings.boardPreset, seed: actualSeed)
        self.robberHexId = self.board.desertHexId
        self.targetVP = settings.targetVP
        self.agentSpeed = settings.agentSpeed

        let clampedSeats = Array(settings.seats.prefix(6))
        self.players = clampedSeats.enumerated().map { idx, seat in
            PlayerState(id: idx, from: seat)
        }

        self.buildings = [:]
        self.roads = [:]
        self.devDeck = DevCardType.standardDeck()
        self.devDeck.shuffle(using: &self.rng)
        self.devCardPlayedThisTurn = false
        self.lastDice = nil
        self.diceRollEventId = 0
        self.lastRollPlayerId = nil
        self.lastPayouts = []
        self.lastPayoutHexAmounts = [:]
        self.lastRobberSteal = nil
        self.robberStealEventId = 0
        self.lastDevCardPlay = nil
        self.devCardPlayEventId = 0
        self.longestRoadHolderId = nil
        self.largestArmyHolderId = nil
        self.buildToolMode = .none
        self.activeTradeOffer = nil
        self.pendingTradeReplies = []
        self.incomingAITradeOffer = nil
        self.thinkingPlayerId = nil
        self.returnToPreRollAfterRobber = false
        self.returnToPreRollAfterFreeRoads = false
        self.feed = []

        // Snake draft: 0,1,2,3, 3,2,1,0
        let forward = Array(0..<players.count)
        self.setupOrder = forward + forward.reversed()
        self.setupStepIndex = 0
        self.currentPlayerIndex = setupOrder[0]
        self.turnNumber = 0
        self.phase = .setupSettlement(round: 1)

        appendFeed(
            speakerName: language.t("海岛领航员", "Harbor Master"),
            category: .system,
            message: language.t(
                "新海岛航程开启！目标 \(targetVP) 胜利点。请按蛇形顺序放置初始据点与道路。",
                "A new island expedition begins! First to \(targetVP) VP wins. Place starting outposts and roads in snake order."
            )
        )
    }

    // MARK: - Legal Move Queries

    public func legalSetupSettlementVertices() -> [Int] {
        board.vertices.compactMap { v in
            guard buildings[v.id] == nil else { return nil }
            let blockedByNeighbor = v.adjacentVertexIds.contains { buildings[$0] != nil }
            return blockedByNeighbor ? nil : v.id
        }
    }

    public func legalSetupRoadEdges(from vertexId: Int) -> [Int] {
        board.vertices[vertexId].adjacentEdgeIds.filter { roads[$0] == nil }
    }

    public func legalRoadEdges(for playerId: Int) -> [Int] {
        guard players[playerId].roadsBuilt < BuildCost.maxRoads else { return [] }
        return board.edges.compactMap { edge in
            guard roads[edge.id] == nil else { return nil }
            if canConnectRoad(at: edge.v1, for: playerId) || canConnectRoad(at: edge.v2, for: playerId) {
                return edge.id
            }
            return nil
        }
    }

    private func canConnectRoad(at vertexId: Int, for playerId: Int) -> Bool {
        if let b = buildings[vertexId] {
            return b.playerId == playerId
        }
        return board.vertices[vertexId].adjacentEdgeIds.contains { roads[$0] == playerId }
    }

    public func legalSettlementVertices(for playerId: Int) -> [Int] {
        guard players[playerId].settlementsBuilt < BuildCost.maxSettlements else { return [] }
        return board.vertices.compactMap { v in
            guard buildings[v.id] == nil else { return nil }
            if v.adjacentVertexIds.contains(where: { buildings[$0] != nil }) { return nil }
            let connectedByOwnRoad = v.adjacentEdgeIds.contains { roads[$0] == playerId }
            return connectedByOwnRoad ? v.id : nil
        }
    }

    public func legalCityVertices(for playerId: Int) -> [Int] {
        guard players[playerId].citiesBuilt < BuildCost.maxCities else { return [] }
        return buildings.compactMap { vid, b in
            (b.playerId == playerId && b.kind == .settlement) ? vid : nil
        }.sorted()
    }

    public func legalRobberHexes() -> [Int] {
        board.hexes.map(\.id).filter { $0 != robberHexId }
    }

    public func robberVictims(on hexId: Int, excluding thiefId: Int) -> [Int] {
        var victims: Set<Int> = []
        for vid in board.hexes[hexId].vertexIds {
            if let b = buildings[vid], b.playerId != thiefId, players[b.playerId].totalResourceCount > 0 {
                victims.insert(b.playerId)
            }
        }
        return Array(victims).sorted()
    }

    public func canPlayDevCard(_ card: OwnedDevCard, by playerId: Int) -> Bool {
        guard playerId == currentPlayerIndex else { return false }
        guard !devCardPlayedThisTurn else { return false }
        guard !card.played, card.type != .victoryPoint, card.purchasedTurn < turnNumber else { return false }
        switch phase {
        case .preRoll:
            return card.type == .knight // Official rule allows playing Knight (or any progress card) pre-roll; Knight is classic
        case .mainActions:
            if card.type == .roadBuilding {
                return !legalRoadEdges(for: playerId).isEmpty
            }
            return true
        default:
            return false
        }
    }

    // MARK: - Setup Actions

    @discardableResult
    public func placeSetupSettlement(vertexId: Int) -> Bool {
        guard case .setupSettlement(let round) = phase else { return false }
        guard legalSetupSettlementVertices().contains(vertexId) else { return false }

        let pid = currentPlayerIndex
        buildings[vertexId] = PlacedBuilding(playerId: pid, kind: .settlement)
        players[pid].settlementsBuilt += 1
        triggerSound(.woodBuild)

        // Second settlement grants starting resources from all adjacent non-desert hexes
        if round == 2 {
            var granted: [ResourceType: Int] = [:]
            for hid in board.vertices[vertexId].adjacentHexIds {
                if let res = board.hexes[hid].terrain.resource {
                    players[pid].resources[res, default: 0] += 1
                    granted[res, default: 0] += 1
                }
            }
            let summary = formatResourceBundle(granted)
            appendFeed(
                speakerId: pid,
                speakerName: players[pid].name,
                speakerColor: players[pid].color,
                category: .build,
                message: language.t(
                    "建立了第 2 座据点，获得起始物资：\(summary.isEmpty ? "无" : summary)。",
                    "Founded 2nd outpost and collected starting resources: \(summary.isEmpty ? "None" : summary)."
                )
            )
        } else {
            appendFeed(
                speakerId: pid,
                speakerName: players[pid].name,
                speakerColor: players[pid].color,
                category: .build,
                message: language.t("建立了第 1 座初始据点。", "Founded 1st starting outpost.")
            )
        }

        phase = .setupRoad(round: round, anchorVertexId: vertexId)
        return true
    }

    @discardableResult
    public func placeSetupRoad(edgeId: Int) -> Bool {
        guard case .setupRoad(_, let anchorVertexId) = phase else { return false }
        guard legalSetupRoadEdges(from: anchorVertexId).contains(edgeId) else { return false }

        let pid = currentPlayerIndex
        roads[edgeId] = pid
        players[pid].roadsBuilt += 1
        recalculateLongestRoads()
        triggerSound(.woodTap)

        setupStepIndex += 1
        if setupStepIndex >= setupOrder.count {
            currentPlayerIndex = 0
            turnNumber = 1
            devCardPlayedThisTurn = false
            phase = .preRoll
            appendFeed(
                speakerName: language.t("海岛领航员", "Harbor Master"),
                category: .system,
                message: language.t(
                    "所有初始据点就绪！第 1 回合开始，轮到 \(players[0].name) 掷骰。",
                    "All starting outposts placed! Turn 1 begins — \(players[0].name) to roll."
                )
            )
        } else {
            currentPlayerIndex = setupOrder[setupStepIndex]
            let nextRound = setupStepIndex < players.count ? 1 : 2
            phase = .setupSettlement(round: nextRound)
        }
        return true
    }

    // MARK: - Dice Roll & Production

    @discardableResult
    public func rollDice(forcedRoll: (Int, Int)? = nil) -> (Int, Int)? {
        guard phase == .preRoll else { return nil }
        let d1 = forcedRoll?.0 ?? Int.random(in: 1...6, using: &rng)
        let d2 = forcedRoll?.1 ?? Int.random(in: 1...6, using: &rng)
        let total = d1 + d2
        let pid = currentPlayerIndex
        lastDice = (d1, d2)
        lastRollPlayerId = pid
        lastPayouts = []
        lastPayoutHexAmounts = [:]
        lastRobberSteal = nil
        buildToolMode = .none
        triggerSound(.diceRoll)

        if total == 7 {
            diceRollEventId += 1
            appendFeed(
                speakerId: pid,
                speakerName: players[pid].name,
                speakerColor: players[pid].color,
                category: .robber,
                message: language.t(
                    "掷出了 7 点（\(d1)+\(d2)）！海盗出没！手牌超过 7 张的玩家须弃掉一半。",
                    "Rolled 7 (\(d1)+\(d2))! The Bandit stirs! Players with >7 cards must discard half."
                )
            )
            triggerSound(.robberHorn)
            returnToPreRollAfterRobber = false
            var mustDiscard: [Int] = []
            for offset in 0..<players.count {
                let idx = (currentPlayerIndex + offset) % players.count
                if players[idx].totalResourceCount > 7 {
                    mustDiscard.append(idx)
                }
            }
            if !mustDiscard.isEmpty {
                phase = .discarding(pendingPlayerIds: mustDiscard)
            } else {
                phase = .movingRobber
            }
            return (d1, d2)
        }

        // Standard resource production
        var payoutsByPlayer: [Int: [ResourceType: Int]] = [:]
        var hexAmounts: [Int: Int] = [:]
        for hex in board.hexes where hex.numberToken == total && hex.id != robberHexId {
            guard let res = hex.terrain.resource else { continue }
            for vid in hex.vertexIds {
                guard let b = buildings[vid] else { continue }
                let amount = b.kind == .city ? 2 : 1
                players[b.playerId].resources[res, default: 0] += amount
                payoutsByPlayer[b.playerId, default: [:]][res, default: 0] += amount
                hexAmounts[hex.id, default: 0] += amount
            }
        }

        var events: [RollPayoutEvent] = []
        for (pId, bundle) in payoutsByPlayer.sorted(by: { $0.key < $1.key }) {
            for res in ResourceType.allCases {
                if let amt = bundle[res], amt > 0 {
                    events.append(RollPayoutEvent(playerId: pId, resource: res, amount: amt))
                }
            }
        }
        lastPayouts = events
        lastPayoutHexAmounts = hexAmounts
        diceRollEventId += 1

        let payoutSummary: String
        if payoutsByPlayer.isEmpty {
            payoutSummary = language.t("本轮无产出。", "No resources yielded.")
        } else {
            payoutSummary = payoutsByPlayer
                .sorted(by: { $0.key < $1.key })
                .map { pId, bundle in "\(players[pId].name) +\(formatResourceBundle(bundle))" }
                .joined(separator: " · ")
        }

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .dice,
            message: language.t(
                "掷出 \(total) 点（\(d1)+\(d2)）：\(payoutSummary)",
                "Rolled \(total) (\(d1)+\(d2)): \(payoutSummary)"
            )
        )

        phase = .mainActions
        return (d1, d2)
    }

    // MARK: - Discarding & Robber

    @discardableResult
    public func submitDiscard(playerId: Int, cards: [ResourceType: Int]) -> Bool {
        guard case .discarding(var pending) = phase else { return false }
        guard pending.first == playerId else { return false }

        let requiredCount = players[playerId].totalResourceCount / 2
        let submittedTotal = cards.values.reduce(0, +)
        guard submittedTotal == requiredCount else { return false }
        for (res, amt) in cards {
            guard amt >= 0, players[playerId].count(of: res) >= amt else { return false }
        }

        for (res, amt) in cards where amt > 0 {
            players[playerId].resources[res, default: 0] -= amt
        }

        appendFeed(
            speakerId: playerId,
            speakerName: players[playerId].name,
            speakerColor: players[playerId].color,
            category: .robber,
            message: language.t(
                "弃掉了 \(requiredCount) 张资源牌（\(formatResourceBundle(cards))）。",
                "Discarded \(requiredCount) cards (\(formatResourceBundle(cards)))."
            )
        )

        pending.removeFirst()
        if pending.isEmpty {
            phase = .movingRobber
        } else {
            phase = .discarding(pendingPlayerIds: pending)
        }
        return true
    }

    @discardableResult
    public func moveRobber(to hexId: Int) -> Bool {
        guard phase == .movingRobber else { return false }
        guard legalRobberHexes().contains(hexId) else { return false }

        robberHexId = hexId
        triggerSound(.woodTap)
        let pid = currentPlayerIndex
        let hex = board.hexes[hexId]
        let tokenStr = hex.numberToken.map { " (\($0))" } ?? ""

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .robber,
            message: language.t(
                "将海盗移至 \(hex.terrain.name(language))\(tokenStr)。",
                "Moved the Bandit to \(hex.terrain.name(language))\(tokenStr)."
            )
        )

        let victims = robberVictims(on: hexId, excluding: pid)
        if victims.isEmpty {
            lastRobberSteal = RobberStealEvent(thiefId: pid, victimId: nil, stolenResource: nil, hexId: hexId)
            robberStealEventId += 1
            resumePhaseAfterRobber()
        } else if victims.count == 1 {
            stealRandomCard(thiefId: pid, victimId: victims[0], hexId: hexId)
            resumePhaseAfterRobber()
        } else {
            phase = .choosingRobberVictim(candidates: victims)
        }
        return true
    }

    @discardableResult
    public func stealResource(from victimId: Int) -> Bool {
        guard case .choosingRobberVictim(let candidates) = phase else { return false }
        guard candidates.contains(victimId) else { return false }
        stealRandomCard(thiefId: currentPlayerIndex, victimId: victimId, hexId: robberHexId)
        resumePhaseAfterRobber()
        return true
    }

    private func stealRandomCard(thiefId: Int, victimId: Int, hexId: Int) {
        var pool: [ResourceType] = []
        for res in ResourceType.allCases {
            let c = players[victimId].count(of: res)
            if c > 0 { pool += Array(repeating: res, count: c) }
        }
        guard !pool.isEmpty else {
            lastRobberSteal = RobberStealEvent(thiefId: thiefId, victimId: nil, stolenResource: nil, hexId: hexId)
            robberStealEventId += 1
            return
        }
        let idx = Int.random(in: 0..<pool.count, using: &rng)
        let stolen = pool[idx]
        players[victimId].resources[stolen, default: 0] -= 1
        players[thiefId].resources[stolen, default: 0] += 1
        triggerSound(.cardFlick)

        lastRobberSteal = RobberStealEvent(thiefId: thiefId, victimId: victimId, stolenResource: stolen, hexId: hexId)
        robberStealEventId += 1

        let thief = players[thiefId]
        let victim = players[victimId]
        let revealCard = thief.isHuman || victim.isHuman
        let cardTextZh = revealCard ? "1 张 \(stolen.emoji)\(stolen.name(.zh))" : "1 张 🃏暗牌"
        let cardTextEn = revealCard ? "1 \(stolen.emoji)\(stolen.name(.en))" : "1 🃏card"

        appendFeed(
            speakerId: thiefId,
            speakerName: thief.name,
            speakerColor: thief.color,
            category: .robber,
            message: language.t(
                "🏴‍☠️ \(thief.name) 从 \(victim.name) 手中抽走了 \(cardTextZh)！",
                "🏴‍☠️ \(thief.name) stole \(cardTextEn) from \(victim.name)!"
            )
        )
    }

    private func resumePhaseAfterRobber() {
        if returnToPreRollAfterRobber {
            returnToPreRollAfterRobber = false
            phase = .preRoll
        } else {
            phase = .mainActions
        }
        checkVictory()
    }

    // MARK: - Building Actions

    @discardableResult
    public func buildRoad(edgeId: Int, free: Bool = false) -> Bool {
        let pid = currentPlayerIndex
        if free {
            guard case .roadBuildingFree(let remaining) = phase else { return false }
            guard legalRoadEdges(for: pid).contains(edgeId) else { return false }
            roads[edgeId] = pid
            players[pid].roadsBuilt += 1
            recalculateLongestRoads()
            triggerSound(.woodBuild)

            appendFeed(
                speakerId: pid,
                speakerName: players[pid].name,
                speakerColor: players[pid].color,
                category: .build,
                message: language.t("使用拓路令修建了免费道路。", "Built a free road via Road Charter.")
            )

            let nextRemaining = remaining - 1
            if nextRemaining <= 0 || legalRoadEdges(for: pid).isEmpty {
                phase = returnToPreRollAfterFreeRoads ? .preRoll : .mainActions
                returnToPreRollAfterFreeRoads = false
            } else {
                phase = .roadBuildingFree(remaining: nextRemaining)
            }
            checkVictory()
            return true
        }

        guard phase == .mainActions else { return false }
        guard players[pid].canAfford(BuildCost.road) else { return false }
        guard legalRoadEdges(for: pid).contains(edgeId) else { return false }

        spend(BuildCost.road, from: pid)
        roads[edgeId] = pid
        players[pid].roadsBuilt += 1
        buildToolMode = .none
        recalculateLongestRoads()
        triggerSound(.woodBuild)

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .build,
            message: language.t(
                "修建了 1 条道路（最长连续道路：\(players[pid].longestRoadLength)）。",
                "Built a road (longest route: \(players[pid].longestRoadLength))."
            )
        )
        checkVictory()
        return true
    }

    @discardableResult
    public func buildSettlement(vertexId: Int) -> Bool {
        guard phase == .mainActions else { return false }
        let pid = currentPlayerIndex
        guard players[pid].canAfford(BuildCost.settlement) else { return false }
        guard legalSettlementVertices(for: pid).contains(vertexId) else { return false }

        spend(BuildCost.settlement, from: pid)
        buildings[vertexId] = PlacedBuilding(playerId: pid, kind: .settlement)
        players[pid].settlementsBuilt += 1
        buildToolMode = .none
        recalculateLongestRoads() // Building on an opponent's road can split their Longest Route!
        triggerSound(.woodBuild)

        let harborNote: String
        if let h = board.vertices[vertexId].harbor {
            harborNote = language.t(" 并解锁了 \(h.label(language))！", " and unlocked \(h.label(language))!")
        } else {
            harborNote = "。"
        }

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .build,
            message: language.t("建造了 1 座新据点\(harborNote)", "Built a new Outpost\(harborNote)")
        )
        checkVictory()
        return true
    }

    @discardableResult
    public func buildCity(vertexId: Int) -> Bool {
        guard phase == .mainActions else { return false }
        let pid = currentPlayerIndex
        guard players[pid].canAfford(BuildCost.city) else { return false }
        guard legalCityVertices(for: pid).contains(vertexId) else { return false }

        spend(BuildCost.city, from: pid)
        buildings[vertexId] = PlacedBuilding(playerId: pid, kind: .city)
        players[pid].settlementsBuilt -= 1
        players[pid].citiesBuilt += 1
        buildToolMode = .none
        triggerSound(.cityUpgrade)

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .build,
            message: language.t("将据点升级为宏伟城堡（产出翻倍，+1 分）！", "Upgraded an Outpost into a Citadel (2x yield, +1 VP)!")
        )
        checkVictory()
        return true
    }

    @discardableResult
    public func buyDevCard() -> DevCardType? {
        guard phase == .mainActions else { return nil }
        let pid = currentPlayerIndex
        guard !devDeck.isEmpty, players[pid].canAfford(BuildCost.devCard) else { return nil }

        spend(BuildCost.devCard, from: pid)
        let drawn = devDeck.removeLast()
        players[pid].devCards.append(OwnedDevCard(type: drawn, purchasedTurn: turnNumber))
        buildToolMode = .none
        triggerSound(.cardFlick)

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .devCard,
            message: language.t(
                "购买了 1 张进步卡（牌库余 \(devDeck.count) 张）。",
                "Purchased a Progress Card (\(devDeck.count) left in deck)."
            )
        )
        checkVictory()
        return drawn
    }

    // MARK: - Playing Progress Cards

    @discardableResult
    public func playKnight(cardId: UUID? = nil) -> Bool {
        let pid = currentPlayerIndex
        guard let idx = findPlayableCardIndex(type: .knight, cardId: cardId, for: pid) else { return false }

        let prevArmyHolder = largestArmyHolderId
        players[pid].devCards[idx].played = true
        players[pid].knightsPlayed += 1
        devCardPlayedThisTurn = true
        buildToolMode = .none
        returnToPreRollAfterRobber = (phase == .preRoll)
        recalculateLargestArmy()
        let claimedArmy = (largestArmyHolderId == pid && prevArmyHolder != pid)
        triggerSound(.robberHorn)

        let kCount = players[pid].knightsPlayed
        lastDevCardPlay = DevCardPlayEvent(
            playerId: pid,
            cardType: .knight,
            detailZh: claimedArmy ? "累计 \(kCount) 名卫兵 · 👑 夺得最大卫队 (+2 VP)！" : "累计 \(kCount) 名卫兵 · 即将调动海盗",
            detailEn: claimedArmy ? "\(kCount) Guards · 👑 Claimed Largest Guard (+2 VP)!" : "\(kCount) Guards · Relocating Bandit",
            claimedLargestArmy: claimedArmy
        )
        devCardPlayEventId += 1

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .devCard,
            message: language.t(
                "打出了【巡岛卫兵】（累计 \(kCount) 名），准备调动海盗。",
                "Played [Island Guard] (\(kCount) total) to relocate the Bandit."
            )
        )

        phase = .movingRobber
        checkVictory()
        return true
    }

    @discardableResult
    public func playRoadBuilding(cardId: UUID? = nil) -> Bool {
        let pid = currentPlayerIndex
        guard phase == .mainActions else { return false }
        guard let idx = findPlayableCardIndex(type: .roadBuilding, cardId: cardId, for: pid) else { return false }
        let remainingAllowance = min(2, BuildCost.maxRoads - players[pid].roadsBuilt)
        guard remainingAllowance > 0, !legalRoadEdges(for: pid).isEmpty else { return false }

        players[pid].devCards[idx].played = true
        devCardPlayedThisTurn = true
        buildToolMode = .none
        returnToPreRollAfterFreeRoads = false
        triggerSound(.cardFlick)

        lastDevCardPlay = DevCardPlayEvent(
            playerId: pid,
            cardType: .roadBuilding,
            detailZh: "免费修建 \(remainingAllowance) 条道路！",
            detailEn: "Build \(remainingAllowance) Free Roads!",
            totalGainCount: remainingAllowance
        )
        devCardPlayEventId += 1

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .devCard,
            message: language.t("打出了【拓路令】，可免费修建 \(remainingAllowance) 条道路！",
                                "Played [Road Charter] — build \(remainingAllowance) free roads!")
        )
        phase = .roadBuildingFree(remaining: remainingAllowance)
        return true
    }

    @discardableResult
    public func playYearOfPlenty(first: ResourceType, second: ResourceType, cardId: UUID? = nil) -> Bool {
        let pid = currentPlayerIndex
        guard phase == .mainActions else { return false }
        guard let idx = findPlayableCardIndex(type: .yearOfPlenty, cardId: cardId, for: pid) else { return false }

        players[pid].devCards[idx].played = true
        devCardPlayedThisTurn = true
        players[pid].resources[first, default: 0] += 1
        players[pid].resources[second, default: 0] += 1
        buildToolMode = .none
        triggerSound(.harborChime)

        lastDevCardPlay = DevCardPlayEvent(
            playerId: pid,
            cardType: .yearOfPlenty,
            detailZh: "免费领取 \(first.emoji)\(first.name(.zh)) + \(second.emoji)\(second.name(.zh))！",
            detailEn: "Claimed \(first.emoji)\(first.name(.en)) + \(second.emoji)\(second.name(.en))!",
            affectedResource: first,
            secondaryResource: second,
            totalGainCount: 2
        )
        devCardPlayEventId += 1

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .devCard,
            message: language.t(
                "打出了【丰年恩赐】，领取了 \(first.emoji)\(first.name(language)) 与 \(second.emoji)\(second.name(language))！",
                "Played [Harvest Bounty] and claimed \(first.emoji)\(first.name(language)) & \(second.emoji)\(second.name(language))!"
            )
        )
        return true
    }

    @discardableResult
    public func playMonopoly(resource: ResourceType, cardId: UUID? = nil) -> Bool {
        let pid = currentPlayerIndex
        guard phase == .mainActions else { return false }
        guard let idx = findPlayableCardIndex(type: .monopoly, cardId: cardId, for: pid) else { return false }

        players[pid].devCards[idx].played = true
        devCardPlayedThisTurn = true
        var totalClaimed = 0
        var losses: [Int: Int] = [:]
        for otherId in players.indices where otherId != pid {
            let amt = players[otherId].count(of: resource)
            if amt > 0 {
                players[otherId].resources[resource] = 0
                players[pid].resources[resource, default: 0] += amt
                totalClaimed += amt
                losses[otherId] = amt
            }
        }
        buildToolMode = .none
        triggerSound(.harborChime)

        let lossTextZh = losses.sorted(by: { $0.key < $1.key }).map { "\(players[$0.key].name) -\($0.value)" }.joined(separator: " · ")
        let lossTextEn = losses.sorted(by: { $0.key < $1.key }).map { "\(players[$0.key].name) -\($0.value)" }.joined(separator: " · ")
        lastDevCardPlay = DevCardPlayEvent(
            playerId: pid,
            cardType: .monopoly,
            detailZh: totalClaimed > 0
                ? "征收全岛 \(resource.emoji)\(resource.name(.zh)) 共 +\(totalClaimed) 张（\(lossTextZh)）"
                : "征收全岛 \(resource.emoji)\(resource.name(.zh))（对手手中暂无）",
            detailEn: totalClaimed > 0
                ? "Claimed +\(totalClaimed) \(resource.emoji)\(resource.name(.en)) (\(lossTextEn))"
                : "Decreed \(resource.emoji)\(resource.name(.en)) (none held by rivals)",
            affectedResource: resource,
            totalGainCount: totalClaimed,
            victimLosses: losses
        )
        devCardPlayEventId += 1

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .devCard,
            message: language.t(
                "打出了【商贸独占】，宣布征收全岛 \(resource.emoji)\(resource.name(language))，共获得 \(totalClaimed) 张\(losses.isEmpty ? "" : "（\(lossTextZh)）")！",
                "Played [Trade Decree] on \(resource.emoji)\(resource.name(language)), claiming \(totalClaimed) cards\(losses.isEmpty ? "" : " (\(lossTextEn))")!"
            )
        )
        return true
    }

    private func findPlayableCardIndex(type: DevCardType, cardId: UUID?, for playerId: Int) -> Int? {
        players[playerId].devCards.firstIndex { card in
            if let cardId, card.id != cardId { return false }
            return card.type == type && canPlayDevCard(card, by: playerId)
        }
    }

    // MARK: - Bank & Player Trading

    @discardableResult
    public func executeBankTrade(give: ResourceType, receive: ResourceType) -> Bool {
        guard phase == .mainActions, give != receive else { return false }
        let pid = currentPlayerIndex
        let rate = bestBankTradeRate(for: pid, giving: give)
        guard players[pid].count(of: give) >= rate else { return false }

        players[pid].resources[give, default: 0] -= rate
        players[pid].resources[receive, default: 0] += 1
        triggerSound(.harborChime)

        appendFeed(
            speakerId: pid,
            speakerName: players[pid].name,
            speakerColor: players[pid].color,
            category: .trade,
            message: language.t(
                "通过港口/银行以 \(rate):1 用 \(rate)\(give.emoji) 换取 1\(receive.emoji)。",
                "Traded \(rate)\(give.emoji) for 1\(receive.emoji) with the Harbor Bank (\(rate):1)."
            )
        )
        return true
    }

    @discardableResult
    public func executePlayerTrade(
        from fromId: Int,
        to toId: Int,
        offering: [ResourceType: Int],
        requesting: [ResourceType: Int]
    ) -> Bool {
        guard phase == .mainActions, fromId != toId else { return false }
        guard fromId == currentPlayerIndex || toId == currentPlayerIndex else { return false }
        let cleanOffer = offering.filter { $0.value > 0 }
        let cleanReq = requesting.filter { $0.value > 0 }
        guard !cleanOffer.isEmpty, !cleanReq.isEmpty else { return false }
        guard players[fromId].canAfford(cleanOffer), players[toId].canAfford(cleanReq) else { return false }

        for (res, amt) in cleanOffer {
            players[fromId].resources[res, default: 0] -= amt
            players[toId].resources[res, default: 0] += amt
        }
        for (res, amt) in cleanReq {
            players[toId].resources[res, default: 0] -= amt
            players[fromId].resources[res, default: 0] += amt
        }
        triggerSound(.harborChime)

        appendFeed(
            speakerId: fromId,
            speakerName: players[fromId].name,
            speakerColor: players[fromId].color,
            category: .trade,
            message: language.t(
                "与 \(players[toId].name) 达成交易：给出 \(formatResourceBundle(cleanOffer)) ⇄ 换回 \(formatResourceBundle(cleanReq))。",
                "Completed trade with \(players[toId].name): gave \(formatResourceBundle(cleanOffer)) ⇄ received \(formatResourceBundle(cleanReq))."
            )
        )
        return true
    }

    // MARK: - Turn Progression

    @discardableResult
    public func endTurn() -> Bool {
        guard phase == .mainActions else { return false }
        buildToolMode = .none
        activeTradeOffer = nil
        pendingTradeReplies = []
        incomingAITradeOffer = nil
        devCardPlayedThisTurn = false
        lastPayouts = []
        lastDevCardPlay = nil

        currentPlayerIndex = (currentPlayerIndex + 1) % players.count
        turnNumber += 1
        phase = .preRoll
        return true
    }

    // MARK: - Longest Road & Largest Army

    public func recalculateLongestRoads() {
        for pid in players.indices {
            players[pid].longestRoadLength = computeLongestRoadLength(for: pid)
        }

        let maxLen = players.map(\.longestRoadLength).max() ?? 0
        if maxLen < 5 {
            longestRoadHolderId = nil
            return
        }

        if let currentHolder = longestRoadHolderId {
            let holderLen = players[currentHolder].longestRoadLength
            if holderLen >= 5 && holderLen >= maxLen {
                return // Current holder keeps it on ties
            }
            let leaders = players.indices.filter { players[$0].longestRoadLength == maxLen }
            if leaders.count == 1 {
                let newHolder = leaders[0]
                if newHolder != currentHolder {
                    longestRoadHolderId = newHolder
                    announceAward(
                        playerId: newHolder,
                        title: language.t("最长商道 (+2 分)", "Longest Trade Route (+2 VP)")
                    )
                }
            } else if holderLen < 5 {
                longestRoadHolderId = nil
            }
        } else {
            let leaders = players.indices.filter { players[$0].longestRoadLength == maxLen }
            if leaders.count == 1 {
                let newHolder = leaders[0]
                longestRoadHolderId = newHolder
                announceAward(
                    playerId: newHolder,
                    title: language.t("最长商道 (+2 分)", "Longest Trade Route (+2 VP)")
                )
            }
        }
    }

    public func computeLongestRoadLength(for playerId: Int) -> Int {
        var adj: [Int: [(edgeId: Int, neighbor: Int)]] = [:]
        var touchedVertices: Set<Int> = []
        for (eid, owner) in roads where owner == playerId {
            let e = board.edges[eid]
            adj[e.v1, default: []].append((eid, e.v2))
            adj[e.v2, default: []].append((eid, e.v1))
            touchedVertices.insert(e.v1)
            touchedVertices.insert(e.v2)
        }
        guard !touchedVertices.isEmpty else { return 0 }

        var best = 0
        var usedEdges: Set<Int> = []

        func dfs(vertex: Int, isStart: Bool) -> Int {
            if !isStart, let b = buildings[vertex], b.playerId != playerId {
                return 0 // Opponent's settlement/city splits road continuity
            }
            var localBest = 0
            for link in adj[vertex] ?? [] {
                if usedEdges.contains(link.edgeId) { continue }
                usedEdges.insert(link.edgeId)
                let length = 1 + dfs(vertex: link.neighbor, isStart: false)
                if length > localBest { localBest = length }
                usedEdges.remove(link.edgeId)
            }
            return localBest
        }

        for startVertex in touchedVertices {
            let len = dfs(vertex: startVertex, isStart: true)
            if len > best { best = len }
        }
        return best
    }

    private func recalculateLargestArmy() {
        let maxKnights = players.map(\.knightsPlayed).max() ?? 0
        guard maxKnights >= 3 else { return }

        if let holder = largestArmyHolderId {
            let holderCount = players[holder].knightsPlayed
            if maxKnights > holderCount {
                if let newHolder = players.indices.first(where: { players[$0].knightsPlayed == maxKnights }) {
                    largestArmyHolderId = newHolder
                    announceAward(
                        playerId: newHolder,
                        title: language.t("最大卫队 (+2 分)", "Largest Guard (+2 VP)")
                    )
                }
            }
        } else {
            let leaders = players.indices.filter { players[$0].knightsPlayed == maxKnights }
            if leaders.count == 1 {
                largestArmyHolderId = leaders[0]
                announceAward(
                    playerId: leaders[0],
                    title: language.t("最大卫队 (+2 分)", "Largest Guard (+2 VP)")
                )
            }
        }
    }

    private func announceAward(playerId: Int, title: String) {
        triggerSound(.victory)
        appendFeed(
            speakerId: playerId,
            speakerName: players[playerId].name,
            speakerColor: players[playerId].color,
            category: .system,
            message: language.t("荣膺【\(title)】！", "Claimed [\(title)]!")
        )
    }

    // MARK: - Victory & Helpers

    private func checkVictory() {
        guard !isGameOver else { return }
        let pid = currentPlayerIndex
        if totalVP(for: pid) >= targetVP {
            phase = .gameOver(winnerId: pid)
            thinkingPlayerId = nil
            incomingAITradeOffer = nil
            triggerSound(.victory)
            appendFeed(
                speakerId: pid,
                speakerName: players[pid].name,
                speakerColor: players[pid].color,
                category: .victory,
                message: language.t(
                    "率先达到 \(totalVP(for: pid)) 胜利点，赢得本局海岛霸主桂冠！",
                    "Reached \(totalVP(for: pid)) Victory Points and won IsleCraft!"
                )
            )
        }
    }

    private func spend(_ cost: [ResourceType: Int], from playerId: Int) {
        for (res, amt) in cost {
            players[playerId].resources[res, default: 0] -= amt
        }
    }

    public func appendAgentDialogue(
        playerId: Int,
        dialogue: String,
        thoughtProcess: String? = nil,
        usedLLM: Bool = false
    ) {
        let trimmed = dialogue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let p = players[playerId]
        appendFeed(
            speakerId: playerId,
            speakerName: p.name,
            speakerColor: p.color,
            category: .agentTalk,
            message: trimmed,
            thoughtProcess: thoughtProcess,
            usedLLM: usedLLM
        )
    }

    public func appendFeed(
        speakerId: Int? = nil,
        speakerName: String,
        speakerColor: PlayerColor? = nil,
        category: FeedCategory,
        message: String,
        thoughtProcess: String? = nil,
        usedLLM: Bool = false
    ) {
        let entry = FeedEntry(
            turn: turnNumber,
            speakerId: speakerId,
            speakerName: speakerName,
            speakerColor: speakerColor,
            category: category,
            message: message,
            thoughtProcess: thoughtProcess,
            usedLLM: usedLLM
        )
        feed.insert(entry, at: 0)
        if feed.count > 120 {
            feed.removeLast(feed.count - 120)
        }
    }

    public func formatResourceBundle(_ bundle: [ResourceType: Int]) -> String {
        ResourceType.allCases.compactMap { res in
            guard let count = bundle[res], count > 0 else { return nil }
            return "\(count)\(res.emoji)"
        }.joined(separator: " ")
    }

    private func triggerSound(_ effect: IsleSoundEffect) {
        guard soundEnabled else { return }
        onSoundEffect?(effect)
    }

    // MARK: - Internal Test Helpers

    internal func grantTestDevCard(_ card: OwnedDevCard, to playerId: Int) {
        guard players.indices.contains(playerId) else { return }
        players[playerId].devCards.append(card)
    }

    internal func setTestResource(_ resource: ResourceType, count: Int, for playerId: Int) {
        guard players.indices.contains(playerId) else { return }
        players[playerId].resources[resource] = max(0, count)
    }
}

public enum IsleSoundEffect: Sendable {
    case woodTap
    case woodBuild
    case cityUpgrade
    case diceRoll
    case cardFlick
    case harborChime
    case robberHorn
    case victory
    case softError
}
