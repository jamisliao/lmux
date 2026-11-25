import AppKit
import LmuxHooks
import LmuxTerminal
import LmuxSessions
@testable import LmuxUI

@MainActor
func agyCommandChecks(_ r: Report) {
    r.section = "agy command"
    let id = "01a19afa-3664-79f1-b4d9-2fd9b2ca2250"

    // 1. nil argv
    let plain = AgyCommand.resume(argv: nil, sessionID: id)
    r.check("nil argv produces plain agy --resume", plain == "agy --resume \(id)", plain)

    // 2. Preserves safe flags + repeatable --add-dir + path-only --settings
    let safeArgv = [
        "/usr/local/bin/agy", "--model", "gemini-3.8-flash-high", "--mode", "plan",
        "--effort", "high", "--agent", "coder",
        "--add-dir", "/tmp/a", "--add-dir", "/tmp/b space",
        "--project", "/repo", "--sandbox", "--dangerously-skip-permissions",
        "--settings", "/etc/agy/settings.json",
    ]
    let safe = AgyCommand.resume(argv: safeArgv, sessionID: id)
    r.check("preserves safe flags and repeatable --add-dir",
            safe == "/usr/local/bin/agy --model gemini-3.8-flash-high --mode plan --effort high --agent coder --add-dir /tmp/a --add-dir '/tmp/b space' --project /repo --sandbox --dangerously-skip-permissions --settings /etc/agy/settings.json --resume \(id)",
            safe)

    let inlineSettings = AgyCommand.resume(argv: ["agy", "--settings=/path/to/s.json"], sessionID: id)
    r.check("preserves --settings=/path",
            inlineSettings == "agy --settings=/path/to/s.json --resume \(id)",
            inlineSettings)

    // 3. Strips one-shot, remote, unknown, positional, -- trailing, and secret/inline JSON settings
    let dirtyArgv = [
        "agy", "--model", "m1",
        "-p", "prompt", "--print", "--prompt", "hi",
        "-i", "img.png", "-c", "-r", "old-id", "--resume", "old-id", "--conversation", "old-id",
        "--new-project", "--output-format", "json", "--input-format", "text",
        "--json-schema", "{}", "--log-file", "/tmp/l", "--remote-control", "--remote-agent", "x",
        "--api-key", "sk-secret", "--unknown-flag", "val", "positionalPrompt",
        "--settings", #"{"apiKey":"secret"}"#,
        "--settings={\"apiKey\":\"secret\"}",
        "--settings", #" {"k":1}"#,
        "--settings", "[1,2]",
        "--", "--model", "ignored",
        "--settings", // dangling
    ]
    let stripped = AgyCommand.resume(argv: dirtyArgv, sessionID: id)
    r.check("strips one-shot, remote, unknown, inline JSON settings, and -- trailing",
            stripped == "agy --model m1 --resume \(id)",
            stripped)

    // 4. Rejects control chars, validates argv[0] basename, shell-quotes metacharacters
    let ctrl = AgyCommand.resume(argv: ["agy", "--model", "bad\nline"], sessionID: id)
    r.check("control character falls back to plain agy --resume", ctrl == "agy --resume \(id)", ctrl)

    let ansi = AgyCommand.resume(argv: ["agy", "--model", "bad\u{1b}[31m"], sessionID: id)
    r.check("ANSI escape falls back to plain agy --resume", ansi == "agy --resume \(id)", ansi)

    let notAgyExe = AgyCommand.resume(argv: ["/bin/evil", "--model", "m1"], sessionID: id)
    r.check("non-agy argv[0] falls back to plain agy --resume", notAgyExe == "agy --resume \(id)", notAgyExe)

    let meta = AgyCommand.resume(argv: ["agy", "--model", "$(id); rm -rf / 'x'"], sessionID: id)
    r.check("shell metacharacters are single-quoted",
            meta == "agy --model '$(id); rm -rf / '\\''x'\\''' --resume \(id)",
            meta)

    r.check("isResume validates agy --resume <id>",
            AgyCommand.isResume(["agy", "--model", "m1", "--resume", id], session: id)
                && !AgyCommand.isResume(["claude", "--resume", id], session: id)
                && !AgyCommand.isResume(["agy", "--resume", "other"], session: id))

    // 5. LmuxController.resumeCommand for .agy
    r.section = "agy persistence"
    let validSaved = "agy --model m1 --resume \(id)"
    r.check("LmuxController.resumeCommand keeps valid saved .agy command",
            LmuxController.resumeCommand(id, saved: validSaved, agent: .agy) == " agy --model m1 --resume \(id)\n")
    r.check("LmuxController.resumeCommand rejects mismatched session ID",
            LmuxController.resumeCommand(id, saved: "agy --resume 00000000-0000-0000-0000-000000000000", agent: .agy) == " agy --resume \(id)\n")
    r.check("LmuxController.resumeCommand rejects shell injection string",
            LmuxController.resumeCommand(id, saved: "rm -rf / ; agy --resume \(id)", agent: .agy) == " agy --resume \(id)\n")
    r.check("LmuxController.resumeCommand rejects VAR=val prefix",
            LmuxController.resumeCommand(id, saved: "FOO=bar agy --resume \(id)", agent: .agy) == " agy --resume \(id)\n")
    r.check("LmuxController.resumeCommand rejects ANSI escapes",
            LmuxController.resumeCommand(id, saved: "agy --model x\u{1b}[31m --resume \(id)", agent: .agy) == " agy --resume \(id)\n")
    r.check("LmuxController.resumeCommand rejects non-UUID session ID",
            LmuxController.resumeCommand("not-a-uuid; rm -rf /", saved: validSaved, agent: .agy) == nil)

    // 6. HookClient.replayable rejects Antigravity/Gemini credential env vars
    for k in ["GEMINI_API_KEY", "GOOGLE_API_KEY", "ANTIGRAVITY_TOKEN"] {
        r.check("HookClient.replayable rejects \(k)", !HookClient.replayable(k))
    }
}

@MainActor
func agySetupChecks(_ r: Report) {
    r.section = "agy setup"
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("lmux-agy-setup-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    let hooksPath = tmp.appendingPathComponent("hooks.json").path
    let bin1 = "/Applications/lmux.app/Contents/MacOS/lmux-hook"
    let bin2 = "/Applications/lmux-beta.app/Contents/MacOS/lmux-hook"

    do {
        let planIn = try AgyHooksSetup.planInstall(hooksPath: hooksPath, hookBinary: bin1)
        r.check("AgyHooksSetup.planInstall reports changed", planIn.changed)
        try HookInstaller.apply(planIn, pristineDirectory: tmp.appendingPathComponent("pristine"))
        r.check("AgyHooksSetup.isInstalled is true after install", AgyHooksSetup.isInstalled(hooksPath: hooksPath))
        r.check("installedHookIsStale is false for matching binary",
                !AgyHooksSetup.installedHookIsStale(hooksPath: hooksPath, hookBinary: bin1))
        r.check("installedHookIsStale is true when binary path differs",
                AgyHooksSetup.installedHookIsStale(hooksPath: hooksPath, hookBinary: bin2))

        // Corrupt 1 of 6 events to an old path and verify installedHookIsStale detects it
        let text = try String(contentsOfFile: hooksPath, encoding: .utf8)
        let mutated = text.replacingOccurrences(of: bin1 + "' agy Stop", with: bin2 + "' agy Stop")
        try mutated.write(toFile: hooksPath, atomically: true, encoding: .utf8)
        r.check("installedHookIsStale detects when 1 of 6 events is stale",
                AgyHooksSetup.installedHookIsStale(hooksPath: hooksPath, hookBinary: bin1))

        let planOut = try AgyHooksSetup.planUninstall(hooksPath: hooksPath)
        r.check("AgyHooksSetup.planUninstall plans removal", planOut.changed)
    } catch {
        r.check("AgyHooksSetup unexpected error: \(error)", false)
    }
}

@MainActor
func runAgy() async -> Int32 {
    let r = Report()
    agyCommandChecks(r)
    agySetupChecks(r)
    return r.failed == 0 ? 0 : 1
}
