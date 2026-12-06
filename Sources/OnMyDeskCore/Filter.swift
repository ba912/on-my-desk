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
