import SwiftUI

// MARK: - Top Handcrafted Oak Status Bar

public struct TopOakStatusBar: View {
    @ObservedObject public var engine: GameEngine
    @ObservedObject public var orchestrator: AgentOrchestrator
    public var onShowRules: () -> Void
    public var onReturnLobby: () -> Void

    public var body: some View {
        HStack(spacing: 12) {
            // Back to Lobby
            Button(action: onReturnLobby) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                    Text(engine.language.t("大厅", "Lobby"))
                }
                .font(.caption.weight(.bold))
                .foregroundColor(IsleTheme.parchment)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.26)))
            }
            .buttonStyle(.plain)

            // Turn & Active Player Pill
            if !engine.players.isEmpty {
                HStack(spacing: 8) {
                    Circle()
                        .fill(engine.currentPlayer.color.color)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.2))
                    Text(phaseBannerText())
                        .font(.system(.subheadline, design: .serif).weight(.semibold))
                        .foregroundColor(IsleTheme.parchment)
                        .lineLimit(1)
                    if let thinkingId = engine.thinkingPlayerId, engine.players.indices.contains(thinkingId) {
                        HStack(spacing: 4) {
                            ProgressView()
                                .scaleEffect(0.68)
                                .tint(IsleTheme.goldAccent)
                            Text(engine.players[thinkingId].controller == .llmAgent
                                 ? engine.language.t("LLM 思考中", "LLM Thinking")
                                 : engine.language.t("思考中", "Thinking"))
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(IsleTheme.goldAccent)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.black.opacity(0.32)))
                    }
                }
            }

            Spacer()

            // Wooden Dice Display
            if let dice = engine.lastDice {
                HStack(spacing: 6) {
                    WoodenDieFaceView(value: dice.0)
                    WoodenDieFaceView(value: dice.1)
                    Text("= \(dice.0 + dice.1)")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        .monospacedDigit()
                        .foregroundColor((dice.0 + dice.1) == 7 ? Color(red: 1.0, green: 0.45, blue: 0.40) : IsleTheme.goldAccent)
                        .padding(.trailing, 2)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.black.opacity(0.28)))
            }

            // Target VP Badge
            HStack(spacing: 4) {
                Image(systemName: "crown.fill")
                    .font(.caption2)
                    .foregroundColor(IsleTheme.goldAccent)
                Text("\(engine.targetVP) VP")
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.parchment)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.black.opacity(0.24)))

            // Pause/Resume AI (handy for spectator mode or slow thinking)
            Button {
                orchestrator.isPaused.toggle()
                if !orchestrator.isPaused {
                    orchestrator.scheduleStepIfNeeded(for: engine)
                }
            } label: {
                Image(systemName: orchestrator.isPaused ? "play.fill" : "pause.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(orchestrator.isPaused ? IsleTheme.goldAccent : IsleTheme.parchment)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.26)))
            }
            .buttonStyle(.plain)

            // Sound Toggle
            Button {
                engine.soundEnabled.toggle()
            } label: {
                Image(systemName: engine.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.parchment)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.26)))
            }
            .buttonStyle(.plain)

            // Language Toggle
            Button {
                engine.language = (engine.language == .zh ? .en : .zh)
            } label: {
                Text(engine.language == .zh ? "EN" : "中")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(IsleTheme.parchment)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.26)))
            }
            .buttonStyle(.plain)

            // Rules Reference
            Button(action: onShowRules) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.subheadline)
                    .foregroundColor(IsleTheme.parchment)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.black.opacity(0.26)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            IsleTheme.oakBarGradient
                .overlay(
                    Rectangle()
                        .fill(IsleTheme.oakGoldTrim.opacity(0.38))
                        .frame(height: 1.5),
                    alignment: .bottom
                )
        )
    }

    private func phaseBannerText() -> String {
        let lang = engine.language
        let p = engine.currentPlayer
        switch engine.phase {
        case .setupSettlement(let round):
            return p.isHuman
                ? lang.t("开局第 \(round) 轮 · \(p.name)：点击金色圆点建造据点", "Setup R\(round) · \(p.name): Tap a golden node for your Outpost")
                : lang.t("开局第 \(round) 轮 · \(p.name) 正在选址建据点", "Setup R\(round) · \(p.name) placing Outpost")
        case .setupRoad(let round, _):
            return p.isHuman
                ? lang.t("开局第 \(round) 轮 · \(p.name)：点击金色边线修建道路", "Setup R\(round) · \(p.name): Tap a glowing edge for your Road")
                : lang.t("开局第 \(round) 轮 · \(p.name) 正在铺设初始道路", "Setup R\(round) · \(p.name) placing Road")
        case .preRoll:
            return p.isHuman
                ? lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：请掷骰（或先出卫兵卡）", "Turn \(engine.turnNumber) · \(p.name): Roll Dice (or play Guard)")
                : lang.t("第 \(engine.turnNumber) 回合 · \(p.name) 准备掷骰", "Turn \(engine.turnNumber) · \(p.name) rolling")
        case .discarding(let pending):
            let name = pending.first.map { engine.players[$0].name } ?? ""
            return lang.t("7 点海盗警报！等待 \(name) 弃牌", "Bandit 7! Waiting for \(name) to discard")
        case .movingRobber:
            return p.isHuman
                ? lang.t("\(p.name)：点击任意其他地形块移动海盗", "\(p.name): Tap another hex to move the Bandit")
                : lang.t("\(p.name) 正在调动海盗", "\(p.name) relocating the Bandit")
        case .choosingRobberVictim:
            return lang.t("\(p.name)：选择要抽取资源牌的对手", "\(p.name): Choose a rival to steal from")
        case .roadBuildingFree(let rem):
            return lang.t("\(p.name)：拓路令生效，点击棋盘修免费道路（余 \(rem) 条）", "\(p.name): Road Charter — place \(rem) free road(s)")
        case .mainActions:
            return p.isHuman
                ? lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：建造、交易或结束回合", "Turn \(engine.turnNumber) · \(p.name): Build, Trade, or End Turn")
                : lang.t("第 \(engine.turnNumber) 回合 · \(p.name) 行动中", "Turn \(engine.turnNumber) · \(p.name)'s Turn")
        case .gameOver(let winnerId):
            return lang.t("🏆 \(engine.players[winnerId].name) 赢得本局胜利！", "🏆 \(engine.players[winnerId].name) Wins IsleCraft!")
        }
    }
}

private struct WoodenDieFaceView: View {
    let value: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(IsleTheme.parchment)
                .frame(width: 24, height: 24)
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(IsleTheme.oakMid, lineWidth: 1.4))
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            Text("\(value)")
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(IsleTheme.inkDark)
        }
    }
}

// MARK: - Bottom Hand & Build Command Dock

public struct BottomHandActionDock: View {
    @ObservedObject public var engine: GameEngine
    public var onRollDice: () -> Void
    public var onOpenTrade: () -> Void
    public var onOpenDevCards: () -> Void
    public var onEndTurn: () -> Void
    public var onHoverChange: ((HoverTooltipInfo?) -> Void)? = nil

    /// Shows the currently active human player's hand, or falls back to the first human (or active AI in spectator mode).
    private var inspectedPlayer: PlayerState? {
        guard !engine.players.isEmpty else { return nil }
        if engine.currentPlayer.isHuman { return engine.currentPlayer }
        if let firstHuman = engine.players.first(where: { $0.isHuman }) { return firstHuman }
        return engine.currentPlayer
    }

    public var body: some View {
        if let player = inspectedPlayer {
            let isMyTurn = (player.id == engine.currentPlayerIndex && player.isHuman)
            let lang = engine.language

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    // Clear Inventory Owner & Total Count Panel + 5 Large Color-Coded Resource Cards
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(player.color.color)
                                    .frame(width: 11, height: 11)
                                Text(lang.t("我的材料", "My Resources"))
                                    .font(.system(.caption, design: .serif).weight(.heavy))
                                    .foregroundColor(IsleTheme.inkDark)
                                    .lineLimit(1)
                            }
                            HStack(spacing: 4) {
                                Text("🃏 \(player.totalResourceCount) \(lang.t("张", "cards"))")
                                    .font(.system(.caption, design: .rounded).weight(.black))
                                    .monospacedDigit()
                                    .foregroundColor(player.totalResourceCount > 7 ? .white : IsleTheme.inkDark)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(
                                        Capsule().fill(player.totalResourceCount > 7 ? IsleTheme.crimsonAccent : IsleTheme.parchmentWarm)
                                    )
                            }
                            if player.totalResourceCount > 7 {
                                Text(lang.t("⚠️ 7点须弃半", "⚠️ >7 Bandit"))
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(IsleTheme.crimsonAccent)
                            }
                        }
                        .frame(width: 88, alignment: .leading)

                        HStack(spacing: 8) {
                            ForEach(ResourceType.allCases) { res in
                                ResourceCardChip(
                                    resource: res,
                                    count: player.count(of: res),
                                    language: lang,
                                    tradeRate: engine.bestBankTradeRate(for: player.id, giving: res),
                                    productionPips: engine.expectedPips(for: player.id, resource: res),
                                    compact: false,
                                    onHoverChange: onHoverChange
                                )
                            }
                        }
                    }

                    Spacer(minLength: 8)

                    // Primary Turn Controls
                    if isMyTurn {
                        turnActionButtons(player: player, lang: lang)
                    } else {
                        HStack(spacing: 8) {
                            if !player.isHuman {
                                Text(lang.t("全 AI 观战模式", "Spectating AI Match"))
                                    .font(.system(.caption, design: .serif).weight(.semibold))
                                    .foregroundColor(IsleTheme.inkMuted)
                            } else {
                                Text(lang.t("等待 \(engine.currentPlayer.name) 行动...", "Waiting for \(engine.currentPlayer.name)..."))
                                    .font(.system(.caption, design: .serif).weight(.semibold))
                                    .foregroundColor(IsleTheme.inkMuted)
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                }

                // Interactive Build Mode Row (visible during human mainActions)
                if isMyTurn && engine.phase == .mainActions {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            buildModeButton(
                                mode: .road,
                                emoji: "🛤️",
                                title: lang.t("修路", "Road"),
                                cost: BuildCost.road,
                                effect: lang.t("连接据点；≥5 条可夺最长商道 (+2 VP)", "Connects sites; ≥5 claims Longest Route (+2 VP)"),
                                player: player,
                                enabled: player.canAfford(BuildCost.road) && !engine.legalRoadEdges(for: player.id).isEmpty
                            )

                            buildModeButton(
                                mode: .settlement,
                                emoji: "🏠",
                                title: lang.t("建据点", "Outpost"),
                                cost: BuildCost.settlement,
                                effect: lang.t("+1 VP，每次匹配骰点产 1 张资源", "+1 VP, yields 1 resource per matching roll"),
                                player: player,
                                enabled: player.canAfford(BuildCost.settlement) && !engine.legalSettlementVertices(for: player.id).isEmpty
                            )

                            buildModeButton(
                                mode: .city,
                                emoji: "🏰",
                                title: lang.t("升城堡", "Citadel"),
                                cost: BuildCost.city,
                                effect: lang.t("升级己方据点，+1 VP 且产出翻倍", "Upgrades your Outpost (+1 VP & 2× yield)"),
                                player: player,
                                enabled: player.canAfford(BuildCost.city) && !engine.legalCityVertices(for: player.id).isEmpty
                            )

                            Button {
                                _ = engine.buyDevCard()
                            } label: {
                                VStack(spacing: 3) {
                                    Text("📜 \(lang.t("购进步卡", "Buy Card")) (\(engine.devDeck.count))")
                                        .font(.caption.weight(.bold))
                                    CostPillsRow(cost: BuildCost.devCard)
                                }
                            }
                            .buttonStyle(OakButtonStyle(
                                tint: IsleTheme.oakMid,
                                isDisabled: !player.canAfford(BuildCost.devCard) || engine.devDeck.isEmpty
                            ))
                            .disabled(!player.canAfford(BuildCost.devCard) || engine.devDeck.isEmpty)
                            .onHover { hovering in
                                onHoverChange?(hovering ? buildCostTooltip(
                                    icon: "📜",
                                    title: lang.t("购买进步卡（余 \(engine.devDeck.count) 张）", "Buy Progress Card (\(engine.devDeck.count) left)"),
                                    cost: BuildCost.devCard,
                                    effect: lang.t("随机获得卫兵、隐藏胜利点、拓路令、丰年恩赐或独占卡", "Draw Guard, hidden VP, Road Charter, Harvest Bounty, or Trade Decree"),
                                    player: player
                                ) : nil)
                            }

                            Button(action: onOpenTrade) {
                                VStack(spacing: 2) {
                                    Text("⚖️ \(lang.t("交易/询价", "Trade & Bids"))")
                                        .font(.caption.weight(.bold))
                                    Text(lang.t("开放询价 / 港口", "Open Bid / Harbor"))
                                        .font(.system(size: 10))
                                        .opacity(0.9)
                                }
                            }
                            .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent))

                            Button(action: onOpenDevCards) {
                                VStack(spacing: 2) {
                                    Text("🃏 \(lang.t("进步卡", "Cards")) (\(player.unplayedDevCards.count))")
                                        .font(.caption.weight(.bold))
                                    Text(lang.t("查看 / 打出", "View / Play"))
                                        .font(.system(size: 10))
                                        .opacity(0.9)
                                }
                            }
                            .buttonStyle(OakButtonStyle(tint: IsleTheme.llmViolet))
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .parchmentPanel(cornerRadius: 16)
        }
    }

    @ViewBuilder
    private func turnActionButtons(player: PlayerState, lang: AppLanguage) -> some View {
        switch engine.phase {
        case .preRoll:
            HStack(spacing: 8) {
                if !player.playableDevCards(currentTurn: engine.turnNumber).filter({ $0.type == .knight }).isEmpty {
                    Button(action: onOpenDevCards) {
                        Label(lang.t("先出卫兵", "Play Guard"), systemImage: "shield.fill")
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.llmViolet))
                }
                Button(action: onRollDice) {
                    Label(lang.t("掷骰子", "Roll Dice"), systemImage: "die.face.5.fill")
                        .font(.system(.headline, design: .serif).weight(.bold))
                }
                .buttonStyle(OakButtonStyle(tint: IsleTheme.crimsonAccent))
            }

        case .mainActions:
            Button(action: onEndTurn) {
                Label(lang.t("结束回合", "End Turn"), systemImage: "arrow.right.circle.fill")
                    .font(.system(.subheadline, design: .serif).weight(.bold))
            }
            .buttonStyle(OakButtonStyle(tint: IsleTheme.crimsonAccent))

        case .setupSettlement:
            Text(lang.t("👆 点击岛上金色圆点放置据点", "👆 Tap a golden circle on the board"))
                .font(.caption.weight(.semibold))
                .foregroundColor(IsleTheme.oakMid)

        case .setupRoad:
            Text(lang.t("👆 点击相邻金色边线修建道路", "👆 Tap an adjacent glowing edge"))
                .font(.caption.weight(.semibold))
                .foregroundColor(IsleTheme.oakMid)

        case .movingRobber:
            Text(lang.t("🏴‍☠️ 点击任意地形块移动海盗", "🏴‍☠️ Tap another hex to move Bandit"))
                .font(.caption.weight(.semibold))
                .foregroundColor(IsleTheme.crimsonAccent)

        case .roadBuildingFree(let rem):
            Text(lang.t("🛤️ 点击棋盘修建免费道路（余 \(rem) 条）", "🛤️ Tap board for \(rem) free road(s)"))
                .font(.caption.weight(.semibold))
                .foregroundColor(IsleTheme.emeraldAccent)

        default:
            EmptyView()
        }
    }

    private func buildModeButton(
        mode: BuildToolMode,
        emoji: String,
        title: String,
        cost: [ResourceType: Int],
        effect: String,
        player: PlayerState,
        enabled: Bool
    ) -> some View {
        let isSelected = (engine.buildToolMode == mode)
        return Button {
            engine.buildToolMode = isSelected ? .none : mode
        } label: {
            VStack(spacing: 3) {
                Text("\(emoji) \(title)")
                    .font(.caption.weight(.bold))
                CostPillsRow(cost: cost)
            }
        }
        .buttonStyle(OakButtonStyle(
            tint: isSelected ? IsleTheme.goldAccent : IsleTheme.oakMid,
            textColor: isSelected ? IsleTheme.inkDark : IsleTheme.parchment,
            isDisabled: !enabled
        ))
        .disabled(!enabled)
        .onHover { hovering in
            onHoverChange?(hovering ? buildCostTooltip(icon: emoji, title: title, cost: cost, effect: effect, player: player) : nil)
        }
    }

    private func buildCostTooltip(
        icon: String,
        title: String,
        cost: [ResourceType: Int],
        effect: String,
        player: PlayerState
    ) -> HoverTooltipInfo {
        let lang = engine.language
        let parts = ResourceType.allCases.compactMap { res -> String? in
            guard let req = cost[res], req > 0 else { return nil }
            let have = player.count(of: res)
            let ok = have >= req ? "✓" : "(\(lang.t("缺", "need")) \(req - have))"
            return "\(res.emoji)\(res.name(lang))×\(req) \(ok)"
        }
        let affordable = player.canAfford(cost)
        return HoverTooltipInfo(
            icon: icon,
            title: title,
            subtitle: parts.joined(separator: "  "),
            detail: effect,
            accentColor: affordable ? IsleTheme.emeraldAccent : IsleTheme.oakMid
        )
    }
}

// MARK: - Crystal-Clear Live VP Scoreboard & Opponent Card Counts (Right Sidebar)

public struct PlayersScoreboardView: View {
    @ObservedObject public var engine: GameEngine

    private var highestVisibleVP: Int {
        engine.players.map { engine.visibleVP(for: $0.id) }.max() ?? 0
    }

    public var body: some View {
        let lang = engine.language
        let topVP = highestVisibleVP

        VStack(alignment: .leading, spacing: 8) {
            // Clear Scoreboard Header
            HStack {
                Label(
                    lang.t("实时比分 & 手牌数", "Scoreboard & Cards"),
                    systemImage: "trophy.fill"
                )
                .font(.system(.subheadline, design: .serif).weight(.heavy))
                .foregroundColor(IsleTheme.inkDark)

                Spacer()

                Text(lang.t("目标 \(engine.targetVP) 分", "Goal: \(engine.targetVP) VP"))
                    .font(.caption2.weight(.bold))
                    .foregroundColor(IsleTheme.oakMid)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(IsleTheme.parchment))
            }

            ForEach(engine.players) { player in
                let isActive = (player.id == engine.currentPlayerIndex)
                let isThinking = (engine.thinkingPlayerId == player.id)
                let showFullVP = player.isHuman || engine.isGameOver
                let vp = showFullVP ? engine.totalVP(for: player.id) : engine.visibleVP(for: player.id)
                let isLeader = topVP > 0 && engine.visibleVP(for: player.id) == topVP
                let isMatchPoint = vp >= engine.targetVP - 2
                let handCount = player.totalResourceCount
                let handRisk = handCount > 7
                let progress = min(1.0, max(0.0, Double(vp) / Double(max(1, engine.targetVP))))

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        // Avatar & Color Ring
                        ZStack(alignment: .topLeading) {
                            Circle()
                                .fill(player.color.color)
                                .frame(width: 34, height: 34)
                                .overlay(Circle().strokeBorder(isActive ? IsleTheme.goldAccent : Color.white, lineWidth: isActive ? 2.5 : 1.5))
                            Text(player.isHuman ? "👤" : player.persona.avatar)
                                .font(.system(size: 15))
                                .frame(width: 34, height: 34)
                            if isLeader {
                                Text("👑")
                                    .font(.system(size: 11))
                                    .offset(x: -4, y: -5)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(player.name)
                                    .font(.system(.subheadline, design: .serif).weight(.bold))
                                    .foregroundColor(IsleTheme.inkDark)
                                    .lineLimit(1)

                                Text(player.controller.badgeText)
                                    .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4.5)
                                    .padding(.vertical, 1)
                                    .background(
                                        Capsule().fill(
                                            player.controller == .llmAgent
                                                ? IsleTheme.llmViolet
                                                : (player.isHuman ? IsleTheme.emeraldAccent : IsleTheme.oakMid)
                                        )
                                    )

                                if isThinking {
                                    ProgressView().scaleEffect(0.55)
                                }
                            }

                            // Crisp secondary stats (buildings, road, knights, dev cards)
                            HStack(spacing: 6) {
                                Text("🏠\(player.settlementsBuilt)")
                                Text("🏰\(player.citiesBuilt)")
                                Text("🛤️\(player.longestRoadLength)\(engine.longestRoadHolderId == player.id ? "👑" : "")")
                                Text("🛡️\(player.knightsPlayed)\(engine.largestArmyHolderId == player.id ? "👑" : "")")
                                if player.unplayedDevCards.count > 0 {
                                    Text("📜\(player.unplayedDevCards.count)")
                                }
                            }
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(IsleTheme.inkMuted)
                        }

                        Spacer(minLength: 4)

                        // PROMINENT Opponent / Player Resource Card Count Pill
                        VStack(spacing: 0) {
                            HStack(spacing: 2) {
                                Text("🃏")
                                    .font(.system(size: 11))
                                Text("\(handCount)")
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(handRisk ? .white : IsleTheme.inkDark)
                            }
                            Text(handRisk ? lang.t("超7张!", ">7!") : lang.t("张牌", "cards"))
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(handRisk ? Color.white.opacity(0.92) : IsleTheme.inkMuted)
                        }
                        .frame(width: 46, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(handRisk ? IsleTheme.crimsonAccent : IsleTheme.parchment)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(handRisk ? Color.white.opacity(0.6) : IsleTheme.oakMid.opacity(0.55), lineWidth: 1.4)
                                )
                        )

                        // PROMINENT Live VP Score Pill (e.g. 6/10 VP)
                        VStack(spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 1) {
                                Text("\(vp)")
                                    .font(.system(size: 18, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(isMatchPoint ? .white : player.color.color)
                                Text("/\(engine.targetVP)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(isMatchPoint ? Color.white.opacity(0.85) : IsleTheme.inkMuted)
                            }
                            Text(isMatchPoint ? lang.t("🔥赛点", "🔥WIN?") : "VP")
                                .font(.system(size: 8.5, weight: .heavy))
                                .foregroundColor(isMatchPoint ? IsleTheme.goldAccent : IsleTheme.inkMuted)
                        }
                        .frame(width: 54, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isMatchPoint ? IsleTheme.crimsonAccent : IsleTheme.parchment)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(isActive ? player.color.color : IsleTheme.parchmentEdge, lineWidth: isActive ? 2 : 1.4)
                                )
                        )
                    }

                    // Visual VP Score Progress Bar
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(IsleTheme.parchmentEdge.opacity(0.45))
                            Capsule()
                                .fill(player.color.color)
                                .frame(width: max(6, barGeo.size.width * progress))
                        }
                    }
                    .frame(height: 5)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isActive ? player.color.lightTint : IsleTheme.parchmentWarm.opacity(0.58))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isActive ? player.color.color : IsleTheme.parchmentEdge.opacity(0.85), lineWidth: isActive ? 2 : 1)
                        )
                )
            }
        }
    }
}

// MARK: - Victory Celebration Overlay

public struct VictoryOverlayView: View {
    @ObservedObject public var engine: GameEngine
    public let winnerId: Int
    public var onPlayAgain: () -> Void
    public var onReturnLobby: () -> Void

    public var body: some View {
        let winner = engine.players[winnerId]
        let lang = engine.language

        ZStack {
            Color.black.opacity(0.58).ignoresSafeArea()

            VStack(spacing: 18) {
                Text("🏆")
                    .font(.system(size: 56))
                Text(lang.t("海岛霸主诞生！", "Champion of the Isle!"))
                    .font(.system(.title, design: .serif).weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)

                HStack(spacing: 10) {
                    Circle()
                        .fill(winner.color.color)
                        .frame(width: 24, height: 24)
                    Text("\(winner.name) · \(engine.totalVP(for: winnerId)) VP")
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .foregroundColor(IsleTheme.crimsonAccent)
                }

                // Breakdown table
                VStack(spacing: 8) {
                    ForEach(engine.players.sorted { engine.totalVP(for: $0.id) > engine.totalVP(for: $1.id) }) { p in
                        HStack {
                            Circle().fill(p.color.color).frame(width: 12, height: 12)
                            Text(p.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(IsleTheme.inkDark)
                            Spacer()
                            Text("🏠\(p.settlementsBuilt)  🏰\(p.citiesBuilt)  🏛️\(p.hiddenVPCardsCount)")
                                .font(.caption)
                                .foregroundColor(IsleTheme.inkMuted)
                            Text("\(engine.totalVP(for: p.id)) VP")
                                .font(.subheadline.weight(.heavy))
                                .foregroundColor(IsleTheme.inkDark)
                                .frame(width: 54, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(IsleTheme.parchment))
                    }
                }

                HStack(spacing: 12) {
                    Button(action: onReturnLobby) {
                        Text(lang.t("返回大厅配置", "Back to Lobby"))
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.oakMid))

                    Button(action: onPlayAgain) {
                        Text(lang.t("再来一局新海岛", "New Island Match"))
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.crimsonAccent))
                }
            }
            .padding(26)
            .frame(maxWidth: 460)
            .parchmentPanel(cornerRadius: 22)
            .padding(20)
        }
    }
}
