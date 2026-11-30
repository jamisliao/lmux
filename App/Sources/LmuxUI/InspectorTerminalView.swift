import SwiftUI
import LmuxTerminal

struct InspectorTerminalView: View {
    let workspace: Workspace?
    let controller: LmuxController

    var body: some View {
        if let workspace {
            if let terminal = workspace.inspectorTerminal {
                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button("關閉終端機") { controller.requestCloseInspectorTerminal(terminal) }
                    }
                    .padding(8)
                    InspectorTerminalHost(terminal: terminal, controller: controller)
                }
            } else {
                Button("開啟終端機") { controller.openInspectorTerminal(in: workspace) }
            }
        }
    }
}

private struct InspectorTerminalHost: NSViewRepresentable {
    let terminal: SurfaceView
    let controller: LmuxController

    final class HostView: NSView {
        var scheduleVisibilityUpdate: (() -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // SwiftUI can populate this host before AppKit attaches it.
            if window != nil { scheduleVisibilityUpdate?() }
        }
    }

    func makeNSView(context: Context) -> HostView { HostView() }

    func updateNSView(_ host: HostView, context: Context) {
        host.scheduleVisibilityUpdate = { [weak controller, weak terminal, weak host] in
            DispatchQueue.main.async {
                guard let controller, let terminal, let host, terminal.superview === host else { return }
                controller.updateInspectorTerminalVisibility()
            }
        }
        if terminal.superview !== host {
            for child in host.subviews {
                if let old = child as? SurfaceView {
                    old.focusDidChange(false)
                    old.setOcclusion(visible: false)
                }
                child.removeFromSuperview()
            }
            terminal.removeFromSuperview()
            terminal.frame = host.bounds
            terminal.autoresizingMask = [.width, .height]
            host.addSubview(terminal)
        }
        host.scheduleVisibilityUpdate?()
    }

    static func dismantleNSView(_ host: HostView, coordinator: ()) {
        host.scheduleVisibilityUpdate = nil
        for view in host.subviews {
            if let terminal = view as? SurfaceView {
                terminal.focusDidChange(false)
                terminal.setOcclusion(visible: false)
            }
            view.removeFromSuperview()
        }
    }
}
