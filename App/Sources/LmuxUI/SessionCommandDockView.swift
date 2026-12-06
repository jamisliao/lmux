import AppKit
import LmuxTokens

private typealias T = LmuxTokens

/// Callbacks triggered by the 3-icon Session Command Dock at the bottom of the central terminal canvas.
@MainActor
public struct SessionCommandDockActions {
    public var onCommand: () -> Void
    public var onTerminal: () -> Void
    public var onDocuments: () -> Void

    public init(
        onCommand: @escaping () -> Void = {},
        onTerminal: @escaping () -> Void = {},
        onDocuments: @escaping () -> Void = {}
    ) {
        self.onCommand = onCommand
        self.onTerminal = onTerminal
        self.onDocuments = onDocuments
    }
}

/// Individual icon pill inside `SessionCommandDockView`.
@MainActor
public final class SessionCommandDockButton: NSView {
    public let symbolName: String
    public var action: (() -> Void)?
    public var onKeyDown: ((NSEvent) -> Bool)?

    public var showsBadgeDot = false {
        didSet {
            if showsBadgeDot != oldValue {
                needsDisplay = true
            }
        }
    }

    public var isPressedState = false {
        didSet {
            if isPressedState != oldValue {
                needsDisplay = true
            }
        }
    }

    private var hovering = false { didSet { if hovering != oldValue { needsDisplay = true } } }
    private var trackingMouseDown = false { didSet { if trackingMouseDown != oldValue { needsDisplay = true } } }

    public init(symbolName: String, label: String, help: String, initialValue: String? = nil) {
        self.symbolName = symbolName
        super.init(frame: .zero)
        wantsLayer = true
        toolTip = help
        setAccessibilityRole(.button)
        setAccessibilityLabel(label)
        if let initialValue {
            setAccessibilityValue(initialValue)
        }
    }

    public required init?(coder: NSCoder) { fatalError() }

    public override var acceptsFirstResponder: Bool { !isHiddenOrHasHiddenAncestor }
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    public override var focusRingMaskBounds: NSRect { bounds.insetBy(dx: 1, dy: 1) }
    public override func drawFocusRingMask() {
        let r = bounds.insetBy(dx: 1, dy: 1)
        NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2).fill()
    }

    public override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { needsDisplay = true }
        return ok
    }

    public override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        needsDisplay = true
        return ok
    }

    public override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        ))
    }

    public override func mouseEntered(with event: NSEvent) { hovering = true }
    public override func mouseExited(with event: NSEvent) { hovering = false; trackingMouseDown = false }

    public override func mouseDown(with event: NSEvent) {
        trackingMouseDown = true
    }

    public override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        let shouldFire = trackingMouseDown && inside
        trackingMouseDown = false
        if shouldFire { action?() }
    }

    public func performClick() {
        action?()
    }

    public override func accessibilityPerformPress() -> Bool {
        performClick()
        return true
    }

    public override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) == true { return }
        if event.keyCode == 49 || event.keyCode == 36 || event.keyCode == 76 {
            performClick()
            return
        }
        super.keyDown(with: event)
    }

    public override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 0.5, dy: 0.5)
        let pill = NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2)

        if trackingMouseDown {
            T.Colors.commandDockButtonActive.nsColor.setFill()
            pill.fill()
        } else if isPressedState {
            T.Colors.commandDockButtonPressed.nsColor.setFill()
            pill.fill()
            T.Colors.glassHighlightBorder.nsColor.setStroke()
            pill.lineWidth = 1
            pill.stroke()
        } else if hovering {
            T.Colors.commandDockButtonHover.nsColor.setFill()
            pill.fill()
        }

        let fg = (isPressedState ? T.Colors.commandDockIconPressed : T.Colors.commandDockIcon).nsColor
        let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)
            .applying(.init(paletteColors: [fg]))
        if let sym = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) {
            let imgSize = sym.size
            let dst = NSRect(
                x: round((bounds.width - imgSize.width) / 2),
                y: round((bounds.height - imgSize.height) / 2),
                width: imgSize.width,
                height: imgSize.height
            )
            sym.draw(in: dst)
        }

        if showsBadgeDot {
            let dotRect = NSRect(x: bounds.width - 11, y: bounds.height - 9, width: 5, height: 5)
            T.Colors.commandDockBadgeDot.nsColor.setFill()
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }
}

/// Centered 3-icon liquid glass dock sitting between the terminal split tree and the Window Footer.
@MainActor
public final class SessionCommandDockView: NSView {
    public static let naturalSize = NSSize(
        width: T.Layout.commandDockPaddingX * 2
            + T.Layout.commandDockButtonWidth * 3
            + T.Layout.commandDockButtonGap * 2,
        height: T.Layout.commandDockPaddingY * 2 + T.Layout.commandDockButtonHeight
    )

    public let backdrop = GlassBackdropView(
        materialStyle: .popover,
        translucentTint: T.Colors.commandDockTint,
        opaqueTint: T.Colors.commandDockOpaque
    )
    private let pillClipView = CapsuleClipView()
    private let borderView = CapsuleBorderView()

    public let commandButton = SessionCommandDockButton(
        symbolName: "command",
        label: "指令交接",
        help: "指令交接：檢視目前 session 的待確認指令 (⌘⇧K)",
        initialValue: "無待確認指令"
    )
    public let terminalButton = SessionCommandDockButton(
        symbolName: "terminal",
        label: "Inspector 終端機",
        help: "切換右側 Inspector 終端機分頁",
        initialValue: "已收合"
    )
    public let documentsButton = SessionCommandDockButton(
        symbolName: "doc.text",
        label: "Session 文件",
        help: "切換右側 Inspector 文件分頁",
        initialValue: "未選取"
    )

    public var actions = SessionCommandDockActions() {
        didSet { wireActions() }
    }

    /// Test & accessibility override forcing opaque solid fill instead of translucency.
    public var forceOpaqueForTests: Bool {
        get { backdrop.forceOpaque }
        set {
            backdrop.forceOpaque = newValue
            needsDisplay = true
        }
    }

    public var isResizing: Bool {
        get { backdrop.isResizing }
        set { backdrop.isResizing = newValue }
    }

    public var isOpaqueFallback: Bool { backdrop.isOpaqueFallback }

    public var orderedButtons: [SessionCommandDockButton] {
        [commandButton, terminalButton, documentsButton]
    }

    public override init(frame: NSRect = .zero) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.35
        layer?.shadowRadius = 10
        layer?.shadowOffset = NSSize(width: 0, height: -4)

        setAccessibilityRole(.group)
        setAccessibilityLabel("工作台捷徑")

        pillClipView.addSubview(backdrop)
        addSubview(pillClipView)
        addSubview(borderView)
        for btn in orderedButtons {
            addSubview(btn)
            btn.onKeyDown = { [weak self, weak btn] event in
                guard let self, let btn else { return false }
                return self.handleButtonKeyDown(event, from: btn)
            }
        }
        wireActions()
    }

    public required init?(coder: NSCoder) { fatalError() }

    public var onExitDockFocus: (() -> Void)?

    private func wireActions() {
        commandButton.action = { [weak self] in self?.actions.onCommand() }
        terminalButton.action = { [weak self] in self?.actions.onTerminal() }
        documentsButton.action = { [weak self] in self?.actions.onDocuments() }
    }

    private func handleButtonKeyDown(_ event: NSEvent, from button: SessionCommandDockButton) -> Bool {
        let buttons = orderedButtons
        guard let idx = buttons.firstIndex(where: { $0 === button }) else { return false }
        switch event.keyCode {
        case 53: // Escape -> return focus to terminal without sending PTY bytes
            onExitDockFocus?()
            return true
        case 123: // Left arrow
            let prev = buttons[(idx + buttons.count - 1) % buttons.count]
            window?.makeFirstResponder(prev)
            return true
        case 124: // Right arrow
            let next = buttons[(idx + 1) % buttons.count]
            window?.makeFirstResponder(next)
            return true
        case 48: // Tab / Shift-Tab inside dock
            let shift = event.modifierFlags.contains(.shift)
            if shift {
                if idx > 0 {
                    window?.makeFirstResponder(buttons[idx - 1])
                } else {
                    onExitDockFocus?()
                }
            } else {
                if idx + 1 < buttons.count {
                    window?.makeFirstResponder(buttons[idx + 1])
                } else {
                    onExitDockFocus?()
                }
            }
            return true
        default:
            return false
        }
    }

    public func updateCandidateState(count: Int) {
        commandButton.showsBadgeDot = count > 0
        commandButton.setAccessibilityValue(count > 0 ? "\(count) 個待確認指令" : "無待確認指令")
    }

    public func updateInspectorState(
        inspectorVisible: Bool,
        activeTab: InspectorTab,
        handoffOpen: Bool
    ) {
        commandButton.isPressedState = handoffOpen
        let terminalOpen = inspectorVisible && activeTab == .terminal
        let documentsOpen = inspectorVisible && activeTab == .documents
        terminalButton.isPressedState = terminalOpen
        documentsButton.isPressedState = documentsOpen
        terminalButton.setAccessibilityValue(terminalOpen ? "已展開" : "已收合")
        documentsButton.setAccessibilityValue(documentsOpen ? "已展開" : "已收合")
    }

    public override func layout() {
        super.layout()
        pillClipView.frame = bounds
        backdrop.frame = pillClipView.bounds
        borderView.frame = bounds

        let padX = T.Layout.commandDockPaddingX
        let padY = T.Layout.commandDockPaddingY
        let w = T.Layout.commandDockButtonWidth
        let h = T.Layout.commandDockButtonHeight
        let gap = T.Layout.commandDockButtonGap
        var x = padX
        for btn in orderedButtons {
            btn.frame = NSRect(x: x, y: padY, width: w, height: h)
            x += w + gap
        }
    }
}

private final class CapsuleClipView: NSView {
    override init(frame: NSRect = .zero) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        layer?.cornerRadius = bounds.height / 2
    }
}

private final class CapsuleBorderView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard bounds.width > 2, bounds.height > 2 else { return }
        let r = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: r, xRadius: r.height / 2, yRadius: r.height / 2)
        T.Colors.commandDockBorder.nsColor.setStroke()
        path.lineWidth = 1
        path.stroke()

        // Specular top arc accent matching Liquid Glass capsule rim.
        let topArc = NSBezierPath()
        let insetX = min(bounds.width * 0.25, bounds.height * 0.6)
        topArc.move(to: NSPoint(x: insetX, y: bounds.height - 1))
        topArc.line(to: NSPoint(x: bounds.width - insetX, y: bounds.height - 1))
        T.Colors.commandDockTopRim.nsColor.setStroke()
        topArc.lineWidth = 0.75
        topArc.stroke()
    }
}

extension LmuxController {
    public func focusCommandDock() {
        guard let dock = root?.content.commandDockView, !dock.isHidden else { return }
        if let target = dock.orderedButtons.first(where: { !$0.isHidden && $0.acceptsFirstResponder }) {
            window.makeFirstResponder(target)
        }
    }

    public func exitCommandDockFocus() {
        guard let pane = model.selected?.zoomedPane ?? model.selected?.focusedPane else { return }
        if let s = pane.surface {
            window.makeFirstResponder(s)
        } else if let preview = pane.preview {
            window.makeFirstResponder(preview.webView)
        }
    }

    func configureCommandDock() {
        commandDockActions = SessionCommandDockActions(
            onCommand: { [weak self] in
                guard let self else { return }
                self.toggleCommandHandoffPopover()
            },
            onTerminal: { [weak self] in
                guard let self else { return }
                let terminalVisible = self.model.inspectorVisible
                    && self.model.inspectorTab == .terminal
                    && !(self.root?.rightInspectorHost.isHidden ?? true)
                if terminalVisible {
                    self.toggleInspector()
                } else {
                    self.showInspectorTab(.terminal)
                }
                self.syncCommandDockState()
            },
            onDocuments: { [weak self] in
                guard let self else { return }
                self.showInspectorTab(.documents)
                self.syncCommandDockState()
            }
        )
        root?.content.commandDockView.onExitDockFocus = { [weak self] in
            self?.exitCommandDockFocus()
        }
        trackCommandDockState()
    }

    func syncCommandDockState() {
        guard let dock = root?.content.commandDockView else { return }
        let activePane = model.selected?.zoomedPane ?? model.selected?.focusedPane
        let shouldShowDock = activePane?.surface != nil
        if let content = root?.content, content.showsCommandDock != shouldShowDock {
            content.showsCommandDock = shouldShowDock
            root?.needsLayout = true
        }
        let sourcePane = model.commandDockPane
        let count = sourcePane?.commandHandoffs.items.count ?? 0
        if commandHandoffPanel.isOpen && sourcePane == nil && dock.isHidden {
            closeCommandHandoffPopover(returnFocusToDock: false)
            return
        }
        dock.updateCandidateState(count: count)
        dock.updateInspectorState(
            inspectorVisible: model.inspectorVisible && !(root?.rightInspectorHost.isHidden ?? true),
            activeTab: model.inspectorTab,
            handoffOpen: isCommandHandoffPopoverShown
        )
        syncOpenCommandHandoffSourceIfNeeded()
    }

    private func trackCommandDockState() {
        guard !didShutdown else { return }
        withObservationTracking {
            _ = model.selectedID
            let ws = model.selected
            _ = ws?.zoomedPane?.id
            _ = ws?.focusedPane?.id
            let pane = model.commandDockPane
            _ = pane?.id
            _ = pane?.commandHandoffs.sessionID
            _ = pane?.commandHandoffs.generation
            _ = pane?.commandHandoffs.turnGeneration
            _ = pane?.commandHandoffs.completedTurnUUID
            _ = pane?.commandHandoffs.replyVersion
            _ = pane?.commandHandoffs.items.count
            _ = model.inspectorVisible
            _ = model.inspectorTab
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, !self.didShutdown else { return }
                    self.trackCommandDockState()
                }
            }
        }
        syncCommandDockState()
    }
}
