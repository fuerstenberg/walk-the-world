import MapKit
import SwiftUI
import WalkCore

struct HistorySheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Verlauf – \(app.activeProfile?.name ?? "")").font(.title2.bold())
                Spacer()
                Button("Fertig") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding()
            if let p = app.activeProfile { HistoryView(profile: p) }
        }
        .frame(minWidth: 820, idealWidth: 960, minHeight: 520, idealHeight: 620)
    }
}

struct HistoryView: View {
    let profile: Profile
    @State private var selection: UUID?
    @State private var camera = MapCameraPosition.automatic

    private var sessions: [WalkSession] { profile.sessions.sorted { $0.startedAt > $1.startedAt } }

    var body: some View {
        if profile.sessions.isEmpty {
            ContentUnavailableView("Noch keine Läufe", systemImage: "figure.walk", description: Text("Stell dich aufs Band und los."))
                .frame(maxHeight: .infinity)
        } else {
            let t = profile.totals
            HStack(spacing: 32) {
                total(Format.distance(t.distanceM), "Distanz")
                total(Format.duration(t.durationS), "Dauer")
                total(Format.count(t.steps), "Schritte")
                total(Format.energy(t.kcal), "Energie")
                total(Format.count(t.sessionCount), t.sessionCount == 1 ? "Lauf" : "Läufe")
                Spacer()
                if selection != nil { Button("Alle Strecken zeigen") { selection = nil } }
            }
            .padding(.horizontal).padding(.bottom, 12)
            HSplitView {
                List(sessions, selection: $selection) { s in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.placeName ?? "Ohne Ort").font(.headline)
                        Text("\(Format.distance(s.distanceM)) · \(Format.duration(s.durationS)) · \(Format.count(s.steps)) Schritte").monospacedDigit()
                        Text(Format.date(s.startedAt)).font(.callout).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .frame(minWidth: 280, idealWidth: 320, maxWidth: 420)
                Map(position: $camera) {
                    ForEach(sessions.filter { selection == nil || $0.id == selection }) { s in
                        ForEach(Array(s.track.walkedSegments.enumerated()), id: \.offset) { _, part in
                            MapPolyline(coordinates: part.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) })
                                .stroke(Color(hex: profile.colorHex), lineWidth: 5)
                        }
                        if let lat = s.startLat, let lng = s.startLng {
                            Marker(s.placeName ?? "Start", systemImage: "figure.walk", coordinate: .init(latitude: lat, longitude: lng))
                                .tint(Color(hex: profile.colorHex))
                        }
                    }
                }
                .frame(minWidth: 360, maxHeight: .infinity)
            }
            .onChange(of: selection) { camera = .automatic }
        }
    }

    private func total(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.title3.bold()).monospacedDigit()
            Text(label).font(.callout).foregroundStyle(.secondary)
        }
    }
}

extension [Coordinate] {
    /// Wer mitten im Lauf den Ort wechselt, springt; dort beginnt auf der Karte eine neue Linie.
    var walkedSegments: [[Coordinate]] {
        reduce(into: []) { parts, c in
            if let last = parts.last?.last, Geo.distance(last, c) <= 500 { parts[parts.count - 1].append(c) } else { parts.append([c]) }
        }
    }
}
