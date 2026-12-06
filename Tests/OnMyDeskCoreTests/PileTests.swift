import Foundation
import Testing
@testable import OnMyDeskCore

private func pr(_ id: Int, day: Int = 0) -> PullRequest {
    PullRequest(id: id, createdAt: Date(timeIntervalSince1970: Double(day) * 86_400))
}
private let blue = Filter(name: "A", query: "a", colorHex: "#3b82f6")
private let amber = Filter(name: "B", query: "b", colorHex: "#f59e0b")
private func sheets(_ ids: [Int]) -> [Sheet] {
    ids.map { Sheet(prID: $0, colorHex: "#3b82f6", createdAt: Date(timeIntervalSince1970: Double($0))) }
}

@Test func duplicateTakesTopFilterColor() {
    let merged = mergeSheets([(blue, [pr(7)]), (amber, [pr(7), pr(8)])])
    #expect(merged.count == 2)
    #expect(merged.first { $0.prID == 7 }?.colorHex == "#3b82f6")
    #expect(merged.first { $0.prID == 8 }?.colorHex == "#f59e0b")
}

@Test func sheetsAreOldestFirst() {
    let merged = mergeSheets([(blue, [pr(1, day: 5), pr(2, day: 1)]), (amber, [pr(3, day: 3)])])
    #expect(merged.map(\.prID) == [2, 3, 1])
}

@Test func layoutIsDeterministic() {
    let s = sheets(Array(1...50))
    #expect(layout(s, deskWidth: 480) == layout(s, deskWidth: 480))
}

@Test func removingOnePRKeepsOthersInPlace() {
    let all = Array(1...40)
    let before = Dictionary(uniqueKeysWithValues: zip(all, layout(sheets(all), deskWidth: 480)))
    let rest = all.filter { $0 != 17 }
    for (id, p) in zip(rest, layout(sheets(rest), deskWidth: 480)) {
        #expect(p.x == before[id]!.x)
        #expect(p.lane == before[id]!.lane)
        #expect(p.turn == before[id]!.turn)
    }
}

@Test func placementsStayOnDesk() {
    let placements = layout(sheets(Array(1...200)), deskWidth: 480)
    #expect(placements.count == 200)
    for p in placements {
        #expect((0...1).contains(p.x))
        #expect((0...3).contains(p.lane))
        #expect(abs(p.turn) <= 45)
        #expect(p.height >= 0)
    }
}

@Test func crowdedDeskStacks() {
    #expect(layout(sheets(Array(1...200)), deskWidth: 480).contains { $0.height > 0 })
}

@Test func sheetsSpreadAcrossDeskAndLanes() {
    let placements = layout(sheets(Array(1...200)), deskWidth: 480)
    #expect(Set(placements.map(\.lane)).count == 4)
    #expect(placements.contains { $0.x < 0.3 } && placements.contains { $0.x > 0.7 })
}

@Test func deskIsReachableOnlyWhenItsCenterIsOnAScreen() {
    let screen = CGRect(x: 0, y: 0, width: 1600, height: 1000)
    #expect(deskIsReachable(CGRect(x: 400, y: 100, width: 640, height: 430), on: [screen]))
    // only a transparent corner overlaps: the desk would be invisible and unclickable
    #expect(!deskIsReachable(CGRect(x: 1590, y: 990, width: 640, height: 430), on: [screen]))
    #expect(!deskIsReachable(CGRect(x: 3000, y: 100, width: 640, height: 430), on: [screen]))
    #expect(deskIsReachable(CGRect(x: 3000, y: 100, width: 640, height: 430),
                            on: [screen, CGRect(x: 2560, y: 0, width: 1600, height: 1000)]))
}

@Test func placeholderAndEmptyQueriesAreNotRun() {
    #expect(!Filter(name: "r", query: Filter.repoPreset("OWNER/REPO"), colorHex: "#000000").isRunnable)
    #expect(!Filter(name: "e", query: "   ", colorHex: "#000000").isRunnable)
    #expect(Filter(name: "ok", query: Filter.repoPreset("rust-lang/rust"), colorHex: "#000000").isRunnable)
}

@Test func layoutSurvivesADeskTooNarrowForSheets() {
    #expect(layout(sheets(Array(1...5)), deskWidth: -50).count == 5)
    #expect(layout(sheets(Array(1...5)), deskWidth: 0).count == 5)
}
