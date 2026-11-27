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

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ host: NSView, context: Context) {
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
        DispatchQueue.main.async { [weak controller, weak terminal, weak host] in
            guard let controller, let terminal, terminal.superview === host else { return }
            controller.updateInspectorTerminalVisibility()
        }
    }

    static func dismantleNSView(_ host: NSView, coordinator: ()) {
        for view in host.subviews {
            if let terminal = view as? SurfaceView {
                terminal.focusDidChange(false)
                terminal.setOcclusion(visible: false)
            }
            view.removeFromSuperview()
        }
    }
}
