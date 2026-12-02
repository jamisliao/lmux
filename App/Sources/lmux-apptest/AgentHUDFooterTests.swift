import AppKit
import SwiftUI
import LmuxTranscript
@testable import LmuxUI

@MainActor
func checkAgentHUDFooterLayout(_ report: Report) {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    var telemetry = PaneTelemetryDisplay(
        model: "claude-sonnet-with-a-long-model-name", sessionName: "A named Claude session",
        contextUsedTokens: 50_000, contextLimitTokens: 200_000,
        contextPercent: 0.25, isActiveAgent: true, agentDisplay: .running(nil), agentKind: .claude,
        rateLimits: .init(fiveHour: .init(usedPercentage: 0, resetsAt: start.addingTimeInterval(45)),
                          sevenDay: .init(usedPercentage: 71, resetsAt: start.addingTimeInterval(95)))
    )
    telemetry.activityStartedAt = start
    telemetry.runningSubagentCount = 2
    let git = GitDiffSnapshot(cwd: "/tmp", isGitRepo: true, branch: "main", totalAdded: 4, totalDeleted: 2)
    let wide = WindowFooterView.presentation(telemetry: telemetry, git: git, now: start.addingTimeInterval(5))
    let widths: [CGFloat] = [1_240, 930, 735, 575, 440]
    let expected: [[WindowFooterView.Field]] = [
        [.session, .status, .quota, .model, .context, .elapsed, .subagents, .git],
        [.session, .status, .quota, .model, .context, .elapsed, .subagents],
        [.session, .status, .quota, .model, .elapsed],
        [.session, .status, .quota],
        [.session, .status, .quota]
    ]
    let layouts = widths.map { WindowFooterView.visibleFields(at: $0, presentation: wide) }
    report.check("HUD footer retains session name, status, and quota across widths", layouts == expected,
                 String(describing: layouts))

    let later = WindowFooterView.presentation(telemetry: telemetry, git: git, now: start.addingTimeInterval(12))
    report.check("HUD footer shows active children, genuine zero quota, and a shared-time countdown",
                 wide.runningSubagentCount == 2 && wide.elapsedText != later.elapsedText
                 && wide.quotaText?.contains("0%") == true && wide.quotaText != later.quotaText)

    telemetry.activityEndedAt = start.addingTimeInterval(18)
    telemetry.runningSubagentCount = 1
    let completed = WindowFooterView.presentation(telemetry: telemetry, git: git, now: start.addingTimeInterval(22))
    let expired = WindowFooterView.presentation(telemetry: telemetry, git: git, now: start.addingTimeInterval(45))
    report.check("HUD footer freezes elapsed on completion and displays the expired quota explicitly",
                 completed.elapsedText == expired.elapsedText && expired.runningSubagentCount == 1
                 && expired.quotaText?.contains("等待更新") == true && expired.quotaText?.contains("71%") == true)

    telemetry.agentDisplay = .idle
    let interrupted = WindowFooterView.presentation(telemetry: telemetry, git: nil, now: start.addingTimeInterval(45))
    report.check("HUD footer and Trace agree on idle after interrupt while a session remains bound",
                 interrupted.agentState == telemetry.agentDisplay && interrupted.elapsedText == completed.elapsedText)
}

// @feature: agent-hud.feature
// @scenario: 在窄視窗保持主要資訊可讀
@MainActor
func checkMountedAgentHUDFooter(_ report: Report, controller: LmuxController) async {
    let modelName = "Claude Footer fixture"
    let sessionName = "修正付款流程 · Reconcile card transactions"
    let now = Date()
    var telemetry = PaneTelemetryDisplay(
        model: modelName, sessionName: sessionName, contextUsedTokens: 50_000, contextLimitTokens: 200_000, contextPercent: 0.25,
        isActiveAgent: true, agentDisplay: .running(nil), agentKind: .claude,
        rateLimits: .init(fiveHour: .init(usedPercentage: 31, resetsAt: now.addingTimeInterval(1800)),
                          sevenDay: .init(usedPercentage: 62, resetsAt: now.addingTimeInterval(86_400)))
    )
    telemetry.activityStartedAt = now.addingTimeInterval(-10)
    telemetry.runningSubagentCount = 2
    let git = GitDiffSnapshot(cwd: "/tmp", isGitRepo: true, branch: "footer-fixture", totalAdded: 4, totalDeleted: 2)
    let host = NSHostingView(rootView: WindowFooterView(model: controller.model, telemetry: telemetry, git: git))
    host.sizingOptions = []
    host.frame = NSRect(x: 0, y: 0, width: 1_240, height: 32)
    controller.root.addSubview(host, positioned: .above, relativeTo: nil)
    defer { host.removeFromSuperview() }

    func showsBothQuotas(_ labels: [String]) -> Bool {
        labels.contains { $0.contains("5h 31% ") && $0.contains("7d 62% ") }
    }

    _ = await waitFor(1) { showsBothQuotas(footerLabels(host)) }
    let wide = footerLabels(host)
    host.frame.size.width = 600
    _ = await waitFor(1) {
        let labels = footerLabels(host)
        return showsBothQuotas(labels) && !labels.contains { $0.contains(modelName) }
    }
    let narrow = footerLabels(host)
    report.check("Mounted HUD Footer keeps both usage windows, their countdowns, and the session name at minimum width",
                 showsBothQuotas(wide) && showsBothQuotas(narrow)
                     && narrow.contains { $0.contains(sessionName) && $0.contains("執行中") }
                     && narrow.contains { $0.contains("切換右側欄") },
                 "wide: \(wide) narrow: \(narrow)")
}

@MainActor
private func footerLabels(_ host: NSView) -> [String] {
    func labels(_ node: AnyObject, depth: Int) -> [String] {
        guard depth < 14 else { return [] }
        let own = [node.accessibilityLabel?(), node.accessibilityTitle?()].compactMap { $0 }
        return own + (node.accessibilityChildren?() ?? []).flatMap { labels($0 as AnyObject, depth: depth + 1) }
    }
    host.layoutSubtreeIfNeeded()
    host.displayIfNeeded()
    return labels(host, depth: 0)
}
