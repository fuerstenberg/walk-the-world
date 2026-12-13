import AppKit
import SwiftUI
import WalkCore

let mainWindowID = "main"

struct WalkScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openSettings) private var openSettings
    @State private var showsHistory = false
    @State private var keyMonitor: Any?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(red: 0.08, green: 0.09, blue: 0.11).ignoresSafeArea()
            if let bridge = app.streetView as? StreetViewBridge {
                StreetViewView(webView: bridge.webView).ignoresSafeArea()
                    .opacity(app.streetViewProblem == nil ? 1 : 0)
            }
            if let problem = app.streetViewProblem { hint(problem) }
            VStack(spacing: 14) {
                if !app.turns.isEmpty, app.streetViewProblem == nil { arrows }
                StatsBar(showsHistory: $showsHistory)
            }
            // Unten Platz lassen, damit Googles Logo und Copyright sichtbar bleiben.
            .padding(.horizontal, 16).padding(.bottom, 30)
        }
        .sheet(isPresented: $showsHistory) { HistorySheet() }
        .onAppear(perform: watchArrowKeys)
        .onDisappear { if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }; keyMonitor = nil }
    }

    private func hint(_ text: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "map").font(.system(size: 44))
            Text(text).font(.title3).multilineTextAlignment(.center)
            Text("Dein Lauf wird trotzdem gezählt.").opacity(0.8)
            HStack {
                Button("Einstellungen öffnen") { openSettings() }
                Button("Noch einmal versuchen") { Task { await app.reloadStreetView() } }
            }
            .controlSize(.large)
        }
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
        .frame(maxWidth: 460, maxHeight: .infinity)
    }

    private var arrows: some View {
        HStack(spacing: 16) {
            ForEach(Turn.allCases.filter(app.turns.contains), id: \.self) { t in
                let chosen = (app.walker.pendingTurn ?? .straight) == t
                Button { app.turn(t) } label: {
                    Image(systemName: t == .left ? "arrow.turn.up.left" : t == .right ? "arrow.turn.up.right" : "arrow.up")
                        .font(.system(size: 22, weight: .bold)).frame(width: 52, height: 52)
                        .foregroundStyle(chosen ? .black : .white)
                        .background(chosen ? .white : .black.opacity(0.6), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t == .left ? "Links abbiegen" : t == .right ? "Rechts abbiegen" : "Geradeaus")
            }
        }
    }

    /// Einfache Pfeiltasten gelten nur, solange dieses Fenster vorn ist.
    private func watchArrowKeys() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                  event.window?.identifier?.rawValue.hasPrefix(mainWindowID) == true,
                  event.window?.attachedSheet == nil else { return event }
            switch event.keyCode {
            case 123: app.turn(.left)
            case 124: app.turn(.right)
            case 126: app.turn(.straight)
            default: return event
            }
            return nil
        }
    }
}
