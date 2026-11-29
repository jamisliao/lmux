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
    private static let ansiQuoteContents = #"(?:\\.|[^'\\\r\n])*"#
    private static let shellDataToken = try! NSRegularExpression(pattern:
        #"""
        \\(?:\r\n|[\s\S])|(?<![^ \t\r\n;|&()])[#][^\r\n]*|(?<!<)<<(?!<)(-?)[ \t]*((?:\$'\#(ansiQuoteContents)'|'[^'\r\n]*'|"(?:\\.|[^"\\\r\n])*"|\\.|[^\\ \t\r\n;&|<>()"'])+)|(\r?\n)|(\$?\(\()|(\$'|['"`]|\$\(|\$\{)
        """#
    )
    private static let heredocWordPart = try! NSRegularExpression(pattern:
        #"""
        \$'(\#(ansiQuoteContents))'|'([^']*)'|"((?:\\.|[^"\\])*)"|\\.|(?:[^\\'"$]|\$(?!'))+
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
        case incompleteShellSyntax(String)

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
        let isZsh = (loginShell as NSString).lastPathComponent == "zsh"
        let names = isZsh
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
            guard let data = shellDataRanges(in: text, isZsh: isZsh) else { return .incompleteShellSyntax(path) }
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
    private struct Heredoc {
        let word: String
        let stripsTabs: Bool
        let joinsLines: Bool

        init?(_ token: NSTextCheckingResult, in source: NSString) {
            let raw = source.substring(with: token.range(at: 2))
            guard let delimiter = heredocDelimiter(raw) else { return nil }
            word = delimiter
            stripsTabs = token.range(at: 1).length != 0
            joinsLines = !raw.contains(where: { "'\"\\".contains($0) })
        }
    }

    private static func shellDataRanges(in text: String, isZsh: Bool) -> [NSRange]? {
        let source = text as NSString
        var data: [NSRange] = []
        var pending: [Heredoc] = []
        var offset = 0
        while offset < source.length,
              let token = shellDataToken.firstMatch(in: text, options: .withTransparentBounds,
                                                     range: NSRange(offset..<source.length)) {
            offset = NSMaxRange(token.range)
            if token.range(at: 2).location != NSNotFound {
                guard let heredoc = Heredoc(token, in: source) else { return nil }
                pending.append(heredoc)
            } else if token.range(at: 4).location != NSNotFound || token.range(at: 5).location != NSNotFound {
                let contexts: [ShellContext]
                if token.range(at: 4).location != NSNotFound {
                    // An arithmetic shift is not a heredoc operator.
                    contexts = [.arithmetic, .arithmetic]
                } else {
                    let opener = source.substring(with: token.range)
                    switch opener {
                    case "$'": contexts = [.ansiQuote]
                    case "$(": contexts = [.parenthesis]
                    case "${": contexts = [.parameter]
                    case "'": contexts = [.singleQuote]
                    case "\"": contexts = [.doubleQuote]
                    case "`": contexts = [.backtick]
                    default: return nil
                    }
                }
                guard let end = endOfShellContext(in: text, after: offset, contexts: contexts,
                                                  isZsh: isZsh) else { return nil }
                offset = end
            } else if token.range(at: 3).location != NSNotFound {
                for heredoc in pending {
                    guard let end = endOfHeredoc(in: source, from: offset, heredoc: heredoc,
                                                 isZsh: isZsh) else { return nil }
                    data.append(NSRange(offset..<end))
                    offset = end
                }
                pending.removeAll()
                continue
            }
            data.append(NSRange(token.range.location..<offset))
        }
        return pending.isEmpty ? data : nil
    }

    private enum ShellContext: UInt16 {
        case singleQuote = 0x27, doubleQuote = 0x22, backtick = 0x60, parenthesis = 0x29
        case ansiQuote = 0x24, arithmetic = 0x28, quotedZshParameter = 0x7B, parameter = 0x7D

        var closing: UInt16 {
            switch self {
            case .ansiQuote: ShellContext.singleQuote.rawValue
            case .arithmetic: ShellContext.parenthesis.rawValue
            case .quotedZshParameter: ShellContext.parameter.rawValue
            default: rawValue
            }
        }
    }

    private static func endOfShellContext(in text: String, after start: Int, contexts: [ShellContext],
                                          isZsh: Bool) -> Int? {
        let source = text as NSString
        var contexts = contexts
        var pending: [Int: [Heredoc]] = [:]
        var next = start
        while let context = contexts.last, next < source.length {
            let position = next
            let char = source.character(at: next)
            next += 1
            if char == context.closing {
                guard pending[contexts.count] == nil else { return nil }
                contexts.removeLast()
            } else if context == .singleQuote {
                continue
            } else if char == 0x5C {
                next = min(next + 1, source.length)
            } else if context == .ansiQuote {
                continue
            } else if context != .backtick, char == 0x24, next < source.length, source.character(at: next) == 0x7B {
                // Replacement words can contain redirection characters, but only nested commands can redirect.
                let inheritsZshQuotes = isZsh && (context == .doubleQuote || context == .quotedZshParameter)
                contexts.append(inheritsZshQuotes ? .quotedZshParameter : .parameter)
                next += 1
            } else if context != .backtick, char == 0x24, next < source.length, source.character(at: next) == 0x28 {
                // A command substitution inside double quotes has its own quoting context.
                next += 1
                if next < source.length, source.character(at: next) == 0x28 {
                    contexts.append(contentsOf: [.arithmetic, .arithmetic])
                    next += 1
                } else {
                    contexts.append(.parenthesis)
                }
            } else if char == ShellContext.backtick.rawValue {
                contexts.append(.backtick)
            } else if context == .quotedZshParameter {
                // Within zsh's double quotes, apostrophes and $' are literal in replacement words.
                if char == ShellContext.doubleQuote.rawValue { contexts.append(.doubleQuote) }
            } else if context == .parenthesis || context == .arithmetic || context == .parameter {
                switch char {
                case 0x28 where context != .parameter:
                    if context == .parenthesis, next < source.length, source.character(at: next) == 0x28 {
                        contexts.append(contentsOf: [.arithmetic, .arithmetic])
                        next += 1
                    } else {
                        contexts.append(context)
                    }
                case 0x24 where next < source.length && source.character(at: next) == 0x27:
                    contexts.append(.ansiQuote)
                    next += 1
                case ShellContext.singleQuote.rawValue: contexts.append(.singleQuote)
                case ShellContext.doubleQuote.rawValue: contexts.append(.doubleQuote)
                case 0x23 where context == .parenthesis && startsShellComment(in: source, at: position):
                    let lineEnd = NSMaxRange(source.lineRange(for: NSRange(location: position, length: 0)))
                    next = source.character(at: lineEnd - 1) == 0x0A ? lineEnd - 1 : lineEnd
                case 0x3C where context == .parenthesis && next < source.length && source.character(at: next) == 0x3C:
                    if next + 1 < source.length, source.character(at: next + 1) == 0x3C {
                        next += 2 // A here-string has no subsequent payload lines.
                        continue
                    }
                    guard let token = shellDataToken.firstMatch(in: text, options: [.anchored, .withTransparentBounds],
                                                                range: NSRange(position..<source.length)),
                          token.range(at: 2).location != NSNotFound,
                          let heredoc = Heredoc(token, in: source) else { return nil }
                    pending[contexts.count, default: []].append(heredoc)
                    next = NSMaxRange(token.range)
                case 0x0A:
                    for heredoc in pending.removeValue(forKey: contexts.count) ?? [] {
                        guard let end = endOfHeredoc(in: source, from: next, heredoc: heredoc,
                                                     isZsh: isZsh) else { return nil }
                        next = end
                    }
                default: break
                }
            }
        }
        return contexts.isEmpty ? next : nil
    }

    private static func startsShellComment(in source: NSString, at offset: Int) -> Bool {
        guard offset > 0 else { return true }
        switch source.character(at: offset - 1) {
        case 0x09, 0x0A, 0x0D, 0x20, 0x26, 0x28, 0x29, 0x3B, 0x7C: return true
        default: return false
        }
    }

    private static func endOfHeredoc(in source: NSString, from start: Int, heredoc: Heredoc,
                                     isZsh: Bool) -> Int? {
        var offset = start
        var logicalLine = ""
        var continued = false
        while offset < source.length {
            var end = offset
            var contentEnd = offset
            source.getLineStart(nil, end: &end, contentsEnd: &contentEnd, for: NSRange(location: offset, length: 0))
            let line = source.substring(with: NSRange(offset..<contentEnd))
            offset = end
            // zsh strips tabs at the start of the input line. Bash strips them after joining.
            let physicalLine = isZsh && heredoc.stripsTabs && !continued ? line.drop(while: { $0 == "\t" }) : line[...]
            let trailingEscapes = heredoc.joinsLines ? physicalLine.reversed().prefix { $0 == "\\" }.count : 0
            if end > contentEnd, trailingEscapes % 2 == 1 {
                logicalLine += physicalLine.dropLast()
                continued = true
                continue
            }
            logicalLine += physicalLine
            let delimiter = !isZsh && heredoc.stripsTabs ? logicalLine.drop(while: { $0 == "\t" }) : logicalLine[...]
            if delimiter.utf8.elementsEqual(heredoc.word.utf8) { return offset }
            logicalLine = ""
            continued = false
        }
        return nil
    }

    private static func heredocDelimiter(_ word: String) -> String? {
        let text = word as NSString
        var offset = 0
        var delimiter = ""
        for part in heredocWordPart.matches(in: word, range: NSRange(0..<text.length)) {
            guard part.range.location == offset else { return nil }
            offset = NSMaxRange(part.range)
            if part.range(at: 1).location != NSNotFound {
                guard let decoded = decodeANSIDelimiter(text.substring(with: part.range(at: 1))) else { return nil }
                delimiter += decoded
            } else if part.range(at: 2).location != NSNotFound {
                delimiter += text.substring(with: part.range(at: 2))
            } else if part.range(at: 3).location != NSNotFound {
                delimiter += text.substring(with: part.range(at: 3))
                    .replacingOccurrences(of: #"\\([\\`"$])"#, with: "$1", options: .regularExpression)
            } else {
                let literal = text.substring(with: part.range)
                delimiter += literal.hasPrefix("\\") ? String(literal.dropFirst()) : literal
            }
        }
        return offset == text.length ? delimiter : nil
    }

    // Accept literal text and escapes with a portable, single-line result. For other
    // escapes, stop migration rather than inferring where an executable line starts.
    private static func decodeANSIDelimiter(_ word: String) -> String? {
        var bytes = word.utf8.makeIterator()
        var result: [UInt8] = []
        while let byte = bytes.next() {
            guard byte == 0x5C else {
                result.append(byte)
                continue
            }
            guard let escaped = bytes.next() else { return nil }
            switch escaped {
            case 0x22, 0x27, 0x5C:
                result.append(escaped)
            case 0x74: result.append(0x09)
            case 0x78:
                guard let high = bytes.next(), let low = bytes.next(),
                      [high, low].allSatisfy({ (0x30...0x39).contains($0) || (0x41...0x46).contains($0) || (0x61...0x66).contains($0) }),
                      let decoded = UInt8(String(decoding: [high, low], as: UTF8.self), radix: 16),
                      (0x20...0x7E).contains(decoded) else { return nil }
                result.append(decoded)
            default: return nil
            }
        }
        return String(bytes: result, encoding: .utf8)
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
