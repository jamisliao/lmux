---
change: session-scoped-hooks
date: 2026-11-27
sha: 79fa511
mode: full
round: 1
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
---

# session-scoped-hooks 驗證報告

第一輪完整驗證以 `79fa511` 為準。規格對照與程式碼審查由兩位獨立代理執行。兩份審查均重現跨 state directory 還原問題，合併為 F1。

結果為 **29 項 CRITICAL**，其中 3 項為程式行為，26 項為實際失敗的測試檢查。另有 **7 項 WARNING** 與 **2 項 SUGGESTION**。需要修正後再歸檔。

## 第一輪修正

已修正 29 項 CRITICAL 與 7 項可觸及的 WARNING。F11、F12 仍為建議事項。

- Shell 安裝與解除安裝共用還原紀錄。回歸測試涵蓋跨 state directory、處理使用者新加的行、遷移前辨認直接宣告及可靜態解析的自訂函式，以及預覽後指向新目標的啟動檔與舊設定檔 symlink。
- App 測試經過遷移提示、兩個安裝位置的 Not Now 持久化，以及實際展開並捲動多檔差異。離屏測試驗證 Not Now、Claude 預覽準備失敗及套用失敗各自接續 Codex 引導入口。
- 預設 E2E 已涵蓋 scoped hooks。探針記錄外部 Claude 的實際參數，並驗證 Restore 和 Fork 都保留使用者設定的順序且執行其 hook。
- OSC reporter 退出測試覆蓋換手到存活的群組行程及最後一個行程退出後清理 header。CJK 定位測試量測 Ghostty 的游標格中點。獨立 IME 套件隔離本機 Ghostty 和 lmux 設定後通過 878/878。

下方為第一輪的原始驗證結果。第二輪由 `/beat:verify session-scoped-hooks` 重驗。

| 驗證面向 | 結果 | 發現 |
| --- | --- | --- |
| Gherkin 層級 | 部分符合 | F11 |
| Gherkin 覆蓋與測試品質 | 部分符合 | F4–F6 |
| 提案對照 | 有落差 | F3 |
| 設計對照 | 有落差 | F1、F2 |
| 程式碼品質 | 有落差 | 交叉確認 F1、F6，另有 F8–F10 |
| 既有文件同步 | 部分符合 | F7、F12。詞彙表與 ADR 0002 有涵蓋這次的決策。 |

## 測試結果

| 檢查 | 結果 |
| --- | --- |
| `swift test`（`scripts/test-local.sh`） | 通過 259 項 |
| `App/scripts/bundle.sh` | 通過 |
| `App/scripts/apptest.sh` | 失敗。scoped hook、遷移、還原，以及暫存檔、shell history 和視窗隔離檢查通過。F13–F16 記錄其餘失敗。 |
| `App/scripts/imetest.sh` | 通過 856/878。F17–F38 記錄失敗案例。 |
| `App/scripts/measure_idle.sh` | 1 pane 與 10 panes 皆通過 |
| `python3 App/scripts/perf_budget.py` | 通過 17/17 |
| `App/scripts/e2etest.sh` | 通過 63/63 |
| `App/scripts/e2etest.sh --session-hooks` | 通過 5/5 |
| Beat lint | Schema 與 feature 皆無錯誤。Feature lint 有 13 筆 Swift 測試路徑命名慣例警告，兩個測試入口均存在且有執行。 |

本機完整測試的記錄位於 `/private/tmp/lmux-session-verify-round1/logs`。本機套件使用 headless App 與模擬 IME。RealWindow 和實體輸入法的可見模式由對應的 CI 流程執行。

## CRITICAL · 程式行為

- **F1 · 3** 兩位代理都重現了此問題。CLI 在 state A 安裝、state B 解除安裝均回傳 0，但未修改過且無結尾換行的 `.zshrc` 多出兩個換行，lmux 建立的檔案也可能殘留。 在 App 與 CLI 共用的私有使用者目錄儲存 shell 還原紀錄，保留舊全域 settings 的既有查找路徑，並測試跨 state directory 解除安裝。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:88`
- **F2 · 3** 真實 zsh fixture 已有轉送參數的 `claude` 函式。安裝及狀態命令均回傳 0，舊 hook 已被移除，接著使用裸 `claude` 時仍未收到 `--settings`。 保留使用者的 Claude 函式，在無法啟用 scoped hook 時阻止清除舊 hook 並提示手動整合方式，加入真實 shell 測試。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:15`
- **F3 · 2** 舊流程在首次確認視窗完成後會接續 Codex 引導。新流程遇到確認後的 Claude 套用失敗，例如檔案已被修改，便跳過引導。 在首次 Claude hooks 套用失敗的提示關閉後接續原有 Codex 引導，並測試這條失敗路徑。 `App/Sources/LmuxUI/HooksSetup.swift:264`

## CRITICAL · 失敗測試

- **F13** 完整 App 的 OSC 7501 行程退出案例失敗。被終止的 reporter 仍呈現 `running`。舊基線也記錄過同一間歇性失敗。 重現 OSC 7501 行程群組退出，讓 reporter watcher 完成狀態與 header 清理後重跑完整 App 套件。 `App/Sources/lmux-apptest/Agents.swift:194`
- **F14** 完整 App 的 OSC 7501 header 清理檢查失敗。行程退出前後均顯示 `my-agent`，與 F13 同次發生。 與 F13 一起驗證 reporter 退出後移除 header 的 agent 名稱。 `App/Sources/lmux-apptest/Agents.swift:196`
- **F15** 日文 IME 的組字視窗 x=142.0，測試預期為 135.0。此前以相同 fixture 比對，未修改的基線也出現相同數值。 重現日文 IME 組字視窗的定位差並校正游標座標驗證。 `App/Sources/lmux-apptest/Compat.swift:797`
- **F16** 拼音 IME 的組字視窗 x=142.0，測試預期為 135.0。此前以相同 fixture 比對，未修改的基線也出現相同數值。 重現拼音 IME 組字視窗的定位差並校正游標座標驗證。 `App/Sources/lmux-apptest/Compat.swift:797`
- **F17** 獨立 IME 測試 `e2e ko profile: primary font = D2Coding` 未通過。觀察到 got Maple Mono NF CN。 在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。 `App/Sources/lmux-imetest/Checklist.swift:615`
- **F18** 獨立 IME 測試 `e2e en profile: primary font = JetBrains Mono` 未通過。觀察到 got Maple Mono NF CN。 在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。 `App/Sources/lmux-imetest/Checklist.swift:615`
- **F19** 獨立 IME 測試 `e2e ko + user Menlo: primary font = Menlo` 未通過。觀察到 got Maple Mono NF CN。 在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。 `App/Sources/lmux-imetest/Checklist.swift:615`
- **F20** 獨立 IME 測試 `e2e en + user Menlo: primary font = Menlo` 未通過。觀察到 got Maple Mono NF CN。 在隔離的 Ghostty 設定下重現字型選擇並校正此 fixture 的期望。 `App/Sources/lmux-imetest/Checklist.swift:615`
- **F21** 獨立 IME 測試 `[D2Coding] primary font family is D2Coding` 未通過。觀察到 got Maple Mono NF CN。 重現主要字型 family 不符，檢查測試載入的字型與 fallback。 `App/Sources/lmux-imetest/Checklist.swift:497`
- **F22** 獨立 IME 測試 `[Menlo+Hangul→D2Coding] primary font family is Menlo` 未通過。觀察到 got Maple Mono NF CN。 重現主要字型 family 不符，檢查測試載入的字型與 fallback。 `App/Sources/lmux-imetest/Checklist.swift:497`
- **F23** 獨立 IME 測試 `[dark] default theme renders Nord background` 未通過。觀察到 pixel=(35, 37, 44) expected=(46, 52, 64)。 檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。 `App/Sources/lmux-imetest/Checklist.swift:729`
- **F24** 獨立 IME 測試 `[dark] window chrome color (from CONFIG_CHANGE) = terminal background` 未通過。觀察到 terminalBackground=Optional((40, 44, 52))。 檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。 `App/Sources/lmux-imetest/Checklist.swift:733`
- **F25** 獨立 IME 測試 `[light] default theme renders Nord Light background` 未通過。觀察到 pixel=(10, 12, 17) expected=(229, 233, 240)。 檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。 `App/Sources/lmux-imetest/Checklist.swift:729`
- **F26** 獨立 IME 測試 `[light] window chrome color (from CONFIG_CHANGE) = terminal background` 未通過。觀察到 terminalBackground=Optional((11, 14, 20))。 檢查 fixture 的實際主題輸入與輸出色值，恢復主題檢查。 `App/Sources/lmux-imetest/Checklist.swift:733`
- **F27** 獨立 IME 測試 `[legacy] ⌘← line start` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F28** 獨立 IME 測試 `[legacy, composing 가] ⌘← line start` 未通過。觀察到 pty="가" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F29** 獨立 IME 測試 `[legacy] ⌘→ line end` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`
- **F30** 獨立 IME 測試 `[legacy, composing 가] ⌘→ line end` 未通過。觀察到 pty="가" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`
- **F31** 獨立 IME 測試 `[kitty 1] ⌘← line start` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F32** 獨立 IME 測試 `[kitty 1, composing 가] ⌘← line start` 未通過。觀察到 pty="가" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F33** 獨立 IME 測試 `[kitty 1] ⌘→ line end` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`
- **F34** 獨立 IME 測試 `[kitty 1, composing 가] ⌘→ line end` 未通過。觀察到 pty="가" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`
- **F35** 獨立 IME 測試 `[kitty 5] ⌘← line start` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F36** 獨立 IME 測試 `[kitty 5] ⌘→ line end` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`
- **F37** 獨立 IME 測試 `[kitty 31] ⌘← line start` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F38** 獨立 IME 測試 `[kitty 31] ⌘→ line end` 未通過。觀察到 pty="" preedit="" actions=16,46。 重現此終端機協定與組字狀態的快捷鍵，驗證應送到 PTY 的序列。 `App/Sources/lmux-imetest/Shortcuts.swift:154`

## WARNING

- **F4 · 1B** 測試直接記錄已提議，未驗證啟動流程確實顯示遷移提示及記住 Not Now。 用隔離偏好執行實際啟動、顯示遷移提示、選擇 Not Now 與再次啟動。 `App/Sources/lmux-apptest/NewUser.swift:229`
- **F5 · 1B** 測試核對資料層的 diff 字串並直接回呼確認。RealWindow 測試只確認收合狀態與取消。 展開實際確認視窗的檔案差異，驗證兩份 diff 可見後才確認。 `App/Sources/lmux-apptest/NewUser.swift:303`
- **F6 · 1C** CI 的預設 E2E 不執行專用模式。專用模式的外部 shell 檢查使用 `scoped.log`，fixture 沒有產生它。 把 scoped 案例納入預設 E2E，並以實際 hook 行程標記或外部 Claude argv 驗證未載入 scoped 設定。 `App/scripts/e2etest.sh:125`
- **F7 · 5C** 模組文件仍描述舊版全域 settings 安裝，以及另一個 Claude 設定目錄的提示。 更新 App 模組 README 的 Claude 安裝、啟動環境與提示卡描述。 `App/README.md:96`
- **F8 · 4** 解除安裝的 fallback 只裁切標記區塊。已有原始內容且使用者只新增其他行時，測試仍預期多餘的空行。 根據保存的原始內容，移除可確定由 lmux 插入的相鄰分隔，同時保留使用者新增的內容。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:93`
- **F9 · 4** 預覽後把 `.zshrc` symlink 指向位元組相同的另一個檔案，現有比對會通過並寫入新目標。 規劃時記錄 symlink 實際目標，確認時拒絕套用到不同目標。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:102`
- **F10 · 4** 專用測試只檢查擷取的指令字串。既有 Fork E2E 沒有附帶使用者的 `--settings`。 用不同的使用者設定檔執行實際 Restore 和 Fork，驗證傳入參數順序及 Claude 前後行為。 `App/Sources/lmux-apptest/NewUser.swift:190`

## SUGGESTION

- **F11 · 1A** 兩個情境都依賴 App 或確認視窗，目前以 `@behavior` 標示。 將巢狀 instance 與取消安裝兩個依賴執行中 App 或視窗的情境標為 @e2e。 `beat/changes/session-scoped-hooks/features/session-scoped-hooks.feature:71`
- **F12 · 5C** App 與 CLI 已呼叫新公開型別，Core 目前沒有模組 README。 為 Core 的新公開 hook 設定與遷移介面補充模組文件。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:3`

## 測試情境

採 Gherkin 驅動，測試要求使用預設值。這次共有 3 個 `@e2e` 及 13 個 `@behavior` 情境，全部具備測試對照。沒有修改既有 feature，因此沒有 `.feature.orig` 語意對照。這是第一輪，沒有上一輪結果可比較。
