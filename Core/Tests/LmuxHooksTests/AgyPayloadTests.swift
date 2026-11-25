import Foundation
import Testing
@testable import LmuxHooks

// @feature: agy-cli-support.feature
@Suite struct AgyPayloadTests {
    private func parseAgy(_ json: String) throws -> HookEvent {
        let line = HookClient.envelope(pane: "p1", payload: Array(json.utf8), sentNanos: 1, agent: .agy)!
        return try HookEvent.parse(line: Data(line))
    }

    @Test func parsesAllSixEventsWithCamelCaseFields() throws {
        let start = try parseAgy("""
        {"hookEventName":"SessionStart","conversationId":"conv-123","transcriptPath":"/tmp/t.jsonl","modelName":"gemini-3.8-flash-high","cwd":"/repo"}
        """)
        #expect(start.agent == .agy)
        #expect(start.kind == .sessionStart)
        #expect(start.sessionID == "conv-123")
        #expect(start.transcriptPath == "/tmp/t.jsonl")
        #expect(start.model == "gemini-3.8-flash-high")
        #expect(start.cwd == "/repo")

        let preInv = try parseAgy("""
        {"hookEventName":"PreInvocation","conversationId":"conv-123","invocationNum":0}
        """)
        #expect(preInv.kind == .preInvocation)
        #expect(preInv.invocationNum == 0)

        let postInv = try parseAgy("""
        {"hookEventName":"PostInvocation","conversationId":"conv-123","invocationNum":1}
        """)
        #expect(postInv.kind == .postInvocation)
        #expect(postInv.invocationNum == 1)

        let preTool = try parseAgy("""
        {"hookEventName":"PreToolUse","conversationId":"conv-123","toolCall":{"id":"call-1","name":"run_command","args":{"CommandLine":"swift test --package-path Core"}}}
        """)
        #expect(preTool.kind == .preToolUse)
        #expect(preTool.toolUseID == "call-1")
        #expect(preTool.toolName == "run_command")
        #expect(preTool.toolArgument == "swift test --package-path Core")

        let postToolOk = try parseAgy("""
        {"hookEventName":"PostToolUse","conversationId":"conv-123","toolCall":{"id":"call-1","name":"run_command","args":{"CommandLine":"swift test"}},"error":"   "}
        """)
        #expect(postToolOk.kind == .postToolUse)
        #expect(postToolOk.errorType == nil)

        let postToolErr = try parseAgy("""
        {"hookEventName":"PostToolUse","conversationId":"conv-123","toolCall":{"id":"call-1","name":"run_command"},"error":"exit status 1"}
        """)
        #expect(postToolErr.kind == .postToolUseFailure)
        #expect(postToolErr.errorType == "exit status 1")
    }

    @Test func normalizesStopTerminationReasons() throws {
        for (reason, expected) in [
            ("ERROR", HookEvent.Kind.stopFailure),
            ("error", HookEvent.Kind.stopFailure),
            ("USER_CANCELED", HookEvent.Kind.interrupt),
            ("USER_CANCELLED", HookEvent.Kind.interrupt),
            ("NO_TOOL_CALL", HookEvent.Kind.stop),
            ("model_stop", HookEvent.Kind.stop),
        ] {
            let e = try parseAgy("""
            {"hookEventName":"Stop","conversationId":"conv-123","terminationReason":"\(reason)"}
            """)
            #expect(e.kind == expected)
        }
    }

    @Test func malformedAndTypeConfusedPayloadsDecodeSafely() throws {
        let bad = try parseAgy("""
        {"hookEventName":"PreToolUse","toolCall":"bad","args":[],"invocationNum":false,"error":"   "}
        """)
        #expect(bad.kind == .preToolUse)
        #expect(bad.invocationNum == nil)
        #expect(bad.toolName == nil)
        #expect(bad.errorType == nil)

        let badArgs = try parseAgy("""
        {"hookEventName":"PreToolUse","toolCall":{"id":"c1","name":"read_file","args":[]}}
        """)
        #expect(badArgs.toolName == "read_file")
        #expect(badArgs.toolArgument == nil)
    }

    @Test func extractsPascalCaseArguments() throws {
        let cases: [(String, String)] = [
            (#"{"CommandLine":"echo hi\nline2"}"#, "echo hi"),
            (#"{"Path":"/a/b/ReadTarget.swift"}"#, "ReadTarget.swift"),
            (#"{"AbsolutePath":"/a/b/File.swift"}"#, "File.swift"),
            (#"{"TargetFile":"/x/y/Target.swift"}"#, "Target.swift"),
            (#"{"DirectoryPath":"/a/b/dir"}"#, "dir"),
            (#"{"SearchDirectory":"/a/b/src"}"#, "src"),
            (#"{"SearchPath":"/a/b/sub"}"#, "sub"),
            (#"{"Query":"search term"}"#, "search term"),
            (#"{"query":"lowercase query"}"#, "lowercase query"),
            (#"{"Pattern":"*.swift"}"#, "*.swift"),
            (#"{"Url":"https://example.com"}"#, "https://example.com"),
        ]
        for (argsJson, expected) in cases {
            let e = try parseAgy("""
            {"hookEventName":"PreToolUse","toolCall":{"id":"c","name":"t","args":\(argsJson)}}
            """)
            #expect(e.toolArgument == expected)
        }
    }

    // @scenario: Antigravity 工具執行失敗時在執行記錄正確標記為失敗
    @Test func classifiesAntigravityToolsAndRecordsFailuresInToolCallStream() throws {
        #expect(ToolCategory.from(name: "run_command") == .bash)
        #expect(ToolCategory.from(name: "read_file") == .read)
        #expect(ToolCategory.from(name: "view_file") == .read)
        #expect(ToolCategory.from(name: "list_dir") == .read)
        #expect(ToolCategory.from(name: "edit_file") == .edit)
        #expect(ToolCategory.from(name: "write_file") == .edit)
        #expect(ToolCategory.from(name: "write_to_file") == .edit)
        #expect(ToolCategory.from(name: "replace_file_content") == .edit)
        #expect(ToolCategory.from(name: "multi_replace_file_content") == .edit)
        #expect(ToolCategory.from(name: "grep_search") == .search)
        #expect(ToolCategory.from(name: "find_by_name") == .search)
        #expect(ToolCategory.from(name: "search_web") == .search)
        #expect(ToolCategory.from(name: "read_url_content") == .search)

        var stream = ToolCallStream()
        let pre = try parseAgy("""
        {"hookEventName":"PreToolUse","toolCall":{"id":"call-99","name":"run_command","args":{"CommandLine":"false"}}}
        """)
        let post = try parseAgy("""
        {"hookEventName":"PostToolUse","toolCall":{"id":"call-99","name":"run_command"},"error":"exit status 1"}
        """)
        stream.record(pre)
        stream.record(post)
        #expect(stream.entries.count == 1)
        #expect(stream.entries[0].toolUseID == "call-99")
        #expect(stream.entries[0].status == .failed)
    }
}
