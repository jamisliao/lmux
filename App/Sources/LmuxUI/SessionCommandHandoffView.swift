import AppKit
import LmuxTokens
import LmuxTranscript
import Observation
import SwiftUI

private typealias T = LmuxTokens

@MainActor
@Observable
public final class CommandHandoffPanel {
    public var isOpen = false
    public var selectedItemID: String?
    public var highlightedIndex = -1
    public var statusMessage: String?
    public var sourcePaneID: String?
    public var sourceSessionID: String?
    public var sourceGeneration: UInt64 = 0
    public var sourceTurnGeneration: UInt64 = 0
    public var sourceTurnUUID: String?
    public var sourceReplyVersion: String?

    public init() {}

    func resetTransientSelection(
        paneID: String? = nil,
        sessionID: String? = nil,
        generation: UInt64 = 0,
        turnGeneration: UInt64 = 0,
        turnUUID: String? = nil,
        replyVersion: String? = nil
    ) {
        selectedItemID = nil
        highlightedIndex = -1
        statusMessage = nil
        sourcePaneID = paneID
        sourceSessionID = sessionID
        sourceGeneration = generation
        sourceTurnGeneration = turnGeneration
        sourceTurnUUID = turnUUID
        sourceReplyVersion = replyVersion
    }
}

public final class SessionCommandHandoffHostingView: NSHostingView<SessionCommandHandoffView> {
    weak var controller: LmuxController?

    public override var acceptsFirstResponder: Bool { true }

    public override func keyDown(with event: NSEvent) {
        if controller?.handleCommandHandoffKey(event) == true { return }
        super.keyDown(with: event)
    }

    public override func cancelOperation(_ sender: Any?) {
        controller?.closeCommandHandoffPopover(returnFocusToDock: true)
    }
}

extension LmuxController {
    var activeCommandHandoffSourcePane: Pane? {
        model.commandDockPane
    }

    public var renderedCommandHandoffItems: [SessionCommandItem] {
        guard let pane = activeCommandHandoffSourcePane else { return [] }
        return pane.commandHandoffs.items
    }

    public func handleCommandDockButtonTap() {
        if commandHandoffPanel.isOpen {
            closeCommandHandoffPopover(returnFocusToDock: true)
            return
        }
        let items = renderedCommandHandoffItems
        if items.count == 1,
           let item = items.first,
           Self.isCommandPasteable(item.handoff.kind),
           let pane = activeCommandHandoffSourcePane {
            switch deliverCommandHandoff(item, on: pane) {
            case .pasted:
                let msg = "已貼入 Claude Code 草稿，按 Enter 才會送出"
                announceCommandHandoff(msg)
                exitCommandDockFocus()
                return
            case .copyOnly:
                openCommandHandoffPopover()
                let msg = "目前無法直接貼入，已複製到剪貼簿（可用 ⌘V 貼上）"
                commandHandoffPanel.statusMessage = msg
                announceCommandHandoff(msg)
                return
            case .ignoredStale:
                openCommandHandoffPopover()
                syncOpenCommandHandoffSourceIfNeeded()
                let msg = "候選已隨最新對話更新，請重新確認"
                commandHandoffPanel.statusMessage = msg
                announceCommandHandoff(msg)
                return
            }
        }
        openCommandHandoffPopover()
    }

    public func toggleCommandHandoffPopover() {
        if commandHandoffPanel.isOpen {
            closeCommandHandoffPopover(returnFocusToDock: true)
        } else {
            openCommandHandoffPopover()
        }
    }

    public func openCommandHandoffPopover() {
        if !headless {
            guard let dock = root?.content.commandDockView, !dock.isHidden else { return }
        }
        let view = commandHandoffView ?? SessionCommandHandoffHostingView(
            rootView: SessionCommandHandoffView(model: model, panel: commandHandoffPanel, controller: self)
        )
        view.controller = self
        commandHandoffView = view

        let pane = activeCommandHandoffSourcePane
        let state = pane?.commandHandoffs
        commandHandoffPanel.resetTransientSelection(
            paneID: pane?.id,
            sessionID: state?.sessionID,
            generation: state?.generation ?? 0,
            turnGeneration: state?.turnGeneration ?? 0,
            turnUUID: state?.completedTurnUUID,
            replyVersion: state?.replyVersion
        )
        let items = state?.items ?? []
        if let firstIdx = items.firstIndex(where: { Self.isCommandPasteable($0.handoff.kind) }) {
            commandHandoffPanel.highlightedIndex = firstIdx
            commandHandoffPanel.selectedItemID = items[firstIdx].id
        }
        commandHandoffPanel.isOpen = true
        isCommandHandoffPopoverShown = true
        syncCommandDockState()

        if headless {
            let holder = view.window ?? {
                let w = LmuxWindow(
                    contentRect: NSRect(x: -10000, y: -10000, width: 380, height: 180),
                    styleMask: [.borderless],
                    backing: .buffered,
                    defer: false
                )
                w.controller = self
                w.isReleasedWhenClosed = false
                w.contentView = view
                return w
            }()
            view.layoutSubtreeIfNeeded()
            holder.setContentSize(view.fittingSize)
            holder.setFrameOrigin(NSPoint(x: -10000, y: -10000))
            holder.orderFrontRegardless()
            holder.makeFirstResponder(view)
            return
        }

        guard let dock = root?.content.commandDockView, !dock.isHidden else { return }
        let pop = commandHandoffPopover ?? NSPopover()
        pop.behavior = .transient
        pop.animates = !T.Motion.reduceMotion
        if pop.contentViewController == nil {
            let vc = NSViewController()
            vc.view = view
            pop.contentViewController = vc
            pop.delegate = self
        }
        commandHandoffPopover = pop
        view.layoutSubtreeIfNeeded()
        pop.contentSize = view.fittingSize
        pop.show(relativeTo: dock.commandButton.bounds, of: dock.commandButton, preferredEdge: .maxY)

        func takeKeyboard() {
            guard commandHandoffPanel.isOpen, let w = view.window else { return }
            if !w.isKeyWindow { w.makeKey() }
            if w.firstResponder !== view { w.makeFirstResponder(view) }
        }
        takeKeyboard()
        DispatchQueue.main.async { MainActor.assumeIsolated { takeKeyboard() } }
    }

    public func closeCommandHandoffPopover(
        returnFocusToDock: Bool = false,
        returnFocusToSource: Bool = false
    ) {
        commandHandoffPanel.isOpen = false
        commandHandoffPanel.selectedItemID = nil
        commandHandoffPanel.statusMessage = nil
        isCommandHandoffPopoverShown = false
        commandHandoffPopover?.performClose(nil)
        if headless {
            commandHandoffView?.window?.orderOut(nil)
        }
        syncCommandDockState()
        if returnFocusToSource {
            exitCommandDockFocus()
        } else if returnFocusToDock, let dock = root?.content.commandDockView, !dock.isHidden {
            window.makeFirstResponder(dock.commandButton)
        }
    }

    func syncOpenCommandHandoffSourceIfNeeded() {
        guard commandHandoffPanel.isOpen else { return }
        let pane = activeCommandHandoffSourcePane
        let state = pane?.commandHandoffs
        let paneChanged = pane?.id != commandHandoffPanel.sourcePaneID
        let sessionChanged = state?.sessionID != commandHandoffPanel.sourceSessionID
        let genChanged = (state?.generation ?? 0) != commandHandoffPanel.sourceGeneration
        let turnChanged = (state?.turnGeneration ?? 0) != commandHandoffPanel.sourceTurnGeneration
        let turnUUIDChanged = state?.completedTurnUUID != commandHandoffPanel.sourceTurnUUID
        let replyVersionChanged = state?.replyVersion != commandHandoffPanel.sourceReplyVersion
        let items = state?.items ?? []

        if paneChanged || sessionChanged || genChanged || turnChanged || turnUUIDChanged || replyVersionChanged {
            commandHandoffPanel.resetTransientSelection(
                paneID: pane?.id,
                sessionID: state?.sessionID,
                generation: state?.generation ?? 0,
                turnGeneration: state?.turnGeneration ?? 0,
                turnUUID: state?.completedTurnUUID,
                replyVersion: state?.replyVersion
            )
        } else if let sel = commandHandoffPanel.selectedItemID,
                  !items.contains(where: { $0.id == sel && Self.isCommandPasteable($0.handoff.kind) }) {
            commandHandoffPanel.selectedItemID = nil
        }

        if let view = commandHandoffView {
            view.layoutSubtreeIfNeeded()
            if headless {
                view.window?.setContentSize(view.fittingSize)
            } else {
                commandHandoffPopover?.contentSize = view.fittingSize
            }
        }
    }

    static func isCommandPasteable(_ kind: CommandHandoff.Kind) -> Bool {
        kind == .marked || kind == .legacy
    }

    func selectCommandHandoffItem(_ item: SessionCommandItem) {
        guard Self.isCommandPasteable(item.handoff.kind) else { return }
        commandHandoffPanel.selectedItemID = item.id
        commandHandoffPanel.statusMessage = nil
    }

    func copyCommandHandoffFromPanel(_ item: SessionCommandItem) {
        let text = copyCommandHandoff(item)
        let msg = "已複製到剪貼簿：\(text)"
        commandHandoffPanel.statusMessage = msg
        announceCommandHandoff(msg)
    }

    public func pasteCommandHandoffFromPanel(_ item: SessionCommandItem) {
        guard Self.isCommandPasteable(item.handoff.kind),
              let pane = activeCommandHandoffSourcePane else {
            return
        }
        switch deliverCommandHandoff(item, on: pane) {
        case .pasted:
            let msg = "已貼入 Claude Code 草稿，按 Enter 才會送出"
            announceCommandHandoff(msg)
            closeCommandHandoffPopover(returnFocusToSource: true)
        case .copyOnly:
            let msg = "目前無法直接貼入，已複製到剪貼簿（可用 ⌘V 貼上）"
            commandHandoffPanel.statusMessage = msg
            announceCommandHandoff(msg)
        case .ignoredStale:
            syncOpenCommandHandoffSourceIfNeeded()
            let msg = "候選已隨最新對話更新，請重新確認"
            commandHandoffPanel.statusMessage = msg
            announceCommandHandoff(msg)
        }
    }

    func announceCommandHandoff(_ text: String) {
        lastCommandHandoffAnnouncement = text
        NSAccessibility.post(
            element: window as Any,
            notification: .announcementRequested,
            userInfo: [.announcement: text]
        )
    }

    func handleCommandHandoffKey(_ event: NSEvent) -> Bool {
        let items = renderedCommandHandoffItems
        switch event.keyCode {
        case 53: // Escape -> return focus to triggering dock button
            closeCommandHandoffPopover(returnFocusToDock: true)
            return true
        case 125: // Down
            if !items.isEmpty {
                let next = min(items.count - 1, max(0, commandHandoffPanel.highlightedIndex + 1))
                commandHandoffPanel.highlightedIndex = next
                let item = items[next]
                commandHandoffPanel.selectedItemID = Self.isCommandPasteable(item.handoff.kind) ? item.id : nil
            }
            return true
        case 126: // Up
            if !items.isEmpty {
                let next = min(items.count - 1, max(0, commandHandoffPanel.highlightedIndex - 1))
                commandHandoffPanel.highlightedIndex = next
                let item = items[next]
                commandHandoffPanel.selectedItemID = Self.isCommandPasteable(item.handoff.kind) ? item.id : nil
            }
            return true
        case 36, 76: // Return -> paste selected if valid (ignore key repeats)
            guard !event.isARepeat else { return true }
            if let selID = commandHandoffPanel.selectedItemID,
               let item = items.first(where: { $0.id == selID && Self.isCommandPasteable($0.handoff.kind) }) {
                activeCommandHandoffSourcePane?.surface?.suppressReturnRepeatsUntilKeyUp = true
                pasteCommandHandoffFromPanel(item)
            }
            return true
        default:
            return false
        }
    }
}

public struct SessionCommandHandoffView: View {
    @Bindable var model: AppModel
    @Bindable var panel: CommandHandoffPanel
    weak var controller: LmuxController?

    private static let width: CGFloat = 396

    private var activePane: Pane? {
        model.commandDockPane
    }

    private var items: [SessionCommandItem] {
        activePane?.commandHandoffs.items ?? []
    }

    private var selectedPasteableItem: SessionCommandItem? {
        guard let id = panel.selectedItemID else { return nil }
        return items.first { $0.id == id && LmuxController.isCommandPasteable($0.handoff.kind) }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if items.isEmpty {
                emptyState
            } else {
                itemList
            }
            if let msg = panel.statusMessage {
                Divider()
                Text(msg)
                    .font(.system(size: 11))
                    .foregroundStyle(T.Colors.textSecondary.color)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("handoff-status")
            }
            if items.contains(where: { LmuxController.isCommandPasteable($0.handoff.kind) }) {
                Divider()
                footerActions
            }
        }
        .frame(width: Self.width)
        .background(T.Colors.elevatedBackground.color)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "command")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(T.Colors.accent.color)
            VStack(alignment: .leading, spacing: 1) {
                Text("指令交接")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(T.Colors.textPrimary.color)
                Text(sourceSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(T.Colors.textTertiary.color)
            }
            Spacer()
            Button("關閉") {
                controller?.closeCommandHandoffPopover(returnFocusToDock: true)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(T.Colors.textSecondary.color)
            .accessibilityIdentifier("handoff-close")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var sourceSubtitle: String {
        guard let pane = activePane else { return "無作用中終端機" }
        let state = pane.commandHandoffs
        if let sid = state.sessionID, !sid.isEmpty {
            let short = String(sid.prefix(8))
            if let idx = state.completedTurnIndex {
                return "來源：Claude \(short) · 回合 \(idx)"
            }
            return "來源：Claude \(short)"
        }
        return "目前分頁：\(pane.title)"
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("目前回合尚無待確認指令")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(T.Colors.textPrimary.color)
            Text("Claude 回覆中的 lmux-command 區塊、建議執行指令與 Beat Handoff next 欄位會自動整理於此。")
                .font(.system(size: 11))
                .foregroundStyle(T.Colors.textTertiary.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("handoff-empty")
    }

    private var itemList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                        rowView(item, isHighlighted: panel.highlightedIndex == idx)
                            .id(item.id)
                    }
                }
                .padding(10)
            }
            .frame(maxHeight: 280)
            .onChange(of: panel.highlightedIndex) { _, idx in
                if idx >= 0 && idx < items.count {
                    proxy.scrollTo(items[idx].id, anchor: .center)
                } else if idx < 0, let first = items.first {
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
        }
    }

    private func rowView(_ item: SessionCommandItem, isHighlighted: Bool) -> some View {
        let pasteable = LmuxController.isCommandPasteable(item.handoff.kind)
        let selected = panel.selectedItemID == item.id && pasteable

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(kindLabel(item.handoff.kind))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(kindColor(item.handoff.kind))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(kindColor(item.handoff.kind).opacity(0.14), in: Capsule())

                Text("回合 \(item.turnIndex)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(T.Colors.textTertiary.color)

                Spacer()

                if pasteable {
                    Button("貼入") {
                        controller?.pasteCommandHandoffFromPanel(item)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .accessibilityIdentifier("handoff-paste-\(item.id)")
                }

                Button("複製") {
                    controller?.copyCommandHandoffFromPanel(item)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("handoff-copy-\(item.id)")
            }

            if item.handoff.kind == .ambiguous {
                Text("原文片段（邊界不明，請核對後再複製使用）：")
                    .font(.system(size: 10.5))
                    .foregroundStyle(T.Colors.textSecondary.color)
                Text(item.handoff.sourceText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(T.Colors.textPrimary.color)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(item.handoff.command)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(T.Colors.textPrimary.color)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(T.Colors.windowBackground.color.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))

                if item.handoff.kind == .beatNext {
                    if !item.handoff.sourceText.isEmpty && item.handoff.sourceText != item.handoff.command {
                        Text(item.handoff.sourceText)
                            .font(.system(size: 10.5))
                            .foregroundStyle(T.Colors.textSecondary.color)
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Beat Handoff next 僅供複製，不會自動貼入終端機。")
                        .font(.system(size: 10.5))
                        .foregroundStyle(T.Colors.textTertiary.color)
                } else if item.handoff.sourceText != item.handoff.command {
                    Text("原文：\(item.handoff.sourceText)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(T.Colors.textTertiary.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(selected ? T.Colors.rowSelected.color : (isHighlighted ? T.Colors.rowHover.color : T.Colors.glassCard.color))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(selected ? T.Colors.accent.color : (isHighlighted ? T.Colors.accent.color.opacity(0.5) : T.Colors.border.color), lineWidth: (selected || isHighlighted) ? 1.2 : 1)
        )
    }

    private var footerActions: some View {
        HStack {
            Text("貼入為 Shell 草稿，按 Enter 才會送出")
                .font(.system(size: 11))
                .foregroundStyle(T.Colors.textSecondary.color)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func kindLabel(_ kind: CommandHandoff.Kind) -> String {
        switch kind {
        case .marked: return "正式交接"
        case .beatNext: return "Beat 下一步"
        case .legacy: return "舊式候選"
        case .ambiguous: return "歧義待查閱"
        }
    }

    private func kindColor(_ kind: CommandHandoff.Kind) -> Color {
        switch kind {
        case .marked: return T.Colors.accent.color
        case .beatNext: return T.Colors.stateDone.color
        case .legacy: return T.Colors.stateNeedsInput.color
        case .ambiguous: return T.Colors.textSecondary.color
        }
    }
}
