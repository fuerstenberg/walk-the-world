import MapKit
import SwiftUI
import WalkCore

struct StartLocationView: View {
    private struct Hit: Identifiable { let id = UUID(); let name, detail: String; let coordinate: Coordinate }

    @Environment(AppModel.self) private var app
    @State private var query = ""
    @State private var hits: [Hit] = []
    @State private var notice: String?
    @State private var isSearching = false
    @State private var showsHistory = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("Wo geht es los?").font(.largeTitle.bold())
                Spacer()
                if app.currentNode != nil { Button("Zurück zum Lauf", systemImage: "chevron.backward") { app.screen = .walk } }
                Button("Verlauf", systemImage: "map") { showsHistory = true }
                Button("Profil wechseln", systemImage: "person.2") { app.screen = .profiles }
            }
            HStack(spacing: 16) {
                choice("Weiterlaufen", icon: "figure.walk", detail: app.activeProfile?.lastCoordinate == nil
                        ? "Noch kein letzter Ort" : app.activeProfile?.lastPlaceName ?? "Letzter Ort") { go(.resume) }
                    .disabled(app.activeProfile?.lastCoordinate == nil)
                    .keyboardShortcut(.defaultAction)
                choice("Zufall", icon: "dice", detail: "Irgendwo auf der Welt") { go(.random) }
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Ort suchen: Stadt, Straße oder Sehenswürdigkeit", text: $query)
                    .textFieldStyle(.plain).font(.title3).focused($searchFocused).onSubmit(search)
                if isSearching { ProgressView().controlSize(.small) }
                Button("Suchen", action: search).disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
            if let notice { Label(notice, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
            List(hits) { hit in
                Button { go(.place(hit.coordinate, name: hit.name)) } label: {
                    VStack(alignment: .leading) {
                        Text(hit.name).font(.headline)
                        Text(hit.detail).font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
        }
        .frame(maxWidth: 760)
        .padding([.top, .horizontal], 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .disabled(app.isStarting)
        .overlay { if app.isStarting { ProgressView("Lade Straßenansicht …").padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14)) } }
        .safeAreaInset(edge: .bottom) { StatsBar(showsHistory: $showsHistory).padding(16) }
        .sheet(isPresented: $showsHistory) { HistorySheet() }
    }

    private func choice(_ title: String, icon: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title)
                VStack(alignment: .leading) {
                    Text(title).font(.title3.bold())
                    Text(detail).font(.callout).opacity(0.8).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(10).frame(maxWidth: .infinity)
        }
        .controlSize(.large)
    }

    private func go(_ start: StartChoice) {
        notice = nil
        Task {
            switch await app.startWalk(at: start) {
            case .ok, .noKey, .cancelled: break
            case .offline: notice = "Die Straßenansicht ist gerade nicht erreichbar. Bitte die Internetverbindung prüfen."
            case .noCoverage:
                notice = start == .random
                    ? "Kein Ort mit Straßenansicht gefunden. Bitte noch einmal versuchen."
                    : "Hier gibt es keine Straßenansicht."
            }
        }
    }

    private func search() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !isSearching else { return }
        isSearching = true
        notice = nil
        Task {
            defer { isSearching = false }
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = text
            // Weltweit suchen statt rund um den eigenen Standort.
            request.region = MKCoordinateRegion(.world)
            do {
                hits = try await MKLocalSearch(request: request).start().mapItems.map {
                    let c = $0.placemark.coordinate
                    return Hit(name: $0.name ?? text, detail: $0.placemark.title ?? "", coordinate: .init(lat: c.latitude, lng: c.longitude))
                }
                if hits.isEmpty { notice = "Nichts gefunden für „\(text)“." }
            } catch {
                hits = []
                notice = (error as? MKError)?.code == .placemarkNotFound
                    ? "Nichts gefunden für „\(text)“." : "Die Ortssuche ist gerade nicht erreichbar."
            }
        }
    }
}
