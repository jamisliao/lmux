// @feature: session-command-dock.feature
// @scenario: 從 Beat Handoff 複製完整的下一步指令
// @scenario: 單筆待確認指令點一次底部玻璃膠囊即貼回來源 session 並停在草稿
// @scenario: 多筆待確認指令開啟清單並從卡片直接貼入
// @scenario: 保留既有草稿或輸入狀態無法確認時提供複製
import AppKit
import Darwin
import LmuxHooks
import LmuxTerminal
import LmuxTranscript
@testable import LmuxUI

/// Controlled PTY fixture: prints a Claude-like screen (or custom screen files) to the Ghostty
/// surface, records all raw bytes written to PTY stdin (splitting bracketed paste vs Enter),
/// and updates a marker file only when `\r` or `\n` is received outside a paste payload.
private func makeDraftPTYFixtureScript(dir: URL) -> URL {
    let script = dir.appendingPathComponent("draft-pty.py")
    let code = """
    #!/usr/bin/env python3
    import os, sys, tty, termios, fcntl, select

    control_dir = sys.argv[1]
    bytes_log = os.path.join(control_dir, "pty_bytes.bin")
    enter_flag = os.path.join(control_dir, "entered.txt")
    pid_file = os.path.join(control_dir, "pid.txt")
    screen_cmd = os.path.join(control_dir, "screen.txt")

    with open(pid_file, "w") as f:
        f.write(f"{os.getpid()} {os.getpgrp()}\\n")

    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    tty.setraw(fd)

    def render(text):
        normalized = text.replace("\\r\\n", "\\n").replace("\\n", "\\r\\n")
        sys.stdout.write("\\x1b[2J\\x1b[H" + normalized)
        sys.stdout.flush()

    last_screen = None
    if os.path.exists(screen_cmd):
        last_screen = open(screen_cmd).read()
        render(last_screen)

    in_paste = False
    buf = b""
    try:
        while True:
            if os.path.exists(screen_cmd):
                cur = open(screen_cmd).read()
                if cur != last_screen:
                    last_screen = cur
                    render(cur)
            r, _, _ = select.select([fd], [], [], 0.05)
            if fd in r:
                chunk = os.read(fd, 4096)
                if not chunk:
                    break
                with open(bytes_log, "ab") as f:
                    f.write(chunk)
                    f.flush()
                buf += chunk
                # Strip bracketed paste sequences before checking for Enter outside paste.
                clean = buf
                while b"\\x1b[200~" in clean and b"\\x1b[201~" in clean:
                    a = clean.index(b"\\x1b[200~")
                    b_idx = clean.index(b"\\x1b[201~", a) + 6
                    clean = clean[:a] + clean[b_idx:]
                if b"\\x1b[200~" not in clean:
                    if b"\\r" in clean or b"\\n" in clean:
                        with open(enter_flag, "w") as ef:
                            ef.write("ENTERED\\n")
                            ef.flush()
                    buf = b""
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
    """
    try? Data(code.utf8).write(to: script)
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    return script
}

private func blankClaudeScreen() -> String {
    let rule = String(repeating: "─", count: 40)
    return "\r\n\(rule)\r\n❯ \r\n\(rule)\r\n"
}

private func writeFixtureScreen(_ text: String, dir: URL) {
    let url = dir.appendingPathComponent("screen.txt")
    try? Data(text.utf8).write(to: url)
}

private func ptyBytes(in dir: URL) -> Data {
    (try? Data(contentsOf: dir.appendingPathComponent("pty_bytes.bin"))) ?? Data()
}

private func clearPTYLog(in dir: URL) {
    try? Data().write(to: dir.appendingPathComponent("pty_bytes.bin"))
    try? FileManager.default.removeItem(at: dir.appendingPathComponent("entered.txt"))
}

@MainActor
private func setupClaudeFixturePane(
    controller: LmuxController,
    fixtureDir: URL,
    sessionID: String = "sess-draft"
) async -> (pane: Pane, otherPane: Pane?, inspectorShell: SurfaceView?)? {
    try? FileManager.default.createDirectory(at: fixtureDir, withIntermediateDirectories: true)
    writeFixtureScreen(blankClaudeScreen(), dir: fixtureDir)
    let script = makeDraftPTYFixtureScript(dir: fixtureDir)

    guard let ws = controller.model.selected, let pane = ws.focusedPane else { return nil }
    let otherPane = controller.split(pane, .right)
    if let otherPane { _ = await sinks.waitReady(otherPane.id) }

    controller.openInspectorTerminal(in: ws, command: "/bin/sh")
    controller.showInspectorTab(.terminal)
    let inspectorShell = ws.inspectorTerminal
    if let inspectorShell {
        _ = await waitFor(3) { inspectorShell.foregroundPID > 0 }
    }
    controller.showInspectorTab(.preview)
    controller.focusCurrent()

    let claudeTab = controller.newTab(pane, program: "/usr/bin/python3 \(script.path) \(fixtureDir.path)")
    guard let claudeTab else { return nil }

    let pidFile = fixtureDir.appendingPathComponent("pid.txt")
    let started = await waitFor(5) {
        (try? String(contentsOf: pidFile, encoding: .utf8))?.contains(" ") == true
    }
    guard started,
          let pidLine = try? String(contentsOf: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
          let pid = pidLine.split(separator: " ").first.flatMap({ Int32($0) }),
          let pgid = pidLine.split(separator: " ").last.flatMap({ pid_t($0) }) else {
        return nil
    }

    _ = await waitFor(4) {
        LmuxController.idleBox(controller.screenRows(claudeTab)) == [""]
    }

    let tpURL = fixtureDir.appendingPathComponent("claude.jsonl")
    try? Data().write(to: tpURL)
    let origin = HookClient.Origin(pid: pid, pgid: pgid, ancestorGroups: [])
    _ = sendHook(
        pane: claudeTab.id,
        hook("SessionStart", session: sessionID, "\"source\":\"startup\",\"transcript_path\":\"\(tpURL.path)\""),
        from: origin
    )
    _ = await waitFor { claudeTab.claudeSessionID == sessionID }
    return (claudeTab, otherPane, inspectorShell)
}

@MainActor
private func makeDraftItem(
    pane: Pane,
    command: String,
    kind: CommandHandoff.Kind = .marked,
    index: Int = 0
) -> SessionCommandItem {
    let source = SessionCommandSourceKey(
        paneID: pane.id,
        sessionID: pane.claudeSessionID ?? "sess-draft",
        transcriptPath: pane.transcriptPath ?? "/tmp/t.jsonl",
        generation: pane.commandHandoffs.generation
    )
    return SessionCommandItem(
        id: "\(pane.id):\(source.generation):\(pane.commandHandoffs.turnGeneration):\(index)",
        handoff: CommandHandoff(command: command, sourceText: command, kind: kind),
        source: source,
        turnUUID: "u-draft-\(index)",
        turnIndex: 1,
        turnGeneration: pane.commandHandoffs.turnGeneration,
        replyVersion: pane.commandHandoffs.replyVersion ?? "v1"
    )
}

@MainActor
func runSessionCommandDockDraft() async -> Int32 {
    let report = Report()
    report.section = "session-command-dock/draft"
    let controller = makeSessionCommandDockController()
    controller.pasteboard = NSPasteboard(name: NSPasteboard.Name("lmux-apptest-draft-\(getpid())"))
    let fixtureDir = paths.stateDir.appendingPathComponent("draft-fixture", isDirectory: true)

    guard let setup = await setupClaudeFixturePane(controller: controller, fixtureDir: fixtureDir) else {
        report.check("controlled PTY fixture started", false)
        return finish(report, controller)
    }
    let pane = setup.pane
    pane.commandHandoffs.replyVersion = "v1"

    // 1. Single-line draft adds exactly one `! ` prefix and does not execute before Enter.
    let item1 = makeDraftItem(pane: pane, command: "echo hello-dock", kind: .marked, index: 1)
    pane.commandHandoffs.items = [item1]
    clearPTYLog(in: fixtureDir)

    let res1 = controller.deliverCommandHandoff(item1, on: pane)
    report.check("single-line command pastes with single '! ' prefix",
                 res1 == .pasted("! echo hello-dock"),
                 "res=\(res1) rows=\(controller.screenRows(pane).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })")
    let received1 = await waitFor(2) {
        String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("! echo hello-dock")
    }
    let bytes1 = String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self)
    report.check("PTY received exact pasted draft without newline/CR",
                 received1 && !bytes1.contains("\r") && !bytes1.contains("\n"))
    report.check("fixture did not execute before Enter",
                 !FileManager.default.fileExists(atPath: fixtureDir.appendingPathComponent("entered.txt").path))
    if let other = setup.otherPane {
        report.check("other central pane received 0 bytes", sinks.bytes(other.id).isEmpty)
    }
    if let insp = setup.inspectorShell {
        report.check("Inspector shell received 0 bytes", !insp.screenText(rows: 20).contains("hello-dock"))
    }

    // 2. Rapid repeat click (same item or another item) while awaiting confirmation sends zero duplicate bytes.
    let beforeRepeat = ptyBytes(in: fixtureDir).count
    let resRepeat = controller.deliverCommandHandoff(item1, on: pane)
    let itemSecond = makeDraftItem(pane: pane, command: "echo second-item", kind: .marked, index: 1)
    pane.commandHandoffs.items = [item1, itemSecond]
    let resSecond = controller.deliverCommandHandoff(itemSecond, on: pane)
    await sleepMs(100)
    report.check("repeat click while awaiting draft confirmation is deduped",
                 resRepeat == .ignoredStale && resSecond == .ignoredStale && ptyBytes(in: fixtureDir).count == beforeRepeat)

    // 3. Manual Enter triggers fixture execution confirmation.
    await type("\r", window: controller.window)
    let entered = await waitFor(2) {
        FileManager.default.fileExists(atPath: fixtureDir.appendingPathComponent("entered.txt").path)
    }
    report.check("manual Enter confirms execution in fixture", entered)

    // 4. Existing `!` prefix is normalized to a single `! ` prefix (after Enter completes the prior draft).
    controller.pendingCommandDraft[pane.id] = nil
    writeFixtureScreen(blankClaudeScreen(), dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleBox(controller.screenRows(pane)) == [""] }
    clearPTYLog(in: fixtureDir)
    let itemBang = makeDraftItem(pane: pane, command: "!  pwd", kind: .legacy, index: 2)
    pane.commandHandoffs.items = [itemBang]
    let resBang = controller.deliverCommandHandoff(itemBang, on: pane)
    report.check("existing '!' prefix normalizes to single '! '", resBang == .pasted("! pwd"))

    return finish(report, controller)
}

@MainActor
func runSessionCommandDockCopyFallback() async -> Int32 {
    let report = Report()
    report.section = "session-command-dock/copy-fallback"
    let controller = makeSessionCommandDockController()
    controller.pasteboard = NSPasteboard(name: NSPasteboard.Name("lmux-apptest-copy-\(getpid())"))
    let fixtureDir = paths.stateDir.appendingPathComponent("copy-fixture", isDirectory: true)

    guard let setup = await setupClaudeFixturePane(controller: controller, fixtureDir: fixtureDir) else {
        report.check("controlled PTY fixture started", false)
        return finish(report, controller)
    }
    let pane = setup.pane
    pane.commandHandoffs.replyVersion = "v1"

    func checkCopyOnly(_ label: String, item: SessionCommandItem, expectedClipboard: String) async {
        clearPTYLog(in: fixtureDir)
        controller.pasteboard.clearContents()
        let result = controller.deliverCommandHandoff(item, on: pane)
        await sleepMs(80)
        let bytes = ptyBytes(in: fixtureDir)
        let clip = controller.pasteboard.string(forType: .string)
        report.check(label,
                     result == .copyOnly(expectedClipboard) && bytes.isEmpty && clip == expectedClipboard,
                     "res=\(result) bytes=\(bytes.count) clip=\(clip ?? "nil")")
    }

    // 1. `.beatNext` and `.ambiguous` on a completely paste-ready blank Claude input box -> `.copyOnly`, 0 PTY bytes, exact clipboard.
    let beatCmd = "/beat:apply 2026-12-03-capacity-busy fix-from-verify"
    let beatItem = makeDraftItem(pane: pane, command: beatCmd, kind: .beatNext, index: 1)
    pane.commandHandoffs.items = [beatItem]
    await checkCopyOnly(".beatNext returns copyOnly with 0 PTY bytes and exact clipboard", item: beatItem, expectedClipboard: beatCmd)

    let ambItem = makeDraftItem(pane: pane, command: "cargo build", kind: .ambiguous, index: 2)
    pane.commandHandoffs.items = [ambItem]
    await checkCopyOnly(".ambiguous returns copyOnly with 0 PTY bytes and exact clipboard", item: ambItem, expectedClipboard: "cargo build")

    // 2. Whitespace-only, bang-only, multiline, CR, ESC, C0/C1/Unicode-separator/bidi control chars.
    for (idx, payload) in [
        ("whitespace-only", "   "),
        ("bang-only", "!"),
        ("bang-spaces", "!   "),
        ("multiline", "echo line1\necho line2"),
        ("CR", "echo a\recho b"),
        ("ESC", "echo \u{1B}[31mred"),
        ("control-char", "echo \u{07}bell"),
        ("c1-csi", "echo \u{009B}31mred"),
        ("unicode-line-sep", "echo a\u{2028}b"),
        ("bidi-override", "echo \u{202E}spoof"),
    ].enumerated() {
        let item = makeDraftItem(pane: pane, command: payload.1, kind: .marked, index: 10 + idx)
        pane.commandHandoffs.items = [item]
        await checkCopyOnly("\(payload.0) returns copyOnly with 0 PTY bytes", item: item, expectedClipboard: payload.1)
    }

    // Normal single-line item used for screen/foreground checks below.
    let normalCmd = "git status --short"
    let normalItem = makeDraftItem(pane: pane, command: normalCmd, kind: .marked, index: 20)
    pane.commandHandoffs.items = [normalItem]

    // 3. Existing draft in input box -> copyOnly.
    let rule = String(repeating: "─", count: 40)
    writeFixtureScreen("\r\n\(rule)\r\n❯ existing draft\r\n\(rule)\r\n", dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleInput(controller.screenRows(pane)) == "existing draft" }
    await checkCopyOnly("existing draft triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)

    // 4. Permission menu / dialog on screen -> copyOnly.
    writeFixtureScreen("\r\nAllow Bash?\r\n❯ 1. Yes\r\n  2. No\r\nEnter to confirm · Esc to cancel\r\n", dir: fixtureDir)
    _ = await waitFor(2) { controller.screenRows(pane).contains { $0.contains("1. Yes") } }
    await checkCopyOnly("permission menu triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)

    // 5. Queued prompts notice -> copyOnly.
    writeFixtureScreen("\r\n\(rule)\r\n❯ \r\n\(rule)\r\nPress up to edit queued messages\r\n", dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.queuedPrompts(controller.screenRows(pane)) }
    await checkCopyOnly("queued prompts notice triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)

    // 6. Incomplete / unrecognizable input box (missing bottom rule) -> copyOnly.
    writeFixtureScreen("\r\n\(rule)\r\n❯ \r\n", dir: fixtureDir)
    _ = await waitFor(2) { controller.screenRows(pane).filter { TurnLocator.isRule($0) }.count == 1 }
    await checkCopyOnly("incomplete input box triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)

    // 7. Scrolled away from live bottom -> copyOnly.
    let scrollLines = (1...100).map { "history line \($0)" }.joined(separator: "\r\n") + "\r\n" + blankClaudeScreen()
    writeFixtureScreen(scrollLines, dir: fixtureDir)
    _ = await waitFor(3) {
        (pane.surface?.scrollbar.map { $0.total > $0.len } ?? false) && LmuxController.idleBox(controller.screenRows(pane)) == [""]
    }
    _ = pane.surface?.performBindingAction("scroll_page_up")
    _ = await waitFor(2) { pane.surface?.isScrolledToBottom == false }
    await checkCopyOnly("scrolled off live screen triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)
    _ = pane.surface?.performBindingAction("scroll_to_bottom")
    _ = await waitFor(2) { pane.surface?.isScrolledToBottom == true }

    // 8. Foreground switched away from Claude (claudePID doesn't match foreground) -> copyOnly.
    let savedClaudePID = pane.claudePID
    pane.claudePID = 999_999
    await checkCopyOnly("foreground mismatch triggers copyOnly", item: normalItem, expectedClipboard: normalCmd)
    pane.claudePID = savedClaudePID

    // 9. Stale item after source switched -> ignoredStale, 0 PTY bytes.
    clearPTYLog(in: fixtureDir)
    _ = sendHook(pane: pane.id, hook("SessionStart", session: "sess-newer", "\"source\":\"startup\""))
    _ = await waitFor { pane.claudeSessionID == "sess-newer" }
    let staleRes = controller.deliverCommandHandoff(normalItem, on: pane)
    await sleepMs(80)
    report.check("stale item after source switch is ignored with 0 PTY bytes",
                 staleRes == .ignoredStale && ptyBytes(in: fixtureDir).isEmpty)

    return finish(report, controller)
}

@MainActor
private func sendPanelKey(code: UInt16, chars: String, mods: NSEvent.ModifierFlags = [], window: NSWindow) async {
    let ts = ProcessInfo.processInfo.systemUptime
    for t in [NSEvent.EventType.keyDown, .keyUp] {
        let e = NSEvent.keyEvent(
            with: t,
            location: .zero,
            modifierFlags: mods,
            timestamp: ts,
            windowNumber: window.windowNumber,
            context: nil,
            characters: chars,
            charactersIgnoringModifiers: chars,
            isARepeat: false,
            keyCode: code
        )!
        dispatchKey(e, window: window)
    }
    await sleepMs(60)
}

@MainActor
func findAccessibilityElement(in root: AnyObject, matching predicate: (AnyObject) -> Bool) -> AnyObject? {
    if predicate(root) {
        return root
    }
    let children = root.accessibilityChildren?() ?? []
    for child in children {
        if let hit = findAccessibilityElement(in: child as AnyObject, matching: predicate) {
            return hit
        }
    }
    return nil
}

@MainActor
func clickAccessibilityElement(_ element: AnyObject, in view: NSView) async -> Bool {
    guard let w = view.window else { return false }
    view.layoutSubtreeIfNeeded()
    let screenFrame = (element as? NSAccessibilityElementProtocol)?.accessibilityFrame() ?? .zero
    if screenFrame.width > 0 && screenFrame.height > 0 {
        let winPt = w.convertPoint(fromScreen: NSPoint(x: screenFrame.midX, y: screenFrame.midY))
        let local = view.convert(winPt, from: nil)
        if view.bounds.contains(local) {
            await click(view, at: local)
            return true
        }
    }
    if let button = element as? NSAccessibilityButton, button.accessibilityPerformPress() {
        await sleepMs(60)
        return true
    }
    return false
}

@MainActor
func runSessionCommandDockHandoffUI() async -> Int32 {
    let report = Report()
    report.section = "session-command-dock/handoff-ui"
    let controller = makeSessionCommandDockController()
    controller.pasteboard = NSPasteboard(name: NSPasteboard.Name("lmux-apptest-handoff-ui-\(getpid())"))
    let fixtureDir = paths.stateDir.appendingPathComponent("handoff-ui-fixture", isDirectory: true)

    guard let setup = await setupClaudeFixturePane(controller: controller, fixtureDir: fixtureDir) else {
        report.check("controlled PTY fixture started", false)
        return finish(report, controller)
    }
    let pane = setup.pane
    let dock = controller.root.content.commandDockView
    controller.root.layoutSubtreeIfNeeded()

    // 1. Empty state: left dock click opens panel, shows empty state, writes 0 PTY bytes, Esc returns to commandButton.
    clearPTYLog(in: fixtureDir)
    await click(dock.commandButton, at: NSPoint(x: dock.commandButton.bounds.midX, y: dock.commandButton.bounds.midY))
    _ = await waitFor(2) { controller.commandHandoffPanel.isOpen && controller.commandHandoffView != nil }
    report.check("clicking commandButton opens handoff panel with empty state and 0 PTY bytes",
                 controller.commandHandoffPanel.isOpen && controller.renderedCommandHandoffItems.isEmpty && ptyBytes(in: fixtureDir).isEmpty)

    if let panelWindow = controller.commandHandoffView?.window {
        await sendPanelKey(code: 53, chars: "\u{1b}", window: panelWindow)
    }
    _ = await waitFor(2) { !controller.commandHandoffPanel.isOpen }
    report.check("Esc closes panel and returns focus to triggering commandButton",
                 !controller.commandHandoffPanel.isOpen
                 && controller.window.firstResponder === dock.commandButton
                 && ptyBytes(in: fixtureDir).isEmpty)

    // 2. Write real mixed Claude transcript JSONL + Stop hook (.beatNext + .marked + .ambiguous).
    let transcript = paths.stateDir.appendingPathComponent("handoff-ui-session.jsonl")
    let beatCmd = "/beat:apply 2026-12-03-capacity-busy fix-from-verify"
    let ambiguousSentence = "若還有問題請自己執行 cargo build，然後把輸出貼給我。"
    let mixedReply = """
    建議接下來執行：

    ```lmux-command
    echo handoff-ui-ok
    ```

    \(ambiguousSentence)

    ## Beat Handoff
    next: \(beatCmd)
    summary: ready for verify
    """
    let mixedEntries: [[String: Any]] = [
        [
            "type": "user",
            "uuid": "u-ui-user-1",
            "message": ["role": "user", "content": "next command please"],
        ],
        [
            "type": "assistant",
            "uuid": "u-ui-1",
            "parentUuid": "u-ui-user-1",
            "message": [
                "role": "assistant",
                "content": [["type": "text", "text": mixedReply]],
            ],
        ],
    ]
    let jsonl = mixedEntries.compactMap { entry -> String? in
        guard let data = try? JSONSerialization.data(withJSONObject: entry),
              let line = String(data: data, encoding: .utf8) else { return nil }
        return line + "\n"
    }.joined()
    try? Data(jsonl.utf8).write(to: transcript)

    controller.commandHandoffReplyLoaderForTests = nil
    let sessionID = pane.claudeSessionID ?? "sess-draft"
    _ = sendHook(
        pane: pane.id,
        hook("UserPromptSubmit", session: sessionID, "\"transcript_path\":\"\(transcript.path)\"")
    )
    _ = sendHook(
        pane: pane.id,
        hook("Stop", session: sessionID, "\"transcript_path\":\"\(transcript.path)\"")
    )
    let loaded = await waitFor(3) {
        pane.commandHandoffs.items.count >= 3 && dock.commandButton.showsBadgeDot
    }
    report.check("real mixed transcript + Stop populates candidates and badge dot",
                 loaded,
                 "items=\(pane.commandHandoffs.items.map(\.handoff.kind))")

    // Reopen panel via dock button click -> 0 PTY bytes sent.
    clearPTYLog(in: fixtureDir)
    await click(dock.commandButton, at: NSPoint(x: dock.commandButton.bounds.midX, y: dock.commandButton.bounds.midY))
    _ = await waitFor(2) { controller.commandHandoffPanel.isOpen }

    let items = controller.renderedCommandHandoffItems
    let beatItem = items.first { $0.handoff.kind == .beatNext }
    let markedItem = items.first { $0.handoff.kind == .marked }
    let ambiguousItem = items.first { $0.handoff.kind == .ambiguous }
    report.check("panel exposes marked, beatNext, and ambiguous items with 0 PTY bytes on open",
                 beatItem != nil && markedItem != nil && ambiguousItem != nil && ptyBytes(in: fixtureDir).isEmpty)

    // Accessibility children can include rows clipped by the scroll view. Reveal the row
    // through real keyboard navigation before using its screen-space button frame.
    func revealHandoffRow(at target: Int, in window: NSWindow) async -> Bool {
        for _ in items.indices {
            let current = controller.commandHandoffPanel.highlightedIndex
            if current == target { return true }
            await sendPanelKey(code: current < target ? 125 : 126, chars: "", window: window)
        }
        return controller.commandHandoffPanel.highlightedIndex == target
    }

    // 3. Beat `next`: only Copy is offered (never Paste), copies full `/beat:apply ...` verbatim, announces to VoiceOver.
    if let panelView = controller.commandHandoffView, let beatItem,
       let target = items.firstIndex(where: { $0.id == beatItem.id }), let panelWindow = panelView.window {
        let revealed = await revealHandoffRow(at: target, in: panelWindow)
        let beatPasteBtn = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-paste-\(beatItem.id)"
        }
        report.check("beatNext item does NOT expose per-row paste action", beatPasteBtn == nil)

        // Selecting beatNext does NOT enable pasteIntoClaude button.
        let beatRowBtn = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-select-\(beatItem.id)"
        }
        if let beatRowBtn {
            _ = await clickAccessibilityElement(beatRowBtn, in: panelView)
        }
        report.check("beatNext never enters selected pasteable state",
                     controller.commandHandoffPanel.selectedItemID != beatItem.id)

        controller.pasteboard.clearContents()
        let copyBeatBtn = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-copy-\(beatItem.id)"
        }
        let clickedCopy: Bool
        if let copyBeatBtn {
            clickedCopy = await clickAccessibilityElement(copyBeatBtn, in: panelView)
        } else {
            clickedCopy = false
        }
        let copied = await waitFor(1) {
            controller.pasteboard.string(forType: .string) == beatCmd
                && controller.lastCommandHandoffAnnouncement == "已複製到剪貼簿：\(beatCmd)"
        }
        report.check("copying beatNext preserves full `/beat:apply ...` with 0 PTY bytes and VoiceOver announcement",
                     revealed && clickedCopy && copied && ptyBytes(in: fixtureDir).isEmpty,
                     "revealed=\(revealed) found=\(copyBeatBtn != nil) dispatched=\(clickedCopy)"
                         + " frame=\(String(describing: (copyBeatBtn as? NSAccessibilityElementProtocol)?.accessibilityFrame()))"
                         + " clip=\(controller.pasteboard.string(forType: .string) ?? "nil") ann=\(controller.lastCommandHandoffAnnouncement ?? "nil")")
    } else {
        report.check("Beat copy row is available in the mounted popover", false)
    }

    // 3b. Ambiguous excerpt displays original text and Copy copies verbatim sourceText with 0 PTY bytes.
    if let panelView = controller.commandHandoffView, let ambiguousItem,
       let target = items.firstIndex(where: { $0.id == ambiguousItem.id }), let panelWindow = panelView.window {
        let revealed = await revealHandoffRow(at: target, in: panelWindow)
        controller.pasteboard.clearContents()
        let copyAmbBtn = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-copy-\(ambiguousItem.id)"
        }
        let clickedAmb: Bool
        if let copyAmbBtn {
            clickedAmb = await clickAccessibilityElement(copyAmbBtn, in: panelView)
        } else {
            clickedAmb = false
        }
        await sleepMs(60)
        report.check("ambiguous excerpt preserves sourceText and copies with 0 PTY bytes",
                     revealed && clickedAmb
                     && ambiguousItem.handoff.sourceText == ambiguousSentence
                     && controller.pasteboard.string(forType: .string) == ambiguousSentence
                     && ptyBytes(in: fixtureDir).isEmpty)
        _ = await revealHandoffRow(at: 0, in: panelWindow)
    }

    // 3c. Keyboard Down/Up navigation highlights rows, clears selection on non-pasteable rows, and Return does not paste them.
    if let panelWindow = controller.commandHandoffView?.window {
        clearPTYLog(in: fixtureDir)
        var sawMarkedSelected = false
        var sawNonPasteableCleared = false
        if controller.commandHandoffPanel.highlightedIndex >= 0,
           controller.commandHandoffPanel.highlightedIndex < items.count {
            let initial = items[controller.commandHandoffPanel.highlightedIndex]
            if LmuxController.isCommandPasteable(initial.handoff.kind),
               controller.commandHandoffPanel.selectedItemID == initial.id {
                sawMarkedSelected = true
            }
        }
        for _ in 0..<items.count {
            await sendPanelKey(code: 125, chars: "", window: panelWindow) // Down
            await sleepMs(20)
            let idx = controller.commandHandoffPanel.highlightedIndex
            if idx >= 0 && idx < items.count {
                let current = items[idx]
                if LmuxController.isCommandPasteable(current.handoff.kind) {
                    if controller.commandHandoffPanel.selectedItemID == current.id {
                        sawMarkedSelected = true
                    }
                } else {
                    if controller.commandHandoffPanel.selectedItemID == nil {
                        sawNonPasteableCleared = true
                    }
                    await sendPanelKey(code: 36, chars: "\r", window: panelWindow) // Return on non-pasteable row
                    await sleepMs(20)
                }
            }
        }
        // Up clamps safely and returns to earlier row.
        await sendPanelKey(code: 126, chars: "", window: panelWindow) // Up
        await sleepMs(20)
        report.check("keyboard Down/Up selects pasteable rows, clears non-pasteable rows, and Return writes 0 PTY bytes on non-pasteable rows",
                     sawMarkedSelected
                     && sawNonPasteableCleared
                     && controller.commandHandoffPanel.isOpen
                     && ptyBytes(in: fixtureDir).isEmpty)
        controller.commandHandoffPanel.selectedItemID = nil
        controller.commandHandoffPanel.highlightedIndex = -1
    }

    // 4. Direct per-card paste on `.marked`; existing draft forces copyOnly fallback & keeps Copy available.
    if let panelView = controller.commandHandoffView, let markedItem {
        let rule = String(repeating: "─", count: 40)
        writeFixtureScreen("\r\n\(rule)\r\n❯ keep-my-draft\r\n\(rule)\r\n", dir: fixtureDir)
        _ = await waitFor(2) { LmuxController.idleInput(controller.screenRows(pane)) == "keep-my-draft" }

        controller.pasteboard.clearContents()
        let pasteBtn = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-paste-\(markedItem.id)"
        }
        let clickedFallback: Bool
        if let pasteBtn {
            clickedFallback = await clickAccessibilityElement(pasteBtn, in: panelView)
        } else {
            clickedFallback = false
        }
        await sleepMs(80)
        let copyBtnStillPresent = findAccessibilityElement(in: panelView) { el in
            el.accessibilityIdentifier?() == "handoff-copy-\(markedItem.id)"
        } != nil
        report.check("existing draft triggers copyOnly fallback on per-card paste, keeps Copy available, announces via VoiceOver, 0 PTY bytes",
                     clickedFallback
                     && controller.pasteboard.string(forType: .string) == markedItem.handoff.command
                     && ptyBytes(in: fixtureDir).isEmpty
                     && copyBtnStillPresent
                     && controller.commandHandoffPanel.isOpen
                     && !(controller.commandHandoffPanel.statusMessage ?? "").isEmpty
                     && !(controller.lastCommandHandoffAnnouncement ?? "").isEmpty)
    }

    // 5. Blank screen + direct per-card paste -> closes panel, returns focus to terminal SurfaceView, immediately editable via keyboard.
    writeFixtureScreen(blankClaudeScreen(), dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleBox(controller.screenRows(pane)) == [""] }
    clearPTYLog(in: fixtureDir)
    if let panelView = controller.commandHandoffView, let markedItem {
        if let pasteBtn = findAccessibilityElement(in: panelView, matching: { $0.accessibilityIdentifier?() == "handoff-paste-\(markedItem.id)" }) {
            _ = await clickAccessibilityElement(pasteBtn, in: panelView)
        }
    }
    _ = await waitFor(2) { !controller.commandHandoffPanel.isOpen && !ptyBytes(in: fixtureDir).isEmpty }
    let pasted = String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self)
    report.check("successful per-card paste closes panel, pastes '! echo handoff-ui-ok', returns focus to terminal SurfaceView",
                 !controller.commandHandoffPanel.isOpen
                 && pasted.contains("! echo handoff-ui-ok")
                 && controller.window.firstResponder === pane.surface,
                 "pasted=\(pasted)")

    clearPTYLog(in: fixtureDir)
    await type("xyz", window: controller.window)
    _ = await waitFor(2) { String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("xyz") }
    report.check("terminal immediately accepts keyboard edits after paste without extra focus clicks",
                 String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("xyz"))

    // 5b. One-click dock tap, multi-item direct paste, keyboard ⌘⇧K+Enter, mixed/beatNext, and incremental parallel tool-call leaf.
    // Single pasteable item -> 1-click paste without opening popover.
    let singleTranscript = fixtureDir.appendingPathComponent("single-one-click.jsonl")
    let singleLines = [
        #"{"type":"user","uuid":"s-u1","parentUuid":null,"message":{"role":"user","content":"run one"}}"#,
        #"{"type":"assistant","uuid":"s-a1","parentUuid":"s-u1","message":{"role":"assistant","content":[{"type":"text","text":"```lmux-command\necho one-click-ok\n```"}]}}"#,
    ].joined(separator: "\n") + "\n"
    try? Data(singleLines.utf8).write(to: singleTranscript)
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(singleTranscript.path)\""))
    _ = await waitFor(2) { controller.renderedCommandHandoffItems.map(\.handoff.command) == ["echo one-click-ok"] }
    writeFixtureScreen(blankClaudeScreen(), dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleBox(controller.screenRows(pane)) == [""] }
    clearPTYLog(in: fixtureDir)
    controller.handleCommandDockButtonTap()
    _ = await waitFor(2) { !ptyBytes(in: fixtureDir).isEmpty }
    let oneClickPasted = String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self)
    report.check("single pasteable item: 1-click dock tap pastes '! echo one-click-ok' without opening popover",
                 !controller.isCommandHandoffPopoverShown
                 && oneClickPasted.contains("! echo one-click-ok")
                 && !oneClickPasted.contains("\r") && !oneClickPasted.contains("\n"))

    // Single pasteable item with existing draft -> 1-click falls back to copyOnly and opens popover with statusMessage.
    let ruleLine = String(repeating: "─", count: 40)
    writeFixtureScreen("\r\n\(ruleLine)\r\n❯ existing-draft\r\n\(ruleLine)\r\n", dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleInput(controller.screenRows(pane)) == "existing-draft" }
    clearPTYLog(in: fixtureDir)
    controller.pasteboard.clearContents()
    controller.handleCommandDockButtonTap()
    await sleepMs(60)
    report.check("single pasteable item with existing draft: 1-click copies to clipboard, writes 0 PTY bytes, opens popover with statusMessage",
                 controller.isCommandHandoffPopoverShown
                 && controller.pasteboard.string(forType: .string) == "echo one-click-ok"
                 && ptyBytes(in: fixtureDir).isEmpty
                 && !(controller.commandHandoffPanel.statusMessage ?? "").isEmpty)
    controller.closeCommandHandoffPopover(returnFocusToDock: false)

    // Keyboard ⌘⇧K (toggleCommandHandoffPopover) opens popover with first pasteable pre-selected, Return pastes and closes.
    writeFixtureScreen(blankClaudeScreen(), dir: fixtureDir)
    _ = await waitFor(2) { LmuxController.idleBox(controller.screenRows(pane)) == [""] }
    clearPTYLog(in: fixtureDir)
    controller.toggleCommandHandoffPopover()
    _ = await waitFor(2) { controller.isCommandHandoffPopoverShown }
    let firstPreselected = controller.commandHandoffPanel.selectedItemID == controller.renderedCommandHandoffItems.first?.id
    if let panelWindow = controller.commandHandoffView?.window {
        await sendPanelKey(code: 36, chars: "\r", window: panelWindow)
    }
    _ = await waitFor(2) { !controller.isCommandHandoffPopoverShown && !ptyBytes(in: fixtureDir).isEmpty }
    report.check("keyboard Cmd+Shift+K pre-selects first pasteable item and Return pastes and closes",
                 firstPreselected
                 && !controller.isCommandHandoffPopoverShown
                 && String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("! echo one-click-ok"))

    // Multi-item (2 pasteable) -> dock tap opens popover; pasteCommandHandoffFromPanel(second) pastes directly.
    let multiTranscript = fixtureDir.appendingPathComponent("multi-items.jsonl")
    let multiLines = [
        #"{"type":"user","uuid":"m-u1","parentUuid":null,"message":{"role":"user","content":"run two"}}"#,
        #"{"type":"assistant","uuid":"m-a1","parentUuid":"m-u1","message":{"role":"assistant","content":[{"type":"text","text":"```lmux-command\necho first-cmd\n```\n\n```lmux-command\necho second-cmd\n```"}]}}"#,
    ].joined(separator: "\n") + "\n"
    try? Data(multiLines.utf8).write(to: multiTranscript)
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(multiTranscript.path)\""))
    _ = await waitFor(2) { controller.renderedCommandHandoffItems.count == 2 }
    clearPTYLog(in: fixtureDir)
    controller.handleCommandDockButtonTap()
    _ = await waitFor(2) { controller.isCommandHandoffPopoverShown }
    if controller.renderedCommandHandoffItems.count == 2 {
        let second = controller.renderedCommandHandoffItems[1]
        controller.pasteCommandHandoffFromPanel(second)
    }
    _ = await waitFor(2) { !controller.isCommandHandoffPopoverShown && !ptyBytes(in: fixtureDir).isEmpty }
    report.check("multi-item: dock tap opens popover and direct per-card paste delivers second command without prior selection",
                 !controller.isCommandHandoffPopoverShown
                 && String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("! echo second-cmd"))

    // Single beatNext item -> dock tap opens popover, 0 PTY bytes.
    let beatOnlyTranscript = fixtureDir.appendingPathComponent("beat-only.jsonl")
    let beatOnlyLines = [
        #"{"type":"user","uuid":"b-u1","parentUuid":null,"message":{"role":"user","content":"handoff"}}"#,
        ###"{"type":"assistant","uuid":"b-a1","parentUuid":"b-u1","message":{"role":"assistant","content":[{"type":"text","text":"## Beat Handoff\nnext: /beat:verify demo"}]}}"###,
    ].joined(separator: "\n") + "\n"
    try? Data(beatOnlyLines.utf8).write(to: beatOnlyTranscript)
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(beatOnlyTranscript.path)\""))
    _ = await waitFor(2) { controller.renderedCommandHandoffItems.map(\.handoff.kind) == [.beatNext] }
    clearPTYLog(in: fixtureDir)
    controller.handleCommandDockButtonTap()
    await sleepMs(60)
    report.check("single beatNext item: dock tap opens popover and writes 0 PTY bytes",
                 controller.isCommandHandoffPopoverShown && ptyBytes(in: fixtureDir).isEmpty)
    controller.closeCommandHandoffPopover(returnFocusToDock: false)

    // Mixed (1 pasteable + 1 beatNext) -> dock tap opens popover so Beat Handoff stays reachable.
    let mixedTranscript = fixtureDir.appendingPathComponent("mixed-items.jsonl")
    let mixedLines = [
        #"{"type":"user","uuid":"x-u1","parentUuid":null,"message":{"role":"user","content":"mixed"}}"#,
        ###"{"type":"assistant","uuid":"x-a1","parentUuid":"x-u1","message":{"role":"assistant","content":[{"type":"text","text":"```lmux-command\necho mixed-cmd\n```\n\n## Beat Handoff\nnext: /beat:verify demo"}]}}"###,
    ].joined(separator: "\n") + "\n"
    try? Data(mixedLines.utf8).write(to: mixedTranscript)
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(mixedTranscript.path)\""))
    _ = await waitFor(2) { controller.renderedCommandHandoffItems.count == 2 }
    clearPTYLog(in: fixtureDir)
    controller.handleCommandDockButtonTap()
    await sleepMs(60)
    report.check("mixed 1 pasteable + 1 beatNext: dock tap opens popover instead of 1-click pasting",
                 controller.isCommandHandoffPopoverShown && ptyBytes(in: fixtureDir).isEmpty)
    controller.closeCommandHandoffPopover(returnFocusToDock: false)

    // Cross-boundary incremental parallel tool-call leaf test.
    let parallelTranscript = fixtureDir.appendingPathComponent("parallel-leaf.jsonl")
    let parallelPart1 = [
        #"{"type":"user","uuid":"p-u1","parentUuid":null,"message":{"role":"user","content":"load model"}}"#,
        #"{"type":"assistant","uuid":"p-a1","parentUuid":"p-u1","message":{"role":"assistant","content":[{"type":"tool_use","id":"pt1","name":"Bash","input":{}}]}}"#,
        #"{"type":"assistant","uuid":"p-a2","parentUuid":"p-a1","message":{"role":"assistant","content":[{"type":"tool_use","id":"pt2","name":"Bash","input":{}}]}}"#,
        #"{"type":"user","uuid":"p-r1","parentUuid":"p-a1","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"pt1","content":"ok1"}]}}"#,
        #"{"type":"last-prompt","lastPrompt":"load model","leafUuid":"p-r1"}"#,
    ].joined(separator: "\n") + "\n"
    try? Data(parallelPart1.utf8).write(to: parallelTranscript)
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(parallelTranscript.path)\""))
    await sleepMs(80)
    let parallelPart2 = [
        #"{"type":"user","uuid":"p-r2","parentUuid":"p-a2","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"pt2","content":"ok2"}]}}"#,
        #"{"type":"assistant","uuid":"p-a3","parentUuid":"p-r2","message":{"role":"assistant","content":[{"type":"text","text":"```lmux-command\nlms load gemma-4-31b-mlx-mtp-bridge\n```"}]}}"#,
    ].joined(separator: "\n") + "\n"
    if let fh = try? FileHandle(forWritingTo: parallelTranscript) {
        try? fh.seekToEnd()
        try? fh.write(contentsOf: Data(parallelPart2.utf8))
        try? fh.close()
    }
    _ = sendHook(pane: pane.id, hook("Stop", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(parallelTranscript.path)\""))
    let parallelExtracted = await waitFor(2) {
        controller.renderedCommandHandoffItems.map(\.handoff.command) == ["lms load gemma-4-31b-mlx-mtp-bridge"]
    }
    clearPTYLog(in: fixtureDir)
    controller.handleCommandDockButtonTap()
    _ = await waitFor(2) { !ptyBytes(in: fixtureDir).isEmpty }
    report.check("cross-boundary incremental parallel tool-call leaf extracts command and 1-click pastes it",
                 parallelExtracted
                 && String(decoding: ptyBytes(in: fixtureDir), as: UTF8.self).contains("! lms load gemma-4-31b-mlx-mtp-bridge"))

    // 6. Live updates & clearing selection when UserPromptSubmit arrives or tab switches while open.
    controller.toggleCommandHandoffPopover()
    _ = await waitFor(2) { controller.commandHandoffPanel.isOpen }
    let secondTab = controller.newTab(pane)
    if let secondTab { _ = await sinks.waitReady(secondTab.id) }
    await sleepMs(80)
    report.check("switching tab while panel is open updates list and clears previous selection",
                 controller.renderedCommandHandoffItems.isEmpty
                 && controller.commandHandoffPanel.selectedItemID == nil
                 && !dock.commandButton.showsBadgeDot)

    controller.selectTab(pane)
    await sleepMs(80)
    _ = sendHook(pane: pane.id, hook("UserPromptSubmit", session: pane.claudeSessionID ?? "sess-draft", "\"transcript_path\":\"\(transcript.path)\""))
    _ = await waitFor(2) { controller.renderedCommandHandoffItems.isEmpty && !dock.commandButton.showsBadgeDot }
    report.check("new prompt while panel open clears stale rows and badge dot",
                 controller.renderedCommandHandoffItems.isEmpty
                 && controller.commandHandoffPanel.selectedItemID == nil
                 && !dock.commandButton.showsBadgeDot)

    return finish(report, controller)
}
