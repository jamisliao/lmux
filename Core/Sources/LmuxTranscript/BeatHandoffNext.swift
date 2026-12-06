import Foundation

enum BeatHandoffNext {
    struct ExtractionResult: Sendable {
        let candidates: [ExtractedCommandCandidate]
        let reservedRanges: [Range<String.Index>]
    }

    private static let plainFenceLanguages: Set<String> = ["", "text", "plaintext"]

    static func extract(from markdown: String, fences: [MarkdownFenceBlock]) -> ExtractionResult {
        var candidates: [ExtractedCommandCandidate] = []
        var reservedRanges: [Range<String.Index>] = []

        // 1. Check closed plain-text fences (`""`, `text`, `plaintext`) containing Beat Handoff.
        for fence in fences where fence.isClosed && plainFenceLanguages.contains(fence.infoLanguage.lowercased()) {
            let body = String(markdown[fence.bodyRange])
            let bodyLines = MarkdownFenceScanner.lines(in: body)
            let bodyFences = MarkdownFenceScanner.scan(body)
            if let firstHeadingIdx = bodyLines.firstIndex(where: { line in
                let start = line.contentRange.lowerBound
                guard !bodyFences.contains(where: { $0.fullRange.contains(start) }) else { return false }
                return isBeatHandoffHeading(String(body[line.contentRange])) != nil
            }) {
                let level = isBeatHandoffHeading(String(body[bodyLines[firstHeadingIdx].contentRange])) ?? 2
                reservedRanges.append(fence.fullRange)
                let parsed = parseSection(
                    in: body,
                    lines: bodyLines,
                    headingIndex: firstHeadingIdx,
                    headingLevel: level,
                    fences: bodyFences
                )
                if let handoff = parsed.handoff {
                    candidates.append(ExtractedCommandCandidate(handoff: handoff, location: fence.fullRange.lowerBound))
                }
            }
        }

        // 2. Check top-level Markdown sections outside fences.
        let lines = MarkdownFenceScanner.lines(in: markdown)
        var lineIdx = 0
        while lineIdx < lines.count {
            let lineStart = lines[lineIdx].contentRange.lowerBound
            if let fence = fences.first(where: { $0.fullRange.contains(lineStart) }) {
                while lineIdx < lines.count && lines[lineIdx].contentRange.lowerBound < fence.fullRange.upperBound {
                    lineIdx += 1
                }
                continue
            }

            let content = String(markdown[lines[lineIdx].contentRange])
            if let level = isBeatHandoffHeading(content) {
                let parsed = parseSection(
                    in: markdown,
                    lines: lines,
                    headingIndex: lineIdx,
                    headingLevel: level,
                    fences: fences
                )
                reservedRanges.append(parsed.reservedRange)
                if let handoff = parsed.handoff {
                    candidates.append(ExtractedCommandCandidate(handoff: handoff, location: lineStart))
                }
                lineIdx = parsed.nextLineIndex
                continue
            }

            lineIdx += 1
        }

        return ExtractionResult(candidates: candidates, reservedRanges: reservedRanges)
    }

    private struct SectionParseResult {
        let handoff: CommandHandoff?
        let reservedRange: Range<String.Index>
        let nextLineIndex: Int
    }

    private static func parseSection(
        in text: String,
        lines: [MarkdownLine],
        headingIndex: Int,
        headingLevel: Int,
        fences: [MarkdownFenceBlock]
    ) -> SectionParseResult {
        let sectionStart = lines[headingIndex].contentRange.lowerBound
        var idx = headingIndex + 1
        var summaryLines: [String] = [String(text[lines[headingIndex].contentRange])]
        var inLowerHeading = false
        var nextValues: [String] = []
        var sectionEnd = lines[headingIndex].fullRange.upperBound

        while idx < lines.count {
            let line = lines[idx]
            let lineStart = line.contentRange.lowerBound

            if let fence = fences.first(where: { $0.fullRange.contains(lineStart) }) {
                // Skip nested code blocks inside the section.
                if fence.isClosed {
                    sectionEnd = fence.fullRange.upperBound
                    while idx < lines.count && lines[idx].contentRange.lowerBound < fence.fullRange.upperBound {
                        idx += 1
                    }
                    continue
                } else {
                    break
                }
            }

            let rawLine = String(text[line.contentRange])
            let nextLineStr = (idx + 1 < lines.count) ? String(text[lines[idx + 1].contentRange]) : nil
            if let otherLevel = parseHeadingLevel(rawLine) ?? parseSetextHeadingLevel(rawLine, underline: nextLineStr) {
                if otherLevel <= headingLevel {
                    break
                }
                inLowerHeading = true
                sectionEnd = line.fullRange.upperBound
                idx += 1
                continue
            }

            sectionEnd = line.fullRange.upperBound

            if inLowerHeading {
                idx += 1
                continue
            }

            if rawLine.hasPrefix("    ") || rawLine.hasPrefix("\t") {
                idx += 1
                continue
            }

            let trimmed = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            if trimmed.hasPrefix(">") {
                idx += 1
                continue
            }

            summaryLines.append(rawLine)

            if let nextValue = parseNextField(trimmed) {
                nextValues.append(nextValue)
            }

            idx += 1
        }

        while let last = summaryLines.last, last.trimmingCharacters(in: CharacterSet(charactersIn: " \t")).isEmpty {
            summaryLines.removeLast()
        }

        let reservedRange = sectionStart..<max(sectionStart, sectionEnd)

        guard nextValues.count == 1, let command = validatedBeatCommand(nextValues[0]) else {
            return SectionParseResult(handoff: nil, reservedRange: reservedRange, nextLineIndex: idx)
        }

        let sourceText = summaryLines.joined(separator: "\n")
        let handoff = CommandHandoff(command: command, sourceText: sourceText, kind: .beatNext)
        return SectionParseResult(handoff: handoff, reservedRange: reservedRange, nextLineIndex: idx)
    }

    private static func isBeatHandoffHeading(_ line: String) -> Int? {
        guard let level = parseHeadingLevel(line) else { return nil }
        var title = line.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        title.removeFirst(level)
        title = title.trimmingCharacters(in: CharacterSet(charactersIn: " \t#"))
        return title.caseInsensitiveCompare("Beat Handoff") == .orderedSame ? level : nil
    }

    private static func parseHeadingLevel(_ line: String) -> Int? {
        var idx = line.startIndex
        var leadingSpaces = 0
        while idx < line.endIndex && line[idx] == " " && leadingSpaces < 3 {
            leadingSpaces += 1
            idx = line.index(after: idx)
        }
        var hashes = 0
        while idx < line.endIndex && line[idx] == "#" {
            hashes += 1
            idx = line.index(after: idx)
        }
        guard (1...6).contains(hashes), idx < line.endIndex, line[idx] == " " || line[idx] == "\t" else {
            return nil
        }
        return hashes
    }

    private static func parseSetextHeadingLevel(_ line: String, underline: String?) -> Int? {
        guard let underline else { return nil }
        let trimmedLine = line.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard !trimmedLine.isEmpty else { return nil }
        let trimmedUnderline = underline.trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        guard !trimmedUnderline.isEmpty else { return nil }
        if trimmedUnderline.allSatisfy({ $0 == "=" }) { return 1 }
        if trimmedUnderline.count >= 2 && trimmedUnderline.allSatisfy({ $0 == "-" }) { return 2 }
        return nil
    }

    private static func parseNextField(_ trimmedLine: String) -> String? {
        let lower = trimmedLine.lowercased()
        guard lower.hasPrefix("next:") else { return nil }
        let afterColon = trimmedLine.dropFirst(5)
        // Require either end-of-line or whitespace after `next:` (avoids matching URLs or unrelated tokens).
        if let first = afterColon.first, first != " " && first != "\t" {
            return nil
        }
        return String(afterColon).trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
    }

    private static func validatedBeatCommand(_ value: String) -> String? {
        guard !value.isEmpty, value.caseInsensitiveCompare("none") != .orderedSame else {
            return nil
        }
        guard value.hasPrefix("/beat:") else {
            return nil
        }
        let afterPrefix = value.dropFirst("/beat:".count)
        let cmdName = afterPrefix.prefix(while: { !$0.isWhitespace })
        guard let first = cmdName.first,
              first.isASCII && first.isLetter,
              cmdName.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else {
            return nil
        }
        return value
    }
}
