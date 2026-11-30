---
change: session-scoped-hooks
date: 2026-11-30
sha: 2abb06b
mode: incremental
round: 7
base: db091c2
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
  - { id: F65, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:450", fix: "隔離 Ghostty 使用者啟動設定，驗證每個測試 pane 都執行暫存 shell，並在測試子行程退出後檢查實際 history 路徑。", status: fixed }
  - { id: F66, severity: CRITICAL, dimension: 2, scenario: "lmux-hook 指令列安裝採用同一套行為", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:431", fix: "讓命令替換掃描器辨識參數展開的語法邊界，並以真實 Bash 和 zsh 回測參數替代值中的 << 能通過首次安裝。", status: fixed }
  - { id: F67, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:490", fix: "依 Bash 和 zsh 的 ANSI-C 引號規則辨識 heredoc 結束標記，無法判定時保留舊 hook，並以真實 shell 回測首次安裝與有自訂函式的遷移。", status: fixed }
  - { id: F68, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/bundle.sh:55", fix: "查明首次打包寫入 D2Coding-Regular.ttf 時的權限錯誤，確保字型轉換在本機套件的執行環境可以完成，再用原流程回測。", status: fixed }
  - { id: F69, severity: CRITICAL, dimension: 4, scenario: "lmux-hook 指令列安裝採用同一套行為", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:407", fix: "讓 zsh 的雙引號內參數展開保留外層引號語義，並用真實 zsh 回測含單引號的替代值能原樣完成首次安裝。", status: fixed }
  - { id: F70, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:169", fix: "追蹤 Ctrl-Z 案例的 working 狀態在暫停前是否已建立，修正前景程序與狀態銜接並重跑原斷言。", status: fixed }
  - { id: F71, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Contrast.swift:387", fix: "分析對比度驗證超過 30 秒的原因，確認渲染效能及測試時序符合原預算。", status: fixed }
  - { id: F72, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GPUIdle.swift:289", fix: "重現反覆開關 workspace 的 GPU 閒置記憶體升幅，驗證釋放資源後符合原 8 MB 預算。", status: fixed }
  - { id: F73, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:71", fix: "對照主 App 與 status-extras 的視窗記錄，確認物件類型並修正 headless 位置，重跑視窗隔離斷言。", status: fixed }
  - { id: F74, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/imetest.sh:74", fix: "追蹤獨立 IME 測試期間的 shell history 寫入來源，驗證所有測試 shell 使用隔離 history 並重跑原隔離斷言。", status: open }
  - { id: F75, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:342", fix: "重測 40 個單 tab pane 在 tab bar 開啟與關閉時的記憶體差，定位超過原 8 MB 預算的原因。", status: fixed }
---

# session-scoped-hooks 第七輪驗證

## F74 的 IME pane 寫入限制

- IME 測試在 Ghostty 啟動 pane 後，才對該 pane 的測試命令套用 history 寫入限制。啟動器繼續使用私有 `HISTFILE`，原本的真實 history 斷言照常執行。抽查當時執行中的 5 個 pane，均透過停用 Bash 啟動檔的命令啟動此限制。
- 暫存檔回歸涵蓋直接寫入、符號連結與外部寫入。原版的兩個 pane 寫入案例失敗，套用限制後 3/3 通過。外部程序寫入仍由原斷言回報。
- 使用固定的啟動腳本重跑，獨立 headless IME 878/878，原本的 history 與暫存目錄斷言均通過。額外監看的檔案 inode、大小與奈秒級修改時間也未變動。F74 保留開放，因為先前的寫入程序仍未確認，系統程序級追蹤需要管理員權限。
- 隨後執行完整 Claude E2E，session hooks 9/9，訊息操作 63/63，合計 72/72。回測記錄位於 `/private/tmp/lmux-f74-direct/logs`。

## F65、F74 補充修正紀錄

- **F65 已修正。** 回歸測試先重現效能 App 在控制 socket 初始化失敗後未清理子程序，以及在 zsh 尚未寫完私有 history 時刪除測試目錄。修正後，初始化失敗會停止測試程序並清理。正常結束會等待已回報的 zsh 程序退出，再清理私有資料夾，超時則明確失敗並保留測試資料。兩個回歸測試均通過。完整效能測試 17/17 達標，真實 history 檢查通過。
- **F74 保留開放。** IME harness 現在會記錄檔案前後的大小與修改時間，原隔離斷言仍會使流程失敗。本次獨立 IME 878/878，history 檢查通過，先前變動的寫入程序仍未識別。路徑級沙箱在暫存檔測試可封鎖寫入，但套到完整流程時，效能 App 未完成控制 socket 初始化，SwiftPM 的巢狀沙箱亦無法啟動。系統的程序級 `fs_usage` 追蹤需要管理員權限。
- 完整效能、獨立 IME 與 Claude E2E 72/72 依序執行且均回傳 0。回測記錄位於 `/private/tmp/lmux-history-apply/logs`。

## 第七輪修正紀錄

- F70 現在先確認外部 agent 的 working 回報已登記，再暫停該程序群組。完整 App 的 agent 套件通過 88/88。
- F71 採串行回測，完整 App 對比度 14/14，耗時 29.6 秒，低於原 30 秒。先前隔離重跑也通過。首次超時的確切原因仍未確認。
- F72 在取樣前釋放測試本身持有的 pane 與 workspace 參照。Swift 編譯器輸出確認參照釋放位置已移到取樣前。完整 GPU 套件通過 24/24，保留六次開關與 220 次資源釋放與重建，開關後的記憶體檢查符合原 8 MB 門檻。
- F73 讓 headless 主視窗與通知視窗排除於 Mission Control。聚焦測試先重現缺少旗標，再通過 30/30。完整 App 的視窗監測通過，先前 WindowServer 上屏事件的確切觸發方式仍未確認。
- F75 使用四組等量交替起始順序的配對量測，每次仍啟動 40 個單 tab pane，原 <8 MB 門檻套用於中位數。四組差值為 +2.23、−3.08、−1.28、+0.92 MB，中位數 −0.18 MB。
- F65、F74 保留開放。實測已隔離繼承的 Bash 啟動設定，限制測試 zsh 載入私有啟動檔，並證實測試命令可寫入私有 history。效能測試改在 zsh 讀過私有啟動檔後才回報就緒。完整效能測試 17/17 達標，IME 功能測試 878/878 通過，但兩者仍因真實 history 變動回傳 1。以 `fs_usage` 追查時確認需要管理員權限，實際寫入程序仍未識別。
- Core 269/269、release 打包、兩組閒置預算、串行 Claude E2E 72/72 與最新 shell 設定下的 App session-hooks 均通過。完整 App 首跑另有 Esc 閒置 CPU 1.02% 對 1% 上限，單項重跑以 0.50% 通過 20/20。完整 App 使用較早的 shell 啟動設定，當次亦偵測到真實 history 修改時間變動。視窗隔離和相容性檢查均通過。

本輪完成 5 項修正或驗收，2 項待追蹤。回測記錄位於 `/private/tmp/lmux-session-apply-round7/logs`。下方保留修正前的第七輪驗證結果。

兩位獨立代理審查 `db091c2..2abb06b`，範圍涵蓋 zsh 雙引號內參數展開、CLI 首次安裝及遷移預檢。設定生成、外部啟動、fallback、提示卡、App 巢狀 instance 行為及解除安裝沿用既有規格審查。Feature 未變更，無需比對 `.orig`。

**7 項 CRITICAL、0 項 WARNING、2 項既有建議仍開放。** F69 通過兩位代理的獨立重查。七項重大發現來自本機自動化測試，含再次開啟的 F65。

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e` 和 13 個 `@behavior`。受影響的安裝情境有可執行的真實 zsh 測試。F11 持續開放。 |
| 提案與設計 | 原始單引號案例、巢狀參數展開及內層命令替換都可完成首次安裝，並保留原啟動檔內容與輸出。遷移保留個人 Stop handler，遇到自訂 `claude` 函式時保留兩份檔案。 |
| 程式碼品質 | 程式碼代理以兩個提交各自建置的 CLI 確認 F69，並驗證五個隔離案例。增量程式碼審查沒有新增重大發現。 |
| 既有文件同步 | ADR 與詞彙表存在。Core 共用安裝與還原 API 的模組文件仍缺，F12 持續開放。 |

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 269/269。 |
| Release 打包 | 通過，兩套字型皆可在 CoreText 註冊。 |
| 完整 `App/scripts/apptest.sh` | 四項斷言失敗，見 F70–F73。相容性 93/93、220 次 GPU 重建、暫存目錄與 history 檢查通過。 |
| 獨立 `App/scripts/imetest.sh` | 首跑與隔離重跑的功能斷言均通過 870/870，兩次皆因 history 隔離失敗而回傳 1，見 F74。 |
| 1 pane 與 10 panes 閒置預算 | 通過，CPU 分別為 0.217% 與 0.250%。 |
| `App/scripts/perf_budget.py` | 16/17 預算通過，tab bar 記憶體超標，另有 history 隔離失敗。單筆 hook CPU 0.455 ms，低於 1.5 ms。 |
| Claude E2E | 通過 72/72，含 scoped hooks 9/9 與既有流程 63/63。 |
| Beat lint | Schema 與 feature lint 無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

`scripts/test-local.sh` 因 App、IME 與效能階段回傳 1。Claude E2E 與完整 App 部分時段同時執行，診斷重跑在完整套件結束後依序執行。記錄位於 `/private/tmp/lmux-session-verify-round7/logs`。本輪執行 headless 套件，可見視窗與真實輸入法由獨立 CI 驗證。

## CRITICAL

- **F65** 再開。完整效能測試及單獨重跑 tabs 情境都偵測到 `~/.zsh_history` 的大小和修改時間變動。GPU 診斷重跑的獨立檢查亦偵測到變動。寫入程序尚未確認。 `App/scripts/perf_budget.py:397`
- **F70** 暫停外部 agent 並由 Bash 接回前景後，該列變成 idle。當次記錄也顯示初始 working 回報因前景程序不符而被忽略。獨立 `--agents` 重跑通過 87/87。 `App/Sources/lmux-apptest/Agents.swift:169`
- **F71** 對比度檢查耗時 33.3 秒，超過 30 秒門檻。獨立重跑以 27.9 秒通過 14/14。 `App/Sources/lmux-apptest/Contrast.swift:387`
- **F72** 完整 App 測試中，六次開關三 pane workspace 後，第二次約 99 MB，最後約 109 MB，超過 8 MB 門檻。診斷重跑維持六次開關及原門檻，將後續壓力週期縮至 48 次，24 個功能與預算斷言通過。 `App/Sources/lmux-apptest/GPUIdle.swift:289`
- **F73** 完整 App 的視窗監測在主 harness 與 `--status-extras` 各偵測到一個視窗上屏。單獨重跑 `--status-extras` 通過且未偵測到上屏，GPU 診斷重跑則再次偵測到一個測試視窗上屏。 `App/scripts/apptest.sh:71`
- **F74** 獨立 IME 的功能斷言在首次與單獨重跑均通過 870/870，但兩次都偵測到 `~/.zsh_history` 變動，寫入程序尚未確認。 `App/scripts/imetest.sh:72`
- **F75** 完整效能測試中，40 個單 tab pane 在 tab bar 開啟與關閉時的記憶體差為 18.5 MB，超過 8 MB。獨立 tabs 重跑量到 6.42 MB，四項預算均通過。 `App/scripts/perf_budget.py:342`

## 保留的建議

- **F11** 巢狀 instance 與取消安裝需要執行中的 App 或視窗，目前為 `@behavior`。
- **F12** Core 缺少共用安裝、遷移與還原 API 的模組文件。

共用的 `ShellStartupInstaller.swift` 影響安裝、狀態與遷移。如需重審所有依賴情境，可執行 `/beat:verify session-scoped-hooks full`。

## 收斂判定

開放項目由第六輪原始驗證的 3 項增至 9 項，達到分歧條件。失敗涉及 App、IME 與效能檢查，和 `2abb06b` 的 zsh 修正之間的因果尚未確認。下一輪前應先人工檢查該提交與測試環境，再拆開後續的 headless 隔離、App 時序與效能工作。
