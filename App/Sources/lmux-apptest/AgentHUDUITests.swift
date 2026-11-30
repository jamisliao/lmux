// @feature: agent-hud.feature
// @scenario: 在窄視窗保持主要資訊可讀
// @scenario: 切換終端機 tab 時顯示對應的活動
// @scenario: 同帳號的不同配額群組各自顯示用量
// @scenario: 操作 Inspector 時仍可查看來源 tab
// @scenario: 等待新事件時倒數從既有資料更新
import AppKit
import LmuxHooks
import LmuxTranscript
@testable import LmuxUI

@MainActor
func checkAgentHUDClock(_ report: Report) {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let clock = AgentHUDClock(now: start)
    clock.setWindowVisible(true, now: start)
    clock.setDemand(.init(expiresAt: start.addingTimeInterval(5)), for: .footer, now: start)
    clock.setDemand(.init(expiresAt: start.addingTimeInterval(5)), for: .trace, now: start)
    report.check("HUD starts one window clock for both visible surfaces", clock.isRunning && clock.now == start)
    clock.refresh(now: start.addingTimeInterval(5))
    report.check("HUD publishes the expiry tick and then stops",
                 clock.now == start.addingTimeInterval(5) && !clock.isRunning)
    clock.setWindowVisible(false, now: start.addingTimeInterval(6))
    clock.setDemand(.init(isTimingActivity: true), for: .trace, now: start.addingTimeInterval(6))
    report.check("HUD does not tick while the window is hidden", !clock.isRunning)
    clock.setWindowVisible(true, now: start.addingTimeInterval(25))
    report.check("HUD shows the current time immediately on restore", clock.now == start.addingTimeInterval(25) && clock.isRunning)
    clock.setDemand(.init(), for: .trace, now: start.addingTimeInterval(25))
    report.check("HUD stops when the last timing field is removed", !clock.isRunning)
}

@MainActor
func checkAgentHUDWindow(_ report: Report, controller: LmuxController) async {
    let c = controller
    guard let root = c.root, let window = c.window else {
        report.check("HUD has a mounted window", false)
        return
    }
    let initialSize = root.bounds.size
    let initialSidebar = c.model.sidebarWidth
    let now = Date()
    let workspace = c.newWorkspace()
    let fixtureDir = FileManager.default.temporaryDirectory.appendingPathComponent("hud-window-\(UUID().uuidString)")
    defer {
        c.closeWorkspace(workspace)
        c.model.sidebarWidth = initialSidebar
        window.setContentSize(initialSize)
        try? FileManager.default.removeItem(at: fixtureDir)
    }
    guard let first = workspace.focusedPane, let second = c.newTab(first, select: false),
          let store = c.model.telemetryStore else {
        report.check("HUD window fixtures are available", false)
        return
    }
    for (index, pane) in [first, second].enumerated() {
        let session = "hud-\(index)"
        pane.agentKind = .codex
        pane.claudeSessionID = session
        pane.hudActivityStartedAt = now.addingTimeInterval(-30)
        store.recordSnapshot(.init(model: index == 0 ? "First HUD model" : "Second HUD model"), for: pane.id)
        var agent = pane.agent
        agent.recordToolEvent(try! HookEvent(paneID: pane.id, payload: [
            "hook_event_name": "PreToolUse", "session_id": session,
            "tool_name": index == 0 ? "Read" : "Edit", "tool_use_id": "hud-tool-\(index)"
        ]))
        pane.agent = agent
        let binding = AgentQuotaBinding(provider: .codex, sessionID: session, generation: 1,
                                        identity: .verifiedAccount(accountID: "same", groupID: "hud-group-\(index)"))
        store.quotaStore.bind(paneID: pane.id, to: binding)
        _ = store.quotaStore.record(.init(sevenDay: .init(usedPercentage: index == 0 ? 31 : 72,
                                                        resetsAt: now.addingTimeInterval(index == 0 ? 180 : 320))),
                                    paneID: pane.id, binding: binding, reportedAtNanos: 1)
    }
    func inspectorHas(_ text: String) -> Bool { traceTexts(in: root.rightInspectorHost).contains(text) }
    func footerHas(_ text: String) -> Bool { traceTexts(in: root.footerHost).contains { $0.contains(text) } }
    window.setContentSize(NSSize(width: 1260, height: 900))
    c.selectTab(first)
    c.showInspectorTab(.trace)
    let firstMatches = await waitFor(2) { inspectorHas("Read") && inspectorHas("31%") && footerHas("First HUD model") }
    c.selectTab(second)
    let secondMatches = await waitFor(2) { inspectorHas("Edit") && inspectorHas("72%") && footerHas("Second HUD model") }
    report.check("mounted HUD switches tool and quota group with the terminal tab", firstMatches && secondMatches
                 && !inspectorHas("31%") && !footerHas("First HUD model"))

    let inspector = root.rightInspectorHost
    await click(inspector, at: NSPoint(x: inspector.bounds.midX, y: inspector.bounds.midY))
    let traceOwnsFocus = (window.firstResponder as? NSView).map { $0.isDescendant(of: inspector) } == true
    report.check("Trace receives keyboard focus without changing the terminal source",
                 traceOwnsFocus && c.model.hudPane === second && inspectorHas("Edit") && inspectorHas("72%"),
                 "responder=\(String(describing: window.firstResponder))")

    do {
        try FileManager.default.createDirectory(at: fixtureDir, withIntermediateDirectories: true)
        let service = c.model.gitDiffService
        let beforeRefresh = service.processLaunchCount
        service.refresh(cwd: fixtureDir.path, immediate: true)
        let launched = await waitFor(2) { !service.isLoading && service.processLaunchCount > beforeRefresh }
        let oldLaunches = service.processLaunchCount
        let oldAttempts = await c.transcripts.readAttempts()
        root.hudClock.refresh(now: now)
        let originalTick = await waitFor(0.5) { inspectorHas("5:20") && footerHas("72% 5:20") }
        root.hudClock.refresh(now: now.addingTimeInterval(5))
        let nextTick = await waitFor(0.5) { inspectorHas("5:15") && footerHas("72% 5:15") && footerHas("0:35") }
        let nextAttempts = await c.transcripts.readAttempts()
        report.check("both mounted HUD surfaces tick without transcript reads or Git launches",
                     launched && originalTick && nextTick && oldAttempts == nextAttempts
                     && oldLaunches == service.processLaunchCount)

        let previewFile = fixtureDir.appendingPathComponent("hud-preview.md")
        try "# Preview fixture\n".write(to: previewFile, atomically: true, encoding: .utf8)
        let previewOnly = c.newWorkspace()
        if let terminal = previewOnly.focusedPane, let preview = c.newPreviewTab(previewFile, after: terminal) {
            c.closePane(terminal)
            let cleared = await waitFor(1) { !footerHas("Second HUD model") && !inspectorHas("72%") }
            report.check("switching to a preview-only workspace clears the HUD source",
                         cleared && c.model.hudPane == nil && previewOnly.focusedPane === preview)
        } else {
            report.check("switching to a preview-only workspace clears the HUD source", false)
        }
        c.closeWorkspace(previewOnly)
        c.select(workspace, focusing: second)
        c.showInspectorTab(.trace)
    } catch {
        report.check("HUD I/O verification fixtures are available", false, String(describing: error))
    }

    for sidebarWidth in [260.0, 400.0] {
        c.model.sidebarVisible = true
        c.model.sidebarWidth = sidebarWidth
        window.setContentSize(NSSize(width: 600, height: 900))
        c.showInspectorTab(.trace)
        root.layoutSubtreeIfNeeded()
        report.check("minimum window preserves a usable Trace with \(Int(sidebarWidth))pt sidebar",
                     !inspector.isHidden && inspector.frame.width >= 240 && footerHas("Second HUD model"))
    }
    c.toggleInspector()
    root.layoutSubtreeIfNeeded()
    _ = await waitFor(1) { window.firstResponder === second.surface }
    report.check("closing Trace returns focus to the chosen terminal", window.firstResponder === second.surface)

}

@MainActor
func checkHUDChildTranscript(_ report: Report, controller c: LmuxController) async {
    let workspace = c.newWorkspace(select: false)
    defer { c.closeWorkspace(workspace) }
    guard let pane = workspace.focusedPane, let store = c.model.telemetryStore else { return }
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("hud-child-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: base) }
    let session = "hud-parent"
    let parent = base.appendingPathComponent("\(session).jsonl")
    let folder = base.appendingPathComponent("\(session)/subagents")
    let child = folder.appendingPathComponent("agent-finished.jsonl")
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data().write(to: parent)
        let line = #"{"type":"assistant","sessionId":"hud-parent","agentId":"finished","message":{"id":"hud-message","model":"fixture","usage":{"input_tokens":19,"output_tokens":7}}}"#
        try Data((line + "\n").utf8).write(to: child)
        func hook(_ name: String, childID: String? = nil, childPath: String? = nil) throws {
            var fields: [String: Any] = ["hook_event_name": name, "session_id": session, "transcript_path": parent.path]
            fields["agent_id"] = childID
            fields["agent_transcript_path"] = childPath
            var event = try HookEvent(paneID: pane.id, payload: fields)
            event.claudePGID = pane.foregroundPID
            c.handleHook(event)
        }
        try hook("SessionStart")
        try hook("UserPromptSubmit")
        try hook("SubagentStart", childID: "finished")
        try hook("SubagentStart", childID: "running")
        let before = store.display(for: pane).runningSubagentCount
        try hook("SubagentStop", childID: "finished", childPath: child.path)
        let usageArrived = await waitFor(2) {
            store.display(for: pane).subagentActivities.first(where: { $0.id == "finished" })?.outputTokens == 7
        }
        let display = store.display(for: pane)
        let ended = display.subagentActivities.first { $0.id == "finished" }
        report.check("real child Hook reads only attributed usage and reduces the HUD count",
                     usageArrived && before == 2 && display.runningSubagentCount == 1
                     && ended?.inputTokens == 19 && ended?.isRunning == false)
    } catch {
        report.check("child transcript fixture succeeded", false, String(describing: error))
    }
}

@MainActor
func checkCodexRolloutQuota(_ report: Report, controller: LmuxController) async {
    let c = controller
    let workspace = c.newWorkspace(select: false)
    defer { c.closeWorkspace(workspace) }
    guard let pane = workspace.focusedPane, let store = c.model.telemetryStore else { return }
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("rollout-hud-\(UUID().uuidString).jsonl")
    defer { try? FileManager.default.removeItem(at: file) }
    pane.agentKind = .codex
    pane.claudeSessionID = "rollout-hud-session"
    pane.transcriptPath = file.path
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let meta = #"{"type":"session_meta","payload":{"id":"rollout-hud-session"}}"# + "\n"
    func event(group: String, percent: Int, time: Date) -> String {
        let at = iso.string(from: time)
        let reset = Int(Date().timeIntervalSince1970 + 3_600)
        return #"{"timestamp":"\#(at)","type":"event_msg","payload":{"type":"token_count","rate_limits":{"limit_id":"\#(group)","primary":{"used_percent":\#(percent),"resets_at":\#(reset),"window_minutes":10080}}}}"# + "\n"
    }
    do {
        let old = Date().addingTimeInterval(1)
        try Data((meta + event(group: "weekly", percent: 21, time: old)).utf8).write(to: file)
        let before = await c.transcripts.readAttempts()
        _ = await c.loadTurns(pane)
        let after = await c.transcripts.readAttempts()
        report.check("real Codex transcript handoff shows the bound weekly quota",
                     store.display(for: pane).rateLimits?.sevenDay?.usedPercentage == 21 && after[1] > before[1])
        c.clearStatus(pane)
        pane.hudCodexQuotaSince = old.addingTimeInterval(1)
        _ = await c.loadTurns(pane)
        report.check("same-path read cannot restore a Codex report from before clear",
                     store.display(for: pane).rateLimits == nil)
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        let fresh = old.addingTimeInterval(2)
        try handle.write(contentsOf: Data(event(group: "other", percent: 87, time: fresh).utf8))
        _ = await c.loadTurns(pane)
        report.check("a fresh group after rebinding is independent of the previous group",
                     store.display(for: pane).rateLimits?.sevenDay?.usedPercentage == 87)
        try handle.write(contentsOf: Data(event(group: "third", percent: 54, time: fresh.addingTimeInterval(1)).utf8))
        _ = await c.loadTurns(pane)
        report.check("a rollout with ambiguous weekly groups stays empty", store.display(for: pane).rateLimits == nil)
    } catch {
        report.check("Codex rollout fixture succeeded", false, String(describing: error))
    }
}
