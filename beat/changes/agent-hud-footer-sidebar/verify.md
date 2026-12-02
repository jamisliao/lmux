---
change: agent-hud-footer-sidebar
date: 2026-12-01
sha: ed159e2
mode: incremental
round: 9
base: ed159e2
findings:
  - { id: F1, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Agent.swift:151", fix: "依 OSC 回合保留開始與結束時間，並用實際共用綁定器測試綁定等待期間取消後送達的 Hook。", status: fixed }
  - { id: F2, severity: WARNING, dimension: 3, scenario: "", file: "App/Sources/LmuxUI/Model.swift:119", fix: "用實際的回合完成或中斷記錄結束時間，並驗證回答權限確認後同一回合繼續計時。", status: fixed, reach: reachable }
  - { id: F3, severity: WARNING, dimension: 4, scenario: "重新綁定後收到舊 session 的用量", file: "App/Sources/LmuxUI/MessageActions.swift:368", fix: "在更新讀取標記前核對遙測 generation，並測試改綁前的讀取包含改綁後才追加的有效配額。", status: fixed, reach: reachable }
  - { id: F4, severity: WARNING, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/AgentTelemetryStore.swift:170", fix: "在同一 rollout 與綁定內用行位移區分時間戳相同的配額回報。", status: fixed, reach: reachable }
  - { id: F5, severity: WARNING, dimension: 4, scenario: "依子 agent 顯示狀態、耗時和 token", file: "App/Sources/LmuxUI/AgentHUDSource.swift:106", fix: "區分讀取中與讀取成功，允許有效綁定下後續的 Stop 重試未讀到資料的子 agent。", status: fixed, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 1C, scenario: "同帳號的不同配額群組各自顯示用量", file: "App/Sources/lmux-apptest/AgentHUDUITests.swift:67", fix: "讓兩份不同配額群組的 Codex rollout fixture 經正式遙測入口進入掛載的 App，並各自驗證比例與倒數。", status: fixed, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 1C, scenario: "等待新事件時倒數從既有資料更新", file: "App/Sources/lmux-apptest/AgentHUDUITests.swift:100", fix: "在掛載的 App 中加入執行中的子 agent，驗證安靜期間耗時隨共用時鐘前進且 I/O 計數維持不變。", status: fixed, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 1C, scenario: "切換帳號後等待新帳號的用量", file: "App/Sources/lmux-apptest/StatusLineTelemetryTests.swift:185", fix: "經 Controller 送入實際 Codex 認證狀態事件，驗證舊配額隱藏、收到新的 rollout 回報後才恢復。", status: fixed, reach: reachable }
  - { id: F9, severity: SUGGESTION, dimension: 1A, scenario: "切換終端機 tab 時顯示對應的活動", file: "beat/changes/agent-hud-footer-sidebar/features/agent-hud.feature:23", fix: "明訂 Footer 顯示活動，Inspector 顯示活動及工具記錄。", status: fixed, reach: reachable }
  - { id: F10, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/InspectorTerminalInteractionTests.swift:261", fix: "診斷完整回歸中開啟 Inspector 到互動 shell 就緒的路徑，並驗證就緒與關閉檢查能在完整 App 回歸穩定通過。", status: fixed }
  - { id: F11, severity: CRITICAL, dimension: 3, scenario: "切換帳號後等待新帳號的用量", file: "App/Sources/LmuxUI/Agent.swift:659", fix: "收到 Codex 認證事件時使舊配額綁定失效，並驗證新帳號回報較早的重置時間後仍可顯示用量。", status: fixed }
  - { id: F12, severity: CRITICAL, dimension: 3, scenario: "", file: "App/Sources/LmuxUI/Agent.swift:458", fix: "辨識權限選單尚未結束時的中斷資格，並測試方向鍵後按 Escape 或 Ctrl+C 可停止 HUD 計時。", status: fixed }
  - { id: F13, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/InspectorTerminalFocusTests.swift:131", fix: "確認 Inspector 啟動按鈕在完整回歸中能成功掛載 shell，並保留啟動後立即輸入的焦點檢查。", status: fixed }
  - { id: F14, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/P2Tests.swift:1717", fix: "重現完整回歸中的 Rewind 延遲，定位耗時階段並驗證符合一秒上限。", status: fixed }
  - { id: F15, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/AgentHUDUITests.swift:372", fix: "先確認 OSC-only Codex 工作回報被接受且 HUD 已開始計時，再驗證離開後停止計時。", status: fixed }
  - { id: F16, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Rewind.swift:487", fix: "Rewind 確認 Claude 回到提示符後結束仍在計時的 HUD，並用權限回覆後暫時閒置的 spinner fixture 驗證。", status: fixed }
  - { id: F17, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Regressions.swift:84", fix: "重現 Codex 還原後缺少 hooks 信任提示，核對提示排程、前景程序就緒時間與提示觀察時點。", status: fixed }
  - { id: F18, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:50", fix: "以測試專用的外層 TMPDIR 重跑清理檢查，避免把共用目錄內其他執行建立的資料算成 App 殘留。", status: fixed }
  - { id: F19, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/LmuxUI/Agent.swift:172", fix: "只在確定配對的 Codex 綁定交接保留 OSC 時間，並驗證清除狀態後延遲 Hook 不會重啟計時。", status: fixed }
  - { id: F20, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/InspectorTerminalPreviewTests.swift:118", fix: "重跑 Inspector Markdown 預覽並確認掛載後能觀察到 fixture 的標題。", status: fixed }
---

# Agent HUD 驗證報告

第九輪採增量驗證，基準與 HEAD 同為 `ed159e2`。本輪兩名獨立審查者重查 F10，範圍涵蓋 Inspector 的預設 shell 啟動測試、同群組子程序 fixture、關閉判定，以及相關的 Inspector 規格。HUD 計時、配額、版面及其他既有規格沿用第八輪的審查。受驗證差異 SHA-256 為 `a7040b05283a1aa270eb86db266e8f5a7f28a00abc954800582ece924e379673`。

| 維度 | 結果 |
| --- | --- |
| 1 Gherkin 與測試 | 4 個端到端和 11 個行為場景的測試目標均存在。預設 shell 以實際命令輸出驗證就緒，同群組子程序以獨立 fixture 驗證。 |
| 2 提案與任務 | 33/33 項已勾選。App 回歸重跑 HUD 諸項及 Inspector 開啟、重開與關閉。 |
| 3 設計 | Inspector 啟動測試照常設定會立即退出的全域命令，並透過預設入口驗證互動能力。受控非互動 shell 保留同群組子程序，以客觀條件建立關閉保護的前提。 |
| 4 程式碼 | 抽出共用關閉判定。測試用 fixture 自報的 shell PID 直接驗證同群組子程序分支，並經由實際終端機 surface 驗證產品入口。 |
| 5 常設文件（建議） | 關閉判定的共用函式為模組內部使用，本輪沿用原有文件。 |

## 已修正

- **F10**。原就緒斷言依賴 Bash 初始化 job control 前短暫成立的 `PGID == SID`。啟動測試現在以 `printf` 的專用輸出驗證預設 shell 能互動。關閉保護另啟非互動 shell，用它的 PID 核對前景群組及同群組的直屬 `sleep`，再驗證關閉判定能找出該程序。五次專項及全套 App 內的 lifecycle 均為 17/17。 [InspectorTerminalInteractionTests.swift:248](../../../App/Sources/lmux-apptest/InspectorTerminalInteractionTests.swift#L248) [InspectorTerminal.swift:75](../../../App/Sources/LmuxUI/InspectorTerminal.swift#L75)

本輪兩名審查者的程式與規格複核均未發現新增必修。

## 測試與檢查

| 檢查 | 結果 |
| --- | --- |
| Inspector lifecycle 專項 | 連續五次 17/17，結束碼 0。 |
| Core 行為測試 `swift test --jobs 2 --no-parallel --package-path Core` | App 結束後隔離重跑 313/313，結束碼 0。首跑 socket 延遲 p95 為 555.71 ms，超過 100 ms 門檻，重跑為 11.99 ms。 |
| App 行為與端到端回歸 | 結束碼 0。主階段 523/523，HUD 65/65，Inspector lifecycle 17/17，Markdown 預覽 11/11。暫存、shell history 和視窗清理檢查皆通過。 |
| App 略過階段 | 依使用者既有範圍略過 `--big` 及 `--gpu-idle`。 |
| 變更專屬功能 lint | 結束碼 0，11 則既有 Swift 測試檔分類提示。 |

## 判定

`passed`，0 項必修、0 項警告。F10 已結案。
