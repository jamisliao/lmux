import Darwin
import Foundation
import Observation

@MainActor
@Observable
public final class GitDiffService {
    public nonisolated static let maxDiffLinesPerFile = 100
    private nonisolated static let maxUntrackedReadBytes = 64 * 1024
    private nonisolated static let maxSummaryUntrackedFiles = 64

    public private(set) var snapshot = GitDiffSnapshot()
    public private(set) var isLoading = false
    @ObservationIgnored
    public private(set) var snapshotHasHunks = true
    @ObservationIgnored
    private var requestedIncludeHunks = true
    @ObservationIgnored private var requestedCwd: String?
    @ObservationIgnored private var watchedRoot: String?
    @ObservationIgnored private var worktreeWatcher: PreviewWatcher?
    @ObservationIgnored private var worktreeRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var worktreeHunkMode: (() -> Bool)?

    @ObservationIgnored
    private var currentGeneration: UInt64 = 0
    @ObservationIgnored
    private var activeProcess: Process?
    @ObservationIgnored
    private var emptyTreeByRoot: [String: String] = [:]
    @ObservationIgnored
    private let gitPath: String

    public init(gitPath: String = "/usr/bin/git") {
        self.gitPath = gitPath
    }

    public func needsHunksRefresh(for cwd: String?) -> Bool {
        guard let cwd, !cwd.isEmpty else { return false }
        return !snapshotHasHunks || !requestedIncludeHunks || !Self.sameDirectory(snapshot.cwd, cwd)
    }

    static func sameDirectory(_ lhs: String?, _ rhs: String?) -> Bool {
        func normalized(_ value: String) -> String {
            PreviewTarget.canonicalPath(URL(fileURLWithPath: value).standardizedFileURL.path)
        }
        return lhs.map(normalized) == rhs.map(normalized)
    }

    func observeActiveWorktree(includeHunks: @escaping () -> Bool) {
        worktreeHunkMode = includeHunks
    }

    private func stopWorktreeObservation() {
        worktreeRefreshTask?.cancel()
        worktreeRefreshTask = nil
        worktreeWatcher?.stop()
        worktreeWatcher = nil
        watchedRoot = nil
    }

    private func watchWorktree(root: String, cwd: String) {
        guard worktreeHunkMode != nil, !Self.sameDirectory(watchedRoot, root) else { return }
        stopWorktreeObservation()
        watchedRoot = root
        worktreeWatcher = PreviewWatcher(worktree: URL(fileURLWithPath: root)) { [weak self] in
            guard let self, Self.sameDirectory(self.requestedCwd, cwd) else { return }
            self.worktreeRefreshTask?.cancel()
            self.worktreeRefreshTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                // Let a running Git query finish. Re-read once more if the tree changed during it.
                while self?.isLoading == true, !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                guard !Task.isCancelled, let self, Self.sameDirectory(self.requestedCwd, cwd),
                      let includeHunks = self.worktreeHunkMode else { return }
                self.worktreeRefreshTask = nil
                self.refresh(cwd: cwd, immediate: true, includeHunks: includeHunks())
            }
        }
    }

    struct IsolatedGitContext {
        let repoRoot: String
        let gitDir: String
        let commonDir: String
        let tempDir: URL
        let env: [String: String]

        func cleanup() {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    enum IsolatedGitSetupResult {
        case ok(IsolatedGitContext)
        case notGitRepo
        case failedIsolation
    }

    public nonisolated static func isPathContained(_ url: URL, inDirectory dir: String) -> Bool {
        let dirURL = URL(fileURLWithPath: dir).resolvingSymlinksInPath()
        let canonical = url.resolvingSymlinksInPath().path
        let prefix = dirURL.path == "/" ? "/" : dirURL.path + "/"
        return canonical.hasPrefix(prefix) || canonical == dirURL.path
    }

    public func refresh(cwd: String?, immediate: Bool = false, debounceMs: Int = 250, includeHunks: Bool = true) {
        if !Self.sameDirectory(requestedCwd, cwd) {
            stopWorktreeObservation()
            requestedCwd = cwd
            snapshot = GitDiffSnapshot(cwd: cwd)
            snapshotHasHunks = true
        }
        currentGeneration &+= 1
        let gen = currentGeneration

        if let active = activeProcess, active.isRunning {
            active.terminate()
        }
        activeProcess = nil

        var isDir: ObjCBool = false
        guard let cwd, !cwd.isEmpty,
              FileManager.default.fileExists(atPath: cwd, isDirectory: &isDir),
              isDir.boolValue else {
            stopWorktreeObservation()
            snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false)
            requestedIncludeHunks = true
            snapshotHasHunks = true
            isLoading = false
            return
        }

        requestedIncludeHunks = includeHunks
        isLoading = true

        Task { @MainActor [weak self] in
            if !immediate, debounceMs > 0 {
                try? await Task.sleep(nanoseconds: UInt64(debounceMs) * 1_000_000)
            }
            guard let self, self.currentGeneration == gen else { return }

            let setup = await self.createIsolatedGitContext(in: cwd, gen: gen)
            guard self.currentGeneration == gen else {
                if case .ok(let ctx) = setup { ctx.cleanup() }
                return
            }

            let ctx: IsolatedGitContext
            switch setup {
            case .ok(let isolated):
                ctx = isolated
            case .notGitRepo:
                self.stopWorktreeObservation()
                let local = await Task.detached(priority: .utility) {
                    (PreviewRoot(URL(fileURLWithPath: cwd)), Self.scanPreviewCandidates(in: cwd))
                }.value
                guard self.currentGeneration == gen else { return }
                var snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false, previewCandidates: local.1)
                snapshot.previewRoot = local.0
                self.snapshot = snapshot
                self.snapshotHasHunks = true
                self.requestedIncludeHunks = true
                self.isLoading = false
                return
            case .failedIsolation:
                self.snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false)
                self.snapshotHasHunks = true
                self.requestedIncludeHunks = true
                self.isLoading = false
                return
            }
            defer { ctx.cleanup() }
            let previewRoot = PreviewRoot(URL(fileURLWithPath: ctx.repoRoot))
            self.watchWorktree(root: ctx.repoRoot, cwd: cwd)

            let branch = await self.resolveBranch(in: cwd, repoRoot: ctx.repoRoot, env: ctx.env, gen: gen)
            guard self.currentGeneration == gen else { return }

            let statusRes = await self.runGit(
                ["status", "--porcelain=v1", "-z", "--untracked-files=all", "--ignore-submodules=all"],
                env: ctx.env,
                cwd: cwd,
                gen: gen
            )
            guard self.currentGeneration == gen else { return }
            guard statusRes.status == 0 else {
                self.snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false)
                self.snapshotHasHunks = true
                self.requestedIncludeHunks = true
                self.isLoading = false
                return
            }

            let numstatRes: (status: Int32, stdout: String, stdoutData: Data, truncated: Bool)
            let diffRes: (status: Int32, stdout: String, stdoutData: Data, truncated: Bool)
            if Self.hasTrackedStatusEntries(statusRes.stdout) {
                let baseDiffFlags = ["diff", "--unified=3", "--no-ext-diff", "--no-textconv", "--ignore-submodules=all", "--src-prefix=a/", "--dst-prefix=b/"]
                var nRes = await self.runGit(baseDiffFlags + ["--numstat", "-z", "HEAD", "--"], env: ctx.env, cwd: cwd, gen: gen)
                guard self.currentGeneration == gen else { return }
                if nRes.status == 0 {
                    diffRes = includeHunks
                        ? await self.runGit(baseDiffFlags + ["HEAD", "--"], env: ctx.env, cwd: cwd, gen: gen)
                        : (0, "", Data(), false)
                } else {
                    nRes = await self.runGit(baseDiffFlags + ["--numstat", "-z", "--cached", "--"], env: ctx.env, cwd: cwd, gen: gen)
                    guard self.currentGeneration == gen else { return }
                    diffRes = (nRes.status == 0 && includeHunks)
                        ? await self.runGit(baseDiffFlags + ["--cached", "--"], env: ctx.env, cwd: cwd, gen: gen)
                        : (nRes.status == 0 ? 0 : nRes.status, "", Data(), false)
                }
                numstatRes = nRes
                guard self.currentGeneration == gen else { return }
                guard numstatRes.status == 0, diffRes.status == 0 else {
                    self.snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false)
                    self.snapshotHasHunks = true
                    self.requestedIncludeHunks = true
                    self.isLoading = false
                    return
                }
            } else {
                // Clean working tree or untracked-only: skip `git diff --numstat` and `git diff` completely.
                numstatRes = (0, "", Data(), false)
                diffRes = (0, "", Data(), false)
            }

            let repoRoot = ctx.repoRoot
            let built = await Task.detached(priority: .utility) {
                Self.buildSnapshot(
                    cwd: cwd,
                    repoRoot: repoRoot,
                    branch: branch,
                    numstatStdout: numstatRes.stdout,
                    diffStdout: diffRes.stdout,
                    diffTruncated: diffRes.truncated,
                    statusStdout: statusRes.stdout,
                    includeHunks: includeHunks,
                    previewRoot: previewRoot
                )
            }.value
            guard self.currentGeneration == gen else { return }

            self.snapshot = built
            self.snapshotHasHunks = includeHunks
            self.isLoading = false
        }
    }

    private func createIsolatedGitContext(in cwd: String, gen: UInt64) async -> IsolatedGitSetupResult {
        let metaRes = await runGit(
            ["rev-parse", "--path-format=absolute", "--show-toplevel", "--git-dir", "--git-common-dir", "--show-object-format"],
            cwd: cwd,
            gen: gen
        )
        guard currentGeneration == gen else { return .failedIsolation }
        let metaLines = metaRes.stdout
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        guard metaRes.status == 0, metaLines.count == 4 else {
            return .notGitRepo
        }
        let repoRoot = FileManager.default.fileExists(atPath: metaLines[0]) ? metaLines[0] : cwd
        let gitDir = metaLines[1]
        let commonDir = metaLines[2]
        let objectFormat = metaLines[3]

        let emptyTreeHash: String
        if let cached = emptyTreeByRoot[repoRoot] {
            emptyTreeHash = cached
        } else {
            let emptyTreeRes = await runGit(["hash-object", "-t", "tree", "/dev/null"], cwd: cwd, gen: gen)
            guard currentGeneration == gen else { return .failedIsolation }
            let h = emptyTreeRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            guard emptyTreeRes.status == 0, !h.isEmpty else {
                return .failedIsolation
            }
            emptyTreeByRoot[repoRoot] = h
            emptyTreeHash = h
        }

        return await Task.detached(priority: .utility) {
            Self.assembleIsolatedGitContext(
                repoRoot: repoRoot,
                gitDir: gitDir,
                commonDir: commonDir,
                objectFormat: objectFormat,
                emptyTreeHash: emptyTreeHash
            ).map(IsolatedGitSetupResult.ok) ?? .failedIsolation
        }.value
    }

    /// Stateless isolated git metadata builder (`nonisolated static`) usable outside `@MainActor`.
    nonisolated static func createIsolatedGitContext(
        in cwd: String,
        gitPath: String = "/usr/bin/git"
    ) async -> IsolatedGitSetupResult {
        let metaRes = await runGitHardened(
            ["rev-parse", "--path-format=absolute", "--show-toplevel", "--git-dir", "--git-common-dir", "--show-object-format"],
            cwd: cwd,
            gitPath: gitPath
        )
        let metaLines = metaRes.stdout
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        guard metaRes.status == 0, metaLines.count == 4 else {
            return .notGitRepo
        }
        let repoRoot = FileManager.default.fileExists(atPath: metaLines[0]) ? metaLines[0] : cwd
        let gitDir = metaLines[1]
        let commonDir = metaLines[2]
        let objectFormat = metaLines[3]

        let emptyTreeRes = await runGitHardened(["hash-object", "-t", "tree", "/dev/null"], cwd: cwd, gitPath: gitPath)
        let emptyTreeHash = emptyTreeRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard emptyTreeRes.status == 0, !emptyTreeHash.isEmpty else {
            return .failedIsolation
        }

        return await Task.detached(priority: .utility) {
            assembleIsolatedGitContext(
                repoRoot: repoRoot,
                gitDir: gitDir,
                commonDir: commonDir,
                objectFormat: objectFormat,
                emptyTreeHash: emptyTreeHash
            ).map(IsolatedGitSetupResult.ok) ?? .failedIsolation
        }.value
    }

    private nonisolated static func assembleIsolatedGitContext(
        repoRoot: String,
        gitDir: String,
        commonDir: String,
        objectFormat: String,
        emptyTreeHash: String
    ) -> IsolatedGitContext? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard let gitRoot = PreviewRoot(URL(fileURLWithPath: gitDir)),
              let commonRoot = gitDir == commonDir ? gitRoot : PreviewRoot(URL(fileURLWithPath: commonDir)),
              case .ok(let headData, _, _) = PreviewTarget.readContainedData(relativePath: "HEAD", inRoot: gitRoot, maxBytes: 4096) else {
            return nil
        }

        let tempDir = fm.temporaryDirectory.appendingPathComponent("lmux-git-\(UUID().uuidString)")
        do {
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } catch {
            return nil
        }

        let cleanUpOnFailure = {
            try? fm.removeItem(at: tempDir)
        }

        let hasReftable = fm.fileExists(atPath: (commonDir as NSString).appendingPathComponent("reftable"), isDirectory: &isDir) && isDir.boolValue
        let isSha256 = objectFormat == "sha256"
        let formatVersion = (isSha256 || hasReftable) ? 1 : 0
        var coreConfig = GitCoreConfig()
        if case .ok(let configData, _, _) = PreviewTarget.readContainedData(relativePath: "config", inRoot: commonRoot, maxBytes: 512 * 1024) {
            coreConfig = parseGitCoreConfig(from: configData)
        }
        if coreConfig.worktreeConfig == true,
           case .ok(let wtConfigData, _, _) = PreviewTarget.readContainedData(relativePath: "config.worktree", inRoot: gitRoot, maxBytes: 512 * 1024) {
            let wtCore = parseGitCoreConfig(from: wtConfigData)
            if let fmVal = wtCore.filemode { coreConfig.filemode = fmVal }
            if let icVal = wtCore.ignorecase { coreConfig.ignorecase = icVal }
        }
        var coreLines = [
            "[core]",
            "\trepositoryformatversion = \(formatVersion)",
            "\tbare = false",
            "\tprecomposeunicode = true",
        ]
        if let filemode = coreConfig.filemode {
            coreLines.append("\tfilemode = \(filemode ? "true" : "false")")
        }
        if let ignorecase = coreConfig.ignorecase {
            coreLines.append("\tignorecase = \(ignorecase ? "true" : "false")")
        }
        var configText = coreLines.joined(separator: "\n")
        if isSha256 || hasReftable {
            configText += "\n[extensions]\n"
            if isSha256 { configText += "\tobjectformat = sha256\n" }
            if hasReftable { configText += "\trefstorage = reftable\n" }
        } else {
            configText += "\n"
        }

        do {
            try Data(configText.utf8).write(to: tempDir.appendingPathComponent("config"), options: .atomic)
            try headData.write(to: tempDir.appendingPathComponent("HEAD"), options: .atomic)
        } catch {
            cleanUpOnFailure()
            return nil
        }

        var linkNames = ["refs", "packed-refs", "shallow"]
        if hasReftable { linkNames.append("reftable") }
        for name in linkNames {
            let srcPath = (commonDir as NSString).appendingPathComponent(name)
            if fm.fileExists(atPath: srcPath) {
                try? fm.createSymbolicLink(
                    at: tempDir.appendingPathComponent(name),
                    withDestinationURL: URL(fileURLWithPath: srcPath)
                )
            }
        }

        if case .ok(let excludeData, _, _) = PreviewTarget.readContainedData(relativePath: "info/exclude", inRoot: commonRoot, maxBytes: 512 * 1024) {
            let infoDir = tempDir.appendingPathComponent("info")
            try? fm.createDirectory(at: infoDir, withIntermediateDirectories: true)
            try? excludeData.write(to: infoDir.appendingPathComponent("exclude"), options: .atomic)
        }

        let env: [String: String] = [
            "GIT_DIR": tempDir.path,
            "GIT_WORK_TREE": repoRoot,
            "GIT_OBJECT_DIRECTORY": (commonDir as NSString).appendingPathComponent("objects"),
            "GIT_INDEX_FILE": (gitDir as NSString).appendingPathComponent("index"),
            "GIT_ATTR_SOURCE": emptyTreeHash,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
        ]

        return IsolatedGitContext(
            repoRoot: repoRoot,
            gitDir: gitDir,
            commonDir: commonDir,
            tempDir: tempDir,
            env: env
        )
    }

    private nonisolated static func hasTrackedStatusEntries(_ statusStdout: String) -> Bool {
        let entries = statusStdout.split(separator: "\0", omittingEmptySubsequences: true)
        var i = 0
        while i < entries.count {
            let s = entries[i]
            let code = s.prefix(2)
            let isRenameOrCopy = code.contains("R") || code.contains("C")
            i += isRenameOrCopy ? 2 : 1
            if code != "??" && code != "!!" { return true }
        }
        return false
    }

    private func resolveBranch(in cwd: String, repoRoot: String, env: [String: String], gen: UInt64) async -> String? {
        if let local = GitBranch.readStatus(cwd: repoRoot) ?? GitBranch.readStatus(cwd: cwd) {
            if !local.isDetached { return PreviewTarget.replacingUnsafeScalars(local.name) }
            let headRes = await runGit(["rev-parse", "--short", "HEAD"], env: env, cwd: cwd, gen: gen)
            let hStr = PreviewTarget.replacingUnsafeScalars(headRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
            return hStr.isEmpty ? "(detached: \(PreviewTarget.replacingUnsafeScalars(local.name)))" : "(detached: \(hStr))"
        }
        let bRes = await runGit(["branch", "--show-current"], env: env, cwd: cwd, gen: gen)
        let bStr = PreviewTarget.replacingUnsafeScalars(bRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
        if !bStr.isEmpty { return bStr }
        let headRes = await runGit(["rev-parse", "--short", "HEAD"], env: env, cwd: cwd, gen: gen)
        let hStr = PreviewTarget.replacingUnsafeScalars(headRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
        return hStr.isEmpty ? nil : "(detached: \(hStr))"
    }

    private nonisolated static func buildSnapshot(
        cwd: String,
        repoRoot: String,
        branch: String?,
        numstatStdout: String,
        diffStdout: String,
        diffTruncated: Bool = false,
        statusStdout: String,
        includeHunks: Bool,
        previewRoot: PreviewRoot?
    ) -> GitDiffSnapshot {
        let entries = statusStdout.split(separator: "\0", omittingEmptySubsequences: true)
        var statusOrder: [(path: String, status: String)] = []
        var statusByPath: [String: String] = [:]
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
            let st = rawSt.isEmpty ? "M" : rawSt
            if statusByPath[cleanPath] == nil {
                statusByPath[cleanPath] = st
                statusOrder.append((path: cleanPath, status: st))
            }
        }

        let numstatList = GitDiffParser.parseNumstat(numstatStdout)
        let parsedFiles = GitDiffParser.parseUnifiedDiff(diffStdout, maxLines: maxDiffLinesPerFile)
        var filesByPath = Dictionary(parsedFiles.map { ($0.path, $0) }, uniquingKeysWith: { _, latest in latest })
        if diffTruncated, let lastPath = parsedFiles.last?.path, var lastFile = filesByPath[lastPath] {
            lastFile.truncated = true
            filesByPath[lastPath] = lastFile
        }

        for (path, st) in statusByPath {
            if var f = filesByPath[path], f.status == "M" && st != "M" {
                f.status = st
                filesByPath[path] = f
            }
        }

        for item in numstatList {
            if var f = filesByPath[item.path] {
                f.added = item.added
                f.deleted = item.deleted
                filesByPath[item.path] = f
            } else {
                // Omitted from unified diff (e.g. exceeded maxBytes cap) or binary: mark truncated for non-binary diffs.
                let st = statusByPath[item.path] ?? "M"
                filesByPath[item.path] = GitDiffFile(
                    path: item.path,
                    status: st,
                    added: item.added,
                    deleted: item.deleted,
                    lines: [],
                    truncated: !item.isBinary
                )
            }
        }

        var hasDeferredAdditions = false
        var summaryUntrackedCount = 0
        for entry in statusOrder where filesByPath[entry.path] == nil {
            let st = entry.status
            let isUntrackedOrAdded = st == "??" || st == "A" || st.hasPrefix("A")
            if isUntrackedOrAdded {
                if includeHunks {
                    // Git paths in diff/status are relative to the repository top-level, not necessarily cwd.
                    let fullURL = URL(fileURLWithPath: repoRoot).appendingPathComponent(entry.path)
                    let result = readUntrackedFile(at: fullURL, root: previewRoot, includeLines: true)
                    filesByPath[entry.path] = GitDiffFile(
                        path: entry.path,
                        status: st,
                        added: result.totalCount,
                        deleted: 0,
                        lines: result.lines,
                        truncated: result.truncated
                    )
                } else if summaryUntrackedCount < maxSummaryUntrackedFiles {
                    summaryUntrackedCount += 1
                    let fullURL = URL(fileURLWithPath: repoRoot).appendingPathComponent(entry.path)
                    let result = readUntrackedFile(at: fullURL, root: previewRoot, includeLines: false)
                    if result.countDeferred { hasDeferredAdditions = true }
                    filesByPath[entry.path] = GitDiffFile(
                        path: entry.path,
                        status: st,
                        added: result.totalCount,
                        deleted: 0,
                        lines: [],
                        truncated: true
                    )
                } else {
                    hasDeferredAdditions = true
                    filesByPath[entry.path] = GitDiffFile(
                        path: entry.path,
                        status: st,
                        added: 0,
                        deleted: 0,
                        lines: [],
                        truncated: true
                    )
                }
            } else {
                // Tracked file absent from both unified diff and numstat: preserve status without faking full-file additions.
                filesByPath[entry.path] = GitDiffFile(
                    path: entry.path,
                    status: st,
                    added: 0,
                    deleted: 0,
                    lines: [],
                    truncated: true
                )
            }
        }

        let files = Array(filesByPath.values)
            .sorted { $0.path < $1.path }
            .map { file in
                var f = file
                f.previewURL = PreviewTarget.resolve(f.path, cwd: repoRoot).flatMap { Self.isPathContained($0, inDirectory: repoRoot) ? $0 : nil }
                return f
            }
        let totalAdded = files.reduce(0) { $0 + $1.added }
        let totalDeleted = files.reduce(0) { $0 + $1.deleted }
        let previewCandidates = scanPreviewCandidates(in: cwd)

        var snapshot = GitDiffSnapshot(
            cwd: cwd,
            repoRoot: repoRoot,
            isGitRepo: true,
            branch: branch,
            totalAdded: totalAdded,
            totalDeleted: totalDeleted,
            hasDeferredAdditions: hasDeferredAdditions,
            files: files,
            previewCandidates: previewCandidates
        )
        snapshot.previewRoot = previewRoot
        return snapshot
    }

    private struct GitCoreConfig {
        var filemode: Bool?
        var ignorecase: Bool?
        var worktreeConfig: Bool?
    }

    /// Parses only validated boolean settings (`core.filemode`, `core.ignorecase`, `extensions.worktreeConfig`)
    /// from a repository config without allowing arbitrary git config execution.
    private nonisolated static func parseGitCoreConfig(from data: Data) -> GitCoreConfig {
        guard let raw = String(data: data, encoding: .utf8) else { return GitCoreConfig() }
        var out = GitCoreConfig()
        var section = ""
        for rawLine in raw.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let line = stripGitConfigComment(String(rawLine)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("["), let close = line.firstIndex(of: "]") {
                let header = line[line.index(after: line.startIndex)..<close].trimmingCharacters(in: .whitespacesAndNewlines)
                if let space = header.firstIndex(where: \.isWhitespace) {
                    // Subsections (e.g. `[core "sub"]`) do not set top-level `core.*`.
                    section = ""
                    _ = space
                } else {
                    section = header.lowercased()
                }
                continue
            }
            guard section == "core" || section == "extensions" else { continue }
            let key: String
            let val: Bool?
            if let eq = line.firstIndex(of: "=") {
                key = line[..<eq].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                var v = line[line.index(after: eq)...].trimmingCharacters(in: .whitespacesAndNewlines)
                if v.count >= 2, v.hasPrefix("\""), v.hasSuffix("\"") {
                    v = String(v.dropFirst().dropLast())
                }
                val = parseGitBoolean(v)
            } else {
                key = line.lowercased()
                val = true
            }
            guard let val else { continue }
            if section == "core" {
                if key == "filemode" { out.filemode = val }
                else if key == "ignorecase" { out.ignorecase = val }
            } else if section == "extensions", key == "worktreeconfig" {
                out.worktreeConfig = val
            }
        }
        return out
    }

    private nonisolated static func stripGitConfigComment(_ line: String) -> String {
        var inQuotes = false
        var escaped = false
        var out = ""
        for ch in line {
            if escaped {
                out.append(ch)
                escaped = false
                continue
            }
            if ch == "\\" && inQuotes {
                out.append(ch)
                escaped = true
                continue
            }
            if ch == "\"" {
                inQuotes.toggle()
                out.append(ch)
                continue
            }
            if !inQuotes && (ch == "#" || ch == ";") {
                break
            }
            out.append(ch)
        }
        return out
    }

    private nonisolated static func parseGitBoolean(_ value: String) -> Bool? {
        switch value.lowercased() {
        case "true", "yes", "on", "1": return true
        case "false", "no", "off", "0": return false
        default: return nil
        }
    }

    nonisolated static func readUntrackedLines(at url: URL, cwd: String) -> ([GitDiffLine], Int, Bool) {
        readUntrackedLines(at: url, root: PreviewRoot(URL(fileURLWithPath: cwd)))
    }

    nonisolated static func readUntrackedLines(at url: URL, root: PreviewRoot?) -> ([GitDiffLine], Int, Bool) {
        let result = readUntrackedFile(at: url, root: root, includeLines: true)
        return (result.lines, result.totalCount, result.truncated)
    }

    private nonisolated static func readUntrackedFile(
        at url: URL,
        root: PreviewRoot?,
        includeLines: Bool
    ) -> (lines: [GitDiffLine], totalCount: Int, truncated: Bool, countDeferred: Bool) {
        // Walk from a held root directory descriptor and reject symlinks (O_NOFOLLOW) at every component.
        guard let root, let opened = PreviewTarget.openContainedFile(url: url, inRoot: root) else {
            return ([], 0, false, false)
        }
        let fh = opened.fileHandle
        guard let data = try? fh.read(upToCount: maxUntrackedReadBytes),
              !data.contains(0),
              let content = String(data: data, encoding: .utf8),
              !content.isEmpty else {
            return ([], 0, false, false)
        }
        let hitByteCap = data.count == maxUntrackedReadBytes
        if !includeLines {
            var lineCount = data.reduce(0) { $0 + ($1 == UInt8(ascii: "\n") ? 1 : 0) }
            if data.last != UInt8(ascii: "\n") { lineCount += 1 }
            return ([], lineCount, true, hitByteCap)
        }
        var contentLines = content.components(separatedBy: "\n")
        if contentLines.last == "", contentLines.count > 1 {
            contentLines.removeLast()
        }
        let capped = contentLines.prefix(maxDiffLinesPerFile).enumerated().map {
            GitDiffLine(id: $0 + 1, kind: .added, text: "+" + $1)
        }
        return (capped, contentLines.count, contentLines.count > maxDiffLinesPerFile || hitByteCap, hitByteCap)
    }

    private nonisolated static func scanPreviewCandidates(in cwd: String) -> [URL] {
        let fm = FileManager.default
        let cwdURL = URL(fileURLWithPath: cwd).resolvingSymlinksInPath()
        let prefix = cwdURL.path == "/" ? "/" : cwdURL.path + "/"
        guard let items = try? fm.contentsOfDirectory(atPath: cwd) else { return [] }

        var resolvedList: [URL] = []
        for item in items {
            let cleanItem = PreviewTarget.replacingUnsafeScalars(item)
            guard !cleanItem.isEmpty, !cleanItem.hasPrefix(".") else { continue }
            guard let resolved = PreviewTarget.resolve(cleanItem, cwd: cwd, fileManager: fm) else { continue }
            let canonicalTarget = resolved.resolvingSymlinksInPath()
            guard canonicalTarget.path.hasPrefix(prefix) else { continue }
            resolvedList.append(resolved)
        }

        resolvedList.sort { a, b in
            let aName = a.lastPathComponent.lowercased()
            let bName = b.lastPathComponent.lowercased()
            let aIsReadme = aName.hasPrefix("readme")
            let bIsReadme = bName.hasPrefix("readme")
            if aIsReadme != bIsReadme { return aIsReadme }
            return aName < bName
        }
        var seen: Set<URL> = []
        return Array(resolvedList.filter { seen.insert($0).inserted }.prefix(5))
    }

    private func runGit(
        _ args: [String],
        env: [String: String] = [:],
        cwd: String,
        gen: UInt64,
        maxBytes: Int = 256 * 1024,
        timeout: TimeInterval = 3.0
    ) async -> (status: Int32, stdout: String, stdoutData: Data, truncated: Bool) {
        await Self.runGitHardened(
            args,
            env: env,
            cwd: cwd,
            gitPath: gitPath,
            maxBytes: maxBytes,
            timeout: timeout,
            onProcessLaunch: { [weak self] p in
                DispatchQueue.main.async {
                    guard let self else {
                        if p.isRunning { p.terminate() }
                        return
                    }
                    if self.currentGeneration == gen {
                        self.activeProcess = p
                    } else if p.isRunning {
                        p.terminate()
                    }
                }
                return true
            },
            onProcessExit: { [weak self] p in
                DispatchQueue.main.async {
                    if self?.activeProcess === p {
                        self?.activeProcess = nil
                    }
                }
            }
        )
    }

    nonisolated static func runGitHardened(
        _ args: [String],
        env: [String: String] = [:],
        cwd: String,
        gitPath: String = "/usr/bin/git",
        maxBytes: Int = 256 * 1024,
        timeout: TimeInterval = 3.0,
        onProcessLaunch: (@Sendable (Process) -> Bool)? = nil,
        onProcessExit: (@Sendable (Process) -> Void)? = nil
    ) async -> (status: Int32, stdout: String, stdoutData: Data, truncated: Bool) {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: gitPath)
                // Neutralize untrusted .git/config hooks, pagers, attributes, path quoting, submodules, ssh/credentials, and remote protocols.
                p.arguments = [
                    "-C", cwd,
                    "--no-pager",
                    "-c", "core.fsmonitor=false",
                    "-c", "core.quotePath=false",
                    "-c", "core.attributesfile=/dev/null",
                    "-c", "core.hooksPath=/dev/null",
                    "-c", "core.sshCommand=/usr/bin/false",
                    "-c", "credential.helper=",
                    "-c", "color.ui=false",
                    "-c", "color.diff=false",
                    "-c", "diff.relative=false",
                    "-c", "diff.ignoreSubmodules=all",
                    "-c", "diff.submodule=short",
                    "-c", "status.submoduleSummary=false",
                    "-c", "protocol.allow=never",
                    "-c", "protocol.file.allow=never",
                ] + args
                p.currentDirectoryURL = URL(fileURLWithPath: cwd)
                var procEnv = ProcessInfo.processInfo.environment
                for key in [
                    "GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE",
                    "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR",
                    "GIT_CONFIG", "GIT_CONFIG_PARAMETERS", "GIT_CONFIG_COUNT",
                    "GIT_CONFIG_SYSTEM", "GIT_CONFIG_GLOBAL", "GIT_CONFIG_NOSYSTEM",
                    "GIT_ATTR_SOURCE", "GIT_EXEC_PATH", "GIT_TEMPLATE_DIR",
                    "GIT_SSH", "GIT_SSH_COMMAND", "GIT_ASKPASS", "SSH_ASKPASS",
                    "GIT_LITERAL_PATHSPECS", "GIT_NOGLOB_PATHSPECS", "GIT_ICASE_PATHSPECS",
                ] {
                    procEnv.removeValue(forKey: key)
                }
                procEnv["GIT_CONFIG_NOSYSTEM"] = "1"
                procEnv["GIT_CONFIG_GLOBAL"] = "/dev/null"
                for (key, value) in env {
                    procEnv[key] = value
                }
                procEnv["GIT_OPTIONAL_LOCKS"] = "0"
                procEnv["GIT_NO_LAZY_FETCH"] = "1"
                procEnv["GIT_ALLOW_PROTOCOL"] = ""
                p.environment = procEnv

                let outPipe = Pipe()
                p.standardOutput = outPipe
                p.standardError = FileHandle.nullDevice

                let timer = DispatchSource.makeTimerSource(queue: .global())
                timer.setEventHandler {
                    if p.isRunning { p.terminate() }
                }

                do {
                    try p.run()
                    timer.schedule(deadline: .now() + timeout)
                    timer.resume()
                } catch {
                    timer.cancel()
                    try? outPipe.fileHandleForReading.close()
                    try? outPipe.fileHandleForWriting.close()
                    continuation.resume(returning: (-1, "", Data(), false))
                    return
                }

                // Register only after p.run() succeeds so Process.terminate() is never called on an unlaunched task.
                if let onProcessLaunch, !onProcessLaunch(p), p.isRunning {
                    p.terminate()
                }

                // Close parent copy of write end so reading hits EOF cleanly when git exits.
                try? outPipe.fileHandleForWriting.close()

                var outData = Data()
                var truncated = false
                let reader = outPipe.fileHandleForReading
                while true {
                    let chunk = (try? reader.read(upToCount: 64 * 1024)) ?? Data()
                    if chunk.isEmpty { break }
                    if outData.count < maxBytes {
                        let take = min(chunk.count, maxBytes - outData.count)
                        outData.append(chunk.prefix(take))
                        if chunk.count > take { truncated = true }
                    } else {
                        truncated = true
                    }
                }
                try? reader.close()
                p.waitUntilExit()
                timer.cancel()

                onProcessExit?(p)

                let str = String(decoding: outData, as: UTF8.self)
                continuation.resume(returning: (p.terminationStatus, str, outData, truncated))
            }
        }
    }

    public nonisolated static func parseNumstat(_ raw: String) -> [(path: String, added: Int, deleted: Int, isBinary: Bool)] {
        GitDiffParser.parseNumstat(raw)
    }

    public nonisolated static func parseUnifiedDiff(_ raw: String, maxLines: Int = maxDiffLinesPerFile) -> [GitDiffFile] {
        GitDiffParser.parseUnifiedDiff(raw, maxLines: maxLines)
    }
}
