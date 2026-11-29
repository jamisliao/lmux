---
change: inspector-terminal
date: 2026-11-28
sha: a351b16
mode: incremental
round: 3
base: ba5b948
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
---

# inspector-terminal 第 3 輪驗證

本輪採增量驗證，範圍為 `ba5b948..a351b16`。兩位獨立審查者分別核對 F11–F15 的規格與程式碼，並確認 F9、F10 的文件現況。本輪重新核對兩個工作目錄情境及受修正影響的鍵盤路由、窗格生命週期與滑鼠測試。未逐一重讀規格中未修改的收合、預覽、workspace 切換和明確關閉情境，完整 App 回歸仍執行上述案例。

| 維度 | 結果 | 摘要 |
| --- | --- | --- |
| 1A Gherkin 品質 | 通過 | 涉及的工作目錄情境描述可觀察的操作與結果。 |
| 1B 測試覆蓋 | 通過 | 六項 E2E 情境均有 可執行的對應測試。啟動案例實際讀取 shell 的 `pwd`。 |
| 1C 測試品質 | 通過 | 修正後的測試檢查 實際 shell 輸出、焦點、保留的 surface 或 Rename 回呼。 |
| 2 提案對齊 | 通過 | 中央終端機已回報目錄時優先採用，尚未回報時使用 workspace 備援。 |
| 3 設計遵循 | 略過 | 本變更的 design 階段為 `skipped`。 |
| 4 程式品質 | 通過 | 獨立審查確認 F11–F15 的修正，未發現新問題。 |
| 5 文件同步 | 待補 | F9、F10 仍為建議。 |

## 前輪修正複查

- **F11、F12** Inspector 有焦點時，Ghostty 快捷鍵及 Edit 選單都阻擋中央 Undo Send。關閉確認卡片若在取消時恢復右側焦點，原先送到中央的取消按鍵會被消耗。
- **F13、F14** 最後一個中央窗格退出後補上的 shell 可執行指令，設定的有限長度命令只啟動一次。中央 tab 從子目錄啟動且未提供 OSC 7 時，右側 shell 從 workspace 目錄啟動。
- **F15** 測試經由 AppKit 視窗派送雙擊，保留只觸發一次 Rename 的斷言，並留時間偵測延遲回呼。原始間歇性失敗的原因尚未定位。

## 文件建議

- **F9** `GLOSSARY.md:121` 與 `beat/CONTEXT.md:43` 的 Right Inspector 分頁清單仍缺「終端機」。
- **F10** `App/README.md:3`、`App/README.md:55` 的 App 概覽與模組說明仍缺「終端機」及其焦點行為。

## 自動化測試

- Gherkin 採預設必測模式，共六個 `@e2e` 情境。無 `@behavior` 情境或需比較的 `.feature.orig`。Feature lint 與變更結構檢查皆通過，後者提示全庫同時有兩個 active changes。
- App E2E 以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼 1。Inspector Terminal 134/134、Liquid Glass 86/86、GPU 25/25、相容性 93/93，`--esc-idle` 20/20（0.69%，低於 1%）。行為案例全數通過。暫存目錄檢查通過，shell 歷史檢查發出非阻擋性提示，原因未確認。唯一失敗為 F16。
- Core 執行完整 `swift test --package-path Core`，退出碼 0。Swift Testing 243 項及 XCTest 8 項全數通過。

## Critical

- **F16** 完整 App 回歸結尾的視窗隔離檢查偵測到預設模式的 `lmux-apptest` 視窗和顯示器重疊。視窗名稱 `lmux`，記錄的位置與大小為 `(22.0, 637.0, 275.0, 172.0)`。此訊息與較早 `--gpu-idle` 階段的隔離失敗屬同一類檢查，兩次出現的測試階段不同，原因尚未定位。應追蹤該視窗的建立與移動，修正離屏隔離並保留原有監測。 `App/scripts/apptest.sh:66`。

## 結果

第 3 輪驗證為 `issues-found`，待修項目為 F16。上輪新增的 F11–F15 已完成複查，F9、F10 仍是文件建議。本輪差異涉及共用的 `Controller.swift`、`MessageActions.swift`、`Model.swift`、`Harness.swift` 與 `apptest.sh`。如需逐項重讀全部規格，可另跑 `/beat:verify inspector-terminal full`。

## F16 修正與回歸

兩次失敗的視窗外框約為主測試視窗的五分之一，寬高比接近。依此推測 macOS 可能將已排序的離屏視窗呈現為縮圖，原始觸發條件尚未獨立重現。離屏 `LmuxWindow` 在排序前套用 AppKit 的 `.transient`，排除 Mission Control 顯示。原有視窗監測與失敗門檻照常執行。

離屏視窗專項新增設定斷言。修正前該斷言失敗，整組 8/9。修正後 9/9。以獨立 `TMPDIR` 跑完整 App 回歸，Inspector 135/135、Liquid Glass 86/86、GPU 25/25、相容性 93/93，視窗隔離、暫存目錄與 shell 歷史檢查均通過。

完整 App 回歸退出碼為 1。唯一失敗為 `big-transcript` 的滑鼠移動延遲檢查，最大 19.81 ms 超過一個 60 Hz 畫格（約 16.67 ms），中位數為 0.71 ms。此輪流程暫停於該回歸結果。

在 `8ad797f` 以獨立 `TMPDIR` 重跑完整 `App/scripts/apptest.sh`，退出碼為 0。`big-transcript` 的滑鼠移動中位數為 0.27 ms，最大 5.74 ms，低於原有 16.67 ms 門檻。`--esc-idle` 測得 0.39%。Inspector Terminal 135/135、Liquid Glass 86/86、GPU 25/25、相容性 93/93，視窗隔離與暫存目錄檢查均通過。測試期間 shell 歷史有變動，腳本列為非阻擋提示，來源尚未確認。
