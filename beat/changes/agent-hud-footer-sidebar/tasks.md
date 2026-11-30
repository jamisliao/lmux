# Agent HUD 實作計畫

> 執行時使用 `/beat:apply agent-hud-footer-sidebar`。依核取方塊追蹤驗證和實作。

**目標** 讓使用者在底部狀態列看目前終端機 tab 的活動摘要，並在 Inspector 查看同一來源的子 agent、配額和工具記錄。

**架構** Hook 與增量 transcript 讀取負責接收資料，依 pane、session 和配額群組隔離。Footer 和 Inspector 共用同一來源與畫面時鐘，計時時只重算已快取的資料。

**技術** Swift、SwiftUI、AppKit、Swift Testing、`lmux-apptest`。

## Quality Principles

**Testing** 以實際輸出、狀態和畫面驗證行為。固定時間的測試應能重現到期、遲到回報和兩個 tab 的隔離。

**Code** 每項任務以約 200 行新增程式碼、最多三個程式檔為目標。新檔以約 300 行為上限，到上限時沿職責拆分。

在現有 `feat/agent-hud-footer-sidebar` worktree 開始。若缺少 `App/Frameworks/GhosttyKit.xcframework`，依 `App/README.md` 執行 `scripts/bootstrap.sh`。各 task 先加入可重現的失敗案例，實作後跑該 task 的驗證並各自提交。Task 1 是依賴整合，先保存目前分支的相關基線結果。

### Task 1 — 整合 Claude status line 依賴

**來源** `feat/claude-statusline-telemetry` 的 `9a7c863`。主要重疊點為 `Core/Sources/LmuxHooks/HookSocket.swift`、`Core/Sources/lmux-hook/main.swift`、`App/Sources/LmuxUI/Agent.swift`、`AgentTelemetryStore.swift`、`Controller.swift`、`WindowFooterView.swift` 和 `InspectorTraceView.swift`。

- [ ] 在目前分支跑 `swift test --package-path Core --filter 'SocketEndToEndTests|AgentTelemetryTests'`、`App/scripts/apptest.sh --liquid-glass-telemetry`、`App/scripts/apptest.sh --liquid-glass-workbench` 和 `App/scripts/apptest.sh --inspector-terminal`，記錄退出碼。用 `git log --reverse --oneline HEAD..9a7c863` 核對來源提交，以 `git diff --name-only HEAD...9a7c863` 核對整合範圍。
- [ ] 分批移植 status line payload、socket envelope、installer、bridge 和對應 Core 測試（`8ed885c`、`e05b36b`、`bb687ee`），再移植 App 的 session 驗證、選用設定、映射、Context 顯示與相關驗收（`821d844`、`69fb655`、`c94c44c`、`dd9f47e`、`9a7c863`）。用 `git show <commit> -- <path>` 逐組對照，保留現有 Antigravity、Inspector Terminal、Ask 與 Git diff 路徑。註冊 `App/Sources/lmux-apptest/main.swift` 的 `--statusline`，把 `App/scripts/apptest.sh` 的專項和預設 runner 一併接入。排除 Git lazy diff 的 `4ba9a4b`、`f882ae2` 和相關測試。從 UI 提交抽出 Context 部分，用量顯示和計時分別在 Task 6–8 接入。
- [ ] 移植時把來源分支的單一 `accountRateLimits` 改為依目前綁定的 Claude session 保存。改寫來源 suite 的跨 pane 共用及清除後保留用量斷言，驗證另一個 Claude session 留空、清除後不顯示舊配額。執行 `swift test --package-path Core --filter 'StatusLine|SocketEndToEndTests|AgentTelemetryTests'`、`App/scripts/apptest.sh --statusline`、`App/scripts/apptest.sh --liquid-glass-telemetry` 和 `App/scripts/apptest.sh --inspector-terminal`。確認 opt-in、既有命令 stdout、session 路由與 Inspector Terminal 行為。

### Task 2 — 用量週期與畫面投影

**程式** `Core/Sources/LmuxTranscript/AgentTelemetry.swift`、`Core/Sources/LmuxTranscript/AgentQuota.swift`（新增，若既有型別放不下）。**測試** `Core/Tests/LmuxTranscriptTests/AgentQuotaTests.swift`（新增）。

- [ ] 以固定 `now` 寫 `AgentQuotaTests`。覆蓋 Claude 兩個週期、Codex 每週、Antigravity 兩個空欄位、只有比例、只有重置時間、明確 0%、重置當下進入「等待更新」、另一窗口仍有效、下一份有效回報恢復顯示。
- [ ] 沿用 status line 實作的 `RateLimitWindowSnapshot`、`AccountRateLimits` 可重用部分。百分比和重置時間獨立驗證。畫面投影由回報與 `now` 導出，欄位缺失時呈現「無資料」，`now >= resetsAt` 時讓該週期呈現「等待更新」。保留過期快取供後續回報替換。暴露每個產品適用的列、有效比例及可用的倒數秒數，供兩個 SwiftUI view 共用。
- [ ] 執行 `swift test --package-path Core --filter AgentQuotaTests`，確認所有固定時間案例通過。

### Task 3 — session、帳號與配額群組隔離

**程式** `App/Sources/LmuxUI/AgentTelemetryStore.swift`、`App/Sources/LmuxUI/Agent.swift`、`App/Sources/LmuxUI/AgentQuotaStore.swift`（新增，限綁定與快取）。**測試** `App/Sources/lmux-apptest/StatusLineTelemetryTests.swift`。

- [ ] 擴充 `--statusline`。以兩個不同的 Claude session 驗 session-only 用量，以同帳號不同群組與群組不明驗隔離，再送出登出、換帳號、session 改綁以及前一綁定的延遲回報。檢查有效新綁定仍可更新、同帳號同群組的兩個 tab 可讀相同快照，無法核對的來源留空。
- [ ] 在既有事件入口核對 pane 與 session。沿用 Task 1 的 session-only 綁定，共用回報以供應商、已核對帳號、群組與週期定位。切換或登出時先移除舊關聯與 session 用量，拒絕前一綁定的延遲回報。弱身分只能使用明確屬於目前綁定的單一配額。畫面一律從 `display(for:)` 取得對應回報。
- [ ] 執行 `App/scripts/apptest.sh --statusline`。確認原本 Claude bridge 和 context 測試仍通過。

### Task 4 — Codex 每週配額接入增量解析

**程式** `Core/Sources/LmuxTranscript/CodexRollout.swift`、`App/Sources/LmuxUI/MessageActions.swift`、`App/Sources/LmuxUI/AgentTelemetryStore.swift`。**測試** `Core/Tests/LmuxTranscriptTests/AgentTelemetryTests.swift`、`App/Sources/lmux-apptest/StatusLineTelemetryTests.swift`。

- [ ] 用本機 Codex 版本和已授權 rollout 樣本核對欄位位置、時間單位、七天窗口與群組 ID，取去識別結構作 fixture，檢查 `token_count` 中配額與 `info` 是否可各自出現。這個分支可接收共享 App Server 的 Hook，目前沒有 lmux 可用來查詢配額的既有 RPC 連線。以 rollout 做首版資料路徑。無可驗證欄位時回報證據缺口，保留「無資料」，真實來源接入維持待驗證。
- [ ] 以增量追加測試覆蓋七天窗口在不同欄位位置、只有非七天窗口、窗口欄位缺失、不同 `limit_id` 及配額出現在沒有 token `info` 的事件。在 App harness 經 `scheduleTelemetryRefresh` 觸發 `refreshTurns`，待舊 rollout 開始讀取後改綁同一 tab，再放行讀取結果。檢查 `apply` 留下新 session 的資料。確認沒有配額的舊檔仍提供原本的 token 和工具資料。
- [ ] 只在既有 parser 收到新行時讀取已核對欄位，讓 `TranscriptCache.codexSnapshot` 帶出配額群組和 session 歸屬。通過 `apply` 的路徑與 `telemetryGeneration` 檢查後才套用 Task 3 的選取規則。設計中的 App Server 備援僅在本變更的實作基線已有可用連線且能核對帳號時啟用。該情況另驗證連線中斷或來源缺值、群組無法對應時的快取和空狀態。維持事件驅動。
- [ ] 執行 `swift test --package-path Core --filter 'AgentTelemetryTests|CodexRolloutTests'` 和 `App/scripts/apptest.sh --statusline`，確認增量和靜態解析的配額與既有 token 結果一致。

### Task 5 — 子 agent 活動與可歸屬的用量

**程式** `Core/Sources/LmuxHooks/AgentState.swift`、`Core/Sources/LmuxHooks/HookEvent.swift`、`App/Sources/LmuxUI/AgentTelemetryStore.swift`。**測試** `Core/Tests/LmuxHooksTests/BackgroundSubagentTests.swift`、`App/Sources/lmux-apptest/StatusLineTelemetryTests.swift`。

- [ ] 用同名但不同 ID 的兩個子 agent 測固定與持續的耗時、只計進行中、未知開始時間、部分 token，以及僅有主回合總量時子 agent 欄位缺值。另驗證背景清單校正、同 ID 的重複事件、只有總數的來源和 session 邊界。
- [ ] 沿用 `PaneAgent.activeSubagents` 的生命週期與背景清單校正。以父 session 加子 agent ID 歸屬個別記錄，開始、結束、輸入與輸出 token 各自可缺。只接受明確歸屬該 ID 的資料，已完成項目按最近保留並限制容量。只有總數的來源提供已知總數，個別清單維持空白。由 `display(for:)` 提供共用摘要。
- [ ] 執行 `swift test --package-path Core --filter 'BackgroundSubagentTests|EventParsingTests'` 和 `App/scripts/apptest.sh --statusline`。

### Task 6 — 共用 HUD 資料來源與時鐘

**程式** `App/Sources/LmuxUI/Model.swift`、`App/Sources/LmuxUI/RootView.swift`、`App/Sources/LmuxUI/AgentHUDSource.swift`（新增）。**測試** `App/Sources/lmux-apptest/StatusLineTelemetryTests.swift`。

- [ ] 以固定時間測兩個 tab、兩個 workspace、僅預覽的 workspace、終端機最後關閉及 Inspector 焦點。用兩個測試訂閱者驗證同一次 tick 收到相同的 `now`。在 `TranscriptCache` 的實際 snapshot 讀取入口計次，以便偵測沒有新位元組的讀取，並沿用程序啟動邊界的測試計數。先觸發真正事件證明計數有效，再驗證只有 tick 時計數不變。若 Task 4 使用既有 App Server，對其訊息傳送做相同檢查。
- [ ] 以選取 workspace 的中央終端機作來源，使用 `focusedPane` 與目前可見的終端機資訊，焦點到 Inspector 仍沿用該 workspace 的來源。來源關閉或切換時重算，無終端機時回傳空狀態。把畫面時鐘放在視窗層，只在可見且有有效倒數或正在計時時 tick。把 `now` 傳給 view 做文字投影，資料擷取沿用事件路徑。
- [ ] 執行 `App/scripts/apptest.sh --statusline`，確認停止顯示、工作結束或倒數到期後時計在沒有其他計時需求時停止。

### Task 7 — 底部狀態列版面

**程式** `App/Sources/LmuxUI/WindowFooterView.swift`。**測試** `App/Sources/lmux-apptest/AgentHUDUITests.swift`（新增）。

- [ ] 加入 `layout` 案例，掛載正式視窗並逐步縮窗。檢查狀態、耗時、模型、進行中的子 agent 數、Context 與用量摘要的順序，以及 Git、用量、子 agent 與 Context、耗時的收起順序。驗證 Inspector 控制保留，並以渲染或可供測試讀取的字級值驗證主要 16 pt、狀態 15 pt、次要 14 pt。
- [ ] 依設計由寬到窄依序收起 Git、用量、子 agent 與 Context、耗時。狀態和模型維持原字級，模型可截短。對照 `c94c44c` 的用量摘要，改用 Task 6 的視窗資料來源和時鐘，Git 摘要仍從既有背景服務讀取。
- [ ] 將 `layout` 測試入口直接掛在既有 `--statusline` suite，執行 `App/scripts/apptest.sh --statusline`。保留後續由 Task 9 驗證縮窗後 Inspector 仍可看見完整資料。

### Task 8 — Inspector 執行記錄版面

**程式** `App/Sources/LmuxUI/RightInspectorView.swift`、`App/Sources/LmuxUI/InspectorTraceView.swift`。**測試** `App/Sources/lmux-apptest/AgentHUDUITests.swift`。

- [ ] 擴充 `--statusline`，掛載執行記錄並驗證目前活動、子 agent、用量、Context 與 token、工具記錄的順序及空狀態。以固定時間及兩組不同資料驗證 Claude 兩列和 Codex 每週一列的比例與倒數，Antigravity 兩列都驗證「無資料」。檢查完成與執行中的子 agent 各自顯示狀態、耗時及可歸屬 token，只有主回合總量時個別 token 顯示「無資料」。既有快取 token、估計成本及可取得的工具結果仍可見。
- [ ] 對照 `dd9f47e` 的用量顯示，使用 Task 6 的共用來源與 `now` 接到 Trace view，沿用 Task 2 的比例、缺值、到期與倒數投影。保留其他 Inspector 分頁的掛載、鍵盤路由與左側通知 bar 行為。
- [ ] 執行 `App/scripts/apptest.sh --statusline` 和 `App/scripts/apptest.sh --liquid-glass-workbench`。確認 Trace 使用目前視窗的資料來源。

### Task 9 — 視窗整合驗收與回歸

**測試** `App/Sources/lmux-apptest/AgentHUDUITests.swift`、`App/Sources/lmux-apptest/StatusLineTelemetryTests.swift`。**規格** `features/agent-hud.feature`。

- [ ] 在 `--statusline` 使用正式 `RootView` 和視窗操作，走選 tab、切 workspace、開 Inspector、將鍵盤焦點交給 Inspector 和恢復的路徑。兩個 fixture tab 使用不同工具名稱、活動狀態和同帳號不同配額群組的比例及重置時間。驗證 Footer 與 Trace 隨選取一致切換。切到僅預覽的 workspace 時檢查空狀態。窄窗檢查狀態與模型字級固定，縮起的用量仍可從 Inspector 查到。在兩處可見時推進 Task 6 的時鐘，與各自更新前的耗時和倒數文字比對。
- [ ] 執行 `App/scripts/apptest.sh --statusline`，再在 apply 收尾跑完整 `App/scripts/apptest.sh`。使用可見視窗抽查縮窗、長模型名稱和鍵盤可操作性。在 verify 跑 `swift test --package-path Core`、完整 `App/scripts/apptest.sh`，記錄退出碼與分開核對的基線失敗。
- [ ] 對通過的 Gherkin 情境補 `@covered-by` 與對應測試的 `@scenario:`。驗證 `features/agent-hud.feature` lint 及本 change 的 `status.yaml`，記錄無法用真實來源驗收的項目。

## 場景對照

| Gherkin 場景 | 驗證任務 |
| --- | --- |
| 在窄視窗保持主要資訊可讀 | 7、9，App `layout` |
| 切換終端機 tab 時顯示對應的活動 | 9，App 正式 tab 切換 |
| 根據 agent 顯示用量週期 | 2、4、8，兩個產品的投影與實際資料路徑 |
| Antigravity 首版顯示沒有可用配額資料 | 2、8，兩列缺值 |
| 重置時間已到但近期用量尚未回報 | 2，固定時間到期與下一份回報 |
| 用量資料或重置時間缺失 | 2，獨立缺值與明確 0% |
| 同帳號的不同配額群組各自顯示用量 | 3、9，快取隔離與 App 切換 |
| 無法核對帳號時用量限於回報的 session | 3，status line session-only |
| 無法辨識目前的配額群組 | 3、4，多群組且無可核對的選取 |
| 依子 agent 顯示狀態、耗時和 token | 5、8，生命週期與顯示 |
| 子 agent 的用量只有主回合的總量 | 5、8，主回合總量與缺值顯示 |
| 等待新事件時倒數從既有資料更新 | 2、5、6、9，畫面投影、tick 的 I/O 計數及兩處同步更新 |
| 切換帳號後等待新帳號的用量 | 3，綁定失效後等新回報 |
| 重新綁定後收到舊 session 的用量 | 3、4，延遲回報和舊讀取結果 |
| 操作 Inspector 時仍可查看來源 tab | 6、9，App 實際焦點路徑 |
