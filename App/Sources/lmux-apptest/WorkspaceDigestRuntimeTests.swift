import AppKit
import Foundation
import LmuxTerminal
import LmuxSessions
@testable import LmuxUI

@MainActor
func runWorkspaceDigestRuntimeChecks(_ report: Report) async {
    guard let runtime = GhosttyRuntime() else {
        report.check("initializes runtime for digest controller", false)
        return
    }
    let controller = LmuxController(runtime: runtime, headless: true)
    report.check("headless controller defaults to unavailable model", controller.digestAvailability == .unsupportedOS)
    let injected = LmuxController(runtime: runtime, headless: true, digestModel: UnavailableDigestModel())
    report.check("injected deterministic model is available to the digest runtime", injected.digestCoordinator != nil)
    report.check("no working directory yields no cached digest", injected.warmWorkspaceDigest(for: "") == nil)
    await runColdDigestStartupCheck(report)
}

private final class DelayedAvailabilityModel: LocalDigestModel, @unchecked Sendable {
    private let lock = NSLock()
    private var ready = false

    var availability: LocalDigestAvailability { lock.withLock { ready ? .available : .modelNotReady } }
    func makeAvailable() { lock.withLock { ready = true } }
    func summarizeChunk(turns: [DigestTurnInput]) async throws -> String { "整理了工作區進度。" }
    func summarizeOverview(chunks: [WorkspaceDigestChunk]) async throws -> String { "已完成工作區摘要。" }
}

@MainActor
private func runColdDigestStartupCheck(_ report: Report) async {
    guard let runtime = GhosttyRuntime() else {
        report.check("cold digest fixture initializes runtime", false)
        return
    }
    let fm = FileManager.default
    var isolated = paths
    isolated.stateDir = fm.temporaryDirectory.appendingPathComponent("cold-" + String(UUID().uuidString.prefix(8)))
    let cwd = isolated.stateDir.appendingPathComponent("project")
    let project = isolated.claudeProjects.appendingPathComponent(SessionIndex.projectDirectoryName(forCwd: cwd.path))
    let model = DelayedAvailabilityModel()
    let controller = LmuxController(runtime: runtime, paths: isolated, headless: true, digestModel: model)
    defer {
        controller.shutdown()
        try? fm.removeItem(at: project)
        try? fm.removeItem(at: isolated.stateDir)
    }
    do {
        try fm.createDirectory(at: cwd, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try fm.createDirectory(at: project, withIntermediateDirectories: true)
        let id = UUID().uuidString.lowercased()
        let turns = (1...4).map { FixtureTurn(prompt: "Cold prompt \($0)", reply: "Cold reply \($0)") }
        try fixtureJSONL(session: id, cwd: cwd.path, turns: turns)
            .write(to: project.appendingPathComponent(id + ".jsonl"), atomically: true, encoding: .utf8)
        controller.assumeAppActive = true
        controller.start(openingDirectories: [cwd.path])
        _ = await waitFor(3) { controller.history.available }
        report.check("unavailable model with no database keeps History unindexed",
                     controller.history.available && !controller.history.started
                         && !fm.fileExists(atPath: controller.history.databaseURL.path))
        model.makeAvailable()
        controller.workspaceDigestRuntime?.refreshAvailability()
        let generated = await waitFor(6) {
            controller.model.workspaceDigest?.overview == "已完成工作區摘要。"
        }
        report.check("newly available model indexes and publishes a digest without opening History",
                     generated && controller.history.started)
        if let pane = controller.model.selected?.focusedPane {
            let old = controller.model.workspaceDigest
            controller.paneDidChangeDirectory(pane, isolated.stateDir.path)
            report.check("cd clears the previous directory's visible digest immediately",
                         old != nil && controller.model.workspaceDigest?.cwd != old?.cwd)
            controller.paneDidChangeDirectory(pane, cwd.path)
            let restored = await waitFor(3) { controller.model.workspaceDigest?.overview == "已完成工作區摘要。" }
            report.check("returning to the source directory restores its own cached digest", restored)
        } else {
            report.check("cold digest fixture has a focused pane for cwd switches", false)
        }
    } catch {
        report.check("cold digest fixture completes", false, String(describing: error))
    }
    await controller.waitForWorkspaceDigestShutdown()
    await controller.history.drain()
}

private actor SuspendedWorkspaceDigestModel: LocalDigestModel {
    nonisolated let availability: LocalDigestAvailability = .available
    private(set) var chunkCalls = 0
    private var continuation: CheckedContinuation<String, Never>?

    func summarizeChunk(turns: [DigestTurnInput]) async throws -> String {
        chunkCalls += 1
        return await withCheckedContinuation { continuation = $0 }
    }

    func summarizeOverview(chunks: [WorkspaceDigestChunk]) async throws -> String { "A generated overview." }

    func release() {
        continuation?.resume(returning: "The background pass completed.")
        continuation = nil
    }
}

// @feature: ask-context-ai-digest.feature
// @scenario: 開啟待確認面板時零延遲顯示工作區脈絡總結與可展開時間軸
@MainActor
func runWorkspaceDigestCLIChecks(_ report: Report) async {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("ad-" + String(UUID().uuidString.prefix(8)))
    var isolatedPaths = paths
    isolatedPaths.stateDir = root
    let cwd = root.appendingPathComponent("workspace")
    let project = isolatedPaths.claudeProjects.appendingPathComponent(SessionIndex.projectDirectoryName(forCwd: cwd.path))
    let seedID = UUID().uuidString.lowercased()
    let pendingID = UUID().uuidString.lowercased()
    let now = Date()
    let model = SuspendedWorkspaceDigestModel()
    let cachedOverview = "預先整理的工作區總結。"
    guard let runtime = GhosttyRuntime(), let cli = isolatedPaths.binDir?.appendingPathComponent("lmux").path else {
        report.check("digest CLI fixture has runtime and bundled CLI", false)
        return
    }
    let controller = LmuxController(runtime: runtime, paths: isolatedPaths, headless: true, digestModel: model)
    defer {
        controller.shutdown()
        try? fm.removeItem(at: root)
        try? fm.removeItem(at: project)
    }
    do {
        try fm.createDirectory(at: cwd, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try fm.createDirectory(at: project, withIntermediateDirectories: true)
        let turns = (1...4).map { FixtureTurn(prompt: "Fixture prompt \($0)", reply: "Fixture reply \($0)") }
        for id in [seedID, pendingID] {
            let transcript = fixtureJSONL(session: id, cwd: cwd.path, turns: turns, start: now.addingTimeInterval(-120))
            try transcript.write(to: project.appendingPathComponent(id + ".jsonl"), atomically: true, encoding: .utf8)
        }
        let index = try SessionIndex(databaseURL: controller.history.databaseURL, projectsRoot: isolatedPaths.claudeProjects)
        try index.refresh()
        guard let batch = try index.pendingDigestBatches(limit: 100, now: now).first(where: { $0.sessionID == seedID }),
              try index.saveDigestChunk(batch: batch, summary: "已快取的對話小塊。", now: now) else {
            report.check("digest CLI fixture persists an initial chunk", false)
            return
        }
        let snapshot = try index.recentWorkspaceDigest(cwd: cwd.path, now: now)
        guard let input = snapshot.chunks.first,
              try index.saveWorkspaceOverview(cwd: cwd.path, overview: cachedOverview,
                                               sourceRevision: snapshot.sourceRevision,
                                               earliestInputEnd: input.endTimestamp, latestInputEnd: input.endTimestamp,
                                               now: now) else {
            report.check("digest CLI fixture persists the initial overview", false)
            return
        }
        controller.assumeAppActive = true
        controller.start(openingDirectories: [cwd.path])
        guard let pane = controller.model.selected?.focusedPane, let nonce = controller.token(for: pane) else {
            report.check("digest CLI fixture opens a source pane", false)
            return
        }
        let warm = await waitFor(5) { controller.model.workspaceDigest?.overview == cachedOverview }
        for _ in 0..<120 {
            if await model.chunkCalls > 0 { break }
            await sleepMs(25)
        }
        let callsBeforeOpening = await model.chunkCalls
        let specFile = root.appendingPathComponent("digest-ask.json")
        let spec: [String: Any] = ["title": "摘要驗收", "intro": "檢查工作區摘要。", "questions": [
            ["id": "confirm", "question": "繼續嗎？", "options": ["繼續", "取消"]]
        ]]
        try JSONSerialization.data(withJSONObject: spec).write(to: specFile)
        let cliTask = Task {
            await runProcess(cli, ["ask", "--lenient", "--spec", specFile.path, "--timeout", "5"],
                             env: ["LMUX_CONTROL_SOCKET": isolatedPaths.controlSocket, "LMUX_STATE_DIR": root.path,
                                   "LMUX_PANE_NONCE": nonce])
        }
        let opened = await waitFor(4) {
            controller.askStore.activeSession(for: pane.id)?.context?.workspaceOverview == cachedOverview
        }
        let context = controller.askStore.activeSession(for: pane.id)?.context
        let callsAfterOpening = await model.chunkCalls
        controller.root.layoutSubtreeIfNeeded()
        let showsAsk = controller.model.inspectorTab == .ask && controller.model.inspectorVisible
            && !controller.root.rightInspectorHost.isHidden
        controller.askStore.markAllLost()
        let cliResult = await cliTask.value
        report.check("terminal CLI opens native Ask with warm overview and timeline while model is suspended",
                     warm && opened && callsBeforeOpening == 1 && callsAfterOpening == 1
                         && showsAsk && context?.recentDigestChunks.map(\.summary) == ["已快取的對話小塊。"],
                     "warm=\(warm) opened=\(opened) calls=\(callsBeforeOpening)/\(callsAfterOpening) mounted=\(showsAsk) CLI=\(cliResult.status) \(cliResult.err)")
    } catch {
        report.check("digest CLI fixture completes", false, String(describing: error))
    }
    await controller.waitForWorkspaceDigestShutdown()
    await model.release()
    await controller.history.drain()
}
