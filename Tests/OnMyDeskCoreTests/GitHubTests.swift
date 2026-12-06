import Foundation
import Testing
@testable import OnMyDeskCore

private let trickyQuery = "is:pr repo:a/b review-requested:@me label:\"버그 수정\" a&b=c+d"

private func queryValue(_ url: URL, _ name: String) -> String? {
    URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
}

@Test func apiURLEncodesQuery() {
    let url = GitHub.apiURL(query: trickyQuery)
    #expect(url.host == "api.github.com")
    #expect(url.path == "/search/issues")
    #expect(queryValue(url, "q") == trickyQuery)
    #expect(queryValue(url, "per_page") == "100")
    #expect(!url.absoluteString.contains(" "))
    #expect(!url.absoluteString.contains("a&b=c+d"))   // & and + inside the query must be escaped
}

@Test func webURLEncodesQuery() {
    let url = GitHub.webURL(query: trickyQuery)
    #expect(url.host == "github.com")
    #expect(url.path == "/pulls")
    #expect(queryValue(url, "q") == trickyQuery)
    #expect(!url.absoluteString.contains("a&b=c+d"))
}

@Test func parseReadsTotalAndItems() throws {
    let json = """
    {"total_count": 250, "incomplete_results": false, "items": [
      {"id": 11, "created_at": "2026-01-02T03:04:05Z", "title": "x", "pull_request": {"url": "u"}},
      {"id": 12, "created_at": "2026-02-03T04:05:06Z", "title": "y", "pull_request": {"url": "u"}}]}
    """
    let result = try GitHub.parse(Data(json.utf8))
    #expect(result.total == 250)
    #expect(result.prs.map(\.id) == [11, 12])
    #expect(result.prs[0].createdAt == ISO8601DateFormatter().date(from: "2026-01-02T03:04:05Z"))
}

@Test func parseRejectsGarbage() {
    #expect(throws: (any Error).self) { try GitHub.parse(Data("not json".utf8)) }
}

@Test func failureMapsStatus() {
    #expect(GitHub.failure(status: 401, body: Data()) == .badToken)
    #expect(GitHub.failure(status: 422, body: Data(#"{"message":"x"}"#.utf8)) == .badQuery("x"))
    #expect(GitHub.failure(status: 403, body: Data()) == .rateLimited)
    #expect(GitHub.failure(status: 429, body: Data()) == .rateLimited)
    #expect(GitHub.failure(status: 500, body: Data()) == .server(500))
}

@Test func failureMessagesAreReadableAndTokenFree() {
    let all: [GitHub.Failure] = [.badToken, .badQuery("bad"), .forbidden("no"), .rateLimited, .offline, .server(500)]
    for failure in all {
        let text = failure.errorDescription ?? ""
        #expect(!text.isEmpty)
        #expect(!text.contains("ghp_"))
    }
    #expect(GitHub.Failure.badToken.errorDescription == "GitHub token is invalid or expired.")
    #expect(GitHub.Failure.offline.errorDescription == "Can't reach GitHub.")
}

@Test func badQueryPrefersTheDetailedReason() {
    let body = #"{"message":"Validation Failed","errors":[{"message":"The listed users and repositories cannot be searched."}]}"#
    #expect(GitHub.failure(status: 422, body: Data(body.utf8))
        == .badQuery("The listed users and repositories cannot be searched."))
}

@Test func forbiddenIsNotMistakenForRateLimit() {
    let sso = #"{"message":"Resource protected by organization SAML enforcement."}"#
    #expect(GitHub.failure(status: 403, body: Data(sso.utf8))
        == .forbidden("Resource protected by organization SAML enforcement."))
    let limit = #"{"message":"API rate limit exceeded for 1.2.3.4."}"#
    #expect(GitHub.failure(status: 403, body: Data(limit.utf8)) == .rateLimited)
}

@Test func parseLoginReadsTheAccountName() throws {
    #expect(try GitHub.parseLogin(Data(#"{"login":"octocat","id":1}"#.utf8)) == "octocat")
    #expect(throws: (any Error).self) { try GitHub.parseLogin(Data("{}".utf8)) }
}

@Test func plainIssuesAreNotSheets() throws {
    // a query without "is:pr" also returns issues; only pull requests belong on the desk
    let json = """
    {"total_count": 2, "items": [
      {"id": 1, "created_at": "2026-01-02T03:04:05Z"},
      {"id": 2, "created_at": "2026-01-02T03:04:05Z", "pull_request": {"url": "u"}}]}
    """
    #expect(try GitHub.parse(Data(json.utf8)).prs.map(\.id) == [2])
}

@Test func searchRequestsSkipTheCache() {
    // otherwise a manual Refresh can show a result up to a minute old
    #expect(GitHub.request(GitHub.apiURL(query: "is:pr"), token: "t").cachePolicy == .reloadIgnoringLocalCacheData)
    #expect(GitHub.request(GitHub.apiURL(query: "is:pr"), token: "t").value(forHTTPHeaderField: "Authorization") == "Bearer t")
    #expect(GitHub.request(GitHub.apiURL(query: "is:pr"), token: nil).value(forHTTPHeaderField: "Authorization") == nil)
}
