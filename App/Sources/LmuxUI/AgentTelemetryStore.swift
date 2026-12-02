import Foundation
import LmuxHooks
import LmuxTranscript

public struct PaneTelemetryDisplay: Equatable {
    public var subagentActivities: [SubagentActivity] = []
    public var runningSubagentCount = 0
    public var activityStartedAt: Date?
    public var activityEndedAt: Date?
    public var model: String?
    public var sessionName: String?
    public var effortLevel: String?
    public var turnCount: Int
    public var contextUsedTokens: Int
    public var contextLimitTokens: Int
    public var inputTokens: Int
    public var outputTokens: Int
    public var cacheReadTokens: Int
    public var estimatedCostUSD: Double?
    public var contextPercent: Double
    public var toolCalls: [ToolCallEntry]
    public var isActiveAgent: Bool
    public var agentDisplay: AgentDisplay
    public var agentKind: AgentKind?
    public var rateLimits: AccountRateLimits?

    public init(model: String? = nil,
                sessionName: String? = nil,
                effortLevel: String? = nil,
                turnCount: Int = 0,
                contextUsedTokens: Int = 0,
                contextLimitTokens: Int = 0,
                inputTokens: Int = 0,
                outputTokens: Int = 0,
                cacheReadTokens: Int = 0,
                estimatedCostUSD: Double? = nil,
                contextPercent: Double = 0,
                toolCalls: [ToolCallEntry] = [],
                isActiveAgent: Bool = false,
                agentDisplay: AgentDisplay = .idle,
                agentKind: AgentKind? = nil,
                rateLimits: AccountRateLimits? = nil) {
        self.model = model
        self.sessionName = sessionName
        self.effortLevel = effortLevel
        self.turnCount = turnCount
        self.contextUsedTokens = contextUsedTokens
        self.contextLimitTokens = contextLimitTokens
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheReadTokens = cacheReadTokens
        self.estimatedCostUSD = estimatedCostUSD
        self.contextPercent = contextPercent
        self.toolCalls = toolCalls
        self.isActiveAgent = isActiveAgent
        self.agentDisplay = agentDisplay
        self.agentKind = agentKind
        self.rateLimits = rateLimits
    }

    var isTimingActivity: Bool {
        activityStartedAt != nil && activityEndedAt == nil
    }

    func activityElapsed(at now: Date) -> TimeInterval? {
        guard let start = activityStartedAt else { return nil }
        if let end = activityEndedAt { return max(0, end.timeIntervalSince(start)) }
        return isTimingActivity ? max(0, now.timeIntervalSince(start)) : nil
    }

    var quotaProduct: AgentQuotaProduct? {
        switch agentKind {
        case .claude: return .claude
        case .codex: return .codex
        case .agy: return .agy
        case nil: return nil
        }
    }

    func nextQuotaExpiry(at now: Date) -> Date? {
        guard let product = quotaProduct, product != .agy, let limits = rateLimits else { return nil }
        return AgentQuotaRow.rows(for: product, limits: limits, now: now)
            .compactMap { row in
                switch row.period {
                case .fiveHour: return limits.fiveHour?.resetsAt
                case .sevenDay: return limits.sevenDay?.resetsAt
                }
            }
            .max()
    }
}

@MainActor @Observable
public final class AgentTelemetryStore {
    private struct StatusLineTelemetry {
        let sessionID: String?
        let sessionName: String?
        let effortLevel: String?
        let modelDisplayName: String?
        let contextUsedTokens: Int?
        let contextLimitTokens: Int?
        let contextPercent: Double?
        let inputTokens: Int?
        let outputTokens: Int?
        let cacheReadTokens: Int?
        let totalCostUSD: Double?
    }

    private struct StatusLineReport {
        let sentAtNanos: UInt64
        let telemetry: StatusLineTelemetry
    }

    private var snapshotsByPane: [String: AgentTelemetrySnapshot] = [:]
    private var statusLineByPane: [String: StatusLineReport] = [:]
    @ObservationIgnored private var codexQuotaReadByPane: [String: Int] = [:]
    let quotaStore = AgentQuotaStore()

    public init() {}

    public func display(for pane: Pane?) -> PaneTelemetryDisplay {
        guard let pane else { return PaneTelemetryDisplay() }
        let agentKind: AgentKind = pane.codexReport == nil ? pane.agentKind : .codex
        let matchesHookProvider = agentKind == pane.agentKind
        let snap = (matchesHookProvider ? snapshotsByPane[pane.id] : nil) ?? AgentTelemetrySnapshot()
        let report = agentKind == .claude ? statusLineByPane[pane.id] : nil
        let statusLine = report?.telemetry.sessionID == pane.claudeSessionID ? report : nil
        let official = statusLine?.telemetry
        let toolStream = matchesHookProvider ? pane.agent.toolStream : ToolCallStream()
        let hasLiveAgent = official != nil || pane.agent.state != .idle || pane.runsClaude || pane.codexReport != nil
        let fallbackLabel: String
        switch agentKind {
        case .claude: fallbackLabel = "claude"
        case .codex: fallbackLabel = "codex"
        case .agy: fallbackLabel = "antigravity"
        }
        let hookModel = matchesHookProvider ? pane.hookModel : nil
        let model = official?.modelDisplayName ?? snap.model ?? hookModel ?? (hasLiveAgent ? fallbackLabel : nil)
        let transcriptLimit = snap.model != nil || snap.hasReportedContextLimit
            ? snap.contextLimitTokens : ModelPricing.contextLimit(for: model)
        let contextLimit = official?.contextLimitTokens ?? transcriptLimit
        let contextUsed = official?.contextUsedTokens ?? snap.contextUsedTokens
        let derivedPercent = contextLimit > 0 ? Double(contextUsed) / Double(contextLimit) : 0
        let contextPercent = official?.contextPercent ?? derivedPercent
        let turns = max(snap.turnCount, toolStream.turnCount)
        let isActive = hasLiveAgent
        let cachedLimits = quotaStore.limits(paneID: pane.id, provider: agentKind, sessionID: pane.claudeSessionID)
        let rateLimits: AccountRateLimits?
        switch agentKind {
        case .claude: rateLimits = cachedLimits
        case .codex: rateLimits = cachedLimits.flatMap { $0.updatedAt > pane.hudCodexQuotaSince ? $0 : nil }
        case .agy: rateLimits = nil
        }

        var display = PaneTelemetryDisplay(
            model: model,
            sessionName: pane.sessionTitle ?? official?.sessionName,
            effortLevel: official?.effortLevel,
            turnCount: turns,
            contextUsedTokens: contextUsed,
            contextLimitTokens: contextLimit,
            inputTokens: official?.inputTokens ?? snap.inputTokens,
            outputTokens: official?.outputTokens ?? snap.outputTokens,
            cacheReadTokens: official?.cacheReadTokens ?? snap.cacheReadTokens,
            estimatedCostUSD: official?.totalCostUSD ?? snap.estimatedCostUSD,
            contextPercent: contextPercent,
            toolCalls: toolStream.entries,
            isActiveAgent: isActive,
            agentDisplay: pane.display,
            agentKind: agentKind,
            rateLimits: rateLimits
        )
        if matchesHookProvider {
            display.subagentActivities = pane.agent.subagentActivities
            display.runningSubagentCount = pane.agent.runningSubagentCountForHUD
        }
        display.activityStartedAt = pane.hudActivityStartedAt
        display.activityEndedAt = pane.hudActivityEndedAt
        return display
    }

    public func recordSnapshot(_ snapshot: AgentTelemetrySnapshot, for paneID: String) {
        snapshotsByPane[paneID] = snapshot
    }

    public func clear(paneID: String) {
        snapshotsByPane.removeValue(forKey: paneID)
        statusLineByPane.removeValue(forKey: paneID)
        codexQuotaReadByPane.removeValue(forKey: paneID)
        quotaStore.bind(paneID: paneID, to: nil)
    }

    func clearStatusLine(paneID: String) {
        statusLineByPane.removeValue(forKey: paneID)
        quotaStore.remove(paneID: paneID, provider: .claude)
    }

    @discardableResult
    func recordStatusLine(_ message: StatusLineMessage, boundAtNanos: UInt64) -> Bool {
        guard let sessionID = message.payload.sessionID, !sessionID.isEmpty,
              message.sentAtNanos >= boundAtNanos else { return false }
        let previous = statusLineByPane[message.paneID]
        guard previous.map({ $0.sentAtNanos < message.sentAtNanos }) ?? true else { return false }
        let (snapshot, rates) = Self.map(message.payload)
        let binding = AgentQuotaBinding(provider: .claude, sessionID: sessionID, generation: boundAtNanos)
        quotaStore.bind(paneID: message.paneID, to: binding)
        if let rates {
            quotaStore.record(rates, paneID: message.paneID, binding: binding, reportedAtNanos: message.sentAtNanos)
        }
        statusLineByPane[message.paneID] = StatusLineReport(sentAtNanos: message.sentAtNanos, telemetry: snapshot)
        return true
    }

    func recordCodexQuota(_ report: CodexRollout.WeeklyQuotaReport?, sessionID: String, read: Int,
                          ambiguous: Bool, for pane: Pane, generation: UInt64) {
        guard pane.agentKind == .codex, sessionID == pane.claudeSessionID,
              read > codexQuotaReadByPane[pane.id, default: 0] else { return }
        codexQuotaReadByPane[pane.id] = read
        let reportedAtNanos = report.flatMap { report -> UInt64? in
            let seconds = report.reportedAt.timeIntervalSince1970
            guard report.sessionID == sessionID, report.reportedAt > pane.hudCodexQuotaSince,
                  seconds > 0, seconds < 4_102_444_800 else { return nil }
            return UInt64(seconds * 1_000_000_000)
        }
        let binding = AgentQuotaBinding(provider: .codex, sessionID: sessionID, generation: generation)
        if ambiguous {
            quotaStore.bind(paneID: pane.id, to: binding)
            quotaStore.discardSessionReport(paneID: pane.id, binding: binding, through: reportedAtNanos ?? 0,
                                            tieBreaker: report?.byteOffset, fromLatestRead: true)
            return
        }
        guard let report, let reportedAtNanos else { return }
        quotaStore.bind(paneID: pane.id, to: binding)
        quotaStore.record(
            AccountRateLimits(sevenDay: .init(usedPercentage: report.usedPercentage, resetsAt: report.resetsAt),
                              updatedAt: report.reportedAt),
            paneID: pane.id, binding: binding, reportedAtNanos: reportedAtNanos, tieBreaker: report.byteOffset
        )
    }

    private static func map(_ payload: StatusLinePayload, now: Date = Date()) -> (StatusLineTelemetry, AccountRateLimits?) {
        let usage = payload.contextWindow?.currentUsage
        let input = usage?.inputTokens.map { max(0, $0) }
        let cacheCreation = usage?.cacheCreationInputTokens.map { max(0, $0) }
        let cacheRead = usage?.cacheReadInputTokens.map { max(0, $0) }
        let output = (payload.contextWindow?.totalOutputTokens ?? usage?.outputTokens).map { max(0, $0) }
        let inputs = [input, cacheCreation, cacheRead].compactMap { $0 }
        let contextUsed: Int? = inputs.isEmpty ? nil : inputs.reduce(0) { partial, count in
            let (sum, overflow) = partial.addingReportingOverflow(count)
            return overflow ? Int.max : sum
        }
        let contextLimit = payload.contextWindow?.contextWindowSize.flatMap { $0 > 0 ? $0 : nil }
        let officialPercent = percentage(payload.contextWindow?.usedPercentage)
        // Some early/compaction reports carry 0 even when current_usage clearly has load.
        let contextPercent = officialPercent == 0 && (contextUsed ?? 0) > 0 && contextLimit != nil
            ? nil : officialPercent.map { $0 / 100 }
        let sessionName = displayText(payload.sessionName).map(Pane.displayTitle)
        let snapshot = StatusLineTelemetry(
            sessionID: payload.sessionID,
            sessionName: sessionName.flatMap { $0.isEmpty ? nil : $0 },
            effortLevel: displayText(payload.effort?.level),
            modelDisplayName: displayText(payload.model?.displayName) ?? displayText(payload.model?.id),
            contextUsedTokens: contextUsed,
            contextLimitTokens: contextLimit,
            contextPercent: contextPercent,
            inputTokens: input,
            outputTokens: output,
            cacheReadTokens: cacheRead,
            totalCostUSD: payload.cost?.totalCostUSD.flatMap { $0.isFinite ? max(0, $0) : nil }
        )
        let fiveHour = mapRateWindow(payload.rateLimits?.fiveHour)
        let sevenDay = mapRateWindow(payload.rateLimits?.sevenDay)
        let rateLimits = fiveHour != nil || sevenDay != nil
            ? AccountRateLimits(fiveHour: fiveHour, sevenDay: sevenDay, updatedAt: now) : nil
        return (snapshot, rateLimits)
    }

    private static func mapRateWindow(_ window: StatusLinePayload.RateLimitWindow?) -> RateLimitWindowSnapshot? {
        let used = window?.usedPercentage.flatMap { (0...100).contains($0) ? $0 : nil }
        let resetsAt = window?.resetsAt.flatMap { seconds in
            seconds.isFinite && seconds > 0 && seconds < 4_102_444_800 ? Date(timeIntervalSince1970: seconds) : nil
        }
        guard used != nil || resetsAt != nil else { return nil }
        return RateLimitWindowSnapshot(usedPercentage: used, resetsAt: resetsAt)
    }

    private static func percentage(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return min(100, max(0, value))
    }

    private static func displayText(_ value: String?) -> String? {
        guard let value else { return nil }
        let filtered = value.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        let cleaned = String(filtered).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : String(cleaned.prefix(80))
    }
}
