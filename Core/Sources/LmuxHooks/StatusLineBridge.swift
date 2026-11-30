import Darwin
import Foundation

/// Transparently tees Claude Code `statusLine` JSON stdin to both lmux's `HookSocketServer`
/// (capped at 256 KB, short non-blocking timeouts) and an optional downstream command in an
/// isolated process group (receiving uncapped stdin and forwarded `SIGTERM`/`SIGINT`).
public enum StatusLineBridge {
    private static let maxTelemetryBytes = 256 * 1024

    public static func terminateProcessGroup(_ pgid: pid_t, signal sig: Int32) {
        if pgid > 1 {
            _ = kill(-pgid, sig)
        }
    }

    @discardableResult
    public static func run(
        downstream: String?,
        stdinFD: Int32 = STDIN_FILENO,
        stdoutFD: Int32 = STDOUT_FILENO,
        stderrFD: Int32 = STDERR_FILENO,
        env: [String: String] = ProcessInfo.processInfo.environment,
        installSignalForwarders: Bool = false,
        onSpawnedPGID: (@Sendable (pid_t) -> Void)? = nil
    ) -> Int32 {
        let startNanos = clock_gettime_nsec_np(CLOCK_REALTIME)
        signal(SIGPIPE, SIG_IGN)

        let paneID = env["LMUX_PANE_ID"].flatMap { $0.isEmpty ? nil : $0 }
        let token = env["LMUX_PANE_NONCE"].flatMap { $0.isEmpty ? nil : $0 }
            ?? env["LMUX_PANE_TOKEN"].flatMap { $0.isEmpty ? nil : $0 }
        let socketPath = env["LMUX_SOCKET"].flatMap { $0.isEmpty ? nil : $0 }
            ?? HookSocket.defaultPath(environment: env)
        let origin = paneID != nil ? HookClient.Origin.current(environment: env) : nil

        guard let downstream, !downstream.isEmpty else {
            let (buf, oversized) = readAll(stdinFD: stdinFD, collectTelemetry: paneID != nil)
            if let paneID, !oversized, !buf.isEmpty,
               let line = HookClient.statusLineEnvelope(pane: paneID, payload: buf, sentNanos: startNanos,
                                                        origin: origin, token: token) {
                HookClient.send(line, socketPath: socketPath, connectTimeoutMs: 20, writeTimeoutMs: 30)
            }
            return 0
        }

        var inPipe: [Int32] = [-1, -1]
        guard pipe(&inPipe) == 0 else { return 1 }

        var childPID: pid_t = 0
        let spawnErr = spawnDownstream(
            downstream: downstream,
            inReadFD: inPipe[0],
            inWriteFD: inPipe[1],
            stdoutFD: stdoutFD,
            stderrFD: stderrFD,
            env: env,
            childPID: &childPID
        )
        close(inPipe[0])

        guard spawnErr == 0, childPID > 0 else {
            close(inPipe[1])
            return 1
        }

        let pgidState = PgidBox(pgid: childPID)
        var sigSources: [DispatchSourceSignal] = []
        if installSignalForwarders {
            let q = DispatchQueue(label: "lmux.statusline.sig")
            for sig in [SIGTERM, SIGINT] {
                signal(sig, SIG_IGN)
                let src = DispatchSource.makeSignalSource(signal: sig, queue: q)
                src.setEventHandler {
                    terminateProcessGroup(pgidState.get(), signal: sig)
                }
                src.resume()
                sigSources.append(src)
            }
        }
        defer {
            for src in sigSources { src.cancel() }
        }

        onSpawnedPGID?(childPID)

        let (telemetryBuf, oversized) = teeInput(
            stdinFD: stdinFD,
            childStdinFD: inPipe[1],
            collectTelemetry: paneID != nil
        )
        close(inPipe[1])

        let sendSem: DispatchSemaphore?
        if let paneID, !oversized, !telemetryBuf.isEmpty,
           let line = HookClient.statusLineEnvelope(pane: paneID, payload: telemetryBuf, sentNanos: startNanos,
                                                    origin: origin, token: token) {
            let sem = DispatchSemaphore(value: 0)
            sendSem = sem
            DispatchQueue.global(qos: .userInitiated).async {
                HookClient.send(line, socketPath: socketPath, connectTimeoutMs: 20, writeTimeoutMs: 30)
                sem.signal()
            }
        } else {
            sendSem = nil
        }

        var rawStatus: Int32 = 0
        while waitpid(childPID, &rawStatus, 0) < 0 {
            if errno == EINTR { continue }
            rawStatus = 1 << 8
            break
        }
        pgidState.clear()

        if let sendSem {
            _ = sendSem.wait(timeout: .now() + .milliseconds(20))
        }

        return decodeWaitStatus(rawStatus)
    }

    // MARK: Internals

    private final class PgidBox: @unchecked Sendable {
        private let lock = NSLock()
        private var value: pid_t

        init(pgid: pid_t) { self.value = pgid }
        func get() -> pid_t { lock.withLock { value } }
        func clear() { lock.withLock { value = 0 } }
    }

    private static func spawnDownstream(
        downstream: String,
        inReadFD: Int32,
        inWriteFD: Int32,
        stdoutFD: Int32,
        stderrFD: Int32,
        env: [String: String],
        childPID: inout pid_t
    ) -> Int32 {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }

        posix_spawn_file_actions_adddup2(&actions, inReadFD, STDIN_FILENO)
        if stdoutFD == STDOUT_FILENO {
            posix_spawn_file_actions_addinherit_np(&actions, STDOUT_FILENO)
        } else {
            posix_spawn_file_actions_adddup2(&actions, stdoutFD, STDOUT_FILENO)
        }
        if stderrFD == STDERR_FILENO {
            posix_spawn_file_actions_addinherit_np(&actions, STDERR_FILENO)
        } else {
            posix_spawn_file_actions_adddup2(&actions, stderrFD, STDERR_FILENO)
        }

        var attr: posix_spawnattr_t?
        posix_spawnattr_init(&attr)
        defer { posix_spawnattr_destroy(&attr) }
        var emptyMask = sigset_t()
        sigemptyset(&emptyMask)
        posix_spawnattr_setsigmask(&attr, &emptyMask)
        var defSignals = sigset_t()
        sigemptyset(&defSignals)
        sigaddset(&defSignals, SIGTERM)
        sigaddset(&defSignals, SIGINT)
        sigaddset(&defSignals, SIGPIPE)
        posix_spawnattr_setsigdefault(&attr, &defSignals)
        posix_spawnattr_setflags(&attr, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF))
        posix_spawnattr_setpgroup(&attr, 0)

        let argvStrings = ["/bin/sh", "-c", downstream]
        let cArgv = argvStrings.map { strdup($0) } + [nil]
        defer { for p in cArgv { free(p) } }

        let envStrings = env.map { "\($0.key)=\($0.value)" }
        let cEnvp = envStrings.map { strdup($0) } + [nil]
        defer { for p in cEnvp { free(p) } }

        return posix_spawn(&childPID, "/bin/sh", &actions, &attr, cArgv, cEnvp)
    }

    private static func teeInput(
        stdinFD: Int32,
        childStdinFD: Int32,
        collectTelemetry: Bool
    ) -> ([UInt8], Bool) {
        var telemetry: [UInt8] = []
        var oversized = !collectTelemetry
        var childBroken = false
        var buf = [UInt8](repeating: 0, count: 64 * 1024)

        while true {
            let n = buf.withUnsafeMutableBytes { read(stdinFD, $0.baseAddress, $0.count) }
            if n > 0 {
                if !oversized {
                    if telemetry.count + n <= maxTelemetryBytes {
                        telemetry.append(contentsOf: buf[0..<n])
                    } else {
                        oversized = true
                        telemetry.removeAll(keepingCapacity: false)
                    }
                }
                if !childBroken {
                    var written = 0
                    while written < n {
                        let w = buf.withUnsafeBytes { write(childStdinFD, $0.baseAddress! + written, n - written) }
                        if w > 0 { written += w; continue }
                        if w < 0, errno == EINTR { continue }
                        childBroken = true
                        break
                    }
                }
                continue
            }
            if n < 0, errno == EINTR { continue }
            break
        }
        return (telemetry, oversized)
    }

    private static func readAll(stdinFD: Int32, collectTelemetry: Bool) -> ([UInt8], Bool) {
        var telemetry: [UInt8] = []
        var oversized = !collectTelemetry
        var buf = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = buf.withUnsafeMutableBytes { read(stdinFD, $0.baseAddress, $0.count) }
            if n > 0 {
                if !oversized {
                    if telemetry.count + n <= maxTelemetryBytes {
                        telemetry.append(contentsOf: buf[0..<n])
                    } else {
                        oversized = true
                        telemetry.removeAll(keepingCapacity: false)
                    }
                }
                continue
            }
            if n < 0, errno == EINTR { continue }
            break
        }
        return (telemetry, oversized)
    }

    private static func decodeWaitStatus(_ status: Int32) -> Int32 {
        let low7 = status & 0x7F
        if low7 == 0 {
            return (status >> 8) & 0xFF
        } else if low7 != 0x7F {
            return 128 + low7
        }
        return 1
    }
}
