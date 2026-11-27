import AppKit
import Foundation
import WebKit

/// Renders Mermaid diagram syntax offline into crisp native `NSImage` instances via a single
/// lazily-created offscreen `WKWebView` (never attached to any view hierarchy or Inspector host).
@MainActor
final class AskMermaidRenderer: NSObject, WKNavigationDelegate {
    static let shared = AskMermaidRenderer()

    enum RenderResult {
        case image(NSImage)
        case error(String)
        case unavailable
    }

    private struct CacheKey: Hashable {
        let code: String
        let isDark: Bool
    }

    private var cache: [CacheKey: NSImage] = [:]
    private var cacheOrder: [CacheKey] = []
    private let maxCacheEntries = 32

    private var webView: WKWebView?
    private var isLoaded = false
    private var loadWaiters: [CheckedContinuation<Bool, Never>] = []
    private var isRendering = false
    private var pendingRenderWaiters: [CheckedContinuation<Void, Never>] = []

    private override init() {
        super.init()
    }

    static func bundledMermaidJSURL() -> URL? {
        if let url = Bundle.main.url(forResource: "mermaid.min", withExtension: "js") {
            return url
        }
        if let resDir = Bundle.main.resourceURL {
            let direct = resDir.appendingPathComponent("mermaid.min.js")
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }
        return nil
    }

    func render(code: String, isDark: Bool) async -> RenderResult {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .unavailable }

        let key = CacheKey(code: trimmed, isDark: isDark)
        if let cached = cache[key] {
            return .image(cached)
        }

        guard let jsURL = Self.bundledMermaidJSURL() else {
            return .unavailable
        }

        while isRendering {
            await withCheckedContinuation { cont in
                pendingRenderWaiters.append(cont)
            }
        }
        isRendering = true
        defer {
            isRendering = false
            if !pendingRenderWaiters.isEmpty {
                let next = pendingRenderWaiters.removeFirst()
                next.resume()
            }
        }

        if let cached = cache[key] {
            return .image(cached)
        }

        guard await ensureLoaded(jsURL: jsURL), let wv = webView else {
            return .unavailable
        }

        do {
            let raw = try await wv.callAsyncJavaScript(
                "return await window.__lmuxRenderMermaid(code, dark);",
                arguments: ["code": trimmed, "dark": isDark],
                contentWorld: .page
            )
            guard let dict = raw as? [String: Any] else {
                return .error("Mermaid 渲染回傳格式異常")
            }
            if let err = dict["error"] as? String, !err.isEmpty {
                return .error(err)
            }
            guard let svg = dict["svg"] as? String, !svg.isEmpty else {
                return .error("Mermaid 未產生 SVG")
            }

            let width = max(120, CGFloat((dict["width"] as? Double) ?? 640))
            let height = max(60, CGFloat((dict["height"] as? Double) ?? 320))

            if let pngB64 = dict["pngBase64"] as? String,
               let pngData = Data(base64Encoded: pngB64),
               let img = NSImage(data: pngData) {
                img.size = NSSize(width: width, height: height)
                storeCache(img, for: key)
                return .image(img)
            }

            let targetW = min(max(width + 24, 200), 1800)
            let targetH = min(max(height + 24, 80), 1800)
            wv.frame = NSRect(x: 0, y: 0, width: targetW, height: targetH)
            try? await Task.sleep(nanoseconds: 60_000_000)

            let config = WKSnapshotConfiguration()
            config.rect = NSRect(x: 0, y: 0, width: targetW, height: targetH)
            let snapshot = try await wv.takeSnapshot(configuration: config)
            storeCache(snapshot, for: key)
            return .image(snapshot)
        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func storeCache(_ image: NSImage, for key: CacheKey) {
        if cache[key] == nil {
            cacheOrder.append(key)
            if cacheOrder.count > maxCacheEntries {
                let oldest = cacheOrder.removeFirst()
                cache.removeValue(forKey: oldest)
            }
        }
        cache[key] = image
    }

    private func ensureLoaded(jsURL: URL) async -> Bool {
        if isLoaded, webView != nil { return true }

        if webView == nil {
            guard let jsSource = try? String(contentsOf: jsURL, encoding: .utf8) else {
                return false
            }
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .nonPersistent()
            let userScript = WKUserScript(source: jsSource, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            config.userContentController.addUserScript(userScript)

            let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: 1000, height: 600), configuration: config)
            wv.navigationDelegate = self
            wv.setValue(false, forKey: "drawsBackground")
            webView = wv

            let html = """
            <!doctype html>
            <html>
            <head>
            <meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; font-src data:;">
            <style>
              html, body { margin: 0; padding: 0; background: transparent; overflow: hidden; }
              #host { display: inline-block; padding: 8px; }
            </style>
            </head>
            <body>
            <div id="host"></div>
            <script>
            let seq = 0;
            window.__lmuxRenderMermaid = async function(code, dark) {
              try {
                if (typeof mermaid === 'undefined') {
                  return { error: 'mermaid.js 未載入' };
                }
                mermaid.initialize({
                  startOnLoad: false,
                  securityLevel: 'strict',
                  theme: dark ? 'dark' : 'default',
                  themeVariables: dark ? {
                    background: 'transparent',
                    mainBkg: '#1f2430',
                    nodeBorder: '#5b6b82',
                    lineColor: '#9aa7b8',
                    textColor: '#e6edf3',
                    primaryTextColor: '#e6edf3',
                    secondaryColor: '#252c3b',
                    tertiaryColor: '#1b202b'
                  } : {
                    background: 'transparent'
                  },
                  flowchart: { htmlLabels: false, useMaxWidth: false },
                  sequence: { useMaxWidth: false },
                  fontFamily: '-apple-system, BlinkMacSystemFont, "PingFang TC", "Helvetica Neue", sans-serif'
                });
                const host = document.getElementById('host');
                host.innerHTML = '';
                const id = 'lmux_m_' + (++seq);
                const result = await mermaid.render(id, code);
                host.innerHTML = result.svg;
                const svgEl = host.querySelector('svg');
                let w = 640, h = 320;
                if (svgEl) {
                  const vb = svgEl.viewBox && svgEl.viewBox.baseVal;
                  if (vb && vb.width > 0 && vb.height > 0) {
                    w = vb.width;
                    h = vb.height;
                  } else {
                    const rect = svgEl.getBoundingClientRect();
                    if (rect.width > 0 && rect.height > 0) {
                      w = rect.width;
                      h = rect.height;
                    }
                  }
                  svgEl.setAttribute('width', String(Math.ceil(w)));
                  svgEl.setAttribute('height', String(Math.ceil(h)));
                  if (!svgEl.getAttribute('xmlns')) {
                    svgEl.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
                  }
                }
                const serialized = svgEl ? new XMLSerializer().serializeToString(svgEl) : result.svg;
                let pngBase64 = null;
                if (serialized && !serialized.includes('<foreignObject')) {
                  try {
                    const scale = 2;
                    const cw = Math.min(Math.max(Math.ceil(w), 120), 2400);
                    const ch = Math.min(Math.max(Math.ceil(h), 60), 2400);
                    const dataUrl = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(serialized);
                    const img = await new Promise((resolve, reject) => {
                      const i = new Image();
                      i.onload = () => resolve(i);
                      i.onerror = reject;
                      i.src = dataUrl;
                    });
                    const canvas = document.createElement('canvas');
                    canvas.width = cw * scale;
                    canvas.height = ch * scale;
                    const ctx = canvas.getContext('2d');
                    ctx.scale(scale, scale);
                    ctx.drawImage(img, 0, 0, cw, ch);
                    const pngUrl = canvas.toDataURL('image/png');
                    const prefix = 'data:image/png;base64,';
                    if (pngUrl.startsWith(prefix)) {
                      pngBase64 = pngUrl.slice(prefix.length);
                    }
                  } catch (_) {
                    pngBase64 = null;
                  }
                }
                return { svg: serialized, pngBase64: pngBase64, width: w, height: h };
              } catch (e) {
                return { error: String(e && e.message ? e.message : e) };
              }
            };
            </script>
            </body>
            </html>
            """
            wv.loadHTMLString(html, baseURL: nil)
        }

        return await withCheckedContinuation { cont in
            if isLoaded {
                cont.resume(returning: true)
            } else {
                loadWaiters.append(cont)
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
        let waiters = loadWaiters
        loadWaiters.removeAll()
        for w in waiters { w.resume(returning: true) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let waiters = loadWaiters
        loadWaiters.removeAll()
        for w in waiters { w.resume(returning: false) }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        let url = navigationAction.request.url
        if url == nil || url?.absoluteString == "about:blank" {
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
        }
    }
}
