---
change: session-scoped-hooks
date: 2026-12-01
sha: 62b6851
mode: incremental
round: 11
base: 62b6851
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
  - { id: F11, severity: SUGGESTION, dimension: 1A, scenario: "", file: "beat/changes/archive/2026-12-01-session-scoped-hooks/features/session-scoped-hooks.feature:71", fix: "將巢狀 instance 與取消安裝兩個依賴執行中 App 或視窗的情境標為 @e2e。", status: open, reach: reachable }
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
  - { id: F71, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Contrast.swift:399", fix: "分析對比度驗證超過 30 秒的原因，確認渲染效能及測試時序符合原預算。", status: fixed }
  - { id: F72, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:392", fix: "重現反覆開關 workspace 的 GPU 閒置記憶體升幅，驗證釋放資源後符合原 8 MB 預算。", status: fixed }
  - { id: F73, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:71", fix: "對照主 App 與 status-extras 的視窗記錄，確認物件類型並修正 headless 位置，重跑視窗隔離斷言。", status: fixed }
  - { id: F74, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/imetest.sh:78", fix: "追蹤獨立 IME 測試期間的 shell history 寫入來源，驗證所有測試 shell 使用隔離 history 並重跑原隔離斷言。", status: fixed }
  - { id: F75, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:342", fix: "重測 40 個單 tab pane 在 tab bar 開啟與關閉時的記憶體差，定位超過原 8 MB 預算的原因。", status: fixed }
  - { id: F76, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:396", fix: "對照完整 App 與獨立 220 次 GPU 重建的分段取樣，找出閒置記憶體成長的條件，並依原 6 MB 門檻重跑完整套件。", status: fixed }
  - { id: F77, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:142", fix: "在完整 App 測試各階段追蹤真實 history 變動的時間與寫入程序，並驗證所有測試 shell 使用私有 history 後重跑原斷言。", status: fixed }
  - { id: F78, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/preview-webkit-check-regressions.swift:337", fix: "追蹤完整 App 測試中的 WebKit 預覽頁面與圖片就緒順序，讓 S4 原本的快取前置驗收可通過。", status: fixed }
  - { id: F79, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:331", fix: "對照八個從未顯示的背景 workspace 各自持有的資源與程序記憶體，找出超過原每個 3 MiB 預算的條件。", status: fixed }
  - { id: F80, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupScanner.swift:10", fix: "辨認 builtin 呼叫的家目錄來源檔，無法檢查時保留舊 hook，並用真實 zsh 與 Bash 驗證自訂函式與舊設定都保留。", status: fixed }
  - { id: F81, severity: CRITICAL, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupScanner.swift:42", fix: "比對函式宣告與來源命令時辨認 shell 續行，並用真實 zsh 與 Bash 驗證這兩種路徑都不移除舊 hook。", status: fixed }
  - { id: F82, severity: CRITICAL, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "App/Sources/LmuxUI/HooksSetup.swift:37", fix: "依實際終端機啟動命令判定登入 shell 與啟動檔，無法判定時保留舊 hook，並覆蓋 Ghostty command 覆寫情境。", status: fixed }
  - { id: F83, severity: CRITICAL, dimension: 4, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "App/Sources/LmuxUI/HooksSetup.swift:397", fix: "App 移除舊 hook 前確認能產生可供 pane 使用的 scoped 設定檔，失敗時保留舊設定並顯示原因。", status: fixed }
  - { id: F84, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupScanner.swift:10", fix: "將移除舊 hook 的條件改為實際 pane 回報本次 scoped 事件，讓靜態掃描未辨認的自訂 claude 函式仍不會造成舊 hook 被移除。", status: fixed }
  - { id: F85, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "App/Sources/LmuxUI/HooksSetup.swift", fix: "用實際 Ghostty pane 驗證 scoped 事件，未收到本次驗證的 scoped 事件就保留舊 hook，並在寫入前確認有效設定與舊檔仍符合預覽。", status: fixed }
  - { id: F86, severity: CRITICAL, dimension: 4, scenario: "", file: "scripts/test-local.sh:41", fix: "將 hook 延遲移至編譯與 Core 功能測試完成後的獨立階段，保留 50 次樣本與原 p95 門檻，超標或缺少量測時回傳失敗。", status: fixed }
---

# session-scoped-hooks 第十一輪驗證

## F86 獨立效能階段回測

- 本機、CI 和新安裝的 pre-push hook 共用同一 runner。Core 功能測試先編譯並跑完，接著以 `--skip-build` 單獨執行原延遲測試。保留 50 次樣本和 p95 小於 100 ms 的門檻。驗證超標、篩選不到測試、Core 先失敗、快速模式、完整模式和只跑 Core 的六種 runner 結果。
- 單獨執行 `scripts/test-local.sh --core-only`，事件收件和無 socket 對照的 p95 分別為 13.73 ms 和 15.16 ms。完整 `scripts/test-local.sh` 分別為 11.54 ms 和 11.86 ms。兩輪均通過 273 項 Core 功能測試和獨立延遲測試。
- 完整本機流程仍回傳 1。App 的八個背景工作區增加 27.0 MiB，超過原 24 MiB 預算，留存 GPU 資源及畫面皆為零。效能預算 17/17 通過，真實 `~/.zsh_history` 的 hygiene 檢查失敗，寫入者未知。Release 打包、IME 878/878 與兩項閒置預算通過。

執行紀錄位於 `/private/tmp/lmux-f86-final.oan0Z1`。

## 遷移修正與延遲定位

- **F84、F85** 改為兩階段遷移。App 先準備啟動區塊，再用新 pane 的前景 Claude 行程回報本次、限時的 scoped 驗證事件。移除前重查目前有效的 Ghostty 設定版本、lmux 設定檔、可辨認的 shell 啟動檔與來源檔、Claude 設定路徑及舊設定。驗證 pane 只增加一個不更新 agent 狀態的驗證 hook。CLI 可準備啟動區塊，完成遷移須透過 App。測試涵蓋只收到舊事件、實際收到 scoped 事件、啟動檔或來源檔變更、個人 hook 保留，以及在 lmux 外啟動 Claude。
- **F86 修正前定位。** 保留 p95 必須低於 100 ms 的斷言與 50 次樣本量。前三次完整 Core 和兩次單項均通過。App 編譯同時執行時重現，事件 p95 170.54 ms。對應樣本在 hook 程式入口前花了 167.32 ms，入口至收件 3.22 ms。沒有 socket 的對照 p95 也達 141.27 ms。串行完整 Core 274/274，事件 p95 21.97 ms。已定位到程式入口前，該段的排程與載入成本尚未拆開。

執行紀錄位於 `/private/tmp/lmux-latency-diagnostic.AWDiEO`。本輪完整 Core 274/274、App session hooks 通過，Claude 遷移 11/11 與訊息操作 63/63，全套 E2E 74/74。其餘完整 App 矩陣仍待獨立驗證。

## 原驗證結果

以上輪驗證的 `62b6851` 為基準。HEAD 相同，增量審查納入該提交上的未提交 App、Core 與 Ghostty patch。兩位獨立代理核對遷移、啟動檔掃描及設定寫入的差異。無關情境沿用第十輪審查，本輪仍執行完整自動化測試。Feature 未改動，沒有 `.feature.orig` 需要比對。

**驗證未通過。3 項 CRITICAL、0 項 WARNING。F11、F12 兩項既有建議繼續開放。**

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e`、13 個 `@behavior` 有可執行測試。上輪四項修正的原回歸案例均通過。F11 標籤建議仍適用。 |
| 提案 | 遷移預覽、確認和 Claude scoped E2E 通過原有流程。 |
| 設計 | 兩種目前可判定的啟動方式，仍可能讓遷移先移除舊 hook。 |
| 程式碼品質 | F80–F83 的原案例已覆蓋。兩位代理找到不同的掃描漏判，併入 F84。兩位也都確認 F85。 |
| 文件 | F12 的 Core 公開介面文件建議繼續開放。 |

## CRITICAL

- **F84** 掃描器漏掉命令字帶引號的靜態來源，以及 `source "$HOME"/.claude-functions` 這類相鄰片段組成的固定路徑。來源檔若定義自訂 `claude`，登入 shell 會保留函式並跳過 scoped hook，但遷移可能已移除舊 hook，違反設計要求。 `Core/Sources/LmuxHooks/ShellStartupScanner.swift:10`、`design.md:67`
- **F85** Ghostty 的 `env` 可替新 pane 設定不同的 `ZDOTDIR`。預覽與確認目前檢查 App 繼承的環境，可能驗過 `~/.zshrc` 並移除舊 hook，實際上新 pane 讀的是另一份啟動檔。已成功寫入的 `LMUX_CLAUDE_SETTINGS` 由 lmux 傳入 pane，該值可覆蓋 Ghostty 的同名設定。 `App/Sources/LmuxUI/HooksSetup.swift:283`、`App/Sources/LmuxUI/HooksSetup.swift:403`
- **F86** 完整本機測試的 Core 階段，hook 行程啟動至事件收件的 p95 量到 188.02 ms，未達小於 100 ms 的門檻。整套結束後用相同程式單獨重跑 Core，p95 12.43 ms，272/272 通過。首跑失敗原因尚未確認。 `Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:191`

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core、release 打包 | 完整本機測試中的 Core 271/272，失敗為 F86。release 打包通過。單獨重跑 Core 272/272。 |
| 完整 App | 通過。F82–F83 回歸通過。OSC 7501 88/88，對比度 14/14（15.5 秒），WebKit S4 快取前置與隔離檢查通過。 |
| GPU | 31/31。六次開關的第二次至末次增加約 7.953 MiB，八個背景工作區增加 23.0 MiB，均低於原預算。兩項都沒有留下畫面。220 次重繪全數通過。 |
| Headless IME | 878/878，history canary 通過。 |
| 閒置與效能預算 | 1 pane 與 10 panes 通過，效能預算 17/17。tab bar 配對中位差 0.984 MB。 |
| Claude E2E | scoped hooks 9/9、訊息操作 63/63，合計 72/72。 |
| Beat lint | Schema 與 feature lint 0 錯誤，feature lint 有 13 筆既有 Swift 路徑辨識警告。 |

App 和 IME 的受控 history 檢查通過。兩階段都觀察到真實 `~/.zsh_history` 變動，仍未確認寫入者。可見視窗與真實輸入法測試未執行。此版本沒有 `scripts/build-docs.py`。測試紀錄與受測程式差異的雜湊位於 `/private/tmp/lmux-verify-r11.uBBbs6/logs`。

依本輪收斂規則，有 1 項新增建議未編號，與無法驗證 shell 時首次啟動重複顯示提示有關。本輪的 CRITICAL 從 4 降至 3。後續若再調整，可把 scoped hook 遷移和一般效能回歸分開追蹤。此次有共用的 Controller、HooksSetup 與 Ghostty patch 差異，如需重審其他相依情境，可另跑 `/beat:verify session-scoped-hooks full`。

---

# session-scoped-hooks 第十輪驗證

## 第十輪修正與回測

- F80、F81 更新 Bash 與 zsh 啟動檔掃描。辨認 `builtin source`、`builtin .` 和合法續行。回歸測試執行暫存家目錄的自訂函式，確認不會因掃描漏判而移除舊 hook，並涵蓋註解、引號與 heredoc。
- F82 使用新 pane 實際採用的 Ghostty 設定判定 shell。測試涵蓋 Bash 命令覆寫、不讀啟動檔的命令，以及主題切換造成的命令變動。安裝只接受可辨認的 zsh 或 Bash 絕對路徑與無參數命令，確認時重新核對原預覽的啟動檔。
- F83 App 在移除舊 hook 前重新產生 scoped 設定。實際確認 sheet 在路徑不可寫時保留舊設定並顯示錯誤，重試則確認先寫入權限為 `0600` 的 scoped 設定，再移除舊 hook。

GhosttyKit 重建成功，完整 Core 272/272，headless App `--session-hooks` 通過，Claude E2E 72/72。這輪 App 回測集中在 session hooks，完整 App 矩陣留待下一輪驗證。執行紀錄位於 `/private/tmp/lmux-apply-f80-83.qTx8wW`。

## 原驗證結果

在 `fix/test-infra-and-gpu-idle` 驗證 `62b6851`。啟動時狀態檔缺少上一輪 SHA，並記錄了與發現清單不符的 CRITICAL 數量。這次採完整審查，輪次延續上一份驗證報告。兩位獨立代理分別核對規格與程式碼。沒有 `.feature.orig` 需要比對。

**驗證未通過。4 項 CRITICAL、0 項 WARNING，另有 F11、F12 兩項既有建議。**

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e`、13 個 `@behavior` 都有可執行測試。F11 的巢狀 instance 與取消安裝情境仍標為 `@behavior`。 |
| 提案 | 主要流程有實作與測試，涵蓋 scoped 設定、pane 環境、hook 遷移、CLI 與提示卡。 |
| 設計 | 載入自訂 Claude 函式時有一條可靜態判定的來源路徑未被辨認，違反保留舊 hook 的設計。 |
| 程式碼品質 | 另有三條路徑可在替代方案尚無法運作時移除舊 hook。 |
| 文件 | 詞彙表、ADR 與 App README 有涵蓋。Core 公開介面的模組 README 建議 F12 仍開放。 |

## CRITICAL

- **F80** 啟動檔用 `builtin source` 載入家目錄裡的檔案時，掃描器可能漏掉該檔案定義的自訂 `claude` 函式。實際啟動會保留自訂函式並跳過 scoped hook，遷移卻仍可移除舊 hook。 `Core/Sources/LmuxHooks/ShellStartupScanner.swift:10`
- **F81** Bash 與 zsh 都接受用反斜線續行的宣告。掃描器把 `function`、`source` 後的空白當成單行文字比對，漏判合法的自訂函式或來源檔。App 與 CLI 的規劃和套用檢查都使用這個掃描器。 `Core/Sources/LmuxHooks/ShellStartupScanner.swift:5`
- **F82** App 以帳號的登入 shell 判斷該修改哪份啟動檔，但 Ghostty 的 `command` 設定可以改用另一個 shell。例如帳號用 zsh、終端機實際啟動 Bash 時，改完 `.zshrc` 就移除舊 hook，新的 Bash tab 仍讀不到啟動區塊。 `App/Sources/LmuxUI/HooksSetup.swift:18`
- **F83** App 寫入 scoped 設定檔失敗時會繼續啟動，pane 也不帶 `LMUX_CLAUDE_SETTINGS`。此時確認遷移仍能移除舊 hook。既有 App fixture 已涵蓋設定檔路徑被目錄佔用造成的寫入失敗。 `App/Sources/LmuxUI/HooksSetup.swift:342`

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core、release 打包 | Core 271/271，打包通過。 |
| 完整 App | 通過。OSC 7501 88/88，對比度 14/14（16.1 秒），WebKit S4 的快取前置與隔離檢查通過。 |
| GPU | 31/31。反覆開關從 99.642 降至 94.408 MiB。八個背景工作區合計增加 8.9 MiB，留存 0 個 swap chain、0 個 Metal queue、0 幀。220 次重繪都正確。 |
| Headless IME | 870/870，history canary 通過。 |
| 閒置與效能預算 | 1 pane 與 10 panes 通過，效能預算 17/17。tab bar 配對中位差 0.859 MB。 |
| Claude E2E | scoped hooks 9/9、訊息操作 63/63，合計 72/72。 |
| Beat lint | Feature lint 0 錯誤，13 筆既有 Swift 測試路徑辨識警告。初始狀態檔的發現數與 SHA 問題由本輪紀錄更正。 |

完整 App 的受控 history 檢查通過。測試期間觀察到真實 `~/.zsh_history` 變動，寫入程序仍未知。此次未執行需要可見視窗的 App 或真實輸入法測試。此版本沒有 `scripts/build-docs.py`。測試紀錄位於 `/private/tmp/lmux-verify-r10.SMpjpo/logs`。

這輪有三項非 CRITICAL 審查意見依輪次規則未新增編號，分別是驗證中繼資料不一致、提示卡測試未實際點擊安裝按鈕，以及 GPU 測試只記錄 workspace 和 pane 物件仍存活。本輪的錄得資料仍顯示 6 個 workspace 和 18 個 pane 在閒置後可觀察，畫面留存為零。

上輪四項 CRITICAL 都已通過回測。本輪四項新 CRITICAL 都落在 `62b6851` 修改的遷移檔案。下一次修正前先人工核對 `6e017bd..62b6851` 的遷移差異，尤其是允許移除舊 hook 的條件。

---

# session-scoped-hooks 第九輪驗證

## 第九輪修正與回測

- **F71** 完整 App 的對比度檢查 14/14，15.5 秒，低於原 30 秒門檻。改用逐位元組比較連續的像素資料，仍要求完整畫面相同。以相同畫面重播 48 次，單比較耗時從 12.177 秒降到 0.045 秒。
- **F72** 修正前，六次開關有 18 個已關閉的 pane 圖層仍持有最後一幀。關閉時清除內容，並在先前排隊的畫面交付結束後再清一次。完整 App 的六輪都確認三個 pane 先繪製，關閉當下與閒置後均為 0 個圖層保留畫面。記憶體從第二次的 106.033 MiB 增至末次的 106.377 MiB，低於原 8 MiB 增幅上限。閒置後仍可觀察到 6 個 workspace 和 18 個 pane 存活，先前記憶體超標的完整成因尚未確定。
- **F78** 重現前一個預覽的網站資料清除與 Markdown 監看重載交錯，令點擊後仍停在起始頁。S4 用專屬的預覽實例保留兩次真實點擊及返回流程。完整 App 確認先載入 `x.html` 並顯示圖片，再切換目錄通過原本的隔離檢查。
- **F79** 修正前，八個未顯示的 pane 已釋放 swap chain 和 Metal queue，但每個圖層仍保留一幀。隱藏圖層時清除內容，並在同步與排隊的畫面交付時檢查是否隱藏。完整 App 確認八個 pane 都已啟動，釋放後留存 0 個 swap chain、0 個 Metal queue、0 幀，合計增加 9.6 MiB，低於原 24 MiB 預算。先前超標的完整成因尚未確定。

GPU 階段通過 31/31，220 次重繪均成功。Claude E2E 通過 72/72。完整 App 在 OSC 7501 reporter 退出後的四個斷言失敗，回傳 1。相同程式單獨重跑 `App/scripts/apptest.sh --agents` 通過 88/88，該次失敗原因尚未確認。執行紀錄與受測程式差異的雜湊位於 `/private/tmp/lmux-r9-apply.FgKNsr/logs`。

## 原驗證結果

`621beb4` 是 `6e017bd` 的祖先，本輪採增量審查，納入尚未提交的 App、IME 和 Ghostty 原生查詢變更。兩位獨立代理分別驗證規格與程式碼。本輪重審共用 shell fixture、App 與 IME 的 history 驗收、原 220 次 GPU 門檻與資源診斷。其餘情境沿用先前審查，Feature 未修改，略過 `.orig` 語意比對。

**驗證未通過。3 項原發現已關閉，目前 4 項 CRITICAL、0 項 WARNING，另有 F11、F12 兩項既有建議。**

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e`、13 個 `@behavior`。受影響的行為有可執行測試。 |
| 提案與設計 | 受控 App 和 IME history 仍是失敗閘門，真實歷程變動保留寫入者未知的警告。App hook 安裝的暫存 home、視窗及暫存目錄檢查仍在。 |
| 程式碼品質 | Ghostty 在 renderer 鎖內讀取 swap chain 與 Metal queue。每輪結果包括資源狀態，保留原 220 次及 6 MiB 預算。背景 workspace 與開關 workspace 是各自獨立的斷言。 |
| 既有文件同步 | F11、F12 沿用。新增的非重大審查備註依第九輪收斂規則不開新項。 |

## 重查通過

- **F74** 已關閉。完整 IME 878/878，真實 pane 的 canary 寫入被拒絕，暫存檔位元組一致。真實 history 變動仍出現在警告，先前寫入程序未確認。 `App/scripts/imetest.sh:78`
- **F76** 已關閉。完整 App 的 220 次重建畫面均通過，55 輪都讀到兩種資源釋放，閒置記憶體低點 111.2 → 92.7 MiB，低於原 6 MiB 增幅上限。歷史 +11.3 MiB 的原因仍未知。 `App/Sources/lmux-apptest/GpuIdle.swift:396`
- **F77** 已關閉。完整 App 實際執行受控驗收，真實 pane 使用暫存 home、私有 history 可寫、模擬使用者的 history 原樣。真實 history 變動另留警告，原寫入者未確認。 `App/scripts/apptest.sh:116–142`

## CRITICAL

- **F71** 重新開啟。完整 App 對比度 13/14，37.4 秒超過原 30 秒門檻。串行單獨重跑 14/14，耗時 29.0 秒。 `App/Sources/lmux-apptest/Contrast.swift:387`
- **F72** 重新開啟。三 pane workspace 開關六次後，相較第二次的約 101 MiB，末次約 111 MiB，超過原 8 MiB。 `App/Sources/lmux-apptest/GpuIdle.swift:348`
- **F78** 新增。完整 App 的 WebKit S4 前置檢查未成功載入測試頁面和圖片，無法確認該輪已建立圖片快取。串行單獨重跑時，S4 頁面與圖片都載入成功，預覽套件回傳 0。 `App/scripts/preview-webkit-check-regressions.swift:308`
- **F79** 新增。八個從未顯示的背景 workspace，在相同程式差異的前次單項執行量到 +26.7 MiB，在更早完整 App 執行量到 +28.1 MiB，皆超過合計 24 MiB。這輪完整 App 為 +10.0 MiB。保留間歇性失敗及對應資料。 `App/Sources/lmux-apptest/GpuIdle.swift:320`


## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core、release 打包 | Core 269/269，release 打包通過。 |
| 完整 App | 受控 history、真實檔案觀察、視窗與暫存目錄檢查完成。App 階段因對比度、WebKit 前置條件與 workspace 開關預算回傳 1。 |
| Headless IME | 878/878，canary 通過。 |
| 閒置與效能預算 | 兩項閒置測試通過。效能預算 17/17，tab bar 配對中位差 5.14 MiB，history 檢查通過。 |
| Claude E2E | scoped hooks 9/9、訊息操作 63/63，合計 72/72。 |
| Beat lint | Schema 和 feature lint 均無錯誤。有 13 筆既有 Swift 測試路徑辨識警告。 |

`scripts/build-docs.py` 在此提交不存在。可見 App 視窗與真實輸入法套件未執行。紀錄位於 `/private/tmp/lmux-session-verify-round9.QLVnhB/logs`，其中 `worktree.sha256` 記錄本次受測程式差異。F79 的單項證據位於 `/private/tmp/lmux-renderer-evidence.zEolDE/gpu-final.log`。

共用的 `App/scripts/isolated-shell.sh`、`App/scripts/apptest.sh` 與 `scripts/ghostty.patch` 涉及多個相依情境。如需重審其餘規格，可執行 `/beat:verify session-scoped-hooks full`。

上一輪有 3 項 CRITICAL，本輪有 4 項。F71、F72 重新開啟，F78、F79 新增，達到分歧條件。先人工核對 `6e017bd` 與最新未提交的測試差異，再決定如何分開追蹤對比度、WebKit 與兩個不同的 GPU 預算。這些失敗與最新差異的因果仍未確認。

---

# session-scoped-hooks 第八輪驗證

`2abb06b` 是 `621beb4` 的祖先，本輪採增量審查。兩位獨立代理檢查 App 視窗行為、測試啟動器、IME pane 隔離及效能量測。其餘 hook 行為沿用先前的規格審查。Feature 未修改，略過 `.orig` 比對。自動化測試依計畫完整執行。

**驗證未通過。3 項 CRITICAL、0 項 WARNING，另有 F11 與 F12 兩項既有建議。**

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 有 3 個 `@e2e` 與 13 個 `@behavior`。受影響的 App 與 Claude 行為有可執行測試。 |
| 提案與設計 | 增量審查未發現新增偏差。隔離 shell 使用私有 history，App 的主視窗與通知視窗僅在 headless 啟用 `.transient`。 |
| 程式碼品質 | 所有 IME 測試 pane 的命令都經過寫入限制，原 history 斷言仍會在檔案變動時拒絕此次執行。獨立審查無新增 CRITICAL。 |
| 既有文件同步 | 增量內無公開介面變更。F11、F12 沿用先前審查。 |

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core、release 打包 | Core 269/269，打包通過。 |
| 完整 App | GPU 閒置壓力的記憶體斷言和真實 history 斷言失敗。開關 workspace、暫存目錄與視窗隔離通過。 |
| Headless IME | 功能 870/870，暫存目錄檢查通過。真實 history 斷言失敗。 |
| 閒置與效能預算 | 1 pane、10 panes 閒置預算通過。效能預算 17/17，tab bar 配對中位差 7.55 MB，history 斷言通過。 |
| Claude E2E | scoped hooks 9/9、訊息操作 63/63，合計 72/72。 |
| Beat lint | Schema 與 feature lint 無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

`scripts/test-local.sh` 回傳 1（App、IME），`App/scripts/e2etest.sh` 回傳 0。`scripts/build-docs.py` 在此提交不存在。可見 App 視窗與真實輸入法套件未執行。記錄位於 `/private/tmp/lmux-session-verify-round8.1uXQoA/logs`。

## CRITICAL

- **F74** 持續開放。IME 的真實 history 在執行期間從 855733 增至 855888 bytes。中繼資料監看捕捉到多次變動，在事後開檔抽樣未取得寫入程序。該路徑是一般檔案。 `App/scripts/imetest.sh:86`
- **F76** 完整 App 的 220 次 GPU 資源釋放與重建，閒置記憶體從 114.0 升至 125.3 MB，增加 11.3 MB，超過 <6 MB 預算。全部畫面重建通過。當時另有不同工作目錄的 App 測試在跑，因果未確認。等兩組已知 App 測試結束後單項重跑，維持原 220 次與 6 MB 門檻，24/24 通過（109.2 → 109.1 MB）。當次有一個顯示器，完整套件的 GPU 階段記錄三個顯示器。完整套件的失敗仍列為 CRITICAL。 `App/Sources/lmux-apptest/GpuIdle.swift:318`
- **F77** App 完整套件的真實 history 從 855662 增至 855733 bytes，外部與測試子程序的歸因仍未確認。 `App/scripts/apptest.sh:78`

## 審查備註

- 程式碼審查用暫存檔重現一項 WARNING。`history_stamp` 在 history 是符號連結時只比較連結的中繼資料，會漏掉外部程序寫入目標。第八輪的迭代規則不新增 WARNING，本機實際路徑為一般檔案。 `App/scripts/isolated-shell.sh:39`
- Task 11 的既有提示卡測試有斷言動作文案，未實際點擊並驗證安裝 sheet。提示卡與 sheet 路由未變更，Gherkin 的提示行為仍有覆蓋。 `App/Sources/lmux-apptest/NewUser.swift:625`
- F11 與 F12 仍是既有建議。共用的 `isolated-shell.sh`、`Controller.swift` 涉及多組測試，有需要時可用 `/beat:verify session-scoped-hooks full` 重審全部相依情境。

第七輪原始驗證有 7 項 CRITICAL，第八輪有 3 項，F74 再現，未達分歧門檻。變更已到第八輪，後續應把 headless history 歸因與 GPU 效能工作拆開追蹤。

## 第八輪補充修正與回測

- 修正 App 與 IME 共用的 `history_stamp`，讓它讀取符號連結目標的中繼資料。暫存檔回歸先重現漏報，修正後可偵測目標被外部寫入。IME 的直接 wrapper 拒絕寫入保護路徑及其解析後目標，私有 history 仍可寫。
- **F74 持續開放。** 獨立 headless IME 通過 870/870，原本的 history 和暫存目錄斷言均通過。先前的真實 history 寫入程序仍未確認。
- **F76 持續開放。** 兩次完整 App 的原 220 次斷言都通過。首次取樣為 125.1 → 117.2 MB，最終為 96.8 → 97.2 MB，最終 GPU 階段 24/24。上輪 +11.3 MB 未重現，觸發條件仍未確認。首次另外有背景 workspace 3 MB 門檻失敗，最終 GPU 階段通過該檢查。
- **F77 持續開放。** 首輪 App 在 `--latency` 階段偵測到 history inode 被替換、檔案縮小。該測試使用 `cat` sink，事後開檔抽樣沒有識別寫入程序。最終完整 App 的 history 大小、inode 與奈秒級修改時間從頭到尾相同。系統層級追蹤仍需要管理員認證。
- 首次試驗把 `ZDOTDIR` 傳給整個 App 後，Claude 遷移拒絕 fixture。撤回該設定後，Claude hooks 專項與最終完整 App 通過。暫存檔試驗也確認歷程寫入限制會阻止相容性測試所需的 `top` 啟動，因此限制用於 IME 測試命令。
- Claude E2E 通過 72/72。記錄位於 `/private/tmp/lmux-apply-r8.ZYC5kx/logs` 與 `/private/tmp/lmux-apply-r8.ZYC5kx/final-app/logs`。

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
