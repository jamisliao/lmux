import Foundation

/// Codex 0.166 runs every session's hooks on one shared app-server, with the environment of the
/// codex that started it: a hook doesn't say which pane it came from. A session no pane has yet
/// is matched to the pane whose codex started a turn (its own OSC 7501 report) when the session
/// started one (SessionStart / UserPromptSubmit: never a tool event or a Stop), and only one to
/// one: a pane two sessions could be, or a session two panes could be, is bound to nothing.
public struct CodexSessionBinder: Sendable {
    /// How far apart a session's turn start and its pane's may be.
    public let window: TimeInterval

    /// A pane's codex started a turn at `at`; `claimedAt`: when a session already bound to the
    /// pane started its own turn (a turn it accounts for is no other session's).
    public struct Turn: Sendable, Equatable {
        public var pane: String
        public var at: Date
        public var claimedAt: Date?
        /// A hook must have been sent and received after this pane's last clear.
        public var clearedAt: Date?
        public init(pane: String, at: Date, claimedAt: Date? = nil, clearedAt: Date? = nil) {
            self.pane = pane
            self.at = at
            self.claimedAt = claimedAt
            self.clearedAt = clearedAt
        }
    }

    public struct Binding: Sendable {
        public var session: String
        public var pane: String
        public var turnAt: Date
        /// When the session's turn started (the turn it claims in that pane).
        public var since: Date
        public var events: [HookEvent]
    }

    fileprivate struct HookTime: Sendable {
        let handledAt: Date
        let sentAt: Date?
        let receivedAt: Date?

        init(_ event: HookEvent, at handledAt: Date) {
            func date(_ nanos: UInt64?) -> Date? {
                nanos.map { Date(timeIntervalSince1970: Double($0) / 1_000_000_000) }
            }
            self.handledAt = handledAt
            sentAt = date(event.sentAtNanos)
            receivedAt = date(event.receivedAtNanos)
        }

        var occurredAt: Date { sentAt ?? receivedAt ?? handledAt }

        func isAfter(_ boundary: Date?) -> Bool {
            guard let boundary else { return true }
            return handledAt > boundary && occurredAt > boundary
                && (receivedAt.map { $0 > boundary } ?? true)
        }
    }

    public struct Pending: Sendable {
        public let since: Date
        public var events: [HookEvent] { hooks.map(\.event) }
        fileprivate var latestStart: Date
        fileprivate var hooks: [(event: HookEvent, time: HookTime)] = []
    }

    /// Sessions waiting for their pane: when their turn started, and their events since.
    public private(set) var pending: [String: Pending] = [:]
    /// Every unbound session's turn starts lately, bound later or not: a pane that two of them
    /// could be is neither's, also after one of them was given up.
    private var starts: [(session: String, time: HookTime)] = []

    public init(window: TimeInterval) { self.window = window }

    /// An event of a session no pane has. Only a turn start opens a wait; the session's other
    /// events join one that is open. false: dropped (nothing to bind it by).
    @discardableResult
    public mutating func hold(_ e: HookEvent, at now: Date) -> Bool {
        guard let sid = e.sessionID, !sid.isEmpty, e.kind != .sessionEnd else { return false }
        let time = HookTime(e, at: now)
        if startsTurn(e) {
            starts.removeAll { now.timeIntervalSince($0.time.handledAt) > 4 * window }
            starts.append((sid, time))
            if pending[sid] == nil { pending[sid] = Pending(since: now, latestStart: now) }
            pending[sid]?.latestStart = now
        }
        guard pending[sid] != nil else { return false }
        var event = e
        if event.receivedAtNanos == nil {
            let nanos = now.timeIntervalSince1970 * 1_000_000_000
            event.receivedAtNanos = UInt64(exactly: nanos.rounded(.towardZero))
        }
        pending[sid]?.hooks.append((event, time))
        return true
    }

    /// Whether a report of this turn could still get its text from a waiting session's hooks.
    public func waits(_ turn: Turn) -> Bool {
        open(turn) && pending.values.contains { matchingStart($0, turn: turn) != nil }
    }

    /// The waits that are over: each bound to its one pane, or given up (`unbound`, with how
    /// many panes it could have been). A wait is over once its own window and that of every turn
    /// it could be have passed (another session may still start a turn up to a window after a
    /// pane's); `next`: when the next one left is, for the caller's timer.
    public mutating func resolve(turns: [Turn], now: Date)
        -> (bound: [Binding], unbound: [(session: String, panes: Int)], next: Date?) {
        let turns = turns.filter(open)
        var bound: [Binding] = [], unbound: [(session: String, panes: Int)] = [], next: Date?
        for (sid, p) in pending {
            let matches = turns.compactMap { t in matchingStart(p, turn: t).map { (turn: t, start: $0) } }
            let over = matches.map(\.turn.at).reduce(p.latestStart, max).addingTimeInterval(window)
            // (A timer set for `over` may fire a hair early.)
            guard now.addingTimeInterval(0.01) >= over else {
                next = min(next ?? over, over)
                continue
            }
            pending[sid] = nil
            guard matches.count == 1, let (t, start) = matches.first,
                  Set(starts.filter { matchesTurn($0.time, turn: t) }.map(\.session)) == [sid] else {
                unbound.append((sid, matches.count))
                continue
            }
            // A hook delivered after the matched start may have been sent for an older turn.
            let events = p.hooks[start...].filter {
                $0.time.isAfter(t.clearedAt) && $0.time.occurredAt.timeIntervalSince(t.at) >= -window
            }.map(\.event)
            bound.append(Binding(session: sid, pane: t.pane, turnAt: t.at, since: p.hooks[start].time.occurredAt, events: events))
        }
        return (bound, unbound, next)
    }

    private func open(_ t: Turn) -> Bool {
        (t.clearedAt.map { t.at > $0 } ?? true)
            && (t.claimedAt.map { abs($0.timeIntervalSince(t.at)) > window } ?? true)
    }

    private func startsTurn(_ event: HookEvent) -> Bool {
        !event.isSubagent && (event.kind == .sessionStart || event.kind == .userPromptSubmit)
    }

    private func matchesTurn(_ time: HookTime, turn: Turn) -> Bool {
        time.isAfter(turn.clearedAt) && abs(time.occurredAt.timeIntervalSince(turn.at)) <= window
            && (time.receivedAt.map { abs($0.timeIntervalSince(turn.at)) <= window } ?? true)
    }

    private func matchingStart(_ p: Pending, turn: Turn) -> Int? {
        p.hooks.firstIndex { startsTurn($0.event) && matchesTurn($0.time, turn: turn) }
    }
}
