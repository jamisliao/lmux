import AppKit
import SwiftUI
import LmuxTokens
import LmuxTranscript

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
    public let elapsedText: String?
    public let runningSubagentCount: Int?
    public let quotaText: String?
    fileprivate let timesActivity: Bool
    fileprivate let quotaExpiry: Date?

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
        gitDeletedText: String? = nil,
        elapsedText: String? = nil,
        runningSubagentCount: Int? = nil,
        quotaText: String? = nil,
        timesActivity: Bool = false,
        quotaExpiry: Date? = nil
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
        self.elapsedText = elapsedText
        self.runningSubagentCount = runningSubagentCount
        self.quotaText = quotaText
        self.timesActivity = timesActivity
        self.quotaExpiry = quotaExpiry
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
    var hudClock: AgentHUDClock?

    public init(
        model: AppModel,
        telemetry: PaneTelemetryDisplay? = nil,
        git: GitDiffSnapshot? = nil,
        onInspectTab: ((InspectorTab) -> Void)? = nil,
        onToggleInspector: (() -> Void)? = nil,
        hudClock: AgentHUDClock? = nil
    ) {
        self.model = model
        self.telemetry = telemetry
        self.git = git
        self.onInspectTab = onInspectTab
        self.onToggleInspector = onToggleInspector
        self.hudClock = hudClock
    }

    public static func presentation(
        telemetry: PaneTelemetryDisplay?, git: GitDiffSnapshot?, now: Date = Date()
    ) -> FooterPresentation {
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
        if let t = telemetry, hasTelemetry, t.contextLimitTokens > 0, t.contextPercent.isFinite {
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
        let elapsed = telemetry?.activityStartedAt.map {
            AgentHUDText.duration((telemetry?.activityEndedAt ?? now).timeIntervalSince($0))
        } ?? (hasTelemetry ? "無資料" : nil)
        let quota = quotaSummary(for: telemetry, now: now)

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
            gitDeletedText: deletedText,
            elapsedText: elapsed,
            runningSubagentCount: hasTelemetry ? telemetry?.runningSubagentCount : nil,
            quotaText: quota?.text,
            timesActivity: telemetry?.activityStartedAt != nil && telemetry?.activityEndedAt == nil,
            quotaExpiry: quota?.expiresAt
        )
    }

    private static func quotaSummary(
        for telemetry: PaneTelemetryDisplay?, now: Date
    ) -> (text: String, expiresAt: Date?)? {
        guard let telemetry, let limits = telemetry.rateLimits else { return nil }
        let product: AgentQuotaProduct
        switch telemetry.agentKind {
        case .claude: product = .claude
        case .codex: product = .codex
        case .agy, nil: return nil
        }
        var expiry: Date?
        let summaries = AgentQuotaRow.rows(for: product, limits: limits, now: now).compactMap { row -> String? in
            let name = row.period == .fiveHour ? "5h" : "7d"
            if row.isWaitingForUpdate { return "\(name) 等待更新" }
            var fields = [row.usedPercentage.map(AgentHUDText.percentage)].compactMap { $0 }
            if let seconds = row.resetCountdownSeconds,
               let reset = (row.period == .fiveHour ? limits.fiveHour : limits.sevenDay)?.resetsAt {
                fields.append(AgentHUDText.duration(TimeInterval(seconds)))
                expiry = max(expiry ?? reset, reset)
            }
            return fields.isEmpty ? nil : "\(name) \(fields.joined(separator: " "))"
        }
        return summaries.isEmpty ? nil : (summaries.joined(separator: " · "), expiry)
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

    enum Field: Equatable {
        case status, elapsed, model, subagents, context, quota, git
    }

    static func fontSize(for field: Field) -> CGFloat {
        switch field {
        case .status: 15
        case .elapsed, .model, .subagents, .context: 16
        case .quota, .git: 14
        }
    }

    static func visibleFields(at width: CGFloat, presentation: FooterPresentation) -> [Field] {
        // Reserve a useful model width and room for the two Inspector controls before adding details.
        var occupied: CGFloat = 390
        var fields: [Field] = [.status]
        func fits(_ points: CGFloat) -> Bool {
            guard occupied + points <= width else { return false }
            occupied += points
            return true
        }
        if presentation.elapsedText != nil {
            guard fits(86) else { return fields + [.model] }
            fields.append(.elapsed)
        }
        fields.append(.model)
        let hasAgentDetails = presentation.runningSubagentCount != nil || presentation.contextRatio != nil
        if hasAgentDetails {
            guard fits(144) else { return fields }
            if presentation.runningSubagentCount != nil { fields.append(.subagents) }
            if presentation.contextRatio != nil { fields.append(.context) }
        }
        if presentation.quotaText != nil {
            guard fits(262) else { return fields }
            fields.append(.quota)
        }
        if presentation.gitAddedText != nil && fits(150) { fields.append(.git) }
        return fields
    }

    public var body: some View {
        let telem = telemetry ?? model.telemetryStore?.display(for: model.hudPane)
        let git = git ?? model.gitDiffService.snapshot
        let presentation = Self.presentation(telemetry: telem, git: git, now: hudClock?.now ?? Date())

        GeometryReader { geometry in
            let fields = Self.visibleFields(at: geometry.size.width, presentation: presentation)
            let demand = AgentHUDClock.Demand(
                isTimingActivity: fields.contains(.elapsed) && presentation.timesActivity,
                expiresAt: fields.contains(.quota) ? presentation.quotaExpiry : nil
            )
            HStack(spacing: 8) {
                traceButton(presentation, fields: fields)
                if fields.contains(.git) { gitButton(presentation) }
                previewButton
                inspectorButton
            }
            .frame(height: geometry.size.height)
            .onChange(of: demand, initial: true) { _, demand in
                hudClock?.setDemand(demand, for: .footer)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .onDisappear { hudClock?.setDemand(.init(), for: .footer) }
    }

    private func traceButton(_ presentation: FooterPresentation, fields: [Field]) -> some View {
        let style = Self.capsuleStyle(for: presentation.agentState)
        let phase = switch presentation.agentState {
        case .running: "執行中"
        case .needsInput: "等待回應"
        case .done: "已完成"
        case .failed: "失敗"
        case .idle: "閒置"
        }
        var labels = [phase]
        if fields.contains(.elapsed), let elapsed = presentation.elapsedText { labels.append(elapsed) }
        labels.append(presentation.modelText)
        if fields.contains(.subagents), let count = presentation.runningSubagentCount {
            labels.append("\(count) 個子 agent")
        }
        if fields.contains(.context) { labels.append("Context \(presentation.contextPercentText)") }
        if fields.contains(.quota), let quota = presentation.quotaText { labels.append(quota) }

        return Button {
            onInspectTab?(.trace)
        } label: {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(style.dot).frame(width: 6, height: 6)
                    footerText(phase, field: .status, weight: .medium)
                }
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(style.text)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(style.pill, in: Capsule())
                .overlay(Capsule().strokeBorder(style.border, lineWidth: 0.5))

                if fields.contains(.elapsed), let elapsed = presentation.elapsedText {
                    footerText(elapsed, field: .elapsed, digits: true)
                        .fixedSize(horizontal: true, vertical: false)
                }
                footerText(presentation.modelText, field: .model, weight: .medium)
                    .foregroundStyle(T.Colors.textPrimary.color)
                    .layoutPriority(1)
                if fields.contains(.subagents), let count = presentation.runningSubagentCount {
                    HStack(spacing: 4) {
                        Image(systemName: "person.2")
                            .font(.system(size: 14))
                        footerText("\(count)", field: .subagents, digits: true)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                if fields.contains(.context) {
                    HStack(spacing: 4) {
                        Text("Context")
                            .font(.system(size: 14))
                        footerText(presentation.contextPercentText, field: .context, weight: .medium, digits: true)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                if fields.contains(.quota), let quota = presentation.quotaText {
                    footerText(quota, field: .quota, digits: true)
                        .fixedSize(horizontal: true, vertical: false)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(T.Colors.textSecondary.color)
            .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("執行記錄 · \(labels.joined(separator: " · "))")
        .help(presentation.statusText ?? "執行記錄")
    }

    private func gitButton(_ presentation: FooterPresentation) -> some View {
        Button {
            onInspectTab?(.diff)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 13))
                footerText(presentation.gitBranchText, field: .git, weight: .medium)
                    .frame(maxWidth: 104, alignment: .leading)
                if let added = presentation.gitAddedText, let deleted = presentation.gitDeletedText {
                    footerText(added, field: .git, digits: true).foregroundStyle(T.Colors.diffAddedFg.color)
                    footerText(deleted, field: .git, digits: true).foregroundStyle(T.Colors.diffRemovedFg.color)
                }
            }
            .foregroundStyle(T.Colors.textSecondary.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel("Git 變更：\(presentation.gitBranchText)，\(presentation.gitChangesText)")
    }

    private var previewButton: some View {
        Button {
            onInspectTab?(.preview)
        } label: {
            Label("即時預覽", systemImage: "eye")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(T.Colors.textSecondary.color)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .contentShape(Rectangle())
        }
        .fixedSize()
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel("即時預覽")
    }

    private var inspectorButton: some View {
        Button {
            if let onToggleInspector { onToggleInspector() } else { model.inspectorVisible.toggle() }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(model.inspectorVisible ? T.Colors.statusRunningText.color : T.Colors.textTertiary.color)
                Text("⌥⌘B")
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundStyle(T.Colors.textTertiary.color)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .fixedSize()
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel("切換右側欄 (⌥⌘B)")
    }

    private func footerText(
        _ text: String, field: Field, weight: Font.Weight = .regular, digits: Bool = false
    ) -> some View {
        let font = Font.system(size: Self.fontSize(for: field), weight: weight)
        return Text(text)
            .font(digits ? font.monospacedDigit() : font)
            .lineLimit(1)
    }
}
