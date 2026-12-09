# ask-context-ai-digest Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a background local Apple Intelligence (`FoundationModels`) conversation digest pipeline cached in `sessions.db`, replace the Right Inspector "變更 (Diff)" tab with a zero-latency "脈絡摘要" (`脈絡`) tab, make footer Git stats read-only, and surface the cached workspace overview + expandable timeline in the Ask panel.

**Architecture:** `HistoryStore` remains the sole owner of non-thread-safe `SessionIndex` (`sessions.db`) via its serial `queue`. A single serial actor `WorkspaceDigestCoordinator` fetches pending turn batches through `HistoryStore`, runs plain-text `LocalDigestModel` inference **outside** `HistoryStore.queue` (max 150 tokens, 12s timeout), and writes timestamped `session_digest_chunks` + 3-hour canonical-`cwd` `workspace_digest_cache` back through `HistoryStore` (re-verifying `hidden = 0` inside `queue` to prevent mid-inference privacy resurrection). Both `InspectorDigestView` (via `AppModel.workspaceDigest`) and `AskContextBuilder` / `AskContextCardView` read only cached SQLite snapshots with zero inference on UI open.

**Tech Stack:** Swift 6 / SwiftUI / AppKit, SQLite3 (FTS5 + WAL + `secure_delete=ON`), macOS 26+ `FoundationModels` (isolated behind `#if canImport(FoundationModels)` and `@available(macOS 26, *)`), `swift test --package-path Core`, `App/scripts/apptest.sh`.

## Global Constraints

- Deployment target remains `.macOS(.v14)`; all `FoundationModels` imports/APIs MUST be guarded by `#if canImport(FoundationModels)` and `@available(macOS 26, *)`.
- `SessionIndex` is NOT thread-safe and MUST only be touched on `HistoryStore.queue`; model inference MUST NEVER run inside `HistoryStore.queue`.
- Every `cwd` written to or queried from digest tables MUST be canonicalized via `canonicalDigestCwd(_:)` (`standardizedFileURL.resolvingSymlinksInPath().path`, stripping non-root trailing `/`).
- Only visible sessions (`sessions.hidden = 0`) may be digested; `purgeCopies(_:)`, `moveToTrash(_:)`, and `setHidden(_:_:)` MUST cascade-delete chunks by `session_id` and invalidate affected `cwd` cache within a single SQLite transaction (and before `PRAGMA wal_checkpoint(TRUNCATE)` in `purgeCopies`).
- `saveDigestChunk(...)` MUST re-verify that `session_id` still exists with `hidden = 0` before inserting so a session hidden/deleted during in-flight inference cannot resurrect private content.
- `lmux-apptest` and benchmark runs MUST inject `UnavailableDigestModel` or a deterministic mock — never invoke the real system Apple Intelligence model.
- No manual UI settings toggle is added.
- Legacy persisted `inspectorTab == "diff"` MUST safely fall back to `.preview`.

## Quality Principles

**Testing:** Tests verify behavior (return values, state changes, responses), not wiring.
If the main assertion is `toHaveBeenCalledWith`, rewrite to assert on the function's output.

**Code:** No single new file exceeds ~300 lines. If it grows past that, split into focused sub-modules.

---

### Task 1: Core SQLite Digest Schema, Canonicalization & Cleanup in `LmuxSessions`

**Files:**
- Create: `Core/Sources/LmuxSessions/WorkspaceDigest.swift`
- Modify: `Core/Sources/LmuxSessions/SessionIndex.swift:153-188,688-695,794-854`
- Test: `Core/Tests/LmuxSessionsTests/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `SessionIndex`, `SQLiteDB` (`Core/Sources/LmuxSessions/SQLite.swift`)
- Produces:
  - `public func canonicalDigestCwd(_ raw: String) -> String`
  - `public struct WorkspaceDigestChunk: Sendable, Equatable, Identifiable { public let id: Int64; public let sessionID: String; public let cwd: String; public let startTurn: Int; public let endTurn: Int; public let startTimestamp: Date; public let endTimestamp: Date; public let summary: String; public let createdAt: Date }`
  - `public struct WorkspaceDigestSnapshot: Sendable, Equatable { public let cwd: String; public let overview: String?; public let latestChunkTimestamp: Date?; public let updatedAt: Date?; public let chunks: [WorkspaceDigestChunk] }`
  - `public struct DigestTurnInput: Sendable, Equatable { public let turn: Int; public let prompt: String; public let reply: String; public let timestamp: Date? }`
  - `public struct PendingDigestBatch: Sendable, Equatable { public let sessionID: String; public let cwd: String; public let startTurn: Int; public let endTurn: Int; public let startTimestamp: Date; public let endTimestamp: Date; public let turns: [DigestTurnInput] }`
  - `SessionIndex.pendingDigestBatches(limit: Int = 1, minBatchTurns: Int = 4, idleMinTurns: Int = 2, idleSeconds: TimeInterval = 60, now: Date = Date()) throws -> [PendingDigestBatch]`
  - `@discardableResult SessionIndex.saveDigestChunk(sessionID:cwd:startTurn:endTurn:startTimestamp:endTimestamp:summary:createdAt:) throws -> Bool` (returns `false` without inserting if `session_id` no longer exists or has `hidden != 0`)
  - `SessionIndex.saveWorkspaceOverview(cwd:overview:latestChunkTimestamp:updatedAt:) throws`
  - `SessionIndex.recentWorkspaceDigest(cwd:windowSeconds:now:) throws -> WorkspaceDigestSnapshot`

- [ ] **Step 1: Write failing unit tests in `Core/Tests/LmuxSessionsTests/WorkspaceDigestTests.swift`**

Cover:
1. `canonicalDigestCwd` normalizes symlink paths (`/tmp` vs `/private/tmp`) and strips trailing `/`.
2. Legacy DB migration: opening a pre-existing `sessions.db` created without digest tables seamlessly creates `session_digest_chunks` and `workspace_digest_cache`.
3. `pendingDigestBatches` triggers on >= 4 undigested turns, triggers on >= 2 turns when session is idle > 60s, ignores `hidden = 1` sessions, falls back to `sessions.updated` (or `now`) when `turns_fts.ts` is `NULL`, and excludes already-digested turns on subsequent calls.
4. `recentWorkspaceDigest(cwd:windowSeconds:10800:now:)` returns chunks across multiple sessions (simulating `/clear`) in chronological order within 3 hours, excludes chunks older than 3 hours and chunks from other `cwd`s, and returns cached `overview`.
5. `purgeCopies(_:)`, `moveToTrash(_:)`, and `setHidden(_:true)` cascade-delete `session_digest_chunks` for that `session_id` and invalidate `workspace_digest_cache` for that `cwd`.
6. Mid-inference privacy guard: `saveDigestChunk` returns `false` and does not insert if `session_id` was hidden or deleted before write.

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --package-path Core --filter WorkspaceDigestTests`
Expected: FAIL (types and methods not yet defined)

- [ ] **Step 3: Create `Core/Sources/LmuxSessions/WorkspaceDigest.swift` and extend `SessionIndex.swift`**

1. Add `session_digest_chunks` and `workspace_digest_cache` tables + `idx_digest_chunks_cwd_time` and `idx_digest_chunks_session` indexes to `SessionIndex.schema` (`CREATE TABLE/INDEX IF NOT EXISTS`).
2. Implement `canonicalDigestCwd`, `pendingDigestBatches`, `saveDigestChunk` (re-checking `SELECT 1 FROM sessions WHERE id=? AND hidden=0` inside transaction), `saveWorkspaceOverview`, `recentWorkspaceDigest`, and private helper `invalidateDigest(forSessionID:)` in `WorkspaceDigest.swift` (keep <= 280 lines).
3. Call `invalidateDigest(forSessionID: id)` inside the transaction in `purgeCopies(_:)` (before `PRAGMA wal_checkpoint(TRUNCATE)`), inside the transaction in `moveToTrash(_:)`, and wrap `setHidden(_:_:)` in a single `db.transaction` calling `invalidateDigest(forSessionID: id)` when `hidden == true`.

- [ ] **Step 4: Run Core tests to verify pass**

Run: `swift test --package-path Core --filter WorkspaceDigestTests && swift test --package-path Core`
Expected: PASS (0 failures)

- [ ] **Step 5: Commit**

```bash
git add Core/Sources/LmuxSessions/WorkspaceDigest.swift Core/Sources/LmuxSessions/SessionIndex.swift Core/Tests/LmuxSessionsTests/WorkspaceDigestTests.swift
git commit -m "feat(sessions): add workspace digest cache schema, queries, and privacy cleanup"
```

---

### Task 2: `LocalDigestModel` Protocol, Truncation/Sanitizer & `AppleIntelligenceDigestModel`

**Files:**
- Create: `App/Sources/LmuxUI/LocalDigestModel.swift`
- Create: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`
- Modify: `App/Sources/lmux-apptest/main.swift:90-100`

**Interfaces:**
- Consumes: `DigestTurnInput`, `WorkspaceDigestChunk` (`LmuxSessions`)
- Produces:
  - `public enum LocalDigestAvailability: Sendable, Equatable { case available, unsupportedOS, appleIntelligenceNotEnabled, modelNotReady, unavailable(String) }`
  - `public protocol LocalDigestModel: Sendable { var availability: LocalDigestAvailability { get }; func summarizeChunk(turns: [DigestTurnInput]) async throws -> String; func summarizeOverview(chunks: [WorkspaceDigestChunk]) async throws -> String }`
  - `public struct UnavailableDigestModel: LocalDigestModel`
  - `public struct AppleIntelligenceDigestModel: LocalDigestModel` (guarded with `#if canImport(FoundationModels)` and `@available(macOS 26, *)`, `maximumResponseTokens: 150`, 12s timeout)
  - `public enum DigestTextProcessor { static func formatTurnsPrompt(_ turns: [DigestTurnInput]) -> String; static func formatOverviewPrompt(_ chunks: [WorkspaceDigestChunk]) -> String; static func sanitize(_ raw: String, maxSentences: Int) -> String? }`

- [ ] **Step 1: Register `--workspace-digest` in `App/Sources/lmux-apptest/main.swift` and write failing tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test:
1. `DigestTextProcessor.formatTurnsPrompt` truncates long prompts (first 120 + last 60 chars) and replies (first 180 + last 120 chars).
2. `DigestTextProcessor.sanitize` strips outer quotes and control characters, clamps to 2 sentences for overview, and returns `nil` for empty, too-short (< 6 chars), or JSON-leak/garbage fragments (e.g. stray `}` / `"summary":`).
3. `UnavailableDigestModel` reports `.unsupportedOS` / non-available and throws when invoked.

- [ ] **Step 2: Run build to verify it fails**

Run: `swift build --package-path App`
Expected: FAIL (`LocalDigestModel` not defined)

- [ ] **Step 3: Implement `App/Sources/LmuxUI/LocalDigestModel.swift`**

Implement `LocalDigestAvailability`, `LocalDigestModel`, `UnavailableDigestModel`, `DigestTextProcessor`, and `AppleIntelligenceDigestModel` (with `#if canImport(FoundationModels)` + `@available(macOS 26, *)`, `SystemLanguageModel.default.availability` mapping, `LanguageModelSession`, `GenerationOptions(maximumResponseTokens: 150)`, and 12-second timeout race that cancels the session task on timeout). Keep file <= 250 lines.

- [ ] **Step 4: Run `--workspace-digest` apptest to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/LocalDigestModel.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift App/Sources/lmux-apptest/main.swift
git commit -m "feat(ui): add LocalDigestModel protocol, sanitizer, and FoundationModels implementation"
```

---

### Task 3: `HistoryStore` Thread-Safe Async Digest Bridge & Mutation Callbacks

**Files:**
- Modify: `App/Sources/LmuxUI/History.swift:140-225,260-320`
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `SessionIndex` digest methods (Task 1)
- Produces:
  - `HistoryStore.onDidRefresh: (@MainActor () -> Void)?`
  - `HistoryStore.onDidMutateSessions: (@MainActor () -> Void)?`
  - `HistoryStore.pendingDigestBatches(limit: Int = 1, now: Date = Date()) async -> [PendingDigestBatch]` (logs error & returns `[]` on SQLite failure)
  - `@discardableResult HistoryStore.saveDigestChunk(sessionID:cwd:startTurn:endTurn:startTimestamp:endTimestamp:summary:createdAt:) async -> Bool` (logs error & returns `false` on SQLite failure)
  - `HistoryStore.saveWorkspaceOverview(cwd:overview:latestChunkTimestamp:updatedAt:) async` (logs error & skips on SQLite failure)
  - `HistoryStore.recentWorkspaceDigest(cwd:windowSeconds:now:) async -> WorkspaceDigestSnapshot` (logs error & returns empty `WorkspaceDigestSnapshot(cwd: canonicalDigestCwd(cwd), ...)` on SQLite failure)

- [ ] **Step 1: Add failing behavior tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test:
1. Calling `recentWorkspaceDigest` and `saveDigestChunk` on a fresh `HistoryStore` (before `refreshNow()`) lazily opens `SessionIndex` on `HistoryStore.queue` and returns persisted chunks without crashing.
2. `refreshNow()` invokes `onDidRefresh`; `setHidden` / `purgeCopies` / `moveToTrash` invoke `onDidMutateSessions` and clear cached digest entries for that session.

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (missing `HistoryStore` digest methods/callbacks)

- [ ] **Step 3: Implement async digest bridge methods and callbacks in `App/Sources/LmuxUI/History.swift`**

Add a private `ensureIndex(box:db:root:archive:codex:)` helper used on `HistoryStore.queue`, implement the 4 async methods via `withCheckedContinuation` with explicit error logging and safe fallbacks, and fire `onDidRefresh` / `onDidMutateSessions` on `@MainActor`.

- [ ] **Step 4: Run `--workspace-digest` and `--history-isolation` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest && App/scripts/apptest.sh --history-isolation`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/History.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(history): expose thread-safe async workspace digest bridge on HistoryStore"
```

---

### Task 4: `WorkspaceDigestCoordinator` Background Incremental Scheduler

**Files:**
- Create: `App/Sources/LmuxUI/WorkspaceDigestCoordinator.swift`
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `HistoryStore` async bridge (Task 3), `LocalDigestModel` (Task 2)
- Produces:
  - `public actor WorkspaceDigestCoordinator`
  - `init(history: HistoryStore, model: any LocalDigestModel, isAppActive: @MainActor @Sendable @escaping () -> Bool = { true }, onDigestUpdated: @MainActor @Sendable @escaping (String) -> Void)`
  - `func start(intervalSeconds: TimeInterval = 120)`
  - `func stop()`
  - `func triggerNow()`
  - `func runOnePass(now: Date = Date()) async -> Bool`

- [ ] **Step 1: Add failing behavior tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Using a deterministic mock `LocalDigestModel`:
1. Happy path: `runOnePass()` summarizes pending turns into a chunk, updates 3h workspace overview, fires `onDigestUpdated(canonicalCwd)`, and a second `runOnePass()` returns `false` without re-invoking the model.
2. Cross-`/clear`: Two sessions in the same `cwd` produce sequential chunks and combined overview; a session in a different `cwd` does not mix in.
3. Error handling & partial failure:
   - Chunk stage unavailable / throws timeout / returns malformed text (`"{}"`) → skips writing chunk & overview, records poison-pill cooldown key `(sessionID, startTurn, endTurn)` so subsequent passes don't starve newer batches.
   - Overview stage fails/returns malformed text after chunk succeeded → chunk remains persisted, existing overview is NOT corrupted, and `onDigestUpdated(batch.cwd)` still fires.
4. Mid-inference privacy race: session hidden while `summarizeChunk` is suspended → `saveDigestChunk` returns `false`, skipping overview write and `onDigestUpdated`.
5. Non-blocking `HistoryStore.queue`: while mock `summarizeChunk` is paused on a continuation, a concurrent `history.recentWorkspaceDigest(...)` call completes immediately.

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (`WorkspaceDigestCoordinator` not defined)

- [ ] **Step 3: Implement `App/Sources/LmuxUI/WorkspaceDigestCoordinator.swift`**

Implement single serial `actor` (<= 220 lines):
1. Guard `model.availability == .available` and `await isAppActive()`.
2. Fetch `pendingDigestBatches(limit: 4, now: now)` via `HistoryStore`, pick the first batch not currently in in-memory failure cooldown (`failedBatchCooldown: [String: Date]`, e.g. 10 min TTL).
3. Run `model.summarizeChunk(turns:)` **outside** `HistoryStore.queue`, sanitize via `DigestTextProcessor.sanitize(..., maxSentences: 2)`; on error/nil, log, record cooldown, and return `false`.
4. Call `let saved = await history.saveDigestChunk(...)`; if `!saved` (hidden/deleted mid-inference), return `false`.
5. Read `recentWorkspaceDigest(cwd:windowSeconds:10800:now:)` via `HistoryStore`; wrap `model.summarizeOverview(chunks:)` in `do/catch` + `sanitize(..., maxSentences: 2)` so overview failure logs and preserves prior cache without aborting notification.
6. Notify `await onDigestUpdated(batch.cwd)`.

- [ ] **Step 4: Run `--workspace-digest` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/WorkspaceDigestCoordinator.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(ui): add WorkspaceDigestCoordinator serial background digest scheduler"
```

---

### Task 5: `InspectorDigestView` SwiftUI View & Display State Logic

**Files:**
- Create: `App/Sources/LmuxUI/InspectorDigestView.swift`
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `WorkspaceDigestSnapshot`, `WorkspaceDigestChunk` (Task 1), `LocalDigestAvailability` (Task 2), `LmuxTokens`
- Produces:
  - `public struct InspectorDigestView: View`
  - `public enum DisplayState: Equatable { case content(overview: String?, chunks: [WorkspaceDigestChunk]), empty, unavailable(title: String, detail: String) }`
  - `public static func displayState(for snapshot: WorkspaceDigestSnapshot?, availability: LocalDigestAvailability) -> DisplayState`

- [ ] **Step 1: Add failing behavior tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test `InspectorDigestView.displayState(for:availability:)`:
1. Snapshot with overview + chunks → `.content` (even when `availability == .modelNotReady`, cached content still renders).
2. Snapshot with `overview == nil` and non-empty `chunks` (post-invalidation state) → `.content(overview: nil, chunks: ...)`.
3. Empty snapshot + `.available` → `.empty`.
4. Empty snapshot + `.unsupportedOS`, `.appleIntelligenceNotEnabled`, `.modelNotReady`, and `.unavailable("reason")` → `.unavailable(title:detail:)` with clear zh-TW message.

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (`InspectorDigestView` not defined)

- [ ] **Step 3: Implement `App/Sources/LmuxUI/InspectorDigestView.swift`**

Follow `InspectorTraceView` / `InspectorDocumentsView` Liquid Glass card styling (`T.Colors.glassCard`, `T.Colors.glassBorder`, `T.Colors.textPrimary/Secondary/Tertiary`, <= 220 lines):
- Top section (when `overview` non-empty): **工作區脈絡總結** card with `sparkles` icon, 2-sentence overview text, and formatted updated time.
- Bottom section (when `chunks` non-empty): **最近 3 小時時間軸** vertical list of **對話脈絡小塊** cards with `HH:mm–HH:mm` time range pill and summary text.
- Empty / unavailable states: centered icon + title + concise zh-TW explanation (never blocks main thread, never shows alert).

- [ ] **Step 4: Run `--workspace-digest` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/InspectorDigestView.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(ui): add InspectorDigestView for workspace overview and 3h timeline"
```

---

### Task 6: Extend `AskSessionContext`, `AskContextBuilder` & `AskControl` with Cached Digest

**Files:**
- Modify: `App/Sources/LmuxUI/AskSessionStore.swift:67-110`
- Modify: `App/Sources/LmuxUI/AskContextBuilder.swift:1-45`
- Modify: `App/Sources/LmuxUI/AskControl.swift:265-285`
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `WorkspaceDigestSnapshot`, `WorkspaceDigestChunk` (Task 1), `HistoryStore.recentWorkspaceDigest` (Task 3)
- Produces:
  - `AskSessionContext.workspaceOverview: String?`
  - `AskSessionContext.recentDigestChunks: [WorkspaceDigestChunk]`
  - `AskContextBuilder.build(for:transcripts:activeGitSnapshot:workspaceDigest:) async -> AskSessionContext`

- [ ] **Step 1: Add failing behavior tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test:
1. `AskContextBuilder.build(..., workspaceDigest:)` populates `workspaceOverview` (normalizing empty/whitespace-only strings to `nil`) and `recentDigestChunks` from the passed snapshot.
2. `AskSessionContext.isEmpty` returns `false` when only `workspaceOverview` is non-empty OR only `recentDigestChunks` is non-empty, and `true` when all fields (including whitespace-only overview) are empty.

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (missing `workspaceOverview` / `recentDigestChunks` on `AskSessionContext`)

- [ ] **Step 3: Update `AskSessionStore.swift`, `AskContextBuilder.swift`, and `AskControl.swift`**

1. `AskSessionStore.swift`: add `public var workspaceOverview: String? = nil` and `public var recentDigestChunks: [WorkspaceDigestChunk] = []` to `AskSessionContext`; update `isEmpty` to check `(workspaceOverview?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) && recentDigestChunks.isEmpty`.
2. `AskContextBuilder.swift`: add `workspaceDigest: WorkspaceDigestSnapshot? = nil` parameter to `build(...)`, normalize empty overview to `nil`, and copy `recentDigestChunks` with zero model inference.
3. `AskControl.swift`: in `populateSessionDetails(_:for:)`, read cached snapshot via `await self.history.recentWorkspaceDigest(cwd: cwd, windowSeconds: 10800)` (when `cwd` is non-empty) and pass it into `AskContextBuilder.build(...)`.

- [ ] **Step 4: Run `--workspace-digest` and `--inspector-ask` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest && App/scripts/apptest.sh --inspector-ask`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/AskSessionStore.swift App/Sources/LmuxUI/AskContextBuilder.swift App/Sources/LmuxUI/AskControl.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(ask): pass cached workspace digest into AskSessionContext with zero latency"
```

---

### Task 7: Render Workspace Overview & Expandable Timeline in `AskContextCardView`

**Files:**
- Modify: `App/Sources/LmuxUI/InspectorAskCards.swift:20-130`
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `AskSessionContext.workspaceOverview`, `AskSessionContext.recentDigestChunks` (Task 6)
- Produces:
  - `AskContextCardView` displaying **工作區脈絡總結** at the top of `expandedDetails(_:)` + default-collapsed disclosure `"最近 3 小時時間軸（N）"` expanding `recentDigestChunks`; completely hidden when both are empty/nil (preserving exact legacy zero-token UI).

- [ ] **Step 1: Add failing behavior tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test:
1. `AskContextCardView.hasVisibleContent` returns `true` for overview-only context and chunks-only context, and `false` for empty context.
2. Rendering `AskContextCardView` via `NSHostingView` with overview + chunks displays the overview text and `"最近 3 小時時間軸（N）"` toggle button (default collapsed), and when overview + chunks are nil/empty, renders legacy fields without the digest section.

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (digest section not rendered in `AskContextCardView`)

- [ ] **Step 3: Update `App/Sources/LmuxUI/InspectorAskCards.swift`**

Add `@State private var isTimelineExpanded = false`. At the top of `expandedDetails(_ ctx: AskSessionContext)`:
- If `let overview = ctx.workspaceOverview, !overview.isEmpty`, render a highlighted overview block (`sparkles` icon + `"工作區脈絡總結"` + `overview`).
- If `!ctx.recentDigestChunks.isEmpty`, render a compact disclosure button (`chevron.right` / `chevron.down` + `"最近 3 小時時間軸（\(ctx.recentDigestChunks.count)）"`, accessibilityIdentifier `"ask-digest-timeline-toggle"`) that reveals the chronological chunk list when toggled.
- When both are absent/empty, render nothing extra so legacy fallback UI is unchanged.

- [ ] **Step 4: Run `--workspace-digest` and `--inspector-ask` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest && App/scripts/apptest.sh --inspector-ask`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/InspectorAskCards.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(ask): render workspace overview and expandable 3h timeline in AskContextCardView"
```

---

### Task 8: Wire `WorkspaceDigestCoordinator` & `AppModel.workspaceDigest` Lifecycle in `Controller`

**Files:**
- Modify: `App/Sources/LmuxUI/Model.swift:900-925`
- Modify: `App/Sources/LmuxUI/Controller.swift` (init, workspace selection, teardown)
- Test: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`

**Interfaces:**
- Consumes: `WorkspaceDigestCoordinator` (Task 4), `HistoryStore` (Task 3), `LocalDigestModel` (Task 2)
- Produces:
  - `AppModel.workspaceDigest: WorkspaceDigestSnapshot?`
  - `AppModel.digestAvailability: LocalDigestAvailability`
  - `Controller.digestCoordinator: WorkspaceDigestCoordinator`
  - `Controller.reloadWorkspaceDigest(for cwd: String?)` (0 ms cached read updating `model.workspaceDigest` & refreshing `model.digestAvailability`, guarding against stale workspace switches)

- [ ] **Step 1: Add failing integration tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Test:
1. Default `Controller` initialization under `LMUX_APPTEST` uses `UnavailableDigestModel` (never invokes system model).
2. `Controller` with injected mock `LocalDigestModel` loads initial cached digest on startup, updates `model.workspaceDigest` when `WorkspaceDigestCoordinator.runOnePass()` writes a new chunk, updates when switching selected workspace, and clears deleted/hidden session content when `HistoryStore` mutates sessions (`onDidMutateSessions`).

- [ ] **Step 2: Run `--workspace-digest` to verify failure**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: FAIL (`workspaceDigest` / `digestCoordinator` not wired)

- [ ] **Step 3: Update `App/Sources/LmuxUI/Model.swift` and `App/Sources/LmuxUI/Controller.swift`**

1. `Model.swift`: add `public var workspaceDigest: WorkspaceDigestSnapshot?` and `public var digestAvailability: LocalDigestAvailability = .unsupportedOS` on `AppModel`.
2. `Controller.swift`:
   - Accept injectable `digestModel: (any LocalDigestModel)? = nil` (defaulting to `AppleIntelligenceDigestModel()` on macOS 26+ when not under `LMUX_APPTEST`, else `UnavailableDigestModel()`).
   - Instantiate `WorkspaceDigestCoordinator(history: history, model: digestModel, isAppActive: { NSApp?.isActive ?? true }, onDigestUpdated: ...)` and call `Task { await digestCoordinator.start(intervalSeconds: 120) }` when enabled, and `stop()` on teardown/deinit.
   - Wire `history.onDidRefresh` → `Task { await digestCoordinator.triggerNow() }` and `history.onDidMutateSessions` → `reloadWorkspaceDigest(for: currentWorkspaceCwd)`.
   - Call `reloadWorkspaceDigest(for:)` on initial workspace load/restore, on workspace selection change, and when `onDigestUpdated(updatedCwd)` matches `canonicalDigestCwd(currentWorkspaceCwd)`.
   - Refresh `model.digestAvailability = digestModel.availability` inside `reloadWorkspaceDigest(for:)`.

- [ ] **Step 4: Run `--workspace-digest` to verify pass**

Run: `App/scripts/apptest.sh --workspace-digest`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add App/Sources/LmuxUI/Model.swift App/Sources/LmuxUI/Controller.swift App/Sources/lmux-apptest/WorkspaceDigestTests.swift
git commit -m "feat(ui): wire WorkspaceDigestCoordinator lifecycle and AppModel.workspaceDigest"
```

---

### Task 9: Replace `InspectorTab.diff` with `.digest`, Remove `InspectorDiffView`, Clean Up `includeHunks` & Make Footer Git Stats Read-Only

**Files:**
- Modify: `App/Sources/LmuxUI/Model.swift:861-868`
- Modify: `App/Sources/LmuxUI/RightInspectorView.swift:65-210,315-365`
- Modify: `App/Sources/LmuxUI/WindowFooterView.swift:415-455`
- Modify: `App/Sources/LmuxUI/Controller.swift` (remove `model.inspectorTab == .diff` `includeHunks` checks)
- Modify: `App/Sources/LmuxUI/Agent.swift:340-355` (remove `model.inspectorTab == .diff` `includeHunks` check)
- Delete: `App/Sources/LmuxUI/InspectorDiffView.swift`

**Interfaces:**
- Consumes: `InspectorDigestView` (Task 5), `AppModel.workspaceDigest` & `digestAvailability` (Task 8)
- Produces:
  - `InspectorTab.digest` replacing `InspectorTab.diff`
  - `RightInspectorView.visibleTabs(hasAsk:)` returning `[.ask (if hasAsk), .preview, .documents, .digest, .trace, .terminal]`
  - `RightInspectorView.tabLabel(.digest, compact:)` returning `compact ? "脈絡" : "脈絡摘要"`, `iconName(.digest)` returning `"sparkles"`
  - Read-only Git status view in `WindowFooterView` pinned with `accessibilityIdentifier("footer-git-button")` (no click navigation, no button hover highlight)

- [ ] **Step 1: Perform atomic `.diff` → `.digest` swap across `LmuxUI`**

1. `Model.swift`: replace `case diff` with `case digest` in `InspectorTab`.
2. `RightInspectorView.swift`: replace `DiffContent`/`diffContent` with `DigestContent`/`digestContent`; update `visibleTabs`, `tabLabel`, `iconName(.digest)` → `"sparkles"`, `body` switch, `nonAskFallbackContent`, and `RightInspectorHostView` to render `InspectorDigestView(snapshot: model.workspaceDigest, availability: model.digestAvailability)`.
3. `WindowFooterView.swift`: replace both compact and wide Git `Button { onInspectTab?(.diff) }` with non-interactive display views preserving branch icon, branch name, `+adds -dels` styling, `.help(gitLabel)`, and `accessibilityIdentifier("footer-git-button")`.
4. `Controller.swift` & `Agent.swift`: remove all `model.inspectorTab == .diff` `includeHunks` branches (pass `includeHunks: false`; `GitDiffService` remains for footer stats and `AskRefLoader`).
5. Delete `App/Sources/LmuxUI/InspectorDiffView.swift`.

- [ ] **Step 2: Verify `LmuxUI` compiles cleanly with zero `.diff` remnants**

Run: `swift build --package-path App --target LmuxUI && ! rg -n "\.diff\b|InspectorDiff" App/Sources/LmuxUI/ -g '*.swift'`
Expected: Build Succeeded and zero `.diff` / `InspectorDiff` matches in `LmuxUI`

- [ ] **Step 3: Commit**

```bash
git add -A App/Sources/LmuxUI/
git commit -m "feat(ui): replace Inspector Diff tab with Digest tab, remove InspectorDiffView, and make footer Git read-only"
```

---

### Task 10: Migrate Existing `lmux-apptest` Suites from `.diff` to `.digest`

**Files:**
- Modify: `App/Sources/lmux-apptest/PreviewInteractions.swift:125-135,515-525`
- Modify: `App/Sources/lmux-apptest/AgentHUDUITests.swift:250-265`
- Modify: `App/Sources/lmux-apptest/LiquidGlassTelemetryTests.swift:195-210,980-995,1140-1170,1710-1725`
- Modify: `App/Sources/lmux-apptest/InspectorAskTests.swift:1280-1345,1668-1678,1785-1795,1915-1935,2015-2070`
- Modify: `App/Sources/lmux-apptest/LiquidGlassWorkbenchTests.swift:675-965`

**Interfaces:**
- Consumes: `InspectorTab.digest` & read-only `footer-git-button` (Task 9)
- Produces: All 5 migrated `lmux-apptest` files compiling and passing, plus legacy `"inspectorTab": "diff"` → `.preview` decode fallback coverage.

- [ ] **Step 1: Migrate `.diff` references across the 5 existing `lmux-apptest` files**

1. `PreviewInteractions.swift` & `AgentHUDUITests.swift`: replace `.diff` tab switch with `.digest`.
2. `LiquidGlassTelemetryTests.swift`: remove `InspectorDiffView.displayState` / `InspectorDiffView.resolvePreviewURL` assertions (superseded by `InspectorDigestView.displayState` in Task 5); update persistence restore check to `.digest` AND add explicit test that legacy JSON `"inspectorTab": "diff"` decodes safely as `.preview`.
3. `InspectorAskTests.swift`: update `visibleTabs` expectations to include `.digest` instead of `.diff`; replace `.diff` save/restore assertions with `.digest`; remove F5 `.diff` `includeHunks` test.
4. `LiquidGlassWorkbenchTests.swift`: replace `.diff` tab switching/restore checks with `.digest`; update `footer-git-button` check to verify Git branch and `+adds -dels` text remain rendered while clicking does NOT switch `model.inspectorTab` or open Diff.

- [ ] **Step 2: Run all migrated `lmux-apptest` suites**

Run:
```bash
App/scripts/apptest.sh --liquid-glass-telemetry
App/scripts/apptest.sh --liquid-glass-workbench
App/scripts/apptest.sh --liquid-glass-restore
App/scripts/apptest.sh --liquid-glass
App/scripts/apptest.sh --preview
App/scripts/apptest.sh --inspector-ask
App/scripts/apptest.sh --statusline
```
Expected: ALL PASS (0 failures)

- [ ] **Step 3: Commit**

```bash
git add App/Sources/lmux-apptest/PreviewInteractions.swift App/Sources/lmux-apptest/AgentHUDUITests.swift App/Sources/lmux-apptest/LiquidGlassTelemetryTests.swift App/Sources/lmux-apptest/InspectorAskTests.swift App/Sources/lmux-apptest/LiquidGlassWorkbenchTests.swift
git commit -m "test(apptest): migrate existing suites from Inspector Diff tab to Digest tab"
```

---

### Task 11: Cross-Boundary E2E Coverage, Feature Traceability, Full Test Suite & Manual UX Verification

**Files:**
- Modify: `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`
- Modify: `beat/changes/ask-context-ai-digest/features/ask-context-ai-digest.feature`
- Modify: `beat/changes/ask-context-ai-digest/features/liquid-glass-app.feature`

**Interfaces:**
- Consumes: All tasks 1–10
- Produces: Complete E2E coverage for Inspector Digest, Ask panel overview + expandable timeline, and privacy cleanup; `# @covered-by:` traceability annotations; full passing test suite; manual Light/Dark UX verification.

- [ ] **Step 1: Add cross-boundary E2E tests in `App/Sources/lmux-apptest/WorkspaceDigestTests.swift`**

Verify with real `Controller` + `RightInspectorHostView` + `AskContextCardView` + pre-seeded `sessions.db`:
1. **Inspector Digest E2E**: `RightInspectorView.visibleTabs` has no `.diff` and includes `.digest` (`脈絡` / `脈絡摘要`); startup restore & switching to `.digest` immediately shows workspace A's cached overview + timeline with zero model calls; switching to workspace B updates `model.workspaceDigest` to workspace B.
2. **Ask Panel E2E**: Opening an Ask session populates `session.context?.workspaceOverview` + `recentDigestChunks` immediately without model inference, renders the overview and default-collapsed `"最近 3 小時時間軸（N）"` button in `AskContextCardView`, reveals chunks when toggled, and silently falls back when empty/unavailable.
3. **Privacy Cleanup E2E**: Calling `history.setHidden(id, true)` / `purgeCopies` refreshes `model.workspaceDigest` via `onDidMutateSessions` AND ensures a newly opened `AskSessionContext` no longer contains that session's summary.

- [ ] **Step 2: Add `# @covered-by:` annotations in both `.feature` files and run full test suite**

Run:
```bash
swift test --package-path Core
App/scripts/apptest.sh --workspace-digest
App/scripts/apptest.sh --history-isolation
App/scripts/apptest.sh --liquid-glass-telemetry
App/scripts/apptest.sh --liquid-glass-workbench
App/scripts/apptest.sh --liquid-glass-restore
App/scripts/apptest.sh --liquid-glass
App/scripts/apptest.sh --preview
App/scripts/apptest.sh --inspector-ask
App/scripts/apptest.sh --statusline
```
Expected: ALL PASS (0 failures)

- [ ] **Step 3: Manual UX visual verification (Light & Dark themes)**

Launch built app and verify:
- `InspectorDigestView` in **High-Key Crystal (Light)** and **Obsidian Midnight (Dark)** across `.content`, `.empty`, and `.unavailable` states, and compact (`脈絡`) vs wide (`脈絡摘要`) Inspector widths.
- `AskContextCardView` overview card + collapsed/expanded `"最近 3 小時時間軸（N）"` and empty fallback.
- `WindowFooterView` Git stats render cleanly with non-interactive appearance (no hover highlight or click navigation).

- [ ] **Step 4: Commit**

```bash
git add App/Sources/lmux-apptest/WorkspaceDigestTests.swift beat/changes/ask-context-ai-digest/features/ask-context-ai-digest.feature beat/changes/ask-context-ai-digest/features/liquid-glass-app.feature
git commit -m "test(digest): add cross-boundary E2E tests and feature traceability annotations"
```
