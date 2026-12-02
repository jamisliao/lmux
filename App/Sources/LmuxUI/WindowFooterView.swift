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
    public let sessionName: String?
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
        sessionName: String? = nil,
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
        self.sessionName = sessionName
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
        let agentState = telemetry?.agentDisplay ?? .idle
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
        let elapsed = telemetry?.activityElapsed(at: now).map(AgentHUDText.duration)
        let quota = quotaSummary(for: telemetry, now: now)

        return FooterPresentation(
            modelText: model,
            sessionName: telemetry?.sessionName,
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
            timesActivity: telemetry?.isTimingActivity == true,
            quotaExpiry: quota?.expiresAt
        )
    }

    private static func quotaSummary(
        for telemetry: PaneTelemetryDisplay?, now: Date
    ) -> (text: String, expiresAt: Date?)? {
        guard let telemetry, let product = telemetry.quotaProduct, product != .agy,
              let limits = telemetry.rateLimits else { return nil }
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

    enum Field: Equatable {
        case session, status, elapsed, model, subagents, context, quota, git
    }

    static func visibleFields(at width: CGFloat, presentation: FooterPresentation) -> [Field] {
        // Keep the session, status and reported quotas visible before fitting secondary details.
        var remaining = width - (presentation.sessionName == nil ? 148 : 318)
        var fields: [Field] = presentation.sessionName == nil ? [.status] : [.session, .status]
        if presentation.quotaText != nil {
            fields.append(.quota)
            remaining -= 226
        }
        let optionalFields: [(Field, Bool, CGFloat)] = [
            (.model, presentation.modelText != "—", 124),
            (.context, presentation.contextRatio != nil, 86),
            (.elapsed, presentation.elapsedText != nil, 58),
            (.subagents, (presentation.runningSubagentCount ?? 0) > 0, 38),
            (.git, presentation.gitAddedText != nil, 108)
        ]
        for (field, available, space) in optionalFields where available && remaining >= space {
            fields.append(field)
            remaining -= space
        }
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
            HStack(spacing: 6) {
                traceButton(presentation, fields: fields)
                Spacer(minLength: 0)
                if fields.contains(.git) { gitButton(presentation) }
                separator
                HStack(spacing: 2) {
                    iconButton("eye", label: "即時預覽") { onInspectTab?(.preview) }
                    iconButton("sidebar.right", label: "切換右側欄 (⌥⌘B)", active: model.inspectorVisible) {
                        if let onToggleInspector { onToggleInspector() } else { model.inspectorVisible.toggle() }
                    }
                }
                .fixedSize()
            }
            .frame(height: geometry.size.height)
            .onChange(of: demand, initial: true) { _, demand in
                hudClock?.setDemand(demand, for: .footer)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: T.Layout.footerHeight)
        .onDisappear { hudClock?.setDemand(.init(), for: .footer) }
    }

    private func traceButton(_ presentation: FooterPresentation, fields: [Field]) -> some View {
        let style = switch presentation.agentState {
        case .running: ("執行中", T.Colors.statusRunningText.color)
        case .needsInput: ("等待回應", T.Colors.statusNeedsInputText.color)
        case .done: ("已完成", T.Colors.statusDoneText.color)
        case .failed: ("失敗", T.Colors.diffRemovedFg.color)
        case .idle: ("閒置", T.Colors.textSecondary.color)
        }
        let elapsed = fields.contains(.elapsed) ? presentation.elapsedText : nil
        let modelName = fields.contains(.model) ? presentation.modelText : nil
        let context = fields.contains(.context) ? "Context \(presentation.contextPercentText)" : nil
        let quota = fields.contains(.quota) ? presentation.quotaText : nil
        let subagents = fields.contains(.subagents) ? presentation.runningSubagentCount : nil
        let labels = [presentation.sessionName, style.0, elapsed, modelName, context, quota,
                      subagents.map { "\($0) 個子 agent" }].compactMap { $0 }

        let help = [presentation.sessionName, presentation.statusText].compactMap { $0 }.joined(separator: " · ")

        return Button {
            onInspectTab?(.trace)
        } label: {
            HStack(spacing: 10) {
                if let name = presentation.sessionName {
                    Text(name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(T.Colors.textPrimary.color)
                        .frame(maxWidth: 160, alignment: .leading)
                        .layoutPriority(1)
                }
                HStack(spacing: 5) {
                    Circle().fill(style.1).frame(width: 6, height: 6)
                    Text(style.0).foregroundStyle(style.1)
                    if let elapsed { Text(elapsed).monospacedDigit() }
                }
                .fixedSize()
                if modelName != nil || context != nil || quota != nil || subagents != nil {
                    separator
                    if let modelName {
                        Text(modelName)
                            .frame(maxWidth: 112, alignment: .leading)
                    }
                    if let context { Text(context).monospacedDigit().fixedSize() }
                    if let quota { Text(quota).monospacedDigit().fixedSize() }
                    if let subagents {
                        Label("\(subagents)", systemImage: "person.2")
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
            }
            .font(.system(size: 12, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(T.Colors.textSecondary.color)
            .padding(.horizontal, 6)
            .frame(minHeight: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel("執行記錄 · \(labels.joined(separator: " · "))")
        .help(help.isEmpty ? "執行記錄" : help)
    }

    private var separator: some View {
        Rectangle()
            .fill(T.Colors.separator.color)
            .frame(width: 1, height: 12)
            .accessibilityHidden(true)
    }

    private func gitButton(_ presentation: FooterPresentation) -> some View {
        Button {
            onInspectTab?(.diff)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(T.Colors.textSecondary.color)
                if let added = presentation.gitAddedText, let deleted = presentation.gitDeletedText {
                    Text(added).foregroundStyle(T.Colors.diffAddedFg.color)
                    Text(deleted).foregroundStyle(T.Colors.diffRemovedFg.color)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 6)
            .frame(maxWidth: 102, minHeight: 26)
            .contentShape(Rectangle())
        }
        .fixedSize()
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel("Git 變更：\(presentation.gitBranchText)，\(presentation.gitChangesText)")
        .help("\(presentation.gitBranchText) · \(presentation.gitChangesText)")
    }

    private func iconButton(
        _ symbol: String, label: String, active: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(active ? T.Colors.statusRunningText.color : T.Colors.textSecondary.color)
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(FooterHoverButtonStyle())
        .accessibilityLabel(label)
        .help(label)
    }
}
