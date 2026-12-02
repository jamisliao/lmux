import Darwin
import Foundation
import UniformTypeIdentifiers
import WebKit

/// 提供 `lmux-preview:///<絕對路徑>` 給預覽 tab（beat: preview-tab.feature、plain-text-preview.feature）：
/// Markdown 檔與純文字檔回傳 `MarkdownHTML` 轉好的頁面，圖片原樣回傳（Markdown 頁面用相對路徑引用的圖片）。
///
/// 安全：這個 scheme 給得出任何路徑的檔案，所以
/// - 只回應「主頁面也是 lmux-preview」的請求。HTML 頁面（file://）用 iframe、script、img、fetch
///   要這個 scheme 時一律拒絕，否則它能讀任意本機檔案再送上網路（2026-11-13 實測過 iframe 可以）。
/// - Markdown 與純文字檔以外只給圖片，而且不給 SVG（SVG 可以帶 script）。純文字檔只當整頁回應，不當子資源。
/// - 只讀一般檔案、最多 `maxBytes`：`/dev/zero` 或指向它的 symlink 不會讓主執行緒卡住。
/// - 這個 scheme 的頁面不執行 JavaScript（`PreviewView` 關掉，頁面也帶 CSP）。
final class PreviewSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "lmux-preview"
    static let htmlScheme = "lmux-preview-html"
    /// 一個請求最多讀多少位元組（圖片與 HTML）；Markdown 與純文字檔另外收緊（`maxMarkdownBytes`），避免主執行緒轉換大檔卡頓。
    static let maxBytes = 20 * 1024 * 1024
    static let maxMarkdownBytes = 2 * 1024 * 1024
    var approvedRoot: PreviewRoot?
    private var htmlRoots: [URL: URL] = [:]
    private var diagramDocument: URL?
    private var diagrams: [UUID: String] = [:]
    private var diagramTasks: [ObjectIdentifier: Task<Void, Never>] = [:]
    var mermaidRenderer: MermaidPreviewRenderer?
    private static let diagramQuery = "lmux-mermaid"

    /// 檔案對應的 `lmux-preview:///<路徑>`。
    static func url(for file: URL, html: Bool = false) -> URL {
        var c = URLComponents()
        c.scheme = html ? htmlScheme : scheme
        c.host = ""
        c.path = file.path
        return c.url ?? file
    }

    /// `lmux-preview:` 網址代表的檔案；其他網址回傳 nil。
    static func file(for url: URL) -> URL? {
        guard let scheme = url.scheme?.lowercased(), scheme == Self.scheme || scheme == htmlScheme,
              (url.host ?? "").isEmpty,
              url.path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: url.path)
    }

    func htmlDirectory(for document: URL?) -> URL? {
        guard let document, document.scheme == Self.htmlScheme,
              let file = Self.file(for: document) else { return nil }
        return htmlRoots[file.standardizedFileURL]
    }

    func registerHTML(_ file: URL, directory: URL) {
        htmlRoots[file.standardizedFileURL] = directory
    }

    /// Markdown 頁面可以載入的其他檔案：圖片，SVG 除外。
    static func isServableImage(_ file: URL) -> Bool {
        guard let type = UTType(filenameExtension: file.pathExtension) else { return false }
        return type.conforms(to: .image) && !type.conforms(to: .svg)
    }

    enum FileCheck { case ok(URL), missing, tooLarge }

    /// 檢查 `file` 的真實目標是否為一般檔案且不超過 `limit`；區分不存在（含資料夾、裝置檔）與超過大小限制。
    static func inspectRegularFile(_ file: URL, maxBytes limit: Int = maxBytes, approvedRoot: PreviewRoot? = nil) -> FileCheck {
        if let approvedRoot {
            guard let opened = PreviewTarget.openContainedFile(url: file, inRoot: approvedRoot) else {
                return .missing
            }
            return opened.fileSize <= off_t(limit) ? .ok(opened.resolvedURL) : .tooLarge
        }
        let real = PreviewTarget.resolvingPath(file)
        guard let values = try? real.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true, let size = values.fileSize else { return .missing }
        return size <= limit ? .ok(real) : .tooLarge
    }

    enum FileReadResult { case ok(Data), missing, unreadable, tooLarge }

    /// 一般檔案、而且不超過 `limit` 才讀；區分不存在（含資料夾、裝置檔、symlink）與超過大小限制。
    static func readRegularFileResult(_ file: URL, maxBytes limit: Int = maxBytes, approvedRoot: PreviewRoot? = nil) -> FileReadResult {
        guard limit >= 0, limit < Int.max else { return .tooLarge }
        let handle: FileHandle
        let size: off_t
        if let approvedRoot {
            guard let opened = PreviewTarget.openContainedFile(url: file, inRoot: approvedRoot) else {
                return .missing
            }
            handle = opened.fileHandle
            size = opened.fileSize
        } else {
            let real = PreviewTarget.resolvingPath(file)
            guard !PreviewTarget.hasUnsafeScalar(real.path) else { return .missing }
            let fd = Darwin.open(real.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { return errno == EACCES || errno == EPERM ? .unreadable : .missing }
            handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return .missing }
            size = info.st_size
        }
        guard size <= off_t(limit) else { return .tooLarge }
        do {
            let data = try handle.read(upToCount: limit + 1) ?? Data()
            return data.count <= limit ? .ok(data) : .tooLarge
        } catch {
            return .unreadable
        }
    }

    /// 一般檔案、而且不超過 `maxBytes` 才讀；資料夾、裝置檔（`/dev/zero`）、指向它們的 symlink 都回傳 nil。
    static func readRegularFile(_ file: URL, approvedRoot: PreviewRoot? = nil) -> Data? {
        if case .ok(let data) = readRegularFileResult(file, approvedRoot: approvedRoot) { return data }
        return nil
    }

    /// 這個 scheme 對 `file` 的回應：內容與 MIME type；不給的檔案回傳 nil。
    /// `mainDocument`：這個請求是整頁（主框架）本身。純文字檔只當整頁回應；Markdown 頁面用 `<img>` 之類
    /// 引用純文字檔時拒絕，和加入純文字預覽前一樣（beat: plain-text-preview）。
    static func response(
        for file: URL, mainDocument: Bool = false, approvedRoot: PreviewRoot? = nil,
        mermaidImage: ((String) -> URL?)? = nil
    ) -> (data: Data, mime: String)? {
        guard !PreviewTarget.hasUnsafeScalar(file.path) else { return nil }
        let real: URL
        if let approvedRoot {
            guard let opened = PreviewTarget.openContainedFile(url: file, inRoot: approvedRoot) else { return nil }
            real = opened.resolvedURL
        } else {
            real = PreviewTarget.resolvingPath(file)
        }
        guard !PreviewTarget.hasUnsafeScalar(real.path) else { return nil }
        if let fileKind = PreviewTarget.kind(file), fileKind != .html {
            guard PreviewTarget.kind(real) == fileKind else { return nil }
            if fileKind == .text && !mainDocument { return nil }
            switch readRegularFileResult(approvedRoot != nil ? file : real, maxBytes: maxMarkdownBytes, approvedRoot: approvedRoot) {
            case .ok(let data):
                let text = String(decoding: data, as: UTF8.self)
                let page: String
                switch fileKind {
                case .markdown:
                    page = MarkdownHTML.page(text, title: file.lastPathComponent, mermaidImage: mermaidImage)
                case .text:
                    page = MarkdownHTML.textPage(text, title: file.lastPathComponent)
                case .html:
                    return nil
                }
                return (Data(page.utf8), "text/html")
            case .tooLarge:
                return (Data(MarkdownHTML.tooLargePage(path: file.path, maxMB: maxMarkdownBytes / (1024 * 1024)).utf8), "text/html")
            case .missing:
                return (Data(MarkdownHTML.missingPage(path: file.path).utf8), "text/html")
            case .unreadable:
                return (Data(MarkdownHTML.unreadablePage(path: file.path).utf8), "text/html")
            }
        }
        guard isServableImage(file), isServableImage(real),
              let data = readRegularFile(approvedRoot != nil ? file : real, approvedRoot: approvedRoot) else { return nil }
        let mime = UTType(filenameExtension: real.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        return (data, mime)
    }

    // ponytail: 在主執行緒轉換；504 KB 的 Markdown 約 0.19 秒（2026-11-13 實測，-O build）。
    // 真的卡到再改成背景執行緒，並且不回應已經 stop 的 task。
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let file = Self.file(for: url) else {
            task.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        let document = task.request.mainDocumentURL
        let response: (data: Data, mime: String)?
        if url.scheme == Self.scheme, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let entry = parts.queryItems?.first(where: { $0.name == Self.diagramQuery }) {
            var main = parts
            main.query = nil
            guard document == diagramDocument, main.url == diagramDocument,
                  let id = entry.value.flatMap(UUID.init(uuidString:)), let source = diagrams[id] else {
                task.didFailWithError(URLError(.noPermissionsToReadFile))
                return
            }
            drawDiagram(source, in: webView, task: task, url: url)
            return
        }
        if url.scheme == Self.htmlScheme {
            // WebKit never receives a file URL or a pathname-based read grant for approved HTML.
            response = htmlResource(file, document: document)
        } else if document?.scheme?.lowercased() == Self.scheme {
            if document == url {
                diagramDocument = url
                diagrams.removeAll(keepingCapacity: true)
                response = Self.response(for: file, mainDocument: true, approvedRoot: approvedRoot) { source in
                    self.diagramURL(for: source, document: url)
                }
            } else {
                response = Self.response(for: file, approvedRoot: approvedRoot)
            }
        } else {
            response = nil
        }
        guard let (data, mime) = response else {
            task.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        let charset = url.scheme == Self.scheme && mime.hasPrefix("text/") ? "utf-8" : nil
        task.didReceive(URLResponse(url: url, mimeType: mime, expectedContentLength: data.count, textEncodingName: charset))
        task.didReceive(data)
        task.didFinish()
    }

    private func htmlResource(_ file: URL, document: URL?) -> (Data, String)? {
        guard let approvedRoot, let directory = htmlDirectory(for: document),
              PreviewRoot.relativePath(for: file, under: directory) != nil,
              let type = UTType(filenameExtension: file.pathExtension),
              let mime = type.preferredMIMEType else { return nil }
        if PreviewTarget.isHTML(file) {
            guard htmlRoots[file.standardizedFileURL] == directory else { return nil }
        } else {
            guard type.conforms(to: .image) || type.conforms(to: .audiovisualContent) || type.conforms(to: .font)
                    || ["css", "js", "mjs"].contains(file.pathExtension.lowercased()) else { return nil }
        }
        guard
              case .ok(let data) = Self.readRegularFileResult(file, approvedRoot: approvedRoot) else { return nil }
        return (data, mime)
    }

    private func diagramURL(for source: String, document: URL) -> URL? {
        guard diagrams.count < 24, source.utf8.count <= 32 * 1024,
              var parts = URLComponents(url: document, resolvingAgainstBaseURL: false) else { return nil }
        let id = UUID()
        diagrams[id] = source
        parts.queryItems = [URLQueryItem(name: Self.diagramQuery, value: id.uuidString)]
        return parts.url
    }

    private func drawDiagram(_ source: String, in webView: WKWebView, task: WKURLSchemeTask, url: URL) {
        let key = ObjectIdentifier(task as AnyObject)
        let dark = webView.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        diagramTasks[key] = Task { @MainActor [weak self] in
            guard let self else { return }
            let renderer = mermaidRenderer ?? MermaidPreviewRenderer.shared
            let data = await renderer.png(for: source, dark: dark)
            guard !Task.isCancelled else { return }
            self.diagramTasks[key] = nil
            guard let data else {
                task.didFailWithError(URLError(.cannotDecodeContentData))
                return
            }
            task.didReceive(URLResponse(url: url, mimeType: "image/png", expectedContentLength: data.count,
                                        textEncodingName: nil))
            task.didReceive(data)
            task.didFinish()
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        diagramTasks.removeValue(forKey: ObjectIdentifier(task as AnyObject))?.cancel()
    }
}
