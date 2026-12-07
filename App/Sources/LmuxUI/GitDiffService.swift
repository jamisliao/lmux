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
    @ObservationIgnored private var watchedGitDir: String?
    @ObservationIgnored private var worktreeWatchers: [PreviewWatcher] = []
    @ObservationIgnored private var worktreeRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var worktreeHunkMode: (() -> Bool)?

    @ObservationIgnored
    private var currentGeneration: UInt64 = 0
    @ObservationIgnored
    private var activeProcess: Process?
    @ObservationIgnored private(set) var processLaunchCount = 0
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

    nonisolated static func sameDirectory(_ lhs: String?, _ rhs: String?) -> Bool {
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
        for watcher in worktreeWatchers { watcher.stop() }
        worktreeWatchers.removeAll()
        watchedRoot = nil
        watchedGitDir = nil
    }

    private func watchWorktree(root: String, cwd: String, gitDir: String? = nil) {
        guard worktreeHunkMode != nil,
              !Self.sameDirectory(watchedRoot, root) || !Self.sameDirectory(watchedGitDir, gitDir) else { return }
        stopWorktreeObservation()
        watchedRoot = root
        watchedGitDir = gitDir
        let onChange: @MainActor () -> Void = { [weak self] in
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
                if gitDir == nil {
                    let generation = self.currentGeneration
                    let local = await Task.detached(priority: .utility) {
                        // A new checkout needs Git discovery. Ordinary preview changes only need a rescan.
                        Self.closestCheckoutRoot(in: cwd) == nil ? Self.localPreviewSnapshot(in: cwd) : nil
                    }.value
                    guard !Task.isCancelled else { return }
                    self.worktreeRefreshTask = nil
                    guard self.currentGeneration == generation else { return }
                    if let local {
                        if self.snapshot != local { self.snapshot = local }
                        return
                    }
                }
                self.worktreeRefreshTask = nil
                self.refresh(cwd: cwd, immediate: true, includeHunks: includeHunks())
            }
        }
        guard let gitDir else {
            worktreeWatchers.append(PreviewWatcher(candidateDirectory: URL(fileURLWithPath: root), onChange: onChange))
            return
        }
        worktreeWatchers.append(PreviewWatcher(worktree: URL(fileURLWithPath: root), onChange: onChange))
        if !Self.sameDirectory(gitDir, (root as NSString).appendingPathComponent(".git")) {
            let metadata = URL(fileURLWithPath: gitDir, isDirectory: true)
            for name in ["HEAD", "index"] {
                worktreeWatchers.append(PreviewWatcher(file: metadata.appendingPathComponent(name), onChange: onChange))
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
                self.watchWorktree(root: cwd, cwd: cwd)
                let local = await Task.detached(priority: .utility) {
                    Self.localPreviewSnapshot(in: cwd)
                }.value
                guard self.currentGeneration == gen else { return }
                self.snapshot = local
                self.snapshotHasHunks = true
                self.requestedIncludeHunks = true
                self.isLoading = false
                return
            case .failedIsolation:
                self.stopWorktreeObservation()
                self.snapshot = GitDiffSnapshot(cwd: cwd, isGitRepo: false)
                self.snapshotHasHunks = true
                self.requestedIncludeHunks = true
                self.isLoading = false
                return
            }
            defer { ctx.cleanup() }
            let previewRoot = PreviewRoot(URL(fileURLWithPath: ctx.repoRoot))
            self.watchWorktree(root: ctx.repoRoot, cwd: cwd, gitDir: ctx.gitDir)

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
                    let headCheck = await self.runGit(["rev-parse", "--verify", "--quiet", "HEAD"], env: ctx.env, cwd: cwd, gen: gen)
                    guard self.currentGeneration == gen else { return }
                    let fallbackTarget = (headCheck.status != 0 ? ctx.env["GIT_ATTR_SOURCE"] : nil) ?? "--cached"
                    nRes = await self.runGit(baseDiffFlags + ["--numstat", "-z", fallbackTarget, "--"], env: ctx.env, cwd: cwd, gen: gen)
                    guard self.currentGeneration == gen else { return }
                    diffRes = (nRes.status == 0 && includeHunks)
                        ? await self.runGit(baseDiffFlags + [fallbackTarget, "--"], env: ctx.env, cwd: cwd, gen: gen)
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

    private typealias ConfigQuery =
        @Sendable ([String], String, Int) async -> (status: Int32, stdout: String, stdoutData: Data, truncated: Bool)

    /// The closest checkout marker sets the file boundary independently of Git configuration.
    nonisolated static func validatedCheckoutRoot(reported: String, cwd: String) -> String? {
        guard reported.hasPrefix("/"), !PreviewTarget.hasUnsafeScalar(reported) else { return nil }
        let reportedPath = URL(fileURLWithPath: reported).resolvingSymlinksInPath().standardizedFileURL.path
        guard let root = closestCheckoutRoot(in: cwd), sameDirectory(root, reportedPath) else { return nil }
        return root
    }

    private nonisolated static func closestCheckoutRoot(in cwd: String) -> String? {
        var directory = URL(fileURLWithPath: cwd).resolvingSymlinksInPath().standardizedFileURL
        while true {
            let marker = directory.appendingPathComponent(".git")
            if FileManager.default.fileExists(atPath: marker.path) {
                return directory.path
            }
            let parent = directory.deletingLastPathComponent()
            guard parent.path != directory.path, !parent.path.isEmpty else { return nil }
            directory = parent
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
            .map(String.init)
        guard metaRes.status == 0, metaLines.count == 4 else {
            return .notGitRepo
        }
        guard let repoRoot = Self.validatedCheckoutRoot(reported: metaLines[0], cwd: cwd) else {
            return .failedIsolation
        }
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
            await Self.assembleIsolatedGitContext(
                repoRoot: repoRoot,
                gitDir: gitDir,
                commonDir: commonDir,
                objectFormat: objectFormat,
                emptyTreeHash: emptyTreeHash,
                queryConfig: { args, directory, maxBytes in
                    await self.runGit(args, cwd: directory, gen: gen, maxBytes: maxBytes)
                }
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
            .map(String.init)
        guard metaRes.status == 0, metaLines.count == 4 else {
            return .notGitRepo
        }
        guard let repoRoot = validatedCheckoutRoot(reported: metaLines[0], cwd: cwd) else {
            return .failedIsolation
        }
        let gitDir = metaLines[1]
        let commonDir = metaLines[2]
        let objectFormat = metaLines[3]

        let emptyTreeRes = await runGitHardened(["hash-object", "-t", "tree", "/dev/null"], cwd: cwd, gitPath: gitPath)
        let emptyTreeHash = emptyTreeRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard emptyTreeRes.status == 0, !emptyTreeHash.isEmpty else {
            return .failedIsolation
        }

        return await Task.detached(priority: .utility) {
            await assembleIsolatedGitContext(
                repoRoot: repoRoot,
                gitDir: gitDir,
                commonDir: commonDir,
                objectFormat: objectFormat,
                emptyTreeHash: emptyTreeHash,
                queryConfig: { args, directory, maxBytes in
                    await runGitHardened(args, cwd: directory, gitPath: gitPath, maxBytes: maxBytes)
                }
            ).map(IsolatedGitSetupResult.ok) ?? .failedIsolation
        }.value
    }

    private nonisolated static func assembleIsolatedGitContext(
        repoRoot: String,
        gitDir: String,
        commonDir: String,
        objectFormat: String,
        emptyTreeHash: String,
        queryConfig: ConfigQuery
    ) async -> IsolatedGitContext? {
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
            guard let parsed = await parseGitCoreConfig(from: configData, in: tempDir, query: queryConfig) else {
                cleanUpOnFailure()
                return nil
            }
            coreConfig = parsed
        }
        if coreConfig.worktreeConfig == true,
           case .ok(let wtConfigData, _, _) = PreviewTarget.readContainedData(relativePath: "config.worktree", inRoot: gitRoot, maxBytes: 512 * 1024) {
            guard let wtCore = await parseGitCoreConfig(from: wtConfigData, in: tempDir, query: queryConfig) else {
                cleanUpOnFailure()
                return nil
            }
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

    /// Use Git's own config syntax on a bounded, contained snapshot. The query
    /// disables includes, and only validated booleans reach the isolated config.
    private nonisolated static func parseGitCoreConfig(
        from data: Data,
        in directory: URL,
        query: ConfigQuery
    ) async -> GitCoreConfig? {
        let input = directory.appendingPathComponent("config-source")
        defer { try? FileManager.default.removeItem(at: input) }
        do {
            try data.write(to: input, options: .atomic)
        } catch {
            return nil
        }

        let result = await query(
            ["config", "--file", input.path, "--no-includes", "--null", "--get-regexp",
             #"^(core\.(filemode|ignorecase)|extensions\.worktreeconfig)$"#],
            directory.path,
            1024 * 1024
        )
        if result.status == 1 && result.stdoutData.isEmpty { return GitCoreConfig() }
        guard result.status == 0, !result.truncated else { return nil }

        var config = GitCoreConfig()
        for record in result.stdout.split(separator: "\0") {
            // With --null, values follow a newline. A bare key has no value and means true.
            let fields = record.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            let value = fields.count == 1 ? true : parseGitBoolean(String(fields[1]))
            guard let value else { continue }
            switch fields[0] {
            case "core.filemode": config.filemode = value
            case "core.ignorecase": config.ignorecase = value
            case "extensions.worktreeconfig": config.worktreeConfig = value
            default: break
            }
        }
        return config
    }

    private nonisolated static func parseGitBoolean(_ value: String) -> Bool? {
        switch value.lowercased() {
        case "true", "yes", "on": return true
        case "", "false", "no", "off": return false
        default: break
        }

        // Git also accepts signed, base-prefixed integers with optional binary unit suffixes.
        // Only the resulting boolean is written to the isolated config.
        guard !value.utf8.contains(0) else { return nil }
        return value.withCString { start in
            var end: UnsafeMutablePointer<CChar>?
            errno = 0
            let number = strtol(start, &end, 0)
            guard errno != ERANGE, let end, UnsafePointer(end) != start else { return nil }

            let multiplier: Int
            switch String(cString: end).lowercased() {
            case "": multiplier = 1
            case "k": multiplier = 1 << 10
            case "m": multiplier = 1 << 20
            case "g": multiplier = 1 << 30
            default: return nil
            }
            let (scaled, overflow) = number.multipliedReportingOverflow(by: multiplier)
            guard !overflow, Int32(exactly: scaled) != nil else { return nil }
            return scaled != 0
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
        // Allow up to three lookahead bytes to identify a valid scalar crossing the cap.
        guard let sample = try? fh.read(upToCount: maxUntrackedReadBytes + 3) else {
            return ([], 0, false, false)
        }
        let data = sample.prefix(maxUntrackedReadBytes)
        guard !data.isEmpty, !data.contains(0) else { return ([], 0, false, false) }
        let hitByteCap = sample.count > data.count || opened.fileSize > off_t(data.count)
        let content: String
        if let decoded = String(data: data, encoding: .utf8) {
            content = decoded
        } else if let boundary = (1...3).lazy.compactMap({ count -> String? in
            guard sample.count >= data.count + count else { return nil }
            return String(data: sample.prefix(data.count + count), encoding: .utf8)
        }).first {
            // Keep the scalar that starts within the cap so its line appears in both views.
            content = boundary
        } else {
            return ([], 0, false, false)
        }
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

    private nonisolated static func localPreviewSnapshot(in cwd: String) -> GitDiffSnapshot {
        let previewRoot = PreviewRoot(URL(fileURLWithPath: cwd))
        var snapshot = GitDiffSnapshot(cwd: cwd, previewCandidates: scanPreviewCandidates(in: cwd))
        snapshot.previewRoot = previewRoot
        return snapshot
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
        guard currentGeneration == gen else { return (-1, "", Data(), false) }
        return await Self.runGitHardened(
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
                    self.processLaunchCount += 1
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

                do {
                    try p.run()
                } catch {
                    try? outPipe.fileHandleForReading.close()
                    try? outPipe.fileHandleForWriting.close()
                    continuation.resume(returning: (-1, "", Data(), false))
                    return
                }
                let timer = DispatchSource.makeTimerSource(queue: .global())
                timer.setEventHandler {
                    if p.isRunning { p.terminate() }
                }
                timer.schedule(deadline: .now() + timeout)
                timer.resume()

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
