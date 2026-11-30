import AppKit
import LmuxTerminal

extension LmuxController {
    private static var interactiveInspectorShell: String {
        let shellPointer = getpwuid(getuid())?.pointee.pw_shell
        let accountShell = shellPointer.map { String(cString: $0) }
        let shell = accountShell.flatMap { path in
            path.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: path) ? path : nil
        } ?? "/bin/sh"
        return ClaudeCommand.shellQuote(shell) + " -i"
    }

    var visibleInspectorTerminal: SurfaceView? {
        guard model.inspectorVisible, model.inspectorTab == .terminal,
              root?.rightInspectorHost.isHidden == false,
              let terminal = model.selected?.inspectorTerminal,
              terminal.window === window else { return nil }
        return terminal
    }

    var focusedInspectorTerminal: SurfaceView? {
        guard let terminal = visibleInspectorTerminal, window.firstResponder === terminal else { return nil }
        return terminal
    }

    func openInspectorTerminal(in workspace: Workspace, command: String? = nil) {
        guard model.workspaces.contains(where: { $0 === workspace }),
              workspace.inspectorTerminal == nil, let app = runtime.app else { return }
        let centralDirectory = workspace.focusedPane?.reportedWorkingDirectory
        let workspaceDirectories = workspace.startingDirectory.map { [$0] }
            ?? workspace.panes.compactMap { $0.surface == nil ? nil : $0.cwd }
        let cwd = ([centralDirectory].compactMap { $0 } + workspaceDirectories + [LmuxConfig.workingDirectory()])
            .first { path in
                var directory: ObjCBool = false
                return FileManager.default.fileExists(atPath: path, isDirectory: &directory)
                    && directory.boolValue
            }
        let shellCommand = command ?? (headless ? "/bin/sh -i" : Self.interactiveInspectorShell)
        let terminal = SurfaceView(app: app, options: SurfaceOptions(command: shellCommand, workingDirectory: cwd))
        guard terminal.surface != nil else { return }
        terminal.onFocusChange = { [weak self, weak terminal] focused in
            guard let terminal else { return }
            self?.updateSecureInputFocus(terminal, focused: focused)
            // AppKit finalizes the responder change after the surface's notification.
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.didShutdown else { return }
                self.refreshPaneChrome()
            }
        }
        terminal.focusDidChange(false)
        terminal.setOcclusion(visible: false)
        workspace.inspectorTerminal = terminal
        if workspace === model.selected, model.inspectorTab == .terminal {
            pendingInspectorTerminalFocus = terminal
        }
    }

    func updateInspectorTerminalVisibility() {
        let attached = visibleInspectorTerminal
        let visible = windowShown ? attached : nil
        if let visible, pendingInspectorTerminalFocus === visible {
            pendingInspectorTerminalFocus = nil
            window.makeFirstResponder(visible)
        }
        for workspace in model.workspaces {
            guard let terminal = workspace.inspectorTerminal else { continue }
            let shown = terminal === visible
            if terminal.occlusionVisible != shown { terminal.setOcclusion(visible: shown) }
            if terminal !== attached, window.firstResponder === terminal { focusCurrent() }
            terminal.focusDidChange(terminal === attached && terminal.windowIsKey && window.firstResponder === terminal)
        }
    }

    /// Shell names alone cannot distinguish an idle prompt from a shell running a foreground job.
    func inspectorTerminalRunningProcess(_ terminal: SurfaceView) -> String? {
        let foreground = terminal.foregroundPID
        if foreground > 0, let pid = ClaudeProcess.representative(ofGroup: foreground) {
            let name = ClaudeProcess.name(pid) ?? "a process"
            let isSessionShell = ClaudeProcess.shells.contains(name) && foreground == getsid(pid)
            guard isSessionShell, !terminal.needsConfirmQuit else { return name }
            // A shell replaced with exec can launch a child in its own foreground group.
            switch ClaudeProcess.groupStatus(foreground, childOf: pid) {
            case .gone: return nil
            case .live(let child): return ClaudeProcess.name(child) ?? "a process"
            case .unknown: return "a process"
            }
        }
        return terminal.needsConfirmQuit ? "a process" : nil
    }

    func requestCloseInspectorTerminal(_ terminal: SurfaceView) {
        guard model.workspaces.contains(where: { $0.inspectorTerminal === terminal }) else { return }
        guard !headless, inspectorTerminalRunningProcess(terminal) != nil else {
            closeInspectorTerminal(terminal)
            return
        }
        let alert = NSAlert()
        alert.messageText = "關閉終端機？"
        alert.informativeText = "關閉後會結束執行中的程序。"
        alert.addButton(withTitle: "關閉")
        alert.addButton(withTitle: "取消").keyEquivalent = "\u{1b}"
        let restoreInspectorFocus = window.firstResponder === terminal
        alert.beginSheetModal(for: window) { [weak self, weak terminal] response in
            guard let self, let terminal else { return }
            if response == .alertFirstButtonReturn {
                self.closeInspectorTerminal(terminal)
            } else if restoreInspectorFocus, self.visibleInspectorTerminal === terminal {
                self.window.makeFirstResponder(terminal)
                terminal.inputContext?.activate()
            }
        }
    }

    func closeInspectorTerminal(_ terminal: SurfaceView, restoringFocus: Bool = true) {
        guard let workspace = model.workspaces.first(where: { $0.inspectorTerminal === terminal }) else { return }
        workspace.inspectorTerminal = nil
        if restoringFocus, window?.firstResponder === terminal { focusCurrent() }
        let foreground = terminal.foregroundPID
        if foreground > 0 { killpg(foreground, SIGHUP) }
        terminal.focusDidChange(false)
        terminal.removeFromSuperview()
        terminal.close()
    }
}
