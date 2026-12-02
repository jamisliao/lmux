import Foundation

/// A condensed digest of one conversation turn extracted locally without LLM calls.
public struct TranscriptTurnDigest: Sendable, Equatable {
    public var index: Int
    public var promptSummary: String
    public var replySummary: String?

    public init(index: Int, promptSummary: String, replySummary: String?) {
        self.index = index
        self.promptSummary = promptSummary
        self.replySummary = replySummary
    }
}

/// Zero-token conversation context summary derived from local Claude or Codex transcripts.
public struct TranscriptContextSummary: Sendable, Equatable {
    public var sessionTitle: String?
    public var initialGoal: String?
    public var recentTurns: [TranscriptTurnDigest]
    public var touchedFiles: [String]

    public init(
        sessionTitle: String? = nil,
        initialGoal: String? = nil,
        recentTurns: [TranscriptTurnDigest] = [],
        touchedFiles: [String] = []
    ) {
        self.sessionTitle = sessionTitle
        self.initialGoal = initialGoal
        self.recentTurns = recentTurns
        self.touchedFiles = touchedFiles
    }
}

/// Extracts structured, sanitized context summaries from indexed Claude/Codex turns.
public enum TranscriptContextExtractor {
    private static let maxGoalCharacters = 200
    private static let maxTurnTextCharacters = 220
    private static let maxTouchedFiles = 12

    private static let housekeepingCommands: Set<String> = [
        "/clear", "/compact", "/exit", "/help", "/status", "/cost", "/context",
        "/model", "/resume", "/rewind", "/rename", "/config", "/login", "/logout",
        "/mcp", "/doctor", "/permissions", "/memory"
    ]

    private static let strippedBlockTagNames: [String] = [
        "system-reminder",
        "local-command-caveat",
        "local-command-stdout",
        "local-command-stderr",
        "bash-stdout",
        "bash-stderr",
        "task-notification",
        "ide_opened_file",
        "ide_selection",
        "command-message",
        "command-args"
    ]

    private struct CleanedPrompt {
        let text: String
        let isHousekeeping: Bool
        let isClear: Bool
    }

    public static func extract(
        title: String?,
        turns: [TranscriptIndex.Turn],
        maxRecentTurns: Int = 3,
        maxFileTurns: Int = 5
    ) -> TranscriptContextSummary {
        let cleanTitle = sanitizeSingleLine(title)

        let parsed: [(turn: TranscriptIndex.Turn, prompt: CleanedPrompt)] = turns.compactMap { turn in
            guard let cleaned = cleanPrompt(turn.prompt) else { return nil }
            return (turn, cleaned)
        }

        // If the session contains `/clear`, prefer the first meaningful turn after the last `/clear`.
        let postClearSlice: ArraySlice<(turn: TranscriptIndex.Turn, prompt: CleanedPrompt)>
        if let lastClearIdx = parsed.lastIndex(where: { $0.prompt.isClear }) {
            let afterClear = parsed[(lastClearIdx + 1)...]
            postClearSlice = afterClear.contains(where: { !$0.prompt.isHousekeeping }) ? afterClear : parsed[...]
        } else {
            postClearSlice = parsed[...]
        }

        let meaningful = postClearSlice.filter { !$0.prompt.isHousekeeping }
        let goalEntry = meaningful.first ?? postClearSlice.first
        let initialGoal = goalEntry.map { String($0.prompt.text.prefix(maxGoalCharacters)) }

        let remaining: [(turn: TranscriptIndex.Turn, prompt: CleanedPrompt)]
        if let goalEntry {
            remaining = meaningful.filter { $0.turn.index > goalEntry.turn.index }
        } else {
            remaining = Array(meaningful)
        }

        let recentSlice = maxRecentTurns > 0 ? remaining.suffix(maxRecentTurns) : remaining.prefix(0)
        let recentTurns: [TranscriptTurnDigest] = recentSlice.map { entry in
            let reply = cleanReply(entry.turn.replyHead).map { String($0.prefix(maxTurnTextCharacters)) }
            return TranscriptTurnDigest(
                index: entry.turn.index,
                promptSummary: String(entry.prompt.text.prefix(maxTurnTextCharacters)),
                replySummary: reply
            )
        }

        let fileTurns = maxFileTurns > 0 ? turns.suffix(maxFileTurns) : turns.prefix(0)
        var touchedFiles: [String] = []
        var seenFiles: Set<String> = []
        for turn in fileTurns {
            for rawPath in turn.editedFiles + turn.createdFiles {
                guard let path = sanitizePath(rawPath), seenFiles.insert(path).inserted else { continue }
                touchedFiles.append(path)
                if touchedFiles.count >= maxTouchedFiles {
                    return TranscriptContextSummary(
                        sessionTitle: cleanTitle,
                        initialGoal: initialGoal,
                        recentTurns: recentTurns,
                        touchedFiles: touchedFiles
                    )
                }
            }
        }

        return TranscriptContextSummary(
            sessionTitle: cleanTitle,
            initialGoal: initialGoal,
            recentTurns: recentTurns,
            touchedFiles: touchedFiles
        )
    }

    private static func cleanPrompt(_ raw: String) -> CleanedPrompt? {
        // 1. Claude Code slash command wrapper:
        //    <command-name>/compact</command-name> <command-message>compact</command-message> <command-args>...</command-args>
        if let cmdNameRaw = extractTagContent(named: "command-name", in: raw),
           let cmdName = sanitizeSingleLine(cmdNameRaw) {
            let cmdArgs = extractTagContent(named: "command-args", in: raw).flatMap { sanitizeSingleLine($0) }
            let normalizedName = cmdName.hasPrefix("/") ? cmdName : "/\(cmdName)"
            let lower = normalizedName.lowercased()
            let isClear = lower == "/clear"
            let hasArgs = !(cmdArgs?.isEmpty ?? true)
            let isHousekeeping = !hasArgs && housekeepingCommands.contains(lower)
            let display = hasArgs ? "\(normalizedName) \(cmdArgs!)" : normalizedName
            return CleanedPrompt(text: display, isHousekeeping: isHousekeeping, isClear: isClear)
        }

        // 2. Claude Code `!cmd` shell shortcut: <bash-input>cmd</bash-input>
        if let bashRaw = extractTagContent(named: "bash-input", in: raw),
           let bashCmd = sanitizeSingleLine(bashRaw) {
            return CleanedPrompt(text: "! \(bashCmd)", isHousekeeping: false, isClear: false)
        }

        // 3. Regular prompt with any embedded Claude XML noise blocks stripped.
        let withoutNoise = stripNoiseTagBlocks(raw)
        guard let cleaned = sanitizeSingleLine(withoutNoise) else { return nil }
        return CleanedPrompt(text: cleaned, isHousekeeping: false, isClear: false)
    }

    private static func cleanReply(_ raw: String?) -> String? {
        guard let raw else { return nil }
        return sanitizeSingleLine(stripNoiseTagBlocks(raw))
    }

    private static func extractTagContent(named tag: String, in text: String) -> String? {
        let open = "<\(tag)>"
        let close = "</\(tag)>"
        guard let openRange = text.range(of: open),
              let closeRange = text.range(of: close, range: openRange.upperBound..<text.endIndex) else {
            return nil
        }
        return String(text[openRange.upperBound..<closeRange.lowerBound])
    }

    private static func stripNoiseTagBlocks(_ text: String) -> String {
        var result = text
        for tag in strippedBlockTagNames {
            let open = "<\(tag)>"
            let close = "</\(tag)>"
            while let openRange = result.range(of: open) {
                if let closeRange = result.range(of: close, range: openRange.upperBound..<result.endIndex) {
                    result.replaceSubrange(openRange.lowerBound..<closeRange.upperBound, with: " ")
                } else {
                    result.removeSubrange(openRange)
                }
            }
            // Remove any stray closing tag.
            result = result.replacingOccurrences(of: close, with: " ")
        }
        return result
    }

    private static func sanitizeSingleLine(_ text: String?) -> String? {
        guard let text else { return nil }
        let stripped = replacingUnsafeScalars(text, collapseWhitespace: true)
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func sanitizePath(_ path: String) -> String? {
        let stripped = replacingUnsafeScalars(path, collapseWhitespace: false)
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Strips C0/C1 control characters and directional override/isolate scalars.
    private static func replacingUnsafeScalars(_ value: String, collapseWhitespace: Bool) -> String {
        var scalars = String.UnicodeScalarView()
        var previousWasSpace = false
        for scalar in value.unicodeScalars {
            if isUnsafeScalar(scalar) { continue }
            if collapseWhitespace && CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if !previousWasSpace {
                    scalars.append(" ")
                    previousWasSpace = true
                }
                continue
            }
            previousWasSpace = false
            scalars.append(scalar)
        }
        return String(scalars)
    }

    private static func isUnsafeScalar(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        if v == 0x09 || v == 0x0A || v == 0x0D { return false }
        if v < 0x20 || v == 0x7F || (0x80...0x9F).contains(v) { return true }
        if (0x202A...0x202E).contains(v) || (0x2066...0x2069).contains(v) { return true }
        return v == 0x200E || v == 0x200F || v == 0x061C
    }
}
