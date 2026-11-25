import AppKit
import SwiftUI
import LmuxHooks
import LmuxTerminal
import LmuxSessions
@testable import LmuxUI

// @feature: agy-cli-support.feature
@MainActor
// @scenario: 重啟 lmux 時以安全旗標自動恢復 Antigravity 對話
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

    // 3. Strips one-shot, remote, unknown, positional, -- trailing, and secret/inline JSON/non-path settings
    let dirtyArgv = [
        "agy", "--model", "m1",
        "-p", "prompt", "--print", "print prompt", "--prompt", "hi",
        "-i", "interactive prompt", "--prompt-interactive", "start prompt",
        "-c", "--continue", "-r", "old-id", "--resume", "old-id", "--conversation", "old-id",
        "--print-timeout", "30s", "--disable-slash-commands",
        "--new-project", "--output-format", "json", "--input-format", "text",
        "--json-schema", "{}", "--log-file", "/tmp/l", "--remote-control", "--remote-agent",
        "--api-key", "sk-secret", "--unknown-flag", "val", "positionalPrompt",
        "--settings", #"{"apiKey":"secret"}"#,
        "--settings={\"apiKey\":\"secret\"}",
        "--settings=",
        "--settings", #" {"k":1}"#,
        "--settings", "[1,2]",
        "--settings", "api_key=sk-123",
        "--", "--model", "ignored",
        "--settings", // dangling
    ]
    let stripped = AgyCommand.resume(argv: dirtyArgv, sessionID: id)
    r.check("strips one-shot, remote, unknown, inline/empty/non-path settings, and -- trailing",
            stripped == "agy --model m1 --resume \(id)",
            stripped)

    let remoteSwitch = AgyCommand.resume(argv: ["agy", "--remote-agent", "--model", "m2"], sessionID: id)
    r.check("--remote-agent switch does not swallow --model",
            remoteSwitch == "agy --model m2 --resume \(id)",
            remoteSwitch)

    let printVal = AgyCommand.resume(argv: ["agy", "--print", "--model", "m3", "--effort", "high"], sessionID: id)
    r.check("--print consumes its prompt value without keeping positional flag text",
            printVal == "agy --effort high --resume \(id)",
            printVal)

    let danglingBeforeFlag = AgyCommand.resume(argv: ["agy", "--settings", "--model", "m1"], sessionID: id)
    r.check("drops flag-like value after --settings",
            danglingBeforeFlag == "agy --resume \(id)",
            danglingBeforeFlag)

    // 4. Rejects control chars, validates argv[0] basename, shell-quotes metacharacters
    let ctrl = AgyCommand.resume(argv: ["agy", "--model", "bad\nline"], sessionID: id)
    r.check("control character falls back to plain agy --resume", ctrl == "agy --resume \(id)", ctrl)

    let ansi = AgyCommand.resume(argv: ["agy", "--model", "bad\u{1b}[31m"], sessionID: id)
    r.check("ANSI escape falls back to plain agy --resume", ansi == "agy --resume \(id)", ansi)

    let notAgyExe = AgyCommand.resume(argv: ["/bin/evil", "--model", "m1"], sessionID: id)
    r.check("non-agy argv[0] falls back to plain agy --resume", notAgyExe == "agy --resume \(id)", notAgyExe)

    let embeddedAgyArg = AgyCommand.resume(argv: ["/bin/evil", "/tmp/agy", "--model", "m1"], sessionID: id)
    r.check("non-agy argv[0] with /tmp/agy argument falls back to plain agy --resume",
            embeddedAgyArg == "agy --resume \(id)",
            embeddedAgyArg)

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
// @scenario: 在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態
func agySetupChecks(_ r: Report) {
    r.section = "agy setup"
    let stateDir = URL(fileURLWithPath: env["LMUX_STATE_DIR"]!, isDirectory: true)
    let tmp = stateDir.appendingPathComponent("agy-setup-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)

    if let envPath = env["LMUX_AGY_HOOKS_PATH"], !envPath.isEmpty {
        r.check("AgyHooksSetup.hooksPath respects LMUX_AGY_HOOKS_PATH", AgyHooksSetup.hooksPath() == envPath, AgyHooksSetup.hooksPath())
    }
    r.check("AgyHookInstaller.defaultHooksPath respects LMUX_AGY_HOOKS_PATH",
            AgyHookInstaller.defaultHooksPath(environment: ["LMUX_AGY_HOOKS_PATH": "/tmp/iso-agy.json"]) == "/tmp/iso-agy.json")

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

        // Swapped event commands (PreToolUse <-> Stop) must be detected as both stale and incomplete
        let swapped = text
            .replacingOccurrences(of: "agy PreToolUse;", with: "__TMP_STOP__")
            .replacingOccurrences(of: "agy Stop;", with: "agy PreToolUse;")
            .replacingOccurrences(of: "__TMP_STOP__", with: "agy Stop;")
        let swappedPath = tmp.appendingPathComponent("swapped-hooks.json").path
        try swapped.write(toFile: swappedPath, atomically: true, encoding: .utf8)
        r.check("installedHookIsStale detects swapped event assignments",
                AgyHooksSetup.installedHookIsStale(hooksPath: swappedPath, hookBinary: bin1))
        r.check("AgyHooksSetup.isInstalled rejects swapped event assignments",
                !AgyHooksSetup.isInstalled(hooksPath: swappedPath))

        // Disabled lmux group must report not installed
        let disabled = text.replacingOccurrences(of: "\"lmux\": {", with: "\"lmux\": {\n    \"enabled\": false,")
        let disabledPath = tmp.appendingPathComponent("disabled-hooks.json").path
        try disabled.write(toFile: disabledPath, atomically: true, encoding: .utf8)
        r.check("AgyHooksSetup.isInstalled rejects disabled lmux group",
                !AgyHooksSetup.isInstalled(hooksPath: disabledPath))

        // Agent-specific Move-to-Applications warning & stale-update onboarding continuation
        r.check("moveToApplicationsMessage names the selected agent",
                HooksSetup.moveToApplicationsMessage(for: .agy).contains("Antigravity hooks")
                    && !HooksSetup.moveToApplicationsMessage(for: .agy).contains("Claude Code")
                    && HooksSetup.moveToApplicationsMessage(for: .codex).contains("Codex hooks")
                    && HooksSetup.moveToApplicationsMessage(for: .claude).contains("Claude Code hooks"))
        r.check("onboarding continues to next agent after stale hook update sheet",
                HooksSetup.shouldContinueOnboarding(firstRun: false, update: true)
                    && HooksSetup.shouldContinueOnboarding(firstRun: true, update: false)
                    && !HooksSetup.shouldContinueOnboarding(firstRun: false, update: false))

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

    // 5. Mid-turn PreInvocation(1) preserves pane.lastTool and state; promptSubmitted never triggers Undo toast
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
    pane.lastReturnAt = Date()
    c.promptSubmitted(pane, prompt: "test")
    r.check("promptSubmitted never shows Undo Send toast for .agy", pane.view.overlay.toast == nil)
}

@MainActor
private func resolveHookBinary(from controller: LmuxController) -> String? {
    if let p = controller.paths.hookBinary, FileManager.default.isExecutableFile(atPath: p) { return p }
    let coreBuilt = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // lmux-apptest
        .deletingLastPathComponent() // Sources
        .deletingLastPathComponent() // App
        .deletingLastPathComponent() // repo root
        .appendingPathComponent("Core/.build/debug/lmux-hook").path
    if FileManager.default.isExecutableFile(atPath: coreBuilt) { return coreBuilt }
    return nil
}

@MainActor
// @scenario: 在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態
func agyE2EChecks(_ r: Report, c: LmuxController) async {
    r.section = "agy e2e"
    c.buildMainMenu()
    let appTitles = NSApp.mainMenu?.items.first?.submenu?.items.map(\.title) ?? []
    r.check("Menu contains Install Antigravity Hooks…", appTitles.contains("Install Antigravity Hooks…"))
    r.check("Menu contains Uninstall Antigravity Hooks…", appTitles.contains("Uninstall Antigravity Hooks…"))

    guard let hookBin = resolveHookBinary(from: c) else {
        r.check("lmux-hook binary available for E2E", false)
        return
    }

    // SettingsModel reflects AgyHooksSetup install/uninstall state on isolated hooksPath
    let stateDir = URL(fileURLWithPath: env["LMUX_STATE_DIR"]!, isDirectory: true)
    let isoHooks = (env["LMUX_AGY_HOOKS_PATH"].flatMap { $0.isEmpty ? nil : $0 })
        ?? stateDir.appendingPathComponent("agy-hooks-e2e.json").path
    let foreign = "{\n  \"secret-and-env-guard\": {}\n}\n"
    try? FileManager.default.createDirectory(atPath: (isoHooks as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try? foreign.write(toFile: isoHooks, atomically: true, encoding: .utf8)

    do {
        let ch = try AgyHooksSetup.planInstall(hooksPath: isoHooks, hookBinary: hookBin)
        let diff = HooksSetup.diff(ch)
        r.check("AgyHooksSetup diff adds only lmux group", diff.contains("+\"lmux\"") || diff.contains("+  \"lmux\""))
        let sheetView = HooksSheetView(install: true, diff: diff, settingsPath: isoHooks, cancelTitle: "Not Now", agent: .agy, done: { _ in })
        let sheetHost = NSHostingView(rootView: sheetView)
        sheetHost.frame = NSRect(x: 0, y: 0, width: 480, height: 320)
        sheetHost.layoutSubtreeIfNeeded()
        r.check("HooksSheetView renders non-zero frame for .agy", sheetHost.fittingSize.height > 0)

        let applyErr = c.applyHooksChange(ch, install: true, agent: .agy)
        r.check("applyHooksChange installs Antigravity hooks without error", applyErr == nil, "\(String(describing: applyErr))")
        if env["LMUX_AGY_HOOKS_PATH"] != nil {
            let sm = SettingsModel(controller: c)
            let settingsHost = NSHostingView(rootView: SettingsTabView(tab: .general, model: sm).frame(width: SettingsTabView.width))
            settingsHost.layoutSubtreeIfNeeded()
            r.check("SettingsModel & SettingsTabView reflect agyFound and agyHooksInstalled after install",
                    sm.agyFound && sm.agyHooksInstalled && settingsHost.fittingSize.height > 0)
        }
        let un = try AgyHooksSetup.planUninstall(hooksPath: isoHooks)
        let unErr = c.applyHooksChange(un, install: false, agent: .agy)
        r.check("applyHooksChange uninstalls Antigravity hooks without error", unErr == nil, "\(String(describing: unErr))")
        let afterUninstall = try String(contentsOfFile: isoHooks, encoding: .utf8)
        r.check("AgyHooksSetup uninstall restores foreign hooks.json", afterUninstall == foreign)
        if env["LMUX_AGY_HOOKS_PATH"] != nil {
            let sm = SettingsModel(controller: c)
            r.check("SettingsModel reports agyHooksInstalled == false after uninstall", !sm.agyHooksInstalled)
        }
    } catch {
        r.check("AgyHooksSetup install/uninstall roundtrip failed: \(error)", false)
    }

    // Launch a real fake `agy` foreground process in a pane sending documented Antigravity payloads (no hookEventName) through real `lmux-hook agy <Event>`
    let sid = "01a19afa-3664-79f1-b4d9-2fd9b2ca2250"
    let dir = stateDir.appendingPathComponent("fakeagy", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let agyTranscript = dir.appendingPathComponent("agy-transcript.jsonl").path
    try? "{\"invalid\":true}\n".write(toFile: agyTranscript, atomically: true, encoding: .utf8)

    func jsonPayload(_ extra: [String: Any] = [:]) -> String {
        var o: [String: Any] = [
            "conversationId": sid,
            "transcriptPath": agyTranscript,
            "workspacePaths": ["/tmp"],
        ]
        for (k, v) in extra { o[k] = v }
        return String(decoding: try! JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), as: UTF8.self)
    }

    let steps: [[(String, [String: Any])]] = [
        [
            ("SessionStart", ["modelName": "gemini-3.8-flash-high"]),
            ("PreInvocation", ["invocationNum": 0, "initialNumSteps": 0]),
            ("PreToolUse", ["stepIdx": 1, "toolCall": ["name": "ask_question", "args": ["questions": [["question": "Proceed?"]]]]]),
        ],
        [
            ("PostToolUse", ["stepIdx": 1, "toolCall": ["name": "ask_question"]]),
            ("PreInvocation", ["invocationNum": 1, "initialNumSteps": 2]),
            ("Stop", ["executionNum": 1, "terminationReason": "NO_TOOL_CALL", "fullyIdle": true]),
        ],
    ]
    for (i, step) in steps.enumerated() {
        var stepScript = "#!/bin/sh\n"
        for (j, (ev, extra)) in step.enumerated() {
            let f = dir.appendingPathComponent("\(i)-\(j)-\(ev).json")
            try? jsonPayload(extra).write(to: f, atomically: true, encoding: .utf8)
            stepScript += "'\(hookBin)' agy \(ev) < '\(f.path)' > /dev/null\n"
        }
        let sFile = dir.appendingPathComponent("step\(i).sh")
        try? stepScript.write(to: sFile, atomically: true, encoding: .utf8)
        chmod(sFile.path, 0o755)
    }
    let fakeAgySrc = dir.appendingPathComponent("fakeAgy.c")
    let fakeAgy = dir.appendingPathComponent("agy")
    let cSource = """
    #include <limits.h>
    #include <stdio.h>
    #include <stdlib.h>
    #include <unistd.h>
    int main(void) {
        const char *dir = getenv("FAKE_AGY_DIR");
        if (!dir) return 1;
        char s0[PATH_MAX], s1[PATH_MAX], go1[PATH_MAX];
        snprintf(s0, sizeof(s0), "'%s/step0.sh'", dir);
        snprintf(s1, sizeof(s1), "'%s/step1.sh'", dir);
        snprintf(go1, sizeof(go1), "%s/go1", dir);
        system(s0);
        while (access(go1, F_OK) != 0) usleep(50000);
        system(s1);
        for (;;) sleep(1000);
        return 0;
    }
    """
    try? cSource.write(to: fakeAgySrc, atomically: true, encoding: .utf8)
    let cc = Process()
    cc.executableURL = URL(fileURLWithPath: "/usr/bin/cc")
    cc.arguments = [fakeAgySrc.path, "-o", fakeAgy.path]
    try? cc.run()
    cc.waitUntilExit()
    r.check("compiled fake agy binary", cc.terminationStatus == 0 && FileManager.default.isExecutableFile(atPath: fakeAgy.path))

    let launcher = dir.appendingPathComponent("launch.sh")
    try? "#!/bin/bash\nset -m\nexport FAKE_AGY_DIR='\(dir.path)'\n'\(fakeAgy.path)' --model gemini-3.8-flash-high --mode plan -p 'one shot' --settings '{\"apiKey\":\"x\"}'\n"
        .write(to: launcher, atomically: true, encoding: .utf8)
    chmod(launcher.path, 0o755)

    let posted0 = c.notifier.postedCount
    let ws = c.newWorkspace(select: false, program: launcher.path)
    let pane = ws.panes[0]

    r.check("real lmux-hook agy binds pane via socket + LMUX_PANE_NONCE",
            await waitFor(5) { pane.claudeSessionID == sid } && pane.agentKind == .agy,
            "\(pane.claudeSessionID ?? "nil") \(pane.agentKind)")
    r.check("ask_question enters needsInput(.question) and posts Antigravity notification",
            await waitFor(5) { pane.needsInput }
                && c.notifier.postedCount == posted0 + 1
                && c.notifier.posted.last?.body == "Needs input · Antigravity has a question",
            c.notifier.posted.last?.body ?? "nil")
    r.check("captureAgyResumeCommand captures real argv and strips one-shot/secret flags",
            pane.resumeCommand == "\(fakeAgy.path) --model gemini-3.8-flash-high --mode plan --resume \(sid)",
            pane.resumeCommand ?? "nil")
    r.check("runningProcess returns Antigravity for ⌘W prompt",
            await waitFor(5) { c.runningProcess(pane) == "Antigravity" },
            c.runningProcess(pane) ?? "nil")
    c.requestClosePane(pane)
    let cardMsg = pane.view.overlay.card?.message.stringValue ?? ""
    r.check("⌘W close confirmation card names Antigravity",
            pane.view.overlay.card != nil && cardMsg.contains("Close this pane? Antigravity is still running."),
            cardMsg)
    pane.view.overlay.card?.cancel.performClick()
    r.check("foregroundName is Antigravity", ClaudeProcess.foregroundName(pane) == "Antigravity")
    r.check("pane headerTitles reports Antigravity",
            ws.headerTitles(running: ClaudeProcess.foregroundName)[pane.id] == "Antigravity")
    let waitingTelem = c.model.telemetryStore!.display(for: pane)
    let tracePres = InspectorTraceView.presentation(for: waitingTelem)
    let traceHost = NSHostingView(rootView: InspectorTraceView(display: waitingTelem))
    traceHost.frame = NSRect(x: 0, y: 0, width: 320, height: 420)
    traceHost.layoutSubtreeIfNeeded()
    r.check("Rendered InspectorTraceView displays active Antigravity model and tool",
            tracePres.hasActiveAgent && tracePres.modelName == "gemini-3.8-flash-high"
                && tracePres.toolCalls.last?.name == "ask_question" && traceHost.fittingSize.height > 0)
    let waitingFooter = WindowFooterView.presentation(telemetry: waitingTelem, git: nil)
    r.check("WindowFooterView.presentation reflects waiting (needsInput) state from selected pane",
            { if case .needsInput = waitingFooter.agentState { return waitingFooter.statusText != nil }; return false }())
    let failedTelem = PaneTelemetryDisplay(
        model: "gemini-3.8-flash-high", turnCount: 1,
        toolCalls: [ToolCallEntry(id: "i1", name: "run_command", category: .bash, argument: "ls", status: .interrupted, startedAtNanos: 0)],
        isActiveAgent: false, agentDisplay: .failed("rate_limit")
    )
    let failedFooter = WindowFooterView.presentation(telemetry: failedTelem, git: nil)
    r.check("WindowFooterView.presentation reflects failed pane state and interrupted tool prefix",
            failedFooter.agentState == .failed("rate_limit")
                && failedFooter.statusText == "rate_limit"
                && failedFooter.latestToolText == "⏹ run_command")
    r.check("AgentTelemetryStore emits model from SessionStart (or antigravity fallback)",
            c.model.telemetryStore?.display(for: pane).model == "gemini-3.8-flash-high",
            c.model.telemetryStore?.display(for: pane).model ?? "nil")

    pane.hookModel = nil
    r.check("AgentTelemetryStore emits antigravity fallback when hookModel is nil",
            c.model.telemetryStore?.display(for: pane).model == "antigravity",
            c.model.telemetryStore?.display(for: pane).model ?? "nil")

    try? "".write(to: dir.appendingPathComponent("go1"), atomically: true, encoding: .utf8)
    r.check("Stop(NO_TOOL_CALL) finishes turn and posts Done notification",
            await waitFor(5) { pane.agent.state == .done }
                && c.notifier.postedCount == posted0 + 2
                && c.notifier.posted.last?.body == "Done",
            "\(pane.agent.state) \(c.notifier.posted.last?.body ?? "nil")")

    // Claude-only actions & TranscriptCache disabled for .agy
    let rewindOut = await c.rewind(pane, turnUuid: "t1", mode: .remove)
    let isClaudeOnly: Bool = {
        if case .failed(let msg) = rewindOut { return msg == "rewind is Claude Code only" }
        return false
    }()
    r.check("rewind is refused for .agy", isClaudeOnly)
    let turns = await c.loadTurns(pane)
    r.check("loadTurns returns empty for .agy", turns.isEmpty)
    let askCtx = await AskContextBuilder.build(for: pane, transcripts: c.transcripts, activeGitSnapshot: nil)
    r.check("AskContextBuilder skips TranscriptCache for .agy",
            askCtx.sessionTitle == nil && askCtx.recentTurns.isEmpty)

    // Save layout for --agy-restore
    c.saveNow()
    let expect: [String: String] = ["pane": pane.id, "session": sid, "resume": pane.resumeCommand ?? ""]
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
// @scenario: 重啟 lmux 時以安全旗標自動恢復 Antigravity 對話
func runAgyRestore() async -> Int32 {
    let r = Report()
    r.section = "agy restore"
    let stateDir = URL(fileURLWithPath: env["LMUX_STATE_DIR"]!, isDirectory: true)
    guard let data = try? Data(contentsOf: stateDir.appendingPathComponent("agy-expect.json")),
          let exp = try? JSONSerialization.jsonObject(with: data) as? [String: String],
          let paneID = exp["pane"], let sid = exp["session"], let resume = exp["resume"], !resume.isEmpty else {
        r.check("agy-expect.json present", false)
        return 1
    }
    // makeController() already calls c.start() -> restoreLayout(); do NOT call restoreLayout() twice.
    let c = makeController()
    let pane = c.pane(id: paneID)
    r.check("restored pane has agentKind == .agy and session ID",
            pane?.agentKind == .agy && pane?.claudeSessionID == sid,
            "\(String(describing: pane?.agentKind)) \(pane?.claudeSessionID ?? "nil")")
    let rebuilt = LmuxController.resumeCommand(pane?.claudeSessionID, saved: pane?.resumeCommand, agent: pane?.agentKind ?? .claude)
    r.check("rebuilt resume command preserves safe flags and --resume <id>",
            rebuilt == " \(resume)\n",
            rebuilt ?? "nil")
    if env["LMUX_SINK_DIR"] != nil {
        r.check("restored shell typed captured agy --resume command",
                await sinks.wait(paneID, contains: resume, timeout: 5),
                sinks.text(paneID))
    }
    return finish(r, c)
}
