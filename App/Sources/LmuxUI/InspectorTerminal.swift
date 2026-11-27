import AppKit
import LmuxTerminal

extension LmuxController {
    var visibleInspectorTerminal: SurfaceView? {
        guard model.inspectorVisible, model.inspectorTab == .terminal,
              root?.rightInspectorHost.isHidden == false,
              let terminal = model.selected?.inspectorTerminal,
              terminal.window === window else { return nil }
        return terminal
    }

    func openInspectorTerminal(in workspace: Workspace, command: String? = nil) {
        guard model.workspaces.contains(where: { $0 === workspace }),
              workspace.inspectorTerminal == nil, let app = runtime.app else { return }
        let cwd = [workspace.focusedPane?.cwd, workspace.startingDirectory, LmuxConfig.workingDirectory()]
            .compactMap { $0 }.first { path in
                var directory: ObjCBool = false
                return FileManager.default.fileExists(atPath: path, isDirectory: &directory)
                    && directory.boolValue
            }
        let terminal = SurfaceView(app: app, options: SurfaceOptions(command: command, workingDirectory: cwd))
        terminal.setOcclusion(visible: false)
        workspace.inspectorTerminal = terminal
        if workspace === model.selected, model.inspectorTab == .terminal {
            pendingInspectorTerminalFocus = terminal
        }
    }

    func updateInspectorTerminalVisibility() {
        let visible = visibleInspectorTerminal
        for workspace in model.workspaces {
            guard let terminal = workspace.inspectorTerminal else { continue }
            let shown = terminal === visible
            if terminal.occlusionVisible != shown { terminal.setOcclusion(visible: shown) }
            if !shown, window.firstResponder === terminal { focusCurrent() }
        }
        if let visible, pendingInspectorTerminalFocus === visible {
            pendingInspectorTerminalFocus = nil
            window.makeFirstResponder(visible)
        }
    }

    func requestCloseInspectorTerminal(_ terminal: SurfaceView) {
        guard model.workspaces.contains(where: { $0.inspectorTerminal === terminal }) else { return }
        guard terminal.needsConfirmQuit, !headless else {
            closeInspectorTerminal(terminal)
            return
        }
        let alert = NSAlert()
        alert.messageText = "關閉終端機？"
        alert.informativeText = "關閉後會結束執行中的程序。"
        alert.addButton(withTitle: "關閉")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { [weak self, weak terminal] response in
            guard response == .alertFirstButtonReturn, let terminal else { return }
            self?.closeInspectorTerminal(terminal)
        }
    }

    func closeInspectorTerminal(_ terminal: SurfaceView, restoringFocus: Bool = true) {
        guard let workspace = model.workspaces.first(where: { $0.inspectorTerminal === terminal }) else { return }
        workspace.inspectorTerminal = nil
        if restoringFocus, window?.firstResponder === terminal { focusCurrent() }
        let foreground = terminal.foregroundPID
        if foreground > 0 { killpg(foreground, SIGHUP) }
        terminal.removeFromSuperview()
        terminal.close()
    }
}
