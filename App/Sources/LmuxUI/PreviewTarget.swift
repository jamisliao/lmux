import Darwin
import Foundation
import UniformTypeIdentifiers

/// An in-memory approval for a specific directory, retained for the life of the preview.
public final class PreviewRoot: Sendable, Equatable {
    fileprivate let descriptor: Int32
    private let originalPath: String
    let directory: URL
    private let device: dev_t
    private let inode: ino_t

    init?(_ url: URL) {
        let original = url.standardizedFileURL
        guard original.isFileURL, !PreviewTarget.hasUnsafeScalar(original.path) else { return nil }
        let fd = Darwin.open(original.resolvingSymlinksInPath().path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        var info = stat()
        guard fstat(fd, &info) == 0, let openedPath = Self.path(of: fd) else {
            Darwin.close(fd)
            return nil
        }
        descriptor = fd
        originalPath = original.path
        directory = URL(fileURLWithPath: openedPath, isDirectory: true)
        device = info.st_dev
        inode = info.st_ino
    }

    deinit { Darwin.close(descriptor) }

    public static func == (lhs: PreviewRoot, rhs: PreviewRoot) -> Bool {
        lhs.device == rhs.device && lhs.inode == rhs.inode && lhs.directory == rhs.directory
    }

    fileprivate var isAtApprovedPath: Bool {
        Self.path(of: descriptor).map(PreviewTarget.canonicalPath) == PreviewTarget.canonicalPath(directory.path)
    }

    fileprivate func relativePath(for file: URL) -> String? {
        Self.relativePath(for: file, under: directory)
            ?? Self.relativePath(for: file, under: URL(fileURLWithPath: originalPath))
    }

    static func relativePath(for file: URL, under directory: URL) -> String? {
        guard file.isFileURL, !PreviewTarget.hasUnsafeScalar(file.path) else { return nil }
        let target = PreviewTarget.canonicalPath(file.standardizedFileURL.path)
        let root = PreviewTarget.canonicalPath(directory.standardizedFileURL.path)
        let prefix = root == "/" ? "/" : root + "/"
        guard target.hasPrefix(prefix), target.count > prefix.count else { return nil }
        return String(target.dropFirst(prefix.count))
    }

    fileprivate static func path(of fd: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let result = buffer.withUnsafeMutableBufferPointer { fcntl(fd, F_GETPATH, $0.baseAddress!) }
        return result == 0 ? buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) } : nil
    }
}

/// 終端機裡 ⌘-click 的連結指向的檔案，是預覽 tab 能顯示的檔案時才有值（beat: open-menu.feature）。
enum PreviewTarget {
    /// 可預覽檔案的三種顯示方式（beat: plain-text-preview.feature）。
    enum Kind: Equatable { case markdown, html, text }

    private static let markdownType = UTType("net.daringfireball.markdown")

    /// 種類：Markdown 與 HTML 沿用 `isMarkdown`／`isHTML`（規則只有一份）；其他副檔名問 macOS，
    /// 屬於純文字（`public.text`）、而且不是 HTML、Markdown、RTF、SVG 的是純文字檔。都不是回傳 nil。
    /// 只看副檔名、不讀檔案：檔案被刪除後，監看仍要知道它是哪一種。
    static func kind(_ url: URL) -> Kind? {
        if isMarkdown(url) { return .markdown }
        if isHTML(url) { return .html }
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty, let type = UTType(filenameExtension: ext), type.conforms(to: .text) else { return nil }
        if type.conforms(to: .html) || type.conforms(to: .rtf) || type.conforms(to: .svg) { return nil }
        if let markdownType, type.conforms(to: markdownType) { return nil }
        return .text
    }

    private static let lineSuffixRE = try? NSRegularExpression(pattern: #":\d+(:\d+)?$"#)

    static func isUnsafeScalar(_ u: Unicode.Scalar) -> Bool {
        u.properties.generalCategory == .control
            || (u.properties.generalCategory == .format && u.value != 0x200D) // 保留 U+200D (ZWJ) 支援複合 emoji 檔名
            || (0x2028...0x2029).contains(u.value)
            || u.value == 0x3164
    }

    static func hasUnsafeScalar(_ s: String) -> Bool {
        s.unicodeScalars.contains(where: isUnsafeScalar)
    }

    static func replacingUnsafeScalars(_ s: String) -> String {
        var scalars = String.UnicodeScalarView()
        for u in s.unicodeScalars where !isUnsafeScalar(u) { scalars.append(u) }
        return String(scalars)
    }

    /// 拿掉 macOS 的 `/private` 前綴（`/var`、`/tmp` 皆為指向 `/private/...` 的 symlink）。
    static func canonicalPath(_ p: String) -> String {
        p.hasPrefix("/private/") ? String(p.dropFirst("/private".count)) : p
    }

    /// 解析 symlink；若目標檔案尚不存在，往上找到最深的存在祖先目錄解開 symlink 後再接回尾端路徑。
    static func resolvingPath(_ url: URL, fileManager: FileManager = .default) -> URL {
        let standardized = url.standardizedFileURL
        if fileManager.fileExists(atPath: standardized.path) {
            return standardized.resolvingSymlinksInPath()
        }
        var missing: [String] = []
        var cur = standardized
        while cur.path != "/", !fileManager.fileExists(atPath: cur.path) {
            missing.append(cur.lastPathComponent)
            let parent = cur.deletingLastPathComponent()
            if parent.path == cur.path { break }
            cur = parent
        }
        var resolved = cur.resolvingSymlinksInPath()
        for component in missing.reversed() {
            resolved.appendPathComponent(component)
        }
        return resolved
    }

    /// 若 `url` 或其任一祖先目錄經過 symlink，回傳 `resolved`；否則維持原本正規化路徑。
    static func resolvingSymlinksAnywhere(_ url: URL, resolved: URL) -> URL {
        let standardized = url.standardizedFileURL
        return canonicalPath(standardized.path) != canonicalPath(resolved.path) ? resolved : standardized
    }

    private static let localHostNames: (full: String, bare: String) = {
        let local = ProcessInfo.processInfo.hostName.lowercased()
        return (local, stripLocalSuffix(local))
    }()

    private static func stripLocalSuffix(_ s: String) -> String {
        s.hasSuffix(".local") ? String(s.dropLast(6)) : s
    }

    /// `file://` 網址的 host 是否指向本機（空值、`localhost`、或本機 hostname，容許 `.local` 差異）。
    static func isLocalFileHost(_ host: String?) -> Bool {
        guard let h = host?.lowercased(), !h.isEmpty, h != "localhost" else { return true }
        let local = localHostNames
        if h == local.full { return true }
        return !local.bare.isEmpty && stripLocalSuffix(h) == local.bare
    }

    private static let nonFileSchemes = ["mailto:", "tel:", "sms:", "facetime:", "data:", "javascript:"]

    /// Ghostty 交來的 `value`（絕對路徑、相對於 shell 目前目錄的路徑、`~/…`、或 `file://` 網址），
    /// 去掉結尾的 `:行號` 或 `:行號:欄號`。指向存在的可預覽檔案才回傳，否則 nil。
    /// `cwd`：這個 tab 的目前目錄，用來補相對路徑。
    static func resolve(_ value: String, cwd: String?, fileManager: FileManager = .default) -> URL? {
        // 看不見的控制／隔離／排版字元（例如 U+202E、U+2028/2029、U+3164）：不預覽，走原本流程（UntrustedURL 會擋）。
        if hasUnsafeScalar(value) {
            return nil
        }
        var path = value
        let lowered = path.lowercased()
        if lowered.hasPrefix("file://") {
            // 只接受本機的 file://（沒有 host、`localhost`、或本機 hostname；拒絕 port）。
            guard let u = URL(string: path), u.isFileURL,
                  u.port == nil, isLocalFileHost(u.host),
                  !hasUnsafeScalar(u.path) else { return nil }
            path = u.path
        } else if path.contains("://") || nonFileSchemes.contains(where: { lowered.hasPrefix($0) }) {
            return nil
        }
        path = stripLineSuffix(path)
        path = (path as NSString).expandingTildeInPath
        if !path.hasPrefix("/") {
            guard let cwd, cwd.hasPrefix("/") else { return nil }
            path = (cwd as NSString).appendingPathComponent(path)
        }
        guard !hasUnsafeScalar(path) else { return nil }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        guard !hasUnsafeScalar(url.path) else { return nil }
        guard let fileKind = kind(url) else { return nil }
        // 只預覽一般檔案，且 symlink 目標的真實副檔名與路徑字元也必須符合規定。
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        let canonical = url.resolvingSymlinksInPath()
        guard !hasUnsafeScalar(canonical.path),
              kind(canonical) == fileKind,
              let values = try? canonical.resourceValues(forKeys: [.isRegularFileKey]),
              values.isRegularFile == true else { return nil }
        return resolvingSymlinksAnywhere(url, resolved: canonical)
    }

    /// `a.md:12` → `a.md`，`a.md:12:5` → `a.md`；其他不變。
    static func stripLineSuffix(_ s: String) -> String {
        guard let re = lineSuffixRE else { return s }
        return re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length),
                                           withTemplate: "")
    }

    /// Markdown（由 `MarkdownHTML` 轉成 HTML），不是 HTML（直接載入）。
    static func isMarkdown(_ url: URL) -> Bool { ["md", "markdown"].contains(url.pathExtension.lowercased()) }

    /// HTML 檔案（由 WebView 直接載入）。
    static func isHTML(_ url: URL) -> Bool { ["html", "htm"].contains(url.pathExtension.lowercased()) }

    /// 純文字檔（`kind` 是 `.text`）：由 `MarkdownHTML.textPage` 原樣顯示。
    static func isText(_ url: URL) -> Bool { kind(url) == .text }

    /// 經 `lmux-preview` scheme 顯示的檔案：Markdown 與純文字檔。HTML 不是（用 `loadFileURL`）。
    static func usesPreviewScheme(_ url: URL) -> Bool {
        switch kind(url) {
        case .markdown, .text: return true
        case .html, nil: return false
        }
    }

    struct ContainedOpenResult {
        let fileHandle: FileHandle
        let resolvedURL: URL
        let fileSize: off_t
    }

    enum ContainedReadResult {
        case ok(data: Data, resolvedURL: URL, truncated: Bool)
        case tooLarge(resolvedURL: URL)
        case missingOrBlocked
    }

    /// Walks the approved directory descriptor and rejects symlinks at every component.
    static func openContainedFile(relativePath: String, inRoot root: PreviewRoot) -> ContainedOpenResult? {
        guard root.isAtApprovedPath,
              !relativePath.isEmpty,
              !relativePath.hasPrefix("/"),
              !relativePath.utf8.contains(0),
              !hasUnsafeScalar(relativePath) else {
            return nil
        }
        let components = relativePath.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard !components.isEmpty,
              !components.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
            return nil
        }

        var dirFD = root.descriptor
        for comp in components.dropLast() {
            let nextFD = Darwin.openat(dirFD, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            if dirFD != root.descriptor { Darwin.close(dirFD) }
            guard nextFD >= 0 else { return nil }
            dirFD = nextFD
        }

        let leaf = components[components.count - 1]
        let leafFD = Darwin.openat(dirFD, leaf, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        if dirFD != root.descriptor { Darwin.close(dirFD) }
        guard leafFD >= 0 else { return nil }

        var st = stat()
        guard fstat(leafFD, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else {
            Darwin.close(leafFD)
            return nil
        }

        let rootPath = PreviewTarget.canonicalPath(root.directory.path)
        let prefix = rootPath == "/" ? "/" : rootPath + "/"
        guard let fdPath = PreviewRoot.path(of: leafFD), PreviewTarget.canonicalPath(fdPath).hasPrefix(prefix) else {
            Darwin.close(leafFD)
            return nil
        }

        return ContainedOpenResult(
            fileHandle: FileHandle(fileDescriptor: leafFD, closeOnDealloc: true),
            resolvedURL: URL(fileURLWithPath: fdPath),
            fileSize: st.st_size
        )
    }

    static func openContainedFile(url: URL, inRoot root: PreviewRoot) -> ContainedOpenResult? {
        guard let relativePath = root.relativePath(for: url) else { return nil }
        return openContainedFile(relativePath: relativePath, inRoot: root)
    }

    /// Reads up to `maxBytes` from a root-contained regular file; when `allowTruncation` is false, fails with `.tooLarge` if larger than `maxBytes`.
    static func readContainedData(
        relativePath: String,
        inRoot root: PreviewRoot,
        maxBytes: Int,
        allowTruncation: Bool = false
    ) -> ContainedReadResult {
        guard let opened = openContainedFile(relativePath: relativePath, inRoot: root) else {
            return .missingOrBlocked
        }
        if !allowTruncation, opened.fileSize > off_t(maxBytes) {
            return .tooLarge(resolvedURL: opened.resolvedURL)
        }
        let readLimit = allowTruncation ? maxBytes : maxBytes + 1
        guard let data = try? opened.fileHandle.read(upToCount: readLimit) else {
            return .missingOrBlocked
        }
        if !allowTruncation, data.count > maxBytes {
            return .tooLarge(resolvedURL: opened.resolvedURL)
        }
        let truncated = allowTruncation && (data.count == maxBytes && opened.fileSize > off_t(maxBytes))
        return .ok(data: data, resolvedURL: opened.resolvedURL, truncated: truncated)
    }
}
