import Foundation
import LmuxHooks

/// The command that resumes an Antigravity (`agy` CLI) session the way it was started:
/// `agy <session flags> --resume <id>`, keeping safe session configuration flags while
/// stripping one-shot, remote, unknown, positional, and inline-secret flags.
enum AgyCommand {
    /// Flags carried over, with whether they take a value.
    static let kept: [String: Bool] = [
        "--model": true,
        "--mode": true,
        "--effort": true,
        "--agent": true,
        "--add-dir": true,
        "--project": true,
        "--sandbox": false,
        "--dangerously-skip-permissions": false,
        "--settings": true,
    ]

    /// Flags dropped with their value (if any): one-shot, remote, other sessions, secrets.
    static let dropped: [String: Bool] = [
        "-p": true, "--print": false, "--prompt": true,
        "-i": true, "-c": false,
        "-r": true, "--resume": true, "--conversation": true,
        "--new-project": false,
        "--output-format": true, "--input-format": true, "--json-schema": true,
        "--log-file": true,
        "--remote-control": false, "--remote-agent": true,
        "--api-key": true,
    ]

    private static func isSafeSettingsPath(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return !trimmed.hasPrefix("{") && !trimmed.hasPrefix("[")
    }

    static func resume(argv: [String]?, sessionID: String?, environment: [String: String] = [:],
                       inherited: [String: String] = ProcessInfo.processInfo.environment) -> String {
        var exe = "agy"
        var kept: [String] = []
        if let argv, let i = argv.firstIndex(where: { ($0 as NSString).lastPathComponent == "agy" }) {
            if argv[i].contains("/") {
                exe = argv[i]
            }
            var j = i + 1
            while j < argv.count {
                let a = argv[j]
                j += 1
                if a == "--" { break }
                guard a.hasPrefix("-"), a.count > 1 else { continue }
                let name = a.split(separator: "=", maxSplits: 1).first.map(String.init) ?? a
                let inline = a.contains("=") && a.hasPrefix("--")
                let takesValue = Self.kept[name] ?? Self.dropped[name] ?? false
                var group = [a]
                if takesValue, !inline {
                    guard j < argv.count else { continue }
                    group.append(argv[j])
                    j += 1
                }
                if name == "--settings" {
                    let val = inline ? String(a.split(separator: "=", maxSplits: 1).last ?? "") : (group.count > 1 ? group[1] : "")
                    if !isSafeSettingsPath(val) { continue }
                }
                if Self.kept[name] != nil { kept += group }
            }
        }
        let tail = sessionID.map { kept + ["--resume", $0] } ?? kept
        if ([exe] + kept).contains(where: ClaudeCommand.hasControlCharacter)
            || environment.contains(where: { ClaudeCommand.hasControlCharacter($0.key) || ClaudeCommand.hasControlCharacter($0.value) }) {
            return (["agy"] + (sessionID.map { ["--resume", $0] } ?? [])).map(ClaudeCommand.shellQuote).joined(separator: " ")
        }
        let assignments = ClaudeCommand.assignments(environment, inherited: inherited)
        return (assignments + ([exe] + tail).map(ClaudeCommand.shellQuote)).joined(separator: " ")
    }

    /// `argv` (a saved command's words) is a command lmux wrote for `session`: `agy … --resume <id>`.
    static func isResume(_ argv: [String], session: String) -> Bool {
        guard ClaudeCommand.isSessionID(session), argv.suffix(2) == ["--resume", session],
              let exe = argv.first, !exe.contains("="),
              (exe as NSString).lastPathComponent == "agy" else { return false }
        return true
    }
}
