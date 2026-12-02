// @feature: agent-hud.feature
// @scenario: 根據 agent 顯示用量週期
// @scenario: Antigravity 首版顯示沒有可用配額資料
// @scenario: 依子 agent 顯示狀態、耗時和 token
// @scenario: 子 agent 的用量只有主回合的總量
import AppKit
import SwiftUI
import LmuxHooks
import LmuxTranscript
@testable import LmuxUI

@MainActor
func checkAgentHUDTrace(_ report: Report, controller: LmuxController) async {
    let time = Date(timeIntervalSince1970: 1_800_000_000)
    var display = PaneTelemetryDisplay(model: "Antigravity fixture", inputTokens: 2_000,
                                       isActiveAgent: true, agentDisplay: .running(nil), agentKind: .agy)
    let host = NSHostingView(rootView: InspectorTraceView(display: display, now: time))
    host.frame = NSRect(x: 0, y: 0, width: 320, height: 980)
    controller.root.addSubview(host, positioned: .above, relativeTo: nil)
    defer { host.removeFromSuperview() }
    let expected = ["本次活動", "子 agent", "用量", "CONTEXT WINDOW", "最近執行的工具"]
    _ = await waitFor(1) { traceTexts(in: host).contains(expected[0]) }
    let rendered = traceTexts(in: host)
    let sectionIndices = expected.compactMap { rendered.firstIndex(of: $0) }
    report.check("Trace renders activity, children, quota, context and tools in order",
                 sectionIndices.count == expected.count && sectionIndices == sectionIndices.sorted(),
                 "AX text: \(rendered)")

    let agyQuota = traceSection(rendered, after: "用量", before: "CONTEXT WINDOW")
    report.check("Antigravity shows missing proportion and reset in both periods",
                 agyQuota.contains("5 小時") && agyQuota.contains("每週")
                     && agyQuota.filter { $0 == "無資料" }.count == 4,
                 "AX quota: \(agyQuota)")

    display.model = "Claude trace fixture"
    display.agentKind = .claude
    display.activityStartedAt = time.addingTimeInterval(-55)
    display.rateLimits = .init(fiveHour: .init(usedPercentage: 28, resetsAt: time),
                               sevenDay: .init(usedPercentage: 64, resetsAt: time.addingTimeInterval(240)),
                               updatedAt: time.addingTimeInterval(-10))
    display.subagentActivities = makeTraceChildren()
    display.runningSubagentCount = 1
    display.contextUsedTokens = 2_000
    display.contextLimitTokens = 200_000
    display.cacheReadTokens = 200
    display.estimatedCostUSD = 0.02
    display.toolCalls = [.init(id: "trace-read", name: "Read", category: .read, argument: "example.txt",
                               status: .succeeded, startedAtNanos: 0, durationMs: 9)]
    host.rootView = InspectorTraceView(display: display, now: time)
    _ = await waitFor(1) { traceTexts(in: host).contains("Claude trace fixture") }
    let claude = traceTexts(in: host)
    let claudeQuota = traceSection(claude, after: "用量", before: "CONTEXT WINDOW")
    let childTexts = traceSection(claude, after: "子 agent", before: "用量")
    report.check("Claude Trace shows an expired window alongside the still-valid weekly quota",
                 claudeQuota.contains("等待更新") && claudeQuota.contains("64%")
                     && claudeQuota.contains(AgentHUDText.duration(240)),
                 "AX quota: \(claudeQuota)")
    report.check("Trace child rows keep statuses, attributed tokens and unknown tokens separate",
                 childTexts.contains("Running child") && childTexts.contains("Finished child")
                     && childTexts.contains("執行中") && childTexts.contains("完成")
                     && childTexts.contains("19") && childTexts.contains("7")
                     && childTexts.filter { $0 == "無資料" }.count == 2,
                 "AX children: \(childTexts)")
    report.check("Trace keeps context, cache, estimated cost and tool results",
                 claude.contains("2.0k / 200.0k") && claude.contains("200 · 10.0%")
                     && claude.contains("$0.0200") && claude.contains("Read")
                     && claude.contains("example.txt") && claude.contains("9ms"),
                 "AX text: \(claude)")

    host.rootView = InspectorTraceView(display: display, now: time.addingTimeInterval(5))
    let currentDuration = AgentHUDText.duration(25)
    _ = await waitFor(1) { traceTexts(in: host).contains { $0.contains(currentDuration) } }
    let advanced = traceSection(traceTexts(in: host), after: "子 agent", before: "用量")
    let completedDuration = AgentHUDText.duration(15)
    report.check("Trace advances running child duration and freezes finished duration",
                 childTexts.contains { $0.contains(AgentHUDText.duration(20)) }
                     && childTexts.contains { $0.contains(completedDuration) }
                     && advanced.contains { $0.contains(currentDuration) }
                     && advanced.contains { $0.contains(completedDuration) },
                 "before: \(childTexts), after: \(advanced)")

    display.model = "Codex trace fixture"
    display.agentKind = .codex
    host.rootView = InspectorTraceView(display: display, now: time)
    _ = await waitFor(1) { traceTexts(in: host).contains("Codex trace fixture") }
    let codexQuota = traceSection(traceTexts(in: host), after: "用量", before: "CONTEXT WINDOW")
    report.check("Codex Trace shows only the weekly quota",
                 !codexQuota.contains("5 小時") && codexQuota.contains("每週")
                     && codexQuota.contains("64%") && codexQuota.contains(AgentHUDText.duration(240)),
                 "AX quota: \(codexQuota)")

    host.rootView = InspectorTraceView(display: PaneTelemetryDisplay(), now: time)
    _ = await waitFor(1) { traceTexts(in: host).contains("無資料") }
    let empty = traceTexts(in: host)
    report.check("Trace without a terminal agent displays the empty state",
                 empty.contains("無資料") && !empty.contains("用量") && !empty.contains("CONTEXT WINDOW"),
                 "AX text: \(empty)")
}

private func makeTraceChildren() -> [SubagentActivity] {
    var agent = PaneAgent()
    let events: [(name: String, child: String?, type: String?, timestamp: UInt64)] = [
        ("SessionStart", nil, nil, 1_799_999_960),
        ("SubagentStart", "completed", "Finished child", 1_799_999_965),
        ("SubagentStart", "running", "Running child", 1_799_999_980),
        ("SubagentStop", "completed", "Finished child", 1_799_999_980),
    ]
    for event in events {
        var body: [String: Any] = ["hook_event_name": event.name, "session_id": "trace-parent"]
        if let child = event.child { body["agent_id"] = child }
        if let type = event.type { body["agent_type"] = type }
        guard var hook = try? HookEvent(paneID: "trace-pane", payload: body) else { continue }
        hook.sentAtNanos = event.timestamp * 1_000_000_000
        agent.handle(hook, focused: false)
    }
    agent.recordSubagentUsage(sessionID: "trace-parent", id: "completed", inputTokens: 19, outputTokens: 7)
    return agent.subagentActivities
}

private func traceSection(_ texts: [String], after start: String, before end: String) -> ArraySlice<String> {
    guard let lower = texts.firstIndex(of: start), let upper = texts.firstIndex(of: end), lower < upper else { return [] }
    return texts[(lower + 1)..<upper]
}

@MainActor
func traceTexts(in host: NSView) -> [String] {
    host.layoutSubtreeIfNeeded()
    host.displayIfNeeded()
    return traceTexts(in: host, depth: 0)
}

@MainActor
private func traceTexts(in node: AnyObject, depth: Int) -> [String] {
    guard depth < 20 else { return [] }
    return traceNodeTexts(node) + (node.accessibilityChildren?() ?? []).flatMap {
        traceTexts(in: $0 as AnyObject, depth: depth + 1)
    }
}

@MainActor
func traceNodeTexts(_ node: AnyObject) -> [String] {
    let valueSelector = NSSelectorFromString("accessibilityValue")
    let value = (node as? NSObject).flatMap { object -> AnyObject? in
        guard object.responds(to: valueSelector) else { return nil }
        return object.perform(valueSelector)?.takeUnretainedValue()
    }
    return [node.accessibilityLabel?(), node.accessibilityTitle?(),
            (value as? String) ?? (value as? NSAttributedString)?.string].compactMap { $0 }
}
