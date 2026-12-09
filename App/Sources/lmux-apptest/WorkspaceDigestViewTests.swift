// @feature: ask-context-ai-digest.feature

import Foundation
import LmuxSessions
import LmuxUI

// @scenario: 脈絡摘要分頁在模型不可用或尚無快取時顯示清楚狀態提示
@MainActor
func runWorkspaceDigestViewChecks(_ report: Report) {
    let start = Date(timeIntervalSince1970: 10_000)
    let end = start.addingTimeInterval(120)
    let chunk = WorkspaceDigestChunk(
        id: 1, sessionID: "session", cwd: "/digest",
        startTurn: 1, endTurn: 2, startTimestamp: start, endTimestamp: end,
        summary: "確認索引流程並補齊測試。", createdAt: end
    )
    let overview = "完成索引調整。待驗證跨工作區隔離。"
    let populated = WorkspaceDigestSnapshot(cwd: "/digest", overview: overview, chunks: [chunk])
    report.check(
        "cached Inspector content remains visible while the model is loading",
        InspectorDigestView.displayState(for: populated, availability: .modelNotReady)
            == .content(overview: overview, chunks: [chunk])
    )

    let timeline = WorkspaceDigestSnapshot(cwd: "/digest", chunks: [chunk])
    report.check(
        "Inspector shows the timeline while a workspace overview is missing",
        InspectorDigestView.displayState(for: timeline, availability: .available)
            == .content(overview: nil, chunks: [chunk])
    )

    let empty = WorkspaceDigestSnapshot(cwd: "/digest", overview: " \n ")
    report.check(
        "Inspector shows an empty state when the model is available and no digest is cached",
        InspectorDigestView.displayState(for: empty, availability: .available) == .empty
            && InspectorDigestView.displayState(for: nil, availability: .available) == .empty
    )

    let unavailableStates: [(LocalDigestAvailability, String, String)] = [
        (.unsupportedOS, "此 macOS 版本不支援脈絡摘要", "背景摘要需要 macOS 26 或更新版本。"),
        (.appleIntelligenceNotEnabled, "尚未啟用 Apple Intelligence",
         "請在「系統設定」的「Apple Intelligence 與 Siri」中啟用。"),
        (.modelNotReady, "本機模型尚未就緒", "模型就緒後，lmux 會在背景整理近期對話。"),
        (.unavailable("此裝置不支援 Apple Intelligence"), "本機摘要無法使用", "此裝置不支援 Apple Intelligence"),
    ]
    for (availability, title, detail) in unavailableStates {
        report.check(
            "Inspector explains empty cache for \(availability)",
            InspectorDigestView.displayState(for: empty, availability: availability)
                == .unavailable(title: title, detail: detail)
        )
    }
}
