import Darwin
import Foundation

/// Securely loads workspace-contained file snippets (`refs`) and single-file git diffs (`gitDiff`).
public enum AskRefLoader {
    public static let maxFileBytes = 512 * 1024
    public static let maxLines = 120
    private static let suffixRE = try? NSRegularExpression(pattern: #":(\d+)(?:-(\d+))?$"#)

    struct FileRefDirectory: Sendable {
        let base: URL
        let root: PreviewRoot
    }

    static func fileRefDirectory(baseDir: String?, repoRoot: String?) -> FileRefDirectory? {
        guard let baseDir, !baseDir.isEmpty else { return nil }
        let base = URL(fileURLWithPath: baseDir).resolvingSymlinksInPath()
        let rootURL: URL
        if let repoRoot, !repoRoot.isEmpty, GitDiffService.isPathContained(base, inDirectory: repoRoot) {
            rootURL = URL(fileURLWithPath: repoRoot)
        } else {
            rootURL = base
        }
        guard let root = PreviewRoot(rootURL) else { return nil }
        return FileRefDirectory(base: base, root: root)
    }

    public static func loadFileRef(
        _ raw: String,
        baseDir: String?,
        repoRoot: String?
    ) -> AskFileRefResult {
        loadFileRef(raw, directory: fileRefDirectory(baseDir: baseDir, repoRoot: repoRoot))
    }

    static func loadFileRef(_ raw: String, directory: FileRefDirectory?) -> AskFileRefResult {
        let trimmedRaw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRaw.isEmpty,
              !PreviewTarget.hasUnsafeScalar(trimmedRaw),
              !trimmedRaw.contains("://") else {
            return AskFileRefResult(id: raw, raw: raw, relativePath: raw, errorMessage: "Invalid file reference")
        }
        guard let directory else {
            return AskFileRefResult(id: raw, raw: raw, relativePath: trimmedRaw, errorMessage: "No workspace directory available")
        }

        let baseURL = directory.base
        let root = directory.root
        let rootPath = root.directory.path

        let (relPath, startLine, endLine) = parsePathAndRange(trimmedRaw, baseDir: rootPath)
        guard isSafeRelativePath(relPath) else {
            return AskFileRefResult(id: raw, raw: raw, relativePath: relPath, errorMessage: "Path outside workspace boundary")
        }

        var readResult = PreviewTarget.readContainedData(relativePath: relPath, inRoot: root, maxBytes: maxFileBytes)
        if case .missingOrBlocked = readResult, rootPath != baseURL.path {
            let cRoot = PreviewTarget.canonicalPath(rootPath)
            let cBase = PreviewTarget.canonicalPath(baseURL.path)
            let prefix = cRoot == "/" ? "/" : cRoot + "/"
            if cBase.hasPrefix(prefix) {
                let sub = String(cBase.dropFirst(prefix.count))
                let baseRelPath = sub.isEmpty ? relPath : "\(sub)/\(relPath)"
                readResult = PreviewTarget.readContainedData(relativePath: baseRelPath, inRoot: root, maxBytes: maxFileBytes)
            }
        }

        let data: Data
        let resolvedURL: URL
        switch readResult {
        case .ok(let d, let resolved, _):
            data = d
            resolvedURL = resolved
        case .tooLarge:
            return AskFileRefResult(id: raw, raw: raw, relativePath: relPath, errorMessage: "File exceeds 512 KB limit")
        case .missingOrBlocked:
            return AskFileRefResult(id: raw, raw: raw, relativePath: relPath, errorMessage: "Cannot open file securely")
        }
        guard !data.contains(0) else {
            return AskFileRefResult(id: raw, raw: raw, relativePath: relPath, errorMessage: "Binary file cannot be displayed")
        }
        guard let text = String(data: data, encoding: .utf8) else {
            return AskFileRefResult(id: raw, raw: raw, relativePath: relPath, errorMessage: "File is not valid UTF-8 text")
        }

        var allLines = text.components(separatedBy: "\n")
        if allLines.last == "", allLines.count > 1 {
            allLines.removeLast()
        }

        let sliceStart = max(1, startLine ?? 1)
        let sliceEnd = min(allLines.count, max(sliceStart, endLine ?? allLines.count))
        let sliced: [String]
        if allLines.isEmpty || sliceStart > allLines.count {
            sliced = []
        } else {
            sliced = Array(allLines[(sliceStart - 1)...(sliceEnd - 1)])
        }
        let capped = Array(sliced.prefix(maxLines))
        let truncated = sliced.count > maxLines

        return AskFileRefResult(
            id: raw,
            raw: raw,
            relativePath: relPath,
            resolvedURL: resolvedURL,
            approvedRoot: root,
            startLine: sliceStart,
            endLine: capped.isEmpty ? sliceStart : sliceStart + capped.count - 1,
            lines: capped,
            truncated: truncated
        )
    }

    public static func loadGitDiff(_ relPath: String, cwd: String?) async -> AskGitDiffRefResult {
        let results = await loadGitDiffs([relPath], cwd: cwd)
        return results.first ?? AskGitDiffRefResult(id: relPath, relativePath: relPath, errorMessage: "Failed to load git diff")
    }

    public static func loadGitDiffs(_ relPaths: [String], cwd: String?) async -> [AskGitDiffRefResult] {
        guard !relPaths.isEmpty else { return [] }

        var results = [AskGitDiffRefResult?](repeating: nil, count: relPaths.count)
        var validIndices: [(index: Int, raw: String, trimmed: String)] = []

        for (idx, raw) in relPaths.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  trimmed == raw,
                  !PreviewTarget.hasUnsafeScalar(trimmed),
                  !trimmed.hasPrefix("-"),
                  isSafeRelativePath(trimmed) else {
                results[idx] = AskGitDiffRefResult(id: raw, relativePath: raw, errorMessage: "Invalid git diff path")
                continue
            }
            validIndices.append((idx, raw, trimmed))
        }

        guard !validIndices.isEmpty else {
            return results.compactMap { $0 }
        }

        guard let cwd, !cwd.isEmpty else {
            for item in validIndices {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "No working directory")
            }
            return results.compactMap { $0 }
        }

        let setup = await GitDiffService.createIsolatedGitContext(in: cwd)
        let ctx: GitDiffService.IsolatedGitContext
        switch setup {
        case .ok(let isolated):
            ctx = isolated
        case .notGitRepo:
            for item in validIndices {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Not inside a Git repository")
            }
            return results.compactMap { $0 }
        case .failedIsolation:
            for item in validIndices {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Failed to isolate Git filters")
            }
            return results.compactMap { $0 }
        }
        defer { ctx.cleanup() }

        let repoRoot = URL(fileURLWithPath: ctx.repoRoot).resolvingSymlinksInPath().path
        let approvedRoot = PreviewRoot(URL(fileURLWithPath: repoRoot))
        let cwdCanon = URL(fileURLWithPath: cwd).resolvingSymlinksInPath().path
        let repoPrefix = repoRoot == "/" ? "/" : repoRoot + "/"
        let cwdSubpath: String
        if cwdCanon == repoRoot {
            cwdSubpath = ""
        } else if cwdCanon.hasPrefix(repoPrefix) {
            cwdSubpath = String(cwdCanon.dropFirst(repoPrefix.count))
        } else {
            for item in validIndices {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Path outside Git repository")
            }
            return results.compactMap { $0 }
        }

        var mappedItems: [(index: Int, raw: String, trimmed: String, repoRel: String)] = []
        var uniqueRepoRels: [String] = []
        var seenRepoRels = Set<String>()
        for item in validIndices {
            let repoRel = cwdSubpath.isEmpty ? item.trimmed : "\(cwdSubpath)/\(item.trimmed)"
            let targetURL = URL(fileURLWithPath: repoRoot).appendingPathComponent(repoRel)
            guard GitDiffService.isPathContained(targetURL, inDirectory: repoRoot) else {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Path outside Git repository")
                continue
            }
            mappedItems.append((item.index, item.raw, item.trimmed, repoRel))
            if seenRepoRels.insert(repoRel).inserted {
                uniqueRepoRels.append(repoRel)
            }
        }

        guard !mappedItems.isEmpty else {
            return results.compactMap { $0 }
        }

        let headCheck = await GitDiffService.runGitHardened(
            ["rev-parse", "--verify", "HEAD"],
            env: ctx.env,
            cwd: repoRoot
        )
        let diffTargetRef = headCheck.status == 0 ? "HEAD" : "--cached"

        var statusByPath: [String: String] = [:]
        var statusFailedPaths = Set<String>()
        let statusChunkSize = 64
        for start in stride(from: 0, to: uniqueRepoRels.count, by: statusChunkSize) {
            let chunk = Array(uniqueRepoRels[start..<min(start + statusChunkSize, uniqueRepoRels.count)])
            let statusRes = await GitDiffService.runGitHardened(
                ["--literal-pathspecs", "status", "--porcelain=v1", "-z", "--untracked-files=all", "--ignore-submodules=all", "--"] + chunk,
                env: ctx.env,
                cwd: repoRoot,
                maxBytes: 1024 * 1024
            )
            guard statusRes.status == 0, !statusRes.truncated else {
                statusFailedPaths.formUnion(chunk)
                continue
            }
            parsePorcelainStatus(statusRes.stdout, into: &statusByPath)
        }

        let trackedRepoRels = uniqueRepoRels.filter { repoRel in
            guard !statusFailedPaths.contains(repoRel), let st = statusByPath[repoRel] else { return false }
            return st != "??"
        }

        let baseDiffFlags = [
            "--literal-pathspecs",
            "diff", "--unified=3", "--no-ext-diff", "--no-textconv",
            "--ignore-submodules=all", "--src-prefix=a/", "--dst-prefix=b/"
        ]
        var parsedDiffByPath: [String: (file: GitDiffFile, truncated: Bool)] = [:]
        var diffFailedPaths = Set<String>()

        let diffChunkSize = 32
        for start in stride(from: 0, to: trackedRepoRels.count, by: diffChunkSize) {
            let chunk = Array(trackedRepoRels[start..<min(start + diffChunkSize, trackedRepoRels.count)])
            let chunkMaxBytes = min(max(chunk.count, 1), diffChunkSize) * 128 * 1024
            let diffRes = await GitDiffService.runGitHardened(
                baseDiffFlags + [diffTargetRef, "--"] + chunk,
                env: ctx.env,
                cwd: repoRoot,
                maxBytes: chunkMaxBytes
            )
            guard diffRes.status == 0 else {
                diffFailedPaths.formUnion(chunk)
                continue
            }
            let parsed = GitDiffParser.parseUnifiedDiff(diffRes.stdout, maxLines: maxLines)
            let lastParsedPath = parsed.last?.path
            for f in parsed {
                let isTrunc = f.truncated || (diffRes.truncated && f.path == lastParsedPath)
                parsedDiffByPath[f.path] = (f, isTrunc)
            }
            if diffRes.truncated && chunk.count > 1 {
                // Retry any omitted or boundary-truncated paths individually so one large file does not starve others.
                let retryPaths = chunk.filter { p in
                    parsedDiffByPath[p] == nil || (p == lastParsedPath && parsedDiffByPath[p]?.truncated == true)
                }
                for single in retryPaths {
                    let singleRes = await GitDiffService.runGitHardened(
                        baseDiffFlags + [diffTargetRef, "--", single],
                        env: ctx.env,
                        cwd: repoRoot
                    )
                    guard singleRes.status == 0 else {
                        diffFailedPaths.insert(single)
                        continue
                    }
                    let singleParsed = GitDiffParser.parseUnifiedDiff(singleRes.stdout, maxLines: maxLines)
                    if let first = singleParsed.first {
                        parsedDiffByPath[first.path] = (first, first.truncated || singleRes.truncated)
                    }
                }
            }
        }

        let repoRootURL = URL(fileURLWithPath: repoRoot)
        for item in mappedItems {
            if statusFailedPaths.contains(item.repoRel) {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Failed to inspect git status for \(item.trimmed)")
                continue
            }
            guard let st = statusByPath[item.repoRel] else {
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "No changes for \(item.trimmed)")
                continue
            }

            if st != "??" {
                if diffFailedPaths.contains(item.repoRel) {
                    results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Failed to inspect git diff for \(item.trimmed)")
                    continue
                }
                if let entry = parsedDiffByPath[item.repoRel] {
                    if !entry.file.lines.isEmpty {
                        results[item.index] = AskGitDiffRefResult(
                            id: item.raw,
                            relativePath: item.trimmed,
                            lines: entry.file.lines,
                            truncated: entry.truncated
                        )
                        continue
                    }
                    if entry.file.oldMode != nil || entry.file.newMode != nil {
                        let modeText = "mode change: \(entry.file.oldMode ?? "?") -> \(entry.file.newMode ?? "?")"
                        results[item.index] = AskGitDiffRefResult(
                            id: item.raw,
                            relativePath: item.trimmed,
                            lines: [GitDiffLine(id: 1, kind: .hunkHeader, text: modeText)],
                            truncated: false
                        )
                        continue
                    }
                }
                if st == "A" || st == "AM" || st == "AA" {
                    let targetURL = repoRootURL.appendingPathComponent(item.repoRel)
                    let (lines, _, truncated) = GitDiffService.readUntrackedLines(at: targetURL, root: approvedRoot)
                    if !lines.isEmpty {
                        results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, lines: lines, truncated: truncated)
                        continue
                    }
                }
                results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Binary or unreadable changed file")
            } else {
                let targetURL = repoRootURL.appendingPathComponent(item.repoRel)
                let (lines, _, truncated) = GitDiffService.readUntrackedLines(at: targetURL, root: approvedRoot)
                if !lines.isEmpty {
                    results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, lines: lines, truncated: truncated)
                } else {
                    results[item.index] = AskGitDiffRefResult(id: item.raw, relativePath: item.trimmed, errorMessage: "Binary or unreadable changed file")
                }
            }
        }

        return results.compactMap { $0 }
    }

    private static func parsePorcelainStatus(_ stdout: String, into statusByPath: inout [String: String]) {
        let entries = stdout.split(separator: "\0", omittingEmptySubsequences: true)
        var i = 0
        while i < entries.count {
            let s = String(entries[i])
            let code = s.count >= 2 ? String(s.prefix(2)) : ""
            let isRenameOrCopy = code.contains("R") || code.contains("C")
            defer { i += isRenameOrCopy ? 2 : 1 }
            guard s.count >= 3 else { continue }
            let cleanPath = PreviewTarget.replacingUnsafeScalars(String(s.dropFirst(3)))
            guard !cleanPath.isEmpty else { continue }
            let rawSt = code.trimmingCharacters(in: .whitespaces)
            statusByPath[cleanPath] = rawSt.isEmpty ? "M" : rawSt
        }
    }

    private static func parsePathAndRange(_ raw: String, baseDir: String) -> (String, Int?, Int?) {
        if isSafeRelativePath(raw) {
            let baseURL = URL(fileURLWithPath: baseDir)
            let exactURL = baseURL.appendingPathComponent(raw)
            if FileManager.default.fileExists(atPath: exactURL.path) {
                return (raw, nil, nil)
            }
        }
        guard let re = suffixRE else { return (raw, nil, nil) }
        let nsRange = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        guard let match = re.firstMatch(in: raw, range: nsRange),
              let fullRange = Range(match.range, in: raw),
              let startRange = Range(match.range(at: 1), in: raw),
              let startVal = Int(raw[startRange]) else {
            return (raw, nil, nil)
        }
        let pathPart = String(raw[..<fullRange.lowerBound])
        let endVal: Int?
        if match.range(at: 2).location != NSNotFound, let r2 = Range(match.range(at: 2), in: raw) {
            endVal = Int(raw[r2])
        } else {
            endVal = startVal
        }
        return (pathPart, startVal, endVal)
    }

    private static func isSafeRelativePath(_ relPath: String) -> Bool {
        guard !relPath.isEmpty,
              !relPath.hasPrefix("/"),
              !relPath.hasPrefix("~") else { return false }
        let components = relPath.split(separator: "/", omittingEmptySubsequences: false)
        return !components.contains { $0 == ".." || $0 == "." || $0.isEmpty }
    }
}
