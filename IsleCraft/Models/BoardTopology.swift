import CoreGraphics
import Foundation

// MARK: - Seeded PRNG for reproducible tests & island seeds

public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - Board Primitives

public struct HexTile: Identifiable, Hashable, Sendable {
    public let id: Int
    public let q: Int
    public let r: Int
    public let terrain: TerrainType
    public let numberToken: Int?
    public let centerNormalized: CGPoint
    public let vertexIds: [Int] // 6 vertices in clockwise order starting top
    public let edgeIds: [Int]   // 6 edges in clockwise order

    public var pipCount: Int {
        guard let num = numberToken else { return 0 }
        return IslandBoard.pipCount(for: num)
    }

    public var isHighProbability: Bool {
        numberToken == 6 || numberToken == 8
    }
}

public struct BoardVertex: Identifiable, Hashable, Sendable {
    public let id: Int
    public let positionNormalized: CGPoint
    public let adjacentHexIds: [Int]
    public let adjacentVertexIds: [Int]
    public let adjacentEdgeIds: [Int]
    public let harbor: HarborType?
}

public struct BoardEdge: Identifiable, Hashable, Sendable {
    public let id: Int
    public let v1: Int
    public let v2: Int
    public let adjacentHexIds: [Int]
    public let isCoastal: Bool
    public let harbor: HarborType?

    public func otherVertex(than v: Int) -> Int? {
        if v == v1 { return v2 }
        if v == v2 { return v1 }
        return nil
    }
}

public struct HarborMarker: Identifiable, Hashable, Sendable {
    public let id: Int
    public let edgeId: Int
    public let v1: Int
    public let v2: Int
    public let harborType: HarborType
    public let badgeCenterNormalized: CGPoint
    public let outwardAngle: Double
}

// MARK: - Hexagonal Island Board (19 Hexes, 54 Vertices, 72 Edges, 9 Harbors)

public struct IslandBoard: Sendable {
    public let hexes: [HexTile]
    public let vertices: [BoardVertex]
    public let edges: [BoardEdge]
    public let harbors: [HarborMarker]
    public let desertHexId: Int
    public let seed: UInt64

    public static func pipCount(for number: Int) -> Int {
        switch number {
        case 2, 12: return 1
        case 3, 11: return 2
        case 4, 10: return 3
        case 5, 9: return 4
        case 6, 8: return 5
        default: return 0
        }
    }

    public func hex(by id: Int) -> HexTile { hexes[id] }
    public func vertex(by id: Int) -> BoardVertex { vertices[id] }
    public func edge(by id: Int) -> BoardEdge { edges[id] }

    public func edgeBetween(_ a: Int, _ b: Int) -> BoardEdge? {
        let low = min(a, b)
        let high = max(a, b)
        return edges.first { $0.v1 == low && $0.v2 == high }
    }

    public func totalPips(at vertexId: Int) -> Int {
        vertices[vertexId].adjacentHexIds.reduce(0) { $0 + hexes[$1].pipCount }
    }

    public func resourcesAdjacent(to vertexId: Int) -> [ResourceType] {
        vertices[vertexId].adjacentHexIds.compactMap { hexes[$0].terrain.resource }
    }

    public static func areHexesAdjacent(_ a: (Int, Int), _ b: (Int, Int)) -> Bool {
        let dq = a.0 - b.0
        let dr = a.1 - b.1
        let ds = (-a.0 - a.1) - (-b.0 - b.1)
        return max(abs(dq), abs(dr), abs(ds)) == 1
    }

    // MARK: - Board Generator

    public static func generate(preset: BoardPreset = .fairRandom, seed: UInt64? = nil) -> IslandBoard {
        let actualSeed = seed ?? UInt64.random(in: 1...UInt64.max)
        var rng = SeededGenerator(seed: actualSeed)

        // Spiral order from outer ring clockwise -> inner ring -> center (19 axial coordinates)
        let spiralCoords: [(Int, Int)] = [
            // Outer ring (12)
            (0, -2), (1, -2), (2, -2),
            (2, -1), (2, 0),
            (1, 1), (0, 2), (-1, 2),
            (-2, 2), (-2, 1),
            (-2, 0), (-1, -1),
            // Inner ring (6)
            (0, -1), (1, -1), (1, 0),
            (0, 1), (-1, 1), (-1, 0),
            // Center (1)
            (0, 0)
        ]

        // Standard 19 terrains: 4 forest, 3 hills, 4 pasture, 4 fields, 3 mountains, 1 desert
        let terrains: [TerrainType]
        let numberTokens: [Int?]

        switch preset {
        case .classicBalanced:
            terrains = [
                .mountains, .pasture, .forest,
                .fields, .hills,
                .pasture, .hills, .fields,
                .forest, .mountains,
                .forest, .fields,
                // Inner ring
                .pasture, .hills, .mountains,
                .forest, .fields, .pasture,
                // Center
                .desert
            ]
            let spiralNumbers = [10, 2, 9, 12, 6, 4, 10, 9, 11, 3, 8, 8, 3, 4, 5, 5, 6, 11]
            var nums: [Int?] = []
            var idx = 0
            for t in terrains {
                if t == .desert {
                    nums.append(nil)
                } else {
                    nums.append(spiralNumbers[idx])
                    idx += 1
                }
            }
            numberTokens = nums

        case .fairRandom:
            var pool: [TerrainType] =
                Array(repeating: .forest, count: 4) +
                Array(repeating: .hills, count: 3) +
                Array(repeating: .pasture, count: 4) +
                Array(repeating: .fields, count: 4) +
                Array(repeating: .mountains, count: 3) +
                [.desert]
            pool.shuffle(using: &rng)
            terrains = pool

            let nonDesertIndices = terrains.indices.filter { terrains[$0] != .desert }
            let assigned = assignFairNumbers(coords: spiralCoords, nonDesertIndices: nonDesertIndices, rng: &rng)
            numberTokens = terrains.indices.map { assigned[$0] }
        }

        // Build geometry with unit hex radius R = 1.0 (pointy-top orientation)
        let sqrt3 = CGFloat(3.0).squareRoot()

        struct GridKey: Hashable {
            let x: Int
            let y: Int
        }

        func quantize(_ p: CGPoint) -> GridKey {
            GridKey(x: Int((p.x * 1000.0).rounded()), y: Int((p.y * 1000.0).rounded()))
        }

        var vertexKeyToId: [GridKey: Int] = [:]
        var vertexPositions: [CGPoint] = []
        var vertexAdjHexes: [[Int]] = []
        var vertexAdjVertices: [Set<Int>] = []
        var vertexAdjEdges: [Set<Int>] = []

        struct EdgeKey: Hashable {
            let a: Int
            let b: Int
            init(_ u: Int, _ v: Int) {
                self.a = min(u, v)
                self.b = max(u, v)
            }
        }

        var edgeKeyToId: [EdgeKey: Int] = [:]
        var edgePairs: [(Int, Int)] = []
        var edgeAdjHexes: [[Int]] = []

        var rawHexCenters: [CGPoint] = []
        var rawHexVertices: [[Int]] = []
        var rawHexEdges: [[Int]] = []

        for (hexId, coord) in spiralCoords.enumerated() {
            let q = CGFloat(coord.0)
            let r = CGFloat(coord.1)
            let cx = sqrt3 * (q + r * 0.5)
            let cy = 1.5 * r
            let center = CGPoint(x: cx, y: cy)
            rawHexCenters.append(center)

            var hVerts: [Int] = []
            for corner in 0..<6 {
                let angle = CGFloat(corner) * (.pi / 3.0) - (.pi / 2.0)
                let pt = CGPoint(x: cx + cos(angle), y: cy + sin(angle))
                let key = quantize(pt)
                let vid: Int
                if let existing = vertexKeyToId[key] {
                    vid = existing
                } else {
                    vid = vertexPositions.count
                    vertexKeyToId[key] = vid
                    vertexPositions.append(pt)
                    vertexAdjHexes.append([])
                    vertexAdjVertices.append([])
                    vertexAdjEdges.append([])
                }
                if !vertexAdjHexes[vid].contains(hexId) {
                    vertexAdjHexes[vid].append(hexId)
                }
                hVerts.append(vid)
            }
            rawHexVertices.append(hVerts)

            var hEdges: [Int] = []
            for i in 0..<6 {
                let u = hVerts[i]
                let v = hVerts[(i + 1) % 6]
                let eKey = EdgeKey(u, v)
                let eid: Int
                if let existing = edgeKeyToId[eKey] {
                    eid = existing
                } else {
                    eid = edgePairs.count
                    edgeKeyToId[eKey] = eid
                    edgePairs.append((eKey.a, eKey.b))
                    edgeAdjHexes.append([])
                }
                if !edgeAdjHexes[eid].contains(hexId) {
                    edgeAdjHexes[eid].append(hexId)
                }
                vertexAdjVertices[u].insert(v)
                vertexAdjVertices[v].insert(u)
                vertexAdjEdges[u].insert(eid)
                vertexAdjEdges[v].insert(eid)
                hEdges.append(eid)
            }
            rawHexEdges.append(hEdges)
        }

        // Identify the 30 coastal edges and sort them clockwise around the island center
        let coastalEdgeIds: [Int] = edgePairs.indices
            .filter { edgeAdjHexes[$0].count == 1 }
            .sorted { lhs, rhs in
                let ml = midpoint(vertexPositions[edgePairs[lhs].0], vertexPositions[edgePairs[lhs].1])
                let mr = midpoint(vertexPositions[edgePairs[rhs].0], vertexPositions[edgePairs[rhs].1])
                return atan2(ml.y, ml.x) < atan2(mr.y, mr.x)
            }

        // Place 9 harbors around the 30-edge perimeter with non-overlapping vertices
        let harborSlots = [0, 3, 7, 10, 14, 17, 20, 24, 27]
        var harborPool: [HarborType] = [
            .generic3to1,
            .specific2to1(.wood),
            .generic3to1,
            .specific2to1(.brick),
            .generic3to1,
            .specific2to1(.wool),
            .generic3to1,
            .specific2to1(.grain),
            .specific2to1(.ore)
        ]
        if preset == .fairRandom {
            harborPool.shuffle(using: &rng)
        }

        var edgeHarborMap: [Int: HarborType] = [:]
        var vertexHarborMap: [Int: HarborType] = [:]
        var harborMarkers: [HarborMarker] = []

        for (idx, slot) in harborSlots.enumerated() where slot < coastalEdgeIds.count {
            let eid = coastalEdgeIds[slot]
            let hType = harborPool[idx]
            let pair = edgePairs[eid]
            edgeHarborMap[eid] = hType
            vertexHarborMap[pair.0] = hType
            vertexHarborMap[pair.1] = hType

            let mid = midpoint(vertexPositions[pair.0], vertexPositions[pair.1])
            let hexCenter = rawHexCenters[edgeAdjHexes[eid][0]]
            let dx = mid.x - hexCenter.x
            let dy = mid.y - hexCenter.y
            let len = max(0.001, hypot(dx, dy))
            let nx = dx / len
            let ny = dy / len
            let badgeCenter = CGPoint(x: mid.x + nx * 0.62, y: mid.y + ny * 0.62)
            let angle = atan2(Double(ny), Double(nx))

            harborMarkers.append(
                HarborMarker(
                    id: idx,
                    edgeId: eid,
                    v1: pair.0,
                    v2: pair.1,
                    harborType: hType,
                    badgeCenterNormalized: badgeCenter,
                    outwardAngle: angle
                )
            )
        }

        // Assemble final immutable structures
        let finalHexes: [HexTile] = spiralCoords.indices.map { idx in
            HexTile(
                id: idx,
                q: spiralCoords[idx].0,
                r: spiralCoords[idx].1,
                terrain: terrains[idx],
                numberToken: numberTokens[idx],
                centerNormalized: rawHexCenters[idx],
                vertexIds: rawHexVertices[idx],
                edgeIds: rawHexEdges[idx]
            )
        }

        let finalVertices: [BoardVertex] = vertexPositions.indices.map { vid in
            BoardVertex(
                id: vid,
                positionNormalized: vertexPositions[vid],
                adjacentHexIds: vertexAdjHexes[vid].sorted(),
                adjacentVertexIds: Array(vertexAdjVertices[vid]).sorted(),
                adjacentEdgeIds: Array(vertexAdjEdges[vid]).sorted(),
                harbor: vertexHarborMap[vid]
            )
        }

        let finalEdges: [BoardEdge] = edgePairs.indices.map { eid in
            BoardEdge(
                id: eid,
                v1: edgePairs[eid].0,
                v2: edgePairs[eid].1,
                adjacentHexIds: edgeAdjHexes[eid].sorted(),
                isCoastal: edgeAdjHexes[eid].count == 1,
                harbor: edgeHarborMap[eid]
            )
        }

        let desertId = finalHexes.first(where: { $0.terrain == .desert })?.id ?? 18

        return IslandBoard(
            hexes: finalHexes,
            vertices: finalVertices,
            edges: finalEdges,
            harbors: harborMarkers,
            desertHexId: desertId,
            seed: actualSeed
        )
    }

    private static func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
    }

    /// Assigns the 18 standard tokens so that 6s and 8s are NEVER adjacent.
    private static func assignFairNumbers(
        coords: [(Int, Int)],
        nonDesertIndices: [Int],
        rng: inout SeededGenerator
    ) -> [Int: Int] {
        let redNumbers = [6, 6, 8, 8]
        var otherNumbers = [2, 3, 3, 4, 4, 5, 5, 9, 9, 10, 10, 11, 11, 12]

        // Find 4 non-adjacent hexes for red numbers via randomized greedy + fallback backtracking
        var chosenReds: [Int] = []
        for _ in 0..<64 {
            var shuffled = nonDesertIndices
            shuffled.shuffle(using: &rng)
            var picked: [Int] = []
            for idx in shuffled {
                let conflicts = picked.contains { areHexesAdjacent(coords[$0], coords[idx]) }
                if !conflicts {
                    picked.append(idx)
                    if picked.count == 4 { break }
                }
            }
            if picked.count == 4 {
                chosenReds = picked
                break
            }
        }

        if chosenReds.count < 4 {
            // Deterministic exact backtracking guarantee
            func backtrack(_ start: Int, _ current: inout [Int]) -> Bool {
                if current.count == 4 { return true }
                for i in start..<nonDesertIndices.count {
                    let idx = nonDesertIndices[i]
                    if !current.contains(where: { areHexesAdjacent(coords[$0], coords[idx]) }) {
                        current.append(idx)
                        if backtrack(i + 1, &current) { return true }
                        current.removeLast()
                    }
                }
                return false
            }
            var fallback: [Int] = []
            _ = backtrack(0, &fallback)
            chosenReds = fallback
        }

        var result: [Int: Int] = [:]
        var shuffledReds = redNumbers
        shuffledReds.shuffle(using: &rng)
        for (i, hexIdx) in chosenReds.enumerated() {
            result[hexIdx] = shuffledReds[i]
        }

        let remainingHexes = nonDesertIndices.filter { result[$0] == nil }
        otherNumbers.shuffle(using: &rng)
        for (i, hexIdx) in remainingHexes.enumerated() {
            result[hexIdx] = otherNumbers[i]
        }

        return result
    }
}
