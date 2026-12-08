import Foundation

public struct StatusLinePayload: Sendable, Equatable, Decodable {
    public struct ModelInfo: Sendable, Equatable, Decodable {
        public var id: String?
        public var displayName: String?

        enum CodingKeys: String, CodingKey {
            case id
            case displayName = "display_name"
        }

        public init(id: String? = nil, displayName: String? = nil) {
            self.id = id
            self.displayName = displayName
        }
    }

    public struct CurrentUsage: Sendable, Equatable, Decodable {
        public var inputTokens: Int?
        public var outputTokens: Int?
        public var cacheCreationInputTokens: Int?
        public var cacheReadInputTokens: Int?

        enum CodingKeys: String, CodingKey {
            case inputTokens = "input_tokens"
            case outputTokens = "output_tokens"
            case cacheCreationInputTokens = "cache_creation_input_tokens"
            case cacheReadInputTokens = "cache_read_input_tokens"
        }

        public init(inputTokens: Int? = nil, outputTokens: Int? = nil,
                    cacheCreationInputTokens: Int? = nil, cacheReadInputTokens: Int? = nil) {
            self.inputTokens = inputTokens
            self.outputTokens = outputTokens
            self.cacheCreationInputTokens = cacheCreationInputTokens
            self.cacheReadInputTokens = cacheReadInputTokens
        }
    }

    public struct ContextWindowInfo: Sendable, Equatable, Decodable {
        public var contextWindowSize: Int?
        public var totalInputTokens: Int?
        public var totalOutputTokens: Int?
        public var currentUsage: CurrentUsage?
        public var usedPercentage: Double?
        public var remainingPercentage: Double?

        enum CodingKeys: String, CodingKey {
            case contextWindowSize = "context_window_size"
            case totalInputTokens = "total_input_tokens"
            case totalOutputTokens = "total_output_tokens"
            case currentUsage = "current_usage"
            case usedPercentage = "used_percentage"
            case remainingPercentage = "remaining_percentage"
        }

        public init(contextWindowSize: Int? = nil, totalInputTokens: Int? = nil, totalOutputTokens: Int? = nil,
                    currentUsage: CurrentUsage? = nil, usedPercentage: Double? = nil, remainingPercentage: Double? = nil) {
            self.contextWindowSize = contextWindowSize
            self.totalInputTokens = totalInputTokens
            self.totalOutputTokens = totalOutputTokens
            self.currentUsage = currentUsage
            self.usedPercentage = usedPercentage
            self.remainingPercentage = remainingPercentage
        }
    }

    public struct CostInfo: Sendable, Equatable, Decodable {
        public var totalCostUSD: Double?
        public var totalDurationMs: Int?
        public var totalApiDurationMs: Int?
        public var totalLinesAdded: Int?
        public var totalLinesRemoved: Int?

        enum CodingKeys: String, CodingKey {
            case totalCostUSD = "total_cost_usd"
            case totalDurationMs = "total_duration_ms"
            case totalApiDurationMs = "total_api_duration_ms"
            case totalLinesAdded = "total_lines_added"
            case totalLinesRemoved = "total_lines_removed"
        }

        public init(totalCostUSD: Double? = nil, totalDurationMs: Int? = nil, totalApiDurationMs: Int? = nil,
                    totalLinesAdded: Int? = nil, totalLinesRemoved: Int? = nil) {
            self.totalCostUSD = totalCostUSD
            self.totalDurationMs = totalDurationMs
            self.totalApiDurationMs = totalApiDurationMs
            self.totalLinesAdded = totalLinesAdded
            self.totalLinesRemoved = totalLinesRemoved
        }
    }

    public struct RateLimitWindow: Sendable, Equatable, Decodable {
        public var usedPercentage: Double?
        public var resetsAt: Double?

        enum CodingKeys: String, CodingKey {
            case usedPercentage = "used_percentage"
            case resetsAt = "resets_at"
        }

        public init(usedPercentage: Double? = nil, resetsAt: Double? = nil) {
            self.usedPercentage = usedPercentage
            self.resetsAt = resetsAt
        }
    }

    public struct RateLimitsInfo: Sendable, Equatable, Decodable {
        public var fiveHour: RateLimitWindow?
        public var sevenDay: RateLimitWindow?

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }

        public init(fiveHour: RateLimitWindow? = nil, sevenDay: RateLimitWindow? = nil) {
            self.fiveHour = fiveHour
            self.sevenDay = sevenDay
        }
    }

    public struct WorkspaceInfo: Sendable, Equatable, Decodable {
        public var currentDir: String?
        public var projectDir: String?
        public var addedDirs: [String]?
        public var gitWorktree: String?

        enum CodingKeys: String, CodingKey {
            case currentDir = "current_dir"
            case projectDir = "project_dir"
            case addedDirs = "added_dirs"
            case gitWorktree = "git_worktree"
        }

        public init(currentDir: String? = nil, projectDir: String? = nil, addedDirs: [String]? = nil, gitWorktree: String? = nil) {
            self.currentDir = currentDir
            self.projectDir = projectDir
            self.addedDirs = addedDirs
            self.gitWorktree = gitWorktree
        }
    }

    public struct WorktreeInfo: Sendable, Equatable, Decodable {
        public var name: String?
        public var path: String?
        public var branch: String?

        public init(name: String? = nil, path: String? = nil, branch: String? = nil) {
            self.name = name
            self.path = path
            self.branch = branch
        }
    }

    public struct PromptCacheInfo: Sendable, Equatable, Decodable {
        public var warm: Bool?
        public var cachingObserved: Bool?
        public var ttl: String?
        public var expiresAt: Double?
        public var hitRatio: Double?

        enum CodingKeys: String, CodingKey {
            case warm
            case cachingObserved = "caching_observed"
            case ttl
            case expiresAt = "expires_at"
            case hitRatio = "hit_ratio"
        }

        public init(warm: Bool? = nil, cachingObserved: Bool? = nil, ttl: String? = nil,
                    expiresAt: Double? = nil, hitRatio: Double? = nil) {
            self.warm = warm
            self.cachingObserved = cachingObserved
            self.ttl = ttl
            self.expiresAt = expiresAt
            self.hitRatio = hitRatio
        }
    }

    public struct EffortInfo: Sendable, Equatable, Decodable {
        public var level: String?

        public init(level: String? = nil) {
            self.level = level
        }
    }

    public var sessionID: String?
    public var sessionName: String?
    public var effort: EffortInfo?
    public var transcriptPath: String?
    public var cwd: String?
    public var model: ModelInfo?
    public var contextWindow: ContextWindowInfo?
    public var cost: CostInfo?
    public var rateLimits: RateLimitsInfo?
    public var workspace: WorkspaceInfo?
    public var worktree: WorktreeInfo?
    public var promptCache: PromptCacheInfo?

    enum CodingKeys: String, CodingKey {
        case sessionID = "session_id"
        case sessionName = "session_name"
        case effort
        case transcriptPath = "transcript_path"
        case cwd
        case model
        case contextWindow = "context_window"
        case cost
        case rateLimits = "rate_limits"
        case workspace
        case worktree
        case promptCache = "prompt_cache"
    }

    public init(sessionID: String? = nil, sessionName: String? = nil, effort: EffortInfo? = nil,
                transcriptPath: String? = nil, cwd: String? = nil,
                model: ModelInfo? = nil, contextWindow: ContextWindowInfo? = nil,
                cost: CostInfo? = nil, rateLimits: RateLimitsInfo? = nil,
                workspace: WorkspaceInfo? = nil, worktree: WorktreeInfo? = nil,
                promptCache: PromptCacheInfo? = nil) {
        self.sessionID = sessionID
        self.sessionName = sessionName
        self.effort = effort
        self.transcriptPath = transcriptPath
        self.cwd = cwd
        self.model = model
        self.contextWindow = contextWindow
        self.cost = cost
        self.rateLimits = rateLimits
        self.workspace = workspace
        self.worktree = worktree
        self.promptCache = promptCache
    }
}

public struct StatusLineMessage: Sendable, Equatable {
    public static let maxLineBytes = 512 * 1024

    public enum ParseError: Error, Equatable {
        case tooLarge
        case notJSONObject
        case invalidType
        case missingPane
        case missingStatusLine
    }

    private struct WireEnvelope: Decodable {
        var type: String?
        var pane: String?
        var token: String?
        var sent_ns: UInt64?
        var ppid: Int32?
        var ppgid: Int32?
        var pgroups: [Int32]?
        var statusline: StatusLinePayload?
    }

    public var paneID: String
    public var token: String?
    public var sentAtNanos: UInt64
    public var receivedAtNanos: UInt64
    public var origin: HookClient.Origin?
    public var payload: StatusLinePayload

    public init(paneID: String, token: String? = nil, sentAtNanos: UInt64 = 0,
                receivedAtNanos: UInt64 = 0, origin: HookClient.Origin? = nil,
                payload: StatusLinePayload) {
        self.paneID = paneID
        self.token = token
        self.sentAtNanos = sentAtNanos
        self.receivedAtNanos = receivedAtNanos
        self.origin = origin
        self.payload = payload
    }

    public static func parse(line: Data) throws -> StatusLineMessage {
        guard line.count <= maxLineBytes else { throw ParseError.tooLarge }
        let env: WireEnvelope
        do {
            env = try JSONDecoder().decode(WireEnvelope.self, from: line)
        } catch {
            throw ParseError.notJSONObject
        }
        guard env.type == "statusline" else { throw ParseError.invalidType }
        guard let pane = env.pane, !pane.isEmpty else { throw ParseError.missingPane }
        guard let payload = env.statusline else { throw ParseError.missingStatusLine }
        let origin: HookClient.Origin? = (env.ppid ?? 0) > 0
            ? HookClient.Origin(pid: env.ppid!, pgid: env.ppgid ?? 0, ancestorGroups: env.pgroups ?? [])
            : nil
        return StatusLineMessage(
            paneID: pane,
            token: env.token,
            sentAtNanos: env.sent_ns ?? 0,
            origin: origin,
            payload: payload
        )
    }
}
