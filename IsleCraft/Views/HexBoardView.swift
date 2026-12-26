import SwiftUI

/// Handcrafted wooden tabletop hex-island board renderer tailored for iPad touch & retina clarity.
public struct HexBoardView: View {
    @ObservedObject public var engine: GameEngine
    public var onVertexTap: (Int) -> Void
    public var onEdgeTap: (Int) -> Void
    public var onHexTap: (Int) -> Void

    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @State private var pulseActive: Bool = false

    public init(
        engine: GameEngine,
        onVertexTap: @escaping (Int) -> Void,
        onEdgeTap: @escaping (Int) -> Void,
        onHexTap: @escaping (Int) -> Void
    ) {
        self.engine = engine
        self.onVertexTap = onVertexTap
        self.onEdgeTap = onEdgeTap
        self.onHexTap = onHexTap
    }

    public var body: some View {
        GeometryReader { geo in
            let boardSize = min(geo.size.width, geo.size.height)
            // Board spans roughly ±4.33 in X and ±4.0 in Y; with harbors ±5.1
            let unitRadius = max(24, (boardSize * 0.45) / 5.15)
            let origin = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.5)

            let highlightedVertices = activeLegalVertices()
            let highlightedEdges = activeLegalEdges()
            let highlightedHexes = activeLegalHexes()
            let rolledNumber = engine.lastDice.map { $0.0 + $0.1 }

            ZStack {
                // Deep ocean & nautical compass watermark
                OceanTableBackdrop()

                // Interactive board canvas & touch layers
                ZStack {
                    // Layer 1: Coastal Harbor Piers & Badges
                    ForEach(engine.board.harbors) { harbor in
                        HarborPierView(
                            harbor: harbor,
                            board: engine.board,
                            origin: origin,
                            unitRadius: unitRadius,
                            language: engine.language
                        )
                    }

                    // Layer 2: 19 Handcrafted Terrain Hexes + Number Chits
                    ForEach(engine.board.hexes) { hex in
                        let center = screenPoint(hex.centerNormalized, origin: origin, scale: unitRadius)
                        let isRobberHere = (hex.id == engine.robberHexId)
                        let isRolledGlow = (rolledNumber != nil && hex.numberToken == rolledNumber && !isRobberHere)
                        let canTapHex = highlightedHexes.contains(hex.id)

                        HexTileArtView(
                            hex: hex,
                            radius: unitRadius,
                            isRobberHere: isRobberHere,
                            isRolledHighlight: isRolledGlow,
                            isRobberTarget: canTapHex,
                            pulse: pulseActive
                        )
                        .contentShape(HexagonShape())
                        .onTapGesture {
                            if canTapHex {
                                onHexTap(hex.id)
                            }
                        }
                        .position(center)
                    }

                    // Layer 3: Built Wooden Roads
                    ForEach(engine.board.edges) { edge in
                        if let ownerId = engine.roads[edge.id] {
                            let p1 = screenPoint(engine.board.vertices[edge.v1].positionNormalized, origin: origin, scale: unitRadius)
                            let p2 = screenPoint(engine.board.vertices[edge.v2].positionNormalized, origin: origin, scale: unitRadius)
                            WoodenRoadPieceView(
                                from: p1,
                                to: p2,
                                color: engine.players[ownerId].color.color,
                                thickness: max(6, unitRadius * 0.16)
                            )
                        }
                    }

                    // Layer 4: Pulsing Legal Edge Targets (Setup Road / Build Road / Road Charter)
                    ForEach(Array(highlightedEdges), id: \.self) { edgeId in
                        let edge = engine.board.edges[edgeId]
                        let p1 = screenPoint(engine.board.vertices[edge.v1].positionNormalized, origin: origin, scale: unitRadius)
                        let p2 = screenPoint(engine.board.vertices[edge.v2].positionNormalized, origin: origin, scale: unitRadius)
                        let mid = CGPoint(x: (p1.x + p2.x) * 0.5, y: (p1.y + p2.y) * 0.5)
                        let angle = atan2(p2.y - p1.y, p2.x - p1.x)
                        let length = hypot(p2.x - p1.x, p2.y - p1.y)

                        Button {
                            onEdgeTap(edgeId)
                        } label: {
                            ZStack {
                                Capsule()
                                    .fill(IsleTheme.goldAccent.opacity(pulseActive ? 0.92 : 0.60))
                                    .frame(width: max(22, length * 0.68), height: max(9, unitRadius * 0.19))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(0.95), lineWidth: 1.5)
                                    )
                                    .shadow(color: IsleTheme.goldAccent.opacity(0.8), radius: 5)
                            }
                            .frame(width: max(36, length * 0.85), height: 34)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .rotationEffect(.radians(Double(angle)))
                        .position(mid)
                    }

                    // Layer 5: Built Wooden Settlements (Outposts) & Cities (Citadels)
                    ForEach(engine.board.vertices) { vertex in
                        if let building = engine.buildings[vertex.id] {
                            let pt = screenPoint(vertex.positionNormalized, origin: origin, scale: unitRadius)
                            let pColor = engine.players[building.playerId].color.color
                            let isUpgradeableCityTarget = highlightedVertices.contains(vertex.id) && building.kind == .settlement

                            Button {
                                if isUpgradeableCityTarget {
                                    onVertexTap(vertex.id)
                                }
                            } label: {
                                ZStack {
                                    if isUpgradeableCityTarget {
                                        Circle()
                                            .stroke(IsleTheme.goldAccent, lineWidth: 3)
                                            .frame(width: unitRadius * 0.68, height: unitRadius * 0.68)
                                            .scaleEffect(pulseActive ? 1.15 : 0.95)
                                    }
                                    BuildingPieceView(
                                        kind: building.kind,
                                        color: pColor,
                                        size: max(22, unitRadius * 0.44)
                                    )
                                }
                                .frame(width: max(40, unitRadius * 0.72), height: max(40, unitRadius * 0.72))
                                .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!isUpgradeableCityTarget)
                            .position(pt)
                        }
                    }

                    // Layer 6: Pulsing Legal Empty Vertex Targets (Setup Settlement / Build Settlement)
                    ForEach(Array(highlightedVertices), id: \.self) { vid in
                        if engine.buildings[vid] == nil {
                            let pt = screenPoint(engine.board.vertices[vid].positionNormalized, origin: origin, scale: unitRadius)
                            Button {
                                onVertexTap(vid)
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(IsleTheme.goldAccent.opacity(pulseActive ? 0.34 : 0.16))
                                        .frame(width: max(32, unitRadius * 0.56), height: max(32, unitRadius * 0.56))
                                    Circle()
                                        .fill(IsleTheme.goldAccent)
                                        .frame(width: max(15, unitRadius * 0.27), height: max(15, unitRadius * 0.27))
                                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                                        .shadow(color: .black.opacity(0.4), radius: 3)
                                }
                                .frame(width: 40, height: 40)
                                .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .position(pt)
                        }
                    }
                }
                .scaleEffect(zoomScale)
                .offset(panOffset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { val in
                            zoomScale = min(2.2, max(0.85, lastZoomScale * val))
                        }
                        .onEnded { _ in
                            lastZoomScale = zoomScale
                            if zoomScale <= 1.02 {
                                withAnimation(.spring(response: 0.3)) {
                                    zoomScale = 1.0
                                    lastZoomScale = 1.0
                                    panOffset = .zero
                                    lastPanOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { val in
                            guard zoomScale > 1.02 else { return }
                            panOffset = CGSize(
                                width: lastPanOffset.width + val.translation.width,
                                height: lastPanOffset.height + val.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastPanOffset = panOffset
                        }
                )

                // Zoom reset button when zoomed in
                if zoomScale > 1.04 || panOffset != .zero {
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                withAnimation(.spring(response: 0.3)) {
                                    zoomScale = 1.0
                                    lastZoomScale = 1.0
                                    panOffset = .zero
                                    lastPanOffset = .zero
                                }
                            } label: {
                                Label(engine.language.t("居中视角", "Reset View"), systemImage: "scope")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(IsleTheme.parchment)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(IsleTheme.oakDark.opacity(0.88)))
                                    .overlay(Capsule().strokeBorder(IsleTheme.oakGoldTrim.opacity(0.7), lineWidth: 1))
                            }
                            .padding(14)
                        }
                        Spacer()
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                // Handcrafted oak table bezel frame
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [IsleTheme.oakLight, IsleTheme.oakMid, IsleTheme.oakDark, IsleTheme.oakMid],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 7
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(IsleTheme.oakGoldTrim.opacity(0.45), lineWidth: 1)
                    .padding(5)
            )
            .shadow(color: .black.opacity(0.36), radius: 14, x: 0, y: 6)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
                pulseActive = true
            }
        }
    }

    // MARK: - Legal Highlight Computation (Only When Current Seat Is Human!)

    private func activeLegalVertices() -> Set<Int> {
        guard !engine.players.isEmpty, engine.currentPlayer.isHuman else { return [] }
        switch engine.phase {
        case .setupSettlement:
            return Set(engine.legalSetupSettlementVertices())
        case .mainActions:
            switch engine.buildToolMode {
            case .settlement:
                return Set(engine.legalSettlementVertices(for: engine.currentPlayerIndex))
            case .city:
                return Set(engine.legalCityVertices(for: engine.currentPlayerIndex))
            default:
                return []
            }
        default:
            return []
        }
    }

    private func activeLegalEdges() -> Set<Int> {
        guard !engine.players.isEmpty, engine.currentPlayer.isHuman else { return [] }
        switch engine.phase {
        case .setupRoad(_, let anchor):
            return Set(engine.legalSetupRoadEdges(from: anchor))
        case .roadBuildingFree:
            return Set(engine.legalRoadEdges(for: engine.currentPlayerIndex))
        case .mainActions:
            if engine.buildToolMode == .road {
                return Set(engine.legalRoadEdges(for: engine.currentPlayerIndex))
            }
            return []
        default:
            return []
        }
    }

    private func activeLegalHexes() -> Set<Int> {
        guard !engine.players.isEmpty, engine.currentPlayer.isHuman else { return [] }
        if engine.phase == .movingRobber {
            return Set(engine.legalRobberHexes())
        }
        return []
    }

    private func screenPoint(_ normalized: CGPoint, origin: CGPoint, scale: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + normalized.x * scale, y: origin.y + normalized.y * scale)
    }
}

// MARK: - Ocean & Compass Backdrop

private struct OceanTableBackdrop: View {
    var body: some View {
        ZStack {
            IsleTheme.oceanGradient

            // Subtle concentric nautical wave rings & compass rose
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let maxR = min(size.width, size.height) * 0.48

                for factor in stride(from: 0.35, through: 1.05, by: 0.17) {
                    let r = maxR * factor
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(Color.white.opacity(0.045)),
                        lineWidth: 1
                    )
                }

                // Subtle compass lines in the corners
                let compassCenter = CGPoint(x: size.width - 54, y: size.height - 54)
                let cr: CGFloat = 28
                var cross = Path()
                cross.move(to: CGPoint(x: compassCenter.x - cr, y: compassCenter.y))
                cross.addLine(to: CGPoint(x: compassCenter.x + cr, y: compassCenter.y))
                cross.move(to: CGPoint(x: compassCenter.x, y: compassCenter.y - cr))
                cross.addLine(to: CGPoint(x: compassCenter.x, y: compassCenter.y + cr))
                context.stroke(cross, with: .color(IsleTheme.oakGoldTrim.opacity(0.22)), lineWidth: 1.2)

                let ring = Path(ellipseIn: CGRect(x: compassCenter.x - 18, y: compassCenter.y - 18, width: 36, height: 36))
                context.stroke(ring, with: .color(IsleTheme.oakGoldTrim.opacity(0.20)), lineWidth: 1)
            }
        }
    }
}

// MARK: - Pointy-Top Hexagon Shape

public struct HexagonShape: InsettableShape {
    public var insetAmount: CGFloat = 0

    public init(insetAmount: CGFloat = 0) {
        self.insetAmount = insetAmount
    }

    public func inset(by amount: CGFloat) -> HexagonShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let r = max(0, min(rect.width / CGFloat(3.0).squareRoot(), rect.height * 0.5) - insetAmount)
        var path = Path()
        for i in 0..<6 {
            let angle = CGFloat(i) * (.pi / 3.0) - (.pi / 2.0)
            let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Handcrafted Hex Tile Artwork

private struct HexTileArtView: View {
    let hex: HexTile
    let radius: CGFloat
    let isRobberHere: Bool
    let isRolledHighlight: Bool
    let isRobberTarget: Bool
    let pulse: Bool

    var body: some View {
        let width = radius * CGFloat(3.0).squareRoot()
        let height = radius * 2.0

        ZStack {
            // Base terrain gradient
            HexagonShape()
                .fill(terrainGradient(for: hex.terrain))

            // Bespoke vector terrain motifs
            Canvas { ctx, size in
                drawTerrainArtwork(hex.terrain, in: ctx, size: size)
            }
            .clipShape(HexagonShape())

            // Inner parchment/oak bevel highlight
            HexagonShape()
                .strokeBorder(
                    isRolledHighlight
                        ? IsleTheme.goldAccent
                        : (isRobberTarget ? Color.red.opacity(pulse ? 0.95 : 0.5) : IsleTheme.oakDark.opacity(0.85)),
                    lineWidth: isRolledHighlight ? 3.5 : (isRobberTarget ? 3.0 : 2.2)
                )

            // Warm rolled glow overlay
            if isRolledHighlight {
                HexagonShape()
                    .fill(IsleTheme.goldAccent.opacity(0.18))
            }

            // Wooden Number Chit
            if let num = hex.numberToken {
                NumberChitView(
                    number: num,
                    pips: hex.pipCount,
                    isBlocked: isRobberHere,
                    size: max(26, radius * 0.62)
                )
                .offset(y: isRobberHere ? radius * 0.28 : radius * 0.04)
            }

            // Bandit / Robber Wooden Pawn
            if isRobberHere {
                RobberPawnView(size: max(22, radius * 0.46))
                    .offset(y: hex.numberToken == nil ? 0 : -radius * 0.24)
            }

            // Robber Target Reticle
            if isRobberTarget {
                Circle()
                    .strokeBorder(Color.white.opacity(pulse ? 0.95 : 0.45), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                    .frame(width: radius * 0.85, height: radius * 0.85)
            }
        }
        .frame(width: width, height: height)
    }

    private func terrainGradient(for terrain: TerrainType) -> LinearGradient {
        switch terrain {
        case .forest:
            return LinearGradient(
                colors: [Color(red: 0.20, green: 0.46, blue: 0.26), Color(red: 0.13, green: 0.32, blue: 0.19)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .hills:
            return LinearGradient(
                colors: [Color(red: 0.77, green: 0.39, blue: 0.24), Color(red: 0.58, green: 0.25, blue: 0.15)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .pasture:
            return LinearGradient(
                colors: [Color(red: 0.56, green: 0.74, blue: 0.36), Color(red: 0.40, green: 0.59, blue: 0.25)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .fields:
            return LinearGradient(
                colors: [Color(red: 0.92, green: 0.74, blue: 0.27), Color(red: 0.78, green: 0.56, blue: 0.15)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .mountains:
            return LinearGradient(
                colors: [Color(red: 0.52, green: 0.56, blue: 0.62), Color(red: 0.33, green: 0.37, blue: 0.43)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .desert:
            return LinearGradient(
                colors: [Color(red: 0.89, green: 0.77, blue: 0.54), Color(red: 0.75, green: 0.61, blue: 0.39)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    private func drawTerrainArtwork(_ terrain: TerrainType, in ctx: GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        switch terrain {
        case .forest:
            // Stylized layered pine silhouettes along top & sides
            let trees: [(CGFloat, CGFloat, CGFloat)] = [
                (0.28, 0.36, 0.22), (0.72, 0.38, 0.20), (0.24, 0.68, 0.19), (0.76, 0.70, 0.21)
            ]
            for (fx, fy, sc) in trees {
                let x = w * fx
                let y = h * fy
                let r = w * sc
                var tri = Path()
                tri.move(to: CGPoint(x: x, y: y - r * 0.95))
                tri.addLine(to: CGPoint(x: x - r * 0.62, y: y + r * 0.35))
                tri.addLine(to: CGPoint(x: x + r * 0.62, y: y + r * 0.35))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(Color(red: 0.08, green: 0.23, blue: 0.13).opacity(0.75)))
            }
        case .hills:
            // Warm terracotta hills & clay brick texture bands
            var hill1 = Path()
            hill1.addArc(center: CGPoint(x: w * 0.32, y: h * 0.76), radius: w * 0.34, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.fill(hill1, with: .color(Color(red: 0.46, green: 0.18, blue: 0.10).opacity(0.45)))
            var hill2 = Path()
            hill2.addArc(center: CGPoint(x: w * 0.72, y: h * 0.78), radius: w * 0.28, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.fill(hill2, with: .color(Color(red: 0.85, green: 0.50, blue: 0.31).opacity(0.45)))
        case .pasture:
            // Gentle rolling grass waves & tiny fluffy sheep dots
            for (fx, fy) in [(0.28, 0.34), (0.72, 0.67), (0.29, 0.68)] {
                let rect = CGRect(x: w * fx - 6, y: h * fy - 4, width: 12, height: 8)
                ctx.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.72)))
            }
        case .fields:
            // Golden wheat furrow arcs
            for row in stride(from: 0.24, through: 0.82, by: 0.14) {
                var line = Path()
                line.move(to: CGPoint(x: w * 0.14, y: h * row))
                line.addQuadCurve(to: CGPoint(x: w * 0.86, y: h * row), control: CGPoint(x: w * 0.5, y: h * (row - 0.05)))
                ctx.stroke(line, with: .color(Color(red: 0.65, green: 0.44, blue: 0.08).opacity(0.32)), lineWidth: 1.8)
            }
        case .mountains:
            // Twin alpine granite peaks with snowcaps
            for (fx, fy, pw, ph) in [(0.34, 0.74, 0.36, 0.44), (0.68, 0.76, 0.38, 0.48)] {
                let peak = CGPoint(x: w * fx, y: h * (fy - ph))
                var mtn = Path()
                mtn.move(to: peak)
                mtn.addLine(to: CGPoint(x: w * (fx - pw * 0.5), y: h * fy))
                mtn.addLine(to: CGPoint(x: w * (fx + pw * 0.5), y: h * fy))
                mtn.closeSubpath()
                ctx.fill(mtn, with: .color(Color(red: 0.23, green: 0.27, blue: 0.32).opacity(0.68)))

                var cap = Path()
                cap.move(to: peak)
                cap.addLine(to: CGPoint(x: w * (fx - pw * 0.17), y: h * (fy - ph * 0.66)))
                cap.addLine(to: CGPoint(x: w * (fx + pw * 0.17), y: h * (fy - ph * 0.66)))
                cap.closeSubpath()
                ctx.fill(cap, with: .color(Color.white.opacity(0.78)))
            }
        case .desert:
            // Flowing Sahara sand dunes
            for row in [0.35, 0.55, 0.73] {
                var dune = Path()
                dune.move(to: CGPoint(x: w * 0.12, y: h * row))
                dune.addCurve(
                    to: CGPoint(x: w * 0.88, y: h * row),
                    control1: CGPoint(x: w * 0.35, y: h * (row - 0.08)),
                    control2: CGPoint(x: w * 0.65, y: h * (row + 0.08))
                )
                ctx.stroke(dune, with: .color(Color(red: 0.62, green: 0.47, blue: 0.26).opacity(0.45)), lineWidth: 2)
            }
        }
    }
}

// MARK: - Wooden Number Token

private struct NumberChitView: View {
    let number: Int
    let pips: Int
    let isBlocked: Bool
    let size: CGFloat

    private var isRed: Bool { number == 6 || number == 8 }

    var body: some View {
        VStack(spacing: 1) {
            Text("\(number)")
                .font(.system(size: max(12, size * 0.44), weight: .heavy, design: .serif))
                .foregroundColor(isRed ? IsleTheme.crimsonAccent : IsleTheme.inkDark)
            HStack(spacing: 1.5) {
                ForEach(0..<pips, id: \.self) { _ in
                    Circle()
                        .fill(isRed ? IsleTheme.crimsonAccent : IsleTheme.inkDark)
                        .frame(width: max(2.2, size * 0.08), height: max(2.2, size * 0.08))
                }
            }
        }
        .frame(width: size, height: size)
        .background(
            Circle()
                .fill(isBlocked ? IsleTheme.parchmentWarm.opacity(0.75) : IsleTheme.parchment)
                .overlay(Circle().strokeBorder(IsleTheme.oakMid, lineWidth: 1.8))
                .shadow(color: .black.opacity(0.32), radius: 3, y: 1.5)
        )
    }
}

// MARK: - Robber / Bandit Pawn

private struct RobberPawnView: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.35))
                .frame(width: size * 0.85, height: size * 0.36)
                .offset(y: size * 0.34)
            VStack(spacing: -size * 0.14) {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.36), Color(white: 0.11)],
                            center: .topLeading, startRadius: 1, endRadius: size * 0.32
                        )
                    )
                    .frame(width: size * 0.46, height: size * 0.46)
                    .overlay(Circle().strokeBorder(IsleTheme.crimsonAccent.opacity(0.85), lineWidth: 1.2))
                RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.25), Color(white: 0.09)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size * 0.56, height: size * 0.56)
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                            .strokeBorder(IsleTheme.crimsonAccent.opacity(0.75), lineWidth: 1.2)
                    )
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
    }
}

// MARK: - Harbor Pier & Sail Badge

private struct HarborPierView: View {
    let harbor: HarborMarker
    let board: IslandBoard
    let origin: CGPoint
    let unitRadius: CGFloat
    let language: AppLanguage

    var body: some View {
        let p1 = CGPoint(
            x: origin.x + board.vertices[harbor.v1].positionNormalized.x * unitRadius,
            y: origin.y + board.vertices[harbor.v1].positionNormalized.y * unitRadius
        )
        let p2 = CGPoint(
            x: origin.x + board.vertices[harbor.v2].positionNormalized.x * unitRadius,
            y: origin.y + board.vertices[harbor.v2].positionNormalized.y * unitRadius
        )
        let badgePt = CGPoint(
            x: origin.x + harbor.badgeCenterNormalized.x * unitRadius,
            y: origin.y + harbor.badgeCenterNormalized.y * unitRadius
        )

        ZStack {
            // Wooden dock piers
            Path { path in
                path.move(to: p1)
                path.addLine(to: badgePt)
                path.move(to: p2)
                path.addLine(to: badgePt)
            }
            .stroke(IsleTheme.oakGoldTrim.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [4, 2]))

            // Floating wooden harbor medallion
            VStack(spacing: 0) {
                Text(harbor.harborType.resource?.emoji ?? "⚓️")
                    .font(.system(size: max(10, unitRadius * 0.24)))
                Text(harbor.harborType.rateLabel)
                    .font(.system(size: max(9, unitRadius * 0.19), weight: .heavy, design: .rounded))
                    .foregroundColor(IsleTheme.inkDark)
            }
            .frame(width: max(28, unitRadius * 0.62), height: max(28, unitRadius * 0.62))
            .background(
                Circle()
                    .fill(IsleTheme.parchment)
                    .overlay(Circle().strokeBorder(IsleTheme.oakMid, lineWidth: 1.8))
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 1.5)
            )
            .position(badgePt)
        }
    }
}

// MARK: - Wooden Road, Outpost (Settlement) & Citadel (City) Pieces

private struct WoodenRoadPieceView: View {
    let from: CGPoint
    let to: CGPoint
    let color: Color
    let thickness: CGFloat

    var body: some View {
        let mid = CGPoint(x: (from.x + to.x) * 0.5, y: (from.y + to.y) * 0.5)
        let length = max(14, hypot(to.x - from.x, to.y - from.y) * 0.72)
        let angle = atan2(to.y - from.y, to.x - from.x)

        RoundedRectangle(cornerRadius: thickness * 0.35, style: .continuous)
            .fill(color)
            .frame(width: length, height: thickness)
            .overlay(
                RoundedRectangle(cornerRadius: thickness * 0.35, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.3)
            )
            .shadow(color: .black.opacity(0.45), radius: 2.5, y: 1.5)
            .rotationEffect(.radians(Double(angle)))
            .position(mid)
    }
}

private struct BuildingPieceView: View {
    let kind: BuildingKind
    let color: Color
    let size: CGFloat

    var body: some View {
        Group {
            switch kind {
            case .settlement:
                // Handcrafted pitched-roof wooden cottage
                SettlementShape()
                    .fill(color)
                    .overlay(SettlementShape().stroke(Color.white, lineWidth: 1.8))
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 2)

            case .city:
                // Distinct larger towered wooden-stone Citadel with gold star crest
                ZStack {
                    CitadelShape()
                        .fill(color)
                        .overlay(CitadelShape().stroke(Color.white, lineWidth: 2))
                        .frame(width: size * 1.24, height: size * 1.22)
                        .shadow(color: .black.opacity(0.55), radius: 4, y: 2)
                    Circle()
                        .fill(IsleTheme.goldAccent)
                        .frame(width: size * 0.28, height: size * 0.28)
                        .offset(x: -size * 0.16, y: -size * 0.08)
                }
            }
        }
    }
}

private struct SettlementShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.08))
        p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.45))
        p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.45))
        p.addLine(to: CGPoint(x: w * 0.84, y: h * 0.90))
        p.addLine(to: CGPoint(x: w * 0.16, y: h * 0.90))
        p.addLine(to: CGPoint(x: w * 0.16, y: h * 0.45))
        p.addLine(to: CGPoint(x: w * 0.08, y: h * 0.45))
        p.closeSubpath()
        return p
    }
}

private struct CitadelShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        // Left tall keep + right hall
        p.move(to: CGPoint(x: w * 0.30, y: h * 0.06))
        p.addLine(to: CGPoint(x: w * 0.54, y: h * 0.28))
        p.addLine(to: CGPoint(x: w * 0.54, y: h * 0.46))
        p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.46))
        p.addLine(to: CGPoint(x: w * 0.90, y: h * 0.92))
        p.addLine(to: CGPoint(x: w * 0.10, y: h * 0.92))
        p.addLine(to: CGPoint(x: w * 0.10, y: h * 0.28))
        p.closeSubpath()
        return p
    }
}
