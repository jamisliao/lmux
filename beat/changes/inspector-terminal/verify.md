---
change: inspector-terminal
date: 2026-11-29
sha: a1f23ca
mode: incremental
round: 5
base: efd69fc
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
  - { id: F19, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:256", fix: "Trace the OSC 7501 exit watch and make killed reporters return to idle and clear the header without waiting for a title change or polling.", status: fixed }
---

# inspector-terminal 第 5 輪驗證

本輪採增量驗證，範圍為 `efd69fc..a1f23ca`。兩位獨立審查者複查 F17 的閒置量測、F18 的程序群組判斷與測試，以及 F9、F10 的文件現況。六個 Inspector Gherkin 情境與測試對照沒有變更，本輪沿用前輪的規格審查結果，並重跑完整 App 與 Core 測試。

| 維度 | 結果 | 摘要 |
| --- | --- | --- |
| 1A Gherkin 品質 | 沿用 | 六個情境無變更。 |
| 1B 測試覆蓋 | 沿用 | 六個情境都有可執行的 App 測試，測試對照無變更。 |
| 1C 測試品質 | 通過 | 使用同樣的 CPU 門檻，並驗證一個尚未回收的退出成員確實留在群組。 |
| 2 提案對齊 | 通過 | 本輪差異未發現與 Inspector 提案的落差。 |
| 3 設計遵循 | 略過 | design 階段為 `skipped`。 |
| 4 程式品質 | 通過 | 獨立審查確認 F17、F18 的修正，未發現新的 Critical。 |
| 5 文件同步 | 待補 | F9、F10 仍是文件建議。 |

## 複查

- **F17** 等候拖曳前後的排程存檔完成，再執行原有四秒 CPU 取樣與 CVDisplayLink 檢查。本輪拖曳前 0.75%、拖曳後 0.83%，通過原有門檻。最初的 1.18% 超標成因仍未確認。 `App/Sources/lmux-apptest/ZoomClearReorder.swift:240`、`:290`。
- **F18** 程序群組只剩已退出但尚未回收的成員時，緩衝的 `done` 可被接收一次。程序快照失敗或資料不完整時維持保守判斷。本輪重現案例正好發出一次通知，完成狀態、清理和暫停程序檢查均通過。 `App/Sources/LmuxUI/MessageActions.swift:181`、`App/Sources/lmux-apptest/Agents.swift:201`。
- **F9** `GLOSSARY.md` 和 `beat/CONTEXT.md` 的 Right Inspector 分頁清單仍缺「終端機」。
- **F10** `App/README.md` 的概覽與 LmuxUI 模組說明仍缺「終端機」及其焦點行為。

## 自動化測試

- 採預設必測模式，共六項 `@e2e` 情境。Feature lint 與 Beat 結構檢查通過。結構檢查提示全庫同時有兩個 active changes。

- App E2E 以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼 1。Inspector 135/135、Liquid Glass 86/86、GPU 25/25、相容性 93/93。視窗隔離與暫存目錄檢查通過。shell 歷史有變動，腳本列為非阻擋提示，來源未確認。
- Core 執行完整 `swift test --package-path Core`，退出碼 0。Swift Testing 243 項及 XCTest 8 項全數通過。

## Critical

- **F19** OSC 7501 回報程序在工作中被終止後，預期由退出監測自動清理。測試在等待上限內仍看到 `running(nil)`，窗格標題仍是 `my-agent`。兩項斷言屬同一案例，agent 測試共 82 項通過、2 項失敗。此案例早先也曾間歇失敗，根因尚未確認。 `App/Sources/lmux-apptest/Agents.swift:256`、`:259`、`App/Sources/LmuxUI/Agent.swift:690`。

## 結果

第 5 輪結果為 `issues-found`，F19 需要修正。含文件建議在內的開啟項目由上一輪的 4 項降至 3 項。程序群組判斷是共用程式碼，需要逐項重讀全部規格時可另跑 `/beat:verify inspector-terminal full`。F19 完成後，建議將共用的 App 測試穩定性工作拆成獨立變更。

## F19 修正與回歸

新增測試讓 OSC 7501 回報程序的群組首領先退出，另一個成員繼續存活。舊版未接續監測該成員，最後一個成員退出後，窗格仍為 running 且保留原標題，重現清理失敗。修正後，退出監測會在同一群組轉移到存活成員。安裝監測時也會檢查成員是否已退出，延遲回呼則核對群組與監測來源，避免處理已替換的監測。

OSC 7501 專項由 83/86 提升至 86/86。首領退出後仍顯示 running，最後一個成員退出後自動回到 idle 並更新標題，無須更改標題或輪詢。緩衝的 `done` 仍只處理一次，已暫停的成員仍視為存活。

以獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼為 0。OSC 7501 86/86、Inspector Terminal 135/135、GPU 25/25、相容性 93/93。視窗隔離、暫存目錄及 shell 歷史檢查均通過。舊版可透過群組首領先退出的案例重現症狀，上一輪間歇失敗的實際事件順序未留有紀錄。
