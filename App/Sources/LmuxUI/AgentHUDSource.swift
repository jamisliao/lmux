import Foundation
import Observation
import LmuxHooks
import LmuxTranscript

@MainActor @Observable
public final class AgentHUDClock {
    enum Surface: Hashable { case footer, trace }

    struct Demand: Equatable {
        var isTimingActivity = false
        var expiresAt: Date?

        func needsTick(at now: Date) -> Bool {
            isTimingActivity || expiresAt.map { $0 > now } == true
        }
    }

    private(set) var now: Date
    @ObservationIgnored private var windowVisible = false
    @ObservationIgnored private var hiddenSurfaces: Set<Surface> = []
    @ObservationIgnored private var demands: [Surface: Demand] = [:]
    @ObservationIgnored private var timer: Timer?

    init(now: Date = Date()) { self.now = now }

    var isRunning: Bool { timer != nil }

    func setWindowVisible(_ visible: Bool, now: Date = Date()) {
        guard visible != windowVisible else { return }
        windowVisible = visible
        refresh(now: now)
    }

    func setDemand(_ demand: Demand, for surface: Surface, now: Date = Date()) {
        guard demands[surface] != demand else { return }
        demands[surface] = demand
        refresh(now: now)
    }

    func setSurfaceVisible(_ visible: Bool, for surface: Surface) {
        let changed = visible ? hiddenSurfaces.remove(surface) != nil : hiddenSurfaces.insert(surface).inserted
        if changed { refresh() }
    }

    func refresh(now: Date = Date()) {
        if windowVisible { self.now = now }
        let needed = windowVisible && demands.contains { !hiddenSurfaces.contains($0.key) && $0.value.needsTick(at: now) }
        if !needed {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            let tick = Timer(timeInterval: 1, repeats: true) { [weak self] timer in
                MainActor.assumeIsolated {
                    if let self { self.refresh() } else { timer.invalidate() }
                }
            }
            tick.tolerance = 0.1
            RunLoop.main.add(tick, forMode: .common)
            timer = tick
        }
    }
}

enum AgentHUDText {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, min(seconds, Double(Int32.max))))
        let hours = total / 3600
        let minutes = total / 60 % 60
        let seconds = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds)
    }

    static func percentage(_ percent: Double) -> String {
        if percent > 0 && percent < 0.1 { return "<0.1%" }
        return percent.rounded() == percent ? String(format: "%.0f%%", percent) : String(format: "%.1f%%", percent)
    }
}

extension AppModel {
    var showsHUDTrace: Bool {
        guard inspectorVisible else { return false }
        if inspectorTab == .trace { return true }
        guard inspectorTab == .ask, lastNonAskInspectorTab == .trace else { return false }
        return selected?.focusedPane.flatMap { askStore.activeSession(for: $0.id) } == nil
    }

    var hudPane: Pane? {
        guard let workspace = selected else { return nil }
        if let zoomed = workspace.zoomedPane { return zoomed.surface == nil ? nil : zoomed }
        let visible = workspace.visiblePanes.filter { $0.surface != nil }
        if let focused = workspace.focusedPane, visible.contains(where: { $0 === focused }) { return focused }
        if let last = workspace.lastHUDTerminal, visible.contains(where: { $0 === last }) { return last }
        return visible.first
    }
}

extension LmuxController {
    func loadHUDChildUsage(_ pane: Pane, event: HookEvent, parentPath: String?) {
        guard event.agent == .claude, pane.agentKind == .claude,
              let session = event.sessionID, session == pane.claudeSessionID,
              let parentPath, pane.transcriptPath == parentPath,
              event.transcriptPath == nil || event.transcriptPath == parentPath else { return }
        pane.hudChildReads = pane.hudChildReads.filter { pane.agent.hasSubagent($0.key) }
        if event.kind == .subagentStop, let id = event.agentID, pane.agent.hasSubagentCompletion(id) {
            readHUDChildUsage(pane, parentPath: parentPath, session: session, id: id,
                              child: event.subagentTranscriptPath, final: true)
        } else if event.kind == .stop && !event.isSubagent {
            for activity in pane.agent.subagentActivities {
                readHUDChildUsage(pane, parentPath: parentPath, session: session, id: activity.id,
                                  child: nil, final: !activity.isRunning)
            }
        } else if event.isSubagent, let id = event.agentID, pane.agent.isSubagentRunning(id),
                  [.preToolUse, .postToolUse, .postToolUseFailure, .permissionRequest].contains(event.kind) {
            readHUDChildUsage(pane, parentPath: parentPath, session: session, id: id,
                              child: nil, final: false)
        }
    }

    private func readHUDChildUsage(_ pane: Pane, parentPath: String, session: String, id: String,
                                   child: String?, final: Bool) {
        switch pane.hudChildReads[id] {
        case .loaded:
            return
        case .loading(_, final: true):
            return
        case .loading(_, final: false):
            guard final else { return }
        case nil:
            break
        }
        pane.hudChildReadToken &+= 1
        let token = pane.hudChildReadToken
        pane.hudChildReads[id] = .loading(token: token, final: final)
        let generation = telemetryGeneration[pane.id, default: 0]
        let queue = transcripts.queue
        Task { [weak self, weak pane] in
            let usage = await withCheckedContinuation { continuation in
                queue.async {
                    continuation.resume(returning: try? ClaudeSubagentTranscript.usage(
                        parentPath: parentPath, childPath: child, sessionID: session, agentID: id
                    ))
                }
            }
            guard let self, let pane, self.pane(id: pane.id) === pane,
                  pane.agentKind == .claude, pane.claudeSessionID == session,
                  pane.transcriptPath == parentPath, self.telemetryGeneration[pane.id, default: 0] == generation,
                  pane.hudChildReads[id] == .loading(token: token, final: final)
            else { return }
            guard let usage else {
                pane.hudChildReads.removeValue(forKey: id)
                return
            }
            if final {
                pane.hudChildReads[id] = .loaded
            } else {
                pane.hudChildReads.removeValue(forKey: id)
            }
            pane.agent.recordSubagentUsage(sessionID: session, id: id, inputTokens: usage.inputTokens,
                                           outputTokens: usage.outputTokens, observedStart: usage.observedStart,
                                           observedEnd: usage.observedEnd, agentType: usage.agentType)
        }
    }
}
