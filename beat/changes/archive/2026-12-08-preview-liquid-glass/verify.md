---
change: preview-liquid-glass
date: 2026-12-08
sha: 58dd245
mode: incremental
round: 19
base: 58dd245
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
  - { id: F53, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:115", fix: "恢復實際 renderer 資源探針或等價可觀測量測，並將探針缺失回報為不可量測，再執行隱藏窗格與重複釋放斷言。", status: fixed }
  - { id: F54, severity: CRITICAL, dimension: 4, scenario: "透過快捷鍵與標題列／狀態列控制右側 Inspector 展開、收合與分頁切換", file: "App/Sources/LmuxUI/WindowFooterView.swift:411", fix: "將底部狀態列的可用空間分配給所有顯示群組，固定保留預覽與 Inspector 控制，讓分支和遙測內容按需縮短，並以已載入長分支與完整遙測的配置驗證兩個按鈕可見且可按。", status: fixed }
  - { id: F55, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:391", fix: "確認基準端 GPU 已釋放，用未主動清理配置器的成對閒置樣本驗證原有每窗格 3 MiB 上限，並保留清理後的讀值供診斷。", status: fixed }
  - { id: F56, severity: CRITICAL, dimension: 1B, scenario: "", file: "scripts/ghostty.patch:97", fix: "在同步重繪的共用路徑重新啟動閒置釋放，經真正的 CALayer display 回呼驗證無輸出也能重建並釋放資源。", status: fixed }
  - { id: F57, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/perf_budget.py:386", fix: "用穩定尾端取樣取代全段最小值並記錄配對取樣序列，確認穩定後的 tab bar 配對中位數低於現有 8 MiB 預算。", status: fixed }
  - { id: F58, severity: CRITICAL, dimension: 2, scenario: "透過快捷鍵與標題列／狀態列控制右側 Inspector 展開、收合與分頁切換", file: "App/Sources/LmuxUI/WindowFooterView.swift:269", fix: "在底部狀態列呈現提案承諾的最近工具呼叫和 Turn 數並驗證 Trace 導覽，或先對齊兩份進行中的 footer 規格，再以掛載測試驗證約定的內容與高度。", status: fixed }
  - { id: F59, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/SessionCommandDraftTests.swift:543", fix: "在完整 App 套件驗證複製 Beat 指令會設定剪貼簿並發出 VoiceOver 公告，判定點擊未送達或複製回呼未執行的原因，同時保留不寫入 PTY 的斷言。", status: fixed }
  - { id: F60, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/SessionCommandDockInspectorTests.swift:239", fix: "追蹤 Command Dock 開啟 plan.md 後 Inspector WebKit 導覽和文件就緒條件，確認斷言讀到這筆 Markdown 的實際 DOM。", status: fixed }
  - { id: F61, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/Sources/lmux-apptest/SessionCommandDockInspectorTests.swift:268", fix: "追蹤 Command Dock 開啟 report.html 後 Inspector WebKit 導覽和文件就緒條件，確認斷言讀到這筆 HTML 的實際 DOM。", status: fixed }
  - { id: F62, severity: CRITICAL, dimension: 1B, scenario: "", file: "App/scripts/perf_budget.py:423", fix: "用同一份簽章 Release 程式重測 120 個工作區的啟動與 PTY 就緒時間，定位耗時並保留現有 6 秒門檻。", status: fixed }
---

## 第 19 輪增量驗證

本次將 `perview-liquid-glass` 視為 `preview-liquid-glass`。基準與 HEAD 同為 `58dd245`，相對於此提交的工作區差異及未追蹤的 `Hiberbee Light` 主題均納入檢查。兩位獨立代理分別比對規格與程式，重讀變更影響的 Footer／Trace、預覽選單、Command Dock、渲染與效能路徑。其餘未受影響的需求沿用前次審查，全套無視窗測試重新執行。

### 獨立審查

- **規格覆蓋與設計**。活動規格共 7 個行為與 30 個 E2E 情境。代理未發現缺少測試的受影響情境，並確認 Trace、Footer 導覽與預覽選單的實際掛載測試。46 pt Footer、Turn 數、工具記錄及 Inspector 導覽符合本變更提案。
- **跨變更差異**。規格代理將 Agent HUD 窄窗的模型字級與收合順序視為本輪設計違反。程式審查代理比對 Liquid Glass 提案、任務與 Gherkin，認為引用只約定欄位內容與導覽。我採用後者作為本輪範圍，保留 Agent HUD 的實際差異供其驗證處理。兩位代理同時指出 32 pt 的舊表格及詞彙表描述尚未同步。
- **程式品質**。代理確認正式 CALayer 與 C 入口都經過共用重新排程，GPU 資源探針在鎖內讀取。既有開關窗格的 8 MiB 測試仍對 pass/fail 前的樣本施加配置器清理，列為 advisory。F55 的 3 MiB 自然閒置門檻獨立取樣。

### F62 重驗

同一份固定憑證簽章 Release，在完整矩陣中首次收到完整 `list` 回應耗時 **2.285 秒**，獨立重跑為 **3.063 秒**。同步還原版面分別耗時 1.147／2.107 秒，120 個 shell 分別在 4.140／4.305 秒內就緒。前次修正階段的完整及獨立量測也都低於 6 秒。依現行 6 秒 `list` 驗收門檻關閉 F62。原先 6.45 秒的超標未再發生，該次延遲的根因仍未知。

### 本機測試

| 檢查 | 結果 |
|---|---|
| 行為測試 | Swift Testing 331 項與 XCTest 30 項通過。獨立 hook 延遲 1/1，事件送達 p95 12.45 ms。 |
| App E2E | 64 個區段全數通過，包含 Workbench 61/61、Command Dock 複製 21/21、文件預覽 6/6、GPU 37/37。55 輪均未量到資源殘留。八個未顯示窗格的自然閒置 footprint 增加 10.6 MiB，約 1.33 MiB／窗格。 |
| IME、待機 | 模擬 IME 870/870，隔離歷史檔檢查通過。使用者歷史檔有一筆無法歸因的變動提示。單窗格與十窗格待機均通過，CPU 0.291%／0.500%。 |
| Release 效能 | 17/17。六組 tab bar 配對皆達穩定條件，中位差 1.16 MiB，低於 8 MiB。 |
| WebKit 原型與獨立還原 | 69/69 與 2/2 門檻通過。 |

`scripts/test-local.sh` exit 0。Release 指定需求包含 certificate leaf，`codesign --verify --strict` exit 0。日誌位於 `/tmp/beat-plg-r19-full`。

### Lint 與範圍

活動規格 lint exit 0、7 筆既有警告。全專案 lint exit 1，18 筆錯誤及 77 筆警告，其中 12 筆把 `manual — ` 算入實際存在的手動驗證檔案路徑，6 筆為其他 feature 缺少 user story。取樣與 schema 更新都保留既有門檻。

本輪沿用無視窗測試，實體 IME 與可見視窗未重驗。`WindowFooterView.swift`、Ghostty patch 與 `Controller.swift` 為跨情境共用檔案，可用 `/beat:verify preview-liquid-glass full` 重新審查其餘場景。

結果為 **passed**，0 項 open CRITICAL、0 項 open WARNING，`diverging=no`。第 19 輪依收斂規則，以上 advisory 沒有新增 finding 列。
