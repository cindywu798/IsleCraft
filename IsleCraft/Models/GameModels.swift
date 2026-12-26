import Foundation
import SwiftUI

// MARK: - Localization

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case zh = "zh"
    case en = "en"

    public static var systemDefault: AppLanguage {
        if let first = Locale.preferredLanguages.first, first.lowercased().hasPrefix("zh") {
            return .zh
        }
        return .en
    }

    public func t(_ zh: String, _ en: String) -> String {
        self == .zh ? zh : en
    }
}

// MARK: - Resources & Terrain

public enum ResourceType: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case wood
    case brick
    case wool
    case grain
    case ore

    public var id: String { rawValue }

    public var emoji: String {
        switch self {
        case .wood: return "🌲"
        case .brick: return "🧱"
        case .wool: return "🐑"
        case .grain: return "🌾"
        case .ore: return "⛰️"
        }
    }

    public var symbolName: String {
        switch self {
        case .wood: return "tree.fill"
        case .brick: return "square.grid.3x2.fill"
        case .wool: return "cloud.fill"
        case .grain: return "leaf.fill"
        case .ore: return "mountain.2.fill"
        }
    }

    public func name(_ lang: AppLanguage) -> String {
        switch self {
        case .wood: return lang.t("木材", "Wood")
        case .brick: return lang.t("砖土", "Brick")
        case .wool: return lang.t("羊毛", "Wool")
        case .grain: return lang.t("谷物", "Grain")
        case .ore: return lang.t("矿石", "Ore")
        }
    }

    public var cardColor: Color {
        switch self {
        case .wood: return Color(red: 0.11, green: 0.44, blue: 0.24)
        case .brick: return Color(red: 0.76, green: 0.26, blue: 0.16)
        case .wool: return Color(red: 0.39, green: 0.67, blue: 0.22)
        case .grain: return Color(red: 0.85, green: 0.60, blue: 0.10)
        case .ore: return Color(red: 0.32, green: 0.40, blue: 0.54)
        }
    }

    public var cardGradientTop: Color {
        switch self {
        case .wood: return Color(red: 0.16, green: 0.54, blue: 0.31)
        case .brick: return Color(red: 0.85, green: 0.35, blue: 0.22)
        case .wool: return Color(red: 0.48, green: 0.76, blue: 0.29)
        case .grain: return Color(red: 0.93, green: 0.71, blue: 0.18)
        case .ore: return Color(red: 0.42, green: 0.51, blue: 0.66)
        }
    }

    public var cardGradientBottom: Color {
        switch self {
        case .wood: return Color(red: 0.08, green: 0.33, blue: 0.18)
        case .brick: return Color(red: 0.62, green: 0.20, blue: 0.12)
        case .wool: return Color(red: 0.30, green: 0.54, blue: 0.17)
        case .grain: return Color(red: 0.74, green: 0.49, blue: 0.08)
        case .ore: return Color(red: 0.25, green: 0.31, blue: 0.44)
        }
    }

    public func usageSummary(_ lang: AppLanguage) -> String {
        switch self {
        case .wood:
            return lang.t("用于：修路 (🌲🧱) · 建据点 (🌲🧱🐑🌾)", "Builds: Road (🌲🧱) · Outpost (🌲🧱🐑🌾)")
        case .brick:
            return lang.t("用于：修路 (🌲🧱) · 建据点 (🌲🧱🐑🌾)", "Builds: Road (🌲🧱) · Outpost (🌲🧱🐑🌾)")
        case .wool:
            return lang.t("用于：建据点 (🌲🧱🐑🌾) · 进步卡 (🐑🌾⛰️)", "Builds: Outpost (🌲🧱🐑🌾) · Progress Card (🐑🌾⛰️)")
        case .grain:
            return lang.t("用于：建据点 · 升城堡 (🌾×2⛰️×3) · 进步卡", "Builds: Outpost · Citadel (🌾×2⛰️×3) · Card")
        case .ore:
            return lang.t("用于：升城堡 (🌾×2⛰️×3) · 进步卡 (🐑🌾⛰️)", "Builds: Citadel (🌾×2⛰️×3) · Progress Card (🐑🌾⛰️)")
        }
    }
}

public enum TerrainType: String, CaseIterable, Codable, Hashable, Sendable {
    case forest
    case hills
    case pasture
    case fields
    case mountains
    case desert

    public var resource: ResourceType? {
        switch self {
        case .forest: return .wood
        case .hills: return .brick
        case .pasture: return .wool
        case .fields: return .grain
        case .mountains: return .ore
        case .desert: return nil
        }
    }

    public var emoji: String {
        switch self {
        case .forest: return "🌲"
        case .hills: return "🧱"
        case .pasture: return "🐑"
        case .fields: return "🌾"
        case .mountains: return "⛰️"
        case .desert: return "🏜️"
        }
    }

    public func shortTag(_ lang: AppLanguage) -> String {
        switch self {
        case .forest: return lang.t("木材", "Wood")
        case .hills: return lang.t("砖土", "Brick")
        case .pasture: return lang.t("羊毛", "Wool")
        case .fields: return lang.t("谷物", "Grain")
        case .mountains: return lang.t("矿石", "Ore")
        case .desert: return lang.t("荒漠", "Desert")
        }
    }

    public func name(_ lang: AppLanguage) -> String {
        switch self {
        case .forest: return lang.t("苍翠林地", "Timber Forest")
        case .hills: return lang.t("赤陶丘陵", "Clay Hills")
        case .pasture: return lang.t("阳光牧场", "Sunlit Pasture")
        case .fields: return lang.t("金色麦田", "Golden Fields")
        case .mountains: return lang.t("花岗矿山", "Ore Mountains")
        case .desert: return lang.t("金沙荒漠", "Sun Desert")
        }
    }
}

public enum HarborType: Codable, Hashable, Sendable {
    case generic3to1
    case specific2to1(ResourceType)

    public var rateLabel: String {
        switch self {
        case .generic3to1: return "3:1"
        case .specific2to1: return "2:1"
        }
    }

    public var resource: ResourceType? {
        switch self {
        case .generic3to1: return nil
        case .specific2to1(let r): return r
        }
    }

    public func label(_ lang: AppLanguage) -> String {
        switch self {
        case .generic3to1: return lang.t("3:1 通用港", "3:1 Any Port")
        case .specific2to1(let r): return "2:1 \(r.name(lang))"
        }
    }
}

// MARK: - Progress (Development) Cards

public enum DevCardType: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case knight
    case victoryPoint
    case roadBuilding
    case yearOfPlenty
    case monopoly

    public var id: String { rawValue }

    public var emoji: String {
        switch self {
        case .knight: return "🛡️"
        case .victoryPoint: return "🏛️"
        case .roadBuilding: return "🛤️"
        case .yearOfPlenty: return "🧺"
        case .monopoly: return "📜"
        }
    }

    public func name(_ lang: AppLanguage) -> String {
        switch self {
        case .knight: return lang.t("巡岛卫兵", "Island Guard")
        case .victoryPoint: return lang.t("海岛丰碑", "Monument (+1 VP)")
        case .roadBuilding: return lang.t("拓路令", "Road Charter")
        case .yearOfPlenty: return lang.t("丰年恩赐", "Harvest Bounty")
        case .monopoly: return lang.t("商贸独占", "Trade Decree")
        }
    }

    public func description(_ lang: AppLanguage) -> String {
        switch self {
        case .knight:
            return lang.t("移动海盗并随机抽取相邻对手 1 张资源牌，累计 3 张可获最大卫队 (+2 分)。",
                          "Move the Bandit and steal 1 random card from an adjacent rival. Play 3+ for Largest Guard (+2 VP).")
        case .victoryPoint:
            return lang.t("隐藏 +1 胜利点，达到获胜分数时自动揭示。",
                          "Grants +1 hidden Victory Point, revealed automatically upon winning.")
        case .roadBuilding:
            return lang.t("立即免费修建 2 条道路。",
                          "Immediately build 2 roads at no resource cost.")
        case .yearOfPlenty:
            return lang.t("立即从海岛银行领取任意 2 张资源牌。",
                          "Take any 2 resource cards of your choice from the bank.")
        case .monopoly:
            return lang.t("指定 1 种资源，所有对手必须交出其手牌中的全部该资源。",
                          "Name 1 resource type and claim all cards of that type from every opponent.")
        }
    }

    public static func standardDeck() -> [DevCardType] {
        var deck: [DevCardType] = []
        deck += Array(repeating: .knight, count: 14)
        deck += Array(repeating: .victoryPoint, count: 5)
        deck += Array(repeating: .roadBuilding, count: 2)
        deck += Array(repeating: .yearOfPlenty, count: 2)
        deck += Array(repeating: .monopoly, count: 2)
        return deck
    }
}

public struct OwnedDevCard: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let type: DevCardType
    public let purchasedTurn: Int
    public var played: Bool

    public init(id: UUID = UUID(), type: DevCardType, purchasedTurn: Int, played: Bool = false) {
        self.id = id
        self.type = type
        self.purchasedTurn = purchasedTurn
        self.played = played
    }
}

// MARK: - Buildings & Costs

public enum BuildingKind: String, Codable, Hashable, Sendable {
    case settlement
    case city
}

public struct PlacedBuilding: Codable, Hashable, Sendable {
    public let playerId: Int
    public var kind: BuildingKind

    public init(playerId: Int, kind: BuildingKind) {
        self.playerId = playerId
        self.kind = kind
    }
}

public enum BuildCost {
    public static let road: [ResourceType: Int] = [.wood: 1, .brick: 1]
    public static let settlement: [ResourceType: Int] = [.wood: 1, .brick: 1, .wool: 1, .grain: 1]
    public static let city: [ResourceType: Int] = [.grain: 2, .ore: 3]
    public static let devCard: [ResourceType: Int] = [.wool: 1, .grain: 1, .ore: 1]

    public static let maxRoads = 15
    public static let maxSettlements = 5
    public static let maxCities = 4
}

// MARK: - Player Colors & Agent Configuration

public enum PlayerColor: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case crimson
    case cobalt
    case emerald
    case marigold
    case amethyst
    case teal

    public var id: String { rawValue }

    public var color: Color {
        switch self {
        case .crimson: return Color(red: 0.78, green: 0.25, blue: 0.21)
        case .cobalt: return Color(red: 0.16, green: 0.42, blue: 0.72)
        case .emerald: return Color(red: 0.16, green: 0.56, blue: 0.36)
        case .marigold: return Color(red: 0.84, green: 0.58, blue: 0.12)
        case .amethyst: return Color(red: 0.52, green: 0.28, blue: 0.70)
        case .teal: return Color(red: 0.12, green: 0.56, blue: 0.62)
        }
    }

    public var lightTint: Color {
        color.opacity(0.16)
    }

    public func name(_ lang: AppLanguage) -> String {
        switch self {
        case .crimson: return lang.t("朱红", "Crimson")
        case .cobalt: return lang.t("钴蓝", "Cobalt")
        case .emerald: return lang.t("翠绿", "Emerald")
        case .marigold: return lang.t("琥珀", "Amber")
        case .amethyst: return lang.t("紫晶", "Amethyst")
        case .teal: return lang.t("青碧", "Teal")
        }
    }
}

public enum SeatControllerKind: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case human
    case localAI
    case llmAgent

    public var id: String { rawValue }

    public func label(_ lang: AppLanguage) -> String {
        switch self {
        case .human: return lang.t("真人玩家", "Human")
        case .localAI: return lang.t("本地策略 AI", "Strategy AI")
        case .llmAgent: return lang.t("大模型 Agent", "LLM Agent")
        }
    }

    public var badgeText: String {
        switch self {
        case .human: return "YOU"
        case .localAI: return "AI"
        case .llmAgent: return "LLM"
        }
    }
}

public enum AIPersona: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case roadBaron
    case harborDiplomat
    case citadelScholar
    case islandCorsair
    case expansionist
    case cardShark

    public var id: String { rawValue }

    public var avatar: String {
        switch self {
        case .roadBaron: return "🧭"
        case .harborDiplomat: return "⛵"
        case .citadelScholar: return "🦉"
        case .islandCorsair: return "🏴‍☠️"
        case .expansionist: return "🏗️"
        case .cardShark: return "🃏"
        }
    }

    public func defaultName(_ lang: AppLanguage) -> String {
        switch self {
        case .roadBaron: return lang.t("奥托男爵", "Baron Otto")
        case .harborDiplomat: return lang.t("伊索尔德夫人", "Lady Isolde")
        case .citadelScholar: return lang.t("魏学士", "Scholar Wei")
        case .islandCorsair: return lang.t("玛拉船长", "Captain Mara")
        case .expansionist: return lang.t("凯工匠", "Artisan Kai")
        case .cardShark: return lang.t("林公爵", "Duchess Lin")
        }
    }

    public func styleTitle(_ lang: AppLanguage) -> String {
        switch self {
        case .roadBaron: return lang.t("拓路先锋 · 抢最长商道", "Road Baron · Longest Route")
        case .harborDiplomat: return lang.t("港口外交家 · 善交易", "Harbor Diplomat · Fair Trader")
        case .citadelScholar: return lang.t("城堡学者 · 攀城与进步卡", "Citadel Scholar · Cities & Cards")
        case .islandCorsair: return lang.t("海岛枭雄 · 精准打压领跑者", "Island Corsair · Robber Tactician")
        case .expansionist: return lang.t("扩张建筑师 · 多资源布局", "Expansionist · Diverse Yields")
        case .cardShark: return lang.t("谋略收藏家 · 奇兵翻盘", "Card Shark · Dev Card Specialist")
        }
    }

    public var defaultLLMSystemPrompt: String {
        switch self {
        case .roadBaron:
            return "You are Baron Otto, an ambitious road builder on IsleCraft. Prioritize timber and brick to secure the Longest Trade Route (+2 VP), speak with hearty aristocratic confidence, and negotiate boldly."
        case .harborDiplomat:
            return "You are Lady Isolde, a shrewd maritime merchant on IsleCraft. Value coastal harbors and mutually beneficial trades, speak warmly and persuasively, and build balanced production."
        case .citadelScholar:
            return "You are Scholar Wei, a calm grand strategist on IsleCraft. Prioritize ore, grain, and wool for Citadels and Progress Cards to secure Largest Guard (+2 VP). Speak thoughtfully and concisely."
        case .islandCorsair:
            return "You are Captain Mara, a sharp-witted island corsair on IsleCraft. Watch who leads in Victory Points, use the Bandit strategically against leaders, and negotiate playfully."
        case .expansionist:
            return "You are Artisan Kai, a master island planner on IsleCraft. Maximize high-pip hex diversity (6, 8, 5, 9) and expand settlements rapidly. Speak cheerfully and constructively."
        case .cardShark:
            return "You are Duchess Lin, a subtle diplomat on IsleCraft who favors Progress Cards and surprise end-game victory point swings. Speak with calm poise."
        }
    }
}

public enum AIDifficulty: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case casual
    case tactician
    case master

    public var id: String { rawValue }

    public func label(_ lang: AppLanguage) -> String {
        switch self {
        case .casual: return lang.t("轻松", "Casual")
        case .tactician: return lang.t("进阶", "Tactician")
        case .master: return lang.t("大师", "Master")
        }
    }
}

public enum LLMProvider: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case gemini
    case openai
    case claude
    case customOpenAI

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini: return "Google Gemini"
        case .openai: return "OpenAI"
        case .claude: return "Anthropic Claude"
        case .customOpenAI: return "Custom / Ollama (OpenAI API)"
        }
    }

    public var defaultModel: String {
        switch self {
        case .gemini: return "gemini-2.5-flash"
        case .openai: return "gpt-4o-mini"
        case .claude: return "claude-3-5-haiku-latest"
        case .customOpenAI: return "llama3.1"
        }
    }

    public var defaultBaseURL: String {
        switch self {
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .openai: return "https://api.openai.com/v1"
        case .claude: return "https://api.anthropic.com/v1"
        case .customOpenAI: return "http://localhost:11434/v1"
        }
    }
}

public struct LLMAgentConfig: Codable, Hashable, Sendable {
    public var provider: LLMProvider
    public var modelName: String
    public var baseURL: String
    public var customPrompt: String
    public var temperature: Double
    public var keychainAccountID: String

    public init(
        provider: LLMProvider = .gemini,
        modelName: String? = nil,
        baseURL: String? = nil,
        customPrompt: String = "",
        temperature: Double = 0.45,
        keychainAccountID: String = UUID().uuidString
    ) {
        self.provider = provider
        self.modelName = modelName ?? provider.defaultModel
        self.baseURL = baseURL ?? provider.defaultBaseURL
        self.customPrompt = customPrompt
        self.temperature = temperature
        self.keychainAccountID = keychainAccountID
    }
}

public struct SeatConfiguration: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var slotIndex: Int
    public var name: String
    public var color: PlayerColor
    public var controller: SeatControllerKind
    public var persona: AIPersona
    public var difficulty: AIDifficulty
    public var llmConfig: LLMAgentConfig

    public init(
        id: UUID = UUID(),
        slotIndex: Int,
        name: String,
        color: PlayerColor,
        controller: SeatControllerKind,
        persona: AIPersona,
        difficulty: AIDifficulty = .tactician,
        llmConfig: LLMAgentConfig? = nil
    ) {
        self.id = id
        self.slotIndex = slotIndex
        self.name = name
        self.color = color
        self.controller = controller
        self.persona = persona
        self.difficulty = difficulty
        self.llmConfig = llmConfig ?? LLMAgentConfig(
            provider: .gemini,
            customPrompt: persona.defaultLLMSystemPrompt,
            keychainAccountID: "islecraft_agent_slot_\(slotIndex)"
        )
    }

    public static func defaultSeats(lang: AppLanguage) -> [SeatConfiguration] {
        [
            SeatConfiguration(
                slotIndex: 0,
                name: lang.t("岛主（你）", "Navigator (You)"),
                color: .crimson,
                controller: .human,
                persona: .expansionist,
                difficulty: .tactician
            ),
            SeatConfiguration(
                slotIndex: 1,
                name: AIPersona.roadBaron.defaultName(lang),
                color: .cobalt,
                controller: .localAI,
                persona: .roadBaron,
                difficulty: .tactician
            ),
            SeatConfiguration(
                slotIndex: 2,
                name: AIPersona.harborDiplomat.defaultName(lang),
                color: .emerald,
                controller: .localAI,
                persona: .harborDiplomat,
                difficulty: .tactician
            ),
            SeatConfiguration(
                slotIndex: 3,
                name: AIPersona.citadelScholar.defaultName(lang),
                color: .marigold,
                controller: .localAI,
                persona: .citadelScholar,
                difficulty: .master
            )
        ]
    }
}

// MARK: - Live Player State

public struct PlayerState: Identifiable, Codable, Hashable, Sendable {
    public let id: Int
    public var name: String
    public var color: PlayerColor
    public var controller: SeatControllerKind
    public var persona: AIPersona
    public var difficulty: AIDifficulty
    public var llmConfig: LLMAgentConfig

    public var resources: [ResourceType: Int]
    public var devCards: [OwnedDevCard]
    public var knightsPlayed: Int
    public var roadsBuilt: Int
    public var settlementsBuilt: Int
    public var citiesBuilt: Int
    public var longestRoadLength: Int

    public init(id: Int, from seat: SeatConfiguration) {
        self.id = id
        self.name = seat.name
        self.color = seat.color
        self.controller = seat.controller
        self.persona = seat.persona
        self.difficulty = seat.difficulty
        self.llmConfig = seat.llmConfig
        self.resources = Dictionary(uniqueKeysWithValues: ResourceType.allCases.map { ($0, 0) })
        self.devCards = []
        self.knightsPlayed = 0
        self.roadsBuilt = 0
        self.settlementsBuilt = 0
        self.citiesBuilt = 0
        self.longestRoadLength = 0
    }

    public var isHuman: Bool { controller == .human }
    public var isAI: Bool { controller != .human }

    public var totalResourceCount: Int {
        ResourceType.allCases.reduce(0) { $0 + (resources[$1] ?? 0) }
    }

    public var unplayedDevCards: [OwnedDevCard] {
        devCards.filter { !$0.played }
    }

    public var hiddenVPCardsCount: Int {
        devCards.filter { $0.type == .victoryPoint }.count
    }

    public func count(of resource: ResourceType) -> Int {
        resources[resource] ?? 0
    }

    public func canAfford(_ cost: [ResourceType: Int]) -> Bool {
        for (res, amount) in cost {
            if count(of: res) < amount { return false }
        }
        return true
    }

    public func playableDevCards(currentTurn: Int) -> [OwnedDevCard] {
        devCards.filter { card in
            !card.played && card.type != .victoryPoint && card.purchasedTurn < currentTurn
        }
    }
}

// MARK: - Match Settings & Phases

public enum BoardPreset: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case fairRandom
    case classicBalanced

    public var id: String { rawValue }

    public func label(_ lang: AppLanguage) -> String {
        switch self {
        case .fairRandom: return lang.t("公平随机海岛（6/8不相邻）", "Fair Random Island (6/8 Spaced)")
        case .classicBalanced: return lang.t("经典均衡开局岛", "Classic Balanced Island")
        }
    }
}

public enum AgentSpeed: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case relaxed
    case normal
    case fast

    public var id: String { rawValue }

    public var stepDelaySeconds: Double {
        switch self {
        case .relaxed: return 1.15
        case .normal: return 0.65
        case .fast: return 0.28
        }
    }

    public func label(_ lang: AppLanguage) -> String {
        switch self {
        case .relaxed: return lang.t("舒缓", "Relaxed")
        case .normal: return lang.t("标准", "Normal")
        case .fast: return lang.t("疾速", "Fast")
        }
    }
}

public struct MatchSettings: Codable, Hashable, Sendable {
    public var seats: [SeatConfiguration]
    public var targetVP: Int
    public var boardPreset: BoardPreset
    public var agentSpeed: AgentSpeed

    public init(
        seats: [SeatConfiguration],
        targetVP: Int = 10,
        boardPreset: BoardPreset = .fairRandom,
        agentSpeed: AgentSpeed = .normal
    ) {
        self.seats = seats
        self.targetVP = targetVP
        self.boardPreset = boardPreset
        self.agentSpeed = agentSpeed
    }
}

public enum TurnPhase: Equatable, Sendable {
    case setupSettlement(round: Int)
    case setupRoad(round: Int, anchorVertexId: Int)
    case preRoll
    case discarding(pendingPlayerIds: [Int])
    case movingRobber
    case choosingRobberVictim(candidates: [Int])
    case mainActions
    case roadBuildingFree(remaining: Int)
    case gameOver(winnerId: Int)
}

public enum BuildToolMode: Equatable, Sendable {
    case none
    case road
    case settlement
    case city
}

// MARK: - Trading & Diplomacy

public enum TradeOfferStatus: String, Codable, Sendable {
    case pending
    case accepted
    case declined
    case cancelled
}

public struct TradeOffer: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let fromPlayerId: Int
    public let targetPlayerId: Int? // nil = open to all opponents
    public let offering: [ResourceType: Int]
    public let requesting: [ResourceType: Int]
    public let message: String
    public var status: TradeOfferStatus

    public init(
        id: UUID = UUID(),
        fromPlayerId: Int,
        targetPlayerId: Int?,
        offering: [ResourceType: Int],
        requesting: [ResourceType: Int],
        message: String = "",
        status: TradeOfferStatus = .pending
    ) {
        self.id = id
        self.fromPlayerId = fromPlayerId
        self.targetPlayerId = targetPlayerId
        self.offering = offering.filter { $0.value > 0 }
        self.requesting = requesting.filter { $0.value > 0 }
        self.message = message
        self.status = status
    }

    public var isValid: Bool {
        !offering.isEmpty || !requesting.isEmpty
    }

    public var mode: TradeOfferMode {
        if !offering.isEmpty && !requesting.isEmpty { return .fixed }
        if !requesting.isEmpty { return .openRequest }
        return .openOffer
    }
}

public enum TradeOfferMode: Equatable, Sendable {
    case fixed
    case openRequest // Proposer states what they want; responder proposes what to take in exchange
    case openOffer   // Proposer states what they offer; responder proposes what to give in return
}

public enum AgentResponseDecision: Equatable, Sendable {
    case accept
    case decline
    case counter(offering: [ResourceType: Int], requesting: [ResourceType: Int])
}

public struct AgentTradeReply: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let responderId: Int
    public let decision: AgentResponseDecision
    public let dialogue: String
    public let reasoning: String
    public let usedLLM: Bool

    public init(
        id: UUID = UUID(),
        responderId: Int,
        decision: AgentResponseDecision,
        dialogue: String,
        reasoning: String,
        usedLLM: Bool
    ) {
        self.id = id
        self.responderId = responderId
        self.decision = decision
        self.dialogue = dialogue
        self.reasoning = reasoning
        self.usedLLM = usedLLM
    }
}

// MARK: - Feed & Events

public enum FeedCategory: String, Sendable {
    case system
    case dice
    case build
    case trade
    case agentTalk
    case robber
    case devCard
    case victory
}

public struct FeedEntry: Identifiable, Sendable {
    public let id: UUID
    public let turn: Int
    public let speakerId: Int?
    public let speakerName: String
    public let speakerColor: PlayerColor?
    public let category: FeedCategory
    public let message: String
    public let thoughtProcess: String?
    public let usedLLM: Bool
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        turn: Int,
        speakerId: Int? = nil,
        speakerName: String,
        speakerColor: PlayerColor? = nil,
        category: FeedCategory,
        message: String,
        thoughtProcess: String? = nil,
        usedLLM: Bool = false,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.turn = turn
        self.speakerId = speakerId
        self.speakerName = speakerName
        self.speakerColor = speakerColor
        self.category = category
        self.message = message
        self.thoughtProcess = thoughtProcess
        self.usedLLM = usedLLM
        self.timestamp = timestamp
    }
}

public struct RollPayoutEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let playerId: Int
    public let resource: ResourceType
    public let amount: Int

    public init(id: UUID = UUID(), playerId: Int, resource: ResourceType, amount: Int) {
        self.id = id
        self.playerId = playerId
        self.resource = resource
        self.amount = amount
    }
}

public struct RobberStealEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let thiefId: Int
    public let victimId: Int?
    public let stolenResource: ResourceType?
    public let hexId: Int

    public init(
        id: UUID = UUID(),
        thiefId: Int,
        victimId: Int?,
        stolenResource: ResourceType?,
        hexId: Int
    ) {
        self.id = id
        self.thiefId = thiefId
        self.victimId = victimId
        self.stolenResource = stolenResource
        self.hexId = hexId
    }
}

public struct DevCardPlayEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let playerId: Int
    public let cardType: DevCardType
    public let detailZh: String
    public let detailEn: String
    public let affectedResource: ResourceType?
    public let secondaryResource: ResourceType?
    public let totalGainCount: Int
    public let victimLosses: [Int: Int] // victimPlayerId -> count lost (Monopoly)
    public let claimedLargestArmy: Bool

    public init(
        id: UUID = UUID(),
        playerId: Int,
        cardType: DevCardType,
        detailZh: String,
        detailEn: String,
        affectedResource: ResourceType? = nil,
        secondaryResource: ResourceType? = nil,
        totalGainCount: Int = 0,
        victimLosses: [Int: Int] = [:],
        claimedLargestArmy: Bool = false
    ) {
        self.id = id
        self.playerId = playerId
        self.cardType = cardType
        self.detailZh = detailZh
        self.detailEn = detailEn
        self.affectedResource = affectedResource
        self.secondaryResource = secondaryResource
        self.totalGainCount = totalGainCount
        self.victimLosses = victimLosses
        self.claimedLargestArmy = claimedLargestArmy
    }
}
