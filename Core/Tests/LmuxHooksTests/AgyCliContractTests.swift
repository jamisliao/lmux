import Foundation
import Testing
@testable import LmuxHooks

// @feature: agy-cli-support.feature
@Suite struct AgyCliContractTests {
    private func runHook(_ bin: URL, _ args: [String], stdin: String = "{}", env: [String: String] = [:]) throws -> (Int32, String, String) {
        let p = Process()
        p.executableURL = bin
        p.arguments = args
        p.environment = env
        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = errPipe
        try p.run()
        signal(SIGPIPE, SIG_IGN)
        try? inPipe.fileHandleForWriting.write(contentsOf: Data(stdin.utf8))
        try? inPipe.fileHandleForWriting.close()
        p.waitUntilExit()
        let out = String(decoding: outPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let err = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        return (p.terminationStatus, out, err)
    }

    // @scenario: 在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出
    @Test func stdoutContractOutsideLmux() throws {
        let bin = try hookBinary()
        let cases: [(args: [String], expected: String)] = [
            (["agy", "SessionStart"], "{}\n"),
            (["agy", "PreInvocation"], "{}\n"),
            (["agy", "PostInvocation"], "{}\n"),
            (["agy", "PreToolUse"], "{\"decision\":\"allow\"}\n"),
            (["agy", "PostToolUse"], "{}\n"),
            (["agy", "Stop"], "{\"decision\":\"allow\"}\n"),
            (["agy"], "{}\n"),
            (["agy", "Unknown"], "{}\n"),
        ]
        for c in cases {
            let (status, out, _) = try runHook(bin, c.args, stdin: "{}", env: [:])
            #expect(status == 0)
            #expect(out == c.expected)
            #expect(!out.contains("auto_approve"))
        }
    }

    @Test func transmitsAllSixDocumentedPayloadsThroughSocketWithoutHookEventName() throws {
        let sockPath = tempSocketPath()
        let inbox = Inbox()
        let server = HookSocketServer(path: sockPath, onEvent: inbox.add, onError: inbox.addError)
        try server.start()
        defer { server.stop() }

        let bin = try hookBinary()
        let env = [
            "LMUX_PANE_ID": "pane-agy",
            "LMUX_PANE_NONCE": "tok-agy",
            "LMUX_SOCKET": sockPath,
        ]
        let documented: [(event: String, payload: String, stdout: String, kind: HookEvent.Kind)] = [
            ("SessionStart", #"{"conversationId":"conv-1","transcriptPath":"/tmp/t.jsonl","modelName":"gemini-3.6-flash-medium"}"#, "{}\n", .sessionStart),
            ("PreInvocation", #"{"conversationId":"conv-1","invocationNum":0,"initialNumSteps":1}"#, "{}\n", .preInvocation),
            ("PreToolUse", #"{"conversationId":"conv-1","stepIdx":4,"toolCall":{"name":"run_command","args":{"CommandLine":"ls"}}}"#, "{\"decision\":\"allow\"}\n", .preToolUse),
            ("PostToolUse", #"{"conversationId":"conv-1","stepIdx":4,"error":"exit 1","toolCall":{"name":"run_command","args":{"CommandLine":"ls"}}}"#, "{}\n", .postToolUseFailure),
            ("PostInvocation", #"{"conversationId":"conv-1","invocationNum":0,"initialNumSteps":2}"#, "{}\n", .postInvocation),
            ("Stop", #"{"conversationId":"conv-1","executionNum":1,"terminationReason":"model_stop","fullyIdle":true}"#, "{\"decision\":\"allow\"}\n", .stop),
        ]
        for (idx, item) in documented.enumerated() {
            let (status, out, _) = try runHook(bin, ["agy", item.event], stdin: item.payload, env: env)
            #expect(status == 0)
            #expect(out == item.stdout)
            try #require(inbox.wait(count: idx + 1), "Missing Antigravity event: \(item.event)")
            let received = inbox.received[idx].0
            #expect(received.agent == .agy)
            #expect(received.paneID == "pane-agy")
            #expect(received.paneToken == "tok-agy")
            #expect(received.kind == item.kind)
            #expect(received.sessionID == "conv-1")
        }
        #expect(inbox.errorList.isEmpty)
    }

    @Test func earlyExitAndErrorPathsEmitValidJson() throws {
        let bin = try hookBinary()
        let badSock = TestTemp.dir("agy-nosock").appendingPathComponent("missing.sock").path
        let env = [
            "LMUX_PANE_ID": "pane-agy",
            "LMUX_PANE_NONCE": "tok-agy",
            "LMUX_SOCKET": badSock,
        ]
        for event in ["PreToolUse", "Stop"] {
            let expected = "{\"decision\":\"allow\"}\n"
            for stdin in ["", "not json at all {{{", "{\"hook_event_name\":\"\(event)\"}"] {
                let (status, out, _) = try runHook(bin, ["agy", event], stdin: stdin, env: env)
                #expect(status == 0)
                #expect(out == expected)
            }
        }
    }

    @Test func managementSubcommandsWithAgyFlag() throws {
        let bin = try hookBinary()
        let dir = TestTemp.dir("agy-cli-mgmt")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let settings = dir.appendingPathComponent("hooks.json").path
        let env = ["LMUX_STATE_DIR": dir.appendingPathComponent("state").path]

        let (st1, _, _) = try runHook(bin, ["install", "--agy", "--settings", settings], env: env)
        #expect(st1 == 0)

        let (st2, out2, _) = try runHook(bin, ["status", "--agy", "--settings", settings], env: env)
        #expect(st2 == 0)
        #expect(out2.contains("missing:   -"))

        let (st3, _, _) = try runHook(bin, ["uninstall", "--agy", "--settings", settings], env: env)
        #expect(st3 == 0)

        let (st4, _, _) = try runHook(bin, ["status", "--agy", "--settings", settings], env: env)
        #expect(st4 == 3)

        // Mutually exclusive --codex and --agy must fail
        let (st5, _, err5) = try runHook(bin, ["status", "--codex", "--agy", "--settings", settings], env: env)
        #expect(st5 != 0)
        #expect(!err5.isEmpty)
    }
}
