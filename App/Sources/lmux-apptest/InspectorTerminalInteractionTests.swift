// @feature: inspector-terminal.feature
// @scenario: 從目前中央終端機的工作目錄開啟右側 shell
// @scenario: 中央終端機未回報目錄時從 workspace 的工作目錄開始
// @scenario: 切換 workspace 時各自保留右側 shell
// @scenario: 明確關閉右側終端機後可以開啟新的 shell

import AppKit
import LmuxTerminal
@testable import LmuxUI

@MainActor
func clickInspectorTerminalTab(_ controller: LmuxController) async {
    let host = controller.root.rightInspectorHost
    controller.root.layoutSubtreeIfNeeded()
    let y = host.isFlipped ? 19 : host.bounds.height - 19
    await click(host, at: NSPoint(x: host.bounds.width * 7 / 8, y: y))
}

@MainActor
func clickInspectorTerminalButton(_ label: String, in controller: LmuxController, settleMs: Int = 150) async -> Bool {
    let host = controller.root.rightInspectorHost
    controller.root.layoutSubtreeIfNeeded()
    host.displayIfNeeded()
    func findButton(_ node: AnyObject, depth: Int = 0) -> NSRect? {
        guard depth < 12 else { return nil }
        if node.accessibilityRole?() == .button,
           node.accessibilityLabel?() == label || node.accessibilityTitle?() == label,
           let element = node as? NSAccessibilityElementProtocol {
            return element.accessibilityFrame()
        }
        for child in node.accessibilityChildren?() ?? [] {
            if let frame = findButton(child as AnyObject, depth: depth + 1) { return frame }
        }
        return nil
    }
    let location: NSPoint
    if let frame = findButton(host), !frame.isEmpty {
        let point = controller.window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
        location = host.convert(point, from: nil)
    } else {
        // SwiftUI may omit the accessibility nodes of an offscreen window.
        // Open is centered in the body and Close sits above the terminal at the trailing edge.
        let bodyTop: CGFloat = 39
        let topOffset = label == "開啟終端機" ? (host.bounds.height + bodyTop) / 2 : bodyTop + 18
        let x = label == "開啟終端機" ? host.bounds.midX : host.bounds.maxX - 55
        location = NSPoint(x: x, y: host.isFlipped ? topOffset : host.bounds.height - topOffset)
    }
    guard host.bounds.contains(location) else { return false }
    await click(host, at: location, settleMs: settleMs)
    return true
}

@MainActor
private func selectTerminalTab(_ controller: LmuxController, _ report: Report) async {
    controller.showInspectorTab(.preview)
    await clickInspectorTerminalTab(controller)
    report.check("the mounted Terminal tab can be selected", controller.model.inspectorTab == .terminal)
}

@MainActor
private func openMountedInspectorShell(_ workspace: Workspace, _ controller: LmuxController, _ report: Report) async -> SurfaceView? {
    guard controller.model.inspectorTab == .terminal else {
        report.check("the Inspector is on the Terminal tab before activating Open Terminal", false)
        return nil
    }
    let clicked = await clickInspectorTerminalButton("開啟終端機", in: controller)
    report.check("clicked the Inspector Open Terminal button", clicked)
    let mounted = await inspectorTerminalWait {
        guard let terminal = workspace.inspectorTerminal else { return false }
        return controller.visibleInspectorTerminal === terminal && terminal.foregroundPID > 0
    }
    let terminal = workspace.inspectorTerminal
    report.check("the button mounts a running shell in the selected workspace", mounted,
                 mounted ? "" : "selected=\(controller.model.selected === workspace) hidden=\(controller.root.rightInspectorHost.isHidden) shell=\(terminal != nil) attached=\(terminal?.window === controller.window) pid=\(terminal?.foregroundPID ?? 0)")
    return mounted ? workspace.inspectorTerminal : nil
}

@MainActor
func runInspectorTerminalLaunch(_ controller: LmuxController, _ report: Report) async {
    let root = paths.stateDir.appendingPathComponent("inspector-launch")
    let child = root.appendingPathComponent("from-cd")
    do { try FileManager.default.createDirectory(at: child, withIntermediateDirectories: true) }
    catch {
        report.check("created working directory fixtures", false, String(describing: error))
        return
    }
    defer { try? FileManager.default.removeItem(at: root) }
    guard let shell = env["LMUX_TEST_INTEGRATED_SHELL"] else {
        report.check("the harness supplies an isolated shell with Ghostty integration", false)
        return
    }
    // This scenario starts on the Terminal tab. The workspace case exercises tab clicks.
    controller.showInspectorTab(.terminal)
    for reportCwd in [true, false] {
        let workspace = controller.newWorkspace(cwd: root.path, program: shell)
        guard let original = workspace.focusedPane, let central = original.surface else {
            report.check("the central terminal exists", false)
            continue
        }
        let running = await inspectorTerminalWait { central.foregroundPID > 0 }
        report.check("the central shell is running", running)
        central.sendText("cd \(ClaudeCommand.shellQuote(child.path))\n")
        let childPath = child.resolvingSymlinksInPath().path
        let changed = await inspectorTerminalWait {
            guard let cwd = original.cwd else { return false }
            return URL(fileURLWithPath: cwd).resolvingSymlinksInPath().path == childPath
        }
        report.check("the central shell reports the new directory after cd", changed, original.cwd ?? "no cwd")
        guard changed else { continue }
        let pane: Pane
        if reportCwd {
            pane = original
        } else {
            // The sink starts in the first shell's reported directory and never sends OSC 7.
            guard let tab = controller.newTab(original) else {
                report.check("opened a central tab without shell integration", false)
                continue
            }
            pane = tab
            let ready = await sinks.waitReady(pane.id)
            report.check("the central fixture retains the inherited launch directory without reporting it",
                         ready && pane.cwd == original.cwd && workspace.focusedPane === pane, pane.cwd ?? "no cwd")
        }
        let centralTabs = workspace.panes.map(\.id)
        let selectedSurface = pane.surface
        // OSC 7 also refreshes the Inspector's Git snapshot. Let that render finish before
        // sending the offscreen mouse press so the view is stable for mouse-down and mouse-up.
        let readyForClick = await inspectorTerminalWait { !controller.model.gitDiffService.isLoading }
        report.check("the Inspector has finished refreshing after the directory change", readyForClick)
        guard readyForClick else { continue }
        guard let right = await openMountedInspectorShell(workspace, controller, report) else { continue }
        let output = root.appendingPathComponent(reportCwd ? "central.pwd" : "fallback.pwd")
        right.sendText("pwd -P > \(ClaudeCommand.shellQuote(output.path))\n")
        let expected = (reportCwd ? child : root).resolvingSymlinksInPath().path
        let correct = await inspectorTerminalWait {
            guard let result = try? String(contentsOf: output, encoding: .utf8) else { return false }
            return URL(fileURLWithPath: result.trimmingCharacters(in: .newlines)).resolvingSymlinksInPath().path == expected
        }
        report.check("the mounted shell's pwd is \(reportCwd ? "the central directory" : "the workspace directory")",
                     correct, (try? String(contentsOf: output, encoding: .utf8)) ?? "no pwd output")
        report.check("opening the Inspector shell preserves the workspace's central tabs and selection",
                     workspace.panes.map(\.id) == centralTabs && workspace.focusedPane === pane &&
                     selectedSurface != nil && pane.surface === selectedSurface)
    }
}

@MainActor
func runInspectorTerminalWorkspace(_ controller: LmuxController, _ report: Report) async {
    guard let first = controller.model.selected else {
        report.check("workspace A exists", false)
        return
    }
    let second = controller.newWorkspace(select: false)
    await selectTerminalTab(controller, report)
    guard let original = await openMountedInspectorShell(first, controller, report) else { return }
    original.sendText("mark=inspector-a; printf '%s\\n' \"$mark\"\n")
    let sawOriginal = await inspectorTerminalWait { original.viewportRows().rows.contains { $0.text == "inspector-a" } }
    report.check("workspace A shell produced its marker", sawOriginal)
    await click(controller.root.sidebarHost, at: rowPoint(controller, 1))
    report.check("the sidebar selected unopened workspace B",
                 controller.model.selected === second && second.inspectorTerminal == nil)
    await selectTerminalTab(controller, report)
    guard let other = await openMountedInspectorShell(second, controller, report) else { return }
    report.check("workspace B has its own shell", other !== original)
    await click(controller.root.sidebarHost, at: rowPoint(controller, 0))
    await selectTerminalTab(controller, report)
    let remounted = await inspectorTerminalWait { controller.visibleInspectorTerminal === original }
    report.check("workspace A remounts its original shell and output",
                 remounted && original.viewportRows().rows.contains { $0.text == "inspector-a" })
    original.sendText("printf 'returned-%s\\n' \"$mark\"\n")
    let retained = await inspectorTerminalWait { original.viewportRows().rows.contains { $0.text == "returned-inspector-a" } }
    report.check("workspace A's original shell state is still available", retained)
}

@MainActor
func runInspectorTerminalLifecycle(_ controller: LmuxController, _ report: Report) async {
    guard let workspace = controller.model.selected, let pane = workspace.focusedPane else {
        report.check("the workspace and central terminal exist", false)
        return
    }
    await selectTerminalTab(controller, report)
    guard let original = await openMountedInspectorShell(workspace, controller, report) else { return }
    original.sendText("echo old-session-output\n")
    let sawOld = await inspectorTerminalWait { original.viewportRows().rows.contains { $0.text == "old-session-output" } }
    report.check("the original shell produced output", sawOld)
    let clicked = await clickInspectorTerminalButton("關閉終端機", in: controller)
    report.check("clicked Close Terminal and released the old surface",
                 clicked && workspace.inspectorTerminal == nil && original.surface == nil)
    guard let new = await openMountedInspectorShell(workspace, controller, report) else { return }
    report.check("the reopened shell uses a new surface", new !== original)
    new.sendText("echo new-session-output\n")
    let sawNew = await inspectorTerminalWait { new.viewportRows().rows.contains { $0.text == "new-session-output" } }
    report.check("the new shell runs commands and has no previous output",
                 sawNew && !new.readText(viewportOnly: false).contains("old-session-output"))
    let focused = await inspectorTerminalWait { controller.window.firstResponder === new }
    report.check("the reopened shell has keyboard focus", focused)
    if focused {
        let other = controller.newWorkspace(select: false)
        controller.setSelection([workspace.id, other.id], anchor: workspace.id)
        report.check("multiple workspace rows stay selected while the Inspector holds focus",
                     controller.model.isMultiSelection && controller.window.firstResponder === new)
        await cmd("w", window: controller.window)
        report.check("⌘W closes only the focused Inspector terminal",
                     workspace.inspectorTerminal == nil && new.surface == nil &&
                     controller.model.selected === workspace && workspace.focusedPane === pane &&
                     controller.model.workspaces.contains { $0 === other })
        controller.clearMultiSelection()
    }
    let frame = controller.window.frame
    controller.window.setFrame(NSRect(x: frame.minX, y: frame.minY, width: 624, height: frame.height), display: false)
    controller.showInspectorTab(.preview)
    await cmd("t", control: true, window: controller.window)
    let openedByKeyboard = await inspectorTerminalWait {
        guard let shell = workspace.inspectorTerminal else { return false }
        return controller.visibleInspectorTerminal === shell && controller.window.firstResponder === shell
    }
    report.check("⌃⌘T opens and focuses the Inspector terminal at narrow width",
                 openedByKeyboard && workspace.inspectorTerminal !== new && workspace.focusedPane === pane)
    if openedByKeyboard, let shell = workspace.inspectorTerminal {
        let started = await inspectorTerminalWait {
            guard let pid = ClaudeProcess.representative(ofGroup: shell.foregroundPID),
                  let name = ClaudeProcess.name(pid) else { return false }
            return ClaudeProcess.shells.contains(name) && !shell.readText(viewportOnly: true).isEmpty
        }
        // Ghostty retains the surface to show an error when a command exits too early.
        if started { shell.sendText("/bin/sleep 1; exit\n") }
        let exited = started ? await inspectorTerminalWait { workspace.inspectorTerminal == nil && shell.surface == nil } : false
        report.check("a shell exit frees the Inspector and returns keyboard focus to the central terminal",
                     exited && controller.window.firstResponder === pane.surface,
                     exited ? "" : shell.readText(viewportOnly: true))
        if !exited { controller.closeInspectorTerminal(shell) }
    }
    let config = paths.stateDir.appendingPathComponent("lmux-config")
    guard LmuxConfig.configFile == config else {
        report.check("the shared foreground group config is isolated", false)
        return
    }
    do {
        let original = try String(contentsOf: config, encoding: .utf8)
        try (original + "\nconfirm-close-surface = false\ncommand = /usr/bin/false\n")
            .write(to: config, atomically: true, encoding: .utf8)
        controller.reloadTerminalConfig()
    } catch {
        report.check("configured the shared foreground group fixture", false, error.localizedDescription)
        return
    }

    controller.openInspectorTerminal(in: workspace)
    if let shell = workspace.inspectorTerminal {
        let prompted = await inspectorTerminalWait {
            guard let pid = ClaudeProcess.representative(ofGroup: shell.foregroundPID),
                  let name = ClaudeProcess.name(pid), ClaudeProcess.shells.contains(name) else { return false }
            return !shell.readText(viewportOnly: true).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if prompted { shell.sendText("case $- in *i*) printf 'inspector-%s\\n' ready;; esac\n") }
        let responded = prompted ? await inspectorTerminalWait {
            shell.viewportRows().rows.contains { $0.text == "inspector-ready" }
        } : false
        report.check("the default Inspector runs a command despite a one-shot global command", responded,
                     responded ? "" : "prompted=\(prompted) exited=\(shell.processExited)")
        if responded {
            let idle = controller.inspectorTerminalRunningProcess(shell)
            report.check("explicit Close recognizes the idle Inspector shell", idle == nil, idle ?? "")
        }
        controller.closeInspectorTerminal(shell)
    } else {
        report.check("the default Inspector runs a command despite a one-shot global command", false, "no shell")
    }

    // A noninteractive shell leaves job control off. A command after sleep keeps the shell
    // alive, so close detection has to look past the shell to its same-group child.
    let command = #"/bin/sh -c 'echo shell-pid=$$; /bin/sleep 30; :'"#
    controller.openInspectorTerminal(in: workspace, command: command)
    guard let shell = workspace.inspectorTerminal else {
        report.check("the shared-group fixture starts a shell and its child", false, "no shell")
        return
    }
    defer { controller.closeInspectorTerminal(shell) }
    var shellPID: pid_t?
    let sharedGroupReady = await inspectorTerminalWait {
        let group = shell.foregroundPID
        guard let row = shell.viewportRows().rows.first(where: { $0.text.hasPrefix("shell-pid=") }),
              let pid = pid_t(row.text.dropFirst("shell-pid=".count)), pid > 0,
              let name = ClaudeProcess.name(pid), ClaudeProcess.shells.contains(name),
              group == getpgid(pid), group == getsid(pid), !shell.needsConfirmQuit,
              case .live(let child) = ClaudeProcess.groupStatus(group, childOf: pid),
              ClaudeProcess.name(child) == "sleep" else { return false }
        shellPID = pid
        return true
    }
    report.check("the shared-group fixture starts a shell and its child", sharedGroupReady,
                 sharedGroupReady ? "" : "fg=\(shell.foregroundPID) confirm=\(shell.needsConfirmQuit) exited=\(shell.processExited)")
    if let shellPID {
        let fromShell = controller.inspectorTerminalRunningProcess(foreground: shell.foregroundPID,
                                                                    representative: shellPID,
                                                                    needsConfirmQuit: shell.needsConfirmQuit)
        report.check("explicit Close detects a live child in the Inspector shell's own foreground group",
                     fromShell == "sleep" && controller.inspectorTerminalRunningProcess(shell) == "sleep")
    }
}
