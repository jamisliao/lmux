import AppKit
import SwiftUI
import LmuxTokens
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
    report.check("HUD footer switches model and quota capsule from inline to stacked at its compact width",
                 !WindowFooterView.usesStackedMetrics(at: 790) && WindowFooterView.usesStackedMetrics(at: 600))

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
        model: modelName, sessionName: sessionName, effortLevel: "high", contextUsedTokens: 50_000, contextLimitTokens: 200_000, contextPercent: 0.25,
        isActiveAgent: true, agentDisplay: .running(nil), agentKind: .claude,
        rateLimits: .init(fiveHour: .init(usedPercentage: 31, resetsAt: now.addingTimeInterval(1800)),
                          sevenDay: .init(usedPercentage: 62, resetsAt: now.addingTimeInterval(86_400)))
    )
    telemetry.activityStartedAt = now.addingTimeInterval(-10)
    telemetry.runningSubagentCount = 2
    let git = GitDiffSnapshot(cwd: "/tmp", isGitRepo: true, branch: "footer-fixture", totalAdded: 4, totalDeleted: 2)
    let host = NSHostingView(rootView: WindowFooterView(model: controller.model, telemetry: telemetry, git: git))
    host.sizingOptions = []
    host.frame = NSRect(x: 0, y: 0, width: 1_240, height: LmuxTokens.Layout.footerHeight)
    controller.root.addSubview(host, positioned: .above, relativeTo: nil)
    defer { host.removeFromSuperview() }

    func showsBothQuotas(_ labels: [String]) -> Bool {
        labels.contains { $0.contains(modelName) && $0.contains("思考程度 High") && $0.contains("5h 31% ") && $0.contains("7d 62% ") }
    }

    _ = await waitFor(1) { showsBothQuotas(footerLabels(host)) }
    let wide = footerLabels(host)
    host.frame.size.width = 600
    _ = await waitFor(1) {
        showsBothQuotas(footerLabels(host))
    }
    let narrow = footerLabels(host)
    report.check("Mounted HUD Footer groups model, effort and both countdowns at minimum width",
                 showsBothQuotas(wide) && showsBothQuotas(narrow)
                     && narrow.contains { $0.contains(sessionName) && $0.contains("執行中") }
                     && narrow.contains { $0.contains("Context") } && narrow.contains { $0.contains("切換右側欄") },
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
