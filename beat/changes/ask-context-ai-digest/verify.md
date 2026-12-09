---
change: ask-context-ai-digest
date: 2026-12-10
sha: 6749f0f
mode: incremental
round: 4
base: 96fdcc8
findings:
  - { id: F1, severity: CRITICAL, dimension: 3, scenario: "", file: "App/Sources/LmuxUI/WorkspaceDigestCoordinator.swift:142", fix: "在每次推論前重新確認 App 是否仍在前景，並測試小塊推論暫停期間切到背景的路徑。", status: fixed }
  - { id: F2, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/WorkspaceDigestRuntime.swift:172", fix: "獨立檢查 Inspector 已顯示快照的到期時間，並測試替代讀取等待期間的到期行為。", status: fixed }
  - { id: F3, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/AskContextBuilder.swift:88", fix: "發布 Ask 原始脈絡前驗證讀取時的 transcript 版本，並測試非同步處理期間的原地改寫。", status: fixed }
  - { id: F4, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/WorkspaceDigestInvalidation.swift:127", fix: "解除 rewind 抑制後，Ask 標題和工具參數須確認來自有效分支，並測試保留舊文字的 append-only 分支切換。", status: fixed }
  - { id: F5, severity: WARNING, dimension: 1B, scenario: "開啟待確認面板時零延遲顯示工作區脈絡總結與可展開時間軸", file: "App/Sources/lmux-apptest/WorkspaceDigestRuntimeTests.swift:176", fix: "從 CLI 開啟實際掛載的 Ask，驗證總結畫面、預設收合、點擊展開，以及不可用與僅有小塊時的降級。", status: fixed, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 1B, scenario: "本機模型不可用、逾時或輸出異常時背景整理安全跳過寫入", file: "App/Sources/lmux-apptest/WorkspaceDigestCoordinatorTests.swift:137", fix: "透過協調器執行模型不可用及逾時路徑並檢查持久化小塊和總結維持完整。", status: fixed, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 1B, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/lmux-apptest/LiquidGlassTelemetryTests.swift:1450", fix: "由具有 Git 與 agent 資料的工作區切到空工作區，驗證掛載中的 Trace 與狀態列清除上一個工作區的值。", status: fixed, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 2, scenario: "", file: "beat/changes/ask-context-ai-digest/proposal.md:18", fix: "釐清推論逾時時有效快取應如何顯示，並同步提案、情境、設計與回歸測試。", status: fixed, reach: reachable }
  - { id: F9, severity: WARNING, dimension: 5A, scenario: "", file: "GLOSSARY.md:160", fix: "更新 Inspector 分頁清單並補齊變更引用的摘要及 Ask 詞彙。", status: fixed, reach: reachable }
  - { id: F10, severity: WARNING, dimension: 5A, scenario: "", file: "beat/CONTEXT.md:55", fix: "在 Session 上下文補充的定義加入可選的工作區快取總結和時間軸。", status: fixed, reach: reachable }
  - { id: F11, severity: WARNING, dimension: 5B, scenario: "", file: "docs/adr/0006-workspace-scoped-local-digest.md:3", fix: "將 ADR-0006 的 App 快取橋接類型更新為 HistoryModel。", status: fixed, reach: reachable }
  - { id: F12, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/SessionIndex.swift:897", fix: "即使主 transcript 已進垃圾桶，也保留可重試清理 sidecar 和封存檔的狀態。", status: fixed, reach: reachable }
  - { id: F13, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/WorkspaceDigestQueries.swift:13", fix: "用索引限制近期輸入候選並量測大型歷史資料集，避免每輪掃描完整 FTS corpus。", status: fixed, reach: reachable }
  - { id: F14, severity: SUGGESTION, dimension: 1A, scenario: "", file: "beat/changes/ask-context-ai-digest/features/ask-context-ai-digest.feature:30", fix: "讓共同背景適用於兩層測試，將 App 與終端機前提放在使用 UI 的情境。", status: open, reach: reachable }
  - { id: F15, severity: SUGGESTION, dimension: 1A, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "beat/changes/ask-context-ai-digest/features/liquid-glass-app.feature:153", fix: "將 Git 服務合約與掛載中的 Trace 和狀態列空狀態拆成不同情境。", status: open, reach: reachable }
  - { id: F16, severity: SUGGESTION, dimension: 5C, scenario: "", file: "Core/Sources/LmuxSessions/WorkspaceDigestQueries.swift:4", fix: "在 LmuxSessions 模組 README 補充摘要查詢和來源失效 API。", status: open, reach: reachable }
  - { id: F17, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:529", fix: "釐清六輪工作區開關時的記憶體階躍，並讓完整 App 套件穩定通過既有門檻。", status: fixed }
  - { id: F18, severity: WARNING, dimension: 1B, scenario: "脈絡摘要分頁在模型不可用或尚無快取時顯示清楚狀態提示", file: "beat/changes/ask-context-ai-digest/features/ask-context-ai-digest.feature:85", fix: "讓摘要情境與 Liquid Glass 資料契約都明訂 Inspector 在沒有有效快取內容時才顯示狀態提示。", status: fixed, reach: reachable }
  - { id: F19, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/WorkspaceDigestQueries.swift:70", fix: "將舊版索引補建成本限制於受影響的來源，並以含有大量無關歷史的資料集驗證補建成本。", status: fixed, reach: reachable }
  - { id: F20, severity: WARNING, dimension: 5C, scenario: "", file: "App/README.md:62", fix: "將 LmuxUI 模組表中的 InspectorDiffView 改為實際提供的 InspectorDigestView。", status: fixed, reach: reachable }
  - { id: F21, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/History.swift:466", fix: "讓 History 能從持久化的待完成刪除重新開啟重試，包含使用者關閉提示或重啟後。", status: fixed, reach: reachable }
  - { id: F22, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/preview-check.swift:353", fix: "釐清完整 App 套件下 Markdown 標題效能取樣的波動，保留既有 6 倍門檻並確認完整套件能通過。", status: fixed }
  - { id: F23, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/SessionIndex.swift:918", fix: "已有 History 紀錄時，即使 transcript 缺失且有較早的待處理項目，也應完整刪除索引與封存並提交來源失效通知，並新增回歸測試。", status: fixed }
  - { id: F24, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Sources/LmuxSessions/SessionIndex.swift:952", fix: "完整刪除目前的 History 紀錄時，保留不同路徑的既有待清理項目，依路徑更新這次觀察到的檔案識別，並測試跨專案目錄還原後再次缺檔的案例。", status: fixed }
  - { id: F25, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/SessionCommandDockLayoutTests.swift:335", fix: "釐清主機深色外觀下亮色 canvas 顏色或 paneGap 斷言失敗的原因，保留兩項行為檢查並在兩種主機外觀驗證。", status: fixed }
  - { id: F26, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/SessionCommandDockLayoutTests.swift:428", fix: "釐清主機深色外觀下亮色標題列與選取色的解析，讓測試在明確的亮色外觀驗證既有門檻。", status: fixed }
  - { id: F27, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/NewUser.swift:591", fix: "釐清 Ghostty 主題切換後 hook 遷移讀取的 shell 命令，確認亮色與深色各自定位預期的啟動檔。", status: fixed }
---

# ask-context-ai-digest 驗證報告

第四輪以 `96fdcc8..6749f0f` 增量驗證。兩位獨立審查者複核了現有 History 項目缺少 transcript 時的刪除、舊 Trash 重試、隱私清理情境、相應提案與設計及先前發現。Liquid Glass 已修改情境的測試對應以 `.feature.orig` 複核。未重新審查無變動的外觀與無障礙、標題列、側欄、分頁列、遙測、拖曳、失焦或無關摘要排程情境。完整自動套件仍照常執行。

| 檢查面向 | 結果 |
| --- | --- |
| 情境品質、覆蓋與斷言 | 已複查隱私清理的實際資料變更，既有建議 F14、F15 維持開放 |
| 提案與設計 | 同路徑缺檔清理符合設計，跨目錄案例仍有持久化資料待清理 |
| 程式碼品質 | F23 已修正，新增一項可重現的刪除回歸 F24 |
| 長期文件 | 既有建議 F16 維持開放 |
| 自動回歸測試 | Core 通過，App 有三項既有基線失敗 F25–F27 |

## 封存前必修

- **F24 · 跨專案目錄還原後再次移至垃圾桶，會遺失原目錄的清理工作。** 第一筆 Trash 將主檔搬走，因 sidecar 搬移失敗而保留舊封存及 sidecar 的待處理紀錄。把同一份 Claude transcript 放回不同專案目錄，加以索引，待主檔再度消失後從 History 執行 Trash。本版移除新的 History 與 FTS 紀錄，卻一併刪除舊的待處理紀錄。操作成功回報搬移 0 項，舊封存與含工具輸出的 sidecar 留在磁碟，History 也失去重試入口。同一個隔離測試在 `96fdcc8` 搬走兩份舊資料，但留下目前 History 與 FTS。`6749f0f` 發生相反結果。保留不同路徑的待處理項目並按路徑更新檔案識別後，隔離驗證的四項 Trash 測試皆通過。工作區實作未修改。參見 `Core/Sources/LmuxSessions/SessionIndex.swift:952` 及 `/tmp/lmux-r4-code.ZsmbLg/focused-{base,head,prototype}.log`。
- **F25、F26 · Session Command Dock 的兩項亮色外觀檢查失敗。** Canvas 的亮色顏色與間距組合斷言未通過，chrome 的亮色標題列與選取色斷言也未通過。參見 `App/Sources/lmux-apptest/SessionCommandDockLayoutTests.swift:335` 與 `:428`。
- **F27 · Claude hooks 的 Ghostty 主題切換檢查失敗。** 測試未確認亮色及深色主題切換後分別讀到預期的 shell 啟動檔。參見 `App/Sources/lmux-apptest/NewUser.swift:591`。
- F25–F27 已在前次 apply 的單獨重跑及獨立建置的修正前版本 `96fdcc8` 重現，本輪完整測試再次重現。三項是實際自動測試失敗，依驗證規則列為阻擋。相關基線日誌位於 `/private/tmp/upbeat-digest-apply-r3.0sU3Y8/baseline-dock.log` 與 `baseline-hooks.log`。

## 既有發現

- **F23 已修正。** 同路徑回歸測試涵蓋舊待處理項目、缺檔但存在的 History 紀錄、封存、sidecar、全文搜尋與新的摘要失效事件。參見 `Core/Tests/LmuxSessionsTests/SessionIndexTests.swift:706`。
- **F1–F13、F17–F22** 維持已修正。**F14–F16** 維持開放建議。
- 本輪開放發現由 4 項增至 7 項，達到發散條件。先人工複核 `6749f0f` 的待清理紀錄處理，再開始下一輪修正。第四輪仍有新的 CRITICAL，後續可將 Trash 生命週期與 App 外觀測試拆成獨立變更。共享的 `SessionIndex` 如需擴大審查，可另跑 `/upbeat:verify ask-context-ai-digest full`。

## 自動測試與 lint

- Core `scripts/test-local.sh --core-only` 退出 0。352 項測試和 1 項 hook 延遲檢查通過。
- App `App/scripts/apptest.sh` 退出 1，三項失敗如上。工作區摘要 119/119、Inspector Ask 115/115、GPU 38/38，環境清理檢查通過。六輪工作區開關的第 2 至第 6 輪記憶體由 168.3 MiB 增至 168.6 MiB。
- 變更 schema 和 strict feature lint 皆退出 0。活躍變更數有 1 項提醒，兩份 feature 有 13 項 Swift 測試路徑分類警告。
- 全專案 strict feature lint 退出 1，18 項既有範圍外錯誤及 86 項警告。6 項是 user story 格式，12 項是工具把 `manual —` 前綴和實際存在的驗證檔路徑一起解析。
- 採 Gherkin 驅動，兩份 feature 共 12 個 @e2e 與 13 個 @behavior 情境，由原生 Swift 測試執行。未觸發 pytest Test Trust Audit。

本輪測試日誌位於 `/private/tmp/upbeat-digest-r4.lGGYkb/`。
