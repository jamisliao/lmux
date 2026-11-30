import Foundation
import Testing
@testable import LmuxHooks

final class Inbox: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [(HookEvent, UInt64)] = []
    private(set) var errors: [String] = []
    private let sem = DispatchSemaphore(value: 0)

    func add(_ e: HookEvent) {
        let now = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        lock.withLock { events.append((e, now)) }
        sem.signal()
    }
    func addError(_ s: String) { lock.withLock { errors.append(s) }; sem.signal() }
    func wait(count: Int, timeout: TimeInterval = 5) -> Bool {
        let deadline = DispatchTime.now() + timeout
        while lock.withLock({ events.count + errors.count }) < count {
            if sem.wait(timeout: deadline) == .timedOut {
                return lock.withLock { events.count + errors.count >= count }
            }
        }
        return true
    }
    var received: [(HookEvent, UInt64)] { lock.withLock { events } }
    var errorList: [String] { lock.withLock { errors } }
}

/// `.build/<triple>/debug/lmux-hook`, next to the test bundle.
func hookBinary() throws -> URL {
    for b in Bundle.allBundles where b.bundlePath.hasSuffix(".xctest") {
        let u = b.bundleURL.deletingLastPathComponent().appendingPathComponent("lmux-hook")
        if FileManager.default.isExecutableFile(atPath: u.path) { return u }
    }
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let u = root.appendingPathComponent(".build/debug/lmux-hook")
    guard FileManager.default.isExecutableFile(atPath: u.path) else {
        throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: u.path])
    }
    return u
}

func tempSocketPath() -> String {
    // sun_path is 104 bytes; keep it short.
    "/tmp/lmux-test-\(getpid())-\(UInt32.random(in: 0...UInt32.max)).sock"
}

/// Runs lmux-hook like Claude Code does; returns (exit status, stdout bytes, wall ms, spawn time).
@discardableResult
func runHook(_ bin: URL, stdin: String, env: [String: String], arguments: [String] = [],
             trace: ((HookLaunchTrace) -> Void)? = nil) throws -> (Int32, Data, Double, UInt64) {
    let p = Process()
    p.executableURL = bin
    p.arguments = arguments
    p.environment = env
    let inPipe = Pipe(), outPipe = Pipe()
    p.standardInput = inPipe
    p.standardOutput = outPipe
    p.standardError = FileHandle.nullDevice
    let started = trace.map { _ in clock_gettime_nsec_np(CLOCK_REALTIME) }
    let t0 = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
    try p.run()
    let spawned = trace.map { _ in clock_gettime_nsec_np(CLOCK_REALTIME) }
    // A hook that exits before reading all of stdin (no socket, say) must not take the test
    // process down: EPIPE instead of SIGPIPE, and the throwing write instead of an ObjC exception.
    signal(SIGPIPE, SIG_IGN)
    try? inPipe.fileHandleForWriting.write(contentsOf: Data(stdin.utf8))
    try? inPipe.fileHandleForWriting.close()
    let inputClosed = trace.map { _ in clock_gettime_nsec_np(CLOCK_REALTIME) }
    p.waitUntilExit()
    let t1 = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
    let out = outPipe.fileHandleForReading.readDataToEndOfFile()
    if let trace, let started, let spawned, let inputClosed {
        trace(HookLaunchTrace(started: started, spawned: spawned, inputClosed: inputClosed))
    }
    return (p.terminationStatus, out, Double(t1 - t0) / 1e6, t0)
}

struct HookLaunchTrace {
    let started: UInt64
    let spawned: UInt64
    let inputClosed: UInt64

    func describe(_ event: HookEvent) -> String {
        guard let entry = event.sentAtNanos, let received = event.receivedAtNanos,
              started <= entry, entry <= received, started <= spawned, spawned <= inputClosed else {
            return "wall-clock timing unavailable"
        }
        func ms(_ nanos: UInt64) -> Double { Double(nanos) / 1e6 }
        return String(format: "spawn call %.2fms, stdin closed at %.2fms, hook entry at %.2fms, entry to delivery %.2fms",
                      ms(spawned - started), ms(inputClosed - started), ms(entry - started), ms(received - entry))
    }
}

func percentile(_ xs: [Double], _ p: Double) -> Double {
    let s = xs.sorted()
    return s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))]
}

@Suite(.serialized) struct SocketEndToEndTests {
    @Test func scopedVerificationIsCarriedOnlyByTheVerificationCommand() throws {
        let path = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: path, onEvent: inbox.add)
        try server.start()
        defer { server.stop() }
        let bin = try hookBinary()
        let id = UUID()
        let payload = #"{"hook_event_name":"SessionStart","session_id":"migration"}"#
        let env = ["LMUX_PANE_ID": "test-pane", "LMUX_SOCKET": path, "CLAUDE_CONFIG_DIR": "./verification-fixture"]
        try runHook(bin, stdin: payload, env: env)
        #expect(inbox.wait(count: 1))
        try runHook(bin, stdin: payload, env: env, arguments: ["verify-scoped", id.uuidString])
        #expect(inbox.wait(count: 2))
        let events = inbox.received.map(\.0)
        #expect(events.map(\.scopedVerification) == [nil, id])
        let legacySettings = URL(fileURLWithPath: "./verification-fixture", isDirectory: true)
            .appendingPathComponent("settings.json").path
        #expect(events.map(\.verificationLegacySettings) == [nil, legacySettings])
        #expect(events.allSatisfy { $0.kind == .sessionStart })
    }

    @Test func cliDeliversEventToServer() throws {
        let path = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: path, onEvent: inbox.add, onError: inbox.addError)
        try server.start()
        defer { server.stop() }

        let (status, out, _, _) = try runHook(try hookBinary(), stdin: Payloads.notifPermission,
                                              env: ["LMUX_PANE_ID": "pane-42", "LMUX_SOCKET": path])
        #expect(status == 0)
        #expect(out.isEmpty)
        #expect(inbox.wait(count: 1))
        let e = try #require(inbox.received.first?.0)
        #expect(e.paneID == "pane-42" && e.kind == .notification && e.notificationType == "permission_prompt")
        #expect(e.sentAtNanos != nil && e.receivedAtNanos != nil)
        #expect(inbox.errorList.isEmpty)
    }

    @Test func cliIsSilentNoOpWithoutPaneOrServer() throws {
        let bin = try hookBinary()
        // No LMUX_PANE_ID: exit 0, no output, nothing sent.
        let path = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: path, onEvent: inbox.add, onError: inbox.addError)
        try server.start()
        defer { server.stop() }
        let r1 = try runHook(bin, stdin: Payloads.stop, env: ["LMUX_SOCKET": path])
        #expect(r1.0 == 0 && r1.1.isEmpty)
        // Pane set but no server listening.
        let r2 = try runHook(bin, stdin: Payloads.stop, env: ["LMUX_PANE_ID": "p", "LMUX_SOCKET": "/tmp/lmux-nope-\(getpid()).sock"])
        #expect(r2.0 == 0 && r2.1.isEmpty)
        // Garbage stdin.
        let r3 = try runHook(bin, stdin: "not json", env: ["LMUX_PANE_ID": "p", "LMUX_SOCKET": path])
        #expect(r3.0 == 0 && r3.1.isEmpty)
        Thread.sleep(forTimeInterval: 0.2)
        #expect(inbox.received.isEmpty)
    }

    @Test func serverSurvivesMalformedLinesAndConcurrentClients() throws {
        let path = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: path, onEvent: inbox.add, onError: inbox.addError)
        try server.start()
        defer { server.stop() }

        let good = { (pane: String) in HookClient.envelope(pane: pane, payload: Array(Payloads.stop.utf8), sentNanos: 0)! }
        // One connection mixing garbage, a good line, a valid-JSON-but-wrong line, and a final line without newline.
        var mixed = Array("garbage\n".utf8) + good("a") + Array("{\"pane\":\"x\"}\n\n".utf8)
        mixed += good("b").dropLast()
        #expect(HookClient.send(mixed, socketPath: path))
        // "b" only arrives when the server sees that connection close, so after this it no longer
        // counts against maxClients (64) and all 64 clients below get in. Without the wait, 65
        // connections can overlap on a slow runner and the server rightly turns one away.
        #expect(inbox.wait(count: 2 + 2))

        DispatchQueue.concurrentPerform(iterations: 64) { i in
            _ = HookClient.send(good("c\(i)"), socketPath: path)
        }
        #expect(inbox.wait(count: 2 + 2 + 64))
        let panes = Set(inbox.received.map(\.0.paneID))
        #expect(panes.isSuperset(of: ["a", "b"]))
        #expect(panes.count == 66)
        #expect(inbox.errorList.count == 2)
    }

    @Test func refusesToStealLiveSocketOrClobberFile() throws {
        let path = tempSocketPath()
        let s1 = HookSocketServer(path: path, onEvent: { _ in })
        try s1.start()
        defer { s1.stop() }
        #expect(throws: HookSocketServer.ServerError.alreadyRunning) {
            try HookSocketServer(path: path, onEvent: { _ in }).start()
        }
        let file = "/tmp/lmux-test-file-\(getpid())"
        FileManager.default.createFile(atPath: file, contents: Data("x".utf8))
        defer { unlink(file) }
        #expect(throws: HookSocketServer.ServerError.notASocket(file)) {
            try HookSocketServer(path: file, onEvent: { _ in }).start()
        }
    }

    /// Latency proof: process spawn -> event delivered by the server.
    @Test func latency() throws {
        let bin = try hookBinary()
        let path = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: path, onEvent: inbox.add)
        try server.start()
        defer { server.stop() }

        func waitForEvent(at index: Int) throws -> (HookEvent, UInt64) {
            let delivered = inbox.wait(count: index + 1)
            let event = delivered ? inbox.received.dropFirst(index).first : nil
            return try #require(event, "Timed out waiting for latency test event \(index + 1) (including warmup)")
        }

        let env = ["LMUX_PANE_ID": "lat", "LMUX_SOCKET": path]
        try runHook(bin, stdin: Payloads.preBash, env: env)  // warm up
        _ = try waitForEvent(at: 0)

        let n = 50
        var e2e: [Double] = [], wall: [Double] = []
        var slowSamples: [(duration: Double, details: String)] = []
        for i in 0..<n {
            var trace: HookLaunchTrace?
            let (_, _, ms, t0) = try runHook(bin, stdin: Payloads.preBash, env: env) { trace = $0 }
            let (event, observedAt) = try waitForEvent(at: i + 1)
            let duration = Double(observedAt - t0) / 1e6
            e2e.append(duration)
            wall.append(ms)
            if let trace { slowSamples.append((duration, trace.describe(event))) }
        }
        var noSocket: [Double] = [], noPane: [Double] = []
        for _ in 0..<n {
            noSocket.append(try runHook(bin, stdin: Payloads.preBash,
                                        env: ["LMUX_PANE_ID": "lat", "LMUX_SOCKET": "/tmp/lmux-none-\(getpid()).sock"]).2)
            noPane.append(try runHook(bin, stdin: Payloads.preBash, env: [:]).2)
        }
        func fmt(_ xs: [Double]) -> String {
            String(format: "p50 %.2fms p95 %.2fms max %.2fms", percentile(xs, 0.5), percentile(xs, 0.95), xs.max()!)
        }
        print("[lmux latency] spawn->event received (n=\(n)): \(fmt(e2e))")
        print("[lmux latency] hook process wall, app running: \(fmt(wall))")
        print("[lmux latency] hook process wall, no socket:   \(fmt(noSocket))")
        print("[lmux latency] hook process wall, no pane id:  \(fmt(noPane))")
        for sample in slowSamples.sorted(by: { $0.duration > $1.duration }).prefix(5) {
            print("[lmux latency] slow delivery \(String(format: "%.2fms", sample.duration)): \(sample.details)")
        }
        #expect(percentile(e2e, 0.95) < 100)
        #expect(percentile(noSocket, 0.95) < 100)
    }
}
