import SwiftUI

/// Handcrafted wooden tabletop match lobby for configuring Human, Strategy AI, and LLM Agent seats.
public struct LobbyView: View {
    @Binding public var settings: MatchSettings
    @Binding public var language: AppLanguage
    public var onStartMatch: () -> Void
    public var onShowRules: () -> Void

    @State private var editingSeatIndex: Int? = nil

    public init(
        settings: Binding<MatchSettings>,
        language: Binding<AppLanguage>,
        onStartMatch: @escaping () -> Void,
        onShowRules: @escaping () -> Void
    ) {
        self._settings = settings
        self._language = language
        self.onStartMatch = onStartMatch
        self.onShowRules = onShowRules
    }

    public var body: some View {
        ZStack {
            IsleTheme.oceanGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    // Header Crest
                    headerBanner

                    // Quick Match Presets
                    presetStrip

                    // Two-column layout on iPad / regular width, single column on compact width
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 20) {
                            seatsSection
                                .frame(minWidth: 520, maxWidth: .infinity)
                            matchOptionsCard
                                .frame(width: 310)
                        }
                        VStack(spacing: 18) {
                            seatsSection
                            matchOptionsCard
                        }
                    }

                    // Primary Start Button
                    Button {
                        onStartMatch()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sailboat.fill")
                                .font(.title3)
                            Text(language.t("扬帆启航 · 开始海岛对局", "Set Sail · Start Island Match"))
                                .font(.system(.title3, design: .serif).weight(.bold))
                        }
                        .frame(maxWidth: 420)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.crimsonAccent, textColor: IsleTheme.parchment))
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .frame(maxWidth: 1080)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: Binding(
            get: { editingSeatIndex != nil },
            set: { if !$0 { editingSeatIndex = nil } }
        )) {
            if let idx = editingSeatIndex, settings.seats.indices.contains(idx) {
                AgentSetupSheet(seat: $settings.seats[idx], language: language)
            }
        }
    }

    // MARK: - Header

    private var headerBanner: some View {
        HStack(alignment: .center, spacing: 16) {
            // Wooden Hex Emblem
            ZStack {
                HexagonShape()
                    .fill(
                        LinearGradient(
                            colors: [IsleTheme.goldAccent, IsleTheme.oakMid],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 58, height: 64)
                    .overlay(HexagonShape().stroke(IsleTheme.parchment, lineWidth: 2))
                Text("🏝️")
                    .font(.system(size: 28))
            }
            .shadow(color: .black.opacity(0.35), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 4) {
                Text("IsleCraft")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundColor(IsleTheme.parchment)
                Text(language.t(
                    "手工木质六角海岛策略桌游 · 支持多性格本地 AI 与大模型 Agent 博弈",
                    "Handcrafted Hex-Island Tabletop Strategy · Offline Strategy AI & Optional LLM Agents"
                ))
                .font(.system(.subheadline, design: .serif))
                .foregroundColor(IsleTheme.parchmentWarm.opacity(0.88))
            }

            Spacer()

            HStack(spacing: 10) {
                Button {
                    language = (language == .zh ? .en : .zh)
                    refreshDefaultSeatNames()
                } label: {
                    Text(language == .zh ? "EN" : "中文")
                        .font(.caption.weight(.bold))
                        .foregroundColor(IsleTheme.parchment)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(IsleTheme.oakDark.opacity(0.85)))
                        .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.7), lineWidth: 1))
                }

                Button {
                    onShowRules()
                } label: {
                    Label(language.t("规则图鉴", "Rules"), systemImage: "book.closed.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(IsleTheme.parchment)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(IsleTheme.oakDark.opacity(0.85)))
                        .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.7), lineWidth: 1))
                }
            }
        }
    }

    // MARK: - Quick Presets

    private var presetStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                presetChip(
                    icon: "bolt.fill",
                    title: language.t("1v1 极速 · 1人 + 1 AI", "1v1 Duel · 1 Human + 1 AI")
                ) {
                    applyPreset(humanCount: 1, totalSeats: 2)
                }

                presetChip(
                    icon: "hare.fill",
                    title: language.t("轻快三人 · 1人 + 2 AI", "Quick Trio · 1 Human + 2 AI")
                ) {
                    applyPreset(humanCount: 1, totalSeats: 3)
                }

                presetChip(
                    icon: "person.fill",
                    title: language.t("经典四人 · 1人 + 3 AI", "Classic 4P · 1 Human + 3 AI")
                ) {
                    applyPreset(humanCount: 1, totalSeats: 4)
                }

                presetChip(
                    icon: "flame.fill",
                    title: language.t("五人混战 · 1人 + 4 AI", "5P Brawl · 1 Human + 4 AI")
                ) {
                    applyPreset(humanCount: 1, totalSeats: 5)
                }

                presetChip(
                    icon: "cpu.fill",
                    title: language.t("全 AI 观战（4 Agent）", "All-AI Arena (4 Agents)")
                ) {
                    applyPreset(humanCount: 0, totalSeats: 4)
                }

                presetChip(
                    icon: "person.2.fill",
                    title: language.t("双人同屏 · 2人 + 2 AI", "Pass & Play · 2 Humans + 2 AI")
                ) {
                    applyPreset(humanCount: 2, totalSeats: 4)
                }
            }
        }
    }

    private func presetChip(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(IsleTheme.oakGoldTrim)
                Text(title)
                    .font(.system(.caption, design: .serif).weight(.semibold))
                    .foregroundColor(IsleTheme.parchment)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(IsleTheme.oakDark.opacity(0.75))
                    .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.55), lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Seats Configuration Panel

    private var currentAICount: Int {
        settings.seats.filter { $0.controller != .human }.count
    }

    private var currentHumanCount: Int {
        settings.seats.filter { $0.controller == .human }.count
    }

    private var seatsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Label(
                    language.t(
                        "岛屿席位配置（共 \(settings.seats.count) 人 · \(currentAICount) 位 AI Agent）",
                        "Seats & AI Agents (\(settings.seats.count) Total · \(currentAICount) AI Agents)"
                    ),
                    systemImage: "person.3.sequence.fill"
                )
                .font(.system(.headline, design: .serif))
                .foregroundColor(IsleTheme.inkDark)

                Spacer()

                if settings.seats.count < 6 {
                    Button {
                        addAIAgentSeat()
                    } label: {
                        Label(language.t("添加 AI Agent", "Add AI Agent"), systemImage: "plus.circle.fill")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.emeraldAccent))
                }
            }

            // Dedicated AI Agent Count Configurator Bar
            HStack(spacing: 10) {
                Text(language.t("🤖 AI Agent 数量", "🤖 AI Agent Count"))
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)

                let maxAllowedAI = max(1, 6 - currentHumanCount)
                let minAllowedAI = max(0, 2 - currentHumanCount)
                HStack(spacing: 5) {
                    ForEach(minAllowedAI...maxAllowedAI, id: \.self) { count in
                        Button {
                            setAIAgentCount(count)
                        } label: {
                            Text("\(count)")
                                .font(.system(.caption, design: .rounded).weight(.heavy))
                                .foregroundColor(currentAICount == count ? IsleTheme.parchment : IsleTheme.inkDark)
                                .frame(width: 30, height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(currentAICount == count ? IsleTheme.oakMid : IsleTheme.parchment)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(currentAICount == count ? IsleTheme.goldAccent : IsleTheme.parchmentEdge, lineWidth: 1.2)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Text(language.t("支持 2–6 人局（可增删席位）", "Supports 2–6 players"))
                    .font(.caption2)
                    .foregroundColor(IsleTheme.inkMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(IsleTheme.parchmentWarm.opacity(0.7))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(IsleTheme.parchmentEdge, lineWidth: 1))
            )

            VStack(spacing: 10) {
                ForEach(settings.seats.indices, id: \.self) { idx in
                    seatRow(index: idx)
                }
            }
        }
        .padding(18)
        .parchmentPanel(cornerRadius: 18)
    }

    private func seatRow(index: Int) -> some View {
        let seat = settings.seats[index]
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                // Player color medallion
                ZStack {
                    Circle()
                        .fill(seat.color.color)
                        .frame(width: 34, height: 34)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                    Text(seat.controller == .human ? "👤" : seat.persona.avatar)
                        .font(.system(size: 16))
                }

                // Editable Name
                TextField(language.t("玩家名称", "Player Name"), text: $settings.seats[index].name)
                    .font(.system(.body, design: .serif).weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)
                    .textFieldStyle(.plain)
                    .frame(minWidth: 110)

                Spacer()

                // Controller Picker: Human / Local AI / LLM Agent
                Picker("", selection: $settings.seats[index].controller) {
                    ForEach(SeatControllerKind.allCases) { kind in
                        Text(kind.label(language)).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 290)
                .onChange(of: settings.seats[index].controller) { newKind in
                    if newKind == .human {
                        settings.seats[index].name = language.t("玩家 \(index + 1)", "Player \(index + 1)")
                    } else {
                        let p = settings.seats[index].persona
                        settings.seats[index].name = p.defaultName(language)
                    }
                }

                if settings.seats.count > 2 {
                    Button {
                        removeSeat(at: index)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundColor(IsleTheme.inkMuted.opacity(0.65))
                    }
                    .buttonStyle(.plain)
                    .help(language.t("移除该席位", "Remove seat"))
                }
            }

            // Secondary row for AI Persona / Difficulty / LLM Configuration
            if seat.controller == .localAI {
                HStack(spacing: 12) {
                    Menu {
                        ForEach(AIPersona.allCases) { p in
                            Button {
                                settings.seats[index].persona = p
                                settings.seats[index].name = p.defaultName(language)
                                settings.seats[index].llmConfig.customPrompt = p.defaultLLMSystemPrompt
                            } label: {
                                Text("\(p.avatar) \(p.defaultName(language)) — \(p.styleTitle(language))")
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(seat.persona.avatar)
                            Text(seat.persona.styleTitle(language))
                                .font(.caption.weight(.medium))
                                .foregroundColor(IsleTheme.inkDark)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundColor(IsleTheme.inkMuted)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(IsleTheme.parchment))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(IsleTheme.parchmentEdge, lineWidth: 1))
                    }

                    Spacer()

                    Picker("", selection: $settings.seats[index].difficulty) {
                        ForEach(AIDifficulty.allCases) { diff in
                            Text(diff.label(language)).tag(diff)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 195)
                }
            } else if seat.controller == .llmAgent {
                let hasKey = KeychainStore.hasKey(account: seat.llmConfig.keychainAccountID)
                let ready = hasKey || seat.llmConfig.provider == .customOpenAI
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .foregroundColor(IsleTheme.llmViolet)
                        Text("\(seat.llmConfig.provider.displayName) · \(seat.llmConfig.modelName)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(IsleTheme.inkDark)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(IsleTheme.llmViolet.opacity(0.12)))

                    Text(ready
                         ? language.t("已就绪", "Ready")
                         : language.t("未填 Key（将自动回退本地 AI）", "No Key (Local Fallback)"))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(ready ? IsleTheme.emeraldAccent : IsleTheme.oakMid)

                    Spacer()

                    Button {
                        editingSeatIndex = index
                    } label: {
                        Label(language.t("配置 LLM", "Configure LLM"), systemImage: "slider.horizontal.3")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(OakButtonStyle(tint: IsleTheme.llmViolet))
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(seat.color.lightTint)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(seat.color.color.opacity(0.35), lineWidth: 1.2)
                )
        )
    }

    // MARK: - Match Options Card

    private var matchOptionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(language.t("海岛局势设置", "Island Match Settings"), systemImage: "map.fill")
                .font(.system(.headline, design: .serif))
                .foregroundColor(IsleTheme.inkDark)

            // Victory Target
            VStack(alignment: .leading, spacing: 6) {
                Text(language.t("胜利目标点数", "Victory Point Target"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(IsleTheme.inkMuted)
                Picker("", selection: $settings.targetVP) {
                    Text(language.t("8 分 · 快局", "8 VP · Fast")).tag(8)
                    Text(language.t("10 分 · 标准", "10 VP · Classic")).tag(10)
                    Text(language.t("12 分 · 史诗", "12 VP · Epic")).tag(12)
                }
                .pickerStyle(.segmented)
            }

            // Map Layout
            VStack(alignment: .leading, spacing: 6) {
                Text(language.t("地形生成模式", "Island Generation"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(IsleTheme.inkMuted)
                ForEach(BoardPreset.allCases) { preset in
                    Button {
                        settings.boardPreset = preset
                    } label: {
                        HStack {
                            Image(systemName: settings.boardPreset == preset ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(settings.boardPreset == preset ? IsleTheme.oakMid : IsleTheme.inkMuted)
                            Text(preset.label(language))
                                .font(.caption.weight(.medium))
                                .foregroundColor(IsleTheme.inkDark)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(IsleTheme.parchment))
                    }
                    .buttonStyle(.plain)
                }
            }

            // AI Tempo
            VStack(alignment: .leading, spacing: 6) {
                Text(language.t("AI Agent 行动节奏", "AI Agent Turn Pace"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(IsleTheme.inkMuted)
                Picker("", selection: $settings.agentSpeed) {
                    ForEach(AgentSpeed.allCases) { speed in
                        Text(speed.label(language)).tag(speed)
                    }
                }
                .pickerStyle(.segmented)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text(language.t("关于大模型 Agent", "About LLM Agents"))
                    .font(.caption.weight(.bold))
                    .foregroundColor(IsleTheme.inkDark)
                Text(language.t(
                    "将任意席位切换为「大模型 Agent」即可接入 Gemini、OpenAI、Claude 或局域网 Ollama，体验真实自然语言交易砍价与思维链！",
                    "Switch any seat to 'LLM Agent' to connect Gemini, OpenAI, Claude, or local Ollama for live natural-language diplomacy and visible tactical reasoning."
                ))
                .font(.caption2)
                .foregroundColor(IsleTheme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .parchmentPanel(cornerRadius: 18)
    }

    // MARK: - Preset Actions

    private func applyPreset(humanCount: Int, totalSeats: Int) {
        let colors = PlayerColor.allCases
        let personas: [AIPersona] = [.expansionist, .roadBaron, .harborDiplomat, .citadelScholar, .islandCorsair, .cardShark]
        var nextSeats: [SeatConfiguration] = []
        for idx in 0..<min(6, max(2, totalSeats)) {
            let isHuman = idx < humanCount
            let persona = personas[idx % personas.count]
            let name = isHuman
                ? (humanCount == 1 ? language.t("岛主（你）", "Navigator (You)") : language.t("玩家 \(idx + 1)", "Player \(idx + 1)"))
                : persona.defaultName(language)
            nextSeats.append(
                SeatConfiguration(
                    slotIndex: idx,
                    name: name,
                    color: colors[idx % colors.count],
                    controller: isHuman ? .human : .localAI,
                    persona: persona,
                    difficulty: idx >= 3 ? .master : .tactician
                )
            )
        }
        settings.seats = nextSeats
    }

    private func addAIAgentSeat() {
        guard settings.seats.count < 6 else { return }
        let usedColors = Set(settings.seats.map(\.color))
        let color = PlayerColor.allCases.first { !usedColors.contains($0) } ?? .amethyst
        let usedPersonas = Set(settings.seats.map(\.persona))
        let persona = AIPersona.allCases.first { !usedPersonas.contains($0) } ?? .islandCorsair
        settings.seats.append(
            SeatConfiguration(
                slotIndex: settings.seats.count,
                name: persona.defaultName(language),
                color: color,
                controller: .localAI,
                persona: persona,
                difficulty: .tactician
            )
        )
    }

    private func setAIAgentCount(_ targetAI: Int) {
        let humans = settings.seats.filter { $0.controller == .human }
        var ais = settings.seats.filter { $0.controller != .human }
        let clampedAI = max(0, min(6 - humans.count, targetAI))

        if ais.count > clampedAI {
            ais = Array(ais.prefix(clampedAI))
        } else {
            while ais.count < clampedAI {
                let allCurrent = humans + ais
                let usedColors = Set(allCurrent.map(\.color))
                let color = PlayerColor.allCases.first { !usedColors.contains($0) } ?? .teal
                let usedPersonas = Set(ais.map(\.persona))
                let persona = AIPersona.allCases.first { !usedPersonas.contains($0) } ?? .cardShark
                ais.append(
                    SeatConfiguration(
                        slotIndex: allCurrent.count,
                        name: persona.defaultName(language),
                        color: color,
                        controller: .localAI,
                        persona: persona,
                        difficulty: .tactician
                    )
                )
            }
        }
        var combined = humans + ais
        for i in combined.indices {
            combined[i].slotIndex = i
        }
        if combined.count >= 2 {
            settings.seats = combined
        }
    }

    private func removeSeat(at index: Int) {
        guard settings.seats.count > 2, settings.seats.indices.contains(index) else { return }
        settings.seats.remove(at: index)
        for i in settings.seats.indices {
            settings.seats[i].slotIndex = i
        }
    }

    private func refreshDefaultSeatNames() {
        for idx in settings.seats.indices {
            if settings.seats[idx].controller != .human {
                settings.seats[idx].name = settings.seats[idx].persona.defaultName(language)
            } else if idx == 0 {
                settings.seats[idx].name = language.t("岛主（你）", "Navigator (You)")
            }
        }
    }
}
