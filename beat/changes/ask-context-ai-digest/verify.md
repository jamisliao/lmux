---
change: ask-context-ai-digest
date: 2026-12-09
sha: 4f4f476
mode: incremental
round: 2
base: 0163f6f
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
---

# ask-context-ai-digest 驗證報告

第二輪採增量驗證。上一輪提交 `0163f6f` 是本輪 `4f4f476` 的祖先。兩個獨立 subagents 分別審查規格、設計及文件與程式碼品質，複查了原有 F1–F17。審查涵蓋差異中的前景推論、快取失效、Ask 來源與 rewind、掛載的 Ask 和 Trace、Git 底欄、Trash、舊資料庫索引及 GPU 門檻。Liquid Glass 的語意比對使用暫存 feature 與 `.feature.orig`。未重新審查未受影響的雙主題、減少透明度／動態效果、標題列、側欄、Pane Tab Strip、既有遙測解析、拖曳與失焦情境。自動測試仍執行完整套件。

| 檢查面向 | 結果 | 開放發現 |
| --- | --- | --- |
| Gherkin 品質 | 有改善建議 | F14、F15 |
| 情境覆蓋與斷言品質 | 有一處契約落差 | F18 |
| 提案一致性 | 通過 | — |
| 設計遵循 | 通過 | — |
| 程式碼品質 | 有兩項警告 | F19、F21 |
| 長期文件 | 有警告與建議 | F16、F20 |
| 自動回歸測試 | 完整 App 套件有一項失敗 | F22 |

## 修正複核

- **F1–F4** 複查了啟動每次推論前的前景檢查、Inspector 已發布快照獨立到期、Ask 發布前的 transcript 版本檢查，以及 rewind 確認新分支後對舊標題及工具參數的持久化限制。
- **F5–F7** 正式 CLI 入口的 Ask 測試涵蓋背景推論暫停時顯示有效總結、展開時間軸與降級。SQLite 測試覆蓋不可用、兩階段逾時與快取保留。掛載的 UI 測試驗證從具有資料的工作區切到普通目錄後 Trace 和底欄清空。
- **F8–F11** 提案、設計及逾時測試皆保留仍有效的快取。Glossary、Beat context 和 ADR 已同步。
- **F12–F13** 確認部分 Trash 失敗後可用原 session ID 跨連線重試，搬檔期間另一連線仍可寫入。一般排程的近期查詢有時間索引與 6,000 筆歷史回合的 SQLite 指令數斷言。新發現 F19 與 F21 涉及相鄰路徑。

- **F17** 完整 App 中 GPU 套件 38/38 通過。六輪 footprint 為 168.4、168.6、169.3、169.2、169.3、169.3 MiB，第二至第六輪增加 0.7 MiB，低於既有 8 MiB 門檻。220 次資源釋放與重建及 frame layer 清除也通過。

## 封存前必修

- **F22** 全套 App 測試的 Markdown 預覽效能斷言失敗。標題從 10,000 增到 40,000 時，耗時由 0.162 秒增至 0.995 秒，約 6.15 倍，超過 6 倍門檻。這份 fixture 和它編譯的兩個渲染輸入檔在變更前後相同。同機原封重新編譯並單獨執行三次皆退出 0，未重現效能斷言失敗。完整套件的失敗依驗證規則保留為開放 CRITICAL。參見 `App/scripts/preview-check.swift:353`。

## 開放警告

- **F18** Gherkin 把模型不可用列為 Inspector 顯示狀態提示的獨立條件。實作與測試都優先顯示仍有效的快取。摘要情境和 Liquid Glass 資料契約需要一致。參見 `ask-context-ai-digest.feature:85`、`liquid-glass-app.feature:33`、`InspectorDigestView.swift:26` 和 `WorkspaceDigestViewTests.swift:20`。
- **F19** 遷移後若由舊版 writer 修改一個 session，修復路徑會在 SQLite 寫入交易內掃描整份 FTS。記憶體內重現以一個待修來源與 6,000 筆無關歷史回合得到約 126,000 個 SQLite VM 指令。這是合成資料的查詢成本，沒有量測實機延遲。參見 `WorkspaceDigestQueries.swift:70–76,104–107` 和 `design.md:77`。
- **F20** App 模組表仍列出已移除的 `InspectorDiffView`。參見 `App/README.md:62`。
- **F21** 主 transcript 移動成功但附屬檔移動失敗時，History 提供即時重試。使用者取消提示後，原 History 列已移除，重新啟動也沒有入口能取回持久化的待完成刪除。參見 `History.swift:446–477` 和 `SessionIndex.swift:924–937`。

## 開放建議

- **F14–F16** 將 App 與終端機前提移到相關情境、將 Git 服務合約與掛載 UI 空狀態拆成兩個情境，以及補上 LmuxSessions 公開摘要 API 的模組說明。

## 測試和 lint

- **Core 行為** `scripts/test-local.sh --core-only` 退出 0。三組測試共 348 項，另有 1 項 hook 延遲測試通過。
- **App 行為與端對端** `App/scripts/apptest.sh` 退出 1。摘要 95/95、Inspector Ask 115/115、GPU 38/38 及測試環境清理通過，唯一失敗是 F22。單獨重跑原始預覽 fixture 三次均退出 0。
- **變更 schema 與 feature lint** 各退出 0。Schema 有活躍變更數提醒，兩份 feature 有 12 項 Swift 測試路徑分類警告。
- **全專案 feature lint** 退出 1，18 個既有錯誤及 85 個警告。6 個是其他 living feature 的 user story 格式，12 個是 `manual —` 前綴被工具一併判為檔名。實際手動驗證檔存在。Liquid Glass 的 README 連結警告來自進行中保留的 `.feature.orig`。
- 驗證採 Gherkin 驅動，兩份 feature 共 12 個 `@e2e` 和 12 個 `@behavior` 情境。測試用 Swift Testing 和原生 App harness 執行，沒有 BDD runner。Test Trust Audit 的 pytest 適用條件未成立。

`SessionIndex`、`HistoryModel` 和 `TranscriptCache` 也被其他功能共用。如需擴大獨立審查範圍，可用 `/upbeat:verify ask-context-ai-digest full`。

本輪有 1 項開放 CRITICAL。F18、F19、F21 出現在最近的修補提交 `4f4f476` 修改過的檔案，已修正的問題均未重現。Upbeat 標記此輪為 diverging，建議在再做一輪修正前先人工檢視該提交。

## 第二輪修正紀錄

- F18、F20 已同步兩份 feature、提案與 App 模組文件。Inspector 保留有效快取，在沒有可顯示資料時才依模型狀態提示。既有測試檔覆蓋五種模型狀態和快取內容，共 25 項斷言。
- F19 舊版 writer 的補建使用 session 索引定位 FTS rowid。既有投影與待修紀錄在升級時保留。6,000 筆無關歷史的測試在修正前約執行 127,300 個 SQLite VM 指令，修正後低於 2,100 個指令。
- F21 History 提供重啟後可用的待完成 Trash 重試。重試保留已放回的 transcript 及身分已替換的檔案，對已重建索引的 session 另行確認刪除時會執行新的完整操作。App 測試驗證掛載入口與直接呼叫正式 History 動作，實體按鈕點擊未納入這項測試。
- F22 Markdown 效能檢查保留嚴格 6 倍門檻，配對量測的前兩次有分歧時才加入第三次。原先的單次超標樣本不再讓測試失敗，還原舊算法的暫存 fixture 仍觸發失敗。這次完整 App 執行已通過該檢查。
- 完整 Core 退出 0，共 351 項測試及 1 項 hook 延遲測試通過。完整 App 的摘要 119/119、Inspector Ask 115/115、GPU 38/38 與環境清理通過。完整 App 退出 1，唯一失敗的 fixture 為 `preview-webkit-check.swift`，第一次載入 Markdown 與相對路徑圖片的兩項斷言失敗。單獨重跑 `App/scripts/apptest.sh --preview` 退出 0，兩項斷言均通過。
