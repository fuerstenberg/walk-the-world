import SwiftUI
import WalkCore
import WebKit

enum StreetViewError: Error { case network }

struct Arrival: Decodable, Sendable {
    var node: PanoNode
    var heading: Double
}

@MainActor protocol StreetViewing: AnyObject {
    var onAuthFailure: (() -> Void)? { get set }
    var onCrash: (() -> Void)? { get set }
    func start(apiKey: String) async throws
    /// Nächstes Straßenbild; `nil`, wenn es dort keine Straßenansicht gibt.
    func jump(to: Coordinate, heading: Double?) async throws -> Arrival?
    func step(to link: PanoLink) async throws -> PanoNode
}

/// Verbindet die App mit der Straßenansicht in streetview.html.
@MainActor final class StreetViewBridge: NSObject, StreetViewing, WKNavigationDelegate, WKScriptMessageHandler {
    let webView: WKWebView
    var onAuthFailure: (() -> Void)?
    var onCrash: (() -> Void)?
    private var startedKey: String?
    private var isRejected = false
    private var pageLoad: CheckedContinuation<Void, Error>?

    /// Feste Herkunft, damit sich der Google-Schlüssel auf diese Adresse einschränken lässt.
    static let origin = URL(string: "https://walk-the-world.localhost/")!

    override init() {
        let config = WKWebViewConfiguration()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        config.userContentController.add(self, name: "authFailure")
        webView.navigationDelegate = self
        webView.underPageBackgroundColor = .black
    }

    func start(apiKey: String) async throws {
        guard startedKey != apiKey else { return }
        guard let url = Bundle.main.url(forResource: "streetview", withExtension: "html"),
              let html = try? String(contentsOf: url, encoding: .utf8) else { throw StreetViewError.network }
        startedKey = nil
        isRejected = false
        pageLoad?.resume(throwing: StreetViewError.network)
        try await withCheckedThrowingContinuation {
            pageLoad = $0
            webView.loadHTMLString(html, baseURL: Self.origin)
        }
        _ = try await call("await start(key)", ["key": apiKey])
        if !isRejected { startedKey = apiKey }
    }

    func jump(to c: Coordinate, heading: Double?) async throws -> Arrival? {
        let args: [String: Any] = ["lat": c.lat, "lng": c.lng, "heading": heading ?? NSNull()]
        guard let json = try await call("return await jump(lat, lng, heading)", args) else { return nil }
        return try JSONDecoder().decode(Arrival.self, from: Data(json.utf8))
    }

    func step(to link: PanoLink) async throws -> PanoNode {
        guard let json = try await call("return await step(pano, heading)", ["pano": link.panoID, "heading": link.heading])
        else { throw StreetViewError.network }
        return try JSONDecoder().decode(PanoNode.self, from: Data(json.utf8))
    }

    private func call(_ js: String, _ arguments: [String: Any]) async throws -> String? {
        do {
            return try await webView.callAsyncJavaScript(js, arguments: arguments, contentWorld: .page) as? String
        } catch {
            NSLog("Straßenansicht: %@", "\((error as NSError).userInfo["WKJavaScriptExceptionMessage"] ?? error)")
            throw StreetViewError.network
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pageLoad?.resume()
        pageLoad = nil
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        pageLoad?.resume(throwing: error)
        pageLoad = nil
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        pageLoad?.resume(throwing: error)
        pageLoad = nil
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        startedKey = nil
        pageLoad?.resume(throwing: StreetViewError.network)
        pageLoad = nil
        onCrash?()
    }

    /// Links auf Google (Logo, Nutzungsbedingungen) im normalen Browser öffnen.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard action.navigationType == .linkActivated, let url = action.request.url else { return .allow }
        NSWorkspace.shared.open(url)
        return .cancel
    }

    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        startedKey = nil
        isRejected = true
        onAuthFailure?()
    }
}

struct StreetViewView: NSViewRepresentable {
    let webView: WKWebView
    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ view: WKWebView, context: Context) {}
}
