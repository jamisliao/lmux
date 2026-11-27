// @feature: inspector-terminal.feature
// @scenario: 收合後可點擊中央已印出的折行路徑並在右側預覽

import AppKit
import GhosttyKit
import LmuxTerminal
@testable import LmuxUI

@MainActor
func runInspectorTerminalReflow(_ controller: LmuxController, _ report: Report, preview: Bool) async -> Int32 {
    let originalInspector: SurfaceView?
    if preview {
        guard let workspace = controller.model.selected else {
            report.check("workspace exists", false)
            return finish(report, controller)
        }
        controller.showInspectorTab(.terminal)
        controller.openInspectorTerminal(in: workspace, command: "/bin/sh")
        controller.root.layoutSubtreeIfNeeded()
        guard let right = workspace.inspectorTerminal else {
            report.check("the original Inspector shell exists", false)
            return finish(report, controller)
        }
        originalInspector = right
        let attached = await inspectorTerminalWait {
            return right.window === controller.window && controller.window.firstResponder === right
        }
        report.check("Inspector terminal mounts and takes focus", attached)
        right.sendText("preview_state=inspector; echo before-preview\n")
        let printed = await inspectorTerminalWait {
            right.viewportRows().rows.contains { $0.text == "before-preview" }
        }
        report.check("the original Inspector shell has output before preview", printed)
    } else {
        originalInspector = nil
        controller.showInspectorTab(.preview)
    }
    controller.root.layoutSubtreeIfNeeded()
    guard let terminal = controller.model.selected?.focusedPane?.surface,
          let surface = terminal.surface else {
        report.check("central terminal exists", false)
        return finish(report, controller)
    }
    let columns = Int(ghostty_surface_size(surface).columns)
    guard columns > 24 else {
        report.check("central terminal has enough columns for the fixture", false)
        return finish(report, controller)
    }
    let fixture = FileManager.default.temporaryDirectory
    let prefix = preview ? fixture.path + "/" : "/tmp/"
    guard prefix.count < columns else {
        report.check("fixture directory is shorter than the terminal width", false)
        return finish(report, controller)
    }
    let path = prefix + String(repeating: "a", count: columns - prefix.count) + "-tail.md"
    if preview {
        do { try "# Inspector terminal preview".write(toFile: path, atomically: true, encoding: .utf8) }
        catch {
            report.check("created a local Markdown fixture", false)
            return finish(report, controller)
        }
    }
    defer { if preview { try? FileManager.default.removeItem(atPath: path) } }
    report.check("wrote the path once to the PTY", terminal.printOutput(path + "\r\n"))
    let wrapped = await inspectorTerminalWait {
        let rows = terminal.viewportRows().rows.map(\.text)
        return rows.contains { $0.hasPrefix(prefix + "aaa") } &&
            rows.contains { $0.hasPrefix("-tail.md") }
    }
    report.check("the path wraps across two physical rows", wrapped)
    controller.toggleInspector()
    controller.root.layoutSubtreeIfNeeded()
    report.check("collapsing the Inspector increases the terminal width",
                 Int(ghostty_surface_size(surface).columns) >= path.count)
    let reflowed = await inspectorTerminalWait {
        terminal.viewportRows().rows.contains { $0.text.hasPrefix(path) }
    }
    report.check("existing PTY output reflows into one row", reflowed)
    if let original = originalInspector {
        let retained = controller.model.selected?.inspectorTerminal === original && original.surface != nil
        report.check("collapse preserves the exact original Inspector shell", retained)
        guard retained, reflowed else { return finish(report, controller) }
        let viewport = terminal.viewportRows()
        guard let row = viewport.rows.first(where: { $0.text.hasPrefix(path) }) else {
            report.check("reflowed row remains visible", false)
            return finish(report, controller)
        }
        var chosenPath: URL?
        LmuxController.openMenuTestHook = { url in chosenPath = url; return .inspectorPreview }
        defer { LmuxController.openMenuTestHook = nil }
        let size = ghostty_surface_size(surface)
        let scale = controller.window.backingScaleFactor
        let point = terminal.convert(NSPoint(x: terminal.terminalPadding.width + CGFloat(size.cell_width_px) * 2 / scale,
                                             y: terminal.bounds.height - row.top - viewport.rowHeight / 2), to: nil)
        for type: NSEvent.EventType in [.mouseMoved, .leftMouseDown, .leftMouseUp] {
            if let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: .command,
                                              timestamp: 0, windowNumber: controller.window.windowNumber,
                                              context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                switch type {
                case .mouseMoved: terminal.mouseMoved(with: event)
                case .leftMouseDown: terminal.mouseDown(with: event)
                default: terminal.mouseUp(with: event)
                }
            }
        }
        let opened = await inspectorTerminalWait { controller.model.inspectorVisible && controller.model.inspectorTab == .preview }
        report.check("⌘-click opens the complete path in the Inspector",
                     opened && chosenPath?.resolvingSymlinksInPath().path == URL(fileURLWithPath: path).resolvingSymlinksInPath().path,
                     "menu path: \(chosenPath?.path ?? "none"), expected: \(path)")
        if let preview = controller.previewCoordinator.previewView {
            let deadline = ContinuousClock.now + .seconds(3)
            var rendered = false
            while ContinuousClock.now < deadline && !rendered {
                let heading = try? await preview.webView.evaluateJavaScript("document.querySelector('h1')?.textContent") as? String
                rendered = heading == "Inspector terminal preview"
                if !rendered { try? await Task.sleep(for: .milliseconds(20)) }
            }
            report.check("the Inspector rendered the Markdown fixture", rendered)
        } else {
            report.check("the Inspector created a preview view", false)
        }
        await clickInspectorTerminalTab(controller)
        let resumed = await inspectorTerminalWait { controller.visibleInspectorTerminal === original }
        report.check("the original shell is mounted after preview", resumed)
        original.sendText("printf 'after-%s\\n' \"$preview_state\"\n")
        let stateRetained = await inspectorTerminalWait {
            let output = original.viewportRows().rows.map(\.text)
            return output.contains("before-preview") && output.contains("after-inspector")
        }
        report.check("returning from preview preserves the shell's state and output", stateRetained)
    }
    return finish(report, controller)
}
