import Foundation

/// Scans zsh and Bash startup files for custom `claude` function declarations without running user code.
enum ShellStartupScanner {
    private static let commandStart = #"(?:^|[;{}]|&&|\|\|)[ \t]*(?:(?:if|elif|then|else|while|until|do|!)[ \t]+)*"#
    private static let claudeFunction = try! NSRegularExpression(
        pattern: commandStart + #"(?:function[ \t]+(?:[-\w.]+[ \t]+)*claude(?=[ \t\r\n({]|$)|claude[ \t]*\([ \t]*\))"#,
        options: .anchorsMatchLines
    )
    private static let sourceCommand = try! NSRegularExpression(
        pattern: commandStart + #"(?:builtin[ \t]+)?(?:source|\.)[ \t]+(?:--[ \t]+)?(?:"([^"\r\n]+)"|'([^'\r\n]+)'|([^ \t\r\n;&|()<>]+))(?=$|[ \t\r\n;&|])"#,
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

    // Check direct declarations and common literal source paths without running user startup code.
    // The runtime guard also preserves functions defined through dynamic shell expansion.
    static func customFunctionIssue(home: URL, loginShell: String,
                                    observe: ((URL, String?) -> Void)? = nil) throws -> ShellStartupInstaller.StartupError? {
        let isZsh = (loginShell as NSString).lastPathComponent == "zsh"
        let names = isZsh ? [".zshenv", ".zprofile", ".zshrc", ".zlogin"] : [".bash_profile"]
        var files = names.map { home.appendingPathComponent($0) }
        var visited = Set(files.map { $0.resolvingSymlinksInPath().path })
        let resolvedHome = home.resolvingSymlinksInPath()
        var next = 0
        while next < files.count {
            let file = files[next]
            let path = file.path
            next += 1
            let contents = try ShellStartupInstaller.readStartup(path)
            observe?(file, contents)
            guard var text = contents else { continue }
            if let range = try ShellStartupInstaller.blockRange(in: text, path: path) { text.removeSubrange(range) }
            var joins: [NSRange] = []
            guard var data = shellDataRanges(in: text, isZsh: isZsh, joins: &joins) else { return .incompleteShellSyntax(path) }
            if !joins.isEmpty {
                text = removingContinuations(joins, from: text)
                // Joining lines can change where an anchored match or a comment starts.
                joins.removeAll()
                guard let logicalData = shellDataRanges(in: text, isZsh: isZsh, joins: &joins) else {
                    return .incompleteShellSyntax(path)
                }
                data = logicalData
            }
            let entire = NSRange(text.startIndex..., in: text)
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

    private static func removingContinuations(_ joins: [NSRange], from text: String) -> String {
        let source = text as NSString
        var result = ""
        var offset = 0
        for join in joins {
            result += source.substring(with: NSRange(offset..<join.location))
            offset = NSMaxRange(join)
        }
        result += source.substring(from: offset)
        return result
    }

    private static func shellDataRanges(in text: String, isZsh: Bool, joins: inout [NSRange]) -> [NSRange]? {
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
                    switch source.substring(with: token.range) {
                    case "$'": contexts = [.ansiQuote]
                    case "$(": contexts = [.parenthesis]
                    case "${": contexts = [.parameter]
                    case "'": contexts = [.singleQuote]
                    case "\"": contexts = [.doubleQuote]
                    case "`": contexts = [.backtick]
                    default: return nil
                    }
                }
                guard let end = endOfShellContext(in: text, after: offset, contexts: contexts, isZsh: isZsh,
                                                  joins: &joins) else { return nil }
                offset = end
            } else if token.range(at: 3).location != NSNotFound {
                for heredoc in pending {
                    guard let end = endOfHeredoc(in: source, from: offset, heredoc: heredoc, isZsh: isZsh) else { return nil }
                    data.append(NSRange(offset..<end))
                    offset = end
                }
                pending.removeAll()
                continue
            } else if source.character(at: token.range.location) == 0x5C,
                      token.range.length == 2, source.character(at: offset - 1) == 0x0A {
                joins.append(token.range)
            } else if source.character(at: token.range.location) == 0x23,
                      !startsShellComment(in: source, at: token.range.location, afterRemoving: joins) {
                // The physical line appeared to start with a comment, but the # is part of a word.
                offset = token.range.location + 1
                continue
            }
            data.append(NSRange(token.range.location..<offset))
        }
        return pending.isEmpty ? data : nil
    }

    private static func endOfShellContext(in text: String, after start: Int, contexts: [ShellContext],
                                          isZsh: Bool, joins: inout [NSRange]) -> Int? {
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
                // Only a top-level double-quoted word can be a literal source operand.
                if contexts.count == 1, context == .doubleQuote,
                   next < source.length, source.character(at: next) == 0x0A {
                    joins.append(NSRange(position..<(next + 1)))
                }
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
                        guard let end = endOfHeredoc(in: source, from: next, heredoc: heredoc, isZsh: isZsh) else { return nil }
                        next = end
                    }
                default: break
                }
            }
        }
        return contexts.isEmpty ? next : nil
    }

    private static func startsShellComment(in source: NSString, at offset: Int, afterRemoving joins: [NSRange] = []) -> Bool {
        var precedingEnd = offset
        for join in joins.reversed() {
            guard NSMaxRange(join) == precedingEnd else { break }
            precedingEnd = join.location
        }
        guard precedingEnd > 0 else { return true }
        switch source.character(at: precedingEnd - 1) {
        case 0x09, 0x0A, 0x0D, 0x20, 0x26, 0x28, 0x29, 0x3B, 0x7C: return true
        default: return false
        }
    }

    private static func endOfHeredoc(in source: NSString, from start: Int, heredoc: Heredoc, isZsh: Bool) -> Int? {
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
            guard byte == 0x5C else { result.append(byte); continue }
            guard let escaped = bytes.next() else { return nil }
            switch escaped {
            case 0x22, 0x27, 0x5C: result.append(escaped)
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
        if group != 2, let prefix = ["$HOME/", "${HOME}/", "~/"].first(where: { raw.hasPrefix($0) && (group == 3 || $0 != "~/") }) {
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
}
