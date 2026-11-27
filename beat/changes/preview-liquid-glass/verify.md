---
change: preview-liquid-glass
date: 2026-11-26
sha: 2d67b70
mode: incremental
round: 8
base: d8ac864
findings:
  - { id: F1, severity: CRITICAL, dimension: 1B, scenario: "按住 ⌃⌘ 點擊可預覽檔案直接開成預覽 tab", file: "App/Sources/LmuxUI/OpenMenu.swift:33", fix: "Ghostty 只在修飾鍵恰為 ⌘ 時偵測連結（vendor/ghostty/src/Surface.zig:4490、4535），⌃⌘ 分支在正式路徑走不到；改成在 SurfaceView 自行處理 ⌃⌘，或從規格、design Key Decision 1、ADR 0002 移除此捷徑，並補走真實滑鼠事件的測試、更正 manual-verification.md:45", status: fixed }
  - { id: F2, severity: CRITICAL, dimension: 4, scenario: "左側 workspace 卡片顯示彩色識別條與狀態藥丸並保留多選與排序", file: "App/Sources/LmuxUI/SidebarSelection.swift:16", fix: "⇧-click 範圍選取改用 model.filteredWorkspaces 計算，或切換篩選時清除多選，並補「篩選中範圍選取不含隱藏列」的 apptest", status: fixed }
  - { id: F3, severity: CRITICAL, dimension: 4, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:79", fix: "全域選項 --attr-source 只有較新的 git 認得，舊版 /usr/bin/git 會讓 numstat、diff、status 與 --cached 備援全部失敗而顯示乾淨工作樹；失敗時改成不帶此選項重跑或改用環境變數，空 tree hash 改用 git hash-object 取得，並補舊版 git 備援的測試", status: fixed }
  - { id: F4, severity: CRITICAL, dimension: 2, scenario: "切換不同 workspace 時右側 Inspector 與底部狀態列同步切換上下文", file: "App/Sources/LmuxUI/InspectorPreviewPane.swift:57", fix: "將目前工作區的預覽候選清單接到 Inspector 的可點擊檔案列，並測試切換工作區與選取。", status: fixed }
  - { id: F5, severity: CRITICAL, dimension: 2, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/Controller.swift:562", fix: "監聽作用中工作樹的變更並 debounce 更新 Diff，補測外部編輯器存檔後自動刷新。", status: fixed }
  - { id: F6, severity: CRITICAL, dimension: 3, scenario: "切換不同 workspace 時右側 Inspector 與底部狀態列同步切換上下文", file: "App/Sources/LmuxUI/RightInspectorView.swift:306", fix: "切換工作區或 cwd 時清除或依來源限制舊 Git snapshot，並讓 Diff 列的開啟動作核對來源。", status: fixed }
  - { id: F7, severity: CRITICAL, dimension: 3, scenario: "增量解析 Claude 與 Codex 對話紀錄取得模型、Turn 與 Token 用量", file: "App/Sources/LmuxUI/AgentTelemetryStore.swift:55", fix: "保留 Codex 回報的 context 上限，即使缺少模型名稱，並讓分母和百分比使用同一上限。", status: fixed }
  - { id: F8, severity: CRITICAL, dimension: 4, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/Controller.swift:891", fix: "在 Diff 分頁顯示時將待執行的純統計刷新升級為包含 hunks 的刷新，並測試 debounce 期間切換分頁。", status: fixed }
  - { id: F9, severity: CRITICAL, dimension: 4, scenario: "透過快捷鍵與標題列／狀態列控制右側 Inspector 展開、收合與分頁切換", file: "App/Sources/LmuxUI/RootView.swift:305", fix: "保留儲存的偏好寬度，將 Inspector 的實際寬度限制在可用空間內。", status: fixed }
  - { id: F10, severity: CRITICAL, dimension: 4, scenario: "對話紀錄缺少用量欄位或格式損毀行時安全降級不拋錯", file: "Core/Sources/LmuxTranscript/TranscriptIndex.swift:219", fix: "驗證 Claude 與 Codex 用量數值，並對 context、累積輸出及快取費用的整數加總使用溢位檢查。", status: fixed }
  - { id: F11, severity: CRITICAL, dimension: 4, scenario: "左側 workspace 卡片顯示彩色識別條與狀態藥丸並保留多選與排序", file: "App/Sources/LmuxUI/SidebarSelection.swift:15", fix: "在有篩選時以可見工作區建立多選及關閉目標，補測目前工作區被隱藏後的 ⌘-click。", status: fixed }
  - { id: F12, severity: CRITICAL, dimension: 1B, scenario: "", file: "Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:191", fix: "量測 hook 啟動和事件送達的延遲，確認連線與無 socket 的 p95 均達到現有 100 ms 門檻。", status: fixed }
  - { id: F13, severity: CRITICAL, dimension: 1B, scenario: "預設顯示淺色主題並可在淺色與深色之間切換", file: "App/scripts/liquid-glass-mockup-check.swift:123", fix: "為 WKWebView 初始導覽記錄完成、失敗及等待結束時的狀態，確認首次載入後才執行主題斷言。", status: fixed }
  - { id: F14, severity: CRITICAL, dimension: 1B, scenario: "用按鈕或快捷鍵收合與展開 sidebar 及右側 Inspector", file: "App/scripts/liquid-glass-mockup-check-panels.swift:10", fix: "用可觀測的 WKWebView 導覽條件啟動面板互動測試，保留首次等待失敗的診斷資訊。", status: fixed }
  - { id: F15, severity: CRITICAL, dimension: 1B, scenario: "點 sidebar 的 workspace 列切換選取狀態", file: "App/scripts/liquid-glass-mockup-check-inbox.swift:11", fix: "等到原型完成導覽再測試工作區列與未讀通知互動，並保留載入失敗時的診斷資訊。", status: fixed }
  - { id: F16, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Contrast.swift:395", fix: "量測完整矩陣中對比測試的執行時間並恢復到現有 30 秒門檻內。", status: fixed }
  - { id: F17, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/preview-webkit-check-view.swift:31", fix: "以頁面實際完成導覽及標題就緒作為 Markdown 載入測試的判定條件並保留診斷。", status: fixed }
  - { id: F18, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/preview-webkit-check-regressions.swift:19", fix: "記錄 clicktest.html 的導覽結果並確認其完成後才執行後續點擊檢查。", status: fixed }
  - { id: F19, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/preview-webkit-check-regressions.swift:24", fix: "在 HTML 完成載入後驗證無遮擋點擊確實透過 openExternal 回報網址。", status: fixed }
  - { id: F20, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/preview-webkit-check-boundaries.swift:43", fix: "記錄 rootA 首次載入的導覽狀態並驗證初始標題就緒後才測試路徑邊界。", status: fixed }
  - { id: F21, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/apptest.sh:48", fix: "讓暫存目錄檢查能辨認各次測試的目錄，並在各自隔離的暫存根目錄重跑。", status: fixed }
  - { id: F22, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/window-watch.swift:44", fix: "在回報視窗事件時重新核對程序起始時間和當下祖先，記錄 harness root 與父程序並獨立重測。", status: fixed }
  - { id: F23, severity: CRITICAL, dimension: 2, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:529", fix: "在摘要更新時以有界讀取計算一般未追蹤文字檔新增行數，並驗證預設 Preview 與 Inspector 收合時的底部統計。", status: open }
  - { id: F24, severity: CRITICAL, dimension: 4, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:361", fix: "讓隔離設定保留已驗證的 core.filemode 與 core.ignorecase 布林值，補權限位元與大小寫路徑測試。", status: open }
  - { id: F25, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/PreviewPersistence.swift:185", fix: "針對 split 且顯示 PaneHeader 的預覽 tab 追蹤真實點擊與 WebKit 導覽，確認未被遮擋的連結會送到 openExternal。", status: open }
  - { id: F26, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Tests.swift:1096", fix: "拆開還原 CLAUDE_CONFIG_DIR 與過濾測試用 credential 的兩項斷言，再驗證還原後的 shell 環境。", status: open }
  - { id: F27, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/P2Tests.swift:1263", fix: "量測大型 transcript 的 hover 主執行緒路徑，隔離造成最慢樣本超過 16 ms 的成本。", status: open }
  - { id: F28, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:657", fix: "固定韓文相容性測試用的括號鍵配置，並確認空閒與組字時 ⇧⌘[ 都切回前一個窗格分頁。", status: open }
  - { id: F29, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/imetest.sh:26", fix: "隔離無視窗 IME 的 lmux 與 Ghostty 設定，重跑字型 profile 和實際渲染測試。", status: open }
  - { id: F30, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:729", fix: "從隔離的主題 fixture 量測 Nord 與 Nord Light，並核對終端背景和視窗 chrome 色值。", status: open }
  - { id: F31, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "讓模擬韓文配置明確提供未按 Shift 的括號與按 Shift 的大括號，再驗證兩個方向在 legacy 和 Kitty 模式下都切換。", status: open }
  - { id: F32, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "在隔離的快捷鍵設定下確認 ⌘← 與 ⌘→ 分別送出行首及行尾位元組，釐清是設定干擾還是事件處理退化。", status: open }
  - { id: F33, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/imetest.sh:67", fix: "以可歸因的隔離歷史檔重跑 IME，確認測試 shell 沒有寫入真實 ~/.zsh_history。", status: open }
---

# Verify Report — preview-liquid-glass

第 8 輪結果為 **issues-found**，有 **11 個 open CRITICAL、0 個 open WARNING**。上一輪的 19 個 CRITICAL 均通過原問題的複查。本輪另有 2 個實作問題，以及 9 個 App 與 IME 測試問題。

## 範圍

- 上輪 SHA 在 HEAD 歷史中，採增量審查 `d8ac864..2d67b70`。兩位獨立代理分別檢查規格與程式碼品質，複查受 38 個檔案影響的 Inspector、預覽、Diff、Ask、遙測與工作區選取。未受影響的原型視覺規格及其他場景沿用上一輪的審查，原型自動化仍完整重跑。
- Gherkin 採一般測試覆蓋模式，`testing.required` 未設定。活動變更包含 30 個 `@e2e` 與 7 個 `@behavior`。比對 `beat/features/preview/open-menu.feature.orig` 與變更的 `features/open-menu.feature`。對應測試覆蓋選單順序、Inspector 分頁與渲染結果。
- 自動化使用 `2d67b70` 的獨立提交快照及符合 `GHOSTTY_COMMIT` 的既有 Ghostty 建置。主機重啟後重新跑完整套。結果只涵蓋已提交檔案。

## 規格與實作

| 面向 | 結果 |
|---|---|
| Gherkin 品質、覆蓋與斷言 | 活動變更的測試目標均存在。開啟選單的保留分割格斷言從單一 leaf 開始。 |
| Proposal 與 design | 快速預覽、工作區切換、窄視窗與遙測複查通過。Git 新增行總計仍待處理。 |
| 程式碼品質 | Git 隔離設定覆蓋 repo 的檔案模式設定，使 Diff 回報不實差異。 |
| Living docs | ADR 0002–0004 存在。遙測和預覽模組 README、Inspector 寬度說明有同步觀察。 |

## 上一輪 finding 複查

| ID | 本輪結果 |
|---|---|
| F1–F3 | 保留 fixed。 |
| F4–F6 | 目前工作區的快速預覽可點擊。外部存檔刷新統計與 hunks。切換工作區或 cwd 時清除舊 snapshot，開啟動作重新核對來源。 |
| F7–F8 | Codex 回報上限與百分比使用同一分母。切入 Diff 或從 Ask 返回時補抓 hunks。 |
| F9–F11 | Inspector 依可用空間收窄。Token 解析安全處理極值。隱藏工作區不會加入多選或批次關閉。 |
| F12 | Core 通過。Hook 事件與無 socket p95 為 11.97 ms 和 9.69 ms，低於 100 ms。 |
| F13–F15 | 原型主題、面板、通知三組首次載入均通過。 |
| F16 | 對比測試 14/14，28.4 s，低於 30 s。 |
| F17–F20 | 獨立 WebKit 的 Markdown、clicktest 載入、無遮擋點擊與 rootA 載入皆通過。整合 App 分割窗格的點擊另見 F25。 |
| F21–F22 | App 專用暫存根的殘留檢查與視窗監測均通過。系統暫存根唯一一個 `lmux-trust-*` 目錄早於本輪 App 執行。 |

## Open CRITICAL

- **F23** 預設 Preview 或 Inspector 收合時，未追蹤文字檔的新增行數一直延後到打開 Diff 才計算。只有一個三行未追蹤檔也會顯示 `+0… -0`，不符合底部應顯示 Git 增刪總計的規格。 `App/Sources/LmuxUI/GitDiffService.swift:529`
- **F24** 隔離 Git 設定強制開啟 `core.filemode` 與 `core.ignorecase`。獨立審查在 `core.filemode=false` 的測試 repo 確認，變更 executable bit 原本會維持乾淨，隔離設定卻產生 `100644 → 100755` 的差異。Diff 與 Ask 共用此設定。 `App/Sources/LmuxUI/GitDiffService.swift:361`
- **F25** 存在 split 和 PaneHeader 時，預覽頁內真實點擊沒有觸發 `openExternal`，App 預覽為 152/153。獨立 WebKit 檢查與 App 預覽還原均通過。 `App/Sources/lmux-apptest/PreviewPersistence.swift:185`
- **F26** 還原測試的合併斷言失敗，結果 10/11。現有斷言同時檢查 `CLAUDE_CONFIG_DIR` 和整份環境內是否有 `SECRET` 字樣，目前只能確定其中條件未成立。 `App/Sources/lmux-apptest/Tests.swift:1096`
- **F27** 52 MB transcript 的 hover 中位數為 0.85 ms，最慢一次為 20.89 ms，高於 16 ms 門檻。解析總量及記憶體檢查均通過。 `App/Sources/lmux-apptest/P2Tests.swift:1263`
- **F28** App 相容性測試的 `⇧⌘[` 在韓文輸入空閒與組字兩種狀態均未切回前一個窗格分頁。`--compat` 為 91 通過、2 失敗。 `App/Sources/lmux-apptest/Compat.swift:657`
- **F29** IME 的 4 個字型 profile 及 2 個渲染斷言取得 Maple Mono NF CN，與預期 D2Coding、JetBrains Mono 或 Menlo 不符。提交上的腳本沒有指定隔離設定檔。 `App/scripts/imetest.sh:26`
- **F30** IME 深淺主題的 Nord／Nord Light 背景和視窗 chrome 顏色都有失敗，共 4 個斷言。 `App/Sources/lmux-imetest/Checklist.swift:729`
- **F31** 模擬韓文輸入的 `⇧⌘[`／`⇧⌘]` 未被辨識為工作區切換。在多種鍵盤協定下，有些事件還把括號送入 PTY。 `App/Sources/lmux-imetest/Shortcuts.swift:144`
- **F32** 模擬韓文輸入的 `⌘←`／`⌘→` 在 legacy 與多種 Kitty 設定均未送出預期的行首／行尾位元組。 `App/Sources/lmux-imetest/Shortcuts.swift:153`
- **F33** IME 測試完成時 `~/.zsh_history` 的大小或時間戳已變動。現有檢查比較執行前後的全域檔案，日誌無法確認是哪個程序寫入。 `App/scripts/imetest.sh:67`

## 自動化

| 範疇 | 結果 |
|---|---|
| Behavior · `swift test --package-path Core` | exit 0，完整套件通過。 |
| E2E · `App/scripts/apptest.sh` | exit 1，四組失敗見 F25–F28。主 App 522/522，Liquid Glass 86/86，Workbench 55/55，Restore 6/6，Telemetry 87/87，Ask 109/109，對比 14/14，獨立 WebKit 通過，App 預覽 152/153、還原 7/7。GPU idle 24/24，220 次釋放重建全部畫出正確影格。 |
| E2E · `liquid-glass-mockup-check*.swift` | exit 0，69/69。 |
| 補充 · `App/scripts/imetest.sh` | exit 1，838/870。32 個失敗斷言為字型 profile 4、字型渲染 2、主題 4、模擬韓文快捷鍵 22。另有 shell history 檢查失敗。 |

本輪執行無視窗自動化，真實 IME 與手動雙主題視覺驗收未重跑。日誌位於工作區 `App/.build/beat-verify-round8.nfNvhr/logs/`。工作樹的 shell 環境斷言、IME 設定隔離與括號鍵 fixture 調整尚未提交，本輪沒納入。

## Lint 與收斂

- Schema 檢查 exit 0，0 errors、1 個缺省 preset 診斷，採標準強度。
- 活動變更 lint exit 1，2 errors、7 warnings。兩個中文 user story 未被辨識，七個 Swift 測試被檔名規則判為非測試檔。活動變更的測試目標皆存在。
- 全專案 lint exit 1，20 errors、42 warnings。包含其他變更的歷史診斷，其中 `manual — ` 前綴使既有手動驗收紀錄被當成缺檔。
- 第 8 輪依收斂規則只新增 CRITICAL。混用不同入口時的預覽歷史、linked worktree 的 Git metadata 刷新、symlink 預覽按鈕、living docs 與 lint 觀察未新增非阻擋 finding。
- Open CRITICAL 從 19 降至 11，`diverging=no`。本輪觸及多個場景共用的 `GitDiffService.swift`、`Controller.swift`、`PreviewView.swift` 和 `TranscriptIndex.swift`。需重讀全部規格時可用 `/beat:verify preview-liquid-glass full`。

目前仍有阻擋歸檔的問題，下一步為 `/beat:apply preview-liquid-glass fix-from-verify`。
