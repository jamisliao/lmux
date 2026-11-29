---
change: session-scoped-hooks
date: 2026-11-29
sha: 9b3eb74
mode: incremental
round: 3
base: edd381e
findings:
  - { id: F1, severity: CRITICAL, dimension: 3, scenario: "安裝後沒被改過的 shell 啟動檔，解除安裝時還原成安裝前的內容", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:88", fix: "在 App 與 CLI 共用的私有使用者目錄儲存 shell 還原紀錄，保留舊全域 settings 的既有查找路徑，並測試跨 state directory 解除安裝。", status: fixed }
  - { id: F2, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:15", fix: "保留使用者的 Claude 函式，在無法啟用 scoped hook 時阻止清除舊 hook 並提示手動整合方式，加入真實 shell 測試。", status: fixed }
  - { id: F3, severity: CRITICAL, dimension: 2, scenario: "", file: "App/Sources/LmuxUI/HooksSetup.swift:264", fix: "在首次 Claude hooks 套用失敗的提示關閉後接續原有 Codex 引導，並測試這條失敗路徑。", status: fixed }
  - { id: F4, severity: WARNING, dimension: 1B, scenario: "升級後發現全域 settings 還有舊的 Claude hook，提議改成新的安裝方式", file: "App/Sources/lmux-apptest/NewUser.swift:229", fix: "用隔離偏好執行實際啟動、顯示遷移提示、選擇 Not Now 與再次啟動。", status: fixed, reach: reachable }
  - { id: F5, severity: WARNING, dimension: 1B, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "App/Sources/lmux-apptest/NewUser.swift:303", fix: "展開實際確認視窗的檔案差異，驗證兩份 diff 可見後才確認。", status: fixed, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 1C, scenario: "終端機 tab 以外的 claude 不執行 Claude hook", file: "App/scripts/e2etest.sh:125", fix: "把 scoped 案例納入預設 E2E，並以實際 hook 行程標記或外部 Claude argv 驗證未載入 scoped 設定。", status: fixed, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 5C, scenario: "", file: "App/README.md:96", fix: "更新 App 模組 README 的 Claude 安裝、啟動環境與提示卡描述。", status: fixed, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 4, scenario: "解除安裝移除 lmux 啟動區塊", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:93", fix: "根據保存的原始內容，移除可確定由 lmux 插入的相鄰分隔，同時保留使用者新增的內容。", status: fixed, reach: reachable }
  - { id: F9, severity: WARNING, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:102", fix: "規劃時記錄 symlink 實際目標，確認時拒絕套用到不同目標。", status: fixed, reach: reachable }
  - { id: F10, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/NewUser.swift:190", fix: "用不同的使用者設定檔執行實際 Restore 和 Fork，驗證傳入參數順序及 Claude 前後行為。", status: fixed, reach: reachable }
  - { id: F11, severity: SUGGESTION, dimension: 1A, scenario: "", file: "beat/changes/session-scoped-hooks/features/session-scoped-hooks.feature:71", fix: "將巢狀 instance 與取消安裝兩個依賴執行中 App 或視窗的情境標為 @e2e。", status: open, reach: reachable }
  - { id: F12, severity: SUGGESTION, dimension: 5C, scenario: "", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:3", fix: "為 Core 的新公開 hook 設定與遷移介面補充模組文件。", status: open, reach: reachable }
  - { id: F13, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:194", fix: "重現 OSC 7501 行程群組退出，讓 reporter watcher 完成狀態與 header 清理後重跑完整 App 套件。", status: fixed }
  - { id: F14, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:196", fix: "與 F13 一起驗證 reporter 退出後移除 header 的 agent 名稱。", status: fixed }
  - { id: F15, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:797", fix: "重現日文 IME 組字視窗的定位差並校正游標座標驗證。", status: fixed }
  - { id: F16, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:797", fix: "重現拼音 IME 組字視窗的定位差並校正游標座標驗證。", status: fixed }
  - { id: F17, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:615", fix: "在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。", status: fixed }
  - { id: F18, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:615", fix: "在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。", status: fixed }
  - { id: F19, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:615", fix: "在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。", status: fixed }
  - { id: F20, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:615", fix: "在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。", status: fixed }
  - { id: F21, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:497", fix: "重現主要字型 family 不符，檢查測試載入的字型與 fallback。", status: fixed }
  - { id: F22, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:497", fix: "重現主要字型 family 不符，檢查測試載入的字型與 fallback。", status: fixed }
  - { id: F23, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:729", fix: "檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。", status: fixed }
  - { id: F24, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:733", fix: "檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。", status: fixed }
  - { id: F25, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:729", fix: "檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。", status: fixed }
  - { id: F26, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:733", fix: "檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。", status: fixed }
  - { id: F27, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F28, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F29, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F30, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F31, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F32, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F33, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F34, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F35, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F36, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F37, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F38, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:154", fix: "重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。", status: fixed }
  - { id: F39, severity: CRITICAL, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:8", fix: "辨認條件式內及帶有選項終止符的家目錄字面 source，載入自訂 Claude 函式時保留舊 hook，並加真實 shell 遷移回歸。", status: fixed }
  - { id: F40, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:280", fix: "辨認 shell 可執行語法，忽略 quoted heredoc 等資料中的 Claude 函式範例。", status: fixed, reach: reachable }
  - { id: F41, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/HooksSetup.swift:251", fix: "預覽準備失敗時仍接續 Codex，引導完成偏好只在使用者實際決定 Claude 預覽或確認已安裝後寫入。", status: fixed, reach: reachable }
  - { id: F42, severity: WARNING, dimension: 1C, scenario: "在終端機 tab 啟動 claude，sidebar 顯示 agent 狀態", file: "App/scripts/e2etest.sh:59", fix: "啟動 fixture 安裝器時隔離 ZDOTDIR，並在配置暫存目錄後立即掛上清理流程。", status: fixed, reach: reachable }
  - { id: F43, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/HooksSetup.swift:306", fix: "比對 window watcher 的視窗編號，將 headless Claude 錯誤提示留在畫面外，並重跑完整 App 視窗隔離檢查。", status: fixed }
  - { id: F44, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:254", fix: "對照基準版並分析背景 pane 處理工具事件的 CPU，維持原預算並回測相同工作量。", status: fixed }
  - { id: F45, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:271", fix: "量測單筆 hook 的 CPU 熱點並回測現有 1.5 ms 門檻。", status: fixed }
  - { id: F46, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:289", fix: "對照基準版並分析隱藏 pane 的 spinner 標題更新，回測現有 CPU 門檻。", status: fixed }
  - { id: F47, severity: CRITICAL, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:292", fix: "辨認命令替換內的巢狀引號，並在真實 Bash 和 zsh 驗證可辨認的自訂 Claude 函式會保留舊 hook。", status: fixed }
  - { id: F48, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:345", fix: "依未加引號 heredoc 的續行規則辨識結束標記，加入 Bash 和 zsh 的真實遷移測試，驗證舊 hook 保留。", status: fixed }
  - { id: F49, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:670", fix: "確認韓文輸入來源的閒置情境送出正確的 ⇧⌘[，並以原相容性斷言回測。", status: fixed }
  - { id: F50, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:670", fix: "確認韓文組字時 ⇧⌘[ 仍切換到上一個分頁，並保留原相容性斷言。", status: fixed }
  - { id: F51, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [legacy] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F52, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [legacy, composing 가] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F53, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [legacy] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F54, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [legacy, composing 가] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F55, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 1] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F56, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 1, composing 가] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F57, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 1] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F58, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 1, composing 가] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F59, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 5] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F60, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 5] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F61, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 31] ⇧⌘[ previous workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
  - { id: F62, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:145", fix: "固定模擬韓文輸入的括號鍵配置並重跑 [kitty 31] ⇧⌘] next workspace 斷言，驗證快捷鍵觸發分頁動作。", status: fixed }
---

# session-scoped-hooks 第三輪驗證

## 第三輪修正紀錄

- F47、F48 已用真實 Bash 和 zsh 驗證命令替換內的引號及註解、未加引號 heredoc 的續行，以及辨認實際來源檔後保留舊 hook。完整 Core 通過 267 項。
- F49–F62 的模擬測試獨立指定括號鍵配置。完整 App 相容性通過 93/93，獨立 IME 通過 878/878，Claude E2E 通過 72/72。本輪重跑時主機輸入來源為 ABC。
- F45 的 release 重測以原工作量通過 0.391 ms／hook，門檻低於 1.5 ms。未修改的 release 在同次修正期間也曾以 0.406 ms 通過。診斷取樣確認 Claude 事件路徑省掉了 Codex 專用的前景程序查詢，接收器也改為重用讀取緩衝。

完整 App 的功能斷言均通過，整套因 GPU 階段出現一次上屏視窗及 shell history 變動而回傳 1。獨立 GPU 重跑使用 48 次釋放與重建，通過 24/24 及三項隔離檢查。記錄位於 `/private/tmp/lmux-session-apply-round3/logs`，效能單項記錄位於 `/private/tmp/lmux-f45-green.log`。下方保留修正前的第三輪驗證結果。

## 第三輪原始結果

兩位獨立代理驗證 `edd381e..9b3eb74` 的 13 個變更檔。規格檢查聚焦 shell 遷移、App 首次引導與重試、預設 scoped E2E，以及共用 agent 顯示與排程。私有設定生成、遺失設定時的 fallback、提示卡、解除安裝還原和 Codex 設定保存沿用先前的規格審查。完整自動化套件已重跑。

**17 項 CRITICAL、0 項 WARNING、2 項既有建議仍開放。** 新增兩個 shell 遷移缺口及 14 個快捷鍵斷言失敗，單筆 hook CPU 的 F45 再開。第三輪有一項新 WARNING 未立案，同一個 heredoc 結束判斷也可能讓範例函式誤觸遷移保護。

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e` 和 13 個 `@behavior` 情境均有測試對照。無修改既有 feature 的語意比對。F11 持續開放。 |
| 提案與設計 | 首次引導、重試與 scoped E2E 有行為斷言。兩個實際 shell 遷移復現違反保留既有 hook 的設計，見 F47、F48。 |
| 程式碼品質 | 觀察到 onboarding 錯誤處理和 sidebar 顯示狀態的回歸覆蓋。需修正 F47，並處理自動化測試的 F45、F49–F62。 |
| 既有文件同步 | F12 持續開放。 |

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 267/267。 |
| 打包 | 通過。 |
| 完整 `App/scripts/apptest.sh` | 相容性 91/93，F49 和 F50 失敗。OSC 87/87、狀態相關檢查 72/72、CJK 定位、Esc 閒置與三項隔離檢查通過。 |
| 獨立 `App/scripts/imetest.sh` | 通過 858/870，F51–F62 失敗。暫存目錄與 shell history 隔離通過。 |
| 1 pane 與 10 panes 閒置預算 | 均通過。 |
| 效能 `App/scripts/perf_budget.py` | 通過 16/17，僅 F45 超標。完整套件 1.54 ms，單獨重跑 1.66 ms，門檻低於 1.5 ms。背景工具事件 CPU 1.11%，spinner 標題更新 CPU 2.29%，皆通過。 |
| 預設 Claude E2E | 通過 72/72，含 scoped hooks 9/9 和既有流程 63/63。 |
| Beat lint | Schema 和 feature lint 均無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

可見視窗與真實輸入法使用獨立 CI 流程，本輪執行 headless 驗證。記錄位於 `/private/tmp/lmux-session-verify-round3/logs`。

## CRITICAL

- **F45** 單筆 hook CPU 在完整效能套件及隔離重跑均超出原門檻。用同一個工作量分析事件處理成本並回測。 `App/scripts/perf_budget.py:271`
- **F47** 獨立程式碼審查在隔離的 Bash 和 zsh 重現。命令替換內的巢狀引號讓掃描器跨行遮掉實際執行的 `source`。安裝與狀態均回傳 0，舊 hook 被移除，且自訂 `claude` 只收到原始參數。 辨認命令替換內的巢狀引號，並在真實 Bash 和 zsh 驗證可辨認的自訂 Claude 函式會保留舊 hook。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:292`
- **F48** 獨立規格審查在隔離的 Bash 和 zsh 重現。未加引號的 heredoc 需先合併反斜線續行，掃描器卻把第一個實體行當成結束標記，導致內容中的引號遮掉後面的 `source`。實際安裝回傳 0，舊設定變成 `{}`，自訂 `claude` 未收到 `--settings`。 依未加引號 heredoc 的續行規則辨識結束標記，加入 Bash 和 zsh 的真實遷移測試，驗證舊 hook 保留。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:345`
- **F49** 完整 App 的韓文輸入來源閒置情境中，`⇧⌘[` 是唯一失敗的快捷鍵。同一斷言也曾在基準版復現。 確認韓文輸入來源的閒置情境送出正確的 ⇧⌘[，並以原相容性斷言回測。 `App/Sources/lmux-apptest/Compat.swift:670`
- **F50** 完整 App 的韓文輸入來源組字情境中，`⇧⌘[` 是唯一失敗的快捷鍵。同一斷言也曾在基準版復現。 確認韓文組字時 ⇧⌘[ 仍切換到上一個分頁，並保留原相容性斷言。 `App/Sources/lmux-apptest/Compat.swift:670`

獨立 IME 紀錄顯示主機使用注音。模擬韓文配置對標點回傳空值，轉換流程取用了 AppKit 翻譯後的 `「`、`」`，而 Ghostty 的綁定查找 ASCII 括號。完整 App 的失敗和共用的轉換路徑一致，已確認的字元證據來自獨立 IME 紀錄。修正時可固定模擬測試的括號鍵配置，並讓每個方向從明確的分頁開始檢查。 `App/Sources/lmux-imetest/SimulatedIME.swift:193`、`App/Sources/LmuxTerminal/GhosttyInput.swift:119`、`App/Sources/lmux-apptest/Compat.swift:656`

| ID | 獨立 IME 未通過的斷言 |
| --- | --- |
| F51 | [legacy] ⇧⌘[ previous workspace |
| F52 | [legacy, composing 가] ⇧⌘[ previous workspace |
| F53 | [legacy] ⇧⌘] next workspace |
| F54 | [legacy, composing 가] ⇧⌘] next workspace |
| F55 | [kitty 1] ⇧⌘[ previous workspace |
| F56 | [kitty 1, composing 가] ⇧⌘[ previous workspace |
| F57 | [kitty 1] ⇧⌘] next workspace |
| F58 | [kitty 1, composing 가] ⇧⌘] next workspace |
| F59 | [kitty 5] ⇧⌘[ previous workspace |
| F60 | [kitty 5] ⇧⌘] next workspace |
| F61 | [kitty 31] ⇧⌘[ previous workspace |
| F62 | [kitty 31] ⇧⌘] next workspace |

## 保留的建議

- **F11** 巢狀 instance 與安裝確認取消仍標為 `@behavior`，但測試需要執行中的 App 或視窗。
- **F12** Core 尚缺共用 shell 安裝與還原 API 的模組 README。

變更觸及共用的 `ShellStartupInstaller.swift`、`HooksSetup.swift`、`Agent.swift` 和 `Model.swift`。若要重審所有依賴情境，可執行 `/beat:verify session-scoped-hooks full`。

## 收斂判定

本輪未結案數從第二輪原始驗證的 10 項增至 19 項。新增失敗集中在 shell 掃描與測試沿用主機鍵盤配置，另有 F45 再開。下一輪前先人工檢查 `9b3eb74`，確認遷移判斷的安全範圍、模擬輸入隔離，以及 CPU 超標的重現條件。
