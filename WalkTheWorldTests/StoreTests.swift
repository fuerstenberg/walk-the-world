import SwiftData
import Testing
import WalkCore
import Foundation

@MainActor func makeContext() throws -> ModelContext {
    let container = try ModelContainer(for: Profile.self, WalkSession.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    return ModelContext(container)
}

@MainActor struct StoreTests {
    @Test func profileTotalsSumSessions() throws {
        let ctx = try makeContext()
        let p = Profile(name: "René", colorHex: "#4A90D9")
        ctx.insert(p)
        for d in [1200.0, 800] {
            let s = WalkSession(profile: p, startedAt: .now)
            s.distanceM = d; s.steps = 10; s.kcal = 5; s.durationS = 60
            ctx.insert(s)
        }
        try ctx.save()
        let loaded = try #require(try ModelContext(ctx.container).fetch(FetchDescriptor<Profile>()).first)
        #expect(loaded.totals == ProfileTotals(distanceM: 2000, kcal: 10, durationS: 120, steps: 20, sessionCount: 2))
        #expect(Profile(name: "Neu", colorHex: "#000000").totals == ProfileTotals())
    }

    @Test func trackSurvivesSaving() throws {
        let ctx = try makeContext()
        let s = WalkSession(profile: nil, startedAt: .now)
        let track = [Coordinate(lat: 1, lng: 2), Coordinate(lat: 3, lng: 4), Coordinate(lat: 5, lng: 6)]
        s.track = track
        ctx.insert(s)
        try ctx.save()
        #expect(try ModelContext(ctx.container).fetch(FetchDescriptor<WalkSession>()).first?.track == track)
    }

    @Test func deletingProfileRemovesOnlyItsSessions() throws {
        let ctx = try makeContext()
        let a = Profile(name: "A", colorHex: "#000000"), b = Profile(name: "B", colorHex: "#FFFFFF")
        ctx.insert(a); ctx.insert(b)
        ctx.insert(WalkSession(profile: a, startedAt: .now))
        ctx.insert(WalkSession(profile: b, startedAt: .now))
        try ctx.save()
        #expect(a.sessions.count == 1 && b.sessions.count == 1)
        ctx.delete(a)
        try ctx.save()
        let left = try ctx.fetch(FetchDescriptor<WalkSession>())
        #expect(left.count == 1 && left.first?.profile?.name == "B")
    }
}

@Test func googleKeyIsKeptInSettings() {
    let d = MemoryDefaults()
    GoogleKey.save("  abc\n", in: d)
    #expect(GoogleKey.load(from: d, old: { Issue.record("Schlüsselbund gefragt"); return nil }) == "abc")
    GoogleKey.save("", in: d)
    #expect(GoogleKey.load(from: d, old: { Issue.record("Schlüsselbund gefragt"); return nil }) == nil)
}

@Test(arguments: ["alt", nil]) func keychainIsAskedOnlyOnce(old: String?) {
    let d = MemoryDefaults()
    var asked = 0
    for _ in 0..<3 {
        #expect(GoogleKey.load(from: d, old: { asked += 1; return old }) == old)
    }
    #expect(asked == 1)
}

@Test func placeChangeSplitsTrack() {
    let track = [Coordinate(lat: 0, lng: 0), Coordinate(lat: 0, lng: 0.0001), Coordinate(lat: 40, lng: 10)]
    #expect(track.walkedSegments.map(\.count) == [2, 1])
}
