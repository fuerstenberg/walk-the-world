import Foundation
import SwiftData
import Testing
import WalkCore

/// Straße nach Osten mit einem Bild alle 10 m; `intersectionAt` hat zusätzlich einen Weg nach links.
@MainActor final class FakeStreet: StreetViewing {
    var onAuthFailure: (() -> Void)?
    var onCrash: (() -> Void)?
    var covered = true, online = true
    var jumps: [Coordinate] = []
    var stepped: [PanoLink] = []
    var intersectionAt: Int?
    var beforeJump: (() async -> Void)?
    private var index = 0

    func node(_ i: Int) -> PanoNode {
        var links = [PanoLink(panoID: "\(i + 1)", heading: 90), PanoLink(panoID: "\(i - 1)", heading: 270)]
        if i == intersectionAt { links.append(PanoLink(panoID: "links", heading: 0)) }
        return PanoNode(panoID: "\(i)", coordinate: .init(lat: 0, lng: Double(i) * 10 / 111_194.93), links: links, description: "Teststraße")
    }
    func start(apiKey: String) async throws {}
    func jump(to c: Coordinate, heading: Double?) async throws -> Arrival? {
        jumps.append(c)
        await beforeJump?()
        guard online else { throw StreetViewError.network }
        guard covered else { return nil }
        index = 0
        return Arrival(node: node(0), heading: heading ?? 90)
    }
    func step(to link: PanoLink) async throws -> PanoNode {
        guard online else { throw StreetViewError.network }
        stepped.append(link)
        index += 1
        return node(index)
    }
}

@MainActor final class FakeBelt: Treadmill {
    let status = AsyncStream<TreadmillStatus> { _ in }
    let samples = AsyncStream<TreadmillSample> { _ in }
    let speedRange = SpeedRange.standard
    var commands: [String] = []
    func connect() {}
    func start() async throws { commands.append("start") }
    func stop() async throws { commands.append("stop") }
    func setSpeed(kmh: Double) async throws { commands.append("speed \(kmh)") }
}

@MainActor struct AppModelTests {
    let street = FakeStreet(), belt = FakeBelt()
    let context: ModelContext
    let app: AppModel
    let profile = Profile(name: "René", colorHex: "#4A90D9")
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        context = try makeContext()
        context.insert(profile)
        app = AppModel(context: context, treadmill: belt, streetView: street, apiKey: { "k" })
        app.handle(.connected(name: "Test"))
    }

    func walk(_ app: AppModel, from: Double, to: Double, at t: Double) {
        app.handle(TreadmillSample(speedKmh: 3.6, totalDistanceM: from, timestamp: t0 + t))
        app.handle(TreadmillSample(speedKmh: 3.6, totalDistanceM: to, timestamp: t0 + t + (to - from)))
    }
    func place() -> StartChoice { .place(.init(lat: 0, lng: 0), name: "Ort") }

    @Test func walkedMetresMoveThroughStreet() async throws {
        app.select(profile, now: t0)
        #expect(await app.startWalk(at: place()) == .ok)
        walk(app, from: 0, to: 35, at: 0)
        for _ in 0..<10 { await app.tick(now: t0 + 35) }
        #expect(street.stepped.count == 3)
        let s = try #require(profile.sessions.first)
        #expect(s.distanceM == 35)
        #expect(s.track.count == 4)
        #expect(s.placeName == "Ort" && s.startLat == 0)
        #expect(profile.lastHeading == 90)
        #expect(abs(profile.lastLng! - 30 / 111_194.93) < 1e-9)
    }

    @Test func standingBeltKeepsPictureStill() async {
        app.select(profile, now: t0)
        _ = await app.startWalk(at: place())
        app.handle(TreadmillSample(speedKmh: 0, totalDistanceM: 500, timestamp: t0))
        await app.tick(now: t0)
        #expect(street.stepped.isEmpty && profile.sessions.isEmpty)
    }

    @Test func offlineMetresAreCaughtUpLater() async {
        app.select(profile, now: t0)
        _ = await app.startWalk(at: place())
        street.online = false
        walk(app, from: 0, to: 52, at: 0)
        for i in 0..<5 { await app.tick(now: t0 + 52 + Double(i) * 20) }
        #expect(street.stepped.isEmpty && app.totals.distanceM == 52)
        street.online = true
        for i in 0..<20 { await app.tick(now: t0 + 200 + Double(i)) }
        #expect(street.stepped.count == 5)
    }

    @Test func turnsOnlyWherePossible() async {
        street.intersectionAt = 0
        app.select(profile, now: t0)
        _ = await app.startWalk(at: place())
        app.turn(.right)
        #expect(app.walker.pendingTurn == nil)
        app.turn(.left)
        walk(app, from: 0, to: 10, at: 0)
        await app.tick(now: t0 + 10)
        #expect(street.stepped.first?.panoID == "links")
    }

    @Test func randomGivesUpAfterTenPlaces() async {
        street.covered = false
        app.select(profile, now: t0)
        #expect(await app.startWalk(at: .random) == .noCoverage)
        #expect(street.jumps.count == 10)
        #expect(Set(street.jumps).count == 10)
    }

    @Test func searchedPlaceWithoutCoverageIsReported() async {
        street.covered = false
        app.select(profile, now: t0)
        #expect(await app.startWalk(at: place()) == .noCoverage)
        #expect(app.screen == .start)
    }

    @Test func countsWithoutGoogleKey() async {
        let app = AppModel(context: context, treadmill: belt, streetView: street, apiKey: { nil })
        app.select(profile, now: t0)
        #expect(await app.startWalk(at: place()) == .noKey)
        #expect(app.screen == .walk && app.streetViewProblem != nil)
        walk(app, from: 0, to: 40, at: 0)
        #expect(app.totals.distanceM == 40)
    }

    @Test func nothingIsCountedWithoutProfile() {
        walk(app, from: 0, to: 40, at: 0)
        #expect(app.totals.distanceM == 0 && app.isBeltRunning)
        #expect(try! context.fetch(FetchDescriptor<WalkSession>()).isEmpty)
    }

    @Test func switchingProfileEndsSessionWithoutTouchingBelt() {
        let other = Profile(name: "Anna", colorHex: "#FF0000")
        context.insert(other)
        app.select(profile, now: t0)
        walk(app, from: 0, to: 40, at: 0)
        app.select(other, now: t0 + 41)
        #expect(profile.sessions.first?.endedAt == t0 + 40)
        walk(app, from: 40, to: 60, at: 41)
        #expect(other.sessions.first?.distanceM == 20)
        #expect(profile.sessions.first?.distanceM == 40)
        #expect(belt.commands.isEmpty)
    }

    @Test func restartResumesRecentSessionOnly() {
        app.select(profile, now: t0)
        walk(app, from: 0, to: 40, at: 0)
        let again = AppModel(context: context, treadmill: belt, streetView: street, apiKey: { "k" })
        again.select(profile, now: t0 + 100)
        #expect(again.totals.distanceM == 40)
        walk(again, from: 50, to: 60, at: 101)
        #expect(profile.sessions.count == 1 && profile.sessions[0].distanceM == 50)

        let late = AppModel(context: context, treadmill: belt, streetView: street, apiKey: { "k" })
        late.select(profile, now: t0 + 5000)
        #expect(late.totals.distanceM == 0)
        #expect(profile.sessions[0].endedAt != nil)
    }

    @Test func standingLongEndsSessionAndNextWalkIsNew() async {
        app.select(profile, now: t0)
        walk(app, from: 0, to: 40, at: 0)
        await app.tick(now: t0 + 341)
        #expect(profile.sessions.first?.endedAt == t0 + 40)
        walk(app, from: 40, to: 50, at: 1000)
        #expect(profile.sessions.count == 2)
    }

    @Test func speedButtonsNeverStartStandingBelt() async {
        app.select(profile, now: t0)
        await app.changeSpeed(by: 0.5)
        #expect(belt.commands.isEmpty)
        app.handle(TreadmillSample(speedKmh: 3.5, timestamp: t0))
        await app.changeSpeed(by: 0.5)
        await app.changeSpeed(by: 0.5)
        #expect(belt.commands == ["speed 4.0", "speed 4.5"])
        await app.toggleBelt()
        #expect(belt.commands.last == "stop")
    }

    @Test func noCommandsWhileDisconnected() async {
        app.handle(.disconnected)
        await app.toggleBelt()
        #expect(belt.commands.isEmpty && app.message != nil)
    }

    @Test func toggleNeverStartsWhenBeltStateIsUnknown() async {
        await app.toggleBelt()          // verbunden, aber noch keine Meldung vom Pad
        #expect(belt.commands == ["stop"])
    }

    @Test func secondPressDuringStartupStops() async {
        app.handle(TreadmillSample(speedKmh: 0, timestamp: t0))
        await app.toggleBelt()
        app.handle(TreadmillSample(speedKmh: 0, timestamp: t0 + 1))
        #expect(app.canStop)
        await app.toggleBelt()
        #expect(belt.commands == ["start", "stop"])
    }

    @Test func longDisconnectIsCreditedToSameSession() async {
        app.select(profile, now: t0)
        walk(app, from: 0, to: 40, at: 0)
        app.handle(.disconnected)
        app.handle(.connected(name: "Test"))
        await app.tick(now: t0 + 700)
        app.handle(TreadmillSample(speedKmh: 0, totalDistanceM: 600, timestamp: t0 + 700))
        #expect(profile.sessions.count == 1 && profile.sessions[0].distanceM == 600)
    }

    @Test func switchingProfileWhileLoadingKeepsPositionsApart() async {
        let other = Profile(name: "Anna", colorHex: "#FF0000")
        context.insert(other)
        app.select(profile, now: t0)
        street.beforeJump = { app.select(other, now: t0) }
        #expect(await app.startWalk(at: place()) == .cancelled)
        #expect(other.lastLat == nil && profile.lastLat == nil)
        #expect(app.screen == .start && !app.isStarting)
    }

    @Test func deletingProfileWhileLoadingIsSafe() async {
        profile.lastLat = 0; profile.lastLng = 0
        app.select(profile, now: t0)
        street.beforeJump = { app.delete(profile) }
        #expect(await app.startWalk(at: .resume) == .cancelled)
        #expect(app.screen == .profiles && app.currentNode == nil)
    }

    @Test func rejectedKeyShowsKeyHintEvenIfJumpFails() async {
        app.select(profile, now: t0)
        street.online = false
        street.beforeJump = { street.onAuthFailure?() }
        #expect(await app.startWalk(at: place()) == .noKey)
        #expect(app.screen == .walk && app.streetViewProblem?.contains("Schlüssel") == true)
    }

    @Test func crashLoopStopsReloading() async {
        app.select(profile, now: t0)
        _ = await app.startWalk(at: place())
        for _ in 0..<10 { await app.streetViewCrashed() }
        #expect(street.jumps.count == 4)        // Start und drei Neuversuche
        #expect(app.streetViewProblem != nil)
    }

    @Test func formatsGermanNumbers() {
        #expect(Format.distance(2040) == "2,04 km")
        #expect(Format.distance(340) == "340 m")
        #expect(Format.speed(3.5) == "3,5 km/h")
        #expect(Format.duration(2173) == "00:36:13")
        #expect(Format.count(2491) == "2.491")
    }
}
