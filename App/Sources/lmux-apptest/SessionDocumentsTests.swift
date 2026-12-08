import Foundation
import LmuxHooks
import LmuxTranscript
@testable import LmuxUI

@MainActor
func checkSessionDocuments(_ report: Report, controller c: LmuxController) async {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("session-docs-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let planMD = dir.appendingPathComponent("docs/plan.md")
    let reportHTML = dir.appendingPathComponent("preview/report.html")
    let swiftFile = dir.appendingPathComponent("src/App.swift")
    let deletedMD = dir.appendingPathComponent("docs/deleted.md")
    let codexMD = dir.appendingPathComponent("codex-notes.md")
    let codexHTML = dir.appendingPathComponent("codex-view.html")
    let codexMovedMD = dir.appendingPathComponent("codex-moved.md")
    let codexFnHTML = dir.appendingPathComponent("codex-fn.html")

    do {
        try FileManager.default.createDirectory(at: planMD.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: reportHTML.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: swiftFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("# Plan\n".utf8).write(to: planMD)
        try Data("<html><body>Report</body></html>".utf8).write(to: reportHTML)
        try Data("struct App {}\n".utf8).write(to: swiftFile)
        try Data("# Codex\n".utf8).write(to: codexMD)
        try Data("<h1>Codex</h1>".utf8).write(to: codexHTML)
        try Data("# Moved\n".utf8).write(to: codexMovedMD)
        try Data("<h1>Fn</h1>".utf8).write(to: codexFnHTML)

        // 1. Claude transcript: created .md + edited .html + ignored .swift + deleted .md + later edit keeps .created
        let claudeWS = c.newWorkspace(select: true)
        defer { c.closeWorkspace(claudeWS) }
        guard let claudePane = claudeWS.focusedPane else {
            report.check("session documents test has Claude pane", false)
            return
        }
        claudePane.cwd = dir.path
        let claudeTranscript = dir.appendingPathComponent("claude-session.jsonl")
        let claudeLines = [
            #"{"type":"user","uuid":"u1","parentUuid":null,"message":{"role":"user","content":"create plan and code"}}"#,
            #"{"type":"assistant","uuid":"a1","parentUuid":"u1","message":{"role":"assistant","id":"m1","model":"fixture","content":[{"type":"tool_use","id":"t1","name":"Write","input":{"file_path":"\#(planMD.path)"}},{"type":"tool_use","id":"t2","name":"Write","input":{"file_path":"\#(swiftFile.path)"}},{"type":"tool_use","id":"t3","name":"Write","input":{"file_path":"\#(deletedMD.path)"}}]}}"#,
            #"{"type":"user","uuid":"u1r","parentUuid":"a1","toolUseResult":{"type":"create","filePath":"\#(planMD.path)"},"message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"t1","content":"ok"}]}}"#,
            #"{"type":"user","uuid":"u2","parentUuid":"u1r","message":{"role":"user","content":"edit html"}}"#,
            #"{"type":"assistant","uuid":"a2","parentUuid":"u2","message":{"role":"assistant","id":"m2","model":"fixture","content":[{"type":"tool_use","id":"t4","name":"Edit","input":{"file_path":"\#(reportHTML.path)"}}]}}"#,
            #"{"type":"user","uuid":"u3","parentUuid":"a2","message":{"role":"user","content":"refine plan"}}"#,
            #"{"type":"assistant","uuid":"a3","parentUuid":"u3","message":{"role":"assistant","id":"m3","model":"fixture","content":[{"type":"tool_use","id":"t5","name":"Edit","input":{"file_path":"\#(planMD.path)"}}]}}"#
        ]
        try Data((claudeLines.joined(separator: "\n") + "\n").utf8).write(to: claudeTranscript)
        claudePane.agentKind = .claude
        claudePane.claudeSessionID = "claude-session"
        claudePane.transcriptPath = claudeTranscript.path

        c.showInspectorTab(.documents)
        let claudeLoaded = await waitFor(2) { claudePane.sessionDocuments.count == 2 }
        let docs = claudePane.sessionDocuments
        let firstIsPlan = docs.first?.url.lastPathComponent == "plan.md"
            && docs.first?.kind == .markdown
            && docs.first?.change == .created
        let secondIsReport = docs.dropFirst().first?.url.lastPathComponent == "report.html"
            && docs.dropFirst().first?.kind == .html
            && docs.dropFirst().first?.change == .edited
        report.check("Claude session documents list existing .md and .html newest-first while preserving created status",
                     claudeLoaded && firstIsPlan && secondIsReport,
                     "docs=\(docs.map { "\($0.url.lastPathComponent):\($0.kind):\($0.change)" })")

        // 2. Clicking opens preview in right Inspector and opening in new tab + closing tab retains document
        if let first = docs.first {
            c.openSessionDocument(first, in: claudePane, newTab: false)
            let openedPreview = c.model.inspectorTab == .preview
                && c.model.lastNonAskInspectorTab == .preview
                && c.model.inspectorPreviewURLByWorkspace[claudeWS.id]?.lastPathComponent == "plan.md"
            c.openSessionDocument(first, in: claudePane, newTab: true)
            let previewTab = claudeWS.panes.first { $0.preview != nil }
            let openedTab = previewTab?.preview?.fileURL.lastPathComponent == "plan.md"
            if let previewTab { c.closePane(previewTab) }
            c.showInspectorTab(.documents)
            report.check("clicking opens Inspector preview or new preview tab and keeps document after closing",
                         openedPreview && openedTab && claudePane.sessionDocuments.contains(where: { $0.url.lastPathComponent == "plan.md" }),
                         "preview=\(openedPreview) tab=\(openedTab)")
        }

        // 3. SessionEnd -> SessionStart(resume) restores session documents without stale hover short-circuit
        func claudeHook(_ name: String, source: String? = nil) throws {
            var payload: [String: Any] = [
                "hook_event_name": name,
                "session_id": "claude-session",
                "transcript_path": claudeTranscript.path
            ]
            if let source { payload["source"] = source }
            var event = try HookEvent(paneID: claudePane.id, payload: payload)
            event.claudePGID = claudePane.foregroundPID
            c.handleHook(event)
        }
        try claudeHook("SessionEnd")
        let clearedOnEnd = claudePane.sessionDocuments.isEmpty
        try claudeHook("SessionStart", source: "resume")
        let restoredOnResume = await waitFor(2) { claudePane.sessionDocuments.count == 2 }
        report.check("SessionEnd clears session documents and SessionStart(resume) restores them from transcript",
                     clearedOnEnd && restoredOnResume,
                     "cleared=\(clearedOnEnd) restored=\(restoredOnResume) count=\(claudePane.sessionDocuments.count)")

        // 4. Deleting a file before clicking does not open broken preview and auto-hides it
        if let reportDoc = claudePane.sessionDocuments.first(where: { $0.url.lastPathComponent == "report.html" }) {
            try FileManager.default.removeItem(at: reportHTML)
            c.showInspectorTab(.documents)
            let removedOnTab = claudePane.sessionDocuments.count == 1
            // Also verify stale doc passed directly to openSessionDocument does not switch to .preview
            c.openSessionDocument(reportDoc, in: claudePane, newTab: false)
            let stayedOnDocs = c.model.inspectorTab == .documents && claudePane.sessionDocuments.count == 1
            report.check("deleted .md/.html files are auto-hidden on tab refresh and ignored on stale click",
                         removedOnTab && stayedOnDocs,
                         "removed=\(removedOnTab) stayed=\(stayedOnDocs)")
        }

        // 5. Returning from Ask back to .documents refreshes deleted files
        if let tok = c.token(for: claudePane) {
            c.showInspectorTab(.documents)
            let spec: [String: Any] = [
                "intro": "doc sync",
                "questions": [["id": "q1", "question": "Proceed?", "allowFreeText": true]]
            ]
            let created = c.handleControl(["cmd": "ask-create", "token": tok, "lenient": true, "spec": spec])
            let askSid = created["sessionId"] as? String ?? ""
            let switchedToAsk = c.model.inspectorTab == .ask && c.model.lastNonAskInspectorTab == .documents
            try FileManager.default.removeItem(at: planMD)
            c.model.askStore.cancel(sessionID: askSid)
            c.syncInspectorForFocusedPane()
            let returnedAndRefreshed = c.model.inspectorTab == .documents && claudePane.sessionDocuments.isEmpty
            report.check("returning from Ask to Documents restores the tab and hides files deleted in the meantime",
                         switchedToAsk && returnedAndRefreshed,
                         "ask=\(switchedToAsk) returned=\(returnedAndRefreshed) docs=\(claudePane.sessionDocuments.count)")
        }

        // 6. Codex rollout resolves relative paths using session_meta.cwd even if pane.cwd differs
        let codexWS = c.newWorkspace(select: true)
        defer { c.closeWorkspace(codexWS) }
        guard let codexPane = codexWS.focusedPane else {
            report.check("session documents test has Codex pane", false)
            return
        }
        codexPane.cwd = "/tmp"
        let codexRollout = dir.appendingPathComponent("rollout-codex-docs.jsonl")
        let patchInput = "*** Begin Patch\n*** Add File: codex-notes.md\n+# Codex\n*** Update File: codex-view.html\n@@\n+<h1>Codex</h1>\n*** Update File: old.md\n*** Move to: codex-moved.md\n@@\n+# Moved\n*** End Patch"
        let fnPatchInput = "*** Begin Patch\n*** Add File: codex-fn.html\n+<h1>Fn</h1>\n*** End Patch"
        func jsonLine(_ obj: [String: Any]) throws -> String {
            String(decoding: try JSONSerialization.data(withJSONObject: obj), as: UTF8.self)
        }
        let codexLines = try [
            jsonLine(["type": "session_meta", "payload": ["id": "codex-doc-session", "cwd": dir.path]]),
            jsonLine(["type": "event_msg", "payload": ["type": "user_message", "message": "write codex docs"]]),
            jsonLine(["type": "response_item", "payload": ["type": "custom_tool_call", "name": "apply_patch", "input": patchInput]]),
            jsonLine(["type": "response_item", "payload": ["type": "function_call", "name": "apply_patch", "arguments": jsonLine(["input": fnPatchInput])]])
        ]
        try Data((codexLines.joined(separator: "\n") + "\n").utf8).write(to: codexRollout)
        codexPane.agentKind = .codex
        codexPane.claudeSessionID = "codex-doc-session"
        codexPane.transcriptPath = codexRollout.path

        c.showInspectorTab(.documents)
        let codexLoaded = await waitFor(2) { codexPane.sessionDocuments.count == 4 }
        let codexNames = Set(codexPane.sessionDocuments.map(\.url.lastPathComponent))
        let expectedNames: Set<String> = ["codex-notes.md", "codex-view.html", "codex-moved.md", "codex-fn.html"]
        let codexCreated = codexPane.sessionDocuments.first { $0.url.lastPathComponent == "codex-notes.md" }?.change == .created
        let codexEdited = codexPane.sessionDocuments.first { $0.url.lastPathComponent == "codex-moved.md" }?.change == .edited
        report.check("Codex session documents resolve session_meta.cwd relative paths across Add/Update/Move/function_call",
                     codexLoaded && codexNames == expectedNames && codexCreated && codexEdited,
                     "codex=\(codexPane.sessionDocuments.map { "\($0.url.lastPathComponent):\($0.change)" })")

        // 7. Display path helper and Persistence round-trip for .documents
        let relDisplay = InspectorDocumentsView.displayPath(for: codexMD, workspaceCwd: dir.path)
        c.showInspectorTab(.documents)
        let layout = c.snapshotLayout()
        let encoded = try JSONEncoder().encode(layout)
        let decoded = try JSONDecoder().decode(LayoutFile.self, from: encoded)
        report.check("InspectorDocumentsView formats relative path and LayoutFile round-trips .documents tab",
                     relDisplay == "codex-notes.md" && decoded.inspectorTab == .documents,
                     "rel=\(relDisplay) tab=\(decoded.inspectorTab)")

        // 8. Session switch clears old session documents
        codexPane.claudeSessionID = "codex-next-session"
        report.check("changing session ID clears previous session documents",
                     codexPane.sessionDocuments.isEmpty)
    } catch {
        report.check("session documents fixture succeeded", false, String(describing: error))
    }
}
