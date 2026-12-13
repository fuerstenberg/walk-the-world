import AppKit
import SwiftData
import SwiftUI
import Testing

@MainActor struct RootViewTests {
    /// Wechselt Google das Bild, während die Web-Ansicht aus dem Fenster genommen ist, bleibt die Straßenansicht danach schwarz.
    @Test func streetViewStaysInWindowOnEveryScreen() throws {
        let context = try makeContext()
        let bridge = StreetViewBridge()
        let app = AppModel(context: context, treadmill: FakeBelt(), streetView: bridge, apiKey: { nil }, defaults: MemoryDefaults())
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 760), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RootView().environment(app).modelContainer(context.container))

        for screen in [Screen.walk, .start, .profiles, .walk] {
            app.screen = screen
            RunLoop.main.run(until: .now + 0.2)
            window.layoutIfNeeded()
            #expect(bridge.webView.window === window, "\(screen)")
            #expect(bridge.webView.frame.width >= 1000, "\(screen)")
        }
    }
}
