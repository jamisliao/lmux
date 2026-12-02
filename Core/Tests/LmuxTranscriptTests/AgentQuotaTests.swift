// @feature: agent-hud.feature
// @scenario: 根據 agent 顯示用量週期
// @scenario: Antigravity 首版顯示沒有可用配額資料
// @scenario: 重置時間已到但近期用量尚未回報
// @scenario: 用量資料或重置時間缺失
import Foundation
import Testing
import LmuxTranscript

struct AgentQuotaTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func productsExposeOnlyTheirSupportedPeriods() {
        let limits = AccountRateLimits(
            fiveHour: .init(usedPercentage: 25, resetsAt: now.addingTimeInterval(120)),
            sevenDay: .init(usedPercentage: 60, resetsAt: now.addingTimeInterval(360)),
            updatedAt: now
        )

        let claude = AgentQuotaRow.rows(for: .claude, limits: limits, now: now)
        #expect(claude.map(\.period) == [.fiveHour, .sevenDay])
        #expect(claude.map(\.usedPercentage) == [25, 60])
        #expect(claude.map(\.resetCountdownSeconds) == [120, 360])

        let codex = AgentQuotaRow.rows(for: .codex, limits: limits, now: now)
        #expect(codex.map(\.period) == [.sevenDay])
        #expect(codex.map(\.usedPercentage) == [60])
        #expect(codex.map(\.resetCountdownSeconds) == [360])
    }

    @Test func antigravityShowsBothPeriodsWithoutValues() {
        let limits = AccountRateLimits(
            fiveHour: .init(usedPercentage: 25, resetsAt: now.addingTimeInterval(120)),
            sevenDay: .init(usedPercentage: 60, resetsAt: now.addingTimeInterval(360)),
            updatedAt: now
        )

        let rows = AgentQuotaRow.rows(for: .agy, limits: limits, now: now)
        #expect(rows.map(\.period) == [.fiveHour, .sevenDay])
        #expect(rows.allSatisfy { $0.usedPercentage == nil && $0.resetCountdownSeconds == nil && !$0.isWaitingForUpdate })
    }

    @Test func missingFieldsAreIndependentAndReportedZeroIsVisible() {
        let limits = AccountRateLimits(
            fiveHour: .init(usedPercentage: 0),
            sevenDay: .init(usedPercentage: nil, resetsAt: now.addingTimeInterval(0.25)),
            updatedAt: now
        )

        let rows = AgentQuotaRow.rows(for: .claude, limits: limits, now: now)
        #expect(rows.map(\.usedPercentage) == [0, nil])
        #expect(rows.map(\.resetCountdownSeconds) == [nil, 1])
        #expect(rows.allSatisfy { !$0.isWaitingForUpdate })

        let noReport = AgentQuotaRow.rows(for: .claude, limits: nil, now: now)
        #expect(noReport.map(\.period) == [.fiveHour, .sevenDay])
        #expect(noReport.allSatisfy { $0.usedPercentage == nil && $0.resetCountdownSeconds == nil && !$0.isWaitingForUpdate })
    }

    @Test func invalidFieldsDoNotHideValidFieldsOrBecomeZero() {
        let limits = AccountRateLimits(
            fiveHour: .init(usedPercentage: -12, resetsAt: now.addingTimeInterval(60)),
            sevenDay: .init(usedPercentage: 35, resetsAt: Date(timeIntervalSince1970: .infinity)),
            updatedAt: now
        )

        let rows = AgentQuotaRow.rows(for: .claude, limits: limits, now: now)
        #expect(rows.map(\.usedPercentage) == [nil, 35])
        #expect(rows.map(\.resetCountdownSeconds) == [60, nil])
        #expect(rows.allSatisfy { !$0.isWaitingForUpdate })
    }

    @Test func dueWindowWaitsForAValidNewReportWhileOtherWindowContinues() {
        let later = now.addingTimeInterval(100)
        var limits = AccountRateLimits(
            fiveHour: .init(usedPercentage: 25, resetsAt: now),
            sevenDay: .init(usedPercentage: 60, resetsAt: later),
            updatedAt: now.addingTimeInterval(-20)
        )

        let rows = AgentQuotaRow.rows(for: .claude, limits: limits, now: now)
        #expect(rows.map(\.isWaitingForUpdate) == [true, false])
        #expect(rows.map(\.usedPercentage) == [nil, 60])
        #expect(rows.map(\.resetCountdownSeconds) == [nil, 100])
        #expect(limits.fiveHour?.usedPercentage == 25)

        limits.fiveHour = .init(usedPercentage: 0, resetsAt: now.addingTimeInterval(18_000))
        let updated = AgentQuotaRow.rows(for: .claude, limits: limits, now: now)
        #expect(updated.map(\.isWaitingForUpdate) == [false, false])
        #expect(updated.map(\.usedPercentage) == [0, 60])
        #expect(updated.map(\.resetCountdownSeconds) == [18_000, 100])
    }
}
