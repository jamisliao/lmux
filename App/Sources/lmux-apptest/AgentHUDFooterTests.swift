import AppKit
import SwiftUI
import LmuxTranscript
@testable import LmuxUI

@MainActor
func checkAgentHUDFooterLayout(_ report: Report) {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    var telemetry = PaneTelemetryDisplay(
        model: "claude-sonnet-with-a-long-model-name", contextUsedTokens: 50_000, contextLimitTokens: 200_000,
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
        [.status, .elapsed, .model, .subagents, .context, .quota, .git],
        [.status, .elapsed, .model, .subagents, .context, .quota],
        [.status, .elapsed, .model, .subagents, .context],
        [.status, .elapsed, .model],
        [.status, .model]
    ]
    let layouts = widths.map { WindowFooterView.visibleFields(at: $0, presentation: wide) }
    report.check("HUD footer retains status/model and sheds Git, quota, details, then elapsed", layouts == expected,
                 String(describing: layouts))
    report.check("HUD footer uses fixed model 16, status 15, and secondary 14 point sizes",
                 WindowFooterView.fontSize(for: .model) == 16
                 && WindowFooterView.fontSize(for: .status) == 15
                 && WindowFooterView.fontSize(for: .context) == 16
                 && WindowFooterView.fontSize(for: .quota) == 14)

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
    var telemetry = PaneTelemetryDisplay(
        model: modelName, contextUsedTokens: 50_000, contextLimitTokens: 200_000, contextPercent: 0.25,
        isActiveAgent: true, agentDisplay: .running(nil), agentKind: .claude,
        rateLimits: .init(fiveHour: .init(usedPercentage: 31))
    )
    telemetry.activityStartedAt = Date().addingTimeInterval(-10)
    telemetry.runningSubagentCount = 2
    let git = GitDiffSnapshot(cwd: "/tmp", isGitRepo: true, branch: "footer-fixture", totalAdded: 4, totalDeleted: 2)
    let host = NSHostingView(rootView: WindowFooterView(model: controller.model, telemetry: telemetry, git: git))
    host.sizingOptions = []
    host.frame = NSRect(x: 0, y: 0, width: 1_240, height: 32)
    controller.root.addSubview(host, positioned: .above, relativeTo: nil)
    defer { host.removeFromSuperview() }

    _ = await waitFor(1) { footerLabels(host).contains { $0.contains("31%") } }
    let wide = footerLabels(host)
    host.frame.size.width = 600
    _ = await waitFor(1) {
        let labels = footerLabels(host)
        return labels.contains { $0.contains(modelName) } && !labels.contains { $0.contains("31%") }
    }
    let narrow = footerLabels(host)
    report.check("Mounted HUD Footer keeps readable status, model, and Inspector controls at minimum width",
                 wide.contains { $0.contains("31%") } && !narrow.contains { $0.contains("31%") }
                     && narrow.contains { $0.contains("執行中") && $0.contains(modelName) }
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
