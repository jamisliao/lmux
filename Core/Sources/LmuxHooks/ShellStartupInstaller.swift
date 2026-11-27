import Foundation

public enum ShellStartupInstaller {
    private static let startupNames = [".zshrc", ".bashrc", ".bash_profile"]
    private static let startMarker = "# >>> lmux: Claude Code hooks in lmux tabs >>>"
    private static let endMarker = "# <<< lmux <<<"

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
        case customZshDirectory(String)
        case unsupportedLoginShell(String)
        case missingLoginStartup(String)
        case wouldShadowLoginStartup(String)

        public var errorDescription: String? {
            switch self {
            case .invalidMarkers(let path): return "Incomplete or repeated lmux startup block in \(path)"
            case .danglingStartupLink(let path): return "The shell startup symlink at \(path) has no target."
            case .inactiveStartupBlock(let path): return "The lmux startup block in \(path) is missing or changed. Reopen the install preview."
            case .customZshDirectory(let path): return "zsh uses startup files in \(path). Migrate from a shell that reads ~/.zshrc."
            case .unsupportedLoginShell(let shell): return "Claude Code hooks in lmux tabs need a zsh or Bash login shell. Current shell: \(shell)."
            case .missingLoginStartup(let path): return "The login shell doesn’t read any of the selected startup files. Create \(path) and open the install preview again."
            case .wouldShadowLoginStartup(let path): return "Bash currently reads \(path). Set up a .bash_profile that sources it before migrating hooks."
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

    public static func targets(home: URL, loginShell: String,
                               fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [String] {
        let existing = paths(in: home).filter(fileExists)
        if !existing.isEmpty { return existing }
        let name = (loginShell as NSString).lastPathComponent == "bash" ? ".bash_profile" : ".zshrc"
        return [home.appendingPathComponent(name).path]
    }

    public static func planInstall(home: URL, loginShell: String) throws -> [HookInstaller.Change] {
        try distinctFiles(targets(home: home, loginShell: loginShell)).compactMap { path in
            let before = try readStartup(path)
            guard let before, !before.isEmpty else {
                return HookInstaller.Change(path: path, before: before, after: block)
            }
            if try blockRange(in: before, path: path) != nil {
                try requireStartupBlock(path)
                return nil
            }
            let separator = before.unicodeScalars.last == "\n" ? "\n" : "\n\n"
            return HookInstaller.Change(path: path, before: before, after: before + separator + block)
        }
    }

    public static func planUninstall(home: URL, pristineDirectory: URL?) throws -> [HookInstaller.Change] {
        try distinctFiles(paths(in: home)).compactMap { path in
            guard let before = try readStartup(path),
                  let block = try blockRange(in: before, path: path) else { return nil }
            if let pristineDirectory, let record = HookInstaller.Pristine.load(pristineDirectory, path),
               record.installed == HookInstaller.Pristine.digest(before) {
                return HookInstaller.Change(path: path, before: before, after: record.original ?? "",
                                            kind: .uninstall, removesFile: record.original == nil)
            }
            var after = before
            after.removeSubrange(block)
            return HookInstaller.Change(path: path, before: before, after: after, kind: .uninstall)
        }
    }

    public static func apply(_ change: HookInstaller.Change, pristineDirectory: URL?,
                             requiredStartupPath: String? = nil) throws {
        guard change.changed else { return }
        let current = try readStartup(change.path)
        guard current.map({ Data($0.utf8) }) == change.before.map({ Data($0.utf8) }) else {
            throw HookInstaller.InstallError.changedSincePlanned(change.path)
        }
        if let requiredStartupPath { try requireStartupBlock(requiredStartupPath) }
        guard case .install = change.kind, let directory = pristineDirectory else {
            try HookInstaller.apply(change, pristineDirectory: pristineDirectory)
            return
        }

        // Commit the restoration record before touching an rc file. A failed record write
        // otherwise leaves a live block with no original bytes for a subsequent uninstall.
        let prior = HookInstaller.Pristine.load(directory, change.path)
        let original: String?
        if let prior, current.map(HookInstaller.Pristine.digest) == prior.installed {
            original = prior.original
        } else {
            original = current
        }
        try HookInstaller.Pristine.save(directory, change.path, original: original,
                                        installed: HookInstaller.Pristine.digest(change.after))
        do {
            try HookInstaller.apply(change, pristineDirectory: nil)
        } catch {
            if let prior {
                try? HookInstaller.Pristine.save(directory, change.path, original: prior.original, installed: prior.installed)
            } else {
                HookInstaller.Pristine.remove(directory, change.path)
            }
            throw error
        }
    }

    public static func planMigration(home: URL, loginShell: String, settingsPath: String,
                                     pristineDirectory: URL?) throws -> [HookInstaller.Change] {
        if let issue = loginIssue(home: home, loginShell: loginShell) { throw issue }
        var changes = try planInstall(home: home, loginShell: loginShell)
        if try HookInstaller.read(settingsPath) != nil {
            var removal = try HookInstaller.planUninstall(settingsPath: settingsPath, pristineDirectory: pristineDirectory)
            // A pristine copy can itself contain hooks from an older lmux installation.
            if !removal.removesFile, !(try HookInstaller.status(of: removal.after)).installedEvents.isEmpty {
                removal.after = try HookInstaller.uninstall(from: removal.after, kept: .init(original: removal.after)) ?? ""
            }
            if removal.changed { changes.append(removal) }
        }
        return changes
    }

    public static func status(home: URL, loginShell: String, settingsPath: String) throws -> Status {
        let files = try paths(in: home).map { path in
            let hasBlock = try readStartup(path).map { try containsCanonicalBlock($0, path: path) } ?? false
            return StartupFile(path: path, hasBlock: hasBlock)
        }
        let legacy = try HookInstaller.status(of: HookInstaller.read(settingsPath))
        let hasLegacy = !legacy.installedEvents.isEmpty
        let issue = loginIssue(home: home, loginShell: loginShell)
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

    private static func loginIssue(home: URL, loginShell: String) -> StartupError? {
        let name = (loginShell as NSString).lastPathComponent
        let fm = FileManager.default
        guard let startup = loginStartupPath(home: home, loginShell: loginShell) else {
            return .unsupportedLoginShell(loginShell)
        }
        if name == "zsh", let zdotdir = ProcessInfo.processInfo.environment["ZDOTDIR"], !zdotdir.isEmpty,
           URL(fileURLWithPath: zdotdir).resolvingSymlinksInPath().path != home.resolvingSymlinksInPath().path {
            return .customZshDirectory(zdotdir)
        }
        if name == "bash", !fm.fileExists(atPath: startup),
           let fallback = [".bash_login", ".profile"].map({ home.appendingPathComponent($0).path }).first(where: fm.fileExists(atPath:)) {
            return .wouldShadowLoginStartup(fallback)
        }
        return targets(home: home, loginShell: loginShell).contains(startup) ? nil : .missingLoginStartup(startup)
    }

    private static func readStartup(_ path: String) throws -> String? {
        let text = try HookInstaller.read(path)
        if text == nil, (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil {
            throw StartupError.danglingStartupLink(path)
        }
        return text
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

    private static func blockRange(in text: String, path: String) throws -> Range<String.Index>? {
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
