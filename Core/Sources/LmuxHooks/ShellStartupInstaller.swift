import CryptoKit
import Darwin
import Foundation

public enum ShellStartupInstaller {
    private static let startupNames = [".zshrc", ".bashrc", ".bash_profile"]
    private static let startMarker = "# >>> lmux: Claude Code hooks in lmux tabs >>>"
    private static let endMarker = "# <<< lmux <<<"

    /// Startup files are shared across lmux instances, including instances with different state directories.
    public static func pristineDirectory(home: URL) -> URL {
        home.appendingPathComponent("Library/Application Support/lmux/claude-shell-pristine", isDirectory: true)
    }

    public static func loginShell(environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        if let shell = environment["SHELL"], !shell.isEmpty { return shell }
        return getpwuid(getuid()).flatMap { $0.pointee.pw_shell }.map { String(cString: $0) } ?? "/bin/zsh"
    }

    static let block = #"""
    # >>> lmux: Claude Code hooks in lmux tabs >>>
    if [ -n "${LMUX_CLAUDE_SETTINGS:-}" ] && ! typeset -f claude >/dev/null 2>&1; then
      function claude {
        if [ -f "$LMUX_CLAUDE_SETTINGS" ] && [ -r "$LMUX_CLAUDE_SETTINGS" ]; then
          command claude --settings "$LMUX_CLAUDE_SETTINGS" "$@"
        else
          command claude "$@"
        fi
      }
    fi
    # <<< lmux <<<
    """# + "\n"

    public enum StartupError: LocalizedError {
        case invalidMarkers(String)
        case danglingStartupLink(String)
        case inactiveStartupBlock(String)
        case modifiedStartupBlock(String)
        case customZshDirectory(String)
        case unsupportedLoginShell(String)
        case missingLoginStartup(String)
        case wouldShadowLoginStartup(String)
        case customClaudeFunction(String)
        case incompleteShellSyntax(String)

        public var errorDescription: String? {
            switch self {
            case .invalidMarkers(let path): return "Incomplete or repeated lmux startup block in \(path)"
            case .danglingStartupLink(let path): return "The shell startup symlink at \(path) has no target."
            case .inactiveStartupBlock(let path): return "The lmux startup block in \(path) is missing or changed. Reopen the install preview."
            case .modifiedStartupBlock(let path): return "The lmux startup block in \(path) was modified. Uninstall or remove it, then open the install preview again."
            case .customZshDirectory(let path): return "zsh uses startup files in \(path). Migrate from a shell that reads ~/.zshrc."
            case .unsupportedLoginShell(let shell): return "Claude Code hooks in lmux tabs need a zsh or Bash login shell. Current shell: \(shell)."
            case .missingLoginStartup(let path): return "The login shell doesn’t read any of the selected startup files. Create \(path) and open the install preview again."
            case .wouldShadowLoginStartup(let path): return "Bash currently reads \(path). Set up a .bash_profile that sources it before migrating hooks."
            case .customClaudeFunction(let path): return "A custom claude function in \(path) takes precedence. Rename or remove it before migrating. To keep it, pass --settings \"$LMUX_CLAUDE_SETTINGS\" from your function and verify it in a new lmux tab before removing the old hooks."
            case .incompleteShellSyntax(let path): return "Could not finish inspecting shell syntax in \(path). Review its quotes and heredocs before migrating."
            }
        }
    }

    public struct StartupFile: Sendable {
        public let path: String
        public let hasBlock: Bool
    }

    public struct Status: Sendable {
        public let startupFiles: [StartupFile]
        public let hasLegacyHooks: Bool
        public let loginIssue: String?
        public let isInstalled: Bool
    }

    public struct StartupSnapshot: Equatable, Sendable {
        struct Entry: Equatable, Sendable {
            let target: String
            let digest: Data?
        }

        let files: [String: Entry]
    }

    public static func startupSnapshot(for startup: URL) throws -> StartupSnapshot {
        let shell = startup.lastPathComponent == ".zshrc" ? "zsh" : "bash"
        var files: [String: StartupSnapshot.Entry] = [:]
        let issue = try ShellStartupScanner.customFunctionIssue(home: startup.deletingLastPathComponent(), loginShell: shell) {
            file, contents in
            files[file.path] = .init(target: file.resolvingSymlinksInPath().path,
                                     digest: contents.map { Data(SHA256.hash(data: Data($0.utf8))) })
        }
        if let issue { throw issue }
        return StartupSnapshot(files: files)
    }

    public static func targets(home: URL, loginShell: String,
                               fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [String] {
        let existing = paths(in: home).filter(fileExists)
        if !existing.isEmpty { return existing }
        let name = (loginShell as NSString).lastPathComponent == "bash" ? ".bash_profile" : ".zshrc"
        return [home.appendingPathComponent(name).path]
    }

    public static func planInstall(home: URL, loginShell: String) throws -> [HookInstaller.Change] {
        try distinctFiles(targets(home: home, loginShell: loginShell)).compactMap { path in
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            let before = try readStartup(path)
            guard let before, !before.isEmpty else {
                return HookInstaller.Change(path: path, before: before, after: block, expectedResolvedPath: resolved)
            }
            if try blockRange(in: before, path: path) != nil {
                guard try containsCanonicalBlock(before, path: path) else {
                    throw StartupError.modifiedStartupBlock(path)
                }
                return nil
            }
            return HookInstaller.Change(path: path, before: before, after: before + separator(after: before) + block,
                                        expectedResolvedPath: resolved)
        }
    }

    public static func planUninstall(home: URL, pristineDirectory: URL?,
                                     fallbackPristineDirectory: URL? = nil) throws -> [HookInstaller.Change] {
        try distinctFiles(paths(in: home)).compactMap { path in
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            guard let before = try readStartup(path),
                  let block = try blockRange(in: before, path: path) else { return nil }
            let record = pristineDirectory.flatMap { HookInstaller.Pristine.load($0, resolved) }
                ?? fallbackPristineDirectory.flatMap { HookInstaller.Pristine.load($0, path) }
            if let record, record.installed == HookInstaller.Pristine.digest(before) {
                return HookInstaller.Change(path: path, before: before, after: record.original ?? "",
                                            kind: .uninstall, removesFile: record.original == nil, expectedResolvedPath: resolved)
            }
            var prefix = before[..<block.lowerBound].utf8
            if let original = record?.original, !original.isEmpty {
                let added = separator(after: original)
                if prefix.suffix(original.utf8.count + added.utf8.count).elementsEqual((original + added).utf8) {
                    prefix = prefix.dropLast(added.utf8.count)
                }
            }
            let suffix = before[block.upperBound...]
            // Keep the surviving shell lines separate if the original lacked a final newline.
            let separator = !prefix.isEmpty && !suffix.isEmpty && prefix.last != 0x0A ? "\n" : ""
            let after = String(decoding: prefix, as: UTF8.self) + separator + suffix
            return HookInstaller.Change(path: path, before: before, after: after, kind: .uninstall,
                                        expectedResolvedPath: resolved)
        }
    }

    public static func apply(_ change: HookInstaller.Change, pristineDirectory: URL?,
                             requiredStartupPath: String? = nil, legacyPristineDirectory: URL? = nil,
                             verifiedStartup: StartupSnapshot? = nil) throws {
        guard change.changed else { return }
        // Several lmux instances can edit the same startup files. Serialize the
        // check, write, and restoration record so a stale apply can't undo another's record.
        let lock: Int32
        if let directory = pristineDirectory {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                     attributes: [.posixPermissions: 0o700])
            lock = open(directory.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            guard lock >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        } else {
            lock = -1
        }
        defer { if lock >= 0 { close(lock) } }
        if lock >= 0 {
            while flock(lock, LOCK_EX) != 0 {
                if errno != EINTR { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            }
        }

        let resolved = URL(fileURLWithPath: change.path).resolvingSymlinksInPath().path
        if let expected = change.expectedResolvedPath, resolved != expected {
            throw HookInstaller.InstallError.changedSincePlanned(change.path)
        }
        let current = try readStartup(change.expectedResolvedPath == nil ? change.path : resolved)
        guard current.map({ Data($0.utf8) }) == change.before.map({ Data($0.utf8) }) else {
            throw HookInstaller.InstallError.changedSincePlanned(change.path)
        }
        if let requiredStartupPath {
            try requireStartupBlock(requiredStartupPath)
            let path = URL(fileURLWithPath: requiredStartupPath)
            let current = try startupSnapshot(for: path)
            if let verifiedStartup, current != verifiedStartup {
                throw HookInstaller.InstallError.changedSincePlanned(requiredStartupPath)
            }
            try HookInstaller.apply(change, pristineDirectory: legacyPristineDirectory)
            return
        }
        guard case .install = change.kind, let directory = pristineDirectory else {
            try HookInstaller.apply(change, pristineDirectory: pristineDirectory)
            if let legacyPristineDirectory { HookInstaller.Pristine.remove(legacyPristineDirectory, change.path) }
            return
        }

        // Commit the restoration record before touching an rc file. A failed record write
        // otherwise leaves a live block with no original bytes for a subsequent uninstall.
        let prior = HookInstaller.Pristine.load(directory, resolved)
        let original: String?
        if let prior, current.map(HookInstaller.Pristine.digest) == prior.installed {
            original = prior.original
        } else {
            original = current
        }
        try HookInstaller.Pristine.save(directory, resolved, original: original,
                                        installed: HookInstaller.Pristine.digest(change.after))
        do {
            try HookInstaller.apply(change, pristineDirectory: nil)
        } catch {
            if let prior {
                try? HookInstaller.Pristine.save(directory, resolved, original: prior.original, installed: prior.installed)
            } else {
                HookInstaller.Pristine.remove(directory, resolved)
            }
            throw error
        }
    }

    public static func planMigration(home: URL, loginShell: String, settingsPath: String,
                                     pristineDirectory: URL?,
                                     environment: [String: String] = ProcessInfo.processInfo.environment) throws -> [HookInstaller.Change] {
        if let issue = loginIssue(home: home, loginShell: loginShell, environment: environment) { throw issue }
        if let issue = try ShellStartupScanner.customFunctionIssue(home: home, loginShell: loginShell) { throw issue }
        var changes = try planInstall(home: home, loginShell: loginShell)
        let resolvedSettings = URL(fileURLWithPath: settingsPath).resolvingSymlinksInPath().path
        if try HookInstaller.read(settingsPath) != nil {
            var removal = try HookInstaller.planUninstall(settingsPath: settingsPath, pristineDirectory: pristineDirectory)
            removal.expectedResolvedPath = resolvedSettings
            // A pristine copy can itself contain hooks from an older lmux installation.
            if !removal.removesFile, !(try HookInstaller.status(of: removal.after)).installedEvents.isEmpty {
                removal.after = try HookInstaller.uninstall(from: removal.after, kept: .init(original: removal.after)) ?? ""
            }
            if removal.changed { changes.append(removal) }
        }
        return changes
    }

    public static func status(home: URL, loginShell: String, settingsPath: String,
                              environment: [String: String] = ProcessInfo.processInfo.environment) throws -> Status {
        let files = try paths(in: home).map { path in
            let hasBlock = try readStartup(path).map { try containsCanonicalBlock($0, path: path) } ?? false
            return StartupFile(path: path, hasBlock: hasBlock)
        }
        let legacy = try HookInstaller.status(of: HookInstaller.read(settingsPath))
        let hasLegacy = !legacy.installedEvents.isEmpty
        let issue = try loginIssue(home: home, loginShell: loginShell, environment: environment)
            ?? ShellStartupScanner.customFunctionIssue(home: home, loginShell: loginShell)
        let activePath = loginStartupPath(home: home, loginShell: loginShell)
        return Status(startupFiles: files, hasLegacyHooks: hasLegacy, loginIssue: issue?.localizedDescription,
                      isInstalled: issue == nil && !hasLegacy && files.contains { $0.path == activePath && $0.hasBlock })
    }

    public static func loginStartupPath(home: URL, loginShell: String) -> String? {
        switch (loginShell as NSString).lastPathComponent {
        case "zsh": return home.appendingPathComponent(".zshrc").path
        case "bash": return home.appendingPathComponent(".bash_profile").path
        default: return nil
        }
    }

    private static func loginIssue(home: URL, loginShell: String, environment: [String: String]) -> StartupError? {
        let name = (loginShell as NSString).lastPathComponent
        let fm = FileManager.default
        guard let startup = loginStartupPath(home: home, loginShell: loginShell) else {
            return .unsupportedLoginShell(loginShell)
        }
        if name == "zsh", let zdotdir = environment["ZDOTDIR"], !zdotdir.isEmpty,
           URL(fileURLWithPath: zdotdir).resolvingSymlinksInPath().path != home.resolvingSymlinksInPath().path {
            return .customZshDirectory(zdotdir)
        }
        if name == "bash", !fm.fileExists(atPath: startup),
           let fallback = [".bash_login", ".profile"].map({ home.appendingPathComponent($0).path }).first(where: fm.fileExists(atPath:)) {
            return .wouldShadowLoginStartup(fallback)
        }
        return targets(home: home, loginShell: loginShell).contains(startup) ? nil : .missingLoginStartup(startup)
    }

    static func readStartup(_ path: String) throws -> String? {
        let text = try HookInstaller.read(path)
        if text == nil, (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil {
            throw StartupError.danglingStartupLink(path)
        }
        return text
    }

    private static func separator(after text: String) -> String {
        text.unicodeScalars.last == "\n" ? "\n" : "\n\n"
    }

    private static func containsCanonicalBlock(_ text: String, path: String) throws -> Bool {
        guard let range = try blockRange(in: text, path: path) else { return false }
        return text[range].utf8.elementsEqual(block.utf8)
    }

    private static func requireStartupBlock(_ path: String) throws {
        guard let current = try readStartup(path), try containsCanonicalBlock(current, path: path) else {
            throw StartupError.inactiveStartupBlock(path)
        }
    }

    private static func paths(in home: URL) -> [String] {
        startupNames.map { home.appendingPathComponent($0).path }
    }

    private static func distinctFiles(_ paths: [String]) -> [String] {
        var seen = Set<String>()
        return paths.filter { seen.insert(URL(fileURLWithPath: $0).resolvingSymlinksInPath().path).inserted }
    }

    static func blockRange(in text: String, path: String) throws -> Range<String.Index>? {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        let starts = lines.filter { $0 == startMarker }
        let ends = lines.filter { $0 == endMarker }
        if starts.isEmpty && ends.isEmpty { return nil }
        guard starts.count == 1, ends.count == 1, let start = starts.first, let end = ends.first,
              start.startIndex < end.startIndex else { throw StartupError.invalidMarkers(path) }
        let afterEnd = end.endIndex < text.endIndex ? text.index(after: end.endIndex) : end.endIndex
        return start.startIndex..<afterEnd
    }
}
