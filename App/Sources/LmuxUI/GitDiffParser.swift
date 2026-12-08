import Foundation

public struct GitDiffLine: Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case context
        case added
        case removed
        case hunkHeader
    }

    public var id: Int
    public var kind: Kind
    public var text: String

    public init(id: Int, kind: Kind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public struct GitDiffFile: Equatable, Identifiable, Sendable {
    public var id: String { path }
    public var path: String
    public var status: String
    public var added: Int
    public var deleted: Int
    public var lines: [GitDiffLine]
    public var truncated: Bool
    public var previewURL: URL?
    public var oldMode: String?
    public var newMode: String?

    public init(
        path: String,
        status: String = "M",
        added: Int = 0,
        deleted: Int = 0,
        lines: [GitDiffLine] = [],
        truncated: Bool = false,
        previewURL: URL? = nil,
        oldMode: String? = nil,
        newMode: String? = nil
    ) {
        self.path = path
        self.status = status
        self.added = added
        self.deleted = deleted
        self.lines = lines
        self.truncated = truncated
        self.previewURL = previewURL
        self.oldMode = oldMode
        self.newMode = newMode
    }
}

public struct GitDiffSnapshot: Equatable, Sendable {
    public var cwd: String?
    public var repoRoot: String?
    public var isGitRepo: Bool
    public var branch: String?
    public var totalAdded: Int
    public var totalDeleted: Int
    public var hasDeferredAdditions: Bool
    public var files: [GitDiffFile]
    public var previewCandidates: [URL]
    var previewRoot: PreviewRoot?

    public init(
        cwd: String? = nil,
        repoRoot: String? = nil,
        isGitRepo: Bool = false,
        branch: String? = nil,
        totalAdded: Int = 0,
        totalDeleted: Int = 0,
        hasDeferredAdditions: Bool = false,
        files: [GitDiffFile] = [],
        previewCandidates: [URL] = []
    ) {
        self.cwd = cwd
        self.repoRoot = repoRoot
        self.isGitRepo = isGitRepo
        self.branch = branch
        self.totalAdded = totalAdded
        self.totalDeleted = totalDeleted
        self.hasDeferredAdditions = hasDeferredAdditions
        self.files = files
        self.previewCandidates = previewCandidates
    }
}

enum GitDiffParser {
    static func parseNumstat(_ raw: String) -> [(path: String, added: Int, deleted: Int, isBinary: Bool)] {
        var results: [(path: String, added: Int, deleted: Int, isBinary: Bool)] = []
        if raw.contains("\0") {
            let tokens = raw.split(separator: "\0", omittingEmptySubsequences: false).map(String.init)
            var i = 0
            while i < tokens.count {
                let tok = tokens[i]
                if tok.isEmpty { i += 1; continue }
                let parts = tok.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
                guard parts.count == 3 else { i += 1; continue }
                let addStr = parts[0].trimmingCharacters(in: .whitespaces)
                let delStr = parts[1].trimmingCharacters(in: .whitespaces)
                let isBin = (addStr == "-" && delStr == "-")
                let added = isBin ? 0 : (Int(addStr) ?? 0)
                let deleted = isBin ? 0 : (Int(delStr) ?? 0)
                let pathPart = String(parts[2])
                let rawPath: String
                if pathPart.isEmpty {
                    // `--numstat -z` emits `<added>\t<deleted>\t\0<old>\0<new>\0` for renames/copies.
                    guard i + 2 < tokens.count else { break }
                    rawPath = tokens[i + 2]
                    i += 3
                } else {
                    rawPath = pathPart
                    i += 1
                }
                let path = PreviewTarget.replacingUnsafeScalars(rawPath)
                guard !path.isEmpty else { continue }
                results.append((path: path, added: added, deleted: deleted, isBinary: isBin))
            }
            return results
        }
        for line in raw.components(separatedBy: "\n") {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 3 else { continue }
            let addStr = parts[0].trimmingCharacters(in: .whitespaces)
            let delStr = parts[1].trimmingCharacters(in: .whitespaces)
            let rawPath = resolveNumstatRenamePath(parts[2].trimmingCharacters(in: .whitespaces))
            let path = PreviewTarget.replacingUnsafeScalars(rawPath)
            guard !path.isEmpty else { continue }
            let isBin = (addStr == "-" && delStr == "-")
            let added = isBin ? 0 : (Int(addStr) ?? 0)
            let deleted = isBin ? 0 : (Int(delStr) ?? 0)
            results.append((path: path, added: added, deleted: deleted, isBinary: isBin))
        }
        return results
    }

    private static func resolveNumstatRenamePath(_ raw: String) -> String {
        if let open = raw.range(of: "{"),
           let arrow = raw.range(of: " => ", range: open.upperBound..<raw.endIndex),
           let close = raw.range(of: "}", range: arrow.upperBound..<raw.endIndex) {
            let prefix = String(raw[..<open.lowerBound])
            let newPart = String(raw[arrow.upperBound..<close.lowerBound])
            let suffix = String(raw[close.upperBound...])
            return (prefix + newPart + suffix).replacingOccurrences(of: "//", with: "/")
        }
        if let arrow = raw.range(of: " => ") {
            return String(raw[arrow.upperBound...])
        }
        return raw
    }

    static func parseUnifiedDiff(_ raw: String, maxLines: Int = GitDiffService.maxDiffLinesPerFile) -> [GitDiffFile] {
        var files: [GitDiffFile] = []
        let lines = raw.components(separatedBy: "\n")
        var currentFile: GitDiffFile?
        var lineIndex = 0
        var sawPlusPath = false
        var inHunk = false

        func flushCurrent() {
            if let f = currentFile, !f.path.isEmpty {
                files.append(f)
            }
            currentFile = nil
            sawPlusPath = false
            inHunk = false
        }

        for line in lines {
            if line.hasPrefix("diff --git ") {
                flushCurrent()
                lineIndex = 0
                let fallback = extractGitHeaderPath(from: line)
                currentFile = GitDiffFile(path: fallback, status: "M", added: 0, deleted: 0, lines: [], truncated: false)
                continue
            }

            guard currentFile != nil else { continue }

            if !inHunk {
                if line.hasPrefix("new file mode") {
                    currentFile?.status = "A"
                    continue
                } else if line.hasPrefix("deleted file mode") {
                    currentFile?.status = "D"
                    continue
                } else if line.hasPrefix("old mode ") {
                    currentFile?.oldMode = String(line.dropFirst("old mode ".count)).trimmingCharacters(in: .whitespaces)
                    continue
                } else if line.hasPrefix("new mode ") {
                    currentFile?.newMode = String(line.dropFirst("new mode ".count)).trimmingCharacters(in: .whitespaces)
                    continue
                } else if line.hasPrefix("rename from ") {
                    currentFile?.status = "R"
                    continue
                } else if line.hasPrefix("--- ") || line.hasPrefix("+++ ") {
                    let destination = line.hasPrefix("+++ ")
                    if (destination || !sawPlusPath),
                       let path = patchPath(line.dropFirst(4), prefix: destination ? "b/" : "a/") {
                        currentFile?.path = path
                        if destination { sawPlusPath = true }
                    }
                    continue
                } else if line.hasPrefix("---") || line.hasPrefix("+++") {
                    continue
                }
            }

            let kind: GitDiffLine.Kind?
            if line.hasPrefix("@@") {
                inHunk = true
                kind = .hunkHeader
            } else if line.hasPrefix("+") {
                kind = .added
                currentFile?.added += 1
            } else if line.hasPrefix("-") {
                kind = .removed
                currentFile?.deleted += 1
            } else if line.hasPrefix(" ") {
                kind = .context
            } else {
                kind = nil
            }

            if let kind {
                if (currentFile?.lines.count ?? 0) < maxLines {
                    lineIndex += 1
                    currentFile?.lines.append(GitDiffLine(id: lineIndex, kind: kind, text: line))
                } else {
                    currentFile?.truncated = true
                }
            }
        }
        flushCurrent()
        return files
    }

    /// Extract the `b/<path>` part of a `diff --git a/<p> b/<p>` header, handling spaces in paths.
    static func extractGitHeaderPath(from line: String) -> String {
        guard line.hasPrefix("diff --git ") else { return "" }
        let rest = line.dropFirst("diff --git ".count)
        if rest.hasPrefix("\""), let end = quotedPathEnd(rest) {
            return patchPath(rest[rest.index(after: end)...].drop(while: { $0 == " " }), prefix: "b/") ?? ""
        }
        if let separator = rest.range(of: " \"b/", options: .backwards) {
            return patchPath(rest[rest.index(after: separator.lowerBound)...], prefix: "b/") ?? ""
        }
        if rest.hasPrefix("a/") {
            let afterA = String(rest.dropFirst(2))
            if let range = afterA.range(of: " b/") {
                let aCandidate = String(afterA[..<range.lowerBound])
                let bCandidate = String(afterA[range.upperBound...])
                if aCandidate == bCandidate {
                    return PreviewTarget.replacingUnsafeScalars(bCandidate)
                }
            }
            if let range = afterA.range(of: " b/", options: .backwards) {
                return PreviewTarget.replacingUnsafeScalars(String(afterA[range.upperBound...]))
            }
        }
        let parts = rest.components(separatedBy: " ")
        if parts.count >= 2 {
            let bPart = parts.last ?? ""
            let raw = bPart.hasPrefix("b/") ? String(bPart.dropFirst(2)) : bPart
            return PreviewTarget.replacingUnsafeScalars(raw)
        }
        return ""
    }

    private static func quotedPathEnd(_ path: Substring) -> String.Index? {
        var escaped = false
        for index in path.indices.dropFirst() {
            if escaped { escaped = false }
            else if path[index] == "\\" { escaped = true }
            else if path[index] == "\"" { return index }
        }
        return nil
    }

    private static func patchPath(_ field: Substring, prefix: String) -> String? {
        let decoded: String
        if field.hasPrefix("\"") {
            guard let end = quotedPathEnd(field) else { return nil }
            var input = field[field.index(after: field.startIndex)..<end].utf8.makeIterator()
            var bytes: [UInt8] = []
            while let byte = input.next() {
                guard byte == 92 else { bytes.append(byte); continue }
                guard let escaped = input.next() else { return nil }
                switch escaped {
                case 34, 92: bytes.append(escaped)
                case 97: bytes.append(7) // \a
                case 98: bytes.append(8) // \b
                case 102: bytes.append(12) // \f
                case 110: bytes.append(10) // \n
                case 114: bytes.append(13) // \r
                case 116: bytes.append(9) // \t
                case 118: bytes.append(11) // \v
                case 48...51:
                    guard let second = input.next(), (48...55).contains(second),
                          let third = input.next(), (48...55).contains(third) else { return nil }
                    bytes.append((escaped - 48) * 64 + (second - 48) * 8 + (third - 48))
                default: return nil
                }
            }
            decoded = String(decoding: bytes, as: UTF8.self)
        } else {
            decoded = String(field.prefix { $0 != "\t" })
        }
        guard decoded.hasPrefix(prefix) else { return nil }
        let path = PreviewTarget.replacingUnsafeScalars(String(decoded.dropFirst(prefix.count)))
        return path.isEmpty ? nil : path
    }
}
