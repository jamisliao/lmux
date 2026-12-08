import Foundation
import Testing
@testable import LmuxHooks

@Suite struct SubagentActivityTests {
    private func event(_ name: String, session: String = "parent", at seconds: UInt64? = nil,
                       id: String? = nil, running: [String]? = nil) throws -> HookEvent {
        var payload: [String: Any] = ["hook_event_name": name, "session_id": session]
        if let id {
            payload["agent_id"] = id
            payload["agent_type"] = "Explore"
        }
        if let running {
            payload["background_tasks"] = running.map { ["id": $0, "type": "subagent", "status": "running"] }
        }
        var event = try HookEvent(paneID: "pane", payload: payload)
        event.sentAtNanos = seconds.map { $0 * 1_000_000_000 }
        return event
    }

    // @feature: agent-hud.feature
    // @scenario: 依子 agent 顯示狀態、耗時和 token
    @Test func sameNameDoesNotMergeAndFinishedDurationFreezes() throws {
        var agent = PaneAgent()
        for hook in try [event("SessionStart", at: 1), event("SubagentStart", at: 2, id: "a"),
                         event("SubagentStart", at: 3, id: "b"), event("SubagentStop", at: 7, id: "a")] {
            agent.handle(hook, focused: false)
        }
        agent.recordSubagentUsage(sessionID: "parent", id: "a", inputTokens: 21, outputTokens: 13)
        agent.recordSubagentUsage(sessionID: "parent", id: "a", inputTokens: 21, outputTokens: 13)
        let now = Date(timeIntervalSince1970: 9)
        let completed = try #require(agent.subagentActivities.first { $0.id == "a" })
        let running = try #require(agent.subagentActivities.first { $0.id == "b" })
        #expect(agent.runningSubagentCountForHUD == 1)
        #expect(completed.name == running.name)
        #expect(completed.elapsed(at: now) == 5)
        #expect(completed.elapsed(at: now.addingTimeInterval(10)) == 5)
        #expect(completed.inputTokens == 21 && completed.outputTokens == 13)
        #expect(running.elapsed(at: now) == 6)
        #expect(running.elapsed(at: now.addingTimeInterval(10)) == 16)
    }

    // @feature: agent-hud.feature
    // @scenario: 子 agent 的用量只有主回合的總量
    @Test func absentChildUsageRemainsUnknown() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "a"), focused: false)
        agent.handle(try event("SubagentStop", at: 3, id: "a"), focused: false)
        agent.recordSubagentUsage(sessionID: "other", id: "a", inputTokens: 400, outputTokens: 900)
        let completed = try #require(agent.subagentActivities.first)
        #expect(completed.inputTokens == nil && completed.outputTokens == nil)
        #expect(completed.elapsed(at: Date(timeIntervalSince1970: 10)) == 1)
    }

    @Test func delayedMatchingSessionStartKeepsLiveChildUntilItsStop() throws {
        var agent = PaneAgent()
        let childStart = try event("SubagentStart", at: 3, id: "child")
        var startup = try event("SessionStart", at: 1)
        startup.source = "startup"
        agent.handle(childStart, focused: false)
        agent.handle(startup, focused: false)
        #expect(agent.runningSubagentCountForHUD == 1)

        agent.handle(childStart, focused: false)
        let running = try #require(agent.subagentActivities.first)
        #expect(agent.subagentActivities.count == 1)
        #expect(running.isRunning && running.elapsed(at: Date(timeIntervalSince1970: 5)) == 2)

        agent.handle(try event("SubagentStop", at: 7, id: "child"), focused: false)
        let stopped = try #require(agent.subagentActivities.first)
        #expect(!stopped.isRunning && stopped.elapsed(at: Date(timeIntervalSince1970: 10)) == 4)
    }

    @Test func matchingSessionStartFinalizesOlderChildrenAndInterruptFinalizesNewerChildren() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "old"), focused: false)
        agent.handle(try event("SubagentStart", at: 4, id: "new"), focused: false)
        var resume = try event("SessionStart", at: 3)
        resume.source = "resume"
        agent.handle(resume, focused: false)
        #expect(agent.subagentActivities.filter(\.isRunning).map(\.id) == ["new"])
        #expect(agent.subagentActivities.first { $0.id == "old" }?.isRunning == false)

        agent.handle(try event("Interrupt", at: 5), focused: false)
        #expect(agent.subagentActivities.count == 2)
        #expect(agent.runningSubagentCountForHUD == 0)
    }

    @Test func stopBeforeStartAndStaleBackgroundListDoNotResurrectChild() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStop", at: 7, id: "a"), focused: false)
        agent.handle(try event("SubagentStart", at: 3, id: "a"), focused: false)
        agent.handle(try event("SubagentStop", at: 7, id: "a"), focused: false)
        agent.handle(try event("Stop", at: 5, running: ["a", "b"]), focused: false)
        let completed = try #require(agent.subagentActivities.first { $0.id == "a" })
        let running = try #require(agent.subagentActivities.first { $0.id == "b" })
        #expect(agent.runningSubagentCountForHUD == 1)
        #expect(!completed.isRunning && completed.elapsed(at: Date(timeIntervalSince1970: 10)) == 4)
        #expect(running.isRunning && running.startedAt == nil)

        agent.handle(try event("Stop", at: 8, running: []), focused: false)
        let corrected = try #require(agent.subagentActivities.first { $0.id == "b" })
        #expect(!corrected.isRunning && corrected.endedAt == nil)
        agent.handle(try event("Stop", at: 6, running: ["b"]), focused: false)
        #expect(agent.runningSubagentCountForHUD == 0)
    }

    @Test func completedRowsAreBoundedAndOldSessionUsageIsIgnored() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "still-running"), focused: false)
        for i in 0..<64 {
            let id = "finished-\(i)"
            agent.handle(try event("SubagentStop", at: UInt64(i) + 3, id: id), focused: false)
            agent.recordSubagentUsage(sessionID: "parent", id: id, inputTokens: 1, outputTokens: nil)
        }
        #expect(agent.subagentActivities.count < 65)
        #expect(agent.subagentActivities.contains { $0.id == "still-running" && $0.isRunning })
        #expect(agent.subagentActivities.contains { $0.id == "finished-63" })
        #expect(!agent.subagentActivities.contains { $0.id == "finished-0" })
        agent.handle(try event("SessionStart", session: "new", at: 70), focused: false)
        agent.handle(try event("SubagentStart", session: "new", at: 71, id: "finished-63"), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "finished-63", inputTokens: 21, outputTokens: 13)
        agent.handle(try event("SubagentStop", at: 66, id: "finished-63"), focused: false)
        let current = try #require(agent.subagentActivities.first)
        #expect(agent.subagentActivities.count == 1)
        #expect(current.sessionID == "new" && current.isRunning && current.inputTokens == nil)
    }

    @Test func delayedBackgroundListCannotReviveAnEvictedCompletion() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        let active = (0..<64).map { "active-\($0)" }
        for (index, id) in active.enumerated() {
            agent.handle(try event("SubagentStart", at: UInt64(index) + 2, id: id), focused: false)
        }
        for index in 0..<64 {
            let id = "finished-\(index)"
            agent.handle(try event("SubagentStop", at: UInt64(index) + 80, id: id), focused: false)
            agent.recordSubagentUsage(sessionID: "parent", id: id, inputTokens: 1, outputTokens: nil)
        }
        #expect(agent.runningSubagentCountForHUD == PaneAgent.subagentCap)
        #expect(agent.subagentActivities.count == PaneAgent.subagentCap + 16)
        #expect(!agent.subagentActivities.contains { $0.id == "finished-0" })

        agent.handle(try event("Stop", at: 79, running: ["finished-0"]), focused: false)
        #expect(agent.runningSubagentCountForHUD == PaneAgent.subagentCap)
        #expect(!agent.subagentActivities.contains { $0.id == "finished-0" })

        agent.handle(try event("Stop", at: 150, running: ["new-child"]), focused: false)
        #expect(agent.subagentActivities.filter(\.isRunning).map(\.id) == ["new-child"])
        #expect(agent.subagentActivities.count == 17)
    }

    @Test func explicitStopCorrectsCompletionOrderBeforeEviction() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "a"), focused: false)
        agent.handle(try event("SubagentStop", at: 20, id: "b"), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "b", inputTokens: 1, outputTokens: nil)
        agent.handle(try event("Stop", at: 100, running: []), focused: false)
        #expect(agent.subagentActivities.map(\.id) == ["a", "b"])

        agent.handle(try event("SubagentStop", at: 10, id: "a"), focused: false)
        #expect(agent.subagentActivities.map(\.id) == ["b", "a"])
        #expect(agent.subagentActivities.last?.endedAt == Date(timeIntervalSince1970: 10))

        for index in 0..<15 {
            let id = "finished-\(index)"
            agent.handle(try event("SubagentStop", at: UInt64(index) + 101, id: id), focused: false)
            agent.recordSubagentUsage(sessionID: "parent", id: id, inputTokens: 1, outputTokens: nil)
        }
        let retained = agent.subagentActivities.map(\.id)
        #expect(retained.count == 16)
        #expect(retained.last == "b")
        #expect(!retained.contains("a"))

        agent.handle(try event("SubagentStart", at: 2, id: "a"), focused: false)
        agent.handle(try event("SubagentStop", at: 10, id: "a"), focused: false)
        agent.handle(try event("Stop", at: 99, running: ["a"]), focused: false)
        #expect(agent.subagentActivities.map(\.id) == retained)

        agent.handle(try event("SubagentStop", at: 50, id: "delayed"), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "delayed", inputTokens: 1, outputTokens: nil)
        #expect(agent.subagentActivities.count == 16)
        #expect(agent.subagentActivities.last?.id == "delayed")
    }

    @Test func unpairedClaudeStopsDoNotCrowdOutConfirmedChildren() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "confirmed"), focused: false)
        agent.handle(try event("SubagentStop", at: 3, id: "confirmed"), focused: false)
        agent.handle(try event("SubagentStart", at: 4, id: "active"), focused: false)
        for i in 0..<64 {
            var hook = try event("SubagentStop", at: UInt64(i) + 5, id: "internal-\(i)")
            hook.agentType = i.isMultiple(of: 2) ? nil : "Parent agent"
            agent.handle(hook, focused: false)
        }
        #expect(agent.subagentActivities.map(\.id) == ["active", "confirmed"])
        #expect(agent.runningSubagentCountForHUD == 1)
        #expect(!agent.hasSubagentCompletion("internal-0"))
        #expect(agent.hasSubagentCompletion("internal-63"))

        agent.recordSubagentUsage(sessionID: "parent", id: "internal-63", inputTokens: 0, outputTokens: nil)
        #expect(agent.subagentActivities.map(\.id) == ["active", "internal-63", "confirmed"])
    }

    @Test func readsDistinctChildTranscriptFieldOnlyOnSubagentStop() throws {
        var payload = ["hook_event_name": "SubagentStop", "session_id": "parent", "agent_id": "child",
                       "transcript_path": "/tmp/parent.jsonl",
                       "agent_transcript_path": "/tmp/parent/subagents/agent-child.jsonl"]
        let stopped = try HookEvent(paneID: "pane", payload: payload)
        #expect(stopped.transcriptPath == "/tmp/parent.jsonl")
        #expect(stopped.subagentTranscriptPath == "/tmp/parent/subagents/agent-child.jsonl")
        payload["hook_event_name"] = "Stop"
        #expect(try HookEvent(paneID: "pane", payload: payload).subagentTranscriptPath == nil)
    }

    @Test func recoveredIdleAndNewTurnDoNotKeepUnfinishedRowsRunning() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("UserPromptSubmit", at: 2), focused: false)
        agent.handle(try event("SubagentStart", at: 3, id: "stale"), focused: false)
        var idle = try event("Notification", at: 4)
        idle.notificationType = "idle_prompt"
        agent.handle(idle, focused: false)
        agent.handle(try event("UserPromptSubmit", at: 5), focused: false)
        #expect(agent.runningSubagentCountForHUD == 0)
        #expect(agent.subagentActivities.first?.isRunning == false)
        #expect(agent.subagentActivities.first?.endedAt == nil)
    }

    @Test func runningSubagentRecordsLiveUsageWithoutFreezingDuration() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("SubagentStart", at: 2, id: "live"), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "live", inputTokens: 12, outputTokens: 34,
                                  observedStart: Date(timeIntervalSince1970: 1),
                                  observedEnd: Date(timeIntervalSince1970: 4))
        let mid = try #require(agent.subagentActivities.first { $0.id == "live" })
        #expect(mid.isRunning)
        #expect(mid.endedAt == nil)
        #expect(mid.startedAt == Date(timeIntervalSince1970: 2))
        #expect(!mid.timingFromTranscript)
        #expect(mid.inputTokens == 12 && mid.outputTokens == 34)
        #expect(mid.elapsed(at: Date(timeIntervalSince1970: 8)) == 6)

        agent.handle(try event("SubagentStop", at: 10, id: "live"), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "live", inputTokens: 20, outputTokens: 55)
        let done = try #require(agent.subagentActivities.first { $0.id == "live" })
        #expect(!done.isRunning)
        #expect(done.inputTokens == 20 && done.outputTokens == 55)
        #expect(done.elapsed(at: Date(timeIntervalSince1970: 30)) == 8)
    }

    @Test func runningSubagentFromBackgroundListAdoptsTranscriptMetadataUntilStartArrives() throws {
        var agent = PaneAgent()
        agent.handle(try event("SessionStart", at: 1), focused: false)
        agent.handle(try event("Stop", at: 5, running: ["bg"]), focused: false)
        agent.recordSubagentUsage(sessionID: "parent", id: "bg", inputTokens: 4, outputTokens: 9,
                                  observedStart: Date(timeIntervalSince1970: 3),
                                  observedEnd: Date(timeIntervalSince1970: 4), agentType: "general-purpose")
        let inferred = try #require(agent.subagentActivities.first { $0.id == "bg" })
        #expect(inferred.isRunning && inferred.name == "general-purpose")
        #expect(inferred.startedAt == Date(timeIntervalSince1970: 3) && inferred.endedAt == nil)
        #expect(inferred.timingFromTranscript)
        #expect(inferred.inputTokens == 4 && inferred.outputTokens == 9)

        agent.handle(try event("SubagentStart", at: 2, id: "bg"), focused: false)
        let exact = try #require(agent.subagentActivities.first { $0.id == "bg" })
        #expect(exact.isRunning && exact.startedAt == Date(timeIntervalSince1970: 2) && !exact.timingFromTranscript)
    }
}
