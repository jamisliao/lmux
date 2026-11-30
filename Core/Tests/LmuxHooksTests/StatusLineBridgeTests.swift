// @feature: statusline-bridge.feature
// @scenario: 透過 StatusLine 中繼同時更新 lmux 與維持下游狀態列顯示
// @scenario: 在非 lmux 環境或 lmux 執行檔遺失時透明回退執行原命令
// @scenario: 未設定任何下游狀態列時獨立運作

import Darwin
import Foundation
import XCTest
@testable import LmuxHooks

final class StatusLineBridgeTests: XCTestCase {
    private static func runWithPipes(
        downstream: String?,
        stdinData: Data,
        env: [String: String],
        onSpawnedPGID: (@Sendable (pid_t) -> Void)? = nil
    ) -> (exitCode: Int32, stdout: String, stderr: String) {
        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()

        DispatchQueue.global().async {
            inPipe.fileHandleForWriting.write(stdinData)
            inPipe.fileHandleForWriting.closeFile()
        }

        let code = StatusLineBridge.run(
            downstream: downstream,
            stdinFD: inPipe.fileHandleForReading.fileDescriptor,
            stdoutFD: outPipe.fileHandleForWriting.fileDescriptor,
            stderrFD: errPipe.fileHandleForWriting.fileDescriptor,
            env: env,
            onSpawnedPGID: onSpawnedPGID
        )

        outPipe.fileHandleForWriting.closeFile()
        errPipe.fileHandleForWriting.closeFile()
        let stdout = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let stderr = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        return (code, stdout, stderr)
    }

    func testTeeDeliversTelemetryToSocketAndForwardsStdoutAndExitCode() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        let exp = expectation(description: "statusline arrived")
        final class Box: @unchecked Sendable { var msgs: [StatusLineMessage] = [] }
        let box = Box()
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { m in
            box.msgs.append(m)
            exp.fulfill()
        })
        try server.start()
        defer { server.stop() }

        let payload = #"{"session_id":"s1","model":{"display_name":"Opus 5.5"}}"#
        let res = Self.runWithPipes(
            downstream: "tr a-z A-Z; exit 7",
            stdinData: Data(payload.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "pane-1", "LMUX_PANE_NONCE": "n1", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 7)
        XCTAssertEqual(res.stdout, payload.uppercased())
        wait(for: [exp], timeout: 2.0)
        XCTAssertEqual(box.msgs.first?.payload.model?.displayName, "Opus 5.5")
        XCTAssertEqual(box.msgs.first?.token, "n1")
    }

    func testWithoutPaneIDSkipsSocketAndRunsDownstream() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        final class Counter: @unchecked Sendable { var count = 0 }
        let c = Counter()
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in c.count += 1 })
        try server.start()
        defer { server.stop() }

        let res = Self.runWithPipes(
            downstream: "cat",
            stdinData: Data(#"{"ok":true}"#.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(res.stdout, #"{"ok":true}"#)
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertEqual(c.count, 0)
    }

    func testOversizedPayloadOver256KBSkipsTelemetryWithoutTruncatingDownstream() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        final class Counter: @unchecked Sendable { var count = 0 }
        let c = Counter()
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in c.count += 1 })
        try server.start()
        defer { server.stop() }

        let big = String(repeating: "a", count: 300 * 1024)
        let payload = #"{"session_id":""# + big + #""}"#
        let res = Self.runWithPipes(
            downstream: "wc -c | tr -d ' \\n'",
            stdinData: Data(payload.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(Int(res.stdout), payload.utf8.count)
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertEqual(c.count, 0)
    }

    func testEarlyExitSigpipeDownstreamAndUnreachableSocketStillDeliver() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        let exp = expectation(description: "statusline sent despite downstream early close")
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in exp.fulfill() })
        try server.start()
        defer { server.stop() }

        let pad = String(repeating: "x", count: 90_000)
        let json = #"{"session_id":"sigpipe","cwd":""# + pad + #""}"#
        let res = Self.runWithPipes(
            downstream: "echo early-done",
            stdinData: Data(json.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(res.stdout, "early-done\n")
        wait(for: [exp], timeout: 2.0)

        let deadSock = "/tmp/nonexistent-lmux-\(UUID().uuidString).sock"
        let t0 = Date()
        let res2 = Self.runWithPipes(
            downstream: "cat",
            stdinData: Data(#"{"session_id":"dead"}"#.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1", "LMUX_SOCKET": deadSock]
        )
        XCTAssertLessThan(Date().timeIntervalSince(t0), 0.5)
        XCTAssertEqual(res2.exitCode, 0)
        XCTAssertEqual(res2.stdout, #"{"session_id":"dead"}"#)
    }

    func testNoDownstreamSendsTelemetryAndExitsZero() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        let exp = expectation(description: "telemetry without downstream")
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in exp.fulfill() })
        try server.start()
        defer { server.stop() }

        let res = Self.runWithPipes(
            downstream: nil,
            stdinData: Data(#"{"session_id":"solo"}"#.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_PANE_ID": "p1", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(res.stdout, "")
        wait(for: [exp], timeout: 2.0)
    }

    func testProcessGroupIsolationKillsGrandchildOnSignal() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let pidFile = dir.appendingPathComponent("grandchild.pid").path

        let spawnedExp = expectation(description: "spawned pgid")
        final class State: @unchecked Sendable { var pgid: pid_t = 0 }
        let st = State()

        let doneExp = expectation(description: "bridge exited")
        DispatchQueue.global().async {
            _ = Self.runWithPipes(
                downstream: "sleep 30 & echo $! > '\(pidFile)'; wait",
                stdinData: Data(),
                env: ["PATH": "/bin:/usr/bin"],
                onSpawnedPGID: { pgid in
                    st.pgid = pgid
                    spawnedExp.fulfill()
                }
            )
            doneExp.fulfill()
        }

        wait(for: [spawnedExp], timeout: 2.0)
        // Wait briefly for grandchild pid file to appear.
        var grandchildPid: pid_t = 0
        for _ in 0..<40 {
            if let text = try? String(contentsOfFile: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
               let p = pid_t(text), p > 1 {
                grandchildPid = p
                break
            }
            Thread.sleep(forTimeInterval: 0.02)
        }
        XCTAssertGreaterThan(grandchildPid, 1)
        XCTAssertNotEqual(st.pgid, getpgrp())

        StatusLineBridge.terminateProcessGroup(st.pgid, signal: SIGTERM)
        wait(for: [doneExp], timeout: 2.0)
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertNotEqual(kill(grandchildPid, 0), 0)
    }
}
