import CoreFoundation
import Darwin
import Foundation

/// Reads activity explicitly attributed to a Claude child within the bound parent session.
public enum ClaudeSubagentTranscript {
    public struct Usage: Sendable, Equatable {
        public var inputTokens: Int?
        public var outputTokens: Int?
        public var observedStart: Date?
        public var observedEnd: Date?
        public var agentType: String?
    }

    private static let maximumBytes = 16 * 1_024 * 1_024

    public static func usage(parentPath: String, childPath: String? = nil, sessionID: String, agentID: String) throws -> Usage? {
        guard let base = childBase(parentPath: parentPath, childPath: childPath, sessionID: sessionID, agentID: agentID)
        else { return nil }
        let directoryFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        let root = open(base.path, directoryFlags)
        guard root >= 0 else { return nil }
        defer { close(root) }
        let parent = openat(root, sessionID, directoryFlags)
        guard parent >= 0 else { return nil }
        defer { close(parent) }
        let children = openat(parent, "subagents", directoryFlags)
        guard children >= 0 else { return nil }
        defer { close(children) }
        guard let data = try readFile("agent-\(agentID).jsonl", in: children, limit: maximumBytes) else { return nil }

        let wholeSeconds = ISO8601DateFormatter()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions.insert(.withFractionalSeconds)
        var first: Date?
        var last: Date?
        var messages: [String: Usage] = [:]
        for line in data.split(separator: 0x0A) {
            autoreleasepool {
                guard let record = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any],
                      record["agentId"] as? String == agentID,
                      record["sessionId"] as? String == sessionID
                else { return }
                let kind = record["type"] as? String
                if kind == "user" || kind == "assistant",
                   let timestamp = record["timestamp"] as? String,
                   let date = formatter.date(from: timestamp) ?? wholeSeconds.date(from: timestamp) {
                    first = min(first ?? date, date)
                    last = max(last ?? date, date)
                }
                guard kind == "assistant", let message = record["message"] as? [String: Any],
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
        guard input != nil || output != nil || first != nil else { return nil }
        let metadata = (try? readFile("agent-\(agentID).meta.json", in: children, limit: 16 * 1024))
            .flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
        let agentType = (metadata?["agentType"] as? String).map {
            String($0.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }).trimmingCharacters(in: .whitespaces)
        }.flatMap { $0.isEmpty ? nil : String($0.prefix(80)) }
        return Usage(inputTokens: input, outputTokens: output,
                     observedStart: first, observedEnd: first == last ? nil : last, agentType: agentType)
    }

    private static func readFile(_ name: String, in directory: Int32, limit: Int) throws -> Data? {
        let fd = openat(directory, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(),
              info.st_size <= limit, let data = try handle.read(upToCount: limit + 1), data.count <= limit
        else { return nil }
        return data
    }

    private static func childBase(parentPath: String, childPath: String?, sessionID: String, agentID: String) -> URL? {
        func isFilenameComponent(_ string: String) -> Bool {
            !string.isEmpty && string != "." && string != ".." && !string.contains("/") && !string.contains("\0")
        }
        guard isFilenameComponent(sessionID), isFilenameComponent(agentID) else { return nil }
        let parentPath = (parentPath as NSString).expandingTildeInPath
        guard parentPath.hasPrefix("/") else { return nil }
        let parent = URL(fileURLWithPath: parentPath).standardizedFileURL
        guard parent.lastPathComponent == "\(sessionID).jsonl" else { return nil }
        let base = parent.deletingLastPathComponent().resolvingSymlinksInPath()
        if let childPath {
            let path = (childPath as NSString).expandingTildeInPath
            guard path.hasPrefix("/") else { return nil }
            let candidate = URL(fileURLWithPath: path).standardizedFileURL
            let expected = base.appendingPathComponent("\(sessionID)/subagents/agent-\(agentID).jsonl")
            guard candidate.lastPathComponent == expected.lastPathComponent,
                  candidate.deletingLastPathComponent().resolvingSymlinksInPath().path == expected.deletingLastPathComponent().path
            else { return nil }
        }
        return base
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
