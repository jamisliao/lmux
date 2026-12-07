---
change: preview-liquid-glass
date: 2026-12-07
sha: 94fab0e
mode: full
round: 14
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
  - { id: F22, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/window-watch.swift:174", fix: "以 PID、程序起始時間和視窗編號比對原生 NSWindow 與 WindowServer 記錄，定位並修正無視窗測試出現上屏記錄的路徑，保留現有監測條件後重跑完整 App 套件。", status: fixed }
  - { id: F23, severity: CRITICAL, dimension: 2, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:529", fix: "在摘要更新時以有界讀取計算一般未追蹤文字檔新增行數，並驗證預設 Preview 與 Inspector 收合時的底部統計。", status: fixed }
  - { id: F24, severity: CRITICAL, dimension: 4, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:640", fix: "解析 Git 的局部引號、跳脫與續行語法，再正規化允許的布林設定。驗證 core.filemode=false 時 executable bit 變更不會出現在 Diff。", status: fixed }
  - { id: F25, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/PreviewPersistence.swift:185", fix: "針對 split 且顯示 PaneHeader 的預覽 tab 追蹤真實點擊與 WebKit 導覽，確認未被遮擋的連結會送到 openExternal。", status: fixed }
  - { id: F26, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Tests.swift:1096", fix: "拆開還原 CLAUDE_CONFIG_DIR 與過濾測試用 credential 的兩項斷言，再驗證還原後的 shell 環境。", status: fixed }
  - { id: F27, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/P2Tests.swift:1263", fix: "量測大型 transcript 的 hover 主執行緒路徑，隔離造成最慢樣本超過 16 ms 的成本。", status: fixed }
  - { id: F28, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:657", fix: "固定韓文相容性測試用的括號鍵配置，並確認空閒與組字時 ⇧⌘[ 都切回前一個窗格分頁。", status: fixed }
  - { id: F29, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/imetest.sh:26", fix: "隔離無視窗 IME 的 lmux 與 Ghostty 設定，重跑字型 profile 和實際渲染測試。", status: fixed }
  - { id: F30, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Checklist.swift:729", fix: "從隔離的主題 fixture 量測 Nord 與 Nord Light，並核對終端背景和視窗 chrome 色值。", status: fixed }
  - { id: F31, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:144", fix: "讓模擬韓文配置明確提供未按 Shift 的括號與按 Shift 的大括號，再驗證兩個方向在 legacy 和 Kitty 模式下都切換。", status: fixed }
  - { id: F32, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-imetest/Shortcuts.swift:153", fix: "在隔離的快捷鍵設定下確認 ⌘← 與 ⌘→ 分別送出行首及行尾位元組，釐清是設定干擾還是事件處理退化。", status: fixed }
  - { id: F33, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/imetest.sh:67", fix: "以可歸因的隔離歷史檔重跑 IME，確認測試 shell 沒有寫入真實 ~/.zsh_history。", status: fixed }
  - { id: F34, severity: CRITICAL, dimension: 3, scenario: "透過快捷鍵與標題列／狀態列控制右側 Inspector 展開、收合與分頁切換", file: "App/Sources/LmuxUI/Menu.swift:96", fix: "恢復規格要求的 ⌥⌘B 預設並以 E2E 驗證，或在確認快捷鍵變更後同步對齊 Gherkin、設計、文件與測試。", status: fixed }
  - { id: F35, severity: CRITICAL, dimension: 3, scenario: "待確認面板以原生元件呈現分段 Markdown、Diff、本機引用與 Mermaid 程式碼卡", file: "App/Sources/LmuxUI/AskMermaidRenderer.swift:149", fix: "遵守 Ask 的零 WKWebView 合約並保留原生程式碼卡，或在確認渲染決策後同步更新規格、ADR 與實際渲染測試。", status: fixed }
  - { id: F36, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Sidebar.swift:291", fix: "確認多選關閉對話框取得正確前景程序名稱，讓測試等到 B、C 的程序名皆解析為 sleep 再驗證文字。", status: fixed }
  - { id: F37, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Parity.swift:73", fix: "追蹤捲軸命中目標、滾輪事件轉發與 Ghostty 更新，確認合成事件能使終端捲動位置改變，再重跑 parity 和完整 App 套件。", status: fixed }
  - { id: F38, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/LiquidGlass.swift:339", fix: "重現標題列膠囊雙擊，驗證點擊命中並只觸發一次重新命名。", status: fixed }
  - { id: F39, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:255", fix: "重現背景代理 CPU 超標並保留 1.5% 預算。", status: fixed }
  - { id: F40, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:272", fix: "重現每次 hook 事件的 CPU 超標並保留 1.5 ms 預算。", status: fixed }
  - { id: F41, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/perf_budget.py:290", fix: "重現背景標題動畫 CPU 超標並保留 2.5% 預算。", status: fixed }
  - { id: F42, severity: CRITICAL, dimension: 3, scenario: "切換不同 workspace 時右側 Inspector 與底部狀態列同步切換上下文", file: "App/Sources/LmuxUI/GitDiffService.swift:636", fix: "將 Git 設定查詢納入 generation 取消機制，並驗證切換工作區後該程序在逾時前終止。", status: fixed }
  - { id: F43, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:142", fix: "確認 OSC 7501 代理結束與最後一次 done 回報的順序，讓四個通知與狀態斷言在全套 App 測試穩定通過。", status: fixed }
  - { id: F44, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/P2Tests.swift:1263", fix: "定位完整 App 測試中大 transcript 的 hover 尖峰，讓每次事件達到既有 16 ms 上限。", status: fixed }
  - { id: F45, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:194", fix: "確認 OSC 7501 reporter 被終止後，程序退出監聽能準時把狀態改回 idle 並清除標題。", status: fixed }
  - { id: F46, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/measure_idle.sh", fix: "使待機測試的歷史檔檢查能區分本次測試程序與其他 shell 的寫入，並確認測試 shell 的歷史檔隔離。", status: fixed }
  - { id: F47, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:385", fix: "確認上一批終端狀態回報完成處理，再擷取下一批計數基準，保留各批的拒絕筆數、查詢次數與不產生狀態的驗證。", status: fixed }
  - { id: F48, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/preview-webkit-check-regressions.swift:248", fix: "定位重建子頁面時頁面導覽與上層 CSS 載入的順序，確認返回後成功恢復原本允許的樣式。", status: fixed }
  - { id: F49, severity: CRITICAL, dimension: 3, scenario: "透過快捷鍵與標題列／狀態列控制右側 Inspector 展開、收合與分頁切換", file: "App/Sources/LmuxUI/WindowFooterView.swift:271", fix: "把 Context 儀表接到展開 Inspector 並選取執行記錄的動作，並在 Inspector 收合時以實際點擊驗證。", status: fixed }
  - { id: F50, severity: CRITICAL, dimension: 2, scenario: "", file: "App/Sources/LmuxUI/WindowFooterView.swift:403", fix: "在可容納的底部狀態列顯示 Git 分支與增刪行數，保留 Diff 導覽並測試寬窄配置。", status: fixed }
  - { id: F51, severity: CRITICAL, dimension: 4, scenario: "Git Diff 服務讀取工作區變更統計與檔案 hunks，非 Git 目錄呈現空狀態", file: "App/Sources/LmuxUI/GitDiffService.swift:235", fix: "明確辨識尚無第一筆提交的 HEAD，以同物件格式的空樹比較工作樹，並覆蓋新增檔暫存後再編輯的測試。", status: fixed }
  - { id: F52, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/LiquidGlassWorkbenchTests.swift:93", fix: "提供 Workbench 可見的亮度 helper，並讓缺少背景色時的淺色及深色斷言都失敗。", status: fixed }
  - { id: F53, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:107", fix: "恢復 scripts/ghostty.patch 與 GhosttyKit 的 GPU 狀態 C API，或讓 GPU 測試使用目前支援的等價量測，再跑完整 App 測試。", status: fixed }
---

## 第 14 輪完整驗證

依目前分支選定 `preview-liquid-glass`。上次驗證的 `326b6b3` 已不在 HEAD 的祖先鏈上，本輪完整核對三份功能規格、提案、設計與 97 項任務。兩位獨立代理分別審查規格與程式碼，涵蓋 `5dd126f..94fab0e` 內屬於本變更的實作、本機 6 個已修改的追蹤檔案及未追蹤的 `App/Resources/themes/Hiberbee Light`。SHA 欄位記錄 HEAD，測試結果對應這份工作區狀態。

| 面向 | 結果 |
|---|---|
| Gherkin 與測試覆蓋 | 30 個 E2E、7 個行為場景均有測試參照。Open Menu 與 `.feature.orig` 的差異已對照選單順序、Inspector 預覽、DOM 內容和分割數斷言。底部 Context 點擊缺少實際掛載測試。 |
| 提案與設計 | 預覽候選列仍由目前工作區供應，先前 F4 維持已修正。底部 Context 導覽和寬視窗 Git 摘要有缺口。 |
| 程式碼品質 | 獨立 Git 測試確認尚無提交時的工作樹統計遺漏未暫存修改。Workbench 另有亮度 helper 作用域問題。 |
| Living docs | 已核對 ADR 0002 至 0005、App 與 LmuxHooks 模組文件。詞彙表的底部狀態列描述和目前畫面有差異，手動紀錄的候選列說明已過時。 |

## 待修正的 CRITICAL

- **F49** · `App/Sources/LmuxUI/WindowFooterView.swift:271`。點擊底部 Context 儀表無法開啟執行記錄。儀表沒有按鈕動作，Workbench 直接呼叫控制器的檢查沒有覆蓋這個入口。 把 Context 儀表接到展開 Inspector 並選取執行記錄的動作，並在 Inspector 收合時以實際點擊驗證。
- **F50** · `App/Sources/LmuxUI/WindowFooterView.swift:403`。寬視窗也只顯示 Git 圖示。分支與增刪行數僅存於提示文字和無障礙標籤，與 Liquid Glass 提案及後續 Agent HUD 設計不符。 在可容納的底部狀態列顯示 Git 分支與增刪行數，保留 Diff 導覽並測試寬窄配置。
- **F51** · `App/Sources/LmuxUI/GitDiffService.swift:235`。Git 儲存庫尚無提交時，先暫存新檔再編輯會遺漏未暫存修改。獨立審查以暫存 Git 儲存庫確認，目前命令回報 `+1`，以空樹比較工作樹回報 `+2` 並顯示兩行。 明確辨識尚無第一筆提交的 HEAD，以同物件格式的空樹比較工作樹，並覆蓋新增檔暫存後再編輯的測試。
- **F52** · `App/Sources/lmux-apptest/LiquidGlassWorkbenchTests.swift:93`。未提交的 Workbench 測試呼叫 `luma`，唯一同名定義位於另一個測試函式內。此問題由程式碼審查確認，套件編譯先在 F53 中止。 提供 Workbench 可見的亮度 helper，並讓缺少背景色時的淺色及深色斷言都失敗。
- **F53** · `App/Sources/lmux-apptest/GpuIdle.swift:107`。完整 App 套件編譯報 `cannot find 'ghostty_surface_gpu_resource_state' in scope`。同一符號出現在 `3f6d62a` 與 `2683fc3` 的 Ghostty patch，並在 `b95023e` 的合併結果消失。 恢復 scripts/ghostty.patch 與 GhosttyKit 的 GPU 狀態 C API，或讓 GPU 測試使用目前支援的等價量測，再跑完整 App 測試。

## 自動化結果

| 檢查 | 結果 |
|---|---|
| Core 行為與獨立 hook 延遲 | Swift Testing 331 項、XCTest 30 項通過。獨立延遲測試 1/1，事件送達 p95 11.82 ms。 |
| Release 建置與簽章 | 通過。`codesign -d -r-` 確認簽章 requirement 包含 `certificate leaf`。 |
| App E2E | `App/scripts/apptest.sh` exit 1。編譯在 F53 中止，App 行為斷言尚未執行。 |
| 模擬 IME | 870/870。暫存目錄與 pane history canary 均通過。 |
| 待機 | 1 與 10 個窗格皆通過，CPU 分別為 0.478% 與 0.434%，App RSS 都是 129 MB。 |
| Release 效能 | 17/17。執行期間全域 `~/.zsh_history` 時戳改變，效能工具列為非阻塞警告，無法由這份日誌歸因。 |
| Liquid Glass 結構與 WebKit 原型 | 分開編譯與執行，分別為 19/19、69/69。 |

本輪沿用原有雙主題可見視窗、原生選單與實體 IME 的人工紀錄，並未在目前工作區重新進行人工驗收。

變更 schema lint exit 0，共 3 筆警告。變更的 Gherkin lint exit 0，共 7 筆測試檔辨識警告。Living Gherkin lint exit 1，18 筆錯誤及 77 筆警告。18 筆皆在本變更以外的 living feature，其中 12 筆把 `manual — ` 當成檔名前綴，實際紀錄檔存在，其餘 6 筆缺少 user story。依第 14 輪收斂規則，只新增 CRITICAL。另有兩項程式碼審查警告未立 finding，涉及切換 workspace 後的 sidebar 背景同步，以及未追蹤的淺色主題資產。

測試日誌位於 `/var/folders/x7/cjp9hf6j107_m3ljrj59l2200000gp/T/lmux-test-local.kp9nMNa0J7`。首次沙盒執行因 SwiftPM 無法寫入本機模組快取而在測試前停止，表格採用已重跑的結果。

結果為 **issues-found**，5 個 open CRITICAL、0 個 open WARNING，`diverging=yes`。上輪記錄為 0 個 open。下一輪前先檢查 `b95023e` 的 Ghostty patch 合併、`03c3633` 的底部狀態列改版及未提交的 Workbench 測試。後續變更分開驗證底部導覽與測試基礎設施。
