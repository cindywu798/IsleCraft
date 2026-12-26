import SwiftUI

public struct ContentView: View {
    @StateObject private var engine: GameEngine
    @StateObject private var orchestrator = AgentOrchestrator()

    @State private var matchSettings: MatchSettings
    @State private var isInMatch: Bool = false
    @State private var showRulesSheet: Bool = false
    @State private var showTradeSheet: Bool = false
    @State private var showCounterSheet: Bool = false
    @State private var showDevCardsSheet: Bool = false
    @State private var compactTab: Int = 0 // 0=Hand, 1=Scores, 2=Feed
    @State private var hoveredTooltip: HoverTooltipInfo? = nil

    public init() {
        let lang = AppLanguage.systemDefault
        let defaultSettings = MatchSettings(seats: SeatConfiguration.defaultSeats(lang: lang))
        _matchSettings = State(initialValue: defaultSettings)
        _engine = StateObject(wrappedValue: GameEngine(settings: defaultSettings, language: lang))
    }

    public var body: some View {
        Group {
            if isInMatch {
                matchTabletopView
            } else {
                LobbyView(
                    settings: $matchSettings,
                    language: $engine.language,
                    onStartMatch: startMatch,
                    onShowRules: { showRulesSheet = true }
                )
            }
        }
        .sheet(isPresented: $showRulesSheet) {
            RulesGuideSheet(language: engine.language)
        }
        .sheet(isPresented: $showTradeSheet) {
            TradeDiplomacySheet(engine: engine, orchestrator: orchestrator)
        }
        .sheet(isPresented: $showCounterSheet) {
            if let incoming = engine.incomingAITradeOffer {
                IncomingTradeCounterSheet(engine: engine, orchestrator: orchestrator, offer: incoming)
            }
        }
        .sheet(isPresented: $showDevCardsSheet) {
            ProgressCardsSheet(engine: engine)
        }
        .onAppear {
            engine.onSoundEffect = { effect in
                SoundEngine.shared.play(effect, enabled: true)
                HapticsManager.shared.trigger(for: effect)
            }
        }
        .onChange(of: engine.phase) { _ in
            if isInMatch {
                orchestrator.scheduleStepIfNeeded(for: engine)
            }
        }
        .onChange(of: engine.currentPlayerIndex) { _ in
            if isInMatch {
                orchestrator.scheduleStepIfNeeded(for: engine)
            }
        }
    }

    // MARK: - Main Adaptive Tabletop View

    private var matchTabletopView: some View {
        GeometryReader { geo in
            let isWideLandscape = geo.size.width >= 820 && geo.size.width > geo.size.height

            ZStack {
                IsleTheme.oceanDeep.ignoresSafeArea()

                VStack(spacing: 0) {
                    TopOakStatusBar(
                        engine: engine,
                        orchestrator: orchestrator,
                        onShowRules: { showRulesSheet = true },
                        onReturnLobby: returnToLobby
                    )

                    if isWideLandscape {
                        ipadLandscapeLayout(totalWidth: geo.size.width)
                    } else {
                        compactOrPortraitLayout
                    }
                }

                // Human Discard Modal (on 7 roll)
                if case .discarding(let pending) = engine.phase,
                   let firstId = pending.first,
                   engine.players.indices.contains(firstId),
                   engine.players[firstId].isHuman {
                    DiscardOverlayView(engine: engine, playerId: firstId)
                }

                // Human Robber Victim Choice Modal
                if case .choosingRobberVictim(let candidates) = engine.phase,
                   engine.currentPlayer.isHuman {
                    RobberVictimOverlayView(engine: engine, candidates: candidates)
                }

                // Victory Celebration Modal
                if case .gameOver(let winnerId) = engine.phase {
                    VictoryOverlayView(
                        engine: engine,
                        winnerId: winnerId,
                        onPlayAgain: startMatch,
                        onReturnLobby: returnToLobby
                    )
                }
            }
        }
    }

    // MARK: - Flagship iPad Landscape 2-Column Tabletop

    private func ipadLandscapeLayout(totalWidth: CGFloat) -> some View {
        let sidebarWidth = min(380, max(310, totalWidth * 0.30))

        return HStack(spacing: 12) {
            // Left / Center Stage: Board + Floating Hover Tooltip + Incoming AI Offer + Bottom Command Dock
            VStack(spacing: 10) {
                ZStack(alignment: .top) {
                    HexBoardView(
                        engine: engine,
                        onVertexTap: handleVertexTap,
                        onEdgeTap: handleEdgeTap,
                        onHexTap: handleHexTap,
                        onHoverChange: { info in
                            withAnimation(.easeOut(duration: 0.14)) {
                                hoveredTooltip = info
                            }
                        }
                    )

                    // Slim Non-Blocking Top-Edge Ocean Toast (Robber Steals & Roll Payouts — never blocks center hexes!)
                    if hoveredTooltip == nil {
                        TopOceanEventBanner(engine: engine)
                            .padding(.top, 10)
                    }

                    // Catan Universe Style Framed Played Functional Card Reveal (Top-Left Ocean Corner)
                    if hoveredTooltip == nil {
                        VStack {
                            HStack {
                                PlayedDevCardBanner(engine: engine)
                                    .padding(.leading, 14)
                                    .padding(.top, 48)
                                Spacer()
                            }
                            Spacer()
                        }
                        .allowsHitTesting(false)
                    }

                    // Rich Hover / Tap Inspection Tooltip
                    if let tooltip = hoveredTooltip {
                        HStack {
                            HoverTooltipBanner(info: tooltip)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                        .allowsHitTesting(false)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
                    }

                    // Catan Universe Style Persistent Bottom-Right Twin-Dice Coaster (tumbles in-place in ocean corner!)
                    if !engine.isInSetup && engine.incomingAITradeOffer == nil {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                CatanDiceTrayWidget(engine: engine) {
                                    _ = engine.rollDice()
                                }
                                .padding(.trailing, 14)
                                .padding(.bottom, 14)
                            }
                        }
                    }

                    // Incoming AI Trade Offer Banner
                    if let incomingOffer = engine.incomingAITradeOffer {
                        VStack {
                            Spacer()
                            IncomingAITradeBanner(
                                engine: engine,
                                offer: incomingOffer,
                                onRespond: { accepted in
                                    orchestrator.respondToIncomingAITrade(accept: accepted, on: engine)
                                },
                                onNegotiate: {
                                    showCounterSheet = true
                                }
                            )
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                        }
                    }
                }

                BottomHandActionDock(
                    engine: engine,
                    onRollDice: { _ = engine.rollDice() },
                    onOpenTrade: { showTradeSheet = true },
                    onOpenDevCards: { showDevCardsSheet = true },
                    onEndTurn: { _ = engine.endTurn() },
                    onHoverChange: { info in
                        withAnimation(.easeOut(duration: 0.14)) {
                            hoveredTooltip = info
                        }
                    }
                )
            }

            // Right Parchment Sidebar: Scoreboard + AI Diplomacy & Activity Feed
            VStack(spacing: 10) {
                ScrollView {
                    PlayersScoreboardView(engine: engine)
                }
                .frame(maxHeight: engine.players.count > 4 ? 275 : 235)
                Divider()
                    .background(IsleTheme.parchmentEdge)
                DiplomacyFeedView(engine: engine)
            }
            .padding(12)
            .frame(width: sidebarWidth)
            .parchmentPanel(cornerRadius: 18)
        }
        .padding(12)
    }

    // MARK: - iPad Portrait & iPhone Adaptive Layout

    private var compactOrPortraitLayout: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .top) {
                HexBoardView(
                    engine: engine,
                    onVertexTap: handleVertexTap,
                    onEdgeTap: handleEdgeTap,
                    onHexTap: handleHexTap,
                    onHoverChange: { info in
                        withAnimation(.easeOut(duration: 0.14)) {
                            hoveredTooltip = info
                        }
                    }
                )
                if hoveredTooltip == nil {
                    TopOceanEventBanner(engine: engine)
                        .padding(.top, 8)
                    VStack {
                        HStack {
                            PlayedDevCardBanner(engine: engine)
                                .scaleEffect(0.82, anchor: .topLeading)
                                .padding(.leading, 8)
                                .padding(.top, 42)
                            Spacer()
                        }
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }
                if let tooltip = hoveredTooltip {
                    HoverTooltipBanner(info: tooltip)
                        .padding(.horizontal, 10)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                }
                if !engine.isInSetup && engine.incomingAITradeOffer == nil {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            CatanDiceTrayWidget(engine: engine) {
                                _ = engine.rollDice()
                            }
                            .scaleEffect(0.85, anchor: .bottomTrailing)
                            .padding(.trailing, 8)
                            .padding(.bottom, 8)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            if let incomingOffer = engine.incomingAITradeOffer {
                IncomingAITradeBanner(
                    engine: engine,
                    offer: incomingOffer,
                    onRespond: { accepted in
                        orchestrator.respondToIncomingAITrade(accept: accepted, on: engine)
                    },
                    onNegotiate: {
                        showCounterSheet = true
                    }
                )
            }

            Picker("", selection: $compactTab) {
                Text(engine.language.t("手牌操作", "Actions")).tag(0)
                Text(engine.language.t("分数板", "Scores")).tag(1)
                Text(engine.language.t("AI 外交", "Diplomacy")).tag(2)
            }
            .pickerStyle(.segmented)

            Group {
                if compactTab == 0 {
                    BottomHandActionDock(
                        engine: engine,
                        onRollDice: { _ = engine.rollDice() },
                        onOpenTrade: { showTradeSheet = true },
                        onOpenDevCards: { showDevCardsSheet = true },
                        onEndTurn: { _ = engine.endTurn() },
                        onHoverChange: { info in
                            withAnimation(.easeOut(duration: 0.14)) {
                                hoveredTooltip = info
                            }
                        }
                    )
                } else if compactTab == 1 {
                    ScrollView {
                        PlayersScoreboardView(engine: engine)
                            .padding(10)
                    }
                    .frame(height: 195)
                    .parchmentPanel(cornerRadius: 14)
                } else {
                    DiplomacyFeedView(engine: engine)
                        .padding(10)
                        .frame(height: 195)
                        .parchmentPanel(cornerRadius: 14)
                }
            }
        }
        .padding(10)
    }

    private var payoutToastBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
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
        .background(Capsule().fill(IsleTheme.oakDark.opacity(0.9)))
        .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.75), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
    }

    // MARK: - Board Tap Handlers

    private func handleVertexTap(_ vertexId: Int) {
        guard engine.currentPlayer.isHuman else { return }
        let pid = engine.currentPlayerIndex
        switch engine.phase {
        case .setupSettlement:
            _ = engine.placeSetupSettlement(vertexId: vertexId)
        case .mainActions:
            if let existing = engine.buildings[vertexId],
               existing.playerId == pid,
               existing.kind == .settlement,
               (engine.buildToolMode == .none || engine.buildToolMode == .city) {
                _ = engine.buildCity(vertexId: vertexId)
            } else if engine.buildings[vertexId] == nil,
                      (engine.buildToolMode == .none || engine.buildToolMode == .settlement) {
                _ = engine.buildSettlement(vertexId: vertexId)
            }
        default:
            break
        }
    }

    private func handleEdgeTap(_ edgeId: Int) {
        guard engine.currentPlayer.isHuman else { return }
        switch engine.phase {
        case .setupRoad:
            _ = engine.placeSetupRoad(edgeId: edgeId)
        case .roadBuildingFree:
            _ = engine.buildRoad(edgeId: edgeId, free: true)
        case .mainActions:
            if engine.buildToolMode == .none || engine.buildToolMode == .road {
                _ = engine.buildRoad(edgeId: edgeId, free: false)
            }
        default:
            break
        }
    }

    private func handleHexTap(_ hexId: Int) {
        guard engine.currentPlayer.isHuman, engine.phase == .movingRobber else { return }
        _ = engine.moveRobber(to: hexId)
    }

    // MARK: - Lifecycle

    private func startMatch() {
        orchestrator.stop()
        orchestrator.isPaused = false
        engine.startNewGame(settings: matchSettings)
        isInMatch = true
        orchestrator.scheduleStepIfNeeded(for: engine)
    }

    private func returnToLobby() {
        orchestrator.stop()
        isInMatch = false
    }
}
