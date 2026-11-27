---
change: inspector-terminal
date: 2026-11-27
sha: 240c5c4
mode: full
round: 1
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
---

# inspector-terminal 驗證報告

第一輪完整驗證。兩位獨立審查者分別核對規格與程式品質。審查範圍從 `3e47ec1` 到 `240c5c4`，共 25/25 項實作任務。

| 維度 | 結果 | 摘要 |
| --- | --- | --- |
| 1A Gherkin 品質 | 通過 | 六個情境都描述可觀察的 App 行為。 |
| 1B 測試覆蓋 | 通過 | 六個情境都有可執行測試。 |
| 1C 測試品質 | 部分通過 | 預覽測試在右側 shell 消失時可能跳過核心斷言。 |
| 2 提案對齊 | 部分通過 | 中央預覽頁的目錄可能蓋過 workspace 備援。 |
| 3 設計遵循 | 略過 | 此變更的設計階段標記為 `skipped`。 |
| 4 程式品質 | 有待修正 | 三個工作階段存續問題、兩個焦點與視窗狀態問題，以及一次 Core 測試失敗。 |
| 5 文件同步 | 部分通過 | Glossary、Context 與 App README 的分頁清單需更新。 |

## Critical

- **F1** 只有 Inspector shell 在忙碌時，`⌘Q` 和關閉 workspace 的確認仍只檢查中央窗格。後續清理會終止右側前景工作。應讓退出及工作區關閉確認涵蓋右側 shell，並統一直接關閉時的忙碌判斷。 `App/Sources/LmuxUI/Controller.swift:507`、`App/Sources/LmuxUI/SidebarSelection.swift:111`、`App/Sources/LmuxUI/InspectorTerminal.swift:44`。
- **F2** 最後一個中央 shell 結束，或最後一個中央 tab 被移到另一個 workspace，都能移除原 workspace。前者會終止右側 shell，後者繞過 Inspector 的清理流程。只移除中央 tab 時應保留仍在使用的 Inspector 工作階段。 `App/Sources/LmuxUI/Controller.swift:975`、`App/Sources/LmuxUI/Tabs.swift:246`。
- **F3** cmux 匯入和復原會以中央窗格判斷 workspace 是否尚未使用。使用者只在右側 shell 工作時，該 workspace 仍可能被關閉。 `App/Sources/LmuxUI/CmuxImport.swift:741`、`App/Sources/LmuxUI/CmuxImport.swift:756`。
- **F4** Core 首跑的 `SocketEndToEndTests.latency()` 等待事件逾時，隨後索引超出範圍，測試程序以 signal 5 結束。完整重跑通過，測試失敗尚無穩定重現條件。本變更的程式碼差異未涉及 Core。應保留延遲門檻，讓逾時可回報並安全結束該斷言。 `Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:174`。

## Warning

- **F5** 中央焦點在檔案預覽頁時，右側 shell 會沿用該檔案的上層路徑。提案要求中央終端機無法提供目錄時，採用 workspace 的工作目錄。 `App/Sources/LmuxUI/InspectorTerminal.swift:16`、`App/Sources/LmuxUI/Controller.swift:633`。
- **F6** 取消關閉忙碌的 Inspector shell 後，視窗的 sheet 結束處理會把鍵盤送回中央，使用者下一個指令可能落到中央 shell。 `App/Sources/LmuxUI/Controller.swift:461`、`App/Sources/LmuxUI/InspectorTerminal.swift:55`。
- **F7** 視窗啟用與遮蔽事件只更新中央 surfaces。視窗最小化時右側仍可能繼續渲染，視窗失去焦點時 Ghostty 也可能保留舊焦點狀態。 `App/Sources/LmuxUI/Controller.swift:402`、`App/Sources/LmuxUI/Controller.swift:443`、`App/Sources/LmuxUI/InspectorTerminal.swift:30`。
- **F8** 預覽案例在收合後重新取得右側 surface。若 surface 已消失，條件分支會跳過長路徑點擊、Markdown 渲染及 shell 保留的檢查。 `App/Sources/lmux-apptest/InspectorTerminalPreviewTests.swift:75`。

## Suggestion

- **F9** Glossary 與 Beat Context 仍列出先前的三個 Inspector 分頁。 `GLOSSARY.md:121`、`beat/CONTEXT.md:43`。
- **F10** App README 已記載新快捷鍵，概覽與模組說明仍列出先前的分頁。 `App/README.md:3`、`App/README.md:55`。

## 測試結果

- App E2E 使用獨立 `TMPDIR` 執行完整 `App/scripts/apptest.sh`，退出碼為 0。九個 Inspector 案例 95/95、Inspector Ask 109/109、Preview 153/153、Preview 還原 7/7、GPU 壓力測試 25/25。三列執行中時閒置 CPU 為 0.54%。暫存目錄與離屏視窗檢查通過。
- Core `swift test --package-path Core` 首跑退出碼為 1，完整重跑退出碼為 0。重跑通過 243 個 Swift Testing 測試與 8 個 XCTest 測試。
- Gherkin 驗證採預設必測模式，共六個 `@e2e` 情境。此變更新增 feature，沒有既有情境或 `.feature.orig` 差異需要比對。Feature lint 通過，變更結構檢查有一項同時存在兩個 active changes 的全庫提示。

驗證結果為 `issues-found`。4 項 Critical 待處理，另有 4 項 Warning 和 2 項 Suggestion。


## 修正結果

- **F1–F3** 關閉 workspace 或退出前會檢查忙碌的右側 shell。右側有焦點時可用 Escape 取消 workspace 關閉確認。最後一個中央 tab 退出或移動時，原 workspace 會補上一個中央 shell，並保留原本的右側工作階段。cmux 匯入與復原會保留已有右側 shell 的 workspace。
- **F4** Core 即使遇到事件送達逾時也會安全回報，原有延遲門檻照常執行。控制測試重現原來的索引崩潰，修正後只回報一筆逾時。Core 全套 251 項通過。
- **F5–F8** 中央預覽頁不再提供右側 shell 的工作目錄。焦點和渲染會隨視窗更新，取消原生關閉確認後，原本的 foreground shell 實際收到了下一行鍵盤輸入。預覽案例會驗證收合前後是同一個右側 shell，控制測試已確認會拒絕 shell 遺失。

以獨立 `TMPDIR` 執行完整 App 回歸，Inspector 12 個案例共 126 項全過，設定測試 99/99、GPU 壓力測試 25/25、相容性測試 93/93 與清理檢查均通過。App 回歸退出碼為 1。OSC 7501 reporter 在執行期間被終止後，閒置狀態與標題未及時更新的兩項斷言失敗，與較早的回歸紀錄相同。F1–F8 已有修正與專項測試結果，完整 App 回歸仍待通過。

再次以獨立 `TMPDIR` 執行完整 App 回歸。OSC 7501 agent suite 84/84、Inspector 126/126、GPU 壓力測試 25/25，相容性測試 93/93，暫存目錄與 shell 歷史檢查皆通過。完整回歸退出碼仍為 1，唯一失敗是視窗監測在 `lmux-apptest --gpu-idle` 偵測到測試視窗進入顯示器範圍。

2026-11-28 在原有測試設定下，以獨立 `TMPDIR` 重跑完整 `App/scripts/apptest.sh`，退出碼為 0。Inspector 126/126、GPU 壓力測試 25/25、相容性測試 93/93 均通過。先前失敗的兩項 OSC 7501 檢查通過，視窗監測未再次偵測到測試視窗進入顯示器範圍。暫存目錄與 shell 歷史檢查也通過。
