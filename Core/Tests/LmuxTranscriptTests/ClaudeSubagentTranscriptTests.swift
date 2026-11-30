import Foundation
import Testing
@testable import LmuxTranscript

@Suite struct ClaudeSubagentTranscriptTests {
    private let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func fixture(_ lines: [String]) throws -> (parent: URL, child: URL) {
        let parent = dir.appendingPathComponent("parent.jsonl")
        let child = dir.appendingPathComponent("parent/subagents/agent-child.jsonl")
        try FileManager.default.createDirectory(at: child.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (lines.joined(separator: "\n") + "\n").write(to: child, atomically: true, encoding: .utf8)
        return (parent, child)
    }

    @Test func sumsOnlyOwnedAssistantUsageAndDeduplicatesSnapshots() throws {
        defer { try? FileManager.default.removeItem(at: dir) }
        let paths = try fixture([
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"one","usage":{"input_tokens":3,"output_tokens":1}}}"#,
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"one","usage":{"input_tokens":3,"output_tokens":7}}}"#,
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"two","usage":{"input_tokens":5}}}"#,
            #"{"type":"assistant","agentId":"other","sessionId":"parent","message":{"id":"unowned","usage":{"input_tokens":100,"output_tokens":100}}}"#,
            #"{"type":"assistant","agentId":"child","sessionId":"other","message":{"id":"foreign","usage":{"input_tokens":100,"output_tokens":100}}}"#,
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"synthetic","model":"<synthetic>","usage":{"input_tokens":100,"output_tokens":100}}}"#
        ])
        let result = try ClaudeSubagentTranscript.usage(
            parentPath: paths.parent.path, childPath: paths.child.path, sessionID: "parent", agentID: "child"
        )
        let usage = try #require(result)
        #expect(usage.inputTokens == 8)
        #expect(usage.outputTokens == 7)
    }

    @Test func independentMissingFieldsAndExplicitZero() throws {
        defer { try? FileManager.default.removeItem(at: dir) }
        let paths = try fixture([
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"one","usage":{"input_tokens":0,"output_tokens":false}}}"#
        ])
        let result = try ClaudeSubagentTranscript.usage(
            parentPath: paths.parent.path, childPath: paths.child.path, sessionID: "parent", agentID: "child"
        )
        let usage = try #require(result)
        #expect(usage.inputTokens == 0)
        #expect(usage.outputTokens == nil)
    }

    @Test func rejectsMismatchedParentAndSymlink() throws {
        defer { try? FileManager.default.removeItem(at: dir) }
        let paths = try fixture([
            #"{"type":"assistant","agentId":"child","sessionId":"parent","message":{"id":"one","usage":{"input_tokens":5}}}"#
        ])
        #expect(try ClaudeSubagentTranscript.usage(parentPath: paths.parent.path,
            childPath: paths.child.path, sessionID: "other", agentID: "child") == nil)
        let misleading = paths.child.deletingLastPathComponent().appendingPathComponent("agent-other.jsonl")
        try FileManager.default.createSymbolicLink(at: misleading, withDestinationURL: paths.child)
        #expect(try ClaudeSubagentTranscript.usage(parentPath: paths.parent.path,
            childPath: misleading.path, sessionID: "parent", agentID: "other") == nil)
    }
}
