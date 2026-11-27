// @feature: inspector-terminal.feature
// @scenario: 從目前中央終端機的工作目錄開啟右側 shell
// @scenario: 中央終端機未回報目錄時從 workspace 的工作目錄開始
// @scenario: 由右側終端機收合後，鍵盤回到中央且右側指令繼續執行
// @scenario: 收合後可點擊中央已印出的折行路徑並在右側預覽
// @scenario: 切換 workspace 時各自保留右側 shell
// @scenario: 明確關閉右側終端機後可以開啟新的 shell

import AppKit
import Foundation
import GhosttyKit
import LmuxTerminal
@testable import LmuxUI

@MainActor
func runInspectorTerminal(_ name: String?) async -> Int32 {
    let cases = ["reflow", "ownership", "directory", "collapse", "preview"]
    if let name, !cases.contains(name) {
        print("FAIL [inspector-terminal] unknown case; expected \(cases.joined(separator: ", "))")
        return 2
    }
    let report = Report()
    report.section = "inspector-terminal/\(name ?? "reflow")"
    let controller = makeController()
    if name == "directory" {
        let base = FileManager.default.temporaryDirectory
        let child = base.appendingPathComponent("inspector-cwd-" + UUID().uuidString)
        do { try FileManager.default.createDirectory(at: child, withIntermediateDirectories: false) }
        catch {
            report.check("created working directory fixture", false)
            return finish(report, controller)
        }
        defer { try? FileManager.default.removeItem(at: child) }
        let workspace = controller.newWorkspace(cwd: base.path)
        controller.showInspectorTab(.terminal)
        let missing = child.appendingPathComponent("deleted")
        let cases: [(String?, URL, String)] = [
            (child.path, child, "current central directory"),
            (nil, base, "workspace directory"),
            (missing.path, base, "workspace directory after the central directory disappears"),
        ]
        for (reported, expected, description) in cases {
            workspace.focusedPane?.cwd = reported
            controller.openInspectorTerminal(in: workspace, command: "/bin/sh")
            guard let right = workspace.inspectorTerminal else {
                report.check("right-side shell launched", false)
                continue
            }
            controller.root.layoutSubtreeIfNeeded()
            let focused = await inspectorTerminalWait {
                controller.window.firstResponder === right && right.foregroundPID > 0
            }
            report.check("shell is attached, focused and running", focused)
            let output = base.appendingPathComponent("inspector-pwd-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: output) }
            right.sendText("pwd -P > '\(output.path)'\n")
            let matches = await inspectorTerminalWait {
                guard let result = try? String(contentsOf: output, encoding: .utf8) else { return false }
                let actual = URL(fileURLWithPath: result.trimmingCharacters(in: .newlines))
                return actual.resolvingSymlinksInPath().path == expected.resolvingSymlinksInPath().path
            }
            report.check("right-side shell launches from \(description)", matches, (try? String(contentsOf: output, encoding: .utf8)) ?? "no pwd output")
            controller.closeInspectorTerminal(right)
        }
        return finish(report, controller)
    }
    if name == "ownership" {
        guard let first = controller.model.selected else {
            report.check("workspace exists", false)
            return finish(report, controller)
        }
        let second = controller.newWorkspace(select: false)
        controller.openInspectorTerminal(in: first, command: "/bin/sh")
        let original = first.inspectorTerminal
        controller.openInspectorTerminal(in: first, command: "/bin/sh")
        controller.showInspectorTab(.terminal)
        controller.select(second)
        report.check("a newly selected workspace has no Inspector shell", second.inspectorTerminal == nil)
        controller.openInspectorTerminal(in: second, command: "/bin/sh")
        report.check("owned shell is reused", original != nil && original === first.inspectorTerminal)
        report.check("workspaces have separate surfaces",
                     second.inspectorTerminal != nil && second.inspectorTerminal !== original)
        report.check("central panes are unaffected", first.panes.count == 1 && second.panes.count == 1)
        controller.select(first)
        controller.root.layoutSubtreeIfNeeded()
        let remounted = await inspectorTerminalWait {
            controller.visibleInspectorTerminal != nil && controller.visibleInspectorTerminal === original
        }
        report.check("returning to the first workspace remounts its original shell", remounted)
        if let original {
            controller.window.makeFirstResponder(original)
            controller.menuClosePane(nil)
        }
        report.check("Close Pane leaves both central workspaces in place",
                     controller.model.workspaces.contains { $0 === first } && first.panes.count == 1)
        report.check("explicit close frees the first surface", original?.surface == nil && first.inspectorTerminal == nil)
        report.check("closing one shell preserves the other", second.inspectorTerminal?.surface != nil)
        controller.openInspectorTerminal(in: first, command: "/bin/sh")
        report.check("reopening starts a fresh right-side shell", first.inspectorTerminal != nil && first.inspectorTerminal !== original)
        let replacement = first.inspectorTerminal
        if let original { controller.runtime.onCloseSurface?(original, false) }
        report.check("a stale exit cannot close its replacement", replacement != nil && first.inspectorTerminal === replacement)
        if let background = second.inspectorTerminal { controller.runtime.onCloseSurface?(background, false) }
        report.check("an inactive shell exit only affects its workspace",
                     second.inspectorTerminal == nil && first.inspectorTerminal === replacement)
        return finish(report, controller)
    }
    if name == "collapse" || name == "preview" {
        guard let workspace = controller.model.selected else {
            report.check("workspace exists", false)
            return finish(report, controller)
        }
        controller.showInspectorTab(.terminal)
        controller.openInspectorTerminal(in: workspace, command: "/bin/sh")
        controller.root.layoutSubtreeIfNeeded()
        let attached = await inspectorTerminalWait {
            guard let right = workspace.inspectorTerminal else { return false }
            return right.window === controller.window && controller.window.firstResponder === right
        }
        report.check("Inspector terminal mounts and takes focus", attached)
        if name == "collapse", let right = workspace.inspectorTerminal {
            let trigger = FileManager.default.temporaryDirectory.appendingPathComponent("inspector-release-" + UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: trigger) }
            right.sendText("printf '%s\\n' before-collapse; while [ ! -f '\(trigger.path)' ]; do sleep 0.02; done; printf '%s\\n' while-hidden\n")
            let started = await inspectorTerminalWait {
                right.viewportRows().rows.contains { $0.text == "before-collapse" }
            }
            report.check("right shell starts the command before collapse", started)
            report.check("⌥⌘B is handled by the app menu", inspectorTerminalToggleShortcut(controller))
            controller.root.layoutSubtreeIfNeeded()
            report.check("focus returns to the selected central terminal",
                         controller.window.firstResponder === workspace.focusedPane?.surface)
            let released = FileManager.default.createFile(atPath: trigger.path, contents: Data())
            report.check("released the command after the Inspector was hidden", released)
            let hiddenOutput = await inspectorTerminalWait {
                right.viewportRows().rows.contains { $0.text == "while-hidden" }
            }
            report.check("the hidden surface still receives PTY output", hiddenOutput)
            report.check("⌥⌘B is handled by the app menu", inspectorTerminalToggleShortcut(controller))
            controller.root.layoutSubtreeIfNeeded()
            let restored = await inspectorTerminalWait { controller.visibleInspectorTerminal === right }
            report.check("reopening returns to the same Inspector shell",
                         restored && right.readText(viewportOnly: false).contains("before-collapse"))
            let frame = controller.root.frame
            controller.root.frame.size.width = 350
            controller.root.layoutSubtreeIfNeeded()
            let autoHidden = await inspectorTerminalWait {
                controller.root.rightInspectorHost.isHidden && !right.occlusionVisible
            }
            report.check("a narrow window hides without closing the shell", autoHidden && right.surface != nil)
            controller.root.frame = frame
            controller.root.layoutSubtreeIfNeeded()
            let widthRestored = await inspectorTerminalWait {
                controller.visibleInspectorTerminal === right && right.occlusionVisible
            }
            report.check("widening remounts the original session",
                         widthRestored && right.readText(viewportOnly: false).contains("while-hidden"))
            return finish(report, controller)
        }
    } else {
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
    let prefix = name == "preview" ? fixture.path + "/" : "/tmp/"
    guard prefix.count < columns else {
        report.check("fixture directory is shorter than the terminal width", false)
        return finish(report, controller)
    }
    let path = prefix + String(repeating: "a", count: columns - prefix.count) + "-tail.md"
    if name == "preview" {
        do { try "# Inspector terminal preview".write(toFile: path, atomically: true, encoding: .utf8) }
        catch {
            report.check("created a local Markdown fixture", false)
            return finish(report, controller)
        }
    }
    defer { if name == "preview" { try? FileManager.default.removeItem(atPath: path) } }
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
    if name == "preview", reflowed, let original = controller.model.selected?.inspectorTerminal {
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
        controller.showInspectorTab(.terminal)
        controller.root.layoutSubtreeIfNeeded()
        let resumed = await inspectorTerminalWait { controller.visibleInspectorTerminal === original }
        report.check("the original shell is mounted after preview", resumed)
    }
    return finish(report, controller)
}

@MainActor
func inspectorTerminalWait(_ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + .seconds(3)
    while !condition() {
        if ContinuousClock.now >= deadline { return false }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return true
}

@MainActor
private func inspectorTerminalToggleShortcut(_ controller: LmuxController) -> Bool {
    guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero,
                                        modifierFlags: [.option, .command], timestamp: 0,
                                        windowNumber: controller.window.windowNumber, context: nil,
                                        characters: "∫", charactersIgnoringModifiers: "b",
                                        isARepeat: false, keyCode: 11) else { return false }
    return NSApp.mainMenu?.performKeyEquivalent(with: event) == true
}
