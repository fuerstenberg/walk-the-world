import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        ZStack {
            streetView
            switch app.screen {
            case .profiles: ProfilePickerView().background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
            case .start: StartLocationView().background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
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

    /// Liegt immer unter den anderen Bildschirmen: Nimmt man die Web-Ansicht aus dem Fenster und wechselt
    /// Google währenddessen das Bild, bleibt sie danach schwarz.
    @ViewBuilder private var streetView: some View {
        Color(red: 0.08, green: 0.09, blue: 0.11).ignoresSafeArea()
        if let bridge = app.streetView as? StreetViewBridge {
            StreetViewView(webView: bridge.webView).ignoresSafeArea()
                .opacity(app.streetViewProblem == nil ? 1 : 0)
                .allowsHitTesting(app.screen == .walk)
                .accessibilityHidden(app.screen != .walk)
        }
    }
}
