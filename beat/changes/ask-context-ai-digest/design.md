# Design: ask-context-ai-digest

## Approach

在現有的 `SessionIndex`（`sessions.db`）與 `AskContextBuilder` 之間，加入一條低干擾的本機背景摘要管線：

```
Claude / Codex JSONL
        │ (既有增量索引)
        ▼
SessionIndex (sessions.db: sessions + turns_fts)
        │ (背景單一佇列，依未整理回合增量讀取)
        ▼
WorkspaceDigestCoordinator ──▶ LocalDigestModel (protocol)
        │                         ├─ macOS 26+: FoundationModels (純文字, maxTokens=150, timeout=12s)
        │                         └─ macOS <26 / 測試: Unavailable / Mock
        ▼
sessions.db (session_digest_chunks + workspace_digest_cache)
        │ (0 ms SQLite 讀取，cwd + ts >= now - 3h)
        ▼
AskContextBuilder ──▶ AskSessionContext ──▶ AskContextCardView (待確認面板)
```

核心原則：
1. **讀寫完全分離**：推論只在背景單一佇列進行；`lmux ask` 開啟 **待確認面板** 時只做毫秒級 SQLite 讀取，絕不在 UI 路徑現場呼叫模型。
2. **兩階段純文字整理（方案 C）**：先將每 4 輪新增對話壓縮成 1 則帶時間戳的 **對話脈絡小塊**，再以同 `cwd` 最近 3 小時的小塊彙整出 2 句 **工作區脈絡總結**。
3. **零回歸降級**：任何不可用、逾時或空白情境皆靜默沿用原本 `TranscriptContextExtractor` 產出的 **Session 上下文補充**。

## Key Decisions

### 1. 純文字輸出取代 `@Generable` 結構化 JSON
- **背景**：實測 macOS 27 `FoundationModels`（3B 本機模型）在 8 次 `@Generable` 呼叫中出現 1 次提早閉合 `}` 並洩漏亂碼；二次壓縮總結時亦因 JSON 約束崩壞。改用純文字輸出後 3/3 乾淨穩定（1.3–2.0s）。
- **決定**：小塊與總結皆使用純文字 `session.respond(to:options:)`，搭配固定 `GenerationOptions(maximumResponseTokens: 150)`、單次 12 秒 timeout，以及輸出清洗（移除多餘引號／控制字元、過短或含異常片段直接捨棄）。
- **代價**：需靠簡單規則把總結切成 1–2 句，無法用型別系統強約束多欄位；但對於單純文字摘要完全足夠且穩定度大幅提升。

### 2. 以 `cwd` + 時間窗（3 小時）為單位查詢，而非綁定單一 `session_id`
- **背景**：開發者常在同一 **workspace** 內頻繁使用 `/clear` 開啟新 session；若只綁單一 `session_id`，`/clear` 後 **待確認面板** 會立刻失去前幾小時背景。
- **決定**：`session_digest_chunks` 同時存 `session_id`、`cwd`、`start_ts`、`end_ts`；查詢與彙整 **工作區脈絡總結** 以 `cwd` 且 `end_ts >= now - 10800` 為條件（跨 `/clear` 串接、跨 workspace 嚴格隔離）。刪除／遺忘 session 時以 `session_id` 精準級聯刪除其小塊，並將該 `cwd` 的 `workspace_digest_cache` 標記失效。

### 3. 增量觸發門檻與單一背景佇列
- **背景**：`FoundationModels` 共享系統 ANE/GPU 佇列；同時並發或過頻繁觸發會影響效能預算與電量。
- **決定**：使用單一串行 `actor` (`WorkspaceDigestCoordinator`)，每次只處理 1 個待整理批次：
  - 累積滿 4 個未整理回合即觸發 1 次小塊整理；若未滿 4 輪但 session 已閒置超過 60 秒且至少有 2 個未整理回合，也補整理 1 次尾段。
  - 每輪輸入截斷（prompt 前 120／後 60 字、reply 前 180／後 120 字），確保 4 輪輸入落在 ~1,200–1,800 字，遠低於 4096 token 上限。
  - `lmux-apptest` 與效能基準測試一律注入 `UnavailableDigestModel` 或測試用 mock，不喚醒系統模型。

### 4. 不新增手動 UI 設定開關
- **決定**：遵循 YAGNI，macOS 26+ 且 `SystemLanguageModel.default.availability == .available` 時自動運作，其餘環境靜默隱藏，不增加設定面複雜度。

## Components

1. **`Core/Sources/LmuxSessions/SessionIndex.swift`（Schema 擴充與查詢 API）**
   - 新增資料表 `session_digest_chunks`：
     - `id INTEGER PRIMARY KEY`、`session_id TEXT NOT NULL`、`cwd TEXT NOT NULL`、`start_turn INTEGER NOT NULL`、`end_turn INTEGER NOT NULL`、`start_ts REAL NOT NULL`、`end_ts REAL NOT NULL`、`summary TEXT NOT NULL`、`created_at REAL NOT NULL`。
     - 索引：`idx_digest_chunks_cwd_time ON session_digest_chunks(cwd, end_ts DESC)`、`idx_digest_chunks_session ON session_digest_chunks(session_id, end_turn)`。
   - 新增資料表 `workspace_digest_cache`：
     - `cwd TEXT PRIMARY KEY`、`overview TEXT NOT NULL`、`latest_chunk_ts REAL NOT NULL`、`updated_at REAL NOT NULL`。
   - 新增讀寫方法：`pendingDigestBatches(limit:)`、`saveDigestChunk(...)`、`saveWorkspaceOverview(cwd:overview:latestChunkTs:)`、`recentWorkspaceDigest(cwd:windowSeconds:now:)`。
   - 更新 `forget` / `moveToTrash` / `purge`：同步刪除對應 `session_digest_chunks` 並清除受影響 `cwd` 的 `workspace_digest_cache`。

2. **`App/Sources/LmuxUI/LocalDigestModel.swift`（本機模型抽象與實作）**
   - 定義 `protocol LocalDigestModel: Sendable`（`isAvailable`、`summarizeChunk(turns:)`、`summarizeOverview(chunks:)`）。
   - `#if canImport(FoundationModels)` + `@available(macOS 26, *)` 實作 `AppleIntelligenceDigestModel`，內建 `maximumResponseTokens: 150`、12 秒 `TaskGroup` 逾時與輸出清洗。
   - 提供 `UnavailableDigestModel` 供舊版 macOS 與測試環境使用。

3. **`App/Sources/LmuxUI/WorkspaceDigestCoordinator.swift`（背景增量排程器）**
   - 單一串行 `actor`，在 `SessionIndex` 增量索引完成後或低頻計時器（如每 2 分鐘）被喚醒。
   - 依序取出未整理回合 → 呼叫 `LocalDigestModel` → 寫回 `session_digest_chunks` → 彙整同 `cwd` 最近 3 小時小塊並更新 `workspace_digest_cache`。
   - App 進入背景／休眠或模型暫時不可用時直接略過，待下次喚醒再續跑。

4. **`App/Sources/LmuxUI/AskContextBuilder.swift` & `AskSessionStore.swift` & `InspectorAskCards.swift`**
   - `AskSessionContext` 新增選填欄位：`workspaceOverview: String?` 與 `recentDigestChunks: [WorkspaceDigestChunk]`（含時間範圍與摘要文字）。
   - `AskContextBuilder.build(...)` 透過 `SessionIndex.recentWorkspaceDigest(cwd:windowSeconds: 10800)` 以 0 ms 填入快取結果。
   - `AskContextCardView` 優先在 **Session 上下文補充** 頂部顯示 **工作區脈絡總結**，並提供預設收合（可點擊展開）的「最近 3 小時時間軸」區塊；無快取時完全維持既有顯示。
