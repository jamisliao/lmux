import LmuxTerminal
@testable import LmuxUI

@MainActor
func runInspectorTerminalLastTab() async -> Int32 {
    let report = Report()
    let controller = makeController()
    report.section = "inspector-terminal/last-tab-exit"
    // Bypass the harness sink and let Ghostty run the configured /bin/sh so exit closes the pane.
    let workspace = controller.newWorkspace(program: "")
    guard let central = workspace.focusedPane, let centralSurface = central.surface,
          await inspectorTerminalWait({ centralSurface.foregroundPID > 0 }) else {
        report.check("the initial workspace has a central shell", false)
        return finish(report, controller)
    }

    guard let inspector = await startLastTabInspector(in: workspace, controller, report) else {
        return finish(report, controller)
    }
    // Ghostty keeps a surface open if its process exits in the first 250 ms on macOS.
    centralSurface.sendText("sleep 1; exit\n")
    let exited = await inspectorTerminalWait { controller.pane(id: central.id) == nil }
    report.check("the last central shell exits", exited && centralSurface.surface == nil)
    report.check("the original workspace remains selected with a replacement central shell",
                 controller.model.selected === workspace && workspace.panes.count == 1 &&
                 workspace.focusedPane !== central && workspace.focusedPane?.surface?.surface != nil)
    await checkLastTabInspector(inspector, in: workspace, controller, report)

    report.section = "inspector-terminal/last-tab-move"
    let source = controller.newWorkspace()
    let destination = controller.newWorkspace(select: false)
    guard let movingTab = source.focusedPane,
          let movingInspector = await startLastTabInspector(in: source, controller, report) else {
        report.check("the source workspace is ready to move its central tab", false)
        return finish(report, controller)
    }
    controller.moveTab(movingTab, to: destination)
    report.check("the original tab moves to the selected destination",
                 controller.model.selected === destination && movingTab.workspace === destination &&
                 destination.focusedPane === movingTab && movingTab.surface?.surface != nil)
    report.check("the source workspace keeps a replacement central shell",
                 controller.model.workspaces.contains { $0 === source } && source.panes.count == 1 &&
                 source.focusedPane !== movingTab && source.focusedPane?.surface?.surface != nil)
    if controller.model.workspaces.contains(where: { $0 === source }) {
        controller.select(source)
    }
    await checkLastTabInspector(movingInspector, in: source, controller, report)
    if !controller.model.workspaces.contains(where: { $0 === source }) {
        movingInspector.close()
    }
    return finish(report, controller)
}

@MainActor
private func startLastTabInspector(in workspace: Workspace, _ controller: LmuxController,
                                   _ report: Report) async -> SurfaceView? {
    controller.showInspectorTab(.terminal)
    controller.openInspectorTerminal(in: workspace, command: "/bin/sh")
    guard let shell = workspace.inspectorTerminal else {
        report.check("the Inspector shell opened", false)
        return nil
    }
    let mounted = await inspectorTerminalWait {
        controller.visibleInspectorTerminal === shell && shell.foregroundPID > 0
    }
    report.check("the Inspector shell is running in the selected workspace", mounted)
    guard mounted else { return nil }
    shell.sendText("LMUX_LAST_TAB_TEST=existing-inspector-shell\n")
    return shell
}

@MainActor
private func checkLastTabInspector(_ shell: SurfaceView, in workspace: Workspace,
                                   _ controller: LmuxController, _ report: Report) async {
    guard workspace.inspectorTerminal === shell, shell.surface != nil else {
        report.check("the workspace retains the live Inspector shell", false)
        return
    }
    let mounted = await inspectorTerminalWait { controller.visibleInspectorTerminal === shell }
    report.check("the original Inspector shell is mounted in its workspace", mounted)
    shell.sendText("echo \"$LMUX_LAST_TAB_TEST\"\n")
    let retained = await inspectorTerminalWait {
        shell.viewportRows().rows.contains { $0.text == "existing-inspector-shell" }
    }
    report.check("the Inspector shell retains its running session", retained)
}
