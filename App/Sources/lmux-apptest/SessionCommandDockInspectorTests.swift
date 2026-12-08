// @feature: session-command-dock.feature
// @scenario: 用中間圖示切換 Inspector 終端機
// @scenario: 從 Session 文件開啟右側即時預覽
import AppKit
import LmuxHooks
import LmuxTerminal
import LmuxTranscript
@testable import LmuxUI

@MainActor
private func findInspectorButton(in root: AnyObject, titled title: String) -> AnyObject? {
    if let titleVal = root.accessibilityTitle?(), titleVal == title {
        return root
    }
    if let labelVal = root.accessibilityLabel?(), labelVal == title {
        return root
    }
    if let btn = root as? NSButton, btn.title == title {
        return btn
    }
    let children = root.accessibilityChildren?() ?? []
    for child in children {
        if let found = findInspectorButton(in: child as AnyObject, titled: title) {
            return found
        }
    }
    return nil
}

@MainActor
private func clickInspectorElement(_ element: AnyObject, in host: NSView) async -> Bool {
    guard let w = host.window else { return false }
    host.layoutSubtreeIfNeeded()
    let screenFrame = (element as? NSAccessibilityElementProtocol)?.accessibilityFrame() ?? .zero
    if screenFrame.width > 0 && screenFrame.height > 0 {
        let winPt = w.convertPoint(fromScreen: NSPoint(x: screenFrame.midX, y: screenFrame.midY))
        let local = host.convert(winPt, from: nil)
        if host.bounds.contains(local) {
            await click(host, at: local)
            return true
        }
    }
    if let button = element as? NSAccessibilityButton, button.accessibilityPerformPress() {
        await sleepMs(60)
        return true
    }
    if let nsBtn = element as? NSButton {
        nsBtn.performClick(nil)
        await sleepMs(60)
        return true
    }
    return false
}

@MainActor
private func waitForInspectorDocument(
    _ controller: LmuxController,
    file: URL,
    marker: String
) async -> (loaded: Bool, detail: String) {
    func documentPath(_ url: URL?) -> String? {
        url.flatMap { PreviewSchemeHandler.file(for: $0) ?? ($0.isFileURL ? $0 : nil) }
            .map { PreviewTarget.canonicalPath($0.path) }
    }
    let expectedPath = PreviewTarget.canonicalPath(file.path)
    let started = ProcessInfo.processInfo.systemUptime
    let deadline = started + 5 // Same cold WKWebView allowance as the other preview app tests.
    var detail = "preview view unavailable"
    repeat {
        if let preview = controller.previewCoordinator.previewView {
            let webView = preview.webView
            let pending = preview.pendingShowURL ?? preview.activeNavigationURL
            let status = "url=\(webView.url?.absoluteString ?? "nil") loading=\(webView.isLoading) pending=\(pending?.absoluteString ?? "nil")"
            guard !webView.isLoading, documentPath(webView.url) == expectedPath else {
                detail = status
                await sleepMs(40)
                continue
            }
            do {
                let value = try await webView.evaluateJavaScript(
                    "({url: document.URL, ready: document.readyState, body: document.body?.innerText ?? ''})"
                )
                if let page = value as? [String: String] {
                    let url = page["url"].flatMap(URL.init(string:))
                    let body = page["body"] ?? ""
                    detail = "\(status) DOM=\(url?.absoluteString ?? "nil") ready=\(page["ready"] ?? "nil") body=\(body.prefix(160))"
                    if documentPath(url) == expectedPath,
                       page["ready"] == "complete", body.contains(marker) {
                        let seconds = ProcessInfo.processInfo.systemUptime - started
                        return (true, String(format: "loaded in %.2fs ", seconds) + detail)
                    }
                } else {
                    detail = "unexpected JavaScript result for \(webView.url?.absoluteString ?? "nil")"
                }
            } catch {
                let error = error as NSError
                detail = "url=\(webView.url?.absoluteString ?? "nil") loading=\(webView.isLoading) JS=\(error.domain)/\(error.code) \(error.localizedDescription)"
            }
        }
        await sleepMs(40)
    } while ProcessInfo.processInfo.systemUptime < deadline
    let seconds = ProcessInfo.processInfo.systemUptime - started
    return (false, String(format: "not loaded after %.2fs ", seconds) + detail)
}

@MainActor
func runSessionCommandDockInspectorTerminal() async -> Int32 {
    let report = Report()
    report.section = "session-command-dock/inspector-terminal"
    let controller = makeSessionCommandDockController()

    guard let ws1 = controller.model.selected, let pane1 = ws1.focusedPane else {
        report.check("initial workspace and pane exist", false)
        return finish(report, controller)
    }
    _ = await sinks.waitReady(pane1.id)
    controller.showInspectorTab(.preview)
    controller.root.layoutSubtreeIfNeeded()
    controller.ensureFocus()

    let dock = controller.root.content.commandDockView

    // 1. Clicking middle dock button from another Inspector tab switches to `.terminal` and immediately launches a live shell.
    await click(dock.terminalButton, at: NSPoint(x: dock.terminalButton.bounds.midX, y: dock.terminalButton.bounds.midY))
    _ = await waitFor(3) { ws1.inspectorTerminal != nil && (ws1.inspectorTerminal?.foregroundPID ?? 0) > 0 }
    controller.root.layoutSubtreeIfNeeded()
    let shell1 = ws1.inspectorTerminal
    report.check("clicking terminalButton from .preview opens .terminal tab",
                 controller.model.inspectorVisible
                 && controller.model.inspectorTab == .terminal
                 && !controller.root.rightInspectorHost.isHidden)
    report.check("terminalButton reports expanded accessibilityValue",
                 (dock.terminalButton.accessibilityValue() as? String) == "已展開",
                 "val=\((dock.terminalButton.accessibilityValue() as? String) ?? "nil")")
    report.check("clicking terminalButton immediately launches live shell in Inspector terminal",
                 shell1 != nil && (shell1?.foregroundPID ?? 0) > 0,
                 "pid=\(shell1?.foregroundPID ?? 0)")

    // 3. Clicking middle dock button while `.terminal` is visible toggles Inspector closed and returns focus to pane1.
    await click(dock.terminalButton, at: NSPoint(x: dock.terminalButton.bounds.midX, y: dock.terminalButton.bounds.midY))
    await sleepMs(100)
    controller.root.layoutSubtreeIfNeeded()
    report.check("clicking terminalButton while .terminal visible collapses Inspector and returns focus",
                 !controller.model.inspectorVisible
                 && controller.root.rightInspectorHost.isHidden
                 && controller.window.firstResponder === pane1.surface,
                 "visible=\(controller.model.inspectorVisible) hidden=\(controller.root.rightInspectorHost.isHidden)")
    report.check("terminalButton reports collapsed accessibilityValue",
                 (dock.terminalButton.accessibilityValue() as? String) == "已收合",
                 "val=\((dock.terminalButton.accessibilityValue() as? String) ?? "nil")")

    // 4. Reopening via terminalButton keeps the exact same SurfaceView and live shell.
    await click(dock.terminalButton, at: NSPoint(x: dock.terminalButton.bounds.midX, y: dock.terminalButton.bounds.midY))
    await sleepMs(100)
    controller.root.layoutSubtreeIfNeeded()
    report.check("reopening Inspector keeps the same SurfaceView and shell PID",
                 controller.model.inspectorVisible
                 && controller.model.inspectorTab == .terminal
                 && ws1.inspectorTerminal === shell1
                 && (ws1.inspectorTerminal?.foregroundPID ?? 0) > 0)

    // 5. Narrow window temporarily hides rightInspectorHost; widening restores it cleanly.
    controller.window.setFrame(NSRect(x: 0, y: 0, width: 320, height: 600), display: false)
    controller.root.layoutSubtreeIfNeeded()
    report.check("narrow window temporarily hides Inspector host while dock stays usable",
                 controller.root.rightInspectorHost.isHidden && !dock.isHidden)
    controller.window.setFrame(NSRect(x: 0, y: 0, width: 1280, height: 800), display: false)
    controller.root.layoutSubtreeIfNeeded()
    report.check("restoring window width brings Inspector host back with same shell",
                 !controller.root.rightInspectorHost.isHidden && ws1.inspectorTerminal === shell1)

    // 6. Workspace 2 does NOT share Workspace 1's Inspector shell.
    let dir2 = paths.stateDir.appendingPathComponent("workspace2", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir2, withIntermediateDirectories: true)
    let ws2 = controller.newWorkspace(cwd: dir2.path, select: true)
    if let p2 = ws2.focusedPane { _ = await sinks.waitReady(p2.id) }
    controller.openInspectorTerminal(in: ws2)
    _ = await waitFor(3) { ws2.inspectorTerminal != nil && (ws2.inspectorTerminal?.foregroundPID ?? 0) > 0 }
    report.check("Workspace 2 owns a separate Inspector shell instance",
                 ws2.inspectorTerminal != nil && ws2.inspectorTerminal !== shell1)

    controller.select(ws1)
    controller.root.layoutSubtreeIfNeeded()
    report.check("switching back to Workspace 1 retains its original shell",
                 ws1.inspectorTerminal === shell1)

    return finish(report, controller)
}

@MainActor
private func findDocRowElement(in root: AnyObject, containing needle: String) -> AnyObject? {
    let role = root.accessibilityRole?()
    if role == .button || root is NSAccessibilityButton || root is NSButton {
        let label = (root.accessibilityLabel?() ?? "") + " " + (root.accessibilityTitle?() ?? "") + " " + (root.accessibilityHelp?() ?? "")
        if label.contains(needle) && !label.contains("新 tab") {
            return root
        }
    }
    let children = root.accessibilityChildren?() ?? []
    for child in children {
        if let hit = findDocRowElement(in: child as AnyObject, containing: needle) {
            return hit
        }
    }
    return nil
}

@MainActor
func runSessionCommandDockDocumentsPreview() async -> Int32 {
    let report = Report()
    report.section = "session-command-dock/documents-preview"
    let controller = makeSessionCommandDockController()

    guard let ws = controller.model.selected, let pane = ws.focusedPane else {
        report.check("initial workspace and pane exist", false)
        return finish(report, controller)
    }
    _ = await sinks.waitReady(pane.id)

    let wsDir = paths.stateDir.appendingPathComponent("workspace", isDirectory: true)
    let planMD = wsDir.appendingPathComponent("docs/plan.md")
    let reportHTML = wsDir.appendingPathComponent("preview/report.html")
    try? FileManager.default.createDirectory(at: planMD.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: reportHTML.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data("# Plan Title\n\n- Alpha item\n".utf8).write(to: planMD)
    try? Data("<html><body><h1>HTML Report Title</h1></body></html>".utf8).write(to: reportHTML)

    let transcript = paths.stateDir.appendingPathComponent("docs-session.jsonl")
    func jsonLine(_ obj: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: obj)
        return String(decoding: data, as: UTF8.self) + "\n"
    }
    let lines = [
        jsonLine(["type": "user", "uuid": "u1", "message": ["role": "user", "content": "create docs"]]),
        jsonLine(["type": "assistant", "uuid": "a1", "parentUuid": "u1", "message": [
            "role": "assistant",
            "id": "m1",
            "model": "fixture",
            "content": [
                ["type": "tool_use", "id": "t1", "name": "Write", "input": ["file_path": planMD.path]],
                ["type": "tool_use", "id": "t2", "name": "Write", "input": ["file_path": reportHTML.path]],
            ],
        ]]),
    ]
    try? Data(lines.joined().utf8).write(to: transcript)
    pane.cwd = wsDir.path
    pane.agentKind = .claude
    pane.claudeSessionID = "docs-sess-1"
    pane.transcriptPath = transcript.path

    controller.root.layoutSubtreeIfNeeded()
    let dock = controller.root.content.commandDockView

    // 1. Click right dock icon -> switches Inspector to `.documents` and lists plan.md + report.html.
    await click(dock.documentsButton, at: NSPoint(x: dock.documentsButton.bounds.midX, y: dock.documentsButton.bounds.midY))
    _ = await waitFor(3) {
        controller.model.inspectorVisible
        && controller.model.inspectorTab == .documents
        && pane.sessionDocuments.count == 2
    }
    controller.root.layoutSubtreeIfNeeded()
    report.check("clicking documentsButton opens .documents and loads Markdown + HTML documents",
                 controller.model.inspectorVisible && controller.model.inspectorTab == .documents && pane.sessionDocuments.count == 2,
                 "docs=\(pane.sessionDocuments.map(\.url.lastPathComponent))")

    // 2. Click Markdown row -> opens right Inspector `.preview` and renders Markdown marker.
    var clickedMD = false
    if let mdBtn = findDocRowElement(in: controller.root.rightInspectorHost, containing: "plan.md") {
        clickedMD = await clickInspectorElement(mdBtn, in: controller.root.rightInspectorHost)
    }
    let mdReady = await waitFor(3) {
        controller.model.inspectorTab == .preview
        && controller.model.inspectorPreviewURLByWorkspace[ws.id]?.lastPathComponent == "plan.md"
        && controller.previewCoordinator.previewView != nil
    }
    let mdDocument = await waitForInspectorDocument(controller, file: planMD, marker: "Plan Title")
    report.check("clicking Markdown row renders plan.md in right Inspector preview",
                 clickedMD && mdReady && mdDocument.loaded,
                 "clicked=\(clickedMD) selected=\(mdReady) \(mdDocument.detail)")

    // 3. Keyboard reachability check: Inspector preview responds cleanly & ensureFocus() keeps it when focused.
    if let webView = controller.previewCoordinator.previewView?.webView {
        controller.window.makeFirstResponder(webView)
        controller.ensureFocus()
        report.check("opened Inspector preview remains keyboard-reachable under ensureFocus",
                     (controller.window.firstResponder as? NSView)?.isDescendant(of: controller.previewCoordinator.previewView!) == true)
    }

    // 4. Return to Documents via dock button and click HTML row -> renders HTML in right Inspector preview.
    await click(dock.documentsButton, at: NSPoint(x: dock.documentsButton.bounds.midX, y: dock.documentsButton.bounds.midY))
    _ = await waitFor(2) { controller.model.inspectorTab == .documents }
    await sleepMs(60)
    var clickedHTML = false
    if let htmlBtn = findDocRowElement(in: controller.root.rightInspectorHost, containing: "report.html") {
        clickedHTML = await clickInspectorElement(htmlBtn, in: controller.root.rightInspectorHost)
    }
    let htmlReady = await waitFor(3) {
        controller.model.inspectorTab == .preview
        && controller.model.inspectorPreviewURLByWorkspace[ws.id]?.lastPathComponent == "report.html"
    }
    let htmlDocument = await waitForInspectorDocument(controller, file: reportHTML, marker: "HTML Report Title")
    report.check("clicking HTML row renders report.html in right Inspector preview",
                 clickedHTML && htmlReady && htmlDocument.loaded,
                 "clicked=\(clickedHTML) selected=\(htmlReady) \(htmlDocument.detail)")

    // 5. Switch to another Claude session tab without documents -> Documents view switches to empty state,
    // and switching back restores the original session's document list.
    await click(dock.documentsButton, at: NSPoint(x: dock.documentsButton.bounds.midX, y: dock.documentsButton.bounds.midY))
    _ = await waitFor(2) { controller.model.inspectorTab == .documents }
    let tab2 = controller.newTab(pane)
    if let tab2 {
        _ = await sinks.waitReady(tab2.id)
        let emptyTranscript = paths.stateDir.appendingPathComponent("docs-session-empty.jsonl")
        try? Data().write(to: emptyTranscript)
        tab2.agentKind = .claude
        tab2.claudeSessionID = "docs-sess-2"
        tab2.transcriptPath = emptyTranscript.path
        controller.syncInspectorForFocusedPane()
    }
    let emptyShown = await waitFor(2) {
        traceTexts(in: controller.root.rightInspectorHost).contains { $0.contains("尚無 .md / .html 文件") }
    }
    report.check("switching source updates Documents Inspector to empty state",
                 (tab2?.sessionDocuments.isEmpty ?? false) && emptyShown,
                 "texts=\(traceTexts(in: controller.root.rightInspectorHost))")

    controller.selectTab(pane)
    controller.syncInspectorForFocusedPane()
    let restoredDocs = await waitFor(2) {
        findDocRowElement(in: controller.root.rightInspectorHost, containing: "plan.md") != nil
    }
    report.check("switching back restores current session's documents list", restoredDocs)

    return finish(report, controller)
}
