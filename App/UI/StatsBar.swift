import SwiftUI
import WalkCore

/// Leiste am unteren Rand, immer sichtbar.
struct StatsBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openSettings) private var openSettings
    @Binding var showsHistory: Bool

    var body: some View {
        HStack(spacing: 22) {
            value(app.sample.map { Format.speed($0.speedKmh) } ?? "–", "Tempo")
            value(Format.distance(app.totals.distanceM), "Distanz")
            value(Format.duration(app.totals.durationS), "Dauer")
            value(Format.count(app.totals.steps), "Schritte")
            value(Format.energy(app.totals.kcal), "Energie")
            location
            randomPlace
            if let p = app.activeProfile { ProfileDot(profile: p, size: 26).padding(.trailing, -12) }
            menu
            controls
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 18))
        .environment(\.colorScheme, .dark)
    }

    private var location: some View {
        let street = app.currentNode?.description
        let place = Format.place(street == nil ? nil : app.placeName, country: app.country)
        return VStack(alignment: .leading, spacing: 2) {
            Label(street ?? app.placeName ?? "Kein Ort", systemImage: "mappin.and.ellipse")
                .font(.system(size: 14, weight: .medium))
            Group {
                if let place { Text(place) }
                // Der Zustand des Pads braucht nur dann eine eigene Zeile, wenn etwas fehlt.
                if place == nil || !app.status.isConnected {
                    HStack(spacing: 5) {
                        Circle().fill(app.status.isConnected ? .green : .orange).frame(width: 7, height: 7)
                        Text(app.status.label)
                    }
                }
            }
            .font(.system(size: 12)).opacity(0.85)
        }
        .lineLimit(1).frame(minWidth: 130, maxWidth: .infinity, alignment: .leading)
        .help([street, place].compactMap { $0 }.joined(separator: "\n"))
    }

    private var randomPlace: some View {
        round("dice.fill", "Zufälliger Ort") { await app.jumpToRandomPlace() }
            .disabled(app.isStarting || app.activeProfile == nil)
            .opacity(app.isStarting ? 0 : 1)
            .overlay { if app.isStarting { ProgressView().controlSize(.small) } }
    }

    private func value(_ text: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text).font(.system(size: 19, weight: .semibold)).monospacedDigit()
            Text(label).font(.system(size: 12)).opacity(0.85)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var menu: some View {
        Menu {
            Button("Anderer Ort …") { app.screen = .start }
            Button("Verlauf …") { showsHistory = true }
            Button("Profil wechseln …") { app.screen = .profiles }
            Divider()
            Button("Einstellungen …") { openSettings() }
        } label: {
            if let p = app.activeProfile { Text(p.name) }
        }
        .menuStyle(.button).buttonStyle(.bordered).tint(.white).fixedSize()
    }

    private var controls: some View {
        HStack(spacing: 10) {
            round("minus", "Langsamer") { await app.changeSpeed(by: -0.5) }.disabled(!app.isBeltRunning)
            // Solange das Pad seinen Zustand nicht meldet, gibt es beide Knöpfe statt eines geratenen.
            if app.canStop { round("stop.fill", "Band stoppen", big: true) { await app.stopBelt() } }
            if !app.canStop || app.sample == nil {
                round("play.fill", "Band starten", big: true) { await app.startBelt() }.disabled(!app.status.isConnected)
            }
            round("plus", "Schneller") { await app.changeSpeed(by: 0.5) }.disabled(!app.isBeltRunning)
        }
    }

    private func round(_ icon: String, _ label: String, big: Bool = false, action: @escaping () async -> Void) -> some View {
        Button { Task { await action() } } label: {
            Image(systemName: icon).font(.system(size: big ? 18 : 14, weight: .bold))
                .frame(width: big ? 44 : 34, height: big ? 44 : 34)
                .background(.white.opacity(big ? 0.28 : 0.16), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(label).accessibilityLabel(label)
    }
}
