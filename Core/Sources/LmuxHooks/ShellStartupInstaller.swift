import Darwin
import Foundation

public enum ShellStartupInstaller {
    private static let startupNames = [".zshrc", ".bashrc", ".bash_profile"]
    private static let startMarker = "# >>> lmux: Claude Code hooks in lmux tabs >>>"
    private static let endMarker = "# <<< lmux <<<"
    private static let commandStart = #"(?:^|[;{}]|&&|\|\|)[ \t]*(?:(?:if|elif|then|else|while|until|do|!)[ \t]+)*"#
    private static let claudeFunction = try! NSRegularExpression(
        pattern: commandStart + #"(?:function[ \t]+(?:[-\w.]+[ \t]+)*claude(?=[ \t\r\n({]|$)|claude[ \t]*\([ \t]*\))"#,
        options: .anchorsMatchLines
    )
    private static let sourceCommand = try! NSRegularExpression(
        pattern: commandStart + #"(?:source|\.)[ \t]+(?:--[ \t]+)?(?:"([^"\r\n]+)"|'([^'\r\n]+)'|([^ \t\r\n;&|()<>]+))(?=$|[ \t\r\n;&|])"#,
        options: .anchorsMatchLines
    )
    private static let shellDataToken = try! NSRegularExpression(pattern:
        #"""
        \\(?:\r\n|[\s\S])|'[^']*'|"(?:\\[\s\S]|[^"\\])*"|`(?:\\[\s\S]|[^`\\])*`|(?<![^ \t\r\n;|&()])[#][^\r\n]*|(?<!<)<<(?!<)(-?)[ \t]*((?:'[^'\r\n]*'|"(?:\\.|[^"\\\r\n])*"|\\.|[^\\ \t\r\n;&|<>()"'])+)|(\r?\n)|(\$?\(\()
        """#
    )
    private static let heredocWordPart = try! NSRegularExpression(pattern:
        #"""
        '([^']*)'|"((?:\\.|[^"\\])*)"|\\.|[^\\'"]+
        """#
    )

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
        case customZshDirectory(String)
        case unsupportedLoginShell(String)
        case missingLoginStartup(String)
        case wouldShadowLoginStartup(String)
        case customClaudeFunction(String)

        public var errorDescription: String? {
            switch self {
            case .invalidMarkers(let path): return "Incomplete or repeated lmux startup block in \(path)"
            case .danglingStartupLink(let path): return "The shell startup symlink at \(path) has no target."
            case .inactiveStartupBlock(let path): return "The lmux startup block in \(path) is missing or changed. Reopen the install preview."
            case .customZshDirectory(let path): return "zsh uses startup files in \(path). Migrate from a shell that reads ~/.zshrc."
            case .unsupportedLoginShell(let shell): return "Claude Code hooks in lmux tabs need a zsh or Bash login shell. Current shell: \(shell)."
            case .missingLoginStartup(let path): return "The login shell doesn’t read any of the selected startup files. Create \(path) and open the install preview again."
            case .wouldShadowLoginStartup(let path): return "Bash currently reads \(path). Set up a .bash_profile that sources it before migrating hooks."
            case .customClaudeFunction(let path): return "A custom claude function in \(path) takes precedence. Rename or remove it before migrating. To keep it, pass --settings \"$LMUX_CLAUDE_SETTINGS\" from your function and verify it in a new lmux tab before removing the old hooks."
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
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            let before = try readStartup(path)
            guard let before, !before.isEmpty else {
                return HookInstaller.Change(path: path, before: before, after: block, expectedResolvedPath: resolved)
            }
            if try blockRange(in: before, path: path) != nil {
                try requireStartupBlock(path)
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
                             requiredStartupPath: String? = nil, legacyPristineDirectory: URL? = nil) throws {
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
            let shell = path.lastPathComponent == ".zshrc" ? "zsh" : "bash"
            if let issue = try customFunctionIssue(home: path.deletingLastPathComponent(), loginShell: shell) {
                throw issue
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
                                     pristineDirectory: URL?) throws -> [HookInstaller.Change] {
        if let issue = loginIssue(home: home, loginShell: loginShell) { throw issue }
        if let issue = try customFunctionIssue(home: home, loginShell: loginShell) { throw issue }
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

    public static func status(home: URL, loginShell: String, settingsPath: String) throws -> Status {
        let files = try paths(in: home).map { path in
            let hasBlock = try readStartup(path).map { try containsCanonicalBlock($0, path: path) } ?? false
            return StartupFile(path: path, hasBlock: hasBlock)
        }
        let legacy = try HookInstaller.status(of: HookInstaller.read(settingsPath))
        let hasLegacy = !legacy.installedEvents.isEmpty
        let issue = try loginIssue(home: home, loginShell: loginShell) ?? customFunctionIssue(home: home, loginShell: loginShell)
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

    private static func separator(after text: String) -> String {
        text.unicodeScalars.last == "\n" ? "\n" : "\n\n"
    }

    // Check direct declarations and common literal source paths without running user startup code.
    // The runtime guard also preserves functions defined through dynamic shell expansion.
    private static func customFunctionIssue(home: URL, loginShell: String) throws -> StartupError? {
        let names = (loginShell as NSString).lastPathComponent == "zsh"
            ? [".zshenv", ".zprofile", ".zshrc", ".zlogin"] : [".bash_profile"]
        var files = names.map { home.appendingPathComponent($0) }
        var visited = Set(files.map { $0.resolvingSymlinksInPath().path })
        let resolvedHome = home.resolvingSymlinksInPath()
        var next = 0
        while next < files.count {
            let path = files[next].path
            next += 1
            guard var text = try readStartup(path) else { continue }
            if let range = try blockRange(in: text, path: path) { text.removeSubrange(range) }
            let entire = NSRange(text.startIndex..., in: text)
            let data = shellDataRanges(in: text)
            func isCode(_ match: NSTextCheckingResult) -> Bool {
                !data.contains { NSLocationInRange(match.range.location, $0) }
            }
            if claudeFunction.matches(in: text, range: entire).contains(where: isCode) {
                return .customClaudeFunction(path)
            }
            if files.count >= 64 { continue }
            for match in sourceCommand.matches(in: text, range: entire) where isCode(match) {
                guard let file = literalSource(match, in: text, home: resolvedHome), visited.insert(file.path).inserted else { continue }
                files.append(file)
                if files.count >= 64 { break }
            }
        }
        return nil
    }

    /// Locate comments, quoted words, and heredoc payloads without evaluating startup code.
    /// A source operand can still be quoted. Only the start of the command must be outside these ranges.
    private static func shellDataRanges(in text: String) -> [NSRange] {
        let source = text as NSString
        var data: [NSRange] = []
        var pending: [(word: String, stripsTabs: Bool)] = []
        var offset = 0
        while offset < source.length,
              let token = shellDataToken.firstMatch(in: text, options: .withTransparentBounds,
                                                     range: NSRange(offset..<source.length)) {
            offset = NSMaxRange(token.range)
            let word = token.range(at: 2)
            if word.location != NSNotFound {
                pending.append((heredocDelimiter(source.substring(with: word)), token.range(at: 1).length != 0))
                data.append(token.range)
            } else if token.range(at: 4).location != NSNotFound {
                // The shift operator in an arithmetic expression is not a redirection.
                var depth = 2
                while offset < source.length && depth > 0 {
                    switch source.character(at: offset) {
                    case 0x28: depth += 1  // (
                    case 0x29: depth -= 1  // )
                    default: break
                    }
                    offset += 1
                }
                data.append(NSRange(token.range.location..<offset))
            } else if token.range(at: 3).location != NSNotFound {
                for (word, stripsTabs) in pending {
                    let start = offset
                    var next = start
                    while next < source.length {
                        var end = next
                        var contentEnd = next
                        source.getLineStart(nil, end: &end, contentsEnd: &contentEnd, for: NSRange(location: next, length: 0))
                        let line = source.substring(with: NSRange(next..<contentEnd))
                        next = end
                        let delimiter = stripsTabs ? line.drop(while: { $0 == "\t" }) : line[...]
                        if delimiter == word {
                            offset = next
                            data.append(NSRange(start..<offset))
                            break
                        }
                    }
                }
                pending.removeAll()
            } else {
                data.append(token.range)
            }
        }
        return data
    }

    private static func heredocDelimiter(_ word: String) -> String {
        let text = word as NSString
        return heredocWordPart.matches(in: word, range: NSRange(0..<text.length)).map { part in
            if part.range(at: 1).location != NSNotFound { return text.substring(with: part.range(at: 1)) }
            if part.range(at: 2).location != NSNotFound {
                return text.substring(with: part.range(at: 2))
                    .replacingOccurrences(of: #"\\([\\`"$])"#, with: "$1", options: .regularExpression)
            }
            let literal = text.substring(with: part.range)
            return literal.hasPrefix("\\") ? String(literal.dropFirst()) : literal
        }.joined()
    }

    private static func literalSource(_ match: NSTextCheckingResult, in text: String, home: URL) -> URL? {
        guard let group = (1...3).first(where: { match.range(at: $0).location != NSNotFound }),
              let range = Range(match.range(at: group), in: text) else { return nil }
        let raw = text[range]
        let path: String
        if group != 2, let prefix = ["$HOME/", "${HOME}/", "~/"].first(where: {
            raw.hasPrefix($0) && (group == 3 || $0 != "~/")
        }) {
            path = home.path + "/" + raw.dropFirst(prefix.count)
        } else {
            guard raw.hasPrefix("/") else { return nil }
            path = String(raw)
        }
        if group != 2, path.contains(where: { "$`\\*?[]".contains($0) }) { return nil }
        let url = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
        guard url.path.hasPrefix(home.path + "/"),
              let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true, let size = values.fileSize, size <= 1_048_576 else { return nil }
        return url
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
