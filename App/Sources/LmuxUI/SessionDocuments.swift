import Foundation
import LmuxTranscript

/// A Markdown or HTML document created or modified during a pane's current agent session.
public struct SessionDocument: Identifiable, Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case markdown
        case html

        public var badgeText: String {
            switch self {
            case .markdown: return "MD"
            case .html: return "HTML"
            }
        }
    }

    public enum Change: String, Equatable, Sendable {
        case created
        case edited

        public var label: String {
            switch self {
            case .created: return "新建"
            case .edited: return "修改"
            }
        }
    }

    public var id: String { canonicalPath }
    public let url: URL
    public let canonicalPath: String
    public let kind: Kind
    public let change: Change
    public let turnIndex: Int

    public init(url: URL, canonicalPath: String? = nil, kind: Kind, change: Change, turnIndex: Int) {
        self.url = url
        self.canonicalPath = canonicalPath ?? PreviewTarget.canonicalPath(url.resolvingSymlinksInPath().path)
        self.kind = kind
        self.change = change
        self.turnIndex = turnIndex
    }

    /// Extracts existing `.md` and `.html` files created or edited across session turns.
    /// Most recently touched documents appear first; deleted files are omitted.
    public static func extract(
        from turns: [TranscriptIndex.Turn],
        cwd: String?,
        fileManager: FileManager = .default
    ) -> [SessionDocument] {
        struct Entry {
            var url: URL
            var canonicalPath: String
            var kind: Kind
            var created: Bool
            var turnIndex: Int
            var sequence: Int
        }

        var byCanonical: [String: Entry] = [:]
        var sequence = 0

        func record(_ rawPath: String, created: Bool, turnIndex: Int) {
            guard let resolved = PreviewTarget.resolve(rawPath, cwd: cwd, fileManager: fileManager) else { return }
            let docKind: Kind
            if PreviewTarget.isMarkdown(resolved) {
                docKind = .markdown
            } else if PreviewTarget.isHTML(resolved) {
                docKind = .html
            } else {
                return
            }
            let canonical = PreviewTarget.canonicalPath(resolved.resolvingSymlinksInPath().path)
            sequence += 1
            if var existing = byCanonical[canonical] {
                existing.url = resolved
                existing.kind = docKind
                existing.created = existing.created || created
                existing.turnIndex = max(existing.turnIndex, turnIndex)
                existing.sequence = sequence
                byCanonical[canonical] = existing
            } else {
                byCanonical[canonical] = Entry(
                    url: resolved,
                    canonicalPath: canonical,
                    kind: docKind,
                    created: created,
                    turnIndex: turnIndex,
                    sequence: sequence
                )
            }
        }

        for turn in turns {
            let createdSet = Set(turn.createdFiles)
            var seenInTurn: Set<String> = []
            for path in turn.editedFiles {
                seenInTurn.insert(path)
                record(path, created: createdSet.contains(path), turnIndex: turn.index)
            }
            for path in turn.createdFiles where !seenInTurn.contains(path) {
                record(path, created: true, turnIndex: turn.index)
            }
        }

        return byCanonical.values
            .sorted { lhs, rhs in
                if lhs.turnIndex != rhs.turnIndex { return lhs.turnIndex > rhs.turnIndex }
                if lhs.sequence != rhs.sequence { return lhs.sequence > rhs.sequence }
                return lhs.canonicalPath < rhs.canonicalPath
            }
            .map { entry in
                SessionDocument(
                    url: entry.url,
                    canonicalPath: entry.canonicalPath,
                    kind: entry.kind,
                    change: entry.created ? .created : .edited,
                    turnIndex: entry.turnIndex
                )
            }
    }
}
