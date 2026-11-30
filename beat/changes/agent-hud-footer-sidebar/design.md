# Agent HUD 設計

## Approach

沿用目前的原生 SwiftUI 介面。底部狀態列和「執行記錄」共用目前終端機 tab 的遙測。終端機分割區失去鍵盤焦點時，開啟或操作 Inspector 仍指向原本的終端機 tab。切換 workspace 或終端機 tab 時，畫面改用新來源。沒有終端機 tab 時顯示空狀態。

```text
既有 Hook 與對話紀錄 ──→ tab 遙測、子 agent 狀態
已驗證的用量來源 ───────→ 依使用者身分快取的用量週期
                                 ↓
                        WindowFooterView
                        InspectorTraceView
```

## Key Decisions

### 版面

- 底部狀態列從左到右顯示狀態、耗時、模型、進行中的子 agent 數、Context、用量摘要。保留現有 Inspector 控制按鈕。有空間時顯示既有 Git 摘要。
- 模型和主要數字用 16 pt，狀態用 15 pt，次要文字用 14 pt。寬度不足時，依序收起 Git 摘要、用量摘要、子 agent 數和 Context、耗時。保留狀態和模型，模型名稱可截短。
- 「執行記錄」依序顯示目前活動、子 agent、用量、Context／token 明細及工具記錄。沿用既有可取得的快取 token、估計成本與工具結果。空狀態顯示無資料。左側通知 bar 和 Inspector 其餘分頁維持原有用途。

### 用量資料

| 產品 | 顯示週期 | 來源與限制 |
| --- | --- | --- |
| Claude Code | 5 小時、每週 | 官方 status line JSON 可提供比例與重置時間。只接收已授權的結構化資料。保留既有 Claude HUD／status line 設定與輸出。 |
| Codex | 每週 | 優先讀取既有 rollout 中經本機樣本確認的用量欄位。官方 App Server 可提供帳號限額。只有在已有連線且帳號可核對時才接收該來源。依週期長度識別每週用量。 |
| Antigravity | 5 小時、每週 | 官方 CLI 有 /usage。可自動取得各週期比例與重置時間的結構化來源尚未確認。驗證到來源後才接入。缺值一律顯示「無資料」。 |

比對本機來源版本、身分與欄位後才接入。可確認共用配額身分時才跨 tab 共用。登出、換帳號或 session 重新綁定時清除舊關聯。各欄位獨立處理缺值，0% 只在來源回報 0 時顯示。用量到期時顯示「等待更新」。重置後的用量由下一次有效回報更新。

來源：[Claude Code status line](https://code.claude.com/docs/en/statusline#available-data)、[Codex 帳號用量協定](https://github.com/openai/codex/blob/main/codex-rs/app-server-protocol/src/protocol/v2/account.rs)、[Antigravity CLI 指令](https://antigravity.google/docs/cli-reference?hl=en)。

### 子 agent

使用現有生命週期資料和可核對的子 agent ID。以父 session 加子 agent ID 區分同名工作。開始時間、結束時間與 token 用量各自可缺。執行中計算已過時間，完成後固定耗時。只有來源明確歸屬到該 ID 時才顯示 token。保留目前 session 的進行中項目與近期完成項目。對只有總數的來源只顯示已知總數。

### 更新方式

事件抵達才更新資料。對話紀錄沿用現有增量讀取，每次只處理新資料。畫面可見且有倒數或工作在跑時，使用同一個畫面時鐘更新文字。畫面時鐘不啟動程序、不讀檔、不送網路請求。Git 變更仍使用現有背景服務。

## Components

| 元件 | 職責 |
| --- | --- |
| `Core/Sources/LmuxHooks`、`Core/Sources/LmuxTranscript` | 從既有事件與紀錄取得可歸屬的狀態、時間和 token。將可驗證的用量回報轉成共同的週期資料。 |
| `AgentTelemetryStore` | 依 tab 和 session 管理遙測與子 agent。按已核對的身分選取最新有效用量。 |
| `WindowFooterView` | 依視窗寬度收起次要欄位。維持約定字級和現有 Inspector 控制。 |
| `InspectorTraceView` | 顯示活動、子 agent、用量、Context 明細和工具記錄。 |

行為測試使用固定時間驗證資料缺失、到期、帳號切換與子 agent 的 token 歸屬。App 驗收覆蓋縮窗、切 tab 和使用 Inspector 時的來源。效能驗收檢查只有畫面計時器運作時，外部程序啟動和紀錄讀取次數不增加。
