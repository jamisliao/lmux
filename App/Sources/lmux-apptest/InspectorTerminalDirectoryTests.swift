import Foundation
import LmuxTerminal
@testable import LmuxUI

@MainActor
func runInspectorTerminalDirectory(_ report: Report) async -> Int32 {
    let base = paths.stateDir.appendingPathComponent("directory-fixture")
    let current = base.appendingPathComponent("current")
    let configured = base.appendingPathComponent("configured")
    let deleted = base.appendingPathComponent("deleted")
    let restoredID = "legacy-restored-directory"
    let fallbackID = "legacy-no-directory"

    do {
        for directory in [current, configured] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        // Write the old schema directly so the fixture cannot inherit new keys from the encoder.
        func pane(_ id: String, _ cwd: URL) -> [String: Any] {
            ["pane": ["id": id, "cwd": cwd.path]]
        }
        let validPanes: [String: Any] = [
            "axis": "vertical",
            "children": [pane("legacy-first-valid", current), pane("legacy-next-valid", base)],
        ]
        let restoredRoot: [String: Any] = [
            "axis": "horizontal",
            "children": [pane("legacy-deleted", deleted), validPanes],
        ]
        let workspaces: [[String: Any]] = [
            ["id": restoredID, "focusedPane": "legacy-deleted", "root": restoredRoot],
            ["id": fallbackID, "root": pane("legacy-only-deleted", deleted)],
        ]
        let layout: [String: Any] = [
            "version": 1,
            "selected": restoredID,
            "workspaces": workspaces,
        ]
        let config = paths.stateDir.appendingPathComponent("lmux-config")
        guard LmuxConfig.configFile == config else {
            report.check("lmux config is in the isolated state directory", false)
            return 1
        }
        try "command = /bin/sh\nworking-directory = \"\(configured.path)\"\n"
            .write(to: config, atomically: true, encoding: .utf8)
        try JSONSerialization.data(withJSONObject: layout).write(to: paths.layoutFile)
    } catch {
        report.check("wrote the legacy layout fixture", false, error.localizedDescription)
        return 1
    }

    let controller = makeController()
    controller.showInspectorTab(.terminal)
    if let legacy = controller.model.selected, legacy.id == restoredID {
        report.check("legacy layout selected the pane whose working directory was deleted",
                     legacy.focusedPane?.id == "legacy-deleted" && legacy.focusedPane?.cwd == nil)
        await checkInspectorShellDirectory(controller, legacy, expected: current,
                                            description: "the first valid terminal directory in the legacy layout",
                                            report: report)
    } else {
        report.check("restored the legacy workspace with multiple terminal directories", false)
    }
    if let fallback = controller.model.workspaces.first(where: { $0.id == fallbackID }) {
        controller.select(fallback)
        await checkInspectorShellDirectory(controller, fallback, expected: configured,
                                            description: "the configured directory when no legacy directory is valid",
                                            report: report)
    } else {
        report.check("restored the legacy workspace with no valid terminal directory", false)
    }

    let workspace = controller.newWorkspace(cwd: base.path)
    let cases: [(String?, URL, String)] = [
        (nil, base, "the workspace directory"),
        (current.path, current, "the current central directory"),
        (deleted.path, base, "the workspace directory after the central directory disappears"),
    ]
    for (reported, expected, description) in cases {
        if let pane = workspace.focusedPane, let reported {
            controller.paneDidChangeDirectory(pane, reported)
        }
        await checkInspectorShellDirectory(controller, workspace, expected: expected,
                                            description: description, report: report)
    }
    do {
        let file = current.appendingPathComponent("preview.md")
        try "# Inspector cwd fallback".write(to: file, atomically: true, encoding: .utf8)
        if let pane = workspace.focusedPane, let preview = controller.newPreviewTab(file, after: pane) {
            report.check("the focused central tab previews a file outside the workspace starting directory",
                         workspace.focusedPane === preview && preview.surface == nil && preview.cwd == current.path)
            await checkInspectorShellDirectory(controller, workspace, expected: base,
                                                description: "the workspace directory when a preview is focused",
                                                report: report)
            pane.cwd = base.path
            controller.moveTabToNewWorkspace(pane)
            if let moved = pane.workspace, moved !== workspace, controller.newPreviewTab(file, after: pane) != nil {
                await checkInspectorShellDirectory(controller, moved, expected: base,
                                                    description: "the moved workspace directory when a preview is focused",
                                                    report: report)
            } else {
                report.check("created a new workspace from the central terminal tab", false)
            }
        } else {
            report.check("created a central preview tab", false)
        }
    } catch {
        report.check("wrote the preview directory fixture", false, error.localizedDescription)
    }
    let saved = controller.newWorkspace(cwd: base.path)
    if let pane = saved.focusedPane { controller.paneDidChangeDirectory(pane, current.path) }
    controller.shutdown()
    let relaunched = makeController()
    if let restored = relaunched.model.selected, restored.id == saved.id {
        relaunched.showInspectorTab(.terminal)
        report.check("the saved pane starts in a different directory from its workspace",
                     restored.focusedPane?.cwd == current.path && restored.focusedPane?.reportedWorkingDirectory == nil)
        await checkInspectorShellDirectory(relaunched, restored, expected: base,
                                            description: "the persisted workspace starting directory", report: report)
    } else {
        report.check("restored the workspace that saved a starting directory", false)
    }
    return finish(report, relaunched)
}

@MainActor
private func checkInspectorShellDirectory(_ controller: LmuxController, _ workspace: Workspace,
                                          expected: URL, description: String, report: Report) async {
    controller.openInspectorTerminal(in: workspace, command: "/bin/sh")
    guard let right = workspace.inspectorTerminal else {
        report.check("right-side shell launched for \(description)", false)
        return
    }
    defer { controller.closeInspectorTerminal(right) }
    controller.root.layoutSubtreeIfNeeded()
    let focused = await inspectorTerminalWait {
        guard controller.window.firstResponder === right,
              let name = ClaudeProcess.name(right.foregroundPID), ClaudeProcess.shells.contains(name) else { return false }
        return right.viewportRows().rows.contains {
            let text = $0.text.trimmingCharacters(in: .whitespaces)
            return text.hasSuffix("$") || text.hasSuffix("#")
        }
    }
    report.check("shell for \(description) is attached, focused and running", focused)
    let output = expected.appendingPathComponent("inspector-pwd-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: output) }
    right.sendText("pwd -P > \(ClaudeCommand.shellQuote(output.path))\n")
    let expectedPath = realpath(expected.path, nil).map { path in
        defer { free(path) }
        return String(cString: path)
    } ?? expected.path
    let matches = await inspectorTerminalWait {
        guard let result = try? String(contentsOf: output, encoding: .utf8) else { return false }
        return result.trimmingCharacters(in: .newlines) == expectedPath
    }
    report.check("right-side shell launches from \(description)", matches,
                 (try? String(contentsOf: output, encoding: .utf8))?.trimmingCharacters(in: .newlines) ?? "no pwd output")
}
