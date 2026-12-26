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

            // Authentic 3x3 Pip-Dot Catan Dice Display
            if let dice = engine.lastDice {
                let sum = dice.0 + dice.1
                HStack(spacing: 6) {
                    PipDieView(value: dice.0, size: 28, style: .ivory)
                    PipDieView(value: dice.1, size: 28, style: .crimson)
                    Text("\(sum)")
                        .font(.system(.subheadline, design: .rounded).weight(.black))
                        .monospacedDigit()
                        .foregroundColor(sum == 7 ? Color(red: 1.0, green: 0.45, blue: 0.40) : ((sum == 6 || sum == 8) ? Color(red: 1.0, green: 0.72, blue: 0.35) : IsleTheme.goldAccent))
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.black.opacity(0.32)))
                .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.45), lineWidth: 1))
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
                ? lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：点击桌面骰子掷骰", "Turn \(engine.turnNumber) · \(p.name): Tap Dice to Roll")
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
            if p.isHuman {
                if engine.buildToolMode == .none {
                    var ready: [String] = []
                    if p.canAfford(BuildCost.road) && !engine.legalRoadEdges(for: p.id).isEmpty {
                        ready.append(lang.t("🛤️修路", "🛤️Road"))
                    }
                    if p.canAfford(BuildCost.settlement) && !engine.legalSettlementVertices(for: p.id).isEmpty {
                        ready.append(lang.t("🏠建据点", "🏠Outpost"))
                    }
                    if p.canAfford(BuildCost.city) && !engine.legalCityVertices(for: p.id).isEmpty {
                        ready.append(lang.t("🏰升城堡", "🏰Citadel"))
                    }
                    if !ready.isEmpty {
                        let list = ready.joined(separator: " / ")
                        return lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：直接点棋盘发光处【\(list)】", "Turn \(engine.turnNumber) · \(p.name): Tap glowing spots [\(list)]")
                    }
                    return lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：材料暂不足建造，可交易或结束回合", "Turn \(engine.turnNumber) · \(p.name): Need resources to build — Trade or End Turn")
                }
                return lang.t("第 \(engine.turnNumber) 回合 · \(p.name)：点击棋盘完成建造，或切换操作", "Turn \(engine.turnNumber) · \(p.name): Tap glowing board spot to build")
            }
            return lang.t("第 \(engine.turnNumber) 回合 · \(p.name) 行动中", "Turn \(engine.turnNumber) · \(p.name)'s Turn")
        case .gameOver(let winnerId):
            return lang.t("🏆 \(engine.players[winnerId].name) 赢得本局胜利！", "🏆 \(engine.players[winnerId].name) Wins IsleCraft!")
        }
    }
}

// MARK: - Catan Universe Style Authentic 3x3 Pipped 3D Dice

public enum PipDieStyle {
    case ivory
    case crimson
}

public struct PipDieView: View {
    public let value: Int
    public var size: CGFloat = 44
    public var style: PipDieStyle = .ivory

    public init(value: Int, size: CGFloat = 44, style: PipDieStyle = .ivory) {
        self.value = max(1, min(6, value))
        self.size = size
        self.style = style
    }

    private func hasPip(row: Int, col: Int) -> Bool {
        switch value {
        case 1: return row == 1 && col == 1
        case 2: return (row == 0 && col == 2) || (row == 2 && col == 0)
        case 3: return (row == 0 && col == 2) || (row == 1 && col == 1) || (row == 2 && col == 0)
        case 4: return (row == 0 || row == 2) && (col == 0 || col == 2)
        case 5: return ((row == 0 || row == 2) && (col == 0 || col == 2)) || (row == 1 && col == 1)
        case 6: return col == 0 || col == 2
        default: return false
        }
    }

    public var body: some View {
        let corner = size * 0.22
        let pipSize = value == 1 ? size * 0.25 : size * 0.185
        let inset = size * 0.15

        let topColor: Color = style == .ivory
            ? Color(red: 0.99, green: 0.96, blue: 0.87)
            : Color(red: 0.86, green: 0.23, blue: 0.18)
        let botColor: Color = style == .ivory
            ? Color(red: 0.89, green: 0.81, blue: 0.66)
            : Color(red: 0.58, green: 0.11, blue: 0.10)
        let borderColor: Color = style == .ivory
            ? Color(red: 0.62, green: 0.48, blue: 0.30)
            : Color(red: 0.96, green: 0.78, blue: 0.38)
        let pipColor: Color = style == .ivory
            ? (value == 1 || value == 4 ? Color(red: 0.76, green: 0.16, blue: 0.14) : Color(red: 0.16, green: 0.12, blue: 0.09))
            : Color(red: 0.99, green: 0.95, blue: 0.84)

        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(LinearGradient(colors: [topColor, botColor], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: max(1.2, size * 0.045))
                )
                .shadow(color: .black.opacity(0.42), radius: size * 0.11, x: 0, y: size * 0.07)

            // Subtle recessed concave bowl effect like real wooden/resin tabletop dice
            Circle()
                .fill(style == .ivory ? Color.white.opacity(0.32) : Color.black.opacity(0.10))
                .frame(width: size * 0.76, height: size * 0.76)

            // Exact 3x3 Pip Grid
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { c in
                            ZStack {
                                if hasPip(row: r, col: c) {
                                    Circle()
                                        .fill(pipColor)
                                        .frame(width: pipSize, height: pipSize)
                                        .shadow(color: .black.opacity(style == .ivory ? 0.22 : 0.35), radius: 0.8, y: 0.8)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
            .padding(inset)
        }
        .frame(width: size, height: size)
    }
}

/// Catan Universe-style persistent bottom-right twin-dice coaster that tumbles IN PLACE over the open ocean corner (never blocks the hex island!).
public struct CatanDiceTrayWidget: View {
    @ObservedObject public var engine: GameEngine
    public var onRollDice: () -> Void

    @State private var pulse: Bool = false
    @State private var isRolling: Bool = false
    @State private var displayD1: Int = 3
    @State private var displayD2: Int = 4
    @State private var spin1: Double = -3
    @State private var spin2: Double = 3
    @State private var rollScale: CGFloat = 1.0
    @State private var animTask: Task<Void, Never>? = nil

    public var body: some View {
        let canRoll = (engine.phase == .preRoll && engine.currentPlayer.isHuman)
        let d1 = isRolling ? displayD1 : (engine.lastDice?.0 ?? displayD1)
        let d2 = isRolling ? displayD2 : (engine.lastDice?.1 ?? displayD2)
        let total = d1 + d2
        let hasRolled = engine.lastDice != nil
        let isSeven = !isRolling && hasRolled && total == 7
        let isHot = !isRolling && hasRolled && (total == 6 || total == 8)
        let lang = engine.language
        let roller: PlayerState? = {
            if let rid = engine.lastRollPlayerId, engine.players.indices.contains(rid) {
                return engine.players[rid]
            }
            return nil
        }()

        Button {
            if canRoll { onRollDice() }
        } label: {
            VStack(spacing: 5) {
                // Roller label right inside the corner coaster
                if let roller, hasRolled || isRolling {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(roller.color.color)
                            .frame(width: 8, height: 8)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 0.8))
                        Text(isRolling ? lang.t("\(roller.name) 掷骰...", "\(roller.name)...") : roller.name)
                            .font(.system(size: 10, weight: .heavy, design: .serif))
                            .foregroundColor(IsleTheme.parchment.opacity(0.92))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 8) {
                    PipDieView(value: d1, size: 46, style: .ivory)
                        .rotationEffect(.degrees(isRolling ? spin1 : (canRoll && pulse ? -7 : -3)))
                        .scaleEffect(rollScale)
                    PipDieView(value: d2, size: 46, style: .crimson)
                        .rotationEffect(.degrees(isRolling ? spin2 : (canRoll && pulse ? 7 : 3)))
                        .scaleEffect(rollScale)
                }

                if canRoll {
                    Text(lang.t("🎲 点此掷骰", "🎲 TAP TO ROLL"))
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(IsleTheme.inkDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(IsleTheme.goldAccent))
                } else if isRolling {
                    Text(lang.t("翻滚中...", "Rolling..."))
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundColor(IsleTheme.goldAccent)
                } else if hasRolled {
                    HStack(spacing: 5) {
                        Text("\(d1)+\(d2) =")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(IsleTheme.parchment.opacity(0.85))
                        Text("\(total)")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(isSeven ? .white : (isHot ? Color(red: 1.0, green: 0.74, blue: 0.35) : IsleTheme.goldAccent))
                        if isSeven {
                            Text("🏴‍☠️")
                                .font(.system(size: 12))
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(isSeven ? IsleTheme.crimsonAccent : Color.black.opacity(0.32)))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(IsleTheme.oakDark.opacity(0.93))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                isSeven ? IsleTheme.crimsonAccent : ((canRoll || isRolling) ? IsleTheme.goldAccent : IsleTheme.oakGoldTrim.opacity(0.6)),
                                lineWidth: (canRoll || isRolling || isSeven) ? 2.4 : 1.4
                            )
                    )
                    .shadow(
                        color: (canRoll || isRolling) ? IsleTheme.goldAccent.opacity(pulse || isRolling ? 0.65 : 0.25) : .black.opacity(0.45),
                        radius: (canRoll || isRolling) ? 12 : 6,
                        y: 3
                    )
            )
            .scaleEffect(canRoll && pulse ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(!canRoll)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onChange(of: engine.diceRollEventId) { newId in
            guard newId > 0, let actual = engine.lastDice else { return }
            animTask?.cancel()
            animTask = Task { @MainActor in
                isRolling = true
                for step in 0..<7 {
                    guard !Task.isCancelled else { return }
                    displayD1 = Int.random(in: 1...6)
                    displayD2 = Int.random(in: 1...6)
                    withAnimation(.easeOut(duration: 0.06)) {
                        spin1 = Double(step % 2 == 0 ? -22 : 18) + Double.random(in: -8...8)
                        spin2 = Double(step % 2 == 0 ? 22 : -18) + Double.random(in: -8...8)
                        rollScale = step % 2 == 0 ? 1.14 : 0.94
                    }
                    try? await Task.sleep(nanoseconds: 66_000_000)
                }
                guard !Task.isCancelled else { return }
                displayD1 = actual.0
                displayD2 = actual.1
                withAnimation(.spring(response: 0.28, dampingFraction: 0.56)) {
                    isRolling = false
                    spin1 = -3
                    spin2 = 3
                    rollScale = 1.0
                }
            }
        }
    }
}

/// Slim, non-blocking top-edge ocean toast that clearly displays Robber Steals (WHO stole from WHOM) or Roll Payouts without ever covering the hex island!
public struct TopOceanEventBanner: View {
    @ObservedObject public var engine: GameEngine

    @State private var showRobberToast: Bool = false
    @State private var robberHideTask: Task<Void, Never>? = nil

    public var body: some View {
        let lang = engine.language

        Group {
            if showRobberToast,
               let steal = engine.lastRobberSteal,
               engine.players.indices.contains(steal.thiefId) {
                let thief = engine.players[steal.thiefId]
                HStack(spacing: 7) {
                    Text("🏴‍☠️")
                        .font(.system(size: 15))

                    if let vid = steal.victimId, engine.players.indices.contains(vid) {
                        let victim = engine.players[vid]
                        let revealCard = (thief.isHuman || victim.isHuman)

                        HStack(spacing: 4) {
                            Circle().fill(thief.color.color).frame(width: 9, height: 9)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 1))
                            Text(thief.name)
                                .font(.caption.weight(.black))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.black.opacity(0.32)))

                        Text(lang.t("从", "stole from"))
                            .font(.caption.weight(.bold))
                            .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.72))

                        HStack(spacing: 4) {
                            Circle().fill(victim.color.color).frame(width: 9, height: 9)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 1))
                            Text(victim.name)
                                .font(.caption.weight(.black))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.black.opacity(0.32)))

                        Text(lang.t("抽走了", "→"))
                            .font(.caption.weight(.bold))
                            .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.72))

                        if revealCard, let res = steal.stolenResource {
                            Text("1 \(res.emoji)\(res.name(lang))")
                                .font(.caption.weight(.black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(res.cardColor).overlay(Capsule().strokeBorder(IsleTheme.goldAccent, lineWidth: 1)))
                        } else {
                            Text(lang.t("1 张 🃏暗牌", "1 🃏 Card"))
                                .font(.caption.weight(.black))
                                .foregroundColor(IsleTheme.inkDark)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(IsleTheme.goldAccent))
                        }
                    } else {
                        HStack(spacing: 4) {
                            Circle().fill(thief.color.color).frame(width: 9, height: 9)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 1))
                            Text(lang.t("\(thief.name) 封锁了地块（无人可抽牌）", "\(thief.name) moved Bandit (no cards to steal)"))
                                .font(.caption.weight(.bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(LinearGradient(colors: [Color(red: 0.62, green: 0.14, blue: 0.12), Color(red: 0.38, green: 0.09, blue: 0.09)], startPoint: .leading, endPoint: .trailing))
                        .overlay(Capsule().strokeBorder(IsleTheme.goldAccent, lineWidth: 1.8))
                        .shadow(color: .black.opacity(0.45), radius: 8, y: 3)
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            } else if !engine.lastPayouts.isEmpty, let dice = engine.lastDice {
                HStack(spacing: 8) {
                    Text("🎲 \(dice.0 + dice.1)")
                        .font(.caption.weight(.black))
                        .foregroundColor(IsleTheme.goldAccent)
                    ForEach(engine.lastPayouts.prefix(4)) { ev in
                        if engine.players.indices.contains(ev.playerId) {
                            HStack(spacing: 3) {
                                Circle()
                                    .fill(engine.players[ev.playerId].color.color)
                                    .frame(width: 8, height: 8)
                                Text("+\(ev.amount)\(ev.resource.emoji)")
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(IsleTheme.parchment)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(IsleTheme.oakDark.opacity(0.92)))
                .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.75), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: engine.robberStealEventId) { newId in
            guard newId > 0 else {
                showRobberToast = false
                return
            }
            robberHideTask?.cancel()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                showRobberToast = true
            }
            robberHideTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.28)) {
                    showRobberToast = false
                }
            }
        }
    }
}

/// Catan Universe-style prominent framed Tabletop Card Reveal whenever ANY player plays a Progress/Functional Card.
/// Anchored neatly over the top-left open ocean corner so it never covers the center hex island!
public struct PlayedDevCardBanner: View {
    @ObservedObject public var engine: GameEngine

    @State private var isVisible: Bool = false
    @State private var hideTask: Task<Void, Never>? = nil

    private func cardGradient(for type: DevCardType) -> [Color] {
        switch type {
        case .knight:
            return [Color(red: 0.66, green: 0.16, blue: 0.14), Color(red: 0.34, green: 0.08, blue: 0.08)]
        case .roadBuilding:
            return [Color(red: 0.14, green: 0.48, blue: 0.28), Color(red: 0.08, green: 0.27, blue: 0.16)]
        case .yearOfPlenty:
            return [Color(red: 0.78, green: 0.52, blue: 0.08), Color(red: 0.47, green: 0.29, blue: 0.04)]
        case .monopoly:
            return [Color(red: 0.45, green: 0.22, blue: 0.68), Color(red: 0.24, green: 0.10, blue: 0.40)]
        case .victoryPoint:
            return [Color(red: 0.72, green: 0.54, blue: 0.12), Color(red: 0.42, green: 0.30, blue: 0.06)]
        }
    }

    public var body: some View {
        let lang = engine.language

        Group {
            if isVisible,
               let event = engine.lastDevCardPlay,
               engine.players.indices.contains(event.playerId) {
                let actor = engine.players[event.playerId]
                let colors = cardGradient(for: event.cardType)

                VStack(spacing: 8) {
                    // Actor Header Strip
                    HStack(spacing: 6) {
                        Circle()
                            .fill(actor.color.color)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.2))
                        Text(lang.t("\(actor.name) 打出功能牌", "\(actor.name) Played Card"))
                            .font(.system(size: 11, weight: .black, design: .serif))
                            .foregroundColor(IsleTheme.goldAccent)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.36)))

                    // Illustrated Medallion Emblem
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.16))
                            .frame(width: 62, height: 62)
                            .overlay(Circle().strokeBorder(IsleTheme.goldAccent.opacity(0.9), lineWidth: 2))
                        Text(event.cardType.emoji)
                            .font(.system(size: 34))
                    }

                    // Card Title
                    Text(event.cardType.name(lang))
                        .font(.system(size: 16, weight: .black, design: .serif))
                        .foregroundColor(.white)

                    // Specific Visual Effect Chips (Resources / Largest Guard / Monopoly Losses)
                    if event.cardType == .yearOfPlenty, let r1 = event.affectedResource, let r2 = event.secondaryResource {
                        HStack(spacing: 6) {
                            Text("+1 \(r1.emoji)\(r1.name(lang))")
                                .font(.caption2.weight(.black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(r1.cardColor).overlay(Capsule().strokeBorder(Color.white.opacity(0.65), lineWidth: 1)))
                            Text("+1 \(r2.emoji)\(r2.name(lang))")
                                .font(.caption2.weight(.black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(r2.cardColor).overlay(Capsule().strokeBorder(Color.white.opacity(0.65), lineWidth: 1)))
                        }
                    } else if event.cardType == .monopoly, let res = event.affectedResource {
                        VStack(spacing: 4) {
                            Text(lang.t("征收 \(res.emoji)\(res.name(lang)) 共 +\(event.totalGainCount) 张", "Claimed +\(event.totalGainCount) \(res.emoji)\(res.name(lang))"))
                                .font(.caption.weight(.black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(res.cardColor).overlay(Capsule().strokeBorder(IsleTheme.goldAccent, lineWidth: 1.2)))
                            if !event.victimLosses.isEmpty {
                                HStack(spacing: 5) {
                                    ForEach(event.victimLosses.sorted(by: { $0.key < $1.key }), id: \.key) { vid, amt in
                                        if engine.players.indices.contains(vid) {
                                            Text("\(engine.players[vid].name) -\(amt)")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundColor(IsleTheme.parchment)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1.5)
                                                .background(Capsule().fill(Color.black.opacity(0.35)))
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        Text(lang == .zh ? event.detailZh : event.detailEn)
                            .font(.caption.weight(.bold))
                            .foregroundColor(IsleTheme.parchment)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.28)))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(width: 215)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(IsleTheme.goldAccent, lineWidth: 2.6)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                                .padding(4)
                        )
                        .shadow(color: .black.opacity(0.55), radius: 14, y: 6)
                )
                .transition(.move(edge: .leading).combined(with: .scale(scale: 0.88)).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .onChange(of: engine.devCardPlayEventId) { newId in
            guard newId > 0 else {
                isVisible = false
                return
            }
            hideTask?.cancel()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.68)) {
                isVisible = true
            }
            hideTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 4_600_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.28)) {
                    isVisible = false
                }
            }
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

                            // Catan Universe Style Visible Functional / Progress Cards right in your Hand!
                            if !player.unplayedDevCards.isEmpty {
                                Divider()
                                    .frame(height: 54)
                                    .background(IsleTheme.parchmentEdge)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(player.unplayedDevCards) { card in
                                            let playableNow = isMyTurn && engine.canPlayDevCard(card, by: player.id)
                                            Button {
                                                guard playableNow else {
                                                    onOpenDevCards()
                                                    return
                                                }
                                                switch card.type {
                                                case .knight:
                                                    _ = engine.playKnight(cardId: card.id)
                                                case .roadBuilding:
                                                    _ = engine.playRoadBuilding(cardId: card.id)
                                                case .yearOfPlenty, .monopoly, .victoryPoint:
                                                    onOpenDevCards()
                                                }
                                            } label: {
                                                VStack(spacing: 2) {
                                                    Text(card.type.emoji)
                                                        .font(.system(size: 18))
                                                    Text(card.type.name(lang))
                                                        .font(.system(size: 9.5, weight: .heavy, design: .serif))
                                                        .foregroundColor(.white)
                                                        .lineLimit(1)
                                                    Text(card.type == .victoryPoint
                                                         ? "+1 VP"
                                                         : (playableNow ? lang.t("打出", "PLAY") : lang.t("下回合", "NEXT")))
                                                        .font(.system(size: 8.5, weight: .black, design: .rounded))
                                                        .foregroundColor(playableNow ? IsleTheme.inkDark : Color.white.opacity(0.85))
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 1)
                                                        .background(Capsule().fill(playableNow ? IsleTheme.goldAccent : Color.black.opacity(0.32)))
                                                }
                                                .frame(width: 58, height: 70)
                                                .padding(.horizontal, 3)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                        .fill(
                                                            LinearGradient(
                                                                colors: card.type == .victoryPoint
                                                                    ? [Color(red: 0.78, green: 0.56, blue: 0.14), Color(red: 0.48, green: 0.32, blue: 0.06)]
                                                                    : [Color(red: 0.52, green: 0.28, blue: 0.78), Color(red: 0.30, green: 0.14, blue: 0.50)],
                                                                startPoint: .topLeading,
                                                                endPoint: .bottomTrailing
                                                            )
                                                        )
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                                .strokeBorder(playableNow ? IsleTheme.goldAccent : Color.white.opacity(0.45), lineWidth: playableNow ? 2.2 : 1.2)
                                                        )
                                                        .shadow(color: playableNow ? IsleTheme.goldAccent.opacity(0.45) : .black.opacity(0.22), radius: playableNow ? 6 : 3, y: 2)
                                                )
                                                .opacity(playableNow || card.type == .victoryPoint ? 1.0 : 0.72)
                                            }
                                            .buttonStyle(.plain)
                                            .onHover { hovering in
                                                onHoverChange?(hovering ? HoverTooltipInfo(
                                                    icon: card.type.emoji,
                                                    title: "\(card.type.name(lang)) (\(lang.t("功能牌", "Progress Card")))",
                                                    subtitle: card.type == .victoryPoint
                                                        ? lang.t("隐藏胜利点（自动计入你的总分）", "Hidden Victory Point (auto-counted)")
                                                        : (playableNow ? lang.t("✨ 点击直接打出此功能牌！", "✨ Click to play this card now!") : lang.t("本回合刚购买，下回合起可打出", "Bought this turn — playable next turn")),
                                                    detail: card.type.description(lang),
                                                    accentColor: IsleTheme.llmViolet
                                                ) : nil)
                                            }
                                        }
                                    }
                                }
                                .frame(maxWidth: 205)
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

                                if let steal = engine.lastRobberSteal, steal.victimId != nil {
                                    if steal.thiefId == player.id {
                                        Text("+1🏴‍☠️")
                                            .font(.system(size: 9, weight: .black, design: .rounded))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(IsleTheme.emeraldAccent))
                                    } else if steal.victimId == player.id {
                                        Text("-1🏴‍☠️")
                                            .font(.system(size: 9, weight: .black, design: .rounded))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(IsleTheme.crimsonAccent))
                                    }
                                }

                                if let dc = engine.lastDevCardPlay {
                                    if dc.cardType == .monopoly {
                                        if dc.playerId == player.id && dc.totalGainCount > 0 {
                                            Text("+\(dc.totalGainCount)👑")
                                                .font(.system(size: 9, weight: .black, design: .rounded))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(IsleTheme.llmViolet))
                                        } else if let lost = dc.victimLosses[player.id], lost > 0 {
                                            Text("-\(lost)👑")
                                                .font(.system(size: 9, weight: .black, design: .rounded))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(IsleTheme.crimsonAccent))
                                        }
                                    } else if dc.playerId == player.id {
                                        Text("\(dc.cardType.emoji)\(dc.cardType.name(lang))")
                                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                                            .foregroundColor(IsleTheme.inkDark)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(IsleTheme.goldAccent))
                                            .lineLimit(1)
                                    }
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
