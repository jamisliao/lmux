// @feature: session-command-dock.feature
// @scenario: 單筆待確認指令點一次底部玻璃膠囊即貼回來源 session 並停在草稿
// @scenario: 多筆待確認指令開啟清單並從卡片直接貼入
import AppKit
import LmuxHooks
import LmuxTerminal
import LmuxTranscript
@testable import LmuxUI

@MainActor
func runCommandDockTransportE2E() async -> Int32 {
    let r = Report()
    r.section = "command-dock-transport"
    guard let cwd = env["LMUX_E2E_CWD"], let claude = env["LMUX_E2E_CLAUDE_CMD"], env["LMUX_E2E_API_LOG"] != nil else {
        print("FAIL  [command-dock-transport] LMUX_E2E_CWD / LMUX_E2E_CLAUDE_CMD / LMUX_E2E_API_LOG not set")
        return 1
    }

    let c = makeController(openingDirectories: [cwd])
    c.pasteboard = NSPasteboard(name: NSPasteboard.Name("lmux-e2e-transport-\(getpid())"))
    guard let ws = c.model.selected, let p = ws.focusedPane else {
        r.check("workspace and pane exist", false)
        return finish(r, c)
    }

    _ = await waitFor(10) { rows(p).contains { $0.contains("%") } }
    p.surface!.sendText("\(claude) --model claude-e2e-mock --permission-mode acceptEdits\n")

    var ready = false
    let deadline = Date().addingTimeInterval(40)
    while Date() < deadline {
        if p.claudeSessionID != nil, LmuxController.idleBox(rows(p)) == [""] {
            ready = true
            break
        }
        await sleepMs(250)
    }
    r.check("claude started with empty idle input box", ready)
    guard ready else { return finish(r, c) }

    func screenSnapshot(_ label: String) -> [String] {
        let nonEmpty = rows(p).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        print("INFO  [command-dock-transport] \(label) rows=\(nonEmpty.suffix(5).map { $0.trimmingCharacters(in: .whitespaces) })")
        return nonEmpty
    }

    func shellDraftText(_ rows: [String]) -> String? {
        guard let bottomRule = rows.lastIndex(where: { $0.contains("──────") }),
              let topRule = rows[..<bottomRule].lastIndex(where: { $0.contains("──────") }),
              topRule + 1 < bottomRule else { return nil }
        let body = rows[(topRule + 1)..<bottomRule]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let joined = body.joined(separator: " ")
        return joined.hasPrefix("!") ? joined : nil
    }

    func resetInput() async {
        // Clear line in Shell or prompt mode without triggering Esc Esc Rewind menu.
        p.surface!.sendKey(keyCode: 0x20, codepoint: 0x75, control: true) // Ctrl+U
        await sleepMs(150)
        // If empty `!` shell prompt remains, Backspace exits shell mode back to `❯`.
        if shellDraftText(rows(p)) != nil {
            p.surface!.sendKey(keyCode: 0x33, codepoint: 0x7F) // Backspace
            await sleepMs(200)
        }
        // If a menu (e.g. rewind) happened to open, a single Esc closes it.
        if RewindMenu.read(rows(p)) != .closed {
            p.surface!.sendKey(keyCode: 0x35, codepoint: 0x1B)
            await sleepMs(200)
        }
    }

    let apiCountBefore = apiRequests().count

    // 1. Single Ghostty pasteText: single-line `! ...`
    let marker1 = (cwd as NSString).appendingPathComponent("transport-single-paste.txt")
    try? FileManager.default.removeItem(atPath: marker1)
    let cmd1 = "! printf '%s' single-paste > \(marker1)"
    p.surface!.pasteText(cmd1)
    await sleepMs(500)
    let preEnterRows1 = screenSnapshot("single-paste-before-enter")
    let shellDraft1 = shellDraftText(rows(p))
    let shellMode1 = shellDraft1 != nil && preEnterRows1.contains { $0.contains("! for shell mode") }
    let noExecBeforeEnter1 = !FileManager.default.fileExists(atPath: marker1)
    r.check("single pasteText enters shell mode without executing before Enter", shellMode1 && noExecBeforeEnter1)

    // Edit via keyboard before Enter (append a harmless comment)
    p.surface!.sendText(" #edited")
    await sleepMs(300)
    _ = screenSnapshot("single-paste-after-edit")
    let editable1 = shellDraftText(rows(p))?.contains("#edited") == true
    r.check("single pasteText draft is editable before Enter", editable1)

    await type("\r", window: c.window)
    let executed1 = await waitFor(8) { FileManager.default.fileExists(atPath: marker1) }
    await sleepMs(600)
    _ = screenSnapshot("single-paste-after-enter")
    print("INFO  [command-dock-transport] single pasteText: shellMode=\(shellMode1) editable=\(editable1) executedAfterEnter=\(executed1) apiRequestsDelta=\(apiRequests().count - apiCountBefore)")
    r.check("single pasteText executes on manual Enter", executed1)
    await resetInput()
    _ = await waitFor(4) { LmuxController.idleBox(rows(p)) == [""] }

    // 2. Single Ghostty pasteText: multi-line `! ...`
    let marker2 = (cwd as NSString).appendingPathComponent("transport-multi-paste.txt")
    try? FileManager.default.removeItem(atPath: marker2)
    let cmd2 = "! printf '%s' \\\n  multi-paste > \(marker2)"
    p.surface!.pasteText(cmd2)
    await sleepMs(500)
    let preEnterRows2 = screenSnapshot("multi-paste-before-enter")
    let shellDraft2 = shellDraftText(rows(p))
    let shellMode2 = shellDraft2 != nil && preEnterRows2.contains { $0.contains("! for shell mode") }
    let noExecBeforeEnter2 = !FileManager.default.fileExists(atPath: marker2)
    r.check("multiline pasteText does not execute before Enter", noExecBeforeEnter2)
    p.surface!.sendText(" #edited")
    await sleepMs(300)
    _ = screenSnapshot("multi-paste-after-edit")
    let editable2 = shellDraftText(rows(p))?.contains("#edited") == true
    await type("\r", window: c.window)
    let executed2 = await waitFor(8) { FileManager.default.fileExists(atPath: marker2) }
    await sleepMs(400)
    print("INFO  [command-dock-transport] multiline pasteText: shellMode=\(shellMode2) editable=\(editable2) executedAfterEnter=\(executed2)")
    await resetInput()
    _ = await waitFor(4) { LmuxController.idleBox(rows(p)) == [""] }

    // 3. Diagnostic: E2E.swift key-by-key toggle (`!` + sleep + text) for single-line and multi-line
    let marker3 = (cwd as NSString).appendingPathComponent("transport-key-single.txt")
    try? FileManager.default.removeItem(atPath: marker3)
    p.surface!.sendText("!")
    await sleepMs(400)
    p.surface!.sendText("printf '%s' key-single > \(marker3)")
    await sleepMs(400)
    let keyRows1 = screenSnapshot("key-toggle-single-before-enter")
    let keyShell1 = shellDraftText(rows(p)) != nil && keyRows1.contains { $0.contains("! for shell mode") }
    r.check("key-toggle single does not execute before Enter", !FileManager.default.fileExists(atPath: marker3))
    p.surface!.sendText(" #edited")
    await sleepMs(250)
    let keyEditable1 = shellDraftText(rows(p))?.contains("#edited") == true
    await type("\r", window: c.window)
    let keyExec1 = await waitFor(8) { FileManager.default.fileExists(atPath: marker3) }
    print("INFO  [command-dock-transport] key-toggle single: shellMode=\(keyShell1) editable=\(keyEditable1) executedAfterEnter=\(keyExec1)")
    await resetInput()
    _ = await waitFor(4) { LmuxController.idleBox(rows(p)) == [""] }

    let marker4 = (cwd as NSString).appendingPathComponent("transport-key-multi.txt")
    try? FileManager.default.removeItem(atPath: marker4)
    p.surface!.sendText("!")
    await sleepMs(400)
    p.surface!.sendText("printf '%s' \\\n  key-multi > \(marker4)")
    await sleepMs(400)
    let keyRows2 = screenSnapshot("key-toggle-multi-before-enter")
    let keyShell2 = shellDraftText(rows(p)) != nil && keyRows2.contains { $0.contains("! for shell mode") }
    r.check("key-toggle multiline does not execute before Enter", !FileManager.default.fileExists(atPath: marker4))
    p.surface!.sendText(" #edited")
    await sleepMs(250)
    _ = screenSnapshot("key-toggle-multi-after-edit")
    let keyEditable2 = shellDraftText(rows(p))?.contains("#edited") == true
    await type("\r", window: c.window)
    let keyExec2 = await waitFor(8) { FileManager.default.fileExists(atPath: marker4) }
    print("INFO  [command-dock-transport] key-toggle multiline: shellMode=\(keyShell2) editable=\(keyEditable2) executedAfterEnter=\(keyExec2)")
    await resetInput()

    // Require at least one verified single-line Shell-mode draft path (and clean execution on Enter).
    r.check("single-line shell draft verified (pasteText=\(shellMode1 && editable1 && executed1), keyToggle=\(keyShell1 && keyEditable1 && keyExec1))",
            (shellMode1 && editable1 && executed1) || (keyShell1 && keyEditable1 && keyExec1))

    for _ in 0..<3 { p.surface!.sendKey(keyCode: 0x08, codepoint: 0x63, control: true); await sleepMs(400) }
    _ = await waitFor(5) { p.claudeSessionID == nil }
    return finish(r, c)
}

@MainActor
func runCommandDockE2E() async -> Int32 {
    let r = Report()
    r.section = "command-dock"
    guard let cwd = env["LMUX_E2E_CWD"], let claude = env["LMUX_E2E_CLAUDE_CMD"], env["LMUX_E2E_API_LOG"] != nil else {
        print("FAIL  [command-dock] LMUX_E2E_CWD / LMUX_E2E_CLAUDE_CMD / LMUX_E2E_API_LOG not set")
        return 1
    }

    let c = makeController(openingDirectories: [cwd])
    c.pasteboard = NSPasteboard(name: NSPasteboard.Name("lmux-e2e-dock-\(getpid())"))
    guard let ws = c.model.selected, let p = ws.focusedPane else {
        r.check("workspace and pane exist", false)
        return finish(r, c)
    }

    _ = await waitFor(10) { rows(p).contains { $0.contains("%") } }
    p.surface!.sendText("\(claude) --model claude-e2e-mock --permission-mode acceptEdits\n")

    var ready = false
    let deadline = Date().addingTimeInterval(40)
    while Date() < deadline {
        if p.claudeSessionID != nil, LmuxController.hasCompleteBlankClaudeInputBox(rows(p)) {
            ready = true
            break
        }
        await sleepMs(250)
    }
    r.check("claude started with blank input box", ready)
    guard ready else { return finish(r, c) }

    func shellDraftText(_ screenRows: [String]) -> String? {
        guard let bottomRule = screenRows.lastIndex(where: { $0.contains("──────") }),
              let topRule = screenRows[..<bottomRule].lastIndex(where: { $0.contains("──────") }),
              topRule + 1 < bottomRule else { return nil }
        let body = screenRows[(topRule + 1)..<bottomRule]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let joined = body.joined(separator: " ")
        return joined.hasPrefix("!") ? joined : nil
    }

    // 1) Prompt LMUX_DOCK_DRAFT -> extract single-line candidate from real Claude reply.
    await submit(c, p, "LMUX_DOCK_DRAFT")
    guard await waitReply(r, c, p, turn: 1, "LMUX_DOCK_DRAFT answered", timeout: 60) else {
        return finish(r, c)
    }

    let gotSingle = await waitFor(5) {
        p.commandHandoffs.items.map(\.handoff.command) == ["printf '%s\\n' original > draft-marker.txt"]
    }
    r.check("single-line command extracted from real Claude reply", gotSingle,
            "\(p.commandHandoffs.items.map(\.handoff.command))")
    guard let singleItem = p.commandHandoffs.items.first else { return finish(r, c) }

    // Wait for official blank input box verification.
    let blankReady = await waitFor(5) { LmuxController.hasCompleteBlankClaudeInputBox(c.screenRows(p)) }
    r.check("input box verified blank before manual paste", blankReady)

    let originalMarker = (cwd as NSString).appendingPathComponent("draft-marker.txt")
    let editedMarker = (cwd as NSString).appendingPathComponent("edited-\(UUID().uuidString.prefix(8)).txt")
    try? FileManager.default.removeItem(atPath: originalMarker)
    try? FileManager.default.removeItem(atPath: editedMarker)

    // Trigger 1-click dock tap (no popover, no Enter).
    c.handleCommandDockButtonTap()
    r.check("1-click dock tap keeps popover closed for single pasteable command",
            !c.isCommandHandoffPopoverShown)

    let enteredShellMode = await waitFor(4) {
        let cur = rows(p)
        return shellDraftText(cur) != nil && cur.contains { $0.contains("! for shell mode") }
    }
    r.check("Claude screen entered Shell mode", enteredShellMode)
    r.check("no marker files created before Enter",
            !FileManager.default.fileExists(atPath: originalMarker)
            && !FileManager.default.fileExists(atPath: editedMarker))

    // Edit draft via keyboard: replace `original > draft-marker.txt` with `edited > <editedMarker>`
    for _ in 0..<"original > draft-marker.txt".count {
        p.surface!.sendKey(keyCode: 0x33, codepoint: 0x7F)
    }
    p.surface!.sendText("edited > \(editedMarker)")
    let editedVisible = await waitFor(3) {
        shellDraftText(rows(p))?.contains("edited >") == true
    }
    r.check("draft edited via keyboard in Shell mode", editedVisible)
    r.check("still no side effect before Enter",
            !FileManager.default.fileExists(atPath: originalMarker)
            && !FileManager.default.fileExists(atPath: editedMarker))

    // Manual Enter runs ONLY the modified command -> creates editedMarker, NOT originalMarker.
    await type("\r", window: c.window)
    let createdEdited = await waitFor(8) { FileManager.default.fileExists(atPath: editedMarker) }
    await sleepMs(400)
    let editedContent = try? String(contentsOfFile: editedMarker, encoding: .utf8)
    r.check("manual Enter executes modified command only",
            createdEdited && editedContent == "edited\n" && !FileManager.default.fileExists(atPath: originalMarker),
            "editedExists=\(createdEdited) content=\(editedContent ?? "nil") origExists=\(FileManager.default.fileExists(atPath: originalMarker))")

    _ = await waitFor(5) { LmuxController.hasCompleteBlankClaudeInputBox(c.screenRows(p)) }

    // 2) Multiline fixture: LMUX_DOCK_MULTI -> verify continuation preserved and copy-fallback copies verbatim without PTY writes.
    await submit(c, p, "LMUX_DOCK_MULTI")
    guard await waitReply(r, c, p, turn: 2, "LMUX_DOCK_MULTI answered", timeout: 60) else {
        return finish(r, c)
    }
    let expectedMulti = "printf '%s\\n' \\\n  multiline > draft-marker.txt"
    let gotMulti = await waitFor(5) {
        p.commandHandoffs.items.map(\.handoff.command) == [expectedMulti]
    }
    r.check("multiline command preserves continuation verbatim", gotMulti,
            "\(p.commandHandoffs.items.map(\.handoff.command))")

    if let multiItem = p.commandHandoffs.items.first {
        _ = await waitFor(4) { LmuxController.hasCompleteBlankClaudeInputBox(c.screenRows(p)) }
        c.pasteboard.clearContents()
        let multiOutcome = c.deliverCommandHandoff(multiItem, on: p)
        await sleepMs(300)
        r.check("multiline falls back to verbatim clipboard copy with no terminal input",
                multiOutcome == .copyOnly(expectedMulti)
                && c.pasteboard.string(forType: .string) == expectedMulti
                && LmuxController.hasCompleteBlankClaudeInputBox(c.screenRows(p))
                && !FileManager.default.fileExists(atPath: originalMarker),
                "outcome=\(multiOutcome)")
    }

    for _ in 0..<3 { p.surface!.sendKey(keyCode: 0x08, codepoint: 0x63, control: true); await sleepMs(400) }
    _ = await waitFor(5) { p.claudeSessionID == nil }
    return finish(r, c)
}
