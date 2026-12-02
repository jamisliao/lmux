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
        env: [String: String]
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
            env: env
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

        let telemetry = expectation(description: "no status line without a pane ID")
        telemetry.isInverted = true
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in telemetry.fulfill() })
        try server.start()
        defer { server.stop() }

        let res = Self.runWithPipes(
            downstream: "cat",
            stdinData: Data(#"{"ok":true}"#.utf8),
            env: ["PATH": "/bin:/usr/bin", "LMUX_SOCKET": sock]
        )
        XCTAssertEqual(res.exitCode, 0)
        XCTAssertEqual(res.stdout, #"{"ok":true}"#)
        wait(for: [telemetry], timeout: 1)
    }

    func testOversizedPayloadOver256KBSkipsTelemetryWithoutTruncatingDownstream() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("s.sock").path

        let telemetry = expectation(description: "no status line for an oversized payload")
        telemetry.isInverted = true
        let server = HookSocketServer(path: sock, onEvent: { _ in }, onStatusLine: { _ in telemetry.fulfill() })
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
        wait(for: [telemetry], timeout: 1)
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

    func testExecutableForwardsTerminationSignalsAndExitsWithUpstreamStillOpen() throws {
        for sig in [SIGTERM, SIGINT] {
            try checkExecutableForwardsSignal(sig)
        }
    }

    func testExecutableCancelsBlockedDownstreamWriteOnSIGTERM() throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let groupFile = dir.appendingPathComponent("shell.pid")
        let readerFile = dir.appendingPathComponent("reader.pid")

        // The sleeper inherits the downstream reader and ignores TERM. The shell can exit
        // on TERM while the pipe stays full, so exiting requires canceling the write wait.
        let downstream = #"""
        trap '' TERM
        printf '%s\n' "$$" > "$LMUX_TEST_SHELL"
        exec 3<&0
        /bin/sleep 30 <&3 &
        reader=$!
        exec 3<&-
        trap 'exit 73' TERM
        printf '%s\n' "$reader" > "$LMUX_TEST_READER"
        wait
        """#
        let bridge = Process()
        bridge.executableURL = try hookBinary()
        bridge.arguments = ["statusline", "--", downstream]
        bridge.environment = ["LMUX_TEST_SHELL": groupFile.path, "LMUX_TEST_READER": readerFile.path]
        let stdin = Pipe()
        bridge.standardInput = stdin
        bridge.standardOutput = FileHandle.nullDevice
        bridge.standardError = FileHandle.nullDevice
        let writer = stdin.fileHandleForWriting
        defer { try? writer.close() }
        let writeFD = writer.fileDescriptor
        guard fcntl(writeFD, F_SETFL, O_NONBLOCK) != -1, fcntl(writeFD, F_SETNOSIGPIPE, 1) != -1 else {
            return XCTFail("could not configure the upstream pipe: \(errno)")
        }
        try bridge.run()
        defer {
            if let group = pid(from: groupFile), group != getpgrp(),
               getpgid(group) == group || pid(from: readerFile).map({ getpgid($0) }) == group {
                _ = kill(-group, SIGKILL)
            }
            if bridge.isRunning { _ = kill(bridge.processIdentifier, SIGKILL) }
            bridge.waitUntilExit()
        }

        guard waitUntil({ self.pid(from: readerFile) != nil }) else {
            return XCTFail("downstream did not start the reader or install its TERM trap")
        }
        let group = try XCTUnwrap(pid(from: groupFile))
        let reader = try XCTUnwrap(pid(from: readerFile))
        XCTAssertEqual(getpgid(group), group)
        XCTAssertEqual(getpgid(reader), group)

        let chunk = Data(repeating: 0x78, count: 64 * 1024)
        var upstream = pollfd(fd: writeFD, events: Int16(POLLOUT), revents: 0)
        var saturated = false
        let deadline = DispatchTime.now() + .seconds(2)
        while DispatchTime.now() < deadline {
            let written = chunk.withUnsafeBytes { write(writeFD, $0.baseAddress, $0.count) }
            if written > 0 || errno == EINTR { continue }
            guard written == -1, errno == EAGAIN else {
                return XCTFail("upstream write failed before saturation: \(errno)")
            }
            // Wait for the bridge to drain any upstream data it can still forward.
            let ready = poll(&upstream, 1, 100)
            if ready == 0 {
                saturated = true
                break
            }
            if ready < 0, errno == EINTR { continue }
            guard ready > 0, upstream.revents == Int16(POLLOUT) else {
                return XCTFail("upstream pipe closed or failed before saturation")
            }
        }
        guard saturated else { return XCTFail("upstream remained writable despite downstream backpressure") }

        XCTAssertEqual(kill(bridge.processIdentifier, SIGTERM), 0)
        guard waitUntil({ !bridge.isRunning }) else {
            return XCTFail("bridge stayed blocked writing to the downstream pipe after SIGTERM")
        }
        XCTAssertEqual(bridge.terminationReason, .exit)
        XCTAssertEqual(bridge.terminationStatus, 73)
        XCTAssertEqual(getpgid(reader), group, "downstream reader must remain open until the bridge exits")
    }

    func testSignalsWaitForDownstreamProcessGroupAndStopAfterReaping() {
        final class Deliveries: @unchecked Sendable {
            private let lock = NSLock()
            private var pairs: [(pid_t, Int32)] = []
            func record(_ pgid: pid_t, _ sig: Int32) { lock.withLock { pairs.append((pgid, sig)) } }
            var all: [(pid_t, Int32)] { lock.withLock { pairs } }
        }
        let deliveries = Deliveries()
        var cancellation: [Int32] = [-1, -1]
        guard pipe(&cancellation) == 0 else { return XCTFail("could not create cancellation pipe") }
        defer { close(cancellation[0]) }
        let forwarding = StatusLineBridge.SignalForwardingState(
            send: deliveries.record,
            cancellationWriter: cancellation[1]
        )
        defer { forwarding.finish() }
        var readable = pollfd(fd: cancellation[0], events: Int16(POLLIN), revents: 0)
        XCTAssertEqual(poll(&readable, 1, 0), 0)
        forwarding.receive(SIGINT)
        forwarding.receive(SIGTERM)
        XCTAssertTrue(deliveries.all.isEmpty)
        XCTAssertEqual(poll(&readable, 1, 0), 1)
        XCTAssertNotEqual(readable.revents & Int16(POLLHUP), 0)

        forwarding.publish(42)
        XCTAssertEqual(deliveries.all.map { $0.0 }, [42, 42])
        XCTAssertEqual(Set(deliveries.all.map { $0.1 }), [SIGTERM, SIGINT])
        forwarding.receive(SIGINT)
        XCTAssertEqual(deliveries.all.last?.0, 42)
        XCTAssertEqual(deliveries.all.last?.1, SIGINT)
        XCTAssertEqual(deliveries.all.count, 3)

        forwarding.finish()
        forwarding.receive(SIGTERM)
        XCTAssertEqual(deliveries.all.count, 3)
    }

    func testExecutableTeeForwardsAllBytesWithoutCancellation() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lmux-br-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let input = dir.appendingPathComponent("input")
        let output = dir.appendingPathComponent("output")
        let bytes = Data((0..<(300 * 1024)).map { UInt8(truncatingIfNeeded: $0) })
        try bytes.write(to: input)
        let stdin = try FileHandle(forReadingFrom: input)
        defer { try? stdin.close() }
        let bridge = Process()
        bridge.executableURL = try hookBinary()
        bridge.arguments = ["statusline", "--", #"cat > "$LMUX_TEST_COPY"; exit 19"#]
        bridge.environment = ["PATH": "/bin:/usr/bin", "LMUX_TEST_COPY": output.path]
        bridge.standardInput = stdin
        bridge.standardOutput = FileHandle.nullDevice
        bridge.standardError = FileHandle.nullDevice
        try bridge.run()
        defer {
            if bridge.isRunning { _ = kill(bridge.processIdentifier, SIGKILL) }
            bridge.waitUntilExit()
        }
        guard waitUntil({ !bridge.isRunning }) else {
            return XCTFail("bridge did not finish copying the input")
        }
        XCTAssertEqual(bridge.terminationStatus, 19)
        XCTAssertEqual(try Data(contentsOf: output), bytes)
    }

    private func checkExecutableForwardsSignal(_ sig: Int32) throws {
        let dir = URL(fileURLWithPath: "/tmp/lmux-br-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let groupFile = dir.appendingPathComponent("shell.pid")
        let workerFile = dir.appendingPathComponent("worker.pid")
        let shellSignalFile = dir.appendingPathComponent("shell.signal")
        let workerSignalFile = dir.appendingPathComponent("worker.signal")
        let workerScript = dir.appendingPathComponent("worker.sh")
        // Keep the worker in its shell after announcing readiness. Spawning sleep here could
        // race the signal and leave a newly spawned third process holding up the worker's trap.
        try #"""
        trap 'echo TERM > "$LMUX_TEST_WORKER_SIGNAL"; exit 81' TERM
        trap 'echo INT > "$LMUX_TEST_WORKER_SIGNAL"; exit 81' INT
        printf '%s\n' "$$" > "$LMUX_TEST_WORKER"
        while :; do :; done
        """#.write(to: workerScript, atomically: true, encoding: .utf8)

        // The bridge starts teeing stdin after installing its signal sources.
        // Both pid files indicate the corresponding shell has installed its traps.
        let downstream = #"""
        trap 'echo TERM > "$LMUX_TEST_SHELL_SIGNAL"; exit 73' TERM
        trap 'echo INT > "$LMUX_TEST_SHELL_SIGNAL"; exit 73' INT
        IFS= read -r ready && [ "$ready" = "bridge ready" ] || exit 98
        printf '%s\n' "$$" > "$LMUX_TEST_SHELL"
        /bin/sh "$LMUX_TEST_WORKER_SCRIPT"
        exit 99
        """#

        let bridge = Process()
        bridge.executableURL = try hookBinary()
        bridge.arguments = ["statusline", "--", downstream]
        bridge.environment = [
            "LMUX_TEST_SHELL": groupFile.path, "LMUX_TEST_WORKER": workerFile.path,
            "LMUX_TEST_SHELL_SIGNAL": shellSignalFile.path, "LMUX_TEST_WORKER_SIGNAL": workerSignalFile.path,
            "LMUX_TEST_WORKER_SCRIPT": workerScript.path,
        ]
        let stdin = Pipe()
        bridge.standardInput = stdin
        bridge.standardOutput = FileHandle.nullDevice
        bridge.standardError = FileHandle.nullDevice
        try bridge.run()
        defer {
            try? stdin.fileHandleForWriting.close()
            if let group = pid(from: groupFile), group != getpgrp() {
                let workerGroup = pid(from: workerFile).map { getpgid($0) }
                if getpgid(group) == group || workerGroup == group {
                    _ = kill(-group, SIGKILL)
                }
            }
            if bridge.isRunning {
                _ = kill(bridge.processIdentifier, SIGKILL)
            }
            bridge.waitUntilExit()
        }
        try stdin.fileHandleForWriting.write(contentsOf: Data("bridge ready\n".utf8))

        guard waitUntil({ self.pid(from: groupFile) != nil && self.pid(from: workerFile) != nil }) else {
            return XCTFail("downstream did not receive readiness input and install its signal traps")
        }
        let group = try XCTUnwrap(pid(from: groupFile))
        let worker = try XCTUnwrap(pid(from: workerFile))
        XCTAssertGreaterThan(group, 1)
        XCTAssertGreaterThan(worker, 1)
        XCTAssertNotEqual(group, getpgrp())
        XCTAssertNotEqual(group, getpgid(bridge.processIdentifier))
        XCTAssertEqual(getpgid(group), group)
        XCTAssertEqual(getpgid(worker), group)

        XCTAssertEqual(kill(bridge.processIdentifier, sig), 0)
        guard waitUntil({ !bridge.isRunning }) else {
            let shellReceived = FileManager.default.fileExists(atPath: shellSignalFile.path)
            let workerReceived = FileManager.default.fileExists(atPath: workerSignalFile.path)
            return XCTFail("bridge did not exit after signal \(sig) (shell trap: \(shellReceived), worker trap: \(workerReceived))")
        }
        XCTAssertEqual(bridge.terminationReason, .exit)
        XCTAssertEqual(bridge.terminationStatus, 73)
        let expectedSignal = sig == SIGTERM ? "TERM\n" : "INT\n"
        XCTAssertEqual(try String(contentsOf: shellSignalFile, encoding: .utf8), expectedSignal)
        XCTAssertEqual(try String(contentsOf: workerSignalFile, encoding: .utf8), expectedSignal)
        XCTAssertTrue(waitUntil { kill(group, 0) != 0 && kill(worker, 0) != 0 },
                      "downstream shell or descendant survived signal \(sig)")
    }

    private func pid(from file: URL) -> pid_t? {
        guard let text = try? String(contentsOf: file, encoding: .utf8), text.hasSuffix("\n"),
              let pid = pid_t(text.dropLast()), pid > 1 else { return nil }
        return pid
    }

    private func waitUntil(_ condition: () -> Bool) -> Bool {
        let deadline = DispatchTime.now() + .seconds(2)
        while !condition() {
            if DispatchTime.now() >= deadline { return false }
            Thread.sleep(forTimeInterval: 0.01)
        }
        return true
    }
}
