import Foundation

public struct PullRequest: Equatable {
    public let id: Int
    public let createdAt: Date
    public init(id: Int, createdAt: Date) { self.id = id; self.createdAt = createdAt }
}

/// One document on the desk.
public struct Sheet: Equatable {
    public let prID: Int
    public let colorHex: String
    public let createdAt: Date
    public init(prID: Int, colorHex: String, createdAt: Date) {
        self.prID = prID; self.colorHex = colorHex; self.createdAt = createdAt
    }
}

public struct Placement: Equatable {
    /// Fraction of the desk width the sheet's center may use, 0...1.
    public let x: Double
    /// Depth row, 0 (back) ... 3 (front).
    public let lane: Int
    /// Degrees, -45...45.
    public let turn: Double
    /// Points from the desk surface of that lane up to the sheet's underside.
    public let height: Double
}

public enum PileMetrics {
    public static let laneCount = 4
    public static let sheetWidth = 60.0
    public static let sheetDepth = 82.0
    public static let sheetThickness = 5.0
    static let heapCenters = [0.18, 0.41, 0.62, 0.84]
    static let heapSpread = 0.12
    static let maxTurn = 45.0
}

/// A PR matched by several filters becomes one sheet in the color of the first filter listed.
/// Result is oldest first, so old PRs end up at the bottom of the pile.
public func mergeSheets(_ results: [(filter: Filter, prs: [PullRequest])]) -> [Sheet] {
    var seen = Set<Int>()
    var sheets: [Sheet] = []
    for (filter, prs) in results {
        for pr in prs where seen.insert(pr.id).inserted {
            sheets.append(Sheet(prID: pr.id, colorHex: filter.colorHex, createdAt: pr.createdAt))
        }
    }
    return sheets.sorted { ($0.createdAt, $0.prID) < ($1.createdAt, $1.prID) }
}

/// Where each sheet lies. `x`, `lane` and `turn` depend only on the sheet's PR id, so the pile
/// does not reshuffle when other PRs come and go; only `height` depends on what is underneath.
public func layout(_ sheets: [Sheet], deskWidth: Double) -> [Placement] {
    let half = Int(PileMetrics.sheetWidth / 2)
    let inner = Int(PileMetrics.sheetWidth * 0.3)   // the middle 60% decides what the sheet rests on
    let deskWidth = max(0, deskWidth)
    let columns = Int(deskWidth) + 2 * half + 1
    var heights = [[Double]](repeating: [Double](repeating: 0, count: columns), count: PileMetrics.laneCount)

    return sheets.map { sheet in
        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(sheet.prID)))
        // Always draw the same five values in the same order, whichever branch is taken.
        let lane = min(PileMetrics.laneCount - 1, Int(rng.unit() * Double(PileMetrics.laneCount)))
        let inHeap = rng.unit() < 0.8
        let heap = PileMetrics.heapCenters[min(3, Int(rng.unit() * 4))]
        let scatter = rng.centered()
        let turn = rng.centered() * PileMetrics.maxTurn
        let x = min(1, max(0, inHeap ? heap + scatter * PileMetrics.heapSpread : (scatter + 1) / 2))

        let center = half + Int(x * deskWidth)
        let land = heights[lane][(center - inner)...(center + inner)].max() ?? 0
        for c in (center - half)...(center + half) { heights[lane][c] = land + PileMetrics.sheetThickness }
        return Placement(x: x, lane: lane, turn: turn, height: land)
    }
}

struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<1
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }

    /// Roughly -1...1, bunched around 0.
    mutating func centered() -> Double { (unit() + unit() + unit() - 1.5) / 1.5 }
}
