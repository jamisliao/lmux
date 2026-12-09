import Foundation

/// A stable digest key, empty for a missing or relative working directory.
public func canonicalDigestCwd(_ raw: String) -> String {
    guard raw.hasPrefix("/") else { return "" }
    let url = URL(fileURLWithPath: raw).standardizedFileURL
    // Resolve the existing prefix even when the leaf directory has since been deleted.
    var prefix = url
    var suffix: [String] = []
    while prefix.path != "/", !FileManager.default.fileExists(atPath: prefix.path) {
        suffix.append(prefix.lastPathComponent)
        prefix.deleteLastPathComponent()
    }
    return suffix.reversed().reduce(prefix.resolvingSymlinksInPath()) { $0.appendingPathComponent($1) }.path
}

public struct WorkspaceDigestChunk: Sendable, Equatable, Identifiable {
    public let id: Int64
    public let sessionID: String
    public let cwd: String
    public let startTurn: Int
    public let endTurn: Int
    public let startTimestamp: Date
    public let endTimestamp: Date
    public let summary: String
    public let createdAt: Date

    public init(id: Int64, sessionID: String, cwd: String, startTurn: Int, endTurn: Int,
                startTimestamp: Date, endTimestamp: Date, summary: String, createdAt: Date) {
        self.id = id
        self.sessionID = sessionID
        self.cwd = cwd
        self.startTurn = startTurn
        self.endTurn = endTurn
        self.startTimestamp = startTimestamp
        self.endTimestamp = endTimestamp
        self.summary = summary
        self.createdAt = createdAt
    }
}

public struct WorkspaceDigestSnapshot: Sendable, Equatable {
    public let cwd: String
    public let overview: String?
    public let latestChunkTimestamp: Date?
    public let updatedAt: Date?
    public let chunks: [WorkspaceDigestChunk]
    public let sourceRevision: Int64
    public let nextExpiry: Date?

    public init(cwd: String, overview: String? = nil, latestChunkTimestamp: Date? = nil, updatedAt: Date? = nil,
                chunks: [WorkspaceDigestChunk] = [], sourceRevision: Int64 = 0, nextExpiry: Date? = nil) {
        self.cwd = cwd
        self.overview = overview
        self.latestChunkTimestamp = latestChunkTimestamp
        self.updatedAt = updatedAt
        self.chunks = chunks
        self.sourceRevision = sourceRevision
        self.nextExpiry = nextExpiry
    }

    public var overviewWorkKey: DigestOverviewKey { DigestOverviewKey(cwd: cwd, sourceRevision: sourceRevision) }
}

public struct DigestTurnInput: Sendable, Equatable {
    public let turn: Int
    public let prompt: String
    public let reply: String
    public let timestamp: Date?

    public init(turn: Int, prompt: String, reply: String, timestamp: Date?) {
        self.turn = turn
        self.prompt = prompt
        self.reply = reply
        self.timestamp = timestamp
    }
}

public struct PendingDigestBatch: Sendable, Equatable {
    public let sessionID: String
    public let cwd: String
    public let startTurn: Int
    public let endTurn: Int
    public let startTimestamp: Date
    public let endTimestamp: Date
    public let turns: [DigestTurnInput]
    public let sourceGeneration: Int64

    public init(sessionID: String, cwd: String, startTurn: Int, endTurn: Int,
                startTimestamp: Date, endTimestamp: Date, turns: [DigestTurnInput], sourceGeneration: Int64 = 0) {
        self.sessionID = sessionID
        self.cwd = cwd
        self.startTurn = startTurn
        self.endTurn = endTurn
        self.startTimestamp = startTimestamp
        self.endTimestamp = endTimestamp
        self.turns = turns
        self.sourceGeneration = sourceGeneration
    }

    public var key: DigestBatchKey {
        DigestBatchKey(sessionID: sessionID, sourceGeneration: sourceGeneration, startTurn: startTurn, endTurn: endTurn)
    }
}

public struct DigestBatchKey: Sendable, Hashable {
    public let sessionID: String
    public let sourceGeneration: Int64
    public let startTurn: Int
    public let endTurn: Int

    public init(sessionID: String, sourceGeneration: Int64, startTurn: Int, endTurn: Int) {
        self.sessionID = sessionID
        self.sourceGeneration = sourceGeneration
        self.startTurn = startTurn
        self.endTurn = endTurn
    }
}

public struct DigestOverviewKey: Sendable, Hashable {
    public let cwd: String
    public let sourceRevision: Int64

    public init(cwd: String, sourceRevision: Int64) {
        self.cwd = canonicalDigestCwd(cwd)
        self.sourceRevision = sourceRevision
    }
}

public struct DigestInvalidation: Sendable, Equatable, Identifiable {
    public let id: Int64
    public let sessionID: String
    public let path: String?
    public let cwds: Set<String>

    public init(id: Int64, sessionID: String, path: String?, cwds: Set<String>) {
        self.id = id
        self.sessionID = sessionID
        self.path = path
        self.cwds = cwds
    }
}

/// The transcript identity and effective turn order captured before sending a rewind key.
public struct DigestTranscriptBaseline: Sendable, Equatable {
    public let path: String
    public let turnUUIDs: [String]

    public init(path: String, turnUUIDs: [String]) {
        self.path = path
        self.turnUUIDs = turnUUIDs
    }
}

public enum AskTranscriptAccess: Sendable, Equatable {
    case blocked
    /// Effective turns are safe to read. Whole-file titles and pane tool arguments lack branch provenance.
    case effectiveTurnsOnly
    case unrestricted
}

extension SessionIndex {
    static let digestWindow: TimeInterval = 3 * 60 * 60

    static let digestSchema = """
    CREATE TABLE IF NOT EXISTS session_digest_chunks(
      id INTEGER PRIMARY KEY,
      session_id TEXT NOT NULL,
      cwd TEXT NOT NULL,
      start_turn INTEGER NOT NULL,
      end_turn INTEGER NOT NULL,
      start_ts REAL NOT NULL,
      end_ts REAL NOT NULL,
      summary TEXT NOT NULL,
      created_at REAL NOT NULL,
      UNIQUE(session_id, start_turn, end_turn)
    );
    CREATE INDEX IF NOT EXISTS idx_digest_chunks_cwd_time ON session_digest_chunks(cwd, end_ts DESC);
    CREATE INDEX IF NOT EXISTS idx_digest_chunks_session ON session_digest_chunks(session_id, end_turn);
    CREATE TABLE IF NOT EXISTS workspace_digest_cache(
      cwd TEXT PRIMARY KEY,
      overview TEXT NOT NULL,
      source_revision INTEGER NOT NULL,
      earliest_input_end REAL NOT NULL,
      latest_chunk_ts REAL NOT NULL,
      updated_at REAL NOT NULL
    );
    CREATE TABLE IF NOT EXISTS digest_session_generations(
      session_id TEXT PRIMARY KEY,
      generation INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS digest_workspace_revisions(
      cwd TEXT PRIMARY KEY,
      revision INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS digest_invalidations(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id TEXT NOT NULL,
      path TEXT,
      cwds BLOB NOT NULL
    );
    CREATE TABLE IF NOT EXISTS digest_transcript_tombstones(
      session_id TEXT NOT NULL,
      path TEXT NOT NULL,
      PRIMARY KEY(session_id, path)
    );
    CREATE TABLE IF NOT EXISTS digest_rewinds(
      session_id TEXT NOT NULL,
      generation INTEGER NOT NULL,
      path TEXT,
      target_uuid TEXT NOT NULL,
      forbidden_turns BLOB,
      PRIMARY KEY(session_id, generation)
    );
    CREATE TABLE IF NOT EXISTS digest_ask_branch_restrictions(
      session_id TEXT NOT NULL,
      path TEXT NOT NULL,
      PRIMARY KEY(session_id, path)
    );
    """
}
