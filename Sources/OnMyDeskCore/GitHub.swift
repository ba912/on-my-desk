import Foundation

public enum GitHub {
    public struct SearchResult: Equatable {
        /// How many PRs match on GitHub; may be more than `prs.count` (one page, max 100).
        public let total: Int
        public let prs: [PullRequest]
    }

    public enum Failure: Error, Equatable, LocalizedError {
        case badToken
        case badQuery(String)
        case forbidden(String)
        case rateLimited
        case offline
        case server(Int)

        public var errorDescription: String? {
            switch self {
            case .badToken: "GitHub token is invalid or expired."
            case .badQuery(let message): "GitHub rejected the query: \(message)"
            case .forbidden(let message): "GitHub denied access: \(message)"
            case .rateLimited: "GitHub rate limit reached. Will retry."
            case .offline: "Can't reach GitHub."
            case .server(let code): "GitHub returned \(code)."
            }
        }
    }

    public static func apiURL(query: String) -> URL {
        url("https://api.github.com/search/issues", [
            ("q", query), ("per_page", "100"), ("sort", "created"), ("order", "asc"),
        ])
    }

    /// The same query on github.com, so the list the user sees matches the sheets on the desk.
    public static func webURL(query: String) -> URL {
        url("https://github.com/pulls", [("q", query)])
    }

    public static func parse(_ data: Data) throws -> SearchResult {
        struct Response: Decodable {
            struct Marker: Decodable {}
            // `pull_request` is present only on pull requests; plain issues do not have it
            struct Item: Decodable { let id: Int; let created_at: Date; let pull_request: Marker? }
            let total_count: Int
            let items: [Item]
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(Response.self, from: data)
        return SearchResult(total: response.total_count,
                            prs: response.items.filter { $0.pull_request != nil }
                                .map { PullRequest(id: $0.id, createdAt: $0.created_at) })
    }

    public static func failure(status: Int, body: Data) -> Failure {
        struct Message: Decodable {
            struct Detail: Decodable { let message: String? }
            let message: String
            let errors: [Detail]?
        }
        let decoded = try? JSONDecoder().decode(Message.self, from: body)
        let message = decoded?.message
        switch status {
        case 401: return .badToken
        case 422:
            // "Validation Failed" alone says nothing; the first detail names the actual problem.
            return .badQuery(decoded?.errors?.compactMap(\.message).first ?? message ?? "invalid query")
        case 429: return .rateLimited
        case 403:
            // 403 is both "rate limited" and "not allowed" (e.g. a token an organization has not authorized).
            if let message, !message.localizedCaseInsensitiveContains("rate limit") { return .forbidden(message) }
            return .rateLimited
        default: return .server(status)
        }
    }

    public static func search(query: String, token: String?,
                              session: URLSession = .shared) async throws -> SearchResult {
        try parse(await get(apiURL(query: query), token: token, session: session))
    }

    public static func parseLogin(_ data: Data) throws -> String {
        struct User: Decodable { let login: String }
        return try JSONDecoder().decode(User.self, from: data).login
    }

    /// Who the token belongs to. Used to tell the user a pasted token actually works.
    public static func login(token: String, session: URLSession = .shared) async throws -> String {
        try parseLogin(await get(URL(string: "https://api.github.com/user")!, token: token, session: session))
    }

    static func request(_ url: URL, token: String?) -> URLRequest {
        // GitHub allows caching for a minute; a manual Refresh should show what is true now
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return request
    }

    private static func get(_ url: URL, token: String?, session: URLSession) async throws -> Data {
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request(url, token: token)) }
        catch is URLError { throw Failure.offline }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw failure(status: status, body: data) }
        return data
    }

    private static func url(_ base: String, _ items: [(String, String)]) -> URL {
        var components = URLComponents(string: base)!
        components.queryItems = items.map { URLQueryItem(name: $0.0, value: $0.1) }
        // URLComponents leaves "+" as is, and servers read a bare "+" as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url!
    }
}
