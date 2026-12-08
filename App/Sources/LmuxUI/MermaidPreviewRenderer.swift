import Foundation
import WebKit

/// An offscreen renderer shared by Markdown preview and native Ask. Only raster data leaves this view.
@MainActor
final class MermaidPreviewRenderer: NSObject, WKNavigationDelegate {
    static let shared = MermaidPreviewRenderer(
        scriptURL: Bundle.main.resourceURL?.appendingPathComponent("Mermaid/mermaid.min.js")
    )
    static let maximumSourceBytes = 32 * 1024

    private struct Key: Hashable {
        let source: String
        let dark: Bool
    }

    private struct ActiveRender {
        let key: Key
        let id: UUID
        let completion: CheckedContinuation<Data?, Never>
    }

    private let scriptURL: URL?
    private var webView: WKWebView?
    private var active: ActiveRender?
    private var timeout: Task<Void, Never>?
    private var idle: Task<Void, Never>?
    private var inFlight: [Key: Task<Data?, Never>] = [:]
    private var lastQueued: Task<Data?, Never>?
    private var cache: [Key: Data] = [:]
    private var cacheOrder: [Key] = []
    private var cacheBytes = 0

    init(scriptURL: URL?) {
        self.scriptURL = scriptURL
    }

    func png(for source: String, dark: Bool) async -> Data? {
        guard !Task.isCancelled else { return nil }
        let source = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty, source.utf8.count <= Self.maximumSourceBytes,
              !source.hasPrefix("---"), !source.contains("%%{")
        else { return nil }
        let key = Key(source: source, dark: dark)
        if let cached = cache[key] { return cached }
        if let pending = inFlight[key] { return await pending.value }
        guard inFlight.count < 16 else { return nil }

        let predecessor = lastQueued
        let work = Task { @MainActor in
            _ = await predecessor?.value
            return await self.render(key)
        }
        lastQueued = work
        inFlight[key] = work
        let result = await work.value
        if let result { store(result, for: key) }
        inFlight[key] = nil
        if inFlight.isEmpty {
            lastQueued = nil
            idle?.cancel()
            idle = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { return }
                self?.webView = nil
            }
        }
        return result
    }

    private func store(_ data: Data, for key: Key) {
        cache[key] = data
        cacheBytes += data.count
        cacheOrder.append(key)
        while cacheBytes > 12 * 1024 * 1024 || cacheOrder.count > 24 {
            cacheBytes -= cache.removeValue(forKey: cacheOrder.removeFirst())?.count ?? 0
        }
    }

    private func render(_ key: Key) async -> Data? {
        idle?.cancel()
        return await withCheckedContinuation { continuation in
            let id = UUID()
            active = ActiveRender(key: key, id: id, completion: continuation)
            timeout = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                self?.finish(id, data: nil, discardView: true)
            }
            if let webView {
                draw(in: webView)
            } else {
                guard let scriptURL, let script = try? String(contentsOf: scriptURL, encoding: .utf8) else {
                    finish(id, data: nil)
                    return
                }
                let configuration = WKWebViewConfiguration()
                configuration.websiteDataStore = .nonPersistent()
                configuration.userContentController.addUserScript(
                    WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true)
                )
                let view = WKWebView(frame: .init(x: 0, y: 0, width: 1200, height: 1200), configuration: configuration)
                view.navigationDelegate = self
                webView = view
                view.loadHTMLString("""
                    <!doctype html><meta charset="utf-8">
                    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'">
                    <body><div id="diagram"></div></body>
                    """, baseURL: nil)
            }
        }
    }

    private func finish(_ id: UUID, data: Data?, discardView: Bool = false) {
        guard let active, active.id == id else { return }
        self.active = nil
        timeout?.cancel()
        timeout = nil
        if discardView { webView = nil }
        active.completion.resume(returning: data)
    }

    private func draw(in webView: WKWebView) {
        guard let active else { return }
        let id = active.id
        webView.callAsyncJavaScript(Self.rasterize, arguments: ["source": active.key.source, "dark": active.key.dark],
                                    in: nil, in: .page) { [weak self] result in
            let data = (try? result.get() as? String).flatMap { Data(base64Encoded: $0) }
            self?.finish(id, data: data.flatMap { $0.count <= 3 * 1024 * 1024 ? $0 : nil })
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === self.webView else { return }
        draw(in: webView)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.targetFrame?.isMainFrame == true && action.request.url?.absoluteString == "about:blank"
                        ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard webView === self.webView else { return }
        if let active { finish(active.id, data: nil, discardView: true) }
        else { self.webView = nil }
    }

    private static let rasterize = """
        const root = document.getElementById('diagram');
        root.replaceChildren();
        mermaid.initialize({
          startOnLoad: false, securityLevel: 'strict', htmlLabels: false,
          maxTextSize: 32000, maxEdges: 240, suppressErrorRendering: true,
          theme: dark ? 'dark' : 'default'
        });
        try {
          const result = await mermaid.render('lmux-diagram', source, root);
          const svg = new DOMParser().parseFromString(result.svg, 'image/svg+xml').documentElement;
          const viewBox = (svg.getAttribute('viewBox') ?? '').trim().split(/[ ,]+/).map(Number);
          const width = viewBox[2], height = viewBox[3];
          if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0) return null;
          const scale = Math.min(2, 1600 / width, 1600 / height);
          if (width * scale < 1 || height * scale < 1) return null;
          svg.setAttribute('width', String(width * scale));
          svg.setAttribute('height', String(height * scale));
          const image = new Image();
          image.src = 'data:image/svg+xml;charset=utf-8,' +
            encodeURIComponent(new XMLSerializer().serializeToString(svg));
          await image.decode();
          const canvas = document.createElement('canvas');
          canvas.width = Math.ceil(width * scale);
          canvas.height = Math.ceil(height * scale);
          canvas.getContext('2d').drawImage(image, 0, 0);
          return canvas.toDataURL('image/png').split(',')[1];
        } finally {
          root.replaceChildren();
        }
        """
}
