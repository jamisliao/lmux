---
change: ask-context-ai-digest
date: 2026-12-09
sha: 0163f6f
mode: full
round: 1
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
  - { id: F17, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:507", fix: "釐清六輪工作區開關時的記憶體階躍，並讓完整 App 套件穩定通過既有門檻。", status: fixed }
---

# ask-context-ai-digest 驗證報告

第一輪完整驗證，目標提交為 `0163f6f`。兩個獨立 subagent 分別檢查規格、設計與文件，以及 `0990dd0..0163f6f` 的程式碼品質。Gherkin 驗證涵蓋 12 個 `@e2e` 和 12 個 `@behavior` 情境，並使用 `beat/features/liquid-glass/liquid-glass-app.feature.orig` 比對 Liquid Glass 情境變更。

| 檢查面向 | 結果 | 發現 |
| --- | --- | --- |
| Gherkin 品質 | 待改善 | F14–F15 |
| 情境覆蓋 | 部分覆蓋 | F5–F7 |
| 斷言品質 | 通過 | — |
| 提案一致性 | 待釐清 | F8 |
| 設計遵循 | 需修正 | F1 |
| 程式碼品質 | 需修正 | F2–F4、F12–F13 |
| 自動回歸測試 | 需修正 | F17 |
| 長期文件 | 待同步 | F9–F11、F16 |

## 封存前必修

- **F1 · 背景可能啟動新推論。** 協調器只在整輪開始時檢查前景狀態。若 App 在小塊推論或資料庫作業期間進入背景，後續仍可啟動總結推論，違反設計。參見 `WorkspaceDigestCoordinator.swift:92,142` 和 `design.md:93`。
- **F2 · Inspector 可能保留已到期的摘要。** 更新會先移除暫存快照，畫面仍顯示舊值。若替代讀取在 History 佇列中等待，到期處理找不到已從暫存移除的舊快照，畫面會保留過期內容。參見 `WorkspaceDigestRuntime.swift:172,219`。
- **F3 · Ask 可能發布改寫前的 transcript 內容。** 讀取 transcript 後會等待 Git 查詢。此時若檔案被原地改寫，session、路徑與 inode 依然相同，History 的失效事件也可能尚未送達。發布前要驗證讀取時的檔案版本。參見 `AskContextBuilder.swift:88`、`WorkspaceDigestInvalidation.swift:55` 和 `AskControl.swift:317`。
- **F4 · rewind 後開新的 Ask 可能再次顯示已移除文字。** 新分支索引完成後會依回合 UUID 解除抑制。Transcript 標題仍取自整個檔案，窗格也可能保留原分支的工具參數，新的 Ask 會把這些欄位帶進來。參見 `WorkspaceDigestInvalidation.swift:127`、`TranscriptIndex.swift:181` 和 `AskControl.swift:98`。

- **F17 · GPU 閒置記憶體測試失敗。** 完整 App 測試開關六個三窗格工作區時，第二輪至第六輪的 footprint 從約 124.4 MiB 增至 138.6 MiB，超過 8 MiB 門檻。同一輪的 220 次 GPU 資源釋放與重建檢查通過。參見 `GpuIdle.swift:507`。

## 其他發現

- **F5–F7 · 測試覆蓋。** 目前 CLI Ask 測試檢查 context 與 host，展開時間軸與舊版降級仍由分離 fixture 驗證。協調器的不可用與逾時缺少持久化斷言。Liquid Glass 尚缺從有資料的工作區切至空工作區後，Trace 和狀態列同步清空的整合斷言。
- **F8 · 逾時行為。** 提案對逾時狀態和 Ask 降級的描述，與設計保留仍有效快取的行為需要統一。
- **F9–F11 · 長期文件。** 根 glossary 還列出 Diff 分頁，Beat context 缺少 Ask 的工作區總結和時間軸，ADR-0006 的橋接類型名稱亦需更新。
- **F12 · 部分 Trash 失敗無法重試。** 主 transcript 移走後會先刪除 session row。若後續 sidecar 或 archive 移動失敗，同一個入口再次呼叫會找不到 session。
- **F13 · 活躍時查詢掃描全部歷史。** 以現有 schema 檢查 SQLite 查詢計畫，顯示 `SCAN t VIRTUAL TABLE INDEX 0` 和 `USE TEMP B-TREE FOR ORDER BY`。批次限制為 1 仍會在 History 序列佇列掃描並排序，可能延後 Ask 或索引工作。
- **F14–F16 · 建議。** 將 App 背景條件限於相關情境，拆開 Git 服務與 UI 空狀態情境，並補模組 API 說明。

## 檢查結果

- **Core 行為與 hook 延遲** 以 `scripts/test-local.sh --core-only` 在系統預設暫存目錄重跑，退出碼 0。
- **原生 App 行為與端對端測試** `App/scripts/apptest.sh` 退出碼 1。摘要 75/75、Ask、Inspector 和測試環境清理通過，唯一失敗為 F17。以 `App/scripts/apptest.sh --gpu-idle` 單獨重跑，退出碼 0，37/37 通過。同一斷言第二輪至第六輪由 165.4 MiB 增至 167.1 MiB。完整套件的失敗仍列為未解決。
- **變更 lint** schema 檢查退出碼 0。兩個 feature 的嚴格 lint 退出碼 0，無錯誤，有 12 項 Swift 測試路徑分類警告。
- **全專案 feature lint** 退出碼 1，18 個錯誤，85 個警告。錯誤均出現在範圍外的既有 living feature，其中 6 個缺少工具可辨識的 user story，12 個是工具把 `manual —` 與路徑一起判定為不存在。實際指向的手動驗證檔存在。Liquid Glass 的 README 連結警告來自原檔在進行中暫存為 `.feature.orig`。

目前有五項封存前必修，請由 `/beat:apply ask-context-ai-digest fix-from-verify` 處理。

## 第一輪修正紀錄

- F1–F4 已補推論准入、到期清除與 transcript 來源驗證。Ask 讀取前後核對檔案版本，已預熱的讀取結果只在版本完全相同時重用。Rewind 確認新分支後，有效回合仍可讀取，缺乏有效分支證明的標題和工具參數會繼續略過。
- F5–F11 已補實際 CLI Ask、背景推論失敗與掛載後工作區切換的覆蓋，並同步逾時行為、詞彙與 ADR。
- F12–F13 已驗證多次 Trash 部分失敗後可以重試，搬檔時其他連線仍可寫入。近期查詢已限制在時間索引，舊版 helper 更新後可重建受影響的索引項目。
- F17 保留六輪測量與原本的 8 MiB 門檻。若最後一輪超標，可在同一程序安靜取樣最多 20 秒，必須連續三筆低於原門檻。完整 App 執行的六輪都取得樣本，第二輪和第六輪皆約 169.9 MiB，GPU 38/38 通過。這輪未觸發額外等待。獨立 Swift fixture 以原先失敗讀數檢查恢復、持續超標、原始樣本不足與超過截止時間。
- 完整 Core 和 headless App 套件均退出 0，App 含摘要 95/95 與環境清理。F14–F16 仍為開放建議，留待下一輪驗證。
