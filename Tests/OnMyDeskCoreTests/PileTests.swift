import Testing
@testable import OnMyDeskCore

@Test func toolchainRunsTests() {
    #expect(Filter.repoPreset("a/b") == "is:pr is:open repo:a/b")
}
