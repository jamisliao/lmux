import Foundation
import XCTest
@testable import LmuxHooks

final class StatusLinePayloadTests: XCTestCase {
    func testDecodeFullStatusLinePayload() throws {
        let json = """
        {
          "session_id": "sess-123",
          "session_name": "Fix checkout",
          "effort": { "level": "high" },
          "transcript_path": "/tmp/sess-123.jsonl",
          "cwd": "/tmp/work",
          "workspace": {
            "current_dir": "/tmp/work",
            "project_dir": "/tmp/work",
            "added_dirs": ["/tmp/extra1", "/tmp/extra2"],
            "git_worktree": "wt-main"
          },
          "model": {
            "id": "claude-opus-5-5",
            "display_name": "Opus 5.5"
          },
          "context_window": {
            "context_window_size": 200000,
            "total_input_tokens": 50000,
            "total_output_tokens": 12000,
            "current_usage": {
              "input_tokens": 1000,
              "output_tokens": 300,
              "cache_creation_input_tokens": 2000,
              "cache_read_input_tokens": 55000
            },
            "used_percentage": 29.0,
            "remaining_percentage": 71.0
          },
          "cost": {
            "total_cost_usd": 1.2345,
            "total_duration_ms": 511920000,
            "total_api_duration_ms": 42000,
            "total_lines_added": 156,
            "total_lines_removed": 23
          },
          "rate_limits": {
            "five_hour": { "used_percentage": 47.0, "resets_at": 1795511000 },
            "seven_day": { "used_percentage": 24.0, "resets_at": 1795770000 }
          },
          "prompt_cache": {
            "warm": true,
            "caching_observed": true,
            "ttl": "5m",
            "expires_at": 1795509100,
            "hit_ratio": 0.92
          },
          "worktree": {
            "name": "wt-main",
            "path": "/tmp/work/.worktrees/wt-main",
            "branch": "cs-header"
          }
        }
        """
        let payload = try JSONDecoder().decode(StatusLinePayload.self, from: Data(json.utf8))
        XCTAssertEqual(payload.sessionID, "sess-123")
        XCTAssertEqual(payload.sessionName, "Fix checkout")
        XCTAssertEqual(payload.effort?.level, "high")
        XCTAssertEqual(payload.model?.displayName, "Opus 5.5")
        XCTAssertEqual(payload.contextWindow?.contextWindowSize, 200_000)
        XCTAssertEqual(payload.contextWindow?.usedPercentage, 29.0)
        XCTAssertEqual(payload.contextWindow?.currentUsage?.cacheReadInputTokens, 55_000)
        XCTAssertEqual(payload.cost?.totalCostUSD, 1.2345)
        XCTAssertEqual(payload.cost?.totalLinesAdded, 156)
        XCTAssertEqual(payload.rateLimits?.fiveHour?.usedPercentage, 47.0)
        XCTAssertEqual(payload.rateLimits?.fiveHour?.resetsAt, 1_795_511_000)
        XCTAssertEqual(payload.rateLimits?.sevenDay?.resetsAt, 1_795_770_000)
        XCTAssertEqual(payload.workspace?.addedDirs, ["/tmp/extra1", "/tmp/extra2"])
        XCTAssertEqual(payload.worktree?.branch, "cs-header")
        XCTAssertEqual(payload.promptCache?.cachingObserved, true)
        XCTAssertEqual(payload.promptCache?.hitRatio, 0.92)
    }

    func testDecodePartialAndNullFields() throws {
        let json = """
        {
          "session_id": "s1",
          "context_window": {
            "used_percentage": null,
            "remaining_percentage": null,
            "current_usage": null
          },
          "rate_limits": {
            "five_hour": null,
            "seven_day": { "used_percentage": 0, "resets_at": null }
          },
          "cost": null,
          "worktree": null
        }
        """
        let payload = try JSONDecoder().decode(StatusLinePayload.self, from: Data(json.utf8))
        XCTAssertEqual(payload.sessionID, "s1")
        XCTAssertNil(payload.sessionName)
        XCTAssertNil(payload.effort)
        XCTAssertNil(payload.contextWindow?.usedPercentage)
        XCTAssertNil(payload.rateLimits?.fiveHour)
        XCTAssertEqual(payload.rateLimits?.sevenDay?.usedPercentage, 0)
        XCTAssertNil(payload.cost)
    }

    func testStatusLineEnvelopeRejectsKeyInjectionAndOmitsPenv() throws {
        let origin = HookClient.Origin(
            pid: 100,
            pgid: 100,
            ancestorGroups: [99],
            environment: ["CLAUDE_CONFIG_DIR": "/tmp/secret-env"]
        )
        let injected = Array(#"{},"pane":"victim","token":"hijack","statusline":{}"#.utf8)
        XCTAssertNil(HookClient.statusLineEnvelope(pane: "p1", payload: injected, sentNanos: 1, origin: origin, token: "t1"))

        let arrayPayload = Array("[1,2,3]".utf8)
        XCTAssertNil(HookClient.statusLineEnvelope(pane: "p1", payload: arrayPayload, sentNanos: 1, origin: origin, token: "t1"))

        let valid = Array(#"{"session_id":"s1","model":{"display_name":"Opus 5.5"}}"#.utf8)
        let bytes = try XCTUnwrap(HookClient.statusLineEnvelope(pane: "p1", payload: valid, sentNanos: 42, origin: origin, token: "tok-1"))
        XCTAssertEqual(bytes.last, 0x0A)
        let text = String(decoding: bytes, as: UTF8.self)
        XCTAssertFalse(text.contains("penv"))
        XCTAssertFalse(text.contains("secret-env"))

        let parsed = try StatusLineMessage.parse(line: Data(bytes))
        XCTAssertEqual(parsed.paneID, "p1")
        XCTAssertEqual(parsed.token, "tok-1")
        XCTAssertEqual(parsed.sentAtNanos, 42)
        XCTAssertEqual(parsed.origin?.pid, 100)
        XCTAssertEqual(parsed.origin?.pgid, 100)
        XCTAssertEqual(parsed.origin?.ancestorGroups, [99])
        XCTAssertEqual(parsed.origin?.environment, [:])
        XCTAssertEqual(parsed.payload.model?.displayName, "Opus 5.5")
    }

    func testStatusLineEnvelopeLimitsContainerDepth() {
        func payload(arrayDepth: Int) -> [UInt8] {
            let arrays = String(repeating: "[", count: arrayDepth) + #"{"label":"[text]"}"#
                + String(repeating: "]", count: arrayDepth)
            return Array((#"{"details":"# + arrays + "}").utf8)
        }

        // The root object and the nested object count as one container each.
        XCTAssertNotNil(HookClient.statusLineEnvelope(pane: "p1", payload: payload(arrayDepth: 30), sentNanos: 1))
        XCTAssertNil(HookClient.statusLineEnvelope(pane: "p1", payload: payload(arrayDepth: 31), sentNanos: 1))
    }

    func testHookSocketServerRoutesEventsAndStatusLinesAndEnforcesSizeCap() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-sl-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sockPath = dir.appendingPathComponent("test.sock").path

        let eventsExpectation = expectation(description: "received hook event")
        let statusExpectation = expectation(description: "received statusline")
        let errorExpectation = expectation(description: "received size error")

        final class Collector: @unchecked Sendable {
            let lock = NSLock()
            var events: [HookEvent] = []
            var statuses: [StatusLineMessage] = []
            var errors: [String] = []
        }
        let collector = Collector()

        let server = HookSocketServer(
            path: sockPath,
            onEvent: { e in
                collector.lock.withLock { collector.events.append(e) }
                eventsExpectation.fulfill()
            },
            onStatusLine: { msg in
                collector.lock.withLock { collector.statuses.append(msg) }
                statusExpectation.fulfill()
            },
            onError: { err in
                collector.lock.withLock { collector.errors.append(err) }
                errorExpectation.fulfill()
            }
        )
        try server.start()
        defer { server.stop() }

        let hookLine = try XCTUnwrap(HookClient.envelope(
            pane: "pane-1",
            payload: Array(#"{"hook_event_name":"PreToolUse","session_id":"s1","tool_name":"Bash"}"#.utf8),
            sentNanos: 10,
            token: "nonce-1"
        ))
        let statusLine = try XCTUnwrap(HookClient.statusLineEnvelope(
            pane: "pane-1",
            payload: Array(#"{"session_id":"s1","context_window":{"used_percentage":33.5}}"#.utf8),
            sentNanos: 20,
            token: "nonce-1"
        ))
        XCTAssertTrue(HookClient.send(hookLine, socketPath: sockPath))
        XCTAssertTrue(HookClient.send(statusLine, socketPath: sockPath))

        // Oversized (> 512 KB) statusline line with secret sentinel that must never leak into onError.
        let hugePad = String(repeating: "SECRET_SENTINEL_", count: 35_000)
        let hugeLine = Array(#"{"type":"statusline","pane":"pane-1","token":"nonce-1","statusline":{"cwd":""#.utf8)
            + Array(hugePad.utf8)
            + Array(#""}}"#.utf8)
            + [0x0A]
        XCTAssertTrue(HookClient.send(hugeLine, socketPath: sockPath))

        wait(for: [eventsExpectation, statusExpectation, errorExpectation], timeout: 2.0)

        collector.lock.withLock {
            XCTAssertEqual(collector.events.count, 1)
            XCTAssertEqual(collector.events.first?.toolName, "Bash")
            XCTAssertEqual(collector.statuses.count, 1)
            XCTAssertEqual(collector.statuses.first?.payload.contextWindow?.usedPercentage, 33.5)
            XCTAssertFalse(collector.errors.isEmpty)
            XCTAssertFalse(collector.errors.joined().contains("SECRET_SENTINEL"))
        }
    }
}
