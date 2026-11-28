---
change: session-scoped-hooks
date: 2026-11-28
sha: edd381e
mode: incremental
round: 2
base: 79fa511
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
---

# session-scoped-hooks 第二輪驗證

## 第二輪修正紀錄

- F39、F40 的回歸覆蓋條件式 `source`、`source --`、算術位移和不同 heredoc 引號。完整 Core 通過 267 項。
- F41 的 App 測試驗證關閉準備錯誤後仍接續 Codex，修復啟動檔後下次會重新提出 Claude 安裝。
- F42 以外部 `ZDOTDIR` 重跑預設 E2E，72 項通過。模擬 fixture 初始化提早失敗後，暫存目錄成功清理。
- F43 修正前的 App 測試與 window watcher 捕捉到同一個原生 alert 視窗編號。完整 App 重跑通過視窗、暫存目錄與 shell history 隔離。
- F44–F46 的 release 重測以原門檻通過 3/3。背景工具事件 CPU 為 1.20%，每筆 hook 為 1.27 ms，spinner 標題更新為 2.23%。兩個新增的 App 斷言也驗證背景工具事件與未變動的 sidebar 列省略了多餘工作。原版曾在不同系統負載下達標，這些數據僅用於確認通過門檻。

完整 App 重跑仍回傳 1。韓文輸入法的兩個 `⇧⌘[` 斷言已在基準版重現。Esc 後閒置 CPU 的門檻為低於 1%，完整重跑量到 1.10%，隔離重跑量到 1.01%，同樣流程下的基準版量到 1.03%。修正測試記錄在 `/private/tmp/lmux-session-apply-round2`，CPU 預算記錄在 `/private/tmp/lmux-session-cpu-green.log`。下方保留修正前的第二輪驗證結果。

## 第二輪原始結果

以 `79fa511..edd381e` 的 17 個變更檔為範圍。兩位獨立代理分別驗證規格與審查程式碼，重讀了 shell 啟動、解除安裝與還原、舊設定遷移、App 的啟動引導與多檔確認、Claude 的 Restore／Fork，以及相關測試。未變更的提示卡與 hook 設定檔生成邏輯沿用第一輪的規格審查。完整自動化測試已重跑。

**結果為 5 項 CRITICAL、3 項 WARNING 和 2 項保留的 SUGGESTION，歸檔前需修正。** 第一輪原有 29 項 CRITICAL、7 項 WARNING 和 2 項 SUGGESTION。本輪發現總數下降，F11、F12 仍開放。

| 驗證面向 | 結果 |
| --- | --- |
| Gherkin 品質 | F11 仍開放。Feature 含 3 個 `@e2e` 和 13 個 `@behavior` 情境，每個都有測試對照。沒有既有 feature 語意變更需比對。 |
| 情境覆蓋與測試品質 | 實際檢查呈現的 diff、檔案位元組、程序參數、hook 標記、session ID 和 sidebar 狀態。E2E 的 shell 環境隔離缺口見 F42。 |
| 提案與設計 | 一般遷移、確認、取消、重試、還原和 Codex 接續的測試通過。條件式載入自訂 Claude 函式會漏過遷移保護，見 F39。 |
| 程式碼品質 | F39–F41 由獨立審查發現。F43–F46 為實際測試失敗。 |
| 既有文件同步 | App README 已更新，Core 模組文件 F12 仍開放。 |

## 測試結果

| 檢查 | 結果 |
| --- | --- |
| Core `swift test` | 通過 265/265。 |
| `App/scripts/bundle.sh` | 通過。 |
| 完整 `App/scripts/apptest.sh` | 視窗隔離失敗，見 F43。OSC 通過 87/87，相容性通過 93/93，包含上次完整重跑失敗的韓文快捷鍵和已修正的日文／拼音定位。 |
| `App/scripts/imetest.sh` | 通過 878/878，暫存檔與 shell history 檢查也通過。 |
| `App/scripts/measure_idle.sh` | 1 pane 和 10 panes 均通過。 |
| `python3 App/scripts/perf_budget.py` | 通過 14/17。三項 CPU 預算在個別重跑時仍超出門檻，見 F44–F46。 |
| 預設 `App/scripts/e2etest.sh` | scoped hooks 9/9，既有流程 63/63。已涵蓋真實 Claude 外部啟動、Restore 和 Fork。 |
| Beat lint | Schema 與 feature 皆無錯誤，feature lint 有 13 筆既有的 Swift 測試路徑辨識警告。 |

本機採用 headless App 和模擬 IME。可見視窗與真實輸入法另有對應的 CI 流程。完整輸出與效能重跑記錄位於 `/private/tmp/lmux-session-verify-round2/logs`。

## CRITICAL

- **F39** 獨立審查以隔離 HOME 和真實 zsh 重現。`.zshrc` 在 `if source` 條件中載入定義 `claude` 的家目錄檔案時，CLI 安裝與狀態均回傳 0，舊 hook 已被移除，但互動 shell 實際呼叫自訂函式，未帶入 scoped 設定。規格代理另確認 zsh 與 Bash 接受 `source --`，現有掃描將 `--` 誤當檔名。 辨認條件式內及帶有選項終止符的家目錄字面 source，載入自訂 Claude 函式時保留舊 hook，並加真實 shell 遷移回歸。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:8`
- **F43** 完整 App 功能檢查通過，但 window watcher 確認 `lmux-apptest --newuser` 在螢幕上出現一個 260 × 384 的無標題視窗，導致套件回傳 1。上次完整重跑也在相同座標記錄一個同寬的視窗。程式碼審查發現 headless 的原生錯誤提示視窗會被掛成 child window，而離屏位置約束只套用在 460 點寬的自訂 hooks sheet。原生錯誤提示是待確認的來源，監測記錄未辨認出特定提示。 比對 window watcher 的視窗編號，將 headless Claude 錯誤提示留在畫面外，並重跑完整 App 視窗隔離檢查。 `App/Sources/LmuxUI/HooksSetup.swift:306`
- **F44** 18 個隱藏 pane 每秒收到 12 個工具事件時，完整測試 CPU 為 1.88%，獨立重跑 1.80%，預算低於 1.5%。 對照基準版並分析背景 pane 處理工具事件的 CPU，維持原預算並回測相同工作量。 `App/scripts/perf_budget.py:254`
- **F45** 每秒處理 10 個同類工具事件，完整測試每筆 CPU 時間為 1.73 ms，獨立重跑 1.70 ms，預算低於 1.5 ms。 量測單筆 hook 的 CPU 熱點並回測現有 1.5 ms 門檻。 `App/scripts/perf_budget.py:271`
- **F46** 9 個隱藏 pane 每秒更新 spinner 標題 10 次時，完整測試 CPU 為 2.88%，獨立重跑 2.82%，預算低於 2.5%。 對照基準版並分析隱藏 pane 的 spinner 標題更新，回測現有 CPU 門檻。 `App/scripts/perf_budget.py:289`

## WARNING

- **F40** 含有 `claude()` 範例的 quoted heredoc 會使 CLI 拒絕遷移。獨立審查以隔離 fixture 重現 exit 1，實際 shell 仍照常呼叫 Claude fixture。 辨認 shell 可執行語法，忽略 quoted heredoc 等資料中的 Claude 函式範例。 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift:280`
- **F41** 首次 Claude 預覽準備失敗後，關閉錯誤提示會同時記錄 Claude 引導完成。使用者修復設定後再啟動也會略過首次 Claude 安裝畫面。 預覽準備失敗時仍接續 Codex，引導完成偏好只在使用者實際決定 Claude 預覽或確認已安裝後寫入。 `App/Sources/LmuxUI/HooksSetup.swift:251`
- **F42** 預設 E2E 的 fixture 安裝器沿用父 shell 的 `ZDOTDIR`。如果它指向測試 home 之外，安裝器會拒絕遷移，且當時清理 trap 尚未掛上。 啟動 fixture 安裝器時隔離 ZDOTDIR，並在配置暫存目錄後立即掛上清理流程。 `App/scripts/e2etest.sh:59`

## 保留的建議

- **F11** 巢狀 instance 與取消安裝兩個情境仍標為 `@behavior`。啟動遷移提示和 Not Now 的覆蓋現在也經過執行中的 App 視窗，可一併調整標籤。
- **F12** Core 對 App 與 CLI 公開 shell 安裝與還原 API，模組 README 仍待補上。

本輪變更觸及共用的 `HookInstaller.swift`、`HooksSetup.swift`、`Agent.swift` 及 App／E2E 測試入口。若要把這些檔案的所有依賴情境重新納入規格審查，可用 `/beat:verify session-scoped-hooks full`。
