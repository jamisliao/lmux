---
change: session-scoped-hooks
date: 2026-11-30
sha: db091c2
mode: incremental
round: 6
base: db5bff7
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
  - { id: F66, severity: CRITICAL, dimension: 2, scenario: "lmux-hook 指令列安裝採用同一套行為", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:431", fix: "讓命令替換掃描器辨識參數展開的語法邊界，並以真實 Bash 和 zsh 回測參數替代值中的 << 能通過首次安裝。", status: fixed }
  - { id: F67, severity: CRITICAL, dimension: 3, scenario: "安裝時一次列出兩邊的變更，同意後才寫入", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:490", fix: "依 Bash 和 zsh 的 ANSI-C 引號規則辨識 heredoc 結束標記，無法判定時保留舊 hook，並以真實 shell 回測首次安裝與有自訂函式的遷移。", status: fixed }
  - { id: F68, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/bundle.sh:55", fix: "查明首次打包寫入 D2Coding-Regular.ttf 時的權限錯誤，確保字型轉換在本機套件的執行環境可以完成，再用原流程回測。", status: fixed }
  - { id: F69, severity: CRITICAL, dimension: 4, scenario: "lmux-hook 指令列安裝採用同一套行為", file: "Core/Sources/LmuxHooks/ShellStartupInstaller.swift:407", fix: "讓 zsh 的雙引號內參數展開保留外層引號語義，並用真實 zsh 回測含單引號的替代值能原樣完成首次安裝。", status: fixed }
---

# session-scoped-hooks 第六輪驗證

## 第六輪修正紀錄

- F69 在真實 zsh 先重現單層與巢狀參數展開的首次安裝失敗。掃描器現在保留外層雙引號語義，依內層命令替換自己的引號規則掃描。三個案例在安裝前後均產生相同的 shell 輸出。
- 使用暫存 home 直接執行修正後的 `lmux-hook install`，確認原啟動檔內容保留，zsh 仍輸出 `it's ready`。
- 完整 Core 269/269、Claude E2E 72/72 和 App session-hooks 50 項均通過。App 與 E2E 記錄位於 `/private/tmp/lmux-session-apply-round6/logs`，Core 記錄位於 `/private/tmp/lmux-apply6-core.log`。

下方保留修正前的第六輪驗證結果。

兩位獨立代理審查 `db5bff7..db091c2`，範圍涵蓋首次安裝、遷移前的 shell 語法掃描及 App 打包發佈。設定生成、外部啟動、fallback、提示卡和解除安裝的規格審查沿用既有結果。Feature 未變更，無需比對 `.orig`。

**1 項 CRITICAL、0 項 WARNING、2 項既有建議仍開放。** 上一輪的 F66、F67、F68 維持結案。完整自動化測試通過，獨立程式碼審查重現 F69。

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 保有 3 個 `@e2e` 和 13 個 `@behavior`。受影響的安裝與遷移情境有可執行測試。F11 持續開放。 |
| 提案與設計 | F66 原有的 `a<<b` 與巢狀參數展開在 Bash 和 zsh 均可完成首次安裝。F67 的巢狀 ANSI-C heredoc 亦可完成首次安裝。頂層遷移案例能識別自訂函式的來源，保留舊設定的原始內容。 |
| 程式碼品質 | F69 阻止含合法 zsh 語法的首次安裝。F68 的完整 release 打包通過，兩套字型皆可註冊。先前 macOS 權限錯誤的原因仍未確認。 |
| 既有文件同步 | ADR 與詞彙表涵蓋既有決策。Core 缺少共用安裝、遷移與還原 API 的模組文件，F12 持續開放。 |

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 268/268。 |
| Release 打包 | 通過，Regular 與 Bold 皆通過 CoreText 註冊檢查。 |
| 完整 `App/scripts/apptest.sh` | 通過。相容性 93/93，GPU 24/24，220 次釋放與重建成功，三項隔離檢查通過。 |
| 獨立 `App/scripts/imetest.sh` | 通過 878/878，暫存目錄與 shell history 檢查通過。 |
| 1 pane 與 10 panes 閒置預算 | 通過，CPU 分別為 0.409% 與 0.260%。 |
| `App/scripts/perf_budget.py` | 通過 17/17，單筆 hook CPU 為 1.06 ms，低於 1.5 ms。Shell history 未變動。 |
| 預設 Claude E2E | 通過 72/72，含 scoped hooks 9/9 與既有流程 63/63。 |
| Beat lint | Schema 與 feature lint 無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

完整 `scripts/test-local.sh` 和 Claude E2E 均回傳 0。記錄位於 `/private/tmp/lmux-session-verify-round6/logs`。本輪執行 headless 套件，可見視窗與真實輸入法由獨立 CI 流程驗證。

## CRITICAL

- **F69** zsh 5.9 可正常讀取 `label="${missing:-it's ready}"`，得到 `it's ready`。兩個版本由各自提交獨立建置並在暫存 home 實際安裝。`db5bff7` 回傳 0 並加入啟動區塊，`db091c2` 回傳 1，回報無法完成語法檢查，啟動檔未加入區塊。新參數展開狀態沒有保留外層雙引號的語義，把文字中的單引號當成開啟引號。此復現適用於 zsh。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:407`、`Core/Sources/LmuxHooks/ShellStartupInstaller.swift:434`

## 保留的建議

- **F11** 巢狀 instance 與取消安裝情境需要執行中的 App 或視窗，目前為 `@behavior`。
- **F12** Core 缺少共用安裝、遷移與還原 API 的模組文件。

## 收斂判定

第五輪原始結果有 5 項開放，本輪有 3 項。修正 F69 後，建議把後續 shell 語法掃描與打包的變更分開。共用檔案 `ShellStartupInstaller.swift` 影響安裝與遷移，可用 `/beat:verify session-scoped-hooks full` 重審全部依賴情境。
