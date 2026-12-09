---
change: ask-context-ai-digest
date: 2026-12-09
sha: 96fdcc8
mode: incremental
round: 3
base: 4f4f476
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
---

# ask-context-ai-digest 驗證報告

第三輪採增量驗證。上一輪的 `4f4f476` 是本輪 `96fdcc8` 的祖先。兩位獨立審查者分別核對規格、設計與文件，以及程式碼與測試。增量審查涵蓋摘要分頁的快取優先順序與狀態提示、部分 Trash 與還原、舊版 writer 的投影補建、Markdown 效能檢查及 App 模組文件。Liquid Glass 的變更以 `.feature.orig` 比對。雙主題、減少透明度與動態效果、標題列、側欄、分頁列、既有遙測解析、拖曳與失焦情境未重做語意審查。自動測試仍跑完整套件。

| 檢查面向 | 結果 | 發現 |
| --- | --- | --- |
| Gherkin 品質 | 有既有建議 | F14、F15 |
| 情境覆蓋與斷言 | 已複查相關情境 | — |
| 提案一致性 | 已確認 Inspector 快取優先 | — |
| 設計遵循 | 相關決策已複查 | — |
| 程式碼品質 | 一項明確刪除路徑待修 | F23 |
| 長期文件 | 有既有建議 | F16 |
| 自動回歸測試 | 完整 Core 與 App 兩套通過 | — |

## 封存前必修

- **F23 · 對已無 transcript 的 History 項目執行 Trash，可能回報成功卻留下可搜尋文字。** 先讓主 transcript 移至垃圾桶但 sidecar 移動失敗，再放回 transcript、重建索引與封存，最後讓主檔再次消失並刷新為 missing。此時確認移至垃圾桶，`SessionIndex` 以活檔存在與否選擇刪除路徑，結果只完成舊 sidecar。獨立 Swift fixture 確認回傳一個成功搬移項目，卻保留 missing History row、1 筆 FTS 命中及現有 archive，並且沒有新的失效事件。這是上一個實作版本已存在的剩餘分支。由現存 History 項目發起的明確刪除應執行完整刪除，並以缺少主檔時的案例驗證。參見 `Core/Sources/LmuxSessions/SessionIndex.swift:918` 與 `App/Sources/LmuxUI/History.swift:496`。

## 修正複核

- **F18、F20** 兩份 feature、提案與 App 模組文件已對齊。Inspector 在五種模型狀態下優先顯示有效的總結或時間軸，只有兩者皆缺時才顯示狀態。25 項狀態斷言已複查。
- **F19** 透過 session 索引定位受影響的 FTS rowid。以 6,000 筆無關歷史與 SQLite 指令數上限驗證，並覆蓋升級保留投影、待修項目和空時間戳回退。
- **F21** 部分 Trash 的入口已在沒有剩餘 History 項目時顯示，重啟後仍能使用。App 測試驗證掛載入口並直接呼叫正式重試動作。Core 攔下已放回的原路徑與 inode 已替換的檔案。F23 涉及不同的明確刪除路徑。
- **F22** 配對量測保留嚴格低於 6 倍的門檻。兩次結果分歧才加入第三次，持續超標仍失敗。本輪完整 App 中的 Markdown 效能檢查通過。
- **F1–F13、F17** 既有修正經獨立審查或本輪測試複查，維持原處置。

## 開放建議

- **F14–F16** 共用 Background 可限於相關情境，Git 服務與掛載 UI 空狀態可拆開，LmuxSessions 可補模組 README。
- 第三輪另有 3 項非 CRITICAL 候選，依規則僅計數。

## 測試與 lint

- **Core 行為** `scripts/test-local.sh --core-only` 退出 0。351 項測試與 1 項 hook 延遲檢查通過。
- **原生 App 行為與端對端** `App/scripts/apptest.sh` 退出 0。摘要 119/119、Inspector Ask 115/115、GPU 38/38、相容性 93/93 與環境清理通過。上一輪的 WebKit 首次載入 Markdown 與相對圖片失敗沒有重現，WebKit 套件通過。GPU 第 2 至第 6 輪 footprint 由 163.3 MiB 增至 164.1 MiB。
- **變更 schema 與 feature lint** 各退出 0。Schema 有活躍變更數提醒。兩份 feature 有 13 項 Swift 測試路徑分類警告。
- **全專案 feature lint** 退出 1，18 項既有範圍外錯誤及 86 項警告。6 項為 user story 格式，12 項為工具將 `manual —` 前綴一併當成路徑。實際手動驗證檔存在。
- 測試採 Gherkin 驅動，兩份 feature 共 12 個 `@e2e` 與 13 個 `@behavior` 情境。以原生 Swift 套件執行，無 BDD runner。Test Trust Audit 的 pytest 適用條件未成立。

`SessionIndex`、`HistoryModel` 與摘要輸入投影是共用元件。如需擴大獨立審查範圍，可用 `/upbeat:verify ask-context-ai-digest full`。

本輪有 1 項開放 CRITICAL，須在封存前處理。上一輪實際驗證時有 8 項開放發現，本輪有 4 項，未達發散條件。獨立重現日誌保存在 `/private/tmp/lmux-trash-audit.z77ZcN/missing-source.log`。
