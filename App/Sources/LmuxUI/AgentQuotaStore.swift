import Foundation
import LmuxHooks
import LmuxTranscript

enum AgentQuotaIdentity: Equatable {
    case sessionOnly
    case verifiedAccount(accountID: String, groupID: String)
}

struct AgentQuotaBinding: Equatable {
    let provider: AgentKind
    let sessionID: String
    let generation: UInt64
    var identity: AgentQuotaIdentity = .sessionOnly
}

@MainActor @Observable
final class AgentQuotaStore {
    private enum Location: Hashable {
        case pane(String)
        case shared(provider: AgentKind, accountID: String, groupID: String)
    }

    private struct Report {
        var latestNanos: UInt64
        var latestTieBreaker: Int?
        var limits: AccountRateLimits?
        var fiveHourReset: Date?
        var sevenDayReset: Date?
    }

    private var bindings: [String: AgentQuotaBinding] = [:]
    private var reports: [Location: Report] = [:]

    func bind(paneID: String, to binding: AgentQuotaBinding?) {
        let previous = bindings[paneID]
        guard previous != binding else { return }
        bindings[paneID] = binding
        guard let previous, let previousLocation = Self.location(for: previous, paneID: paneID) else { return }
        // Another verified pane may still be entitled to the account's last report.
        if case .shared = previousLocation,
           bindings.contains(where: { Self.location(for: $0.value, paneID: $0.key) == previousLocation }) {
            return
        }
        reports[previousLocation] = nil
    }

    func remove(paneID: String, provider: AgentKind) {
        if bindings[paneID]?.provider == provider { bind(paneID: paneID, to: nil) }
    }

    @discardableResult
    func record(
        _ limits: AccountRateLimits,
        paneID: String,
        binding: AgentQuotaBinding,
        reportedAtNanos: UInt64,
        tieBreaker: Int? = nil
    ) -> Bool {
        guard bindings[paneID] == binding,
              let location = Self.location(for: binding, paneID: paneID) else { return false }
        let previous = reports[location]
        // A Codex rollout can append an explicitly newer window out of emission order.
        let advancesCodexWindow: Bool
        if binding.provider == .codex, previous?.limits != nil,
           let reset = limits.sevenDay?.resetsAt, let previousReset = previous?.sevenDayReset {
            advancesCodexWindow = reset > previousReset
        } else {
            advancesCodexWindow = false
        }
        guard advancesCodexWindow || Self.isNewer(reportedAtNanos, tieBreaker: tieBreaker, than: previous)
        else { return false }
        let fiveHour = Self.accept(limits.fiveHour, after: previous?.fiveHourReset)
        let sevenDay = Self.accept(limits.sevenDay, after: previous?.sevenDayReset)
        guard fiveHour != nil || sevenDay != nil else { return false }
        reports[location] = Report(latestNanos: reportedAtNanos, latestTieBreaker: tieBreaker, limits: AccountRateLimits(
            fiveHour: fiveHour ?? previous?.limits?.fiveHour,
            sevenDay: sevenDay ?? previous?.limits?.sevenDay,
            updatedAt: limits.updatedAt
        ), fiveHourReset: fiveHour?.resetsAt ?? previous?.fiveHourReset,
           sevenDayReset: sevenDay?.resetsAt ?? previous?.sevenDayReset)
        return true
    }

    func discardSessionReport(
        paneID: String,
        binding: AgentQuotaBinding,
        through reportedAtNanos: UInt64,
        tieBreaker: Int? = nil,
        fromLatestRead: Bool = false
    ) {
        guard binding.identity == .sessionOnly, bindings[paneID] == binding else { return }
        let location = Location.pane(paneID)
        let previous = reports[location]
        let atLeastAsRecent = Self.isAtLeast(reportedAtNanos, tieBreaker: tieBreaker, than: previous)
        guard atLeastAsRecent || fromLatestRead else { return }
        // A rewritten file may prove ambiguity after removing the report already in the cache.
        // Clear the display and keep the original record's replay boundary.
        reports[location] = Report(latestNanos: atLeastAsRecent ? reportedAtNanos : previous?.latestNanos ?? 0,
                                   latestTieBreaker: atLeastAsRecent ? tieBreaker : previous?.latestTieBreaker,
                                   limits: nil, fiveHourReset: previous?.fiveHourReset, sevenDayReset: previous?.sevenDayReset)
    }

    private static func isNewer(_ nanos: UInt64, tieBreaker: Int?, than existing: Report?) -> Bool {
        guard let existing else { return nanos > 0 }
        if nanos != existing.latestNanos { return nanos > existing.latestNanos }
        guard let tieBreaker, let previous = existing.latestTieBreaker else { return false }
        return tieBreaker > previous
    }

    private static func isAtLeast(_ nanos: UInt64, tieBreaker: Int?, than existing: Report?) -> Bool {
        guard let existing else { return true }
        if nanos != existing.latestNanos { return nanos > existing.latestNanos }
        guard let tieBreaker, let previous = existing.latestTieBreaker else { return true }
        return tieBreaker >= previous
    }

    func limits(paneID: String, matching binding: AgentQuotaBinding) -> AccountRateLimits? {
        guard bindings[paneID] == binding, let location = Self.location(for: binding, paneID: paneID) else { return nil }
        return reports[location]?.limits
    }

    func limits(paneID: String, provider: AgentKind, sessionID: String?) -> AccountRateLimits? {
        guard let binding = bindings[paneID], binding.provider == provider, binding.sessionID == sessionID else { return nil }
        return limits(paneID: paneID, matching: binding)
    }

    private static func location(for binding: AgentQuotaBinding, paneID: String) -> Location? {
        guard !binding.sessionID.isEmpty, binding.provider != .agy else { return nil }
        switch binding.identity {
        case .sessionOnly:
            return .pane(paneID)
        case .verifiedAccount(let accountID, let groupID):
            guard !accountID.isEmpty, !groupID.isEmpty else { return nil }
            return .shared(provider: binding.provider, accountID: accountID, groupID: groupID)
        }
    }

    private static func accept(_ window: RateLimitWindowSnapshot?, after previousReset: Date?) -> RateLimitWindowSnapshot? {
        guard let window, window.usedPercentage != nil || window.resetsAt != nil else { return nil }
        if let resetsAt = window.resetsAt, let previousReset, resetsAt < previousReset {
            return nil
        }
        return window
    }
}
