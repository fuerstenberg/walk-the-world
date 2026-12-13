import Foundation
import Observation
import SwiftData
import WalkCore

enum StartChoice: Equatable { case resume, place(Coordinate, name: String), random }
enum StartResult {
    case ok, noCoverage, offline
    /// Schlüssel fehlt oder wird abgelehnt; der Lauf-Bildschirm zeigt den Hinweis dazu.
    case noKey
    /// Inzwischen wurde ein anderes Profil oder ein anderer Ort gewählt.
    case cancelled
}
enum Screen { case profiles, start, walk }

/// Verbindet Pad, Straßenansicht und Speicher.
@MainActor @Observable final class AppModel {
    var screen = Screen.profiles
    private(set) var activeProfile: Profile?
    private(set) var status = TreadmillStatus.searching
    /// Letzte Meldung des Pads; `nil`, solange keine Verbindung besteht.
    private(set) var sample: TreadmillSample?
    private(set) var totals = SessionTotals()
    private(set) var walker = Walker(heading: 0)
    private(set) var currentNode: PanoNode?
    private(set) var placeName: String?
    private(set) var streetViewProblem: String?
    private(set) var isStarting = false
    var message: String?

    let treadmill: any Treadmill
    let streetView: any StreetViewing
    private let context: ModelContext
    private let apiKey: () -> String?

    private var tracker: SessionTracker?
    private var session: WalkSession?
    private var lastChoice: StartChoice?
    private var isStepping = false
    private var retryAfter = Date.distantPast
    private var lastSave = Date.distantPast
    private var targetSpeed: (kmh: Double, until: Date)?
    private var startRequestedAt: Date?
    private var startToken = 0
    private var crashes = 0
    private var awake: NSObjectProtocol?

    var isBeltRunning: Bool { (sample?.speedKmh ?? 0) > 0 }
    /// Im Zweifel Stopp: auch beim Anlaufen und solange das Pad seinen Zustand noch nicht gemeldet hat.
    var canStop: Bool { status.isConnected && (isBeltRunning || isStartingBelt || sample == nil) }
    private var isStartingBelt: Bool { startRequestedAt.map { Date.now.timeIntervalSince($0) < 10 } ?? false }
    var turns: Set<Turn> {
        guard let currentNode, walker.isIntersection(currentNode) else { return [] }
        return Set(walker.options(at: currentNode).keys)
    }

    init(context: ModelContext, treadmill: any Treadmill, streetView: any StreetViewing, apiKey: @escaping () -> String?) {
        self.context = context
        self.treadmill = treadmill
        self.streetView = streetView
        self.apiKey = apiKey
        streetView.onAuthFailure = { [weak self] in
            self?.currentNode = nil
            self?.streetViewProblem = "Google lehnt den Schlüssel ab. Bitte in den Einstellungen prüfen."
        }
        streetView.onCrash = { [weak self] in Task { await self?.streetViewCrashed() } }
    }

    /// Startet Verbindung und Schleifen; läuft bis zum Beenden der App.
    func run() {
        Task { for await s in treadmill.status { handle(s) } }
        Task { for await s in treadmill.samples { handle(s) } }
        Task {
            while true {
                await tick(now: .now)
                try? await Task.sleep(for: .milliseconds(700))
            }
        }
        treadmill.connect()
    }

    // MARK: Profil

    func select(_ profile: Profile, now: Date = .now) {
        if profile !== activeProfile {
            cancelStart()
            finishSession()
            activeProfile = profile
            currentNode = nil
            placeName = nil
            lastChoice = nil
            tracker = resumeTracker(for: profile, now: now)
            totals = tracker?.totals ?? SessionTotals()
        }
        screen = .start
    }

    private func resumeTracker(for p: Profile, now: Date) -> SessionTracker {
        let open = p.sessions.filter { $0.endedAt == nil }.sorted { $0.lastActivityAt > $1.lastActivityAt }
        for s in open where s !== open.first || !SessionTracker.canResume(lastActivity: s.lastActivityAt, now: now) {
            s.endedAt = s.lastActivityAt
        }
        session = open.first { $0.endedAt == nil }
        return SessionTracker(heightCm: p.heightCm, weightKg: p.weightKg,
                              resuming: session?.sessionTotals, lastActivity: session?.lastActivityAt)
    }

    func delete(_ profile: Profile) {
        if profile === activeProfile {
            cancelStart()
            session = nil
            tracker = nil
            activeProfile = nil
            currentNode = nil
            totals = SessionTotals()
            screen = .profiles
        }
        context.delete(profile)
        save()
    }

    // MARK: Startort

    /// Ein neuer Aufruf löst einen noch laufenden ab.
    func startWalk(at choice: StartChoice) async -> StartResult {
        startToken += 1
        let token = startToken
        guard let key = apiKey() else {
            isStarting = false
            currentNode = nil
            if case .place(_, let name) = choice { placeName = name }
            return showProblem("Für die Straßenansicht fehlt noch der Google-Schlüssel.", choice)
        }
        isStarting = true
        defer { if token == startToken { isStarting = false } }
        streetViewProblem = nil
        do {
            try await streetView.start(apiKey: key)
            guard token == startToken else { return .cancelled }

            var arrival: Arrival?, name: String?
            switch choice {
            case .resume:
                guard let p = activeProfile, let c = p.lastCoordinate else { return .noCoverage }
                name = p.lastPlaceName
                arrival = try await streetView.jump(to: c, heading: p.lastHeading)
            case .place(let c, let place):
                name = place
                arrival = try await streetView.jump(to: c, heading: nil)
            case .random:
                var rng = SystemRandomNumberGenerator()
                var tried: Set<String> = placeName.map { [$0] } ?? []
                for _ in 0..<10 where arrival == nil {
                    guard token == startToken, let place = RandomPlaces.pick(using: &rng, excluding: tried) else { break }
                    tried.insert(place.name)
                    name = place.name
                    arrival = try await streetView.jump(to: place.coordinate, heading: nil)
                }
            }
            guard token == startToken else { return .cancelled }
            // Google meldet einen falschen Schlüssel manchmal erst während des Sprungs.
            if let problem = streetViewProblem { return showProblem(problem, choice) }
            guard let arrival else { return .noCoverage }
            arrive(arrival, name: name, choice: choice)
            return .ok
        } catch {
            guard token == startToken else { return .cancelled }
            if let problem = streetViewProblem { return showProblem(problem, choice) }
            return .offline
        }
    }

    private func showProblem(_ text: String, _ choice: StartChoice) -> StartResult {
        streetViewProblem = text
        lastChoice = choice
        screen = .walk
        return .noKey
    }

    private func cancelStart() {
        startToken += 1
        isStarting = false
    }

    private func arrive(_ a: Arrival, name: String?, choice: StartChoice) {
        walker = Walker(heading: a.heading)
        currentNode = a.node
        placeName = name
        lastChoice = choice
        markPlace()
        remember()
        save()
        screen = .walk
    }

    /// Nach neuem Schlüssel oder Absturz der Web-Ansicht: am selben Ort weitermachen.
    func reloadStreetView() async {
        guard screen == .walk, let lastChoice else { return }
        let budget = walker.budgetM
        let choice: StartChoice = currentNode != nil ? .resume : lastChoice
        switch await startWalk(at: choice) {
        case .ok: walker.credit(budget)
        case .offline: streetViewProblem = "Die Straßenansicht ist gerade nicht erreichbar."
        case .noCoverage: streetViewProblem = "Hier gibt es keine Straßenansicht."
        case .noKey, .cancelled: break
        }
    }

    /// Jedes Neuladen erzeugt ein neues, abrechenbares Panorama; deshalb höchstens dreimal von selbst.
    func streetViewCrashed() async {
        crashes += 1
        guard crashes <= 3 else {
            streetViewProblem = "Die Straßenansicht ist mehrfach abgestürzt."
            return
        }
        await reloadStreetView()
    }

    // MARK: Pad

    func handle(_ s: TreadmillStatus) {
        status = s
        if !s.isConnected { sample = nil; targetSpeed = nil; startRequestedAt = nil }
    }

    func handle(_ s: TreadmillSample) {
        sample = s
        if s.speedKmh > 0 { startRequestedAt = nil }
        guard tracker != nil, let activeProfile else { return }
        let (delta, event) = tracker!.ingest(s)
        switch event {
        case .started:
            close(session)
            let new = WalkSession(profile: activeProfile, startedAt: s.timestamp)
            context.insert(new)
            session = new
            markPlace()
        case .ended:
            close(session)
            session = nil
        case nil: break
        }
        totals = tracker!.totals
        if currentNode != nil { walker.credit(delta) }
        if let session {
            session.sessionTotals = totals
            session.lastActivityAt = tracker!.lastActivity ?? s.timestamp
        }
        if event != nil || s.timestamp.timeIntervalSince(lastSave) >= 5 {
            lastSave = s.timestamp
            save()
        }
    }

    func toggleBelt() async {
        guard status.isConnected else { message = "Das Pad ist nicht verbunden."; return }
        if canStop { await stopBelt() } else { await startBelt() }
    }

    func startBelt() async {
        targetSpeed = nil
        startRequestedAt = .now
        do { try await treadmill.start() } catch {
            startRequestedAt = nil
            report(error)
        }
    }

    func stopBelt() async {
        targetSpeed = nil
        startRequestedAt = nil
        do { try await treadmill.stop() } catch { report(error) }
    }

    private func report(_ error: Error) {
        if !(error is CancellationError) { message = error.localizedDescription }
    }

    func changeSpeed(by step: Double) async {
        guard isBeltRunning, let sample else { return }     // ein stehendes Band startet nur über Start
        // Das Band beschleunigt langsam: schnelle Tastendrücke zählen vom Zieltempo aus.
        let base = targetSpeed.flatMap { $0.until > .now ? $0.kmh : nil } ?? sample.speedKmh
        let target = treadmill.speedRange.clamp(((base + step) * 2).rounded() / 2)
        targetSpeed = (target, .now + 4)
        do { try await treadmill.setSpeed(kmh: target) } catch {
            targetSpeed = nil
            report(error)
        }
    }

    // MARK: Gehen

    func turn(_ t: Turn) {
        guard turns.contains(t) else { return }
        walker.pendingTurn = t
    }

    /// Geht höchstens ein Straßenbild weiter und prüft, ob die Session zu Ende ist.
    func tick(now: Date) async {
        // Nach dem Wiederverbinden erst die nächste Meldung abwarten: Sie kann nachzutragende Strecke bringen.
        if sample != nil, let t = tracker, t.isActive, let last = t.lastActivity,
           !SessionTracker.canResume(lastActivity: last, now: now) {
            _ = tracker?.end()
            close(session)
            session = nil
            save()
        }
        updateWakeLock(now: now)

        guard !isStepping, !isStarting, now >= retryAfter, let from = currentNode, let link = walker.nextLink(at: from) else { return }
        isStepping = true
        defer { isStepping = false }
        do {
            let to = try await streetView.step(to: link)
            // Inzwischen kann ein anderer Ort oder ein anderes Profil gewählt worden sein.
            guard currentNode == from, !isStarting else { return }
            walker.didMove(from: from, to: to, via: link)
            currentNode = to
            if let session { session.track.append(to.coordinate) }
            remember()
        } catch {
            retryAfter = now + 10       // Guthaben bleibt stehen und wird später nachgeholt
        }
    }

    private func markPlace() {
        guard let session, let node = currentNode else { return }
        if session.startLat == nil {
            session.startLat = node.coordinate.lat
            session.startLng = node.coordinate.lng
            session.placeName = placeName
        }
        session.track.append(node.coordinate)
    }

    private func remember() {
        guard let p = activeProfile, let node = currentNode else { return }
        p.lastLat = node.coordinate.lat
        p.lastLng = node.coordinate.lng
        p.lastHeading = walker.heading
        p.lastPlaceName = placeName
    }

    // MARK: Speichern

    private func close(_ s: WalkSession?) {
        guard let s, s.endedAt == nil else { return }
        s.endedAt = s.lastActivityAt
    }

    private func finishSession() {
        _ = tracker?.end()
        close(session)
        session = nil
        save()
    }

    /// Beim Beenden bleibt die Session offen, damit sie nach einem Neustart weitergehen kann.
    func save() {
        tracker?.heightCm = activeProfile?.heightCm
        tracker?.weightKg = activeProfile?.weightKg
        do { try context.save() } catch {
            NSLog("Speichern fehlgeschlagen: %@", "\(error)")
            message = "Der Lauf konnte nicht gespeichert werden."
        }
    }

    private func updateWakeLock(now: Date) {
        let walking = tracker?.isActive == true
            && tracker?.lastActivity.map { SessionTracker.canResume(lastActivity: $0, now: now) } == true
        if walking, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(
                options: [.idleDisplaySleepDisabled, .userInitiated], reason: "Lauf auf dem Walking Pad")
        } else if !walking, let token = awake {
            ProcessInfo.processInfo.endActivity(token)
            awake = nil
        }
    }
}
