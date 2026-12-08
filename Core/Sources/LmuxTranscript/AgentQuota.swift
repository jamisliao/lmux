import Foundation

public enum AgentQuotaProduct: Sendable, Equatable {
    case claude
    case codex
    case agy
}

public enum AgentQuotaPeriod: Sendable, Hashable {
    case fiveHour
    case sevenDay
}

public struct AgentQuotaRow: Sendable, Equatable {
    public let period: AgentQuotaPeriod
    public let usedPercentage: Double?
    public let resetCountdownSeconds: Int?
    public let isWaitingForUpdate: Bool

    /// Presents cached reports at the supplied time without discarding expired windows.
    public static func rows(for product: AgentQuotaProduct, limits: AccountRateLimits?, now: Date) -> [Self] {
        let applicableLimits = product == .agy ? nil : limits
        let weekly = Self(period: .sevenDay, window: applicableLimits?.sevenDay, now: now)
        if product == .codex { return [weekly] }
        let fiveHour = Self(period: .fiveHour, window: applicableLimits?.fiveHour, now: now)
        return [fiveHour, weekly]
    }

    private init(period: AgentQuotaPeriod, window: RateLimitWindowSnapshot?, now: Date) {
        self.period = period
        let resetInterval = window?.resetsAt?.timeIntervalSince(now)
        let secondsUntilReset = resetInterval.flatMap { $0.isFinite ? $0 : nil }
        if let secondsUntilReset, secondsUntilReset <= 0 {
            isWaitingForUpdate = true
            usedPercentage = nil
            resetCountdownSeconds = nil
        } else {
            isWaitingForUpdate = false
            usedPercentage = (window?.usedPercentage).flatMap { (0...100).contains($0) ? $0 : nil }
            resetCountdownSeconds = secondsUntilReset.flatMap { Int(exactly: $0.rounded(.up)) }
        }
    }
}
