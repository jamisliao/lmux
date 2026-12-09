// @feature: ask-context-ai-digest.feature
// @scenario: 背景增量整理新對話回合並更新工作區脈絡總結
// @scenario: 本機模型不可用、逾時或輸出異常時背景整理安全跳過寫入
import Foundation
import LmuxSessions
@testable import LmuxUI

private actor CoordinatorFixture: WorkspaceDigestPersistence {
    let cwd = "/digest"
    var work: [PendingDigestBatch]
    var chunks: [WorkspaceDigestChunk] = []
    var overview: String?
    var revision: Int64 = 0
    private let holdWrite: Bool
    private var writeGate: CheckedContinuation<Void, Never>?
    private var writeReleased = false

    init(now: Date, count: Int = 1, holdWrite: Bool = false) {
        self.holdWrite = holdWrite
        work = (0..<count).map { index in
            PendingDigestBatch(sessionID: "session-\(index)", cwd: "/digest", startTurn: 1, endTurn: 4,
                               startTimestamp: now, endTimestamp: now, turns: [
                                DigestTurnInput(turn: 1, prompt: "prompt-\(index)", reply: "reply", timestamp: now)
                               ])
        }
    }

    func pendingDigestBatches(limit: Int, excluding: Set<DigestBatchKey>, now: Date) -> [PendingDigestBatch] {
        Array(work.filter { !excluding.contains($0.key) }.prefix(limit))
    }

    func pendingWorkspaceOverviews(limit: Int, excluding: Set<DigestOverviewKey>, now: Date) -> [WorkspaceDigestSnapshot] {
        let snap = recentWorkspaceDigest(cwd: cwd, windowSeconds: 10_800, now: now)
        return overview == nil && !chunks.isEmpty && !excluding.contains(snap.overviewWorkKey) ? [snap] : []
    }

    func recentWorkspaceDigest(cwd: String, windowSeconds: TimeInterval, now: Date) -> WorkspaceDigestSnapshot {
        WorkspaceDigestSnapshot(cwd: cwd, overview: overview, chunks: chunks, sourceRevision: revision)
    }

    func saveDigestChunk(batch: PendingDigestBatch, summary: String, now: Date) async -> Bool {
        if holdWrite && !writeReleased { await withCheckedContinuation { writeGate = $0 } }
        guard let position = work.firstIndex(of: batch) else { return false }
        work.remove(at: position)
        revision += 1
        chunks.append(WorkspaceDigestChunk(id: revision, sessionID: batch.sessionID, cwd: cwd,
                                           startTurn: 1, endTurn: 4, startTimestamp: batch.startTimestamp,
                                           endTimestamp: batch.endTimestamp, summary: summary, createdAt: now))
        return true
    }

    func saveWorkspaceOverview(cwd: String, overview: String, sourceRevision: Int64,
                               earliestInputEnd: Date, latestInputEnd: Date, now: Date) -> Bool {
        guard sourceRevision == revision else { return false }
        self.overview = overview
        return true
    }

    func removeSource() {
        work.removeAll()
        chunks.removeAll()
        overview = nil
        revision += 1
    }

    func hasAdmittedWrite() -> Bool { writeGate != nil }

    func releaseWrite() {
        writeReleased = true
        writeGate?.resume()
        writeGate = nil
    }
}

private actor CoordinatorModel: LocalDigestModel {
    nonisolated let availability: LocalDigestAvailability = .available
    private(set) var chunkCalls = 0
    private(set) var overviewCalls = 0
    private let badChunks: Int
    private let holdChunk: Bool
    private let holdOverview: Bool
    private var continuation: CheckedContinuation<Void, Never>?

    init(badChunks: Int = 0, holdChunk: Bool = false, holdOverview: Bool = false) {
        self.badChunks = badChunks
        self.holdChunk = holdChunk
        self.holdOverview = holdOverview
    }

    func summarizeChunk(turns: [DigestTurnInput]) async throws -> String {
        chunkCalls += 1
        if holdChunk { await withCheckedContinuation { continuation = $0 } }
        return chunkCalls <= badChunks ? "{}" : "Updated the index."
    }

    func summarizeOverview(chunks: [WorkspaceDigestChunk]) async throws -> String {
        overviewCalls += 1
        if holdOverview { await withCheckedContinuation { continuation = $0 } }
        return "Completed work on the index."
    }

    func isWaiting() -> Bool { continuation != nil }

    func release() {
        continuation?.resume()
        continuation = nil
    }
}

private func waitForModel(_ model: CoordinatorModel) async -> Bool {
    for _ in 0..<120 {
        if await model.isWaiting() { return true }
        try? await Task.sleep(for: .milliseconds(25))
    }
    return false
}

@MainActor
private final class CoordinatorForeground {
    var active = false
}

@MainActor
func runWorkspaceDigestCoordinatorChecks(_ report: Report) async {
    let now = Date()
    let fixture = CoordinatorFixture(now: now, count: 5)
    let model = CoordinatorModel(badChunks: 4)
    let foreground = CoordinatorForeground()
    var notifications: [String] = []
    let scheduler = WorkspaceDigestCoordinator(storage: fixture, model: model, isAppActive: { foreground.active }) {
        notifications.append($0)
    }
    let inactive = await scheduler.runOnePass(now: now)
    let initialCalls = await model.chunkCalls
    report.check("digest work skips inactive app", !inactive && initialCalls == 0)
    foreground.active = true
    for _ in 0..<4 {
        let result = await scheduler.runOnePass(now: now)
        report.check("malformed digest leaves the batch unwritten", !result)
    }
    let next = await scheduler.runOnePass(now: now)
    let result = await fixture.recentWorkspaceDigest(cwd: "/digest", windowSeconds: 10_800, now: now)
    report.check("cooldown does not starve the next usable batch", next && result.chunks.count == 1
                 && result.overview != nil && notifications == ["/digest"])

    let recovery = CoordinatorFixture(now: now)
    let initial = await recovery.pendingDigestBatches(limit: 1, excluding: [], now: now)
    guard let batch = initial.first else { report.check("seed overview recovery", false); return }
    _ = await recovery.saveDigestChunk(batch: batch, summary: "Indexed summary.", now: now)
    let recoveryModel = CoordinatorModel()
    let restarted = WorkspaceDigestCoordinator(storage: recovery, model: recoveryModel) { _ in }
    let rebuilt = await restarted.runOnePass(now: now)
    let repeatPass = await restarted.runOnePass(now: now)
    let chunkCalls = await recoveryModel.chunkCalls
    let overviewCalls = await recoveryModel.overviewCalls
    report.check("restart builds an overview with no pending turns and does not repeat it",
                 rebuilt && !repeatPass && chunkCalls == 0 && overviewCalls == 1)

    let pausedStorage = CoordinatorFixture(now: now)
    let paused = CoordinatorModel(holdChunk: true)
    let singleFlight = WorkspaceDigestCoordinator(storage: pausedStorage, model: paused) { _ in }
    let inFlight = Task { await singleFlight.runOnePass(now: now) }
    let started = await waitForModel(paused)
    let overlap = await singleFlight.runOnePass(now: now)
    let visible = await pausedStorage.recentWorkspaceDigest(cwd: "/digest", windowSeconds: 10_800, now: now)
    report.check("concurrent digest pass skips and History remains readable",
                 started && !overlap && visible.chunks.isEmpty)
    await pausedStorage.removeSource()
    await paused.release()
    let saved = await inFlight.value
    report.check("a removed source cannot return from chunk inference", !saved)

    let overviewStorage = CoordinatorFixture(now: now)
    let overviewModel = CoordinatorModel(holdOverview: true)
    let overviewRun = WorkspaceDigestCoordinator(storage: overviewStorage, model: overviewModel) { _ in }
    let overviewTask = Task { await overviewRun.runOnePass(now: now) }
    let overviewStarted = await waitForModel(overviewModel)
    await overviewStorage.removeSource()
    await overviewModel.release()
    _ = await overviewTask.value
    let clean = await overviewStorage.recentWorkspaceDigest(cwd: "/digest", windowSeconds: 10_800, now: now)
    report.check("a removed source cannot return from overview inference",
                 overviewStarted && clean.chunks.isEmpty && clean.overview == nil)

    let delayedWrite = CoordinatorFixture(now: now, holdWrite: true)
    let writeModel = CoordinatorModel()
    let stopPublication = CoordinatorForeground()
    let stoppable = WorkspaceDigestCoordinator(storage: delayedWrite, model: writeModel) { _ in
        stopPublication.active = true
    }
    let admitted = Task { await stoppable.runOnePass(now: now) }
    for _ in 0..<120 {
        if await delayedWrite.hasAdmittedWrite() { break }
        await sleepMs(25)
    }
    let writeWasAdmitted = await delayedWrite.hasAdmittedWrite()
    let completion = CoordinatorForeground()
    let stop = Task {
        await stoppable.stop()
        completion.active = true
    }
    await sleepMs(30)
    let waitedForWrite = !completion.active
    await delayedWrite.releaseWrite()
    await stop.value
    _ = await admitted.value
    let laterPass = await stoppable.runOnePass(now: now)
    let finalChunks = await delayedWrite.chunks
    report.check("stop waits for admitted writes and discards later work and publications",
                 writeWasAdmitted && waitedForWrite && completion.active && !stopPublication.active
                    && !laterPass && finalChunks.count == 1)
}
