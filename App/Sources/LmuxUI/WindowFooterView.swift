import AppKit
import SwiftUI
import LmuxTokens

private typealias T = LmuxTokens

// MARK: - Footer Backdrop (1:1 Apple Liquid Glass)

@MainActor
public final class FooterBackdrop: GlassBackdropView {
    public init(frame: NSRect = .zero) {
        super.init(
            frame: frame,
            materialStyle: .sidebar,
            translucentTint: T.Colors.footerBackground,
            opaqueTint: T.Colors.sidebarBackground
        )
    }

    public required init?(coder: NSCoder) { fatalError() }
}

// MARK: - Footer Presentation Model

public struct FooterPresentation: Equatable {
    public let modelText: String
    public let agentState: AgentDisplay
    public let statusText: String?
    public let latestToolText: String?
    public let latestToolArg: String?
    public let turnsText: String
    public let rendererText: String
    public let contextPercentText: String
    public let contextTokensText: String?
    public let contextRatio: Double?
    public let gitBranchText: String
    public let gitChangesText: String
    public let gitAddedText: String?
    public let gitDeletedText: String?

    public init(
        modelText: String,
        agentState: AgentDisplay = .idle,
        statusText: String? = nil,
        latestToolText: String? = nil,
        latestToolArg: String? = nil,
        turnsText: String,
        rendererText: String,
        contextPercentText: String,
        contextTokensText: String? = nil,
        contextRatio: Double?,
        gitBranchText: String,
        gitChangesText: String,
        gitAddedText: String? = nil,
        gitDeletedText: String? = nil
    ) {
        self.modelText = modelText
        self.agentState = agentState
        self.statusText = statusText
        self.latestToolText = latestToolText
        self.latestToolArg = latestToolArg
        self.turnsText = turnsText
        self.rendererText = rendererText
        self.contextPercentText = contextPercentText
        self.contextTokensText = contextTokensText
        self.contextRatio = contextRatio
        self.gitBranchText = gitBranchText
        self.gitChangesText = gitChangesText
        self.gitAddedText = gitAddedText
        self.gitDeletedText = gitDeletedText
    }
}

private struct FooterHoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverLabel(configuration: configuration)
    }

    private struct HoverLabel: View {
        let configuration: Configuration
        @State private var hovered = false

        var body: some View {
            configuration.label
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(hovered || configuration.isPressed ? T.Colors.glassCardHover.color : Color.clear)
                )
                .onHover { hovered = $0 }
        }
    }
}

// MARK: - Window Footer View

public struct WindowFooterView: View {
    @Bindable var model: AppModel
    var telemetry: PaneTelemetryDisplay?
    var git: GitDiffSnapshot?
    var onInspectTab: ((InspectorTab) -> Void)?
    var onToggleInspector: (() -> Void)?

    public init(
        model: AppModel,
        telemetry: PaneTelemetryDisplay? = nil,
        git: GitDiffSnapshot? = nil,
        onInspectTab: ((InspectorTab) -> Void)? = nil,
        onToggleInspector: (() -> Void)? = nil
    ) {
        self.model = model
        self.telemetry = telemetry
        self.git = git
        self.onInspectTab = onInspectTab
        self.onToggleInspector = onToggleInspector
    }

    public static func presentation(telemetry: PaneTelemetryDisplay?, git: GitDiffSnapshot?) -> FooterPresentation {
        let model = telemetry?.model ?? "—"
        let rawState = telemetry?.agentDisplay ?? .idle
        let agentState: AgentDisplay
        if case .idle = rawState, telemetry?.isActiveAgent == true, telemetry?.agentKind != .agy {
            agentState = .running(nil)
        } else {
            agentState = rawState
        }
        let statusText: String?
        switch agentState {
        case .needsInput(let detail):
            statusText = detail.flatMap { $0.isEmpty ? nil : $0 } ?? "等待回應"
        case .failed(let detail):
            statusText = detail.flatMap { $0.isEmpty ? nil : $0 } ?? "失敗"
        case .idle, .running, .done:
            statusText = nil
        }

        let latestToolText: String?
        let latestToolArg: String?
        if let lastTool = telemetry?.toolCalls.last {
            let prefix: String
            switch lastTool.status {
            case .running: prefix = "▶"
            case .succeeded: prefix = "✓"
            case .failed: prefix = "✕"
            case .interrupted: prefix = "⏹"
            }
            latestToolText = "\(prefix) \(lastTool.name)"
            latestToolArg = lastTool.argument?.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            latestToolText = nil
            latestToolArg = nil
        }
        let turns: String
        if let t = telemetry, t.turnCount > 0 {
            turns = "Turn \(t.turnCount)"
        } else {
            turns = "—"
        }
        let renderer = "Metal"
        let percentText: String
        let tokensText: String?
        let ratio: Double?
        let hasTelemetry = telemetry.map { $0.isActiveAgent || $0.model != nil || $0.contextUsedTokens > 0 || $0.agentDisplay != .idle } ?? false
        if let t = telemetry, hasTelemetry, t.contextLimitTokens > 0 {
            let clamped = min(max(t.contextPercent, 0), 1)
            percentText = "\(Int((clamped * 100).rounded()))%"
            ratio = clamped
            tokensText = "\(InspectorTraceView.formatTokens(t.contextUsedTokens)) / \(InspectorTraceView.formatTokens(t.contextLimitTokens))"
        } else {
            percentText = "—"
            ratio = nil
            tokensText = nil
        }
        let isRepo = git?.isGitRepo == true
        let branch = (isRepo ? git?.branch : nil) ?? "—"
        let added = git?.totalAdded ?? 0
        let deleted = git?.totalDeleted ?? 0
        let addedText = isRepo ? "+\(added)\(git?.hasDeferredAdditions == true ? "…" : "")" : nil
        let deletedText = isRepo ? "-\(deleted)" : nil
        let changes = addedText.map { "\($0) -\(deleted)" } ?? "—"

        return FooterPresentation(
            modelText: model,
            agentState: agentState,
            statusText: statusText,
            latestToolText: latestToolText,
            latestToolArg: (latestToolArg?.isEmpty == false) ? latestToolArg : nil,
            turnsText: turns,
            rendererText: renderer,
            contextPercentText: percentText,
            contextTokensText: tokensText,
            contextRatio: ratio,
            gitBranchText: branch,
            gitChangesText: changes,
            gitAddedText: addedText,
            gitDeletedText: deletedText
        )
    }

    private struct CapsuleStyle {
        let dot: Color
        let text: Color
        let pill: Color
        let border: Color
    }

    private static func capsuleStyle(for state: AgentDisplay) -> CapsuleStyle {
        switch state {
        case .running:
            return CapsuleStyle(
                dot: T.Colors.activePaneRing.color,
                text: T.Colors.statusRunningText.color,
                pill: T.Colors.statusRunningPill.color,
                border: T.Colors.statusRunningText.color.opacity(0.28)
            )
        case .needsInput:
            return CapsuleStyle(
                dot: T.Colors.needsInputRing.color,
                text: T.Colors.statusNeedsInputText.color,
                pill: T.Colors.statusNeedsInputPill.color,
                border: T.Colors.statusNeedsInputText.color.opacity(0.32)
            )
        case .done:
            return CapsuleStyle(
                dot: T.Colors.stateDone.color,
                text: T.Colors.statusDoneText.color,
                pill: T.Colors.statusDonePill.color,
                border: T.Colors.statusDoneText.color.opacity(0.28)
            )
        case .failed:
            return CapsuleStyle(
                dot: T.Colors.stateFailed.color,
                text: T.Colors.diffRemovedFg.color,
                pill: T.Colors.diffRemovedBg.color,
                border: T.Colors.diffRemovedFg.color.opacity(0.32)
            )
        case .idle:
            return CapsuleStyle(
                dot: T.Colors.textTertiary.color,
                text: T.Colors.textSecondary.color,
                pill: T.Colors.glassCard.color,
                border: T.Colors.glassBorder.color
            )
        }
    }

    public var body: some View {
        let telem = telemetry ?? model.telemetryStore?.display(for: model.selected?.focusedPane)
        let g = git ?? model.gitDiffService.snapshot
        let pres = Self.presentation(telemetry: telem, git: g)
        GeometryReader { geometry in
            footer(pres, compact: geometry.size.width < 960)
                .frame(maxHeight: .infinity)
        }
        .frame(height: T.Layout.footerHeight)
    }

    private func footer(_ pres: FooterPresentation, compact: Bool) -> some View {
        let style = Self.capsuleStyle(for: pres.agentState)
        return HStack(spacing: compact ? 5 : 8) {
            // Left: Agent capsule + Live tool chip + Renderer
            HStack(spacing: 6) {
                Button {
                    onInspectTab?(.trace)
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(style.dot)
                            .frame(width: 6, height: 6)
                        Text(pres.modelText)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(style.text)
                            .lineLimit(1)
                        if let status = pres.statusText {
                            Text("· \(status)")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(style.text)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: 140, alignment: .leading)
                                .layoutPriority(1)
                        }
                        if !compact, pres.turnsText != "—" {
                            Text("· \(pres.turnsText)")
                                .font(.system(size: 14))
                                .foregroundColor(T.Colors.textSecondary.color)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(style.pill)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                style.border,
                                lineWidth: 0.5
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("執行記錄：\(pres.modelText)\(pres.statusText.map { " · \($0)" } ?? "")")

                if !compact, let tool = pres.latestToolText {
                    Button {
                        onInspectTab?(.trace)
                    } label: {
                        HStack(spacing: 4) {
                            Text(tool)
                                .font(.system(size: 14, weight: .medium, design: .monospaced))
                                .foregroundColor(T.Colors.textPrimary.color)
                            if let arg = pres.latestToolArg {
                                Text(arg)
                                    .font(.system(size: 14, design: .monospaced))
                                    .foregroundColor(T.Colors.textSecondary.color)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: 120, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(T.Colors.glassSurfaceRecessed.color)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(T.Colors.glassBorder.color, lineWidth: 0.5)
                        )
                    }
                    .buttonStyle(FooterHoverButtonStyle())
                    .accessibilityLabel("最近工具：\(tool)\(pres.latestToolArg.map { " \($0)" } ?? "")")
                }

                if !compact {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(T.Colors.stateDone.color)
                            .frame(width: 5, height: 5)
                        Text(pres.rendererText)
                            .font(.system(size: 14))
                            .foregroundColor(T.Colors.textSecondary.color)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            // Center: Context window gauge
            Button {
                onInspectTab?(.trace)
            } label: {
                HStack(spacing: 6) {
                    Text("Context")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(T.Colors.textSecondary.color)
                        .lineLimit(1)
                    if !compact, let tokens = pres.contextTokensText {
                        Text(tokens)
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(T.Colors.textSecondary.color)
                            .lineLimit(1)
                    }
                    if !compact {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.gray.opacity(0.22))
                                    .frame(height: 5)
                                if let ratio = pres.contextRatio {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [T.Colors.activePaneRing.color, T.Colors.workspaceAccents[0].color],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(0, min(geo.size.width * CGFloat(ratio), geo.size.width)), height: 5)
                                }
                            }
                        }
                        .frame(width: 64, height: 5)
                    }

                    Text(pres.contextPercentText)
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundColor(T.Colors.textPrimary.color)
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(T.Colors.glassSurfaceRecessed.color)
                        )
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(FooterHoverButtonStyle())
            .accessibilityLabel("Context 負載：\(pres.contextPercentText)")

            Spacer(minLength: 4)

            // Right: Git + Preview + Inspector toggle
            HStack(spacing: 6) {
                Button {
                    onInspectTab?(.diff)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 14))
                        Text(pres.gitBranchText)
                            .font(.system(size: 14, weight: .medium))
                            .lineLimit(1)
                        if let added = pres.gitAddedText, let deleted = pres.gitDeletedText {
                            HStack(spacing: 3) {
                                Text(added).foregroundColor(T.Colors.diffAddedFg.color)
                                Text(deleted).foregroundColor(T.Colors.diffRemovedFg.color)
                            }
                            .font(.system(size: 14, design: .monospaced))
                            .lineLimit(1)
                        }
                    }
                    .foregroundColor(T.Colors.textSecondary.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FooterHoverButtonStyle())
                .accessibilityLabel("Git 變更：\(pres.gitBranchText)，\(pres.gitChangesText)")

                Rectangle()
                    .fill(T.Colors.glassBorder.color)
                    .frame(width: 0.5, height: 12)

                Button {
                    onInspectTab?(.preview)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                            .font(.system(size: 15))
                        if !compact {
                            Text("即時預覽")
                                .font(.system(size: 14, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                    .foregroundColor(T.Colors.textSecondary.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FooterHoverButtonStyle())
                .accessibilityLabel("即時預覽")

                Button {
                    if let onToggle = onToggleInspector {
                        onToggle()
                    } else {
                        model.inspectorVisible.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sidebar.right")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(model.inspectorVisible ? T.Colors.statusRunningText.color : T.Colors.textTertiary.color)
                        Text("⌥⌘B")
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .foregroundColor(T.Colors.textSecondary.color)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .fill(T.Colors.glassSurfaceRecessed.color)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .strokeBorder(T.Colors.glassBorder.color, lineWidth: 0.5)
                            )
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2.5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FooterHoverButtonStyle())
                .accessibilityLabel("切換右側欄 (⌥⌘B)")
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
    }
}
