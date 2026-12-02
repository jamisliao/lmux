---
change: preview-liquid-glass
date: 2026-11-28
sha: 326b6b3
mode: incremental
round: 13
base: 326b6b3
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
---

## 第 10 輪增量驗證

基準與 HEAD 都是 `326b6b3`。兩位獨立審查者檢視 `feat/preview-liquid-glass` worktree 的未提交差異，重看 Open Menu 的 Inspector 路徑、Inspector 快捷鍵、Ask Mermaid 卡、Git 布林值和相關測試。未變更的 Open Menu 變體與原型情境沿用上輪審查。Core、App 與本機效能套件皆完整執行。

| 面向 | 結果 |
|---|---|
| 規格與覆蓋 | 活動規格的測試目標都存在。既有 Open Menu 行為已對照備份。 |
| Proposal 與 design | 恢復 `⌥⌘B` 與原生 Mermaid 卡的修補符合既有合約。Git diff 在有效布林值語法下仍可能誤報。 |
| 程式碼品質 | 重現 F24，另有四項自動化斷言失敗。 |
| Living docs | README、快捷鍵詞彙及 ADR 與修補一致。詞彙表仍有將 Inspector 預覽描述為原型差異的文字。 |

## Open CRITICAL

| ID | 實測結果 |
|---|---|
| F24 | Git 接受局部引號與續行，例如 `filemode = 0"x0"`。隔離設定解析器會略過該值。兩位審查者確認 Git 將它解讀為 false，略過後單改 executable bit 會誤報為 mode change。原本的空值、數字與常見布林字面值修補仍然有效。 |
| F38 | Liquid Glass 85/86。掛載的標題列膠囊雙擊應觸發一次重新命名，實測零次。 |
| F39 | 18 個背景代理窗格以每秒 12 個事件執行，CPU 1.56%，上限 1.5%。 |
| F40 | 每次 hook 事件耗用 CPU 2.03 ms，上限 1.5 ms。 |
| F41 | 9 個背景窗格的標題重繪耗用 CPU 2.57%，上限 2.5%。 |

## 上輪修補複查

- **F34 已修正。** 選單與窗體實際按鍵都以 `⌥⌘B` 切換 Inspector。
- **F35 已修正。** Ask 110/110。原生 Mermaid 語法卡與複製路徑通過，release bundle 已確認沒有 `mermaid.min.js`。
- **F36 已修正。** 一般與延遲事件模式 Sidebar 各 59/59。多選關閉確認正確辨識兩個 `sleep`。
- **F37 已修正。** Parity 43/43。滾輪命中原生 scroller 後，捲動位置由 215 移至 200。

## 自動化

| 檢查 | 結果 |
|---|---|
| Core 行為與獨立 hook 延遲 | 兩者 exit 0。事件送達 p95 12.47 ms。 |
| Release bundle | exit 0。 |
| App E2E | exit 1，F38。主階段 522/522，Workbench 55/55，Workbench 還原 6/6，Telemetry 117/117，預覽 153/153，GPU idle 25/25，相容性 93/93。三項衛生檢查皆通過。 |
| IME | 870/870。 |
| 待機預算 | 兩個配置均通過。 |
| Release 效能預算 | 14/17，F39–F41。 |
| 原型 WebKit | 編譯與執行 exit 0。實機輸入法及人工雙主題檢查沿用既有證據。 |

活動 feature lint 為 0 errors、7 warnings，schema lint 為 0 errors、1 warning。Living features lint 為 18 errors、28 warnings，其中 12 筆錯誤來自既有的 `manual — ` 路徑前綴，實際手動紀錄檔存在。其餘為 user story 警告。新 advisory 依第 10 輪規則未另立 finding，涵蓋 Inspector 掛載測試範圍、Ask 測試對源碼路徑的依賴與詞彙表措辭。

本輪重看共用的 `GitDiffService.swift`、`InspectorAskCards.swift` 和 `apptest.sh`。需要重審所有規格時可用 `/beat:verify preview-liquid-glass full`。

結果為 **issues-found**，**5 個 open critical** 和 **0 個 open warnings**。與第 9 輪驗證完成時同為 5 個 critical。沒有三項新 finding 同時落在最近一批修補檔案，且 F24 仍重現，因此未判定發散。晚期仍出現不同領域的 critical，後續變更宜拆開驗證。日誌位於 `/tmp/beat-preview-r10.OuY55n/`。

## 第 10 輪修補複查

- **F24。** 目前的 Git 設定解析把受限的設定快照交給 Git，以停用 include 的查詢取得允許清單內的值，再正規化為布林值。獨立解析契約通過。遙測專項重跑 99/99，含局部引號、續行、同列 section、跳脫空白、停用 include，以及 Diff 與 Ask 的權限位元行為。
- **F38。** 主視窗在 AppKit 事件派送時使用真實命中點與雙擊計數。全螢幕獨立標題列保留 SwiftUI 手勢。Liquid Glass 86/86，空白標題列與單擊均不要求重新命名，膠囊雙擊只對目前 workspace 要求一次。
- **F39–F41。** 背景 hook 略過不適用的前景程序與 App 焦點查詢。Release 的三個原預算皆通過，分別為 0.912%、0.597 ms、1.61%。另一個獨立重測為 0.766%、0.672 ms、2.09%，也全部通過。

較早的遙測執行在控制器初始化時中斷，後續專項以最新測試原始碼完成。上列專項通過後尚未重新執行完整獨立 Beat 驗證。日誌位於 /tmp/preview-fix.hCks3B/、/tmp/lmux-apply10.3zs7PX/ 與 /tmp/lmux-f39-f41.LHbtyO/。

### 完整 App 回歸與同源 release 重測

- 實作副本的 release bundle 建置成功。以這個 bundle 重跑 F39–F41，結果為 **0.774%**、**0.716 ms**、**1.34%**，三項均低於原門檻。
- 完整 App 套件為 exit 1。F24 遙測 99/99、F38 Liquid Glass 86/86、預覽 153/153、相容性 93/93 均通過。GPU 三窗格開關記憶體斷言失敗，另有一個名稱來自 Core 測試 fixture 的 `lmux-trust-*` 目錄出現在全域暫存掃描。
- 使用相同建置與 GPU 階段、獨立暫存掃描根目錄重跑，GPU **25/25**，暫存目錄、歷史檔和無視窗檢查通過。完整套件的原始退出碼保留，這次重跑的範圍為 GPU 階段。
- 五個本次 finding 均為 fixed。活動 feature lint 與 Beat schema 檢查通過。日誌位於 `/tmp/lmux-apply10.3zs7PX/`。

## 第 11 輪增量驗證

基準與 HEAD 同為 `326b6b3`。本輪獨立複查工作樹 19 個 App 和 feature 檔案的未提交變更，涵蓋 Git Diff、Ask 卡片、標題列、新增的右側預覽選單、側欄及測試接線。其餘未變動情境與 Core 原始碼沿用既有規格審查，自動測試仍跑全套。缺少 preset，使用 standard 的兩位獨立代理。Living Open Menu 規格的 `.orig` 與變更規格已比對。新增選項有選單順序、開啟 Inspector、Markdown 渲染及保留分塊數的斷言。

### F42 · 切換工作區後 Git 設定查詢仍執行

新的設定查詢直接呼叫底層 Git runner，未登記至工作區切換時終止的程序。對已切換的工作區，舊查詢仍可等到逾時，連結工作樹還可能開始第二次設定讀取。這違反 design.md:51 與 tasks.md:321 的切換取消要求。獨立代理以實作原始碼的暫存副本執行探針，移除了觀察巨集屬性以避開編譯沙盒限制。清空工作區後，`rev-parse` 在 0.012 秒停止，`config` 則持續 2.967 秒直到逾時。兩者的舊快照都立即清除。現有遙測案例阻塞的是 `rev-parse`，應補測真正的設定查詢在逾時前終止。規格審查和程式碼審查回報同一根因，依明確設計違反合併為一筆 CRITICAL。

### 本輪測試發現

- **F43 · OSC 7501 最後一次 done 回報。** 完整 App 測試在代理離開後的通知計數與狀態轉換失敗，共四個相連的斷言。兩次選取該套件重跑均通過這四項，完整套件的失敗仍待定位。
- **F44 · 大型 transcript 的 hover 延遲。** 完整套件的最慢事件為 16.93 ms，超過既有 16 ms 上限。選取該套件重跑為 9.99 ms，7/7 通過。完整套件的尖峰仍待定位。
- **F45 · OSC 7501 reporter 被終止後未回到 idle。** 第二次重跑在程序已被終止後仍讀到 `running(nil)`，標題也保留 `my-agent`。第一次重跑整組通過。兩次重跑後半與效能套件尾段有時間重疊，判定以實際斷言結果為準，成因未定。

### 自動測試

| 類別 | 結果 |
|---|---|
| Core 行為測試 | `swift test --package-path Core` 通過。獨立 hook 延遲也通過，事件送達 p95 約 16 ms。 |
| 無視窗 App E2E | `App/scripts/apptest.sh` exit 1。主測試 522/522、Liquid Glass 86/86、Workbench 55/55、Workbench 還原 6/6、遙測 99/99 與 117/117、Ask 110/110、預覽 153/153、GPU 待機 25/25、相容性 93/93 及三項隔離檢查通過。失敗見 F43、F44。 |
| Release 建置 | `App/scripts/bundle.sh` 通過。 |
| 模擬 IME | 首次執行遇上系統睡眠，exit 1、輸出不完整。阻止閒置睡眠後，重跑 878/878 通過。 |
| Release 效能預算 | 17/17。F39–F41 指標為 0.621%、0.364 ms 和 0.926%，各低於 1.5%、1.5 ms 與 2.5%。效能工具回報測試期間shell 歷程有變動。 |
| 待機 | 原始計時受到系統睡眠影響。清醒期間重跑，單分塊 0.291%、十分塊 0.384%，皆低於 1%。20 個工作區重跑 CPU 0.348%、記憶體 126 MB，2/2 通過。 |
| WebKit 原型 | 編譯及 `MOCKUP CHECK: ok`。 |

### 判定

F24 的 Git 布林語法、F38 的標題列膠囊雙擊，以及 F39–F41 的 CPU 預算均通過本輪測試。F42 是本輪重現的規格違反。F43–F45 記錄自動測試失敗，重跑狀態列於上方。

變更的 feature lint 為 0 errors、7 warnings，schema lint 為 0 errors、1 warning。Living features lint 為 18 errors、42 warnings，錯誤在未變動的 Living 規格。12 筆是工具將 `manual — ` 路徑標示當作檔名，另外 6 筆是 user story 格式。第 11 輪依收斂規則未將新 advisory 立為 finding。共用檔包含 `GitDiffService.swift`、`Controller.swift` 與 `apptest.sh`，可用 `/beat:verify preview-liquid-glass full` 重審所有規格。實機可見視窗與實機輸入法未重跑。

結果為 **issues-found**，**4 個 open critical**、**0 個 open warning**。第 10 輪原始驗證有 5 個 open critical，修補複查後才歸零。第 11 輪有 4 個，且新增發現未集中在上一批修補檔案，因此 `diverging=no`。後續可將 Git 取消、OSC 7501 與滑鼠延遲拆開驗證。完整日誌位於 `/tmp/beat-preview-r11.W0nnAb/`。

### 第 11 輪隔離重驗補充

本次以第 11 輪開始時的隔離來源執行全套回歸。基準 `326b6b3` 加上已追蹤的未提交差異，排除兩個驗證檔後的差異 SHA-256 為 `1e66e80741417e188968471fdadeae4b6529d66c6c3d8db852fe4f598247a61c`。執行中工作樹另有 Git 取消、OSC 與 transcript hover 修補，本節證據只涵蓋開始時的快照。上方原報告與其後登錄的修復狀態均保留。

| 檢查 | 隔離執行結果 |
|---|---|
| Core 行為 | exit 0，Swift Testing 242/242、XCTest 9/9。獨立 hook 延遲 1/1，事件送達 p95 12.04 ms。 |
| App E2E | exit 1，因無視窗監測。行為斷言皆通過，包含 Liquid Glass 86/86、Telemetry 99/99、Ask 110/110、預覽 153/153、GPU 25/25、相容性 93/93，以及 OSC 7501。大型 transcript hover 最慢 11.79 ms，低於 16 ms。暫存目錄檢查通過。 |
| 模擬 IME | exit 0，878/878，隔離歷史檔與暫存目錄檢查通過。 |
| Release 與效能 | 建置 exit 0，17/17 原預算全過。F39–F41 的新量測為 0.417%、0.588 ms 與 1.11%。 |
| 待機 | 單窗格 exit 0，CPU 0.217%、RSS 106 MB。十窗格首跑 CPU 0.173%、RSS 121 MB，僅全域歷史檔檢查使程序退出 1。十窗格原指令重跑為 exit 0，CPU 0.125%、RSS 89 MB。 |
| WebKit 原型 | 編譯與執行 exit 0，69/69。 |

- **F22 重新開啟。** 視窗監測在 `--contrast`、`--gpu-idle` 和 `--compat` 各記錄一筆與顯示器相交的 WindowServer 視窗。記錄的是 WINDOW 事件。視窗身分和觸發原因仍待確認，監測器的 PID 快取與歸屬紀錄也需要複核。
- **F46 新增。** 十窗格待機的 history 檢查以全域檔案時間戳判定。首次量測期間檔案變更，輸出沒有寫入程序歸屬。相同指令重跑通過，首次失敗仍列入本輪自動測試 finding。模擬 IME 的隔離歷史檔檢查通過。
- 獨立複查另發現一個標題膠囊邊界命中 advisory。按第 11 輪收斂規則計數，未新增 advisory finding。活動 feature lint 為 0 errors、7 warnings。
- 合併後有 **3 個未結案 CRITICAL**（F22, F45, F46），0 個未結案 WARNING。較第 10 輪原始驗證的 5 個 open CRITICAL 少，`diverging=no`。本次日誌位於 `/tmp/lmux-verify11.31VCT8/`。

### 第 11 輪修補複查

- **F45 修正複查通過。** 回歸測試等待退出監聽從 leader 切換到剩餘程序，再讓該程序退出。完整套件中的 F45 斷言確認窗格在殭屍程序尚未回收時已轉為 `idle`，也確認標題由 `my-agent` 恢復為 `bash`。
- **F46 已修正。** 待機腳本在 shell integration 載入後核對每個測試窗格的 `HISTFILE`。暫存測試中，獨立程序寫入另一份全域歷史檔模擬檔只發出警告，重新導向窗格歷史檔或缺少窗格回報仍會失敗。Release bundle 建置成功，單窗格與十窗格分別核對 1/1、10/10 個歷史檔，CPU 為 0.173% 與 0.250%，App RSS 為 100 MB 與 111 MB，均低於原預算。建置及量測日誌位於 `/tmp/lmux-apply11.KFXPlu/`。

### F42–F45 修補與完整 App 回歸

- **F42 · Git 查詢取消。** 工作區切換的 generation 管理同步涵蓋隔離 Git 設定查詢。改寫既有遙測夾具，阻塞真正的設定查詢並要求 1.5 秒內停止。修正前 98/99，修正後 99/99。獨立探針從 2.985 秒降至約 13 毫秒。日誌為 `/tmp/beat-apply-f42.ECUMzh/{red,green}.log`。
- **F43 · 代理退出後的最後一則通知。** OSC 7501 的群組判斷會略過已退出且尚未回收的成員，仍保留暫停中的程序。實際 PTY 夾具重現通知失敗，修正後最後一則 `done` 只通知一次。日誌為 `/tmp/lmux-apply-f43.hC8Mrc/{red,green}.log`。
- **F44 · 大型 transcript hover。** 映射先比對最新對話，已有適合候選時跳過更早的提示字串。保留 16 ms 與重複 hover 不增加讀取量的斷言。2,000 輪映射探針從 74.14 ms 降至 2.33 ms，App 專項 8/8、最慢 hover 1.07 ms。日誌為 `/tmp/lmux-f44.X1BgAu/`。
- **F45 · 退出監聽接續追蹤。** 第一輪完整套件仍偶發未清除代理。新的 PTY 夾具刻意讓群組成員比領頭程序活得久，舊實作有 2 個斷言失敗。修正後，退出事件會接續監聽仍存活的成員，最後一個成員退出後自動清除標題並回到 idle。首次專項 85/85，第二次 F45 仍通過，另外一項既有的子程序報到斷言失敗。日誌為 `/tmp/lmux-f45-dispatch.R41NpY/{red,green,green2}.log`。

最終完整 App 回歸 exit 0。主測試 523/523、Liquid Glass 86/86、遙測 99/99、OSC 7501 85/85、Ask 110/110、預覽 153/153、大型 transcript 8/8、GPU 待機 25/25、終端相容性 93/93，以及暫存目錄、歷程與無視窗隔離檢查均通過。最慢 hover 3.73 ms。同期的 F46 修正與量測見上節。F22 仍待獨立複驗。最終 App 重跑未見視窗事件，使用的監測器二進位早於同期更新的監測器原始碼。

完整日誌位於 `/tmp/lmux-beat-apply11.kXssMe/final/full-app.log`。

### F22 修補與獨立 App 回歸

**F22 已修正。** 視窗監測器在記錄事件前重新核對 PID、程序起始時間及當下祖先，並在事件中記錄父 PID 與 harness root 的 PID 和起始時間。歸屬測試 7/7，停止檔 smoke test 通過。隔離副本重新編譯新版監測器後，完整 `App/scripts/apptest.sh` 為 exit 0，Contrast 14/14、GPU 待機 25/25、相容性 93/93。監測未記錄上屏視窗或 Dock 事件，暫存檔與歷史檔檢查亦通過。上一輪三筆事件的觸發原因仍未確認。

歸屬測試日誌位於 `/tmp/lmux-f22.MSPlnv/`，完整 App 日誌位於 `/tmp/lmux-apply11.KFXPlu/app.log`。未結案 CRITICAL 與 WARNING 皆為 0，待下一輪獨立 Beat 驗證。

WebKit 原型測試首跑時，隔離副本缺少 `preview-mockup.html`。補齊同一份已追蹤的 HTML 後重編並重跑，69/69 通過。活動 feature lint 為 0 errors、7 warnings，Beat schema 為 0 errors、1 warning。

## 第 12 輪增量驗證

基準與 HEAD 同為 `326b6b3`。增量範圍包含 25 個已追蹤的 App 與 feature 工作樹檔案。兩位獨立代理的審查重點為 Git 查詢取消、OSC 7501 群組退出、transcript 映射、待機歷程與無視窗監測。規格審查涵蓋受影響的 Gherkin、proposal、design 與 living docs，並將 Open Menu 的 `.orig` 與變更規格比對。未變動的規格及實機點擊流程未重新審查。自動測試按完整套件執行。未設定 preset，使用 standard 的兩位獨立代理。

### 已複驗的 F22

新版監測器獨立編譯並通過 7/7 程序歸屬自測。完整 App 套件重新編譯監測器，覆蓋上一輪涉及的 contrast、GPU idle 與 compat。獨立觀察每約 20 秒記錄一次監測程序，成功觀察到相同的 PID、harness root 共 59 次，最後一次已運行 19 分 37 秒。監測未記錄任何顯示器或 Dock 事件，App 隔離檢查通過。先前三筆事件的成因未確定。獨立代理依本輪真實執行證據同意關閉 F22。日誌位於 `monitor-lifetime.log`、`apptest.log`。

審查另指出目前個別模式可能跳過最終隔離檢查，監測器也可能在無效 root 或無取樣時以空報告退出。這些結果本身無法證明某次執行已監測。完整 App 執行有獨立存活觀察證據。另一項 advisory 是代理程序群組快照若暫時回傳未知，退出監聽可能無法接續。兩項依第 12 輪收斂規則計數，未新增 WARNING。

### 本輪新增的自動化失敗

- **F47 · OSC 7501 串流計數。** 完整套件的前三筆回報斷言讀到 0，接著 600 筆測試讀到 603 筆及 4 次查詢，顯示計數跨越兩階段的邊界。終端應拒絕相關回報的狀態斷言仍通過。位置為 `App/Sources/lmux-apptest/Agents.swift:385,401`。
- **F48 · 子頁面恢復後的 WebKit 樣式。** 回到缺失的子頁面並重建時，頁面已恢復，預期的 `rgb(4, 5, 6)` 當時仍為預設的 `rgb(0, 0, 0)`。位置為 `App/scripts/preview-webkit-check-regressions.swift:248`。

### 自動測試

| 檢查 | 結果 |
|---|---|
| Core 行為 | Swift Testing 242/242、XCTest 9/9。獨立 hook 延遲 1/1，事件送達 p95 9.99 ms。 |
| App E2E | exit 1，F47 與 F48。主測試 523/523、Liquid Glass 86/86、Workbench 55/55、還原 6/6、遙測 99/99 與 117/117、Ask 110/110、預覽 App 153/153、GPU 待機 25/25、終端相容性 93/93；三項隔離檢查通過。F42、F43、F45 的專屬斷言通過。F44 8/8，最慢 hover 1.96 ms。 |
| Release 建置 | exit 0。 |
| 模擬 IME | 878/878，隔離檢查通過。 |
| 待機與歷程 | 單窗格 CPU 0.166%、RSS 113 MB，十窗格 CPU 0.208%、RSS 115 MB。核對 1/1 與 10/10 個窗格歷程檔。 |
| Release 效能 | 17/17。原 F39–F41 分別 1.11%、0.938 ms、1.76%。效能工具另外記錄全域 shell 歷程檔在測試期間變動，exit 0。 |
| WebKit 原型 | 69/69，`MOCKUP CHECK: ok`。 |
| 隔離重跑 | OSC 7501 85/85，包含原先兩個斷言。預覽 WebKit 恢復 `rgb(4, 5, 6)` 並通過，App 預覽 153/153、還原 7/7。 |

### 判定

變更的 feature lint 0 errors、7 warnings，schema lint 0 errors、1 warning。Living features lint 的 18 errors、42 warnings 位於未變動的基線規格，包含工具把既有手動標註前綴當作檔名。沒有新增範圍內的規格、proposal、design 或 living docs 差異。共用檔包含 `Agent.swift`、`GitDiffService.swift`、`apptest.sh` 和 `window-watch.swift`。需要重審所有規格可執行 `/beat:verify preview-liquid-glass full`。本輪未使用實機可見視窗或實體輸入法測試。

結果為 **issues-found**，**2 個 open critical**、**0 個 open warning**。依本輪開始時第 11 輪記錄的 1 個 open critical 比較，F22 已關閉，F47 與 F48 為新開啟，`diverging=yes`。兩項在完整套件出現、隔離重跑未重現。下一輪修補前應先人工複查最近的未提交修補差異和測試順序，再分開定位兩組測試。完整日誌位於 `/tmp/lmux-verify12.JOCwcW/`。

### 第 12 輪獨立隔離重驗補充

HEAD 和基準同為 `326b6b3`，已提交差異為空。兩位獨立代理複查工作樹 25 個已追蹤變更，涵蓋預覽選單、Inspector、Git 查詢取消、OSC 7501 及測試隔離。比較 Open Menu 的 `.feature.orig`，其餘未變動的情境與 Core 實作沿用既有審查。完整自動套件以起始來源副本執行，差異 SHA-256 為 `d712f99ac99d736ed808731558818b6237e36cdbb859a8d04f84621e136aaead`。

**F22 重新開啟。** 完整 App 的行為斷言全數通過，退出碼 1 來自視窗檢查。以相同 PID 抽查到監測器在開頭與 GPU 測試後段都在執行。WindowServer 共記錄 2 筆與顯示器相交且標為上屏的視窗，沒有 Dock 事件。`--gpu-idle` 的事件為視窗 `#24568`、310×194；`--latency` 的事件為 `#24758`、276×173。兩筆的 PID、程序起始時間和父 PID 均指向同一輪 harness 的不同直屬子程序。獨立程式碼複核確認這是先前門檻的再現。程序歸屬已確認，原生視窗的實際狀態與觸發原因仍未確認。後續需同步記錄 `NSWindow.windowNumber`、框架、可見與遮擋狀態，對照 WindowServer 的視窗編號與時間。

| 檢查 | 結果 |
|---|---|
| Core 行為與獨立 hook 延遲 | 皆 exit 0。Swift Testing 行為 242/242，獨立延遲 1/1。 |
| Release 建置 | exit 0。 |
| App E2E | exit 1，F22。主測試 523/523、Liquid Glass 86/86、遙測 99/99 和 117/117、Agents 85/85、預覽 153/153、GPU 待機 25/25、相容性 93/93。F45 的 `idle` 和標題清除斷言通過。大型 transcript 8/8，最慢 hover 1.76 ms。暫存清理通過，全域歷史檔變動僅記警告。 |
| 視窗歸屬 | 獨立歸屬自測 7/7。實際上屏記錄見 F22。 |
| 模擬 IME | exit 0，870/870，歷史檔與暫存隔離通過。主機使用注音，8 項僅在拉丁輸入來源下執行的 ABC 基準未跑。沿用既有實體輸入法及人工視窗檢查紀錄。 |
| 待機與歷史檔 | 單窗格及十窗格 exit 0，歷史檔逐一核對 1/1 和 10/10。單窗格 CPU 0.304%、App RSS 84 MB，十窗格 CPU 0.173%、App RSS 123 MB，均低於原預算。 |
| Release 效能 | 17/17。F39–F41 為 0.446%、0.418 ms、1.3%，均低於原門檻。 |
| WebKit 原型 | 編譯 exit 0，69/69。 |

另一路在本次快照後修正 F47、F48。獨立 reviewer 確認兩項後續變更都位於測試程式，專項證據分別通過 OSC 7501 批次計數及 WebKit 回復樣式。保留兩項 fixed 狀態。原完整回歸未包含這兩個後續修改，F22 涉及的監測器及視窗路徑未變動。

依第 12 輪規則，3 個新 advisory 未另立 finding，分別為 Open Menu 測試保留實際掛載與 split tree 的覆蓋、視窗監測器異常退出仍可能通過檢查，以及 OSC reporter 查詢回傳 `.unknown` 時缺少重試。活動 feature lint 0 errors、7 warnings，schema lint 0 errors、1 warning。Living lint 的 18 errors、42 warnings 位於既有基線，12 筆 `manual — ` 參照的實際檔案皆存在。`Controller.swift`、`GitDiffService.swift` 和 `apptest.sh` 是共用檔案，可用 `/beat:verify preview-liquid-glass full` 重審所有規格。

最新合併判定為 **issues-found**，**1 個 open CRITICAL（F22）**、**0 個 open WARNING**。相較第 11 輪獨立驗證的 3 個 open CRITICAL，本輪合併後剩下 1 個，且為既有 F22 再現。日誌位於 `/tmp/lmux-verify12.SYMuyB/`。

## 第 12 輪修補複查

- **F47 · 依窗格確認回報批次完成。** 測試先執行原有回報處理，再計入該窗格已完成的回呼。第一批完成或逾時都會解除回呼並關閉窗格，下一批才讀取自己的計數基準。用相同 1.9 秒測試夾具啟動延遲，原版重現 0／603 筆，修正版分別收到並拒絕 3／600 筆，85/85 通過。正式夾具已還原，專項也通過 85/85。日誌見 `/tmp/lmux-apply-f47/{red,green,delayed-green}.log`。
- **F48 · 等待還原頁面與樣式共同就緒。** 測試先確認缺檔畫面，再從同一次 WebKit DOM 評估確認 `FlowChildRestored` 與 `rgb(4, 5, 6)`。超時會列出最後一次取樣。受控 WebKit 測試延後樣式啟用，原斷言讀到黑色，新斷言通過 32/32。該控制證實新的等待條件能處理此順序。原完整套件中的樣式延遲成因仍未確定。日誌見 `/tmp/lmux-f48.1SpVSw/controlled-{red,green}.log`。

使用原始夾具執行完整 App 回歸，exit 0。OSC 85/85，WebKit 預覽檢查通過，App 預覽 153/153 與還原 7/7。GPU 待機 25/25、相容性 93/93 與三項隔離檢查亦通過。完整日誌見 `/tmp/lmux-apply12.EBLmN4/app.log`。同期另有 F22 相關的 App 與測試來源變更。兩個修補檔案的內容核對一致，完整套件的結果對應本次起始建置，不涵蓋其他後續編輯。F22 維持 open。

### F22 離屏視窗修補

離屏渲染的主視窗在第一次排序前設成 `.transient` 和 `.ignoresCycle`，排除 Mission Control 與視窗循環。新標題列回歸對應此保護，舊版 28/29，唯一失敗是集合行為仍為預設值；修正版 29/29。`LMUX_APPTEST_WINDOW_TRACE=1` 記錄 AppKit 視窗排序後和程序退出前的 PID、程序起始時間、視窗編號、框架與遮擋狀態，可用來比對 WindowServer 事件。第 12 輪兩筆上屏記錄的系統觸發因素仍未確定。

以包含 F47、F48 修補的隔離來源執行完整 App，exit 0。GPU 待機 25/25、按鍵到 PTY 延遲 200 筆、相容性 93/93、Agents 85/85。獨立視窗監測全程未記錄上屏或 Dock 事件，起始與 GPU 階段抽查為同一個監測程序。GPU 的原生視窗 `#25861` 和按鍵延遲的 `#25928` 在兩次快照均位於離屏座標。視窗歸屬自測 7/7，暫存與歷史檔隔離通過，WebKit 原型 69/69。日誌見 `/tmp/lmux-f22-apply.3GXJsO/`。現有未結案 finding 為 0，待獨立 Beat 驗證。

## 第 13 輪增量驗證

HEAD 和基準皆為 `326b6b3`，已提交差異為空。本輪固定工作樹 29 個已追蹤變更的來源快照，差異 SHA-256 為 `8954432c549b2053787520aeb387b7cb475e25c38410de459aaad9782c16f832`。兩位獨立代理複查相對上輪快照的離屏視窗策略與測試、OSC 回報夾具、WebKit 復原斷言，並對照 Open Menu 的 `.feature.orig`。未變動的原型、工作台與 Core 實作沿用既有規格審查，自動化仍執行完整套件。

規格審查確認 Open Menu 首項順序、選取與取消的覆蓋。自動測試確認模型和渲染 DOM，Inspector 實際掛載與 split 版面沿用既有實機記錄。提案、設計與增量程式碼審查無新增違反，變更也沒有引入新的公開介面或 ADR 要求。共用檔包含 `Controller.swift` 和 `lmux-apptest/Tests.swift`，可用 `/beat:verify preview-liquid-glass full` 重審所有規格。

- **F22 維持 fixed。** 標題列 29/29，視窗歸屬自測 7/7。GPU 與按鍵延遲分別使用原生視窗 `#26405`、`#26556`，排序後與退出前的快照均在離屏座標。監測器在 App 啟動後與 GPU 後段抽查為同一個 PID。完整套件未記錄上屏或 Dock 事件。先前事件的系統觸發因素仍未確認。
- **F47 維持 fixed。** Agents 85/85，兩批 OSC 7501 回報各拒絕 3 和 600 筆，且查詢次數符合原斷言。
- **F48 維持 fixed。** WebKit 同次 DOM 取樣確認 `FlowChildRestored` 與 `rgb(4, 5, 6)`，並確認重建前的缺檔狀態。

| 檢查 | 結果 |
|---|---|
| Core 行為 | Swift Testing 242/242，XCTest 8/8。獨立 hook 延遲 1/1，事件送達 p95 21.44 ms。 |
| App E2E | exit 0。主測試 523/523、Liquid Glass 86/86、遙測 99/99 與 117/117、預覽 153/153、GPU 待機 25/25、按鍵延遲 200 筆、相容性 93/93。暫存、歷史檔與視窗隔離通過。 |
| 模擬 IME | 878/878，包含 8 項 ABC 基準，暫存與歷史檔隔離通過。實體輸入法與可見視窗沿用既有人工紀錄。 |
| Release 與待機 | 建置成功，逐一核對 1/1、10/10 個窗格的歷史檔。CPU 為 0.416%、0.333%，App RSS 為 113 MB、123 MB，均在原預算內。 |
| Release 效能 | 17/17。F39–F41 的量測分別為 0.438%、1.41 ms、1.96%。 |
| WebKit 原型 | 編譯成功，69/69。 |

變更的 feature lint 為 0 errors、7 warnings，schema 為 0 errors、1 warning。Living lint 的 18 errors、42 warnings 屬於既有基線，其中 12 筆 `manual — ` 前綴被當成檔名，實際手動紀錄檔存在。第 13 輪依收斂規則未新增 advisory finding。

結果為 **passed**，**0 個 open CRITICAL**，**0 個 open WARNING**，`diverging=no`。完整日誌位於 `/tmp/lmux-verify13.kMGZYo/`。
