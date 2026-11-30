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
        var limits: AccountRateLimits?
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
        reportedAtNanos: UInt64
    ) -> Bool {
        guard bindings[paneID] == binding,
              let location = Self.location(for: binding, paneID: paneID),
              reportedAtNanos > (reports[location]?.latestNanos ?? 0) else { return false }
        let previous = reports[location]?.limits
        let fiveHour = Self.accept(limits.fiveHour, after: previous?.fiveHour)
        let sevenDay = Self.accept(limits.sevenDay, after: previous?.sevenDay)
        guard fiveHour != nil || sevenDay != nil else { return false }
        reports[location] = Report(latestNanos: reportedAtNanos, limits: AccountRateLimits(
            fiveHour: fiveHour ?? previous?.fiveHour,
            sevenDay: sevenDay ?? previous?.sevenDay,
            updatedAt: limits.updatedAt
        ))
        return true
    }

    func discardSessionReport(paneID: String, binding: AgentQuotaBinding, through reportedAtNanos: UInt64) {
        guard binding.identity == .sessionOnly, bindings[paneID] == binding else { return }
        let location = Location.pane(paneID)
        guard reportedAtNanos >= (reports[location]?.latestNanos ?? 0) else { return }
        reports[location] = Report(latestNanos: reportedAtNanos, limits: nil)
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

    private static func accept(_ window: RateLimitWindowSnapshot?, after previous: RateLimitWindowSnapshot?) -> RateLimitWindowSnapshot? {
        guard let window, window.usedPercentage != nil || window.resetsAt != nil else { return nil }
        if let resetsAt = window.resetsAt, let previousReset = previous?.resetsAt, resetsAt < previousReset {
            return nil
        }
        return window
    }
}
