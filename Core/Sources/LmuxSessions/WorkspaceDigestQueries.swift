import Foundation

extension SessionIndex {
    public func pendingDigestBatches(limit: Int = 1, minBatchTurns: Int = 4, idleMinTurns: Int = 2,
                                     idleSeconds: TimeInterval = 60, excluding: Set<DigestBatchKey> = [],
                                     now: Date = Date()) throws -> [PendingDigestBatch] {
        guard limit > 0 else { return [] }
        let batchSize = min(max(minBatchTurns, 1), 4)
        let idleThreshold = min(max(idleMinTurns, 1), batchSize)
        let cutoff = now.addingTimeInterval(-Self.digestWindow)
        // Joining source text and generations in a single statement pins one WAL snapshot,
        // even if the helper commits while the cursor is delivering rows.
        let query = try db.prepare("""
            SELECT s.id, s.cwd, s.updated, COALESCE(g.generation, 0),
                   CAST(t.turn AS INTEGER), t.prompt, t.reply, t.ts
            FROM turns_fts t
            JOIN sessions s ON s.id=t.session_id
            LEFT JOIN digest_session_generations g ON g.session_id=s.id
            WHERE s.hidden=0 AND s.missing=0 AND s.file_size>=0 AND s.cwd LIKE '/%'
              AND COALESCE((julianday(t.ts) - 2440587.5) * 86400, s.updated, ?) >= ?
              AND NOT EXISTS(SELECT 1 FROM digest_rewinds r WHERE r.session_id=s.id)
              AND NOT EXISTS(
                SELECT 1 FROM session_digest_chunks c
                WHERE c.session_id=s.id AND CAST(t.turn AS INTEGER) BETWEEN c.start_turn AND c.end_turn
              )
            ORDER BY s.id, CAST(t.turn AS INTEGER)
            """)
        // SQLite's Julian day projection has millisecond precision. Use a slightly wider
        // prefilter and apply the exact boundary after parsing the original ISO timestamp.
        try query.bind([now.timeIntervalSince1970, cutoff.timeIntervalSince1970 - 0.01])
        var results: [PendingDigestBatch] = []
        var turns: [DigestTurnInput] = []
        var sessionID = ""
        var cwd = ""
        var updated = now
        var generation: Int64 = 0

        func finishBatch() {
            defer { turns.removeAll(keepingCapacity: true) }
            let threshold = now.timeIntervalSince(updated) > idleSeconds ? idleThreshold : batchSize
            guard !cwd.isEmpty, turns.count >= threshold, let first = turns.first, let last = turns.last else { return }
            let start = first.timestamp ?? updated
            let end = turns.lazy.map { $0.timestamp ?? updated }.max() ?? start
            let batch = PendingDigestBatch(sessionID: sessionID, cwd: cwd, startTurn: first.turn, endTurn: last.turn,
                                           startTimestamp: start, endTimestamp: end, turns: turns,
                                           sourceGeneration: generation)
            guard !excluding.contains(batch.key) else { return }
            let order = (batch.startTimestamp, batch.sessionID, batch.startTurn)
            let insertion = results.firstIndex { order < ($0.startTimestamp, $0.sessionID, $0.startTurn) }
                ?? results.endIndex
            guard insertion < limit else { return }
            results.insert(batch, at: insertion)
            if results.count > limit { results.removeLast() }
        }

        while try query.step() {
            let id = query.string(0) ?? ""
            if id != sessionID {
                finishBatch()
                sessionID = id
                cwd = canonicalDigestCwd(query.string(1) ?? "")
                updated = query.optDouble(2).map(Date.init(timeIntervalSince1970:)) ?? now
                generation = Int64(query.int(3))
            }
            let turn = query.int(4)
            let timestamp = Self.parseDate(query.string(7))
            guard (timestamp ?? updated) > cutoff else { continue }
            if let last = turns.last, last.turn + 1 != turn { finishBatch() }
            turns.append(DigestTurnInput(turn: turn, prompt: query.string(5) ?? "", reply: query.string(6) ?? "",
                                         timestamp: timestamp))
            if turns.count == batchSize { finishBatch() }
        }
        finishBatch()
        return results
    }

    @discardableResult
    public func saveDigestChunk(batch: PendingDigestBatch, summary: String, now: Date) throws -> Bool {
        let cwd = canonicalDigestCwd(batch.cwd)
        guard !cwd.isEmpty, !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              batch.startTurn > 0, batch.startTurn <= batch.endTurn, batch.endTurn - batch.startTurn < 4,
              batch.endTimestamp > now.addingTimeInterval(-Self.digestWindow) else { return false }
        return try db.transaction {
            let source = try db.prepare("""
                SELECT s.cwd, COALESCE(g.generation, 0)
                FROM sessions s LEFT JOIN digest_session_generations g ON g.session_id=s.id
                WHERE s.id=? AND s.hidden=0 AND s.missing=0 AND s.file_size>=0 AND s.turn_count>=?
                  AND NOT EXISTS(SELECT 1 FROM digest_rewinds r WHERE r.session_id=s.id)
                """)
            try source.bind([batch.sessionID, batch.endTurn])
            guard try source.step(), canonicalDigestCwd(source.string(0) ?? "") == cwd,
                  Int64(source.int(1)) == batch.sourceGeneration else { return false }
            try db.run("""
                INSERT INTO session_digest_chunks(session_id,cwd,start_turn,end_turn,start_ts,end_ts,summary,created_at)
                SELECT ?,?,?,?,?,?,?,?
                WHERE NOT EXISTS(
                  SELECT 1 FROM session_digest_chunks WHERE session_id=? AND end_turn>=? AND start_turn<=?
                )
                """, [batch.sessionID, cwd, batch.startTurn, batch.endTurn, batch.startTimestamp.timeIntervalSince1970,
                      batch.endTimestamp.timeIntervalSince1970, summary, now.timeIntervalSince1970,
                      batch.sessionID, batch.startTurn, batch.endTurn])
            guard db.changes != 0 else { return false }
            try advanceDigestRevision(cwd)
            return true
        }
    }

    public func pendingWorkspaceOverviews(limit: Int = 1, excluding: Set<DigestOverviewKey> = [],
                                          now: Date = Date()) throws -> [WorkspaceDigestSnapshot] {
        guard limit > 0 else { return [] }
        return try db.readTransaction {
            let cutoff = now.addingTimeInterval(-Self.digestWindow).timeIntervalSince1970
            let query = try db.prepare("""
                SELECT c.cwd, r.revision
                FROM session_digest_chunks c
                JOIN digest_workspace_revisions r ON r.cwd=c.cwd
                LEFT JOIN workspace_digest_cache w ON w.cwd=c.cwd
                WHERE c.end_ts>? AND (w.cwd IS NULL OR w.source_revision<>r.revision OR w.earliest_input_end<=?)
                GROUP BY c.cwd, r.revision
                ORDER BY MIN(c.end_ts), c.cwd
                """)
            try query.bind([cutoff, cutoff])
            var inputs: [WorkspaceDigestSnapshot] = []
            while inputs.count < limit, try query.step() {
                guard let cwd = query.string(0) else { continue }
                let key = DigestOverviewKey(cwd: cwd, sourceRevision: Int64(query.int(1)))
                if !excluding.contains(key) {
                    inputs.append(try workspaceDigestSnapshot(cwd: cwd, windowSeconds: Self.digestWindow, now: now))
                }
            }
            return inputs
        }
    }

    @discardableResult
    public func saveWorkspaceOverview(cwd raw: String, overview: String, sourceRevision: Int64, earliestInputEnd: Date,
                                      latestInputEnd: Date, now: Date) throws -> Bool {
        let cwd = canonicalDigestCwd(raw)
        guard !cwd.isEmpty, !overview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              earliestInputEnd <= latestInputEnd,
              earliestInputEnd > now.addingTimeInterval(-Self.digestWindow) else { return false }
        return try db.transaction {
            let earliest = earliestInputEnd.timeIntervalSince1970
            let latest = latestInputEnd.timeIntervalSince1970
            try db.run("""
                INSERT INTO workspace_digest_cache(cwd,overview,source_revision,earliest_input_end,latest_chunk_ts,updated_at)
                SELECT ?,?,?,?,?,?
                WHERE EXISTS(SELECT 1 FROM digest_workspace_revisions WHERE cwd=? AND revision=?)
                  AND EXISTS(SELECT 1 FROM session_digest_chunks WHERE cwd=? AND end_ts=?)
                  AND EXISTS(SELECT 1 FROM session_digest_chunks WHERE cwd=? AND end_ts=?)
                ON CONFLICT(cwd) DO UPDATE SET overview=excluded.overview, source_revision=excluded.source_revision,
                  earliest_input_end=excluded.earliest_input_end, latest_chunk_ts=excluded.latest_chunk_ts,
                  updated_at=excluded.updated_at
                """, [cwd, overview, sourceRevision, earliest, latest, now.timeIntervalSince1970,
                      cwd, sourceRevision, cwd, earliest, cwd, latest])
            return db.changes != 0
        }
    }

    public func recentWorkspaceDigest(cwd raw: String, windowSeconds: TimeInterval = 10_800,
                                      now: Date = Date()) throws -> WorkspaceDigestSnapshot {
        let cwd = canonicalDigestCwd(raw)
        guard !cwd.isEmpty, windowSeconds > 0 else { return WorkspaceDigestSnapshot(cwd: cwd) }
        return try db.readTransaction {
            try workspaceDigestSnapshot(cwd: cwd, windowSeconds: windowSeconds, now: now)
        }
    }

    private func workspaceDigestSnapshot(cwd: String, windowSeconds: TimeInterval, now: Date) throws -> WorkspaceDigestSnapshot {
        let cutoff = now.addingTimeInterval(-windowSeconds).timeIntervalSince1970
        let query = try db.prepare("""
            SELECT id, session_id, start_turn, end_turn, start_ts, end_ts, summary, created_at
            FROM session_digest_chunks WHERE cwd=? AND end_ts>?
            ORDER BY end_ts, start_ts, session_id, start_turn
            """)
        try query.bind([cwd, cutoff])
        var chunks: [WorkspaceDigestChunk] = []
        while try query.step() {
            chunks.append(WorkspaceDigestChunk(id: Int64(query.int(0)), sessionID: query.string(1) ?? "", cwd: cwd,
                                               startTurn: query.int(2), endTurn: query.int(3),
                                               startTimestamp: Date(timeIntervalSince1970: query.double(4)),
                                               endTimestamp: Date(timeIntervalSince1970: query.double(5)),
                                               summary: query.string(6) ?? "", createdAt: Date(timeIntervalSince1970: query.double(7))))
        }
        let meta = try db.prepare("""
            SELECT r.revision, w.overview, w.updated_at, w.earliest_input_end
            FROM digest_workspace_revisions r
            LEFT JOIN workspace_digest_cache w ON w.cwd=r.cwd AND w.earliest_input_end>?
            WHERE r.cwd=?
            """)
        let overviewWindow = min(Self.digestWindow, windowSeconds)
        try meta.bind([now.addingTimeInterval(-overviewWindow).timeIntervalSince1970, cwd])
        let hasMeta = try meta.step()
        let overviewExpiry = meta.optDouble(3).map { Date(timeIntervalSince1970: $0 + overviewWindow) }
        let chunkExpiry = chunks.first?.endTimestamp.addingTimeInterval(windowSeconds)
        let nextExpiry = [overviewExpiry, chunkExpiry].compactMap { $0 }.min()
        return WorkspaceDigestSnapshot(cwd: cwd, overview: meta.string(1), latestChunkTimestamp: chunks.last?.endTimestamp,
                                       updatedAt: meta.optDouble(2).map(Date.init(timeIntervalSince1970:)),
                                       chunks: chunks, sourceRevision: hasMeta ? Int64(meta.int(0)) : 0, nextExpiry: nextExpiry)
    }

    func advanceDigestRevision(_ cwd: String) throws {
        try db.run("""
            INSERT INTO digest_workspace_revisions(cwd,revision) VALUES(?,1)
            ON CONFLICT(cwd) DO UPDATE SET revision=revision+1
            """, [cwd])
    }
}
