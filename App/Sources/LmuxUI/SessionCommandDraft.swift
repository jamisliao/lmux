import AppKit
import Darwin
import LmuxTerminal
import LmuxTranscript

public enum SessionCommandDraftResult: Equatable, Sendable {
    case pasted(String)
    case copyOnly(String)
    case ignoredStale
}

struct PendingCommandDraftDelivery {
    let itemID: String
    let generation: UInt64
    let turnGeneration: UInt64
    let baselineRows: [String]
}

extension LmuxController {
    /// Normalizes an explicit or legacy command into a single-line `! <cmd>` Shell-mode draft.
    /// Returns nil when the command is whitespace-only or contains control characters (CR, LF, ESC, etc.).
    static func normalizedShellDraft(_ rawCommand: String) -> String? {
        guard !rawCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let hasControl = rawCommand.unicodeScalars.contains { scalar in
            let v = scalar.value
            return v < 0x20
                || v == 0x7F
                || (0x80...0x9F).contains(v)
                || v == 0x2028
                || v == 0x2029
                || (0x202A...0x202E).contains(v)
                || (0x2066...0x2069).contains(v)
                || v == 0x200E
                || v == 0x200F
                || v == 0x061C
        }
        guard !hasControl else {
            return nil
        }
        if rawCommand.hasPrefix("!") {
            let body = rawCommand.dropFirst().drop(while: { $0 == " " || $0 == "\t" })
            guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return "! " + String(body)
        }
        return "! " + rawCommand
    }

    /// Strict check for a complete, idle, blank Claude Code input box (`────` / `❯` / `────`).
    static func hasCompleteBlankClaudeInputBox(_ rows: [String]) -> Bool {
        guard RewindMenu.read(rows) == .closed,
              !screenWorking(rows),
              !queuedPrompts(rows) else {
            return false
        }
        let loc = TurnLocator.locate(rows: rows, turns: [])
        guard let topRule = loc.inputRule,
              let inputRow = loc.inputRow,
              inputRow > topRule,
              TurnLocator.isRule(rows[topRule]) else {
            return false
        }
        // Require the bottom rule to be visible in the live viewport as well.
        guard let bottomOffset = rows[(inputRow + 1)...].firstIndex(where: { TurnLocator.isRule($0) }) else {
            return false
        }
        let trimmedInputRow = rows[inputRow].trimmingCharacters(in: .whitespacesAndNewlines)
        let isEmptyPromptRow: Bool
        if trimmedInputRow.count == 1, let ch = trimmedInputRow.first, TurnLocator.promptMarkers.contains(ch) {
            isEmptyPromptRow = true
        } else if let marked = TurnLocator.marked(rows[inputRow], TurnLocator.promptMarkers) {
            isEmptyPromptRow = marked.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } else {
            isEmptyPromptRow = false
        }
        guard isEmptyPromptRow else {
            return false
        }
        for r in rows[(inputRow + 1)..<bottomOffset] {
            if !r.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return false
            }
        }
        return true
    }

    static func isClaudeForegroundLive(_ pane: Pane) -> Bool {
        guard pane.agentKind == .claude, pane.runsClaude else { return false }
        let fg = pane.foregroundPID
        guard fg > 0 else { return false }

        if let pid = pane.claudePID {
            guard ClaudeProcess.alive(pid) else { return false }
            let pgid = getpgid(pid)
            guard pgid == fg || ClaudeProcess.isLiveMember(pid, ofGroup: fg) else {
                return false
            }
        }
        guard let rep = ClaudeProcess.representative(ofGroup: fg),
              let name = ClaudeProcess.name(rep),
              !ClaudeProcess.shells.contains(name) else {
            return false
        }
        return true
    }

    /// Copies the raw command verbatim to the controller's pasteboard without sending any PTY input.
    @discardableResult
    public func copyCommandHandoff(_ item: SessionCommandItem) -> String {
        let text = item.handoff.kind == .ambiguous ? item.handoff.sourceText : item.handoff.command
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return text
    }

    /// Re-verifies source, live Claude viewport, and payload safety synchronously on MainActor,
    /// then either pastes a single `! <cmd>` Shell draft or falls back to clipboard copy.
    @discardableResult
    public func deliverCommandHandoff(_ item: SessionCommandItem, on pane: Pane) -> SessionCommandDraftResult {
        guard self.pane(id: pane.id) === pane,
              model.commandDockPane === pane,
              pane.workspace === model.selected,
              pane.workspace?.focusedPane === pane,
              !inspectorTerminalHasFocus,
              !pane.busy,
              onScreen(pane),
              pane.agentKind == .claude,
              pane.runsClaude,
              pane.claudeSessionID == item.source.sessionID,
              pane.transcriptPath == item.source.transcriptPath,
              pane.commandHandoffs.generation == item.source.generation,
              pane.commandHandoffs.turnGeneration == item.turnGeneration,
              pane.commandHandoffs.replyVersion == item.replyVersion,
              pane.hover.turns.last.map({ $0.uuid == item.turnUUID }) ?? true,
              pane.commandHandoffs.items.contains(where: { $0.id == item.id }) else {
            return .ignoredStale
        }

        if let pending = pendingCommandDraft[pane.id],
           pending.generation == item.source.generation,
           pending.turnGeneration == item.turnGeneration {
            let currentRows = screenRows(pane)
            if currentRows == pending.baselineRows {
                return .ignoredStale
            }
            pendingCommandDraft[pane.id] = nil
        }

        guard Self.isCommandPasteable(item.handoff.kind) else {
            return .copyOnly(copyCommandHandoff(item))
        }

        guard let payload = Self.normalizedShellDraft(item.handoff.command) else {
            return .copyOnly(copyCommandHandoff(item))
        }

        guard let surface = pane.surface,
              !surface.inputHeld,
              !surface.processExited,
              surface.isScrolledToBottom else {
            return .copyOnly(copyCommandHandoff(item))
        }
        let cursor = surface.cursorPoint
        guard cursor.y > 0,
              cursor.y <= Double(surface.bounds.height) + 1 else {
            return .copyOnly(copyCommandHandoff(item))
        }

        let rows = screenRows(pane)

        // Reject space-only drafts: if cursor column sits past the empty prompt (`❯ ` = promptCol + 2 cells), treat as non-empty draft.
        if let cursorCol = cursor.column,
           let inputRow = TurnLocator.locate(rows: rows, turns: []).inputRow,
           inputRow < rows.count,
           let markerIdx = rows[inputRow].firstIndex(where: { TurnLocator.promptMarkers.contains($0) }) {
            let promptCol = rows[inputRow].distance(from: rows[inputRow].startIndex, to: markerIdx)
            if cursorCol > promptCol + 3 {
                return .copyOnly(copyCommandHandoff(item))
            }
        }

        // Synchronous re-check immediately after the last screen read.
        guard model.commandDockPane === pane,
              pane.surface === surface,
              !surface.inputHeld,
              !surface.processExited,
              pane.commandHandoffs.generation == item.source.generation,
              pane.commandHandoffs.turnGeneration == item.turnGeneration,
              !claudeAsking(pane),
              Self.hasCompleteBlankClaudeInputBox(rows),
              Self.isClaudeForegroundLive(pane) else {
            return .copyOnly(copyCommandHandoff(item))
        }

        pendingCommandDraft[pane.id] = PendingCommandDraftDelivery(
            itemID: item.id,
            generation: item.source.generation,
            turnGeneration: item.turnGeneration,
            baselineRows: rows
        )

        guard surface.pasteText(payload) else {
            pendingCommandDraft[pane.id] = nil
            return .copyOnly(copyCommandHandoff(item))
        }

        return .pasted(payload)
    }
}
