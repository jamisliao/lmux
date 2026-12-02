import CoreFoundation
import Darwin
import Foundation

/// Reads the token totals explicitly attributed to a Claude child when its stop hook arrives.
public enum ClaudeSubagentTranscript {
    public struct Usage: Sendable, Equatable {
        public var inputTokens: Int?
        public var outputTokens: Int?
    }

    private static let maximumBytes = 16 * 1_024 * 1_024

    public static func usage(parentPath: String, childPath: String, sessionID: String, agentID: String) throws -> Usage? {
        guard let location = childLocation(parentPath: parentPath, childPath: childPath, sessionID: sessionID, agentID: agentID)
        else { return nil }
        let fd = open(location.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(),
              info.st_size <= maximumBytes,
              let data = try handle.read(upToCount: maximumBytes + 1), data.count <= maximumBytes
        else { return nil }

        var messages: [String: Usage] = [:]
        for line in data.split(separator: 0x0A) {
            autoreleasepool {
                guard let record = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any],
                      record["type"] as? String == "assistant",
                      record["agentId"] as? String == agentID,
                      record["sessionId"] as? String == sessionID,
                      let message = record["message"] as? [String: Any],
                      message["model"] as? String != "<synthetic>",
                      let id = message["id"] as? String, !id.isEmpty,
                      let usage = message["usage"] as? [String: Any]
                else { return }
                let previous = messages[id]
                messages[id] = Usage(
                    inputTokens: tokenCount(usage["input_tokens"]) ?? previous?.inputTokens,
                    outputTokens: tokenCount(usage["output_tokens"]) ?? previous?.outputTokens
                )
            }
        }
        let input = sum(messages.values.lazy.compactMap(\.inputTokens))
        let output = sum(messages.values.lazy.compactMap(\.outputTokens))
        guard input != nil || output != nil else { return nil }
        return Usage(inputTokens: input, outputTokens: output)
    }

    private static func childLocation(parentPath: String, childPath: String, sessionID: String, agentID: String) -> URL? {
        func isFilenameComponent(_ string: String) -> Bool {
            !string.isEmpty && string != "." && string != ".." && !string.contains("/") && !string.contains("\0")
        }
        guard isFilenameComponent(sessionID), isFilenameComponent(agentID) else { return nil }
        let parentPath = (parentPath as NSString).expandingTildeInPath
        let childPath = (childPath as NSString).expandingTildeInPath
        guard parentPath.hasPrefix("/"), childPath.hasPrefix("/") else { return nil }
        let parent = URL(fileURLWithPath: parentPath).standardizedFileURL
        let candidate = URL(fileURLWithPath: childPath).standardizedFileURL
        guard parent.lastPathComponent == "\(sessionID).jsonl" else { return nil }
        let base = parent.deletingLastPathComponent().resolvingSymlinksInPath()
        let expected = base.appendingPathComponent("\(sessionID)/subagents/agent-\(agentID).jsonl")
        // Resolve the user's base directory (including macOS /var), but reject aliases within it.
        guard candidate.resolvingSymlinksInPath().path == expected.path,
              expected.resolvingSymlinksInPath().path == expected.path,
              candidate.lastPathComponent == expected.lastPathComponent
        else { return nil }
        return expected
    }

    private static func tokenCount(_ raw: Any?) -> Int? {
        guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite, number.doubleValue >= 0,
              number.doubleValue.rounded(.towardZero) == number.doubleValue
        else { return nil }
        return ModelPricing.clampedTokenCount(number)
    }

    private static func sum(_ counts: some Sequence<Int>) -> Int? {
        counts.reduce(nil as Int?) { total, count in ModelPricing.saturatingAdd(total ?? 0, count) }
    }
}
