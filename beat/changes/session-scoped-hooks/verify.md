---
change: session-scoped-hooks
date: 2026-11-29
sha: db5bff7
mode: incremental
round: 5
base: 16561d5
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
---

# session-scoped-hooks 第五輪驗證

## 第五輪修正紀錄

- F66 和 F67 的回歸測試先重現失敗，再用真實 Bash 和 zsh 驗證修正。參數展開中的 `<<` 保持文字含義。ANSI-C heredoc 可以完成首次安裝，頂層 heredoc 後的 `source` 仍能被辨識並阻止舊 hook 遭移除。掃描遇到無法確認的跳脫時會停止遷移。
- F68 重跑舊流程時，在複製 shell integration 到 `lmux.app` 的階段再次收到 macOS 權限錯誤。修正後先在普通暫存目錄組裝完整內容，再簽章和發佈。模擬轉換器無法直接寫入 `.app` 時打包通過，模擬轉換失敗時上一份 bundle 的檔案雜湊與簽章維持有效。macOS 原先拒絕寫入的原因仍未確認。
- `scripts/test-local.sh --quick` 通過 Core 268/268、正常打包、App 快速套件及 IME 878/878。完整 Claude E2E 72/72 通過。記錄位於 `/private/tmp/lmux-session-apply-round5/logs` 和 `/private/tmp/lmux-apply5-e2e.log`。

下方保留修正前的第五輪驗證結果。

兩位獨立代理審查 `16561d5..db5bff7`，範圍包含 shell 遷移保護、CLI 首次安裝，以及閒置與效能 harness 的隔離。其他情境沿用既有規格審查結果，包含設定生成、外部啟動、fallback、提示卡、巢狀 instance 的行為及解除安裝還原。Feature 未變更，沒有 `.orig` 要比對。

**3 項 CRITICAL、0 項 WARNING、2 項既有建議仍開放。** 第四輪修正的 F48、F63、F64、F65 維持結案。

| 面向 | 結果 |
| --- | --- |
| Gherkin 品質與覆蓋 | 3 個 `@e2e` 和 13 個 `@behavior`。受影響的遷移與 CLI 情境均有可執行測試。F11 持續開放。 |
| 提案與設計 | F66、F67 各自阻止有效啟動檔的首次安裝。F67 也能造成舊 hook 被移除，而自訂函式仍優先。 |
| 程式碼品質 | 兩位代理分別在真實 Bash 或 zsh 重測 F48、F63、F64，確認原案例通過。F65 的暫存 shell 回報驗證會拒絕缺少或重複的 pane 回報，並接受不同 pane 的成功回報。 |
| 既有文件同步 | ADR 和詞彙表已涵蓋這次機制，Core 缺少共用安裝與還原 API 的模組文件。F12 持續開放。 |

## 自動化測試

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 268/268。 |
| 打包 | 首次寫入 Regular 字型失敗。單獨重跑成功，兩套字型皆通過 CoreText 註冊檢查。見 F68。 |
| 完整 `App/scripts/apptest.sh` | 通過。相容性 93/93，GPU 24/24，220 次釋放重建成功，三項隔離檢查通過。 |
| 獨立 `App/scripts/imetest.sh` | 通過 878/878，暫存目錄與 shell history 隔離通過。 |
| 1 pane 與 10 panes 閒置預算 | 通過，CPU 分別為 0.363% 與 0.409%。 |
| `App/scripts/perf_budget.py` | 通過 17/17，單筆 hook CPU 1.25 ms，低於 1.5 ms。shell history 檢查通過，先前寫入來源仍未確認。 |
| 預設 Claude E2E | 通過 72/72，含 scoped hooks 9/9 與既有流程 63/63。 |
| Beat lint | Schema 與 feature lint 無錯誤。Feature lint 有 13 筆既有 Swift 測試路徑辨識警告。 |

`scripts/test-local.sh` 因初次打包回傳 1，其餘階段通過。打包成功重跑後才開始閒置與效能量測。記錄位於 `/private/tmp/lmux-session-verify-round5/logs`。本輪執行 headless 套件，可見視窗與真實輸入法由獨立 CI 流程驗證。

## CRITICAL

- **F66** Bash 和 zsh 執行 `label=$(printf %s ${x:-a<<b})` 均得到 `a<<b`。兩個版本從各自提交建置後實際比對，`16561d5` 安裝回傳 0 並加入啟動區塊，`db5bff7` 回傳 1，回報無法完成語法檢查。命令替換掃描器將參數展開內的 `<<` 認成 heredoc 重導向。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:431`
- **F67** Bash 和 zsh 都接受命令替換內的 `cat <<$'EOF'`，但 `db5bff7` 把結束標記辨識為 `$EOF`，使原本可安裝的啟動檔遭拒。頂層亦有同一個解析缺口，已在前一版掃描器重現。實際遷移 fixture 在真正的 `EOF` 和後續單獨一行的 `$EOF` 之間載入自訂函式。兩種 shell 都會載入它，但目前 CLI 會回傳 0、將舊設定改成 `{}`，自訂函式也收不到 scoped 設定。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:490`
- **F68** `scripts/test-local.sh` 首次打包在 `woff-to-ttf.py` 寫入 `D2Coding-Regular.ttf` 時收到 `PermissionError: [Errno 1] Operation not permitted`。數分鐘後單獨重跑打包成功，Regular 與 Bold 均可註冊，未重現原錯誤。完整 App 對 SwiftPM debug harness 的測試已通過，兩組閒置與效能在重建完整 bundle 後開始。 `App/scripts/bundle.sh:55`

## 保留的建議

- **F11** 巢狀 instance 與取消安裝需要執行中的 App 或視窗，目前為 `@behavior`。
- **F12** Core 共用安裝、遷移與還原 API 缺少模組文件。

## 收斂判定

第四輪原始結果有 6 項開放，本輪有 5 項。第五輪仍有可重現的遷移問題。修正本輪項目後，建議將後續 shell 掃描與測試 harness 工作拆開。共用檔案 `ShellStartupInstaller.swift` 影響安裝、狀態與遷移判定。如需重新對照所有規格，可執行 `/beat:verify session-scoped-hooks full`。
