---
change: inspector-terminal
date: 2026-11-29
sha: efd69fc
mode: incremental
round: 4
base: a351b16
findings:
  - { id: F1, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:507", fix: "Include busy Inspector shells in quit and workspace-close confirmation and use consistent busy detection for direct Inspector close.", status: fixed }
  - { id: F2, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:975", fix: "Preserve the workspace and its live Inspector shell when the last central tab exits or is moved to another workspace.", status: fixed }
  - { id: F3, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/CmuxImport.swift:756", fix: "Treat a live Inspector shell as workspace use when deciding which workspaces import and undo can discard.", status: fixed }
  - { id: F4, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:174", fix: "Make the latency test terminate cleanly on a delivery timeout and stabilize the event wait while preserving its latency budget.", status: fixed }
  - { id: F5, severity: WARNING, dimension: 2, scenario: "", file: "App/Sources/LmuxUI/InspectorTerminal.swift:16", fix: "Use the focused pane directory only for a terminal pane and cover the workspace fallback when a central preview has focus.", status: fixed, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:461", fix: "Preserve keyboard focus on the original visible Inspector shell when its close confirmation is canceled.", status: fixed, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:402", fix: "Synchronize Inspector surface focus and rendering with window activation, occlusion, and view attachment.", status: fixed, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 1C, scenario: "收合後可點擊中央已印出的折行路徑並在右側預覽", file: "App/Sources/lmux-apptest/InspectorTerminalPreviewTests.swift:75", fix: "Capture the original Inspector surface before collapse and fail explicitly if that session disappears or is replaced.", status: fixed, reach: reachable }
  - { id: F9, severity: SUGGESTION, dimension: 5A, scenario: "", file: "GLOSSARY.md:121", fix: "Include the Terminal tab in the Right Inspector tab list in GLOSSARY.md and beat/CONTEXT.md.", status: open, reach: reachable }
  - { id: F10, severity: SUGGESTION, dimension: 5C, scenario: "", file: "App/README.md:3", fix: "Include the Terminal tab and its focus behavior in the App overview and module description.", status: open, reach: reachable }
  - { id: F11, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:1529", fix: "Keep Inspector undo bindings and menu actions from invoking Undo Send on a central session.", status: fixed }
  - { id: F12, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/SidebarSelection.swift:135", fix: "Consume the key that dismisses the workspace close card or explicitly deliver it to the restored Inspector responder.", status: fixed, reach: reachable }
  - { id: F13, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:1017", fix: "Preserve the Inspector session without repeatedly launching a finite configured command when the replacement central pane exits.", status: fixed, reach: reachable }
  - { id: F14, severity: WARNING, dimension: 2, scenario: "中央終端機未回報目錄時從 workspace 的工作目錄開始", file: "App/Sources/LmuxUI/InspectorTerminal.swift:16", fix: "Use a terminal-reported working directory before falling back to the workspace and test a central pane whose launch directory differs.", status: fixed, reach: reachable }
  - { id: F15, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/LiquidGlass.swift:339", fix: "Diagnose and fix the missed titlebar double-click so the mounted chip triggers Rename in the full App regression.", status: fixed }
  - { id: F16, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:66", fix: "Trace and prevent the headless lmux-apptest window from entering a display, keeping the window watcher and full regression gate active.", status: fixed }
  - { id: F17, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/ZoomClearReorder.swift:290", fix: "Trace the extra idle CPU after a sidebar drag and restore the existing CPU budget check in the full App run.", status: fixed }
  - { id: F18, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:142", fix: "Trace the post-exit OSC 7501 completion and ensure it produces exactly one notification and preserves the expected cleanup state.", status: fixed }
---

# inspector-terminal 第 4 輪驗證

本輪採增量驗證，範圍為 `a351b16..efd69fc`。兩位獨立審查者複查 F16 的視窗設定、測試與原有監測，以及 F9、F10 的文件現況。六個 Gherkin 情境及其測試對照未改動，因此沿用前輪的規格審查結果。完整 App 仍執行所有案例。

| 維度 | 結果 | 摘要 |
| --- | --- | --- |
| 1A Gherkin 品質 | 沿用 | 六個情境無變更。 |
| 1B 測試覆蓋 | 沿用 | 六個情境都有可執行的 App 測試。測試對照無變更。 |
| 1C 測試品質 | 通過 | 專項檢查實際 AppKit 設定，完整回歸持續從 Window Server 監測顯示器範圍。 |
| 2 提案對齊 | 通過 | F16 修正維持固定尺寸的離屏 AppKit 測試。 |
| 3 設計遵循 | 略過 | design 階段為 `skipped`。 |
| 4 程式品質 | 通過 | 獨立程式碼審查未發現新的 Critical。 |
| 5 文件同步 | 待補 | F9、F10 仍是文件建議。 |

## 複查

- **F16** 離屏 `LmuxWindow` 在排序前套用 AppKit 的 `.transient`。前次專項新增設定斷言，修正前 8/9、修正後 9/9。原始間歇性觸發條件仍未確認。完整回歸的視窗隔離監測保留原有門檻。 `App/Sources/LmuxUI/Controller.swift:1717`、`App/Sources/lmux-apptest/InspectorTerminalWindowTests.swift:9`。
- **F9** `GLOSSARY.md` 和 `beat/CONTEXT.md` 的 Right Inspector 分頁清單仍缺「終端機」。
- **F10** `App/README.md` 的概覽與 LmuxUI 模組說明仍缺「終端機」及其焦點行為。

## 自動化測試

- 預設必測模式，共六項 `@e2e` 情境。Feature lint 與 Beat 結構檢查通過。結構檢查提示全庫同時有兩個 active changes。

- App E2E 以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼 1。Inspector 135/135、Liquid Glass 86/86、GPU 25/25、相容性 93/93。視窗隔離、暫存目錄與 shell 歷史檢查通過。`--esc-idle` 為 0.80%，`big-transcript` 最慢 5.54 ms，兩者均低於門檻。F17 和 F18 為失敗的兩個案例。
- Core 執行完整 `swift test --package-path Core`，退出碼 0。Swift Testing 243 項及 XCTest 8 項全數通過。

## Critical

- **F17** 側欄拖曳後的閒置 CPU 為 1.18%，高於 1% 門檻，也超過拖曳前的 0.53% 加測試容差 0.2 個百分點。該階段 72/73，CVDisplayLink 檢查通過。超標原因未確認。 `App/Sources/lmux-apptest/ZoomClearReorder.swift:290`。
- **F18** OSC 7501 測試的同一案例有四項失敗，涵蓋記者程序退出後接受 `done`、只通知一次，以及下一個 shell 標題更新後的狀態清理。agent 測試共 80 項通過、4 項失敗。根因未確認。 `App/Sources/lmux-apptest/Agents.swift:142`、`:145`、`:148`、`:150`。

## 結果

第 4 輪結果為 `issues-found`。共用 `Controller.swift` 在本輪差異中，需要逐項重讀全部規格時可另跑 `/beat:verify inspector-terminal full`。

開啟發現由上一輪驗證的 3 項增至 4 項。建議下一輪修正前複查 `8ad797f` 對共用視窗設定與測試的影響，目前尚無證據將兩項回歸失敗歸因於該提交。完成待修項目後，建議將共用測試穩定性與 Inspector 功能變更分開追蹤。

## F17、F18 修正

- **F17** 側欄拖曳 CPU 測試在兩次取樣前等候排程的版面存檔完成。新增的前置條件在舊版兩次都失敗，顯示原本可能把存檔計入閒置耗用。修正後專項 75/75，拖曳前 0.32%、拖曳後 0.38%。原有 CPU、CVDisplayLink 門檻與取樣時長照常執行。原始 1.18% 超標未在隔離基線重現。
- **F18** 測試保留已退出但尚未回收的程序群組成員。舊版在 shell 恢復前景後拒絕緩衝的 `done`，狀態仍是 running 且沒有通知，重現四項失敗。修正後以程序群組快照辨識仍在執行或暫停的成員，查詢失敗或資料不完整時保守視為群組仍存活。OSC 7501 專項 84/84，完成通知恰好一次，清理與暫停程序檢查通過。

以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼為 0。側欄拖曳前後閒置 CPU 分別為 0.53% 和 0.64%。OSC 7501 84/84，退出後的 `done` 發出一次通知。Inspector Terminal 135/135、GPU 25/25、相容性 93/93，以及視窗隔離、暫存目錄和 shell 歷史檢查均通過。
