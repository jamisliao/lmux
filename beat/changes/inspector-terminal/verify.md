---
change: inspector-terminal
date: 2026-11-28
sha: ba5b948
mode: incremental
round: 2
base: 240c5c4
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
  - { id: F11, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:1529", fix: "Keep Inspector undo bindings and menu actions from invoking Undo Send on a central session.", status: open }
  - { id: F12, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/SidebarSelection.swift:135", fix: "Consume the key that dismisses the workspace close card or explicitly deliver it to the restored Inspector responder.", status: open, reach: reachable }
  - { id: F13, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Controller.swift:1017", fix: "Preserve the Inspector session without repeatedly launching a finite configured command when the replacement central pane exits.", status: open, reach: reachable }
  - { id: F14, severity: WARNING, dimension: 2, scenario: "中央終端機未回報目錄時從 workspace 的工作目錄開始", file: "App/Sources/LmuxUI/InspectorTerminal.swift:16", fix: "Use a terminal-reported working directory before falling back to the workspace and test a central pane whose launch directory differs.", status: open, reach: reachable }
  - { id: F15, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/LiquidGlass.swift:339", fix: "Diagnose and fix the missed titlebar double-click so the mounted chip triggers Rename in the full App regression.", status: open }
---

# inspector-terminal 第 2 輪驗證

本輪增量審查 `240c5c4..ba5b948`。兩位獨立審查者分別核對 Gherkin、提案及文件，以及實作差異。範圍涵蓋 Inspector 的工作目錄、焦點、關閉、保留工作階段與預覽，以及共用的 `Controller.swift`、`Tabs.swift`、`SidebarSelection.swift` 和 cmux 匯入流程。未逐一重讀差異未涉及的既有功能規格。App 與 Core 自動化測試皆以全套執行。

| 維度 | 結果 | 摘要 |
| --- | --- | --- |
| 1A Gherkin 品質 | 通過 | 六個情境描述可觀察的 App 行為。 |
| 1B 測試覆蓋 | 通過 | 六個情境都有可執行的 E2E 測試。 |
| 1C 測試品質 | 通過 | 預覽測試明確檢查收合、預覽後仍是同一個 shell，並以實際輸出驗證。 |
| 2 提案對齊 | 部分通過 | 中央窗格的啟動目錄有時會蓋過 workspace 備援（F14）。 |
| 3 設計遵循 | 略過 | 此變更的設計階段標記為 `skipped`。 |
| 4 程式品質與回歸 | 未通過 | 鍵盤路由、中央窗格退出與 Liquid Glass 回歸有待處理。 |
| 5 文件同步 | 待補 | F9、F10 仍是文件建議。 |

## Critical

- **F11** 右側終端機持有鍵盤焦點時，Ghostty 的 Undo action 帶有右側 surface，但 `Controller.swift:1529` 仍會消耗 `⌘Z` 並執行中央工作階段待處理的 Undo Send。依設定可能中斷中央 Claude 工作階段並還原檔案。Ghostty action 與 Edit 選單應依目前的鍵盤焦點限制 Undo Send。另見 `App/Sources/LmuxUI/Rewind.swift:915`。
- **F15** Liquid Glass 的標題列雙擊重新命名案例失敗。預期 `headerCount=0, chipCount=1`，實際兩者皆為 0。同一項曾在實作階段的回歸測試失敗。需釐清雙擊未交給已掛載標題元件的原因，並使完整 App 回歸通過。 `App/Sources/lmux-apptest/LiquidGlass.swift:339`。

## Warning

- **F12** 從右側開啟 workspace 關閉確認時，確認卡會暫時把焦點移到中央。若使用 Ctrl+C 等未被卡片攔截的鍵取消，焦點雖已回到右側，同一事件仍可能由原先收到事件的中央 shell 執行。現有測試使用會被攔截的 Escape。應消耗取消事件，或明確交給恢復焦點的右側 shell。 `App/Sources/LmuxUI/SidebarSelection.swift:135`、`App/Sources/LmuxUI/MessageActions.swift:575`。
- **F13** 最後一個中央窗格退出後，補上的窗格會再執行 Ghostty 的預設 command。若該 command 每次都會結束，Inspector shell 存續期間就可能反覆啟動該 command。應保留 Inspector 工作階段，同時避免重複啟動已退出的 command，並用會正常結束的設定命令驗證。 `App/Sources/LmuxUI/Controller.swift:1017`。
- **F14** 中央窗格的 `cwd` 同時用於保存啟動目錄和終端機回報的目錄。若中央分割窗格以不同於 workspace 的目錄啟動且從未回報，Inspector 會沿用啟動目錄。現有備援測試先把 `cwd` 清空。應區分目錄來源，並覆蓋中央窗格有啟動目錄但未回報的情況。 `App/Sources/LmuxUI/InspectorTerminal.swift:16`、`App/Sources/lmux-apptest/InspectorTerminalInteractionTests.swift:110`。

## Suggestion

- **F9** `GLOSSARY.md:121` 與 `beat/CONTEXT.md:43` 的 Inspector 分頁清單仍缺「終端機」。
- **F10** `App/README.md:3`、`App/README.md:55` 的概覽與模組說明仍缺「終端機」及其焦點行為。快捷鍵章節已記載開啟、聚焦與關閉。

## 前輪修正複查

F1–F8 原先記錄的情況已處理。範圍包括退出與關閉前的忙碌檢查、最後一個中央 tab 離開時保留 Inspector、cmux 匯入與復原、Core 延遲測試的逾時處理、中央預覽頁的目錄備援、原生關閉確認取消後的焦點、視窗焦點及遮蔽同步，以及右側 shell 遺失時的測試失敗。F12–F14 記錄修正路徑額外出現的情況。

## 自動化測試

- Gherkin 採預設必測模式，共六個 `@e2e` 情境，沒有 `@behavior` 情境或需要逐步比對的 `.feature.orig` 檔案。變更結構檢查與 feature lint 均通過。結構檢查提示全庫同時有兩個 active changes。
- App E2E 以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼 1。Inspector 126/126、GPU 壓力測試 25/25、相容性 93/93。OSC 7501 reporter 的兩項檢查、視窗隔離、暫存目錄與 shell 歷史檢查均通過。唯一失敗是 F15，Liquid Glass 該階段為 85/86。上一輪 apply 在同一份程式碼上曾通過完整 App 回歸。
- Core 執行完整 `swift test --package-path Core`，退出碼 0。Swift Testing 243 項與 XCTest 8 項均通過，包含 F4 的 socket latency 測試。

## 結果

本輪有 2 項開啟的 Critical、3 項可觸發的 Warning 與 2 項文件 Suggestion。驗證狀態為 `issues-found`。共用視窗控制器、tab 生命週期與測試工具均在本輪差異內。如需重新逐項查核其餘規格，可另跑 `/beat:verify inspector-terminal full`。

開啟項目由 2 項增加至 7 項。下一輪修正前，建議先人工複查 `69031e1` 的關閉確認、中央窗格補位和目錄備援。F11 是右側接收鍵盤事件後可觸發的既有路徑，F15 則是本輪重現的 App 測試失敗。
