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

    @Test func parsesAllSixDocumentedPayloadsWithoutHookEventName() throws {
        func parseDoc(_ eventName: String, _ json: String) throws -> HookEvent {
            let line = HookClient.envelope(pane: "p1", payload: Array(json.utf8), sentNanos: 1, agent: .agy, eventName: eventName)!
            return try HookEvent.parse(line: Data(line))
        }

        let start = try parseDoc("SessionStart", """
        {"conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587","workspacePaths":["/workspace/project"],"transcriptPath":"/tmp/t.jsonl","artifactDirectoryPath":"/tmp/art","modelName":"gemini-3.6-flash-medium"}
        """)
        #expect(start.kind == .sessionStart)
        #expect(start.name == "SessionStart")
        #expect(start.sessionID == "ec33ebf9-0cba-4100-8142-c61503f6c587")
        #expect(start.model == "gemini-3.6-flash-medium")

        let preInv = try parseDoc("PreInvocation", """
        {"invocationNum":3,"initialNumSteps":10,"conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587","modelName":"gemini-3.6-flash-medium","lastUserInput":"Fix test"}
        """)
        #expect(preInv.kind == .preInvocation)
        #expect(preInv.invocationNum == 3)

        let postInv = try parseDoc("PostInvocation", """
        {"invocationNum":3,"initialNumSteps":11,"conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587","modelName":"gemini-3.6-flash-medium"}
        """)
        #expect(postInv.kind == .postInvocation)
        #expect(postInv.invocationNum == 3)

        let preTool = try parseDoc("PreToolUse", """
        {"toolCall":{"name":"run_command","args":{"CommandLine":"npm test","Cwd":"/workspace/project","WaitMsBeforeAsync":5000}},"stepIdx":19,"conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587","modelName":"gemini-3.6-flash-medium"}
        """)
        #expect(preTool.kind == .preToolUse)
        #expect(preTool.stepIdx == 19)
        #expect(preTool.toolUseID == nil)
        #expect(preTool.toolName == "run_command")
        #expect(preTool.toolArgument == "npm test")

        let postTool = try parseDoc("PostToolUse", """
        {"toolCall":{"name":"run_command","args":{"CommandLine":"npm test"}},"stepIdx":5,"error":"exit status 1","conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587"}
        """)
        #expect(postTool.kind == .postToolUseFailure)
        #expect(postTool.stepIdx == 5)
        #expect(postTool.errorType == "exit status 1")

        let stop = try parseDoc("Stop", """
        {"executionNum":1,"terminationReason":"model_stop","error":"","fullyIdle":false,"conversationId":"ec33ebf9-0cba-4100-8142-c61503f6c587","modelName":"gemini-3.6-flash-medium"}
        """)
        #expect(stop.kind == .stop)
        #expect(stop.fullyIdle == false)
    }

    // @scenario: Antigravity 工具執行失敗時在執行記錄正確標記為失敗
    @Test func correlatesOverlappingToolCallsByStepIdxWhenToolIdMissing() throws {
        func parseDoc(_ eventName: String, _ json: String) throws -> HookEvent {
            let line = HookClient.envelope(pane: "p1", payload: Array(json.utf8), sentNanos: 1, agent: .agy, eventName: eventName)!
            return try HookEvent.parse(line: Data(line))
        }

        var stream = ToolCallStream()
        let pre5 = try parseDoc("PreToolUse", #"{"stepIdx":5,"toolCall":{"name":"run_command","args":{"CommandLine":"failing"}}}"#)
        let pre6 = try parseDoc("PreToolUse", #"{"stepIdx":6,"toolCall":{"name":"run_command","args":{"CommandLine":"passing"}}}"#)
        let post5 = try parseDoc("PostToolUse", #"{"stepIdx":5,"toolCall":{"name":"run_command","args":{"CommandLine":"failing"}},"error":"exit status 1"}"#)

        stream.record(pre5)
        stream.record(pre6)
        stream.record(post5)

        #expect(stream.entries.count == 2)
        #expect(stream.entries[0].argument == "failing")
        #expect(stream.entries[0].status == .failed)
        #expect(stream.entries[1].argument == "passing")
        #expect(stream.entries[1].status == .running)
    }
}
