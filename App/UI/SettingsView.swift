import KeyboardShortcuts
import SwiftData
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            StreetSettings().tabItem { Label("Straßenansicht", systemImage: "road.lanes") }
            GoogleSettings().tabItem { Label("Google", systemImage: "key") }
            PadSettings().tabItem { Label("Pad", systemImage: "figure.walk") }
            HotkeySettings().tabItem { Label("Tastenkürzel", systemImage: "keyboard") }
            ProfileSettings().tabItem { Label("Profile", systemImage: "person.2") }
        }
        .frame(width: 540, height: 400)
    }
}

private struct StreetSettings: View {
    @Environment(AppModel.self) private var app
    private var factor: String { app.streetFactor.formatted(.number.locale(Locale(identifier: "de_DE"))) }

    var body: some View {
        @Bindable var app = app
        Form {
            Section {
                LabeledContent("Geschwindigkeit", value: "\(factor)-fach")
                Slider(value: $app.streetFactor, in: AppModel.streetFactors, step: 0.5) {
                    Text("Geschwindigkeit der Straßenansicht")
                } minimumValueLabel: { Text("1×") } maximumValueLabel: { Text("5×") }
                .labelsHidden()
                .accessibilityValue("\(factor)-fach")
            } footer: {
                Text("1 m auf dem Pad sind \(factor) m in der Straßenansicht. Distanz, Schritte und Energie zählen weiter deine echte Strecke.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct GoogleSettings: View {
    @Environment(AppModel.self) private var app
    @State private var key = ""
    @State private var saved = ""

    var body: some View {
        Form {
            Section {
                TextField("API-Schlüssel", text: $key, prompt: Text("Noch kein Schlüssel")).onSubmit(store)
                Button("Sichern", action: store)
                    .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines) == saved)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Der Schlüssel liegt unverschlüsselt in den Einstellungen dieser App. Setze im Google-Konto ein Tageslimit, damit keine unerwarteten Kosten entstehen; die Schritte stehen in der README.")
                    Link("Google Cloud Console öffnen", destination: URL(string: "https://console.cloud.google.com/google/maps-apis/credentials")!)
                }
                .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    private func load() {
        saved = GoogleKey.load() ?? ""
        key = saved
    }

    private func store() {
        GoogleKey.save(key)
        load()
        Task { await app.reloadStreetView() }
    }
}

private struct PadSettings: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Form {
            Section {
                if case .connected(let name) = app.status {
                    LabeledContent("Verbunden mit", value: name)
                } else {
                    LabeledContent("Zustand", value: app.status.label)
                }
                if app.status == .unauthorized {
                    Link("Bluetooth-Freigabe öffnen", destination: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")!)
                }
                if let pad = app.treadmill as? BluetoothTreadmill {
                    Button("Pad vergessen und neu suchen") { pad.forget() }
                }
            } footer: {
                Text("Das Pad erlaubt nur eine Verbindung. Beende Walking Mate und die Hersteller-App, falls es nicht gefunden wird.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct HotkeySettings: View {
    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Links abbiegen", name: .turnLeft)
                KeyboardShortcuts.Recorder("Geradeaus", name: .goStraight)
                KeyboardShortcuts.Recorder("Rechts abbiegen", name: .turnRight)
                KeyboardShortcuts.Recorder("Band starten / stoppen", name: .toggleBelt)
                KeyboardShortcuts.Recorder("Schneller", name: .speedUp)
                KeyboardShortcuts.Recorder("Langsamer", name: .speedDown)
            } footer: {
                Text("Gelten auch, wenn du gerade in einer anderen App arbeitest.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct ProfileSettings: View {
    @Environment(AppModel.self) private var app
    @Query(sort: \Profile.createdAt) private var profiles: [Profile]
    @State private var editing: Profile?
    @State private var deleting: Profile?

    var body: some View {
        Form {
            if profiles.isEmpty { Text("Noch keine Profile angelegt.").foregroundStyle(.secondary) }
            ForEach(profiles) { p in
                HStack {
                    ProfileDot(profile: p)
                    Text(p.name)
                    Spacer()
                    Button("Bearbeiten") { editing = p }
                    Button("Löschen", role: .destructive) { deleting = p }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editing) { ProfileForm(profile: $0) }
        .confirmationDialog("Profil „\(deleting?.name ?? "")“ löschen?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { p in
            Button("Löschen", role: .destructive) { app.delete(p) }
        } message: { p in
            Text("Alle \(p.sessions.count) Läufe dieses Profils gehen dabei verloren. Das lässt sich nicht rückgängig machen.")
        }
    }
}
