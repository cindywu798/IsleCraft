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

// MARK: - Incoming AI Trade Proposal Banner (with Direct Counter-Offer / Negotiation!)

public struct IncomingAITradeBanner: View {
    @ObservedObject public var engine: GameEngine
    public let offer: TradeOffer
    public var onRespond: (Bool) -> Void
    public var onNegotiate: () -> Void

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
                    HStack(spacing: 6) {
                        Text(lang.t("\(sender.name) 向你发起交易！", "\(sender.name) offers you a trade!"))
                            .font(.system(.subheadline, design: .serif).weight(.heavy))
                            .foregroundColor(IsleTheme.inkDark)
                        Text("🃏\(sender.totalResourceCount)")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(IsleTheme.inkMuted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(IsleTheme.parchmentWarm))
                    }
                    if !offer.message.isEmpty {
                        Text("“\(offer.message)”")
                            .font(.caption)
                            .foregroundColor(IsleTheme.inkMuted)
                    }
                }
                Spacer()
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("对方给你", "They Give"))
                        .font(.caption2.weight(.bold))
                        .foregroundColor(IsleTheme.emeraldAccent)
                    Text(engine.formatResourceBundle(offer.offering))
                        .font(.subheadline.weight(.black))
                        .foregroundColor(IsleTheme.inkDark)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 9).fill(IsleTheme.parchmentWarm.opacity(0.75)))

                Text("⇄")
                    .font(.headline.weight(.black))
                    .foregroundColor(IsleTheme.oakMid)

                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("你给出", "You Give"))
                        .font(.caption2.weight(.bold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                    Text(engine.formatResourceBundle(offer.requesting))
                        .font(.subheadline.weight(.black))
                        .foregroundColor(canAccept ? IsleTheme.inkDark : IsleTheme.crimsonAccent)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 9).fill(IsleTheme.parchmentWarm.opacity(0.75)))

                Spacer(minLength: 4)

                Button {
                    onRespond(false)
                } label: {
                    Text(lang.t("婉拒", "Decline"))
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.oakMid))

                Button {
                    onNegotiate()
                } label: {
                    Text(lang.t("🤝 还价", "🤝 Counter"))
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.goldAccent, textColor: IsleTheme.inkDark))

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
                .strokeBorder(sender.color.color, lineWidth: 2.2)
        )
        .shadow(color: .black.opacity(0.32), radius: 10, y: 4)
    }
}

// MARK: - Catan Universe Style Counter-Offer Negotiation Sheet (Responding to AI Proposals)

public struct IncomingTradeCounterSheet: View {
    @ObservedObject public var engine: GameEngine
    @ObservedObject public var orchestrator: AgentOrchestrator
    public let offer: TradeOffer
    @Environment(\.dismiss) private var dismiss

    @State private var humanGives: [ResourceType: Int] = [:]
    @State private var humanWants: [ResourceType: Int] = [:]
    @State private var pitch: String = ""
    @State private var didInit: Bool = false

    private var aiPlayer: PlayerState { engine.players[offer.fromPlayerId] }
    private var humanId: Int { offer.targetPlayerId ?? engine.players.first(where: { $0.isHuman })?.id ?? 0 }
    private var humanPlayer: PlayerState { engine.players[humanId] }
    private var lang: AppLanguage { engine.language }

    public var body: some View {
        let cleanGive = humanGives.filter { $0.value > 0 }
        let cleanWant = humanWants.filter { $0.value > 0 }
        let hasGive = !cleanGive.isEmpty
        let hasWant = !cleanWant.isEmpty
        let canSend = hasGive || hasWant

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Opponent's Original Proposal Summary
                    HStack(spacing: 10) {
                        Text(aiPlayer.persona.avatar)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(lang.t("与 \(aiPlayer.name) 讨价还价", "Negotiating with \(aiPlayer.name)"))
                                    .font(.subheadline.weight(.heavy))
                                    .foregroundColor(IsleTheme.inkDark)
                                Text("🃏\(aiPlayer.totalResourceCount)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(IsleTheme.inkMuted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(IsleTheme.parchmentWarm))
                            }
                            Text(lang.t(
                                "原提议：对方出 \(engine.formatResourceBundle(offer.offering)) ⇄ 换你的 \(engine.formatResourceBundle(offer.requesting))",
                                "Original: They give \(engine.formatResourceBundle(offer.offering)) ⇄ for your \(engine.formatResourceBundle(offer.requesting))"
                            ))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(IsleTheme.inkMuted)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(aiPlayer.color.color.opacity(0.65), lineWidth: 1.5))

                    // Visual Dual-Tray Counter Table (Tap tray chips to remove -1!)
                    HStack(spacing: 10) {
                        counterTrayBox(
                            title: lang.t("📤 你愿意给出（点撤回）", "📤 YOU GIVE (tap undo)"),
                            emptyHint: lang.t("？留空 = 让对方\n重新开价", "? Leave empty\nfor AI price"),
                            bundle: cleanGive,
                            accent: IsleTheme.crimsonAccent,
                            onRemoveOne: { res in
                                let cur = humanGives[res] ?? 0
                                humanGives[res] = cur > 1 ? cur - 1 : nil
                            },
                            onClear: { humanGives = [:] }
                        )

                        ZStack {
                            Circle()
                                .fill(IsleTheme.oakDark)
                                .frame(width: 34, height: 34)
                                .overlay(Circle().strokeBorder(IsleTheme.goldAccent, lineWidth: 1.5))
                            Text("⇄")
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(IsleTheme.goldAccent)
                        }

                        counterTrayBox(
                            title: lang.t("📥 要求对方给（点撤回）", "📥 YOU WANT (tap undo)"),
                            emptyHint: lang.t("？留空 = 让对方\n加码出价", "? Leave empty\nfor AI bid"),
                            bundle: cleanWant,
                            accent: IsleTheme.emeraldAccent,
                            onRemoveOne: { res in
                                let cur = humanWants[res] ?? 0
                                humanWants[res] = cur > 1 ? cur - 1 : nil
                            },
                            onClear: { humanWants = [:] }
                        )
                    }

                    // Direct-Tap Strip 1: Your Hand (Give +1)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(lang.t("👇 直接点击你的资源卡调整「你给出」", "👇 Tap Your Cards to Adjust 'YOU GIVE'"))
                                .font(.caption.weight(.heavy))
                                .foregroundColor(IsleTheme.inkDark)
                            Spacer()
                            Text("🃏\(humanPlayer.totalResourceCount)")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(IsleTheme.inkMuted)
                        }
                        HStack(spacing: 8) {
                            ForEach(ResourceType.allCases) { res in
                                let owned = humanPlayer.count(of: res)
                                let chosen = humanGives[res] ?? 0
                                let rem = max(0, owned - chosen)
                                counterTapCard(
                                    resource: res,
                                    bottomLabel: lang.t("余 \(rem)", "Left \(rem)"),
                                    badgeCount: chosen,
                                    isEnabled: rem > 0
                                ) {
                                    if rem > 0 { humanGives[res] = chosen + 1 }
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                    // Direct-Tap Strip 2: Desired Resources from AI (Want +1)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(lang.t("👇 直接点击向 \(aiPlayer.name) 索要的资源卡", "👇 Tap Resources to Ask from \(aiPlayer.name)"))
                                .font(.caption.weight(.heavy))
                                .foregroundColor(IsleTheme.inkDark)
                            Spacer()
                            Text(lang.t("点一下 +1", "Tap +1"))
                                .font(.caption2.weight(.bold))
                                .foregroundColor(IsleTheme.emeraldAccent)
                        }
                        HStack(spacing: 8) {
                            ForEach(ResourceType.allCases) { res in
                                let chosen = humanWants[res] ?? 0
                                counterTapCard(
                                    resource: res,
                                    bottomLabel: chosen > 0 ? lang.t("索要 ×\(chosen)", "Want ×\(chosen)") : lang.t("点 +1", "Tap +1"),
                                    badgeCount: chosen,
                                    isEnabled: chosen < 4
                                ) {
                                    if chosen < 4 { humanWants[res] = chosen + 1 }
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                    // Optional Diplomacy Pitch
                    HStack(spacing: 8) {
                        Text("💬")
                        TextField(
                            lang.t("砍价话术（可选）：加一块砖我就成交！", "Negotiation pitch (optional): Add 1 Brick and deal!"),
                            text: $pitch
                        )
                        .textFieldStyle(.roundedBorder)
                    }

                    // Send Counter-Offer Button
                    Button {
                        orchestrator.submitCounterToIncomingAITrade(
                            humanGives: cleanGive,
                            humanWants: cleanWant,
                            message: pitch,
                            on: engine
                        )
                    } label: {
                        HStack {
                            if orchestrator.isEvaluatingCounter {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text(orchestrator.isEvaluatingCounter
                                 ? lang.t("等待 \(aiPlayer.name) 考虑你的还价...", "Waiting for \(aiPlayer.name)...")
                                 : lang.t("📨 发送还价给 \(aiPlayer.name)", "📨 Send Counter-Offer to \(aiPlayer.name)"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(
                        tint: IsleTheme.oakMid,
                        isDisabled: !canSend || orchestrator.isEvaluatingCounter
                    ))
                    .disabled(!canSend || orchestrator.isEvaluatingCounter)

                    // Live AI Reply to Human's Counter-Offer!
                    if let reply = orchestrator.incomingCounterReply {
                        counterReplyBox(reply)
                    }
                }
                .padding()
            }
            .navigationTitle(lang.t("🤝 交易协商 / 还价", "🤝 Trade Negotiation"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.t("返回", "Back")) { dismiss() }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button(lang.t("婉拒结束", "Decline")) {
                        orchestrator.respondToIncomingAITrade(accept: false, on: engine)
                        dismiss()
                    }
                    .foregroundColor(IsleTheme.crimsonAccent)
                }
            }
            .onAppear {
                if !didInit {
                    didInit = true
                    orchestrator.incomingCounterReply = nil
                    // Pre-load AI's original proposal (clamped to human's stock) for instant 1-tap tweaking!
                    var initGive: [ResourceType: Int] = [:]
                    for (r, amt) in offer.requesting {
                        let clamped = min(amt, humanPlayer.count(of: r))
                        if clamped > 0 { initGive[r] = clamped }
                    }
                    humanGives = initGive
                    humanWants = offer.offering.filter { $0.value > 0 }
                }
            }
        }
    }

    private func counterReplyBox(_ reply: AgentTradeReply) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(aiPlayer.persona.avatar) \(aiPlayer.name)")
                    .font(.subheadline.weight(.heavy))
                if reply.usedLLM {
                    Text("LLM")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(IsleTheme.llmViolet))
                }
                Spacer()
                switch reply.decision {
                case .accept:
                    Text(lang.t("✅ 同意你的还价！", "✅ Accepts Counter!"))
                        .font(.caption.weight(.black))
                        .foregroundColor(IsleTheme.emeraldAccent)
                case .counter:
                    Text(lang.t("🔄 提出新报价", "🔄 Revised Offer"))
                        .font(.caption.weight(.black))
                        .foregroundColor(IsleTheme.goldAccent)
                case .decline:
                    Text(lang.t("❌ 拒绝此还价", "❌ Declines"))
                        .font(.caption.weight(.bold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                }
            }

            if !reply.dialogue.isEmpty {
                Text("“\(reply.dialogue)”")
                    .font(.subheadline)
                    .foregroundColor(IsleTheme.inkDark)
            }
            if !reply.reasoning.isEmpty {
                Text(reply.reasoning)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            switch reply.decision {
            case .accept:
                if let submitted = orchestrator.lastSubmittedCounterOffer {
                    Button {
                        orchestrator.acceptNegotiatedIncomingDeal(
                            humanGives: submitted.offering,
                            aiGives: submitted.requesting,
                            on: engine
                        )
                        dismiss()
                    } label: {
                        Text(lang.t(
                            "🎉 确认成交：你给 \(engine.formatResourceBundle(submitted.offering)) ⇄ 获得 \(engine.formatResourceBundle(submitted.requesting))",
                            "🎉 Finalize: Give \(engine.formatResourceBundle(submitted.offering)) ⇄ Get \(engine.formatResourceBundle(submitted.requesting))"
                        ))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent))
                }

            case .counter(let agentGives, let agentWants):
                let canPay = humanPlayer.canAfford(agentWants) && aiPlayer.canAfford(agentGives)
                Text(lang.t(
                    "\(aiPlayer.name) 改口报价：你给 \(engine.formatResourceBundle(agentWants)) ⇄ 获得 \(engine.formatResourceBundle(agentGives))",
                    "\(aiPlayer.name) proposes: You give \(engine.formatResourceBundle(agentWants)) ⇄ Get \(engine.formatResourceBundle(agentGives))"
                ))
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.oakMid)

                Button {
                    orchestrator.acceptNegotiatedIncomingDeal(
                        humanGives: agentWants,
                        aiGives: agentGives,
                        on: engine
                    )
                    dismiss()
                } label: {
                    Text(canPay
                         ? lang.t("✅ 接受新报价并成交", "✅ Accept Revised Deal")
                         : lang.t("你的手牌不足（需要 \(engine.formatResourceBundle(agentWants))）", "Need \(engine.formatResourceBundle(agentWants))"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(tint: canPay ? IsleTheme.emeraldAccent : IsleTheme.oakMid, isDisabled: !canPay))
                .disabled(!canPay)

            case .decline:
                Text(lang.t("💡 你可以调整上方卡片继续还价，或点击右上角「婉拒结束」。", "💡 Adjust the cards above to counter again, or tap Decline to pass."))
                    .font(.caption2)
                    .foregroundColor(IsleTheme.inkMuted)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(aiPlayer.color.color.opacity(0.65), lineWidth: 1.5))
    }

    private func counterTrayBox(
        title: String,
        emptyHint: String,
        bundle: [ResourceType: Int],
        accent: Color,
        onRemoveOne: @escaping (ResourceType) -> Void,
        onClear: @escaping () -> Void
    ) -> some View {
        let items = ResourceType.allCases.compactMap { res -> (ResourceType, Int)? in
            guard let c = bundle[res], c > 0 else { return nil }
            return (res, c)
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(IsleTheme.inkDark)
                    .lineLimit(1)
                Spacer()
                if !items.isEmpty {
                    Button(lang.t("清空", "Clear"), action: onClear)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                }
            }
            if items.isEmpty {
                Text(emptyHint)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(IsleTheme.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(IsleTheme.goldAccent.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(items, id: \.0) { res, count in
                            Button { onRemoveOne(res) } label: {
                                VStack(spacing: 1) {
                                    Text(res.emoji).font(.system(size: 18))
                                    Text("×\(count)")
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                .frame(width: 44, height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(LinearGradient(colors: [res.cardGradientTop, res.cardGradientBottom], startPoint: .top, endPoint: .bottom))
                                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.7), lineWidth: 1.4))
                                )
                                .overlay(alignment: .topTrailing) {
                                    Text("−")
                                        .font(.system(size: 10, weight: .black))
                                        .foregroundColor(.white)
                                        .frame(width: 15, height: 15)
                                        .background(Circle().fill(IsleTheme.crimsonAccent))
                                        .offset(x: 4, y: -4)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.trailing, 4)
                }
                .frame(minHeight: 54)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(IsleTheme.parchment)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(items.isEmpty ? IsleTheme.parchmentEdge : accent.opacity(0.65), lineWidth: 1.6)
                )
        )
    }

    private func counterTapCard(
        resource: ResourceType,
        bottomLabel: String,
        badgeCount: Int,
        isEnabled: Bool,
        onTap: @escaping () -> Void
    ) -> some View {
        Button(action: onTap) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 3) {
                    Text(resource.emoji).font(.system(size: 24))
                    Text(resource.name(lang))
                        .font(.system(size: 11, weight: .heavy, design: .serif))
                        .foregroundColor(isEnabled ? .white : IsleTheme.inkMuted)
                        .lineLimit(1)
                    Text(bottomLabel)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(isEnabled ? Color.white.opacity(0.92) : IsleTheme.inkMuted.opacity(0.75))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.black.opacity(isEnabled ? 0.24 : 0.08)))
                }
                .frame(maxWidth: .infinity, minHeight: 74)
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            isEnabled
                                ? LinearGradient(colors: [resource.cardGradientTop, resource.cardGradientBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [resource.cardGradientTop.opacity(0.20), resource.cardGradientBottom.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(badgeCount > 0 ? IsleTheme.goldAccent : (isEnabled ? Color.white.opacity(0.65) : resource.cardColor.opacity(0.35)), lineWidth: badgeCount > 0 ? 2.6 : 1.4)
                        )
                )
                if badgeCount > 0 {
                    Text("×\(badgeCount)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(IsleTheme.inkDark)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(IsleTheme.goldAccent).overlay(Capsule().strokeBorder(Color.white, lineWidth: 1)))
                        .offset(x: 4, y: -6)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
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
        let cleanOffer = offering.filter { $0.value > 0 }
        let cleanReq = requesting.filter { $0.value > 0 }
        let hasOffer = !cleanOffer.isEmpty
        let hasReq = !cleanReq.isEmpty
        let offerValid = hasOffer || hasReq

        let modeBanner: String
        let submitTitle: String
        if hasReq && !hasOffer {
            modeBanner = lang.t(
                "📢 开放式求购：你只点了「想要」的资源，发送后 AI Agent 们会各自开价供你挑选！",
                "📢 Open Request: Only 'Want' selected — AI Agents will each propose their price!"
            )
            submitTitle = lang.t("📢 发起开放求购（让 AI 各自报价）", "📢 Ask AI Agents to Propose Deals")
        } else if hasOffer && !hasReq {
            modeBanner = lang.t(
                "📢 开放式出售：你只点了「给出」的资源，发送后 AI Agent 们会主动出价交换！",
                "📢 Open Offer: Only 'Give' selected — AI Agents will bid for your cards!"
            )
            submitTitle = lang.t("📢 发起开放出售（让 AI 各自出价）", "📢 Invite AI Bids for Your Cards")
        } else if hasOffer && hasReq {
            modeBanner = lang.t(
                "🤝 定向交易：点击下方卡片可继续加牌，点击桌面上的卡片即可退回（清空任一侧即为开放询价）。",
                "🤝 Direct Trade: Tap cards below to add, tap tray cards to remove (clear either side for Open Inquiry)."
            )
            submitTitle = lang.t("📨 发送交易提议", "📨 Send Trade Offer")
        } else {
            modeBanner = lang.t(
                "💡 仿 Catan Universe 快捷操作：直接点击下方彩色资源卡即可放入交易桌面！只点一侧即可开放询价。",
                "💡 Catan-Style Quick Trade: Tap any resource card below to place it on the tray! Fill just 1 side for Open Bidding."
            )
            submitTitle = lang.t("请点击下方资源卡开始交易", "Tap Resource Cards Below to Trade")
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // 1. Target Opponents Strip (with avatar & live card count)
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("谈判对象（显示对手手牌数）", "Negotiate With (Opponent Card Counts)"))
                        .font(.caption.weight(.bold))
                        .foregroundColor(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            targetChip(id: nil, label: lang.t("🌐 全体 AI Agent", "🌐 All AI Agents"))
                            ForEach(engine.players.filter { $0.id != player.id && $0.isAI }) { opp in
                                targetChip(id: opp.id, label: "\(opp.persona.avatar) \(opp.name) (🃏\(opp.totalResourceCount))")
                            }
                        }
                    }
                }

                // 2. Catan Universe Style Visual Dual-Tray Trade Table (Tap tray cards to remove -1!)
                HStack(spacing: 10) {
                    tradeTrayBox(
                        title: lang.t("📤 你给出（点卡片撤回）", "📤 YOU GIVE (tap to undo)"),
                        emptyHint: lang.t("？留空 = 开放求购\n让 AI 主动报价", "? Leave empty\nfor AI price bids"),
                        bundle: cleanOffer,
                        accent: IsleTheme.crimsonAccent,
                        onRemoveOne: { res in
                            let cur = offering[res] ?? 0
                            offering[res] = cur > 1 ? cur - 1 : nil
                        },
                        onClear: { offering = [:] }
                    )

                    ZStack {
                        Circle()
                            .fill(IsleTheme.oakDark)
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(IsleTheme.goldAccent, lineWidth: 1.5))
                        Text("⇄")
                            .font(.system(size: 16, weight: .black))
                            .foregroundColor(IsleTheme.goldAccent)
                    }

                    tradeTrayBox(
                        title: lang.t("📥 你换取（点卡片撤回）", "📥 YOU GET (tap to undo)"),
                        emptyHint: lang.t("？留空 = 开放出售\n让 AI 主动出价", "? Leave empty\nfor AI bids"),
                        bundle: cleanReq,
                        accent: IsleTheme.emeraldAccent,
                        onRemoveOne: { res in
                            let cur = requesting[res] ?? 0
                            requesting[res] = cur > 1 ? cur - 1 : nil
                        },
                        onClear: { requesting = [:] }
                    )
                }

                // Live Mode Banner
                Text(modeBanner)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(IsleTheme.inkDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill((!hasOffer || !hasReq) && offerValid ? IsleTheme.goldAccent.opacity(0.22) : IsleTheme.parchmentWarm.opacity(0.65))
                    )

                // 3. Direct Tap Strip A: Tap YOUR Resource Cards to Give (+1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(lang.t("👇 直接点击你的资源卡放入「你给出」", "👇 Tap Your Cards to Add to 'YOU GIVE'"))
                            .font(.caption.weight(.heavy))
                            .foregroundColor(IsleTheme.inkDark)
                        Spacer()
                        Text(lang.t("手牌总计 🃏\(player.totalResourceCount)", "Hand: 🃏\(player.totalResourceCount)"))
                            .font(.caption2.weight(.bold))
                            .foregroundColor(IsleTheme.inkMuted)
                    }

                    HStack(spacing: 8) {
                        ForEach(ResourceType.allCases) { res in
                            let owned = player.count(of: res)
                            let chosen = offering[res] ?? 0
                            let remaining = max(0, owned - chosen)
                            directTradeResourceCard(
                                resource: res,
                                bottomLabel: lang.t("余 \(remaining)", "Left \(remaining)"),
                                badgeCount: chosen,
                                isEnabled: remaining > 0
                            ) {
                                if remaining > 0 {
                                    offering[res] = chosen + 1
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                // 4. Direct Tap Strip B: Tap Target Resource Cards to Request (+1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(lang.t("👇 直接点击想要换取的资源卡放入「你换取」", "👇 Tap Resources to Add to 'YOU GET'"))
                            .font(.caption.weight(.heavy))
                            .foregroundColor(IsleTheme.inkDark)
                        Spacer()
                        Text(lang.t("点一下 +1", "Tap +1"))
                            .font(.caption2.weight(.bold))
                            .foregroundColor(IsleTheme.emeraldAccent)
                    }

                    HStack(spacing: 8) {
                        ForEach(ResourceType.allCases) { res in
                            let chosen = requesting[res] ?? 0
                            directTradeResourceCard(
                                resource: res,
                                bottomLabel: chosen > 0 ? lang.t("想要 ×\(chosen)", "Want ×\(chosen)") : lang.t("点击 +1", "Tap +1"),
                                badgeCount: chosen,
                                isEnabled: chosen < 4
                            ) {
                                if chosen < 4 {
                                    requesting[res] = chosen + 1
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                // Natural-Language Pitch (read by LLM Agents!)
                HStack(spacing: 8) {
                    Text("💬")
                    TextField(
                        lang.t("外交话术（可选）：谁有矿石？开个价吧，好商量！", "Optional pitch: Who has Ore? Name your price!"),
                        text: $diplomacyPitch
                    )
                    .textFieldStyle(.roundedBorder)
                }

                // Send Proposal / Open Inquiry Button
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
                            Image(systemName: (hasOffer && hasReq) ? "paperplane.fill" : "megaphone.fill")
                        }
                        Text(orchestrator.isEvaluatingTrade
                             ? lang.t("等待 AI Agent 思考报价...", "Waiting for AI Agent bids...")
                             : submitTitle)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(
                    tint: (hasOffer && hasReq) ? IsleTheme.emeraldAccent : IsleTheme.oakMid,
                    isDisabled: !offerValid || orchestrator.isEvaluatingTrade
                ))
                .disabled(!offerValid || orchestrator.isEvaluatingTrade)

                // Live Agent Replies & Competing Bids
                if !engine.pendingTradeReplies.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang.t("AI Agent 报价与回复（点选最划算的成交）", "AI Agent Bids & Responses"))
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

    private func tradeTrayBox(
        title: String,
        emptyHint: String,
        bundle: [ResourceType: Int],
        accent: Color,
        onRemoveOne: @escaping (ResourceType) -> Void,
        onClear: @escaping () -> Void
    ) -> some View {
        let sortedItems = ResourceType.allCases.compactMap { res -> (ResourceType, Int)? in
            guard let count = bundle[res], count > 0 else { return nil }
            return (res, count)
        }

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(IsleTheme.inkDark)
                    .lineLimit(1)
                Spacer()
                if !sortedItems.isEmpty {
                    Button(lang.t("清空", "Clear"), action: onClear)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                }
            }

            if sortedItems.isEmpty {
                Text(emptyHint)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(IsleTheme.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(IsleTheme.goldAccent.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(sortedItems, id: \.0) { res, count in
                            Button {
                                onRemoveOne(res)
                            } label: {
                                VStack(spacing: 1) {
                                    Text(res.emoji)
                                        .font(.system(size: 18))
                                    Text("×\(count)")
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                }
                                .frame(width: 44, height: 50)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(LinearGradient(colors: [res.cardGradientTop, res.cardGradientBottom], startPoint: .top, endPoint: .bottom))
                                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.7), lineWidth: 1.4))
                                )
                                .overlay(alignment: .topTrailing) {
                                    Text("−")
                                        .font(.system(size: 10, weight: .black))
                                        .foregroundColor(.white)
                                        .frame(width: 15, height: 15)
                                        .background(Circle().fill(IsleTheme.crimsonAccent))
                                        .offset(x: 4, y: -4)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                    .padding(.trailing, 4)
                }
                .frame(minHeight: 54)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(IsleTheme.parchment)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(sortedItems.isEmpty ? IsleTheme.parchmentEdge : accent.opacity(0.65), lineWidth: 1.6)
                )
        )
    }

    private func directTradeResourceCard(
        resource: ResourceType,
        bottomLabel: String,
        badgeCount: Int,
        isEnabled: Bool,
        isSelectedHighlight: Bool = false,
        onTap: @escaping () -> Void
    ) -> some View {
        Button(action: onTap) {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 3) {
                    Text(resource.emoji)
                        .font(.system(size: 24))
                    Text(resource.name(lang))
                        .font(.system(size: 11, weight: .heavy, design: .serif))
                        .foregroundColor(isEnabled ? .white : IsleTheme.inkMuted)
                        .lineLimit(1)
                    Text(bottomLabel)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(isEnabled ? Color.white.opacity(0.92) : IsleTheme.inkMuted.opacity(0.75))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.black.opacity(isEnabled ? 0.24 : 0.08)))
                }
                .frame(maxWidth: .infinity, minHeight: 76)
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            isEnabled
                                ? LinearGradient(colors: [resource.cardGradientTop, resource.cardGradientBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [resource.cardGradientTop.opacity(0.20), resource.cardGradientBottom.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    (isSelectedHighlight || badgeCount > 0) ? IsleTheme.goldAccent : (isEnabled ? Color.white.opacity(0.65) : resource.cardColor.opacity(0.35)),
                                    lineWidth: (isSelectedHighlight || badgeCount > 0) ? 2.6 : 1.4
                                )
                        )
                        .shadow(color: isEnabled ? resource.cardColor.opacity(0.32) : .clear, radius: 4, y: 2)
                )

                if badgeCount > 0 {
                    Text("×\(badgeCount)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(IsleTheme.inkDark)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(IsleTheme.goldAccent).overlay(Capsule().strokeBorder(Color.white, lineWidth: 1)))
                        .offset(x: 4, y: -6)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }

    private func agentReplyCard(_ reply: AgentTradeReply) -> some View {
        let agent = engine.players[reply.responderId]
        let isOpenMode = (engine.activeTradeOffer?.mode != .fixed)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(agent.persona.avatar) \(agent.name)")
                    .font(.subheadline.weight(.bold))
                Text("🃏\(agent.totalResourceCount)")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(IsleTheme.inkMuted)
                if reply.usedLLM {
                    Text("LLM")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(IsleTheme.llmViolet))
                }
                Spacer()
                decisionTag(reply.decision, isOpenMode: isOpenMode)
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
                let iCanAfford = player.canAfford(agentWants)
                let agentCanAfford = agent.canAfford(agentGives)
                let dealReady = iCanAfford && agentCanAfford

                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t(
                        "\(isOpenMode ? "Agent 报价" : "反提案")：你给 \(engine.formatResourceBundle(agentWants)) ⇄ 获得 \(engine.formatResourceBundle(agentGives))",
                        "\(isOpenMode ? "Agent Bid" : "Counter"): You give \(engine.formatResourceBundle(agentWants)) ⇄ Get \(engine.formatResourceBundle(agentGives))"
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
                        Text(dealReady
                             ? lang.t("接受 \(agent.name) 的报价并成交", "Accept \(agent.name)'s Deal")
                             : lang.t("你的手牌不足（需要 \(engine.formatResourceBundle(agentWants))）", "Need \(engine.formatResourceBundle(agentWants))"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OakButtonStyle(
                        tint: dealReady ? IsleTheme.emeraldAccent : IsleTheme.oakMid,
                        isDisabled: !dealReady
                    ))
                    .disabled(!dealReady)
                }

            case .decline:
                EmptyView()
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(IsleTheme.parchmentEdge, lineWidth: 1))
    }

    private func decisionTag(_ decision: AgentResponseDecision, isOpenMode: Bool) -> some View {
        switch decision {
        case .accept:
            return Text(lang.t("同意成交", "Accepts"))
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.emeraldAccent)
        case .counter:
            return Text(isOpenMode ? lang.t("主动报价", "Proposes Deal") : lang.t("提出反报价", "Counter-Offer"))
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.goldAccent)
        case .decline:
            return Text(lang.t("婉拒", "Declines"))
                .font(.caption.weight(.bold))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Catan-Style Tap-Card Harbor Bank Tab

    private var harborBankTab: some View {
        let rate = engine.bestBankTradeRate(for: player.id, giving: bankGive)
        let canExecute = bankGive != bankReceive && player.count(of: bankGive) >= rate

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Visual Exchange Banner
                HStack(spacing: 14) {
                    VStack(spacing: 2) {
                        Text("\(rate)× \(bankGive.emoji)")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                        Text("\(bankGive.name(lang)) · \(lang.t("持有 \(player.count(of: bankGive))", "Have \(player.count(of: bankGive))"))")
                            .font(.caption.weight(.bold))
                            .foregroundColor(player.count(of: bankGive) >= rate ? IsleTheme.emeraldAccent : IsleTheme.crimsonAccent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))

                    Text("⇄")
                        .font(.title2.weight(.black))
                        .foregroundColor(IsleTheme.oakMid)

                    VStack(spacing: 2) {
                        Text("1× \(bankReceive.emoji)")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                        Text(bankReceive.name(lang))
                            .font(.caption.weight(.bold))
                            .foregroundColor(IsleTheme.inkDark)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(IsleTheme.parchment))
                }

                // Direct Tap Row 1: Tap resource to GIVE (shows harbor rate & stock right on the card)
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("👇 点击要交出的资源（自动套用港口最优汇率）", "👇 Tap Resource to GIVE (Best Harbor Rate Applied)"))
                        .font(.caption.weight(.heavy))
                        .foregroundColor(IsleTheme.inkDark)

                    HStack(spacing: 8) {
                        ForEach(ResourceType.allCases) { res in
                            let rr = engine.bestBankTradeRate(for: player.id, giving: res)
                            let have = player.count(of: res)
                            let canAfford = have >= rr
                            directTradeResourceCard(
                                resource: res,
                                bottomLabel: "\(have)/\(rr) (\(rr):1)",
                                badgeCount: bankGive == res ? rr : 0,
                                isEnabled: true,
                                isSelectedHighlight: bankGive == res
                            ) {
                                bankGive = res
                                if bankReceive == res {
                                    bankReceive = ResourceType.allCases.first(where: { $0 != res }) ?? .ore
                                }
                            }
                            .opacity(canAfford ? 1.0 : 0.58)
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                // Direct Tap Row 2: Tap resource to RECEIVE
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.t("👇 点击想换取的 1 张资源", "👇 Tap 1 Resource to RECEIVE"))
                        .font(.caption.weight(.heavy))
                        .foregroundColor(IsleTheme.inkDark)

                    HStack(spacing: 8) {
                        ForEach(ResourceType.allCases) { res in
                            directTradeResourceCard(
                                resource: res,
                                bottomLabel: bankReceive == res ? lang.t("已选 +1", "Selected +1") : lang.t("点选", "Pick"),
                                badgeCount: bankReceive == res ? 1 : 0,
                                isEnabled: res != bankGive,
                                isSelectedHighlight: bankReceive == res
                            ) {
                                if res != bankGive {
                                    bankReceive = res
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(IsleTheme.parchmentWarm.opacity(0.55)))

                Button {
                    if engine.executeBankTrade(give: bankGive, receive: bankReceive) {
                        dismiss()
                    }
                } label: {
                    Text(canExecute
                         ? lang.t("⚓ 立即兑换：\(rate)\(bankGive.emoji) → 1\(bankReceive.emoji)", "⚓ Trade Now: \(rate)\(bankGive.emoji) → 1\(bankReceive.emoji)")
                         : lang.t("需要至少 \(rate) 张 \(bankGive.name(lang))（当前 \(player.count(of: bankGive)) 张）", "Need \(rate) \(bankGive.name(lang)) (Have \(player.count(of: bankGive)))"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent, isDisabled: !canExecute))
                .disabled(!canExecute)
            }
            .padding()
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
