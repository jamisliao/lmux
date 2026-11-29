---
change: session-scoped-hooks
date: 2026-11-29
sha: 16561d5
mode: incremental
round: 4
base: 9b3eb74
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
  - { id: F48, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:411", fix: "依 Bash 和 zsh 各自的規則判定 <<- 續行及結束標記，或在無法判定時保留舊 hook。使用兩種真實 shell 回測。", status: fixed }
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
  - { id: F63, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:374", fix: "在命令替換內辨識 heredoc 內容，遇到無法判定的語法時保留舊 hook。用真實 zsh 測試會載入自訂 Claude 函式且安裝保留舊 hook。", status: fixed }
  - { id: F64, severity: CRITICAL, dimension: 2, scenario: "lmux-hook 指令列安裝採用同一套行為", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:363", fix: "辨識 ANSI-C 引號中的跳脫單引號。用真實 Bash 和 zsh 回測首次安裝，也確認遇到自訂 Claude 函式時遷移會保留舊 hook。", status: fixed }
  - { id: F65, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:397", fix: "隔離 Ghostty 使用者啟動設定，驗證每個測試 pane 都執行暫存 shell，並在測試子行程退出後檢查實際 history 路徑。", status: fixed }
---

# session-scoped-hooks 第四輪驗證

## 第四輪修正紀錄

- F48、F63、F64 的回歸測試先重現失敗，修正後以真實 Bash 和 zsh 驗證。zsh 的 `<<-` 續行及命令替換內的 heredoc 皆保留舊 hook。含 ANSI-C 引號的啟動檔可以首次安裝，安裝後兩種 shell 仍可正常載入。
- F65 的隔離重現使用暫存 Ghostty 設定，以無害的 `initial-command` 取代首個 pane 的 shell。修正後該指令未執行，暫存 shell 回報正常，缺少預期回報時會失敗。閒置 harness 同樣隔離 Ghostty 設定，並在 App 停止後檢查 history。先前主機 history 變更的寫入來源仍未確認。
- 完整 Core 268/268、App session-hooks、release 打包、兩組閒置預算與 Claude E2E 72/72 通過。完整效能預算 17/17，單筆 hook CPU 0.283 ms，history 未變動。記錄位於 `/private/tmp/lmux-session-apply-round4/logs`，Core 和 E2E 記錄位於 `/private/tmp/lmux-apply4-core.log` 與 `/private/tmp/lmux-apply4-e2e.log`。

下方保留修正前的第四輪驗證結果。

兩位獨立代理重審 `9b3eb74..16561d5` 的九個變更檔所涉及的 shell 遷移保護、事件分流與緩衝、韓文快捷鍵測試。先前對設定生成、外部啟動、fallback、提示、安裝目標、重複安裝與解除安裝的規格審查沿用既有結果。完整自動化套件已重跑。

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e` 和 13 個 `@behavior` 情境均有測試對照。Feature 未變更，F11 持續開放。 |
| 提案與設計 | F64 阻止合法 Bash 和 zsh 設定的首次安裝。F48、F63 會在自訂函式優先時移除舊 hook。 |
| 程式碼品質 | 兩位代理確認原先新增的巢狀引號、註解與一般 heredoc 續行案例在真實 Bash 和 zsh 皆通過。審查未發現事件分流、socket 緩衝或韓文測試設定的新缺口。 |
| 既有文件同步 | 既有 ADR 與詞彙表有相關說明，Core 共用設定及還原介面的文件缺口 F12 持續開放。 |

**4 項 CRITICAL、0 項 WARNING、2 項既有建議仍開放。** F48 再開，新增 F63、F64 與 F65。

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 267/267。 |
| 打包 | 通過。 |
| 完整 `App/scripts/apptest.sh` | 通過。相容性 93/93，兩個韓文快捷鍵情境均通過。GPU 24/24，220 次釋放與重建均成功。暫存目錄、shell history 與視窗可見性檢查均通過。 |
| 獨立 `App/scripts/imetest.sh` | 通過 878/878，前一輪的 12 個括號快捷鍵斷言均通過。兩項隔離檢查通過。 |
| 1 pane 與 10 panes 閒置預算 | 均通過，CPU 分別為 0.434% 與 0.409%。 |
| `App/scripts/perf_budget.py` | 完整套件與單獨重跑均達標 17/17。單筆 hook CPU 分別為 0.574 ms 與 0.628 ms，均低於 1.5 ms，F45 維持結案。首次 shell history 檢查失敗，單獨重跑通過，見 F65。 |
| 預設 Claude E2E | 通過 72/72，含 scoped hooks 9/9 和既有流程 63/63。 |
| Beat lint | Schema 與 feature lint 均無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

`scripts/test-local.sh` 因效能階段的隔離斷言回傳 1。記錄位於 `/private/tmp/lmux-session-verify-round4/logs`。本輪執行 headless 套件，可見視窗與真實輸入法由獨立 CI 流程驗證。

## CRITICAL

- **F48** 再開。zsh 的 `<<-` heredoc 在反斜線續行後，會把下一行帶 tab 的 `EOF` 當成內容。掃描器先合併再移除 tab，提早結束 heredoc，接著被內容中的雙引號遮掉後續 `source`。實際 zsh 確實載入自訂函式，CLI 安裝與狀態均回傳 0，舊設定被改成 `{}`。同一邊界在 Bash 會結束 heredoc。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:411`
- **F63** 兩位代理各自在真實 zsh 重現。命令替換中的 quoted heredoc 內容若含單引號，掃描器會把它當成 shell 引號，跳過後續有效的 `source "$HOME/.claude-functions"`，直到遇到註解裡的單引號與右括號。CLI 回報安裝成功並將舊設定改成 `{}`，自訂函式只收到原始參數，沒有 scoped 設定。前一版 CLI 會阻止同一個遷移。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:374`
- **F64** 首次安裝遭拒。啟動檔只有 `label=$'it\'s valid'` 時，Bash 和 zsh 均正常載入。CLI `status` 回傳 3，`install` 回傳 1，回報無法完成 shell 語法檢查。另一份同時包含有效 `source` 和尾端註解的測試，在本版與前版都會誤刪舊 hook。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:363`
- **F65** 首次完整效能套件發現 `~/.zsh_history` 在量測期間變動，單獨重跑未復現。測試以檔案大小和修改時間判斷，寫入來源待查。獨立程式碼審查發現，效能測試仍會載入使用者的 Ghostty 設定，若設定含 `initial-command`，首個 pane 可繞過暫存 shell 包裝程式。等待 shell 的檢查在逾時後也會繼續。這條路徑能讓隔離失效，尚未確認是本次寫入的原因。 `App/scripts/perf_budget.py:205`、`App/scripts/perf_budget.py:397`

## 保留的建議

- **F11** 巢狀 instance 與取消安裝情境需要執行中的 App 或視窗，目前為 `@behavior`。
- **F12** Core 仍缺共用 shell 安裝、遷移與還原 API 的模組文件。

## 收斂判定

前一輪原始驗證有 19 項開放，本輪有 6 項。第四輪仍有必要修正的遷移問題，這次修正完成後，建議把後續 shell 遷移與 hook 事件效能拆成各自的變更。這次 diff 涉及共用的 `ShellStartupInstaller.swift`、`HookSocket.swift` 與 `Agent.swift`，可用 `/beat:verify session-scoped-hooks full` 重審所有依賴情境。
