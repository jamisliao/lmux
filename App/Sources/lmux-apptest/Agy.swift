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
func agyRuntimeAndSecurityChecks(_ r: Report, c: LmuxController) async {
    r.section = "agy runtime & security"
    let ws = c.newWorkspace()
    let pane = ws.focusedPane!
    _ = await waitFor(5) { pane.surface != nil && pane.foregroundPID > 0 }
    let fg = pane.foregroundPID

    func makeAgyEvent(_ name: String, session: String = "01a19afa-3664-79f1-b4d9-2fd9b2ca2250",
                      token: String? = nil, pgid: Int32? = nil, ancestors: [Int32] = [],
                      extra: [String: Any] = [:]) -> HookEvent {
        var payload: [String: Any] = ["hookEventName": name, "conversationId": session, "cwd": "/tmp"]
        for (k, v) in extra { payload[k] = v }
        var e = try! HookEvent(paneID: pane.id, payload: payload)
        e.agent = .agy
        e.paneToken = token
        e.claudePGID = pgid
        e.claudeAncestorGroups = ancestors
        return e
    }

    // 1. Missing or mismatched LMUX_PANE_NONCE is dropped by handleSocketHook
    c.handleSocketHook(makeAgyEvent("SessionStart", token: nil))
    r.check("handleSocketHook drops .agy event with missing paneToken", pane.claudeSessionID == nil)

    c.handleSocketHook(makeAgyEvent("SessionStart", token: "wrong-nonce"))
    r.check("handleSocketHook drops .agy event with mismatched paneToken", pane.claudeSessionID == nil)

    // 2. Valid handleHook binds session
    c.handleHook(makeAgyEvent("SessionStart", pgid: fg))
    r.check("handleHook binds .agy session",
            pane.claudeSessionID == "01a19afa-3664-79f1-b4d9-2fd9b2ca2250" && pane.agentKind == .agy)

    // 3. Nested agy (different PGID with fg in ancestorGroups) is rejected by acceptHook
    let nested = makeAgyEvent("PreInvocation", session: "nested-session",
                              pgid: fg + 100, ancestors: [fg], extra: ["invocationNum": 0])
    r.check("acceptHook rejects nested agy process", !c.acceptHook(pane, nested))

    // 4. Foreign PGID for a different session is rejected by acceptHook
    let foreign = makeAgyEvent("PreInvocation", session: "foreign-session",
                               pgid: fg + 200, ancestors: [fg + 199], extra: ["invocationNum": 0])
    r.check("acceptHook rejects foreign PGID for a different session", !c.acceptHook(pane, foreign))

    // 5. Mid-turn PreInvocation(1) preserves pane.lastTool and state
    c.handleHook(makeAgyEvent("PreInvocation", pgid: fg, extra: ["invocationNum": 0]))
    c.handleHook(makeAgyEvent("PreToolUse", pgid: fg,
                              extra: ["toolCall": ["id": "t1", "name": "run_command", "args": ["CommandLine": "ls"]]]))
    r.check("PreToolUse sets lastTool", pane.lastTool == "run_command · ls", pane.lastTool ?? "nil")
    c.handleHook(makeAgyEvent("PostToolUse", pgid: fg,
                              extra: ["toolCall": ["id": "t1", "name": "run_command"]]))
    c.handleHook(makeAgyEvent("PreInvocation", pgid: fg, extra: ["invocationNum": 1]))
    r.check("mid-turn PreInvocation(1) preserves lastTool and running state",
            pane.agent.state == .running && pane.lastTool == "run_command · ls",
            "\(pane.agent.state) / \(pane.lastTool ?? "nil")")
}

@MainActor
func agyE2EChecks(_ r: Report, c: LmuxController) async {
    r.section = "agy e2e"
    c.buildMainMenu()
    let appTitles = NSApp.mainMenu?.items.first?.submenu?.items.map(\.title) ?? []
    r.check("Menu contains Install Antigravity Hooks…", appTitles.contains("Install Antigravity Hooks…"))
    r.check("Menu contains Uninstall Antigravity Hooks…", appTitles.contains("Uninstall Antigravity Hooks…"))

    // Plan install diff on isolated temp hooks.json preserves foreign groups
    let stateDir = URL(fileURLWithPath: env["LMUX_STATE_DIR"]!, isDirectory: true)
    let tmp = stateDir.appendingPathComponent("agy-e2e-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    let hooksFile = tmp.appendingPathComponent("hooks.json").path
    let foreign = "{\n  \"secret-and-env-guard\": {}\n}\n"
    try? foreign.write(toFile: hooksFile, atomically: true, encoding: .utf8)
    if let ch = try? AgyHooksSetup.planInstall(hooksPath: hooksFile, hookBinary: "/Applications/lmux.app/Contents/MacOS/lmux-hook") {
        let diff = HooksSetup.diff(ch)
        r.check("AgyHooksSetup diff adds only lmux group", diff.contains("+\"lmux\"") || diff.contains("+  \"lmux\""))
    } else {
        r.check("AgyHooksSetup.planInstall succeeded", false)
    }

    let ws = c.newWorkspace()
    let pane = ws.focusedPane!
    _ = await waitFor(5) { pane.surface != nil && pane.foregroundPID > 0 }
    let sid = "01a19afa-3664-79f1-b4d9-2fd9b2ca2250"

    func send(_ name: String, _ extra: [String: Any] = [:]) {
        var payload: [String: Any] = [
            "hookEventName": name,
            "conversationId": sid,
            "transcriptPath": "/tmp/fake-agy-transcript.jsonl",
            "cwd": "/tmp",
        ]
        for (k, v) in extra { payload[k] = v }
        var e = try! HookEvent(paneID: pane.id, payload: payload)
        e.agent = .agy
        e.claudePGID = pane.foregroundPID
        c.handleHook(e)
    }

    send("SessionStart")
    r.check("foregroundName is Antigravity", ClaudeProcess.foregroundName(pane) == "Antigravity")
    r.check("describe(.question) says Antigravity has a question",
            LmuxController.describe(.question, agent: pane.agentKind) == "Antigravity has a question")
    r.check("body(.needsInput(.question)) says Antigravity has a question",
            LmuxController.body(.needsInput(.question, message: nil), agent: pane.agentKind) == "Needs input · Antigravity has a question")
    r.check("AgentTelemetryStore emits antigravity model label",
            c.model.telemetryStore?.display(for: pane).model == "antigravity",
            c.model.telemetryStore?.display(for: pane).model ?? "nil")

    // Claude-only actions disabled for .agy
    let rewindOut = await c.rewind(pane, turnUuid: "t1", mode: .remove)
    let isClaudeOnly: Bool = {
        if case .failed(let msg) = rewindOut { return msg == "rewind is Claude Code only" }
        return false
    }()
    r.check("rewind is refused for .agy", isClaudeOnly)
    let turns = await c.loadTurns(pane)
    r.check("loadTurns returns empty for .agy", turns.isEmpty)

    // Save layout for --agy-restore
    pane.resumeCommand = AgyCommand.resume(argv: ["agy", "--model", "gemini-3.8-flash-high"], sessionID: sid)
    c.saveNow()
    let expect = ["session": sid]
    if let data = try? JSONSerialization.data(withJSONObject: expect) {
        try? data.write(to: stateDir.appendingPathComponent("agy-expect.json"))
    }
}

@MainActor
func runAgy() async -> Int32 {
    let r = Report()
    agyCommandChecks(r)
    agySetupChecks(r)
    let c = makeController()
    await agyRuntimeAndSecurityChecks(r, c: c)
    await agyE2EChecks(r, c: c)
    return finish(r, c)
}

@MainActor
func runAgyRestore() async -> Int32 {
    let r = Report()
    r.section = "agy restore"
    let stateDir = URL(fileURLWithPath: env["LMUX_STATE_DIR"]!, isDirectory: true)
    guard let data = try? Data(contentsOf: stateDir.appendingPathComponent("agy-expect.json")),
          let exp = try? JSONSerialization.jsonObject(with: data) as? [String: String],
          let sid = exp["session"] else {
        r.check("agy-expect.json present", false)
        return 1
    }
    let c = makeController()
    let restored = c.restoreLayout()
    r.check("restoreLayout succeeded", restored)
    let pane = c.model.workspaces.flatMap(\.panes).last
    r.check("restored pane has agentKind == .agy and session ID",
            pane?.agentKind == .agy && pane?.claudeSessionID == sid)
    let cmd = LmuxController.resumeCommand(pane?.claudeSessionID, saved: pane?.resumeCommand, agent: pane?.agentKind ?? .claude)
    r.check("restored resume command uses agy --resume <id>",
            cmd == " agy --model gemini-3.8-flash-high --resume \(sid)\n",
            cmd ?? "nil")
    return finish(r, c)
}
