import Foundation

/// Installs/uninstalls lmux's opt-in transparent `statusLine` wrapper in Claude Code's `settings.json`.
/// Never modifies `hooks` or non-`statusLine` fields, preserves UTF-8 BOM and `statusLine` sibling keys
/// (`type`, `padding`, `refreshInterval`, ...), and never touches `HookInstaller.Pristine` R17 backups.
public enum StatusLineInstaller {
    public static let marker = "# lmux-statusline"

    public enum InstallStatus: Sendable, Equatable {
        case notInstalled
        case installed(hookPath: String, downstream: String?)
        case stale(installedPath: String, downstream: String?)
    }

    public enum StatusLineError: Error, Equatable, CustomStringConvertible {
        case invalidArgument(String)
        case unsupportedType(String)
        case missingExistingCommand
        case unrecognizedManagedCommand

        public var description: String {
            switch self {
            case .invalidArgument(let msg): return "invalid statusLine argument: \(msg)"
            case .unsupportedType(let t): return "unexpected statusLine.type '\(t)'; expected 'command'"
            case .missingExistingCommand: return "existing statusLine has no command. Set a command or remove the incomplete statusLine object before installing."
            case .unrecognizedManagedCommand:
                return "statusLine.command contains \(StatusLineInstaller.marker) but could not be parsed cleanly; refusing to edit"
            }
        }
    }

    private static let guardPrefix = "[ -n \"$LMUX_PANE_ID\" ] && [ -x "
    private static let guardMid = " ] && exec "
    private static let guardStatusline = " statusline"

    private static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func scanSingleQuoted(_ s: String, from index: inout String.Index) -> String? {
        guard index < s.endIndex, s[index] == "'" else { return nil }
        index = s.index(after: index)
        var result = ""
        while index < s.endIndex {
            let ch = s[index]
            if ch == "'" {
                let afterQuote = s.index(after: index)
                if s[afterQuote...].hasPrefix("\\''") {
                    result.append("'")
                    index = s.index(afterQuote, offsetBy: 3)
                    continue
                }
                index = afterQuote
                return result
            }
            result.append(ch)
            index = s.index(after: index)
        }
        return nil
    }

    public static func command(hookPath: String, downstream: String?) throws -> String {
        guard !hookPath.isEmpty, !hookPath.contains("\0") else {
            throw StatusLineError.invalidArgument("hookPath must be non-empty without NUL bytes")
        }
        let qHook = shellQuote(hookPath)
        if let d = downstream, !d.isEmpty {
            guard !d.contains("\0") else {
                throw StatusLineError.invalidArgument("downstream command contains NUL byte")
            }
            let sep = (d.contains("\n") || d.hasSuffix("\\")) ? "\n" : " "
            return "\(guardPrefix)\(qHook)\(guardMid)\(qHook)\(guardStatusline) -- \(shellQuote(d)); \(d)\(sep)\(marker)"
        }
        return "\(guardPrefix)\(qHook)\(guardMid)\(qHook)\(guardStatusline); exit 0 \(marker)"
    }

    public static func parseCommand(_ command: String) -> (hookPath: String, downstream: String?)? {
        let body: String
        let hadNewlineBeforeMarker: Bool
        if command.hasSuffix("\n" + marker) {
            body = String(command.dropLast(1 + marker.count))
            hadNewlineBeforeMarker = true
        } else if command.hasSuffix(" " + marker) {
            body = String(command.dropLast(1 + marker.count))
            hadNewlineBeforeMarker = false
        } else {
            return nil
        }

        var idx = body.startIndex
        guard body[idx...].hasPrefix(guardPrefix) else { return nil }
        idx = body.index(idx, offsetBy: guardPrefix.count)

        guard let hook1 = scanSingleQuoted(body, from: &idx), !hook1.isEmpty, !hook1.contains("\0") else { return nil }
        guard body[idx...].hasPrefix(guardMid) else { return nil }
        idx = body.index(idx, offsetBy: guardMid.count)

        guard let hook2 = scanSingleQuoted(body, from: &idx), hook2 == hook1 else { return nil }
        guard body[idx...].hasPrefix(guardStatusline) else { return nil }
        idx = body.index(idx, offsetBy: guardStatusline.count)

        if body[idx...] == "; exit 0" {
            guard !hadNewlineBeforeMarker else { return nil }
            return (hook1, nil)
        }

        guard body[idx...].hasPrefix(" -- ") else { return nil }
        idx = body.index(idx, offsetBy: 4)
        guard let escapedDownstream = scanSingleQuoted(body, from: &idx),
              !escapedDownstream.isEmpty, !escapedDownstream.contains("\0") else { return nil }
        guard body[idx...].hasPrefix("; ") else { return nil }
        idx = body.index(idx, offsetBy: 2)

        let rawFallback = String(body[idx...])
        guard rawFallback == escapedDownstream else { return nil }
        let needsNewline = rawFallback.contains("\n") || rawFallback.hasSuffix("\\")
        guard needsNewline == hadNewlineBeforeMarker else { return nil }
        return (hook1, rawFallback)
    }

    // MARK: Document validation

    private static func stripBOM(_ text: String) -> (bom: String, body: String) {
        if text.hasPrefix(HookInstaller.bom) {
            return (HookInstaller.bom, String(text.dropFirst()))
        }
        return ("", text)
    }

    private static func document(_ body: String) throws -> JSONText {
        let v = try JSONValue.parse(body)
        guard case .object(let rootMembers) = v else {
            throw HookInstaller.InstallError.notAnObject("settings root")
        }
        if rootMembers.filter({ $0.key == "statusLine" }).count > 1 {
            throw HookInstaller.InstallError.duplicateKey("statusLine")
        }
        if let sl = v["statusLine"] {
            guard case .object(let slMembers) = sl else {
                throw HookInstaller.InstallError.notAnObject("statusLine")
            }
            var seen = Set<String>()
            for m in slMembers where !seen.insert(m.key).inserted {
                throw HookInstaller.InstallError.duplicateKey("statusLine.\(m.key)")
            }
            if let typeVal = sl["type"] {
                guard case .string(let t) = typeVal else {
                    throw HookInstaller.InstallError.notAnObject("statusLine.type")
                }
                guard t == "command" else {
                    throw StatusLineError.unsupportedType(t)
                }
            }
            if let cmdVal = sl["command"] {
                guard case .string = cmdVal else {
                    throw HookInstaller.InstallError.notAnObject("statusLine.command")
                }
            }
        }
        return try JSONText(body)
    }

    // MARK: Operations

    public static func status(of text: String?, currentHookPath: String) throws -> InstallStatus {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .notInstalled
        }
        let (_, body) = stripBOM(text)
        if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .notInstalled }
        let doc = try document(body)
        guard let cmdSpan = doc.span([.key("statusLine"), .key("command")]),
              case .string(let cmd) = try doc.value(cmdSpan) else {
            return .notInstalled
        }
        guard let parsed = parseCommand(cmd) else {
            if cmd.contains(marker) { throw StatusLineError.unrecognizedManagedCommand }
            return .notInstalled
        }
        if parsed.hookPath == currentHookPath {
            return .installed(hookPath: parsed.hookPath, downstream: parsed.downstream)
        }
        return .stale(installedPath: parsed.hookPath, downstream: parsed.downstream)
    }

    public static func install(into text: String?, hookPath: String) throws -> String {
        if let text, text.hasPrefix(HookInstaller.bom) {
            return HookInstaller.bom + (try install(into: String(text.dropFirst()), hookPath: hookPath))
        }
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            let cmd = try command(hookPath: hookPath, downstream: nil)
            let fresh = JSONValue.object([
                .init("statusLine", .object([
                    .init("type", .string("command")),
                    .init("command", .string(cmd)),
                ]))
            ])
            return fresh.render() + "\n"
        }

        var doc = try document(text)
        guard doc.root.member("statusLine") != nil else {
            let cmd = try command(hookPath: hookPath, downstream: nil)
            try doc.prependMember([], key: "statusLine", .object([
                .init("type", .string("command")),
                .init("command", .string(cmd)),
            ]))
            return doc.text
        }

        if let cmdSpan = doc.span([.key("statusLine"), .key("command")]),
           case .string(let existingCmd) = try doc.value(cmdSpan) {
            let downstream: String?
            if let parsed = parseCommand(existingCmd) {
                downstream = parsed.downstream
            } else if existingCmd.contains(marker) {
                throw StatusLineError.unrecognizedManagedCommand
            } else {
                guard !existingCmd.isEmpty else { throw StatusLineError.missingExistingCommand }
                downstream = existingCmd
            }
            let desired = try command(hookPath: hookPath, downstream: downstream)
            if existingCmd == desired { return text }
            try doc.replaceValue([.key("statusLine"), .key("command")], .string(desired))
            return doc.text
        } else {
            throw StatusLineError.missingExistingCommand
        }
    }

    public static func uninstall(from text: String) throws -> String {
        if text.hasPrefix(HookInstaller.bom) {
            return HookInstaller.bom + (try uninstall(from: String(text.dropFirst())))
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return text }
        var doc = try document(text)
        guard let cmdSpan = doc.span([.key("statusLine"), .key("command")]),
              case .string(let existingCmd) = try doc.value(cmdSpan) else {
            return text
        }
        guard let parsed = parseCommand(existingCmd) else {
            if existingCmd.contains(marker) { throw StatusLineError.unrecognizedManagedCommand }
            return text
        }
        if let orig = parsed.downstream {
            try doc.replaceValue([.key("statusLine"), .key("command")], .string(orig))
            return doc.text
        }
        if let slSpan = doc.span([.key("statusLine")]),
           slSpan.members.allSatisfy({ $0.key == "type" || $0.key == "command" }) {
            try doc.removeMember([], "statusLine")
        } else {
            try doc.removeMember([.key("statusLine")], "command")
        }
        return doc.text
    }

    public static func planInstall(settingsPath: String, hookPath: String) throws -> HookInstaller.Change {
        let before = try HookInstaller.read(settingsPath)
        return HookInstaller.Change(
            path: settingsPath,
            before: before,
            after: try install(into: before, hookPath: hookPath),
            kind: .install
        )
    }

    public static func planUninstall(settingsPath: String) throws -> HookInstaller.Change {
        let before = try HookInstaller.read(settingsPath)
        let after = try before.map { try uninstall(from: $0) } ?? ""
        return HookInstaller.Change(
            path: settingsPath,
            before: before,
            after: after,
            kind: .uninstall
        )
    }

    public static func apply(_ change: HookInstaller.Change) throws {
        try HookInstaller.apply(change, pristineDirectory: nil)
    }
}
