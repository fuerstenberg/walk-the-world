import SwiftData
import SwiftUI
import WalkCore

// Startargumente zum Ausprobieren:
//   --simulate   simuliertes Band statt Bluetooth, eigener Datenbestand
//   --no-key     (nur mit --simulate) Straßenansicht ohne Google-Schlüssel laden; Google blendet dann Wasserzeichen ein

@main struct WalkTheWorldApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var app: AppModel
    private let container: ModelContainer

    init() {
        let arguments = CommandLine.arguments
        let simulate = arguments.contains("--simulate")
        do {
            let folder = URL.applicationSupportDirectory.appending(path: "WalkTheWorld", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appending(path: simulate ? "Simulation.store" : "WalkTheWorld.store")
            container = try ModelContainer(for: Profile.self, WalkSession.self, configurations: ModelConfiguration(url: file))
        } catch {
            fatalError("Die Datenbank lässt sich nicht öffnen: \(error)")
        }
        let noKey = simulate && arguments.contains("--no-key")
        let app = AppModel(context: container.mainContext,
                           treadmill: simulate ? SimulatedTreadmill() : BluetoothTreadmill(),
                           streetView: StreetViewBridge(),
                           apiKey: { noKey ? "" : KeychainStore.googleKey() },
                           countryAt: Country.name)
        _app = State(initialValue: app)
        delegate.app = app
        Hotkeys.register(app)
        app.run()
    }

    var body: some Scene {
        Window("Walk the World", id: mainWindowID) {
            RootView().environment(app).modelContainer(container)
                .frame(minWidth: 1080, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 760)
        Settings {
            SettingsView().environment(app).modelContainer(container)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var app: AppModel?
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { app?.save() }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        Group {
            switch app.screen {
            case .profiles: ProfilePickerView()
            case .start: StartLocationView()
            case .walk: WalkScreen()
            }
        }
        .overlay(alignment: .top) {
            if let message = app.message {
                Text(message).padding(.horizontal, 14).padding(.vertical, 8)
                    .foregroundStyle(.white).background(.red, in: Capsule()).padding(.top, 24)
                    .task(id: message) {
                        try? await Task.sleep(for: .seconds(5))
                        if !Task.isCancelled { app.message = nil }
                    }
            }
        }
    }
}
