import SwiftUI

// MARK: - Live AI Agent Diplomacy & Activity Feed

public struct DiplomacyFeedView: View {
    @ObservedObject public var engine: GameEngine
    @State private var expandedThoughtIds: Set<UUID> = []

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(
                    engine.language.t("AI 外交与海岛日志", "Agent Diplomacy & Log"),
                    systemImage: "bubble.left.and.bubble.right.fill"
                )
                .font(.system(.subheadline, design: .serif).weight(.bold))
                .foregroundColor(IsleTheme.inkDark)

                Spacer()

                Text("\(engine.feed.count)")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(IsleTheme.inkMuted)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.feed) { entry in
                        feedRow(entry)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func feedRow(_ entry: FeedEntry) -> some View {
        let isTalk = (entry.category == .agentTalk)
        let isExpanded = expandedThoughtIds.contains(entry.id)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let col = entry.speakerColor {
                    Circle()
                        .fill(col.color)
                        .frame(width: 8, height: 8)
                }
                Text(entry.speakerName)
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)

                if entry.usedLLM {
                    Text("LLM")
                        .font(.system(size: 8, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(IsleTheme.llmViolet))
                }

                Spacer()

                if entry.turn > 0 {
                    Text("T\(entry.turn)")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundColor(IsleTheme.inkMuted)
                }
            }

            Text(isTalk ? "“\(entry.message)”" : entry.message)
                .font(.system(size: 12.5, weight: isTalk ? .medium : .regular, design: isTalk ? .serif : .default))
                .foregroundColor(isTalk ? IsleTheme.inkDark : IsleTheme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            if let thought = entry.thoughtProcess, !thought.isEmpty {
                Button {
                    if isExpanded {
                        expandedThoughtIds.remove(entry.id)
                    } else {
                        expandedThoughtIds.insert(entry.id)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isExpanded ? "brain.head.profile.fill" : "brain.head.profile")
                        Text(isExpanded
                             ? engine.language.t("收起 Agent 思考", "Hide Reasoning")
                             : engine.language.t("查看 Agent 思考", "View Agent Reasoning"))
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(IsleTheme.llmViolet)
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Text(thought)
                        .font(.system(size: 11))
                        .foregroundColor(IsleTheme.inkMuted)
                        .padding(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 7).fill(IsleTheme.llmViolet.opacity(0.08)))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isTalk ? IsleTheme.parchment : IsleTheme.parchmentWarm.opacity(0.45))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isTalk ? (entry.speakerColor?.color.opacity(0.4) ?? IsleTheme.parchmentEdge) : IsleTheme.parchmentEdge.opacity(0.5),
                            lineWidth: 1
                        )
                )
        )
    }
}

// MARK: - Incoming AI Trade Proposal Banner

public struct IncomingAITradeBanner: View {
    @ObservedObject public var engine: GameEngine
    public let offer: TradeOffer
    public var onRespond: (Bool) -> Void

    public var body: some View {
        let sender = engine.players[offer.fromPlayerId]
        let lang = engine.language
        let human = engine.players[offer.targetPlayerId ?? engine.players.first(where: { $0.isHuman })?.id ?? 0]
        let canAccept = human.canAfford(offer.requesting)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(sender.persona.avatar)
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("\(sender.name) 向你发起交易！", "\(sender.name) offers you a trade!"))
                        .font(.system(.subheadline, design: .serif).weight(.bold))
                        .foregroundColor(IsleTheme.inkDark)
                    if !offer.message.isEmpty {
                        Text("“\(offer.message)”")
                            .font(.caption)
                            .foregroundColor(IsleTheme.inkMuted)
                    }
                }
                Spacer()
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("对方给出", "They Give"))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(IsleTheme.emeraldAccent)
                    Text(engine.formatResourceBundle(offer.offering))
                        .font(.subheadline.weight(.bold))
                }
                Image(systemName: "arrow.left.arrow.right")
                    .foregroundColor(IsleTheme.oakMid)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("对方想要", "They Want"))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                    Text(engine.formatResourceBundle(offer.requesting))
                        .font(.subheadline.weight(.bold))
                }
                Spacer()

                Button {
                    onRespond(false)
                } label: {
                    Text(lang.t("婉拒", "Decline"))
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.oakMid))

                Button {
                    onRespond(true)
                } label: {
                    Text(lang.t("成交", "Accept"))
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent, isDisabled: !canAccept))
                .disabled(!canAccept)
            }
        }
        .padding(14)
        .parchmentPanel(cornerRadius: 16)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(sender.color.color, lineWidth: 2)
        )
    }
}

// MARK: - Trade & Multi-Agent Diplomacy Sheet

public struct TradeDiplomacySheet: View {
    @ObservedObject public var engine: GameEngine
    @ObservedObject public var orchestrator: AgentOrchestrator
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: Int = 0 // 0 = AI Agent Negotiation, 1 = Harbor Bank
    @State private var offering: [ResourceType: Int] = [:]
    @State private var requesting: [ResourceType: Int] = [:]
    @State private var targetPlayerId: Int? = nil
    @State private var diplomacyPitch: String = ""

    @State private var bankGive: ResourceType = .wood
    @State private var bankReceive: ResourceType = .brick

    private var player: PlayerState { engine.currentPlayer }
    private var lang: AppLanguage { engine.language }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("", selection: $selectedTab) {
                    Text(lang.t("与 AI Agent 交易谈判", "Negotiate with AI Agents")).tag(0)
                    Text(lang.t("港口 / 银行兑换", "Harbor Bank Trade")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    agentNegotiationTab
                } else {
                    harborBankTab
                }
            }
            .padding(.top, 10)
            .navigationTitle(lang.t("海岛贸易与外交", "Island Trade & Diplomacy"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("关闭", "Close")) { dismiss() }
                }
            }
        }
    }

    private var agentNegotiationTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Target selector
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("谈判对象", "Negotiate With"))
                        .font(.caption.weight(.bold))
                        .foregroundColor(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            targetChip(id: nil, label: lang.t("🌐 全体 AI Agent", "🌐 All AI Agents"))
                            ForEach(engine.players.filter { $0.id != player.id && $0.isAI }) { opp in
                                targetChip(id: opp.id, label: "\(opp.persona.avatar) \(opp.name)")
                            }
                        }
                    }
                }

                // Offer & Request resource pickers
                HStack(alignment: .top, spacing: 14) {
                    resourceBundleEditor(
                        title: lang.t("你愿意给出", "You Offer"),
                        bundle: $offering,
                        maxLimit: { player.count(of: $0) }
                    )
                    resourceBundleEditor(
                        title: lang.t("你希望换取", "You Request"),
                        bundle: $requesting,
                        maxLimit: { _ in 4 }
                    )
                }

                // Natural-Language Pitch (read by LLM Agents!)
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("外交话术（可选，LLM Agent 会读懂并按人设回应）", "Diplomacy Pitch (Optional — LLM Agents read & reply in character)"))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                    TextField(
                        lang.t("例如：换我 1 块矿石吧，下回合海盗绝对不放你家！", "e.g., Give me 1 Ore and I promise not to put the Bandit on you!"),
                        text: $diplomacyPitch
                    )
                    .textFieldStyle(.roundedBorder)
                }

                // Send Proposal Button
                let offerValid = !offering.filter { $0.value > 0 }.isEmpty && !requesting.filter { $0.value > 0 }.isEmpty
                Button {
                    let offer = TradeOffer(
                        fromPlayerId: player.id,
                        targetPlayerId: targetPlayerId,
                        offering: offering,
                        requesting: requesting,
                        message: diplomacyPitch
                    )
                    orchestrator.submitHumanTradeProposal(offer, on: engine)
                } label: {
                    HStack {
                        if orchestrator.isEvaluatingTrade {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "paperplane.fill")
                        }
                        Text(orchestrator.isEvaluatingTrade
                             ? lang.t("等待 AI Agent 评估报价...", "Waiting for AI Agents...")
                             : lang.t("发送交易提议", "Send Trade Offer"))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent, isDisabled: !offerValid || orchestrator.isEvaluatingTrade))
                .disabled(!offerValid || orchestrator.isEvaluatingTrade)

                // Live Agent Replies
                if !engine.pendingTradeReplies.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang.t("AI Agent 回复", "Agent Responses"))
                            .font(.subheadline.weight(.bold))

                        ForEach(engine.pendingTradeReplies) { reply in
                            agentReplyCard(reply)
                        }
                    }
                }
            }
            .padding()
        }
    }

    private func targetChip(id: Int?, label: String) -> some View {
        let selected = (targetPlayerId == id)
        return Button {
            targetPlayerId = id
        } label: {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(selected ? .white : IsleTheme.inkDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(selected ? IsleTheme.oakMid : IsleTheme.parchmentWarm))
        }
        .buttonStyle(.plain)
    }

    private func resourceBundleEditor(
        title: String,
        bundle: Binding<[ResourceType: Int]>,
        maxLimit: @escaping (ResourceType) -> Int
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(IsleTheme.inkDark)

            ForEach(ResourceType.allCases) { res in
                let cur = bundle.wrappedValue[res] ?? 0
                let cap = maxLimit(res)
                HStack {
                    Text("\(res.emoji) \(res.name(lang))")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Button {
                        if cur > 0 { bundle.wrappedValue[res] = cur - 1 }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundColor(cur > 0 ? IsleTheme.oakMid : .gray.opacity(0.4))
                    }
                    .buttonStyle(.plain)
                    .disabled(cur <= 0)

                    Text("\(cur)")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .frame(width: 22)

                    Button {
                        if cur < cap { bundle.wrappedValue[res] = cur + 1 }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(cur < cap ? IsleTheme.emeraldAccent : .gray.opacity(0.4))
                    }
                    .buttonStyle(.plain)
                    .disabled(cur >= cap)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchmentWarm.opacity(0.55)))
    }

    private func agentReplyCard(_ reply: AgentTradeReply) -> some View {
        let agent = engine.players[reply.responderId]
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(agent.persona.avatar) \(agent.name)")
                    .font(.subheadline.weight(.bold))
                if reply.usedLLM {
                    Text("LLM")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(IsleTheme.llmViolet))
                }
                Spacer()
                decisionTag(reply.decision)
            }

            if !reply.dialogue.isEmpty {
                Text("“\(reply.dialogue)”")
                    .font(.callout)
            }
            Text("💭 \(reply.reasoning)")
                .font(.caption)
                .foregroundColor(.secondary)

            switch reply.decision {
            case .accept:
                if let activeOffer = engine.activeTradeOffer {
                    Button {
                        if engine.executePlayerTrade(
                            from: activeOffer.fromPlayerId,
                            to: reply.responderId,
                            offering: activeOffer.offering,
                            requesting: activeOffer.requesting
                        ) {
                            engine.activeTradeOffer = nil
                            engine.pendingTradeReplies = []
                            dismiss()
                        }
                    } label: {
                        Text(lang.t("确认与 \(agent.name) 成交", "Finalize Deal with \(agent.name)"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent))
                }

            case .counter(let agentGives, let agentWants):
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t(
                        "反提案：你给 \(engine.formatResourceBundle(agentWants)) ⇄ 换 \(engine.formatResourceBundle(agentGives))",
                        "Counter: You give \(engine.formatResourceBundle(agentWants)) ⇄ Get \(engine.formatResourceBundle(agentGives))"
                    ))
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.oakMid)

                    Button {
                        if engine.executePlayerTrade(
                            from: player.id,
                            to: reply.responderId,
                            offering: agentWants,
                            requesting: agentGives
                        ) {
                            engine.activeTradeOffer = nil
                            engine.pendingTradeReplies = []
                            dismiss()
                        }
                    } label: {
                        Text(lang.t("接受反提案并成交", "Accept Counter-Offer"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.goldAccent, textColor: IsleTheme.inkDark))
                }

            case .decline:
                EmptyView()
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(IsleTheme.parchmentEdge, lineWidth: 1))
    }

    private func decisionTag(_ decision: AgentResponseDecision) -> some View {
        switch decision {
        case .accept:
            return Text(lang.t("同意成交", "Accepts"))
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.emeraldAccent)
        case .counter:
            return Text(lang.t("提出反报价", "Counter-Offer"))
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.goldAccent)
        case .decline:
            return Text(lang.t("婉拒", "Declines"))
                .font(.caption.weight(.bold))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Harbor Bank Tab

    private var harborBankTab: some View {
        let rate = engine.bestBankTradeRate(for: player.id, giving: bankGive)
        let canExecute = bankGive != bankReceive && player.count(of: bankGive) >= rate

        return Form {
            Section(header: Text(lang.t("你拥有的港口折扣", "Your Active Harbor Rates"))) {
                HStack {
                    ForEach(ResourceType.allCases) { r in
                        let rr = engine.bestBankTradeRate(for: player.id, giving: r)
                        VStack(spacing: 2) {
                            Text(r.emoji)
                            Text("\(rr):1")
                                .font(.caption.weight(.bold))
                                .foregroundColor(rr < 4 ? IsleTheme.emeraldAccent : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            Section(header: Text(lang.t("交出资源（需要 \(rate) 张）", "Give Resource (Requires \(rate))"))) {
                Picker(lang.t("交出", "Give"), selection: $bankGive) {
                    ForEach(ResourceType.allCases) { r in
                        let rr = engine.bestBankTradeRate(for: player.id, giving: r)
                        Text("\(r.emoji) \(r.name(lang)) — \(lang.t("持有", "Have")) \(player.count(of: r)) (\(rr):1)").tag(r)
                    }
                }
            }

            Section(header: Text(lang.t("换取 1 张目标资源", "Receive 1 Resource"))) {
                Picker(lang.t("换取", "Receive"), selection: $bankReceive) {
                    ForEach(ResourceType.allCases) { r in
                        Text("\(r.emoji) \(r.name(lang))").tag(r)
                    }
                }
            }

            Section {
                Button {
                    if engine.executeBankTrade(give: bankGive, receive: bankReceive) {
                        dismiss()
                    }
                } label: {
                    Text(lang.t(
                        "立即兑换：\(rate)\(bankGive.emoji) → 1\(bankReceive.emoji)",
                        "Trade Now: \(rate)\(bankGive.emoji) → 1\(bankReceive.emoji)"
                    ))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent, isDisabled: !canExecute))
                .disabled(!canExecute)
            }
        }
    }
}

// MARK: - Progress Cards Sheet

public struct ProgressCardsSheet: View {
    @ObservedObject public var engine: GameEngine
    @Environment(\.dismiss) private var dismiss

    @State private var yopFirst: ResourceType = .ore
    @State private var yopSecond: ResourceType = .grain
    @State private var monopolyRes: ResourceType = .ore
    @State private var activeYOPCardId: UUID? = nil
    @State private var activeMonopolyCardId: UUID? = nil

    private var player: PlayerState { engine.currentPlayer }
    private var lang: AppLanguage { engine.language }

    public var body: some View {
        NavigationStack {
            List {
                if player.unplayedDevCards.isEmpty {
                    Text(lang.t("你目前还没有进步卡。花费 🐑🌾⛰️ 即可从牌库购买！", "You have no Progress Cards yet. Spend 🐑🌾⛰️ to draw one!"))
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                } else {
                    ForEach(player.unplayedDevCards) { card in
                        let playable = engine.canPlayDevCard(card, by: player.id)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(card.type.emoji) \(card.type.name(lang))")
                                    .font(.headline)
                                Spacer()
                                if card.type == .victoryPoint {
                                    Text(lang.t("自动计分", "Auto-Scored"))
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(IsleTheme.goldAccent)
                                } else if card.purchasedTurn == engine.turnNumber {
                                    Text(lang.t("下回合可用", "Next Turn"))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                } else {
                                    Button(lang.t("打出", "Play")) {
                                        handlePlay(card)
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(!playable)
                                }
                            }
                            Text(card.type.description(lang))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if let cardId = activeYOPCardId {
                    Section(header: Text(lang.t("丰年恩赐 · 选择 2 张免费资源", "Harvest Bounty · Pick 2 Free Resources"))) {
                        Picker(lang.t("第 1 张", "First"), selection: $yopFirst) {
                            ForEach(ResourceType.allCases) { r in Text("\(r.emoji) \(r.name(lang))").tag(r) }
                        }
                        Picker(lang.t("第 2 张", "Second"), selection: $yopSecond) {
                            ForEach(ResourceType.allCases) { r in Text("\(r.emoji) \(r.name(lang))").tag(r) }
                        }
                        Button(lang.t("确认领取", "Claim Resources")) {
                            if engine.playYearOfPlenty(first: yopFirst, second: yopSecond, cardId: cardId) {
                                dismiss()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                if let cardId = activeMonopolyCardId {
                    Section(header: Text(lang.t("商贸独占 · 选择征收的资源类型", "Trade Decree · Pick Resource to Claim"))) {
                        Picker(lang.t("资源", "Resource"), selection: $monopolyRes) {
                            ForEach(ResourceType.allCases) { r in Text("\(r.emoji) \(r.name(lang))").tag(r) }
                        }
                        Button(lang.t("宣布独占征收", "Declare Decree")) {
                            if engine.playMonopoly(resource: monopolyRes, cardId: cardId) {
                                dismiss()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle(lang.t("我的进步卡", "Progress Cards"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("关闭", "Close")) { dismiss() }
                }
            }
        }
    }

    private func handlePlay(_ card: OwnedDevCard) {
        switch card.type {
        case .knight:
            if engine.playKnight(cardId: card.id) { dismiss() }
        case .roadBuilding:
            if engine.playRoadBuilding(cardId: card.id) { dismiss() }
        case .yearOfPlenty:
            activeYOPCardId = card.id
            activeMonopolyCardId = nil
        case .monopoly:
            activeMonopolyCardId = card.id
            activeYOPCardId = nil
        case .victoryPoint:
            break
        }
    }
}

// MARK: - Human 7-Roll Discard Picker Overlay

public struct DiscardOverlayView: View {
    @ObservedObject public var engine: GameEngine
    public let playerId: Int
    @State private var selected: [ResourceType: Int] = [:]

    private var player: PlayerState { engine.players[playerId] }
    private var requiredCount: Int { player.totalResourceCount / 2 }
    private var currentTotal: Int { selected.values.reduce(0, +) }

    public var body: some View {
        let lang = engine.language
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("🏴‍☠️ \(lang.t("海盗突袭 · \(player.name) 须弃牌", "Bandit Raid · \(player.name) Must Discard"))")
                    .font(.system(.headline, design: .serif).weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)
                Text(lang.t(
                    "手牌超过 7 张，请选择丢弃 \(requiredCount) 张资源牌（已选 \(currentTotal)/\(requiredCount)）。",
                    "More than 7 cards in hand! Choose \(requiredCount) cards to discard (\(currentTotal)/\(requiredCount))."
                ))
                .font(.caption)
                .foregroundColor(IsleTheme.inkMuted)

                VStack(spacing: 10) {
                    ForEach(ResourceType.allCases) { res in
                        let owned = player.count(of: res)
                        let picked = selected[res] ?? 0
                        if owned > 0 {
                            HStack {
                                Text("\(res.emoji) \(res.name(lang)) (\(owned))")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Button {
                                    if picked > 0 { selected[res] = picked - 1 }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                }
                                .disabled(picked <= 0)

                                Text("\(picked)")
                                    .font(.headline)
                                    .monospacedDigit()
                                    .frame(width: 28)

                                Button {
                                    if picked < owned && currentTotal < requiredCount {
                                        selected[res] = picked + 1
                                    }
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                }
                                .disabled(picked >= owned || currentTotal >= requiredCount)
                            }
                        }
                    }
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))

                Button {
                    _ = engine.submitDiscard(playerId: playerId, cards: selected)
                } label: {
                    Text(lang.t("确认弃牌 (\(currentTotal)/\(requiredCount))", "Confirm Discard (\(currentTotal)/\(requiredCount))"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.crimsonAccent, isDisabled: currentTotal != requiredCount))
                .disabled(currentTotal != requiredCount)
            }
            .padding(22)
            .frame(maxWidth: 400)
            .parchmentPanel(cornerRadius: 20)
            .padding()
        }
    }
}

// MARK: - Human Robber Victim Picker Overlay

public struct RobberVictimOverlayView: View {
    @ObservedObject public var engine: GameEngine
    public let candidates: [Int]

    public var body: some View {
        let lang = engine.language
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("🏴‍☠️ \(lang.t("选择夺取资源的对手", "Choose a Rival to Steal From"))")
                    .font(.system(.headline, design: .serif).weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)

                ForEach(candidates, id: \.self) { vid in
                    let opp = engine.players[vid]
                    Button {
                        _ = engine.stealResource(from: vid)
                    } label: {
                        HStack {
                            Circle().fill(opp.color.color).frame(width: 14, height: 14)
                            Text("\(opp.isHuman ? "👤" : opp.persona.avatar) \(opp.name)")
                                .font(.subheadline.weight(.bold))
                            Spacer()
                            Text(lang.t("手牌 \(opp.totalResourceCount) 张", "\(opp.totalResourceCount) cards"))
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.oakMid))
                }
            }
            .padding(22)
            .frame(maxWidth: 360)
            .parchmentPanel(cornerRadius: 18)
            .padding()
        }
    }
}
