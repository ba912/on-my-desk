import CoreGraphics
import Foundation

/// One user-defined pile source: PRs matching `query` become sheets drawn in `colorHex`.
public struct Filter: Codable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var query: String
    public var colorHex: String

    public init(id: UUID = UUID(), name: String, query: String, colorHex: String) {
        self.id = id; self.name = name; self.query = query; self.colorHex = colorHex
    }
}

public extension Filter {
    static func repoPreset(_ repo: String) -> String { "is:pr is:open repo:\(repo)" }
    static let reviewRequestedQuery = "is:pr is:open review-requested:@me"
    static let myPRsQuery = "is:pr is:open author:@me"
    static let palette = ["#3b82f6", "#f59e0b", "#10b981", "#ef4444", "#8b5cf6", "#ec4899"]
}

public extension Filter {
    /// False while the query is empty or still the untouched "OWNER/REPO" preset; such a filter is not sent to GitHub.
    var isRunnable: Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !trimmed.contains("OWNER/REPO")
    }
}

/// The desk can be seen and grabbed only if its middle is on some screen; a sliver of overlap is not enough,
/// because the window's corners are transparent.
public func deskIsReachable(_ frame: CGRect, on visibleFrames: [CGRect]) -> Bool {
    visibleFrames.contains { $0.contains(CGPoint(x: frame.midX, y: frame.midY)) }
}
