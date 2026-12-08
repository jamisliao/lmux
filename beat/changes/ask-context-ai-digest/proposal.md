# Proposal: ask-context-ai-digest

## Why

目前 **待確認面板** 中的 **Session 上下文補充** 僅直接截取當前單一對話的原始輪次文字。當使用者在多個 **workspace** 之間切換、離開一段時間再回來作答，或中途執行過 `/clear` 開啟新對話時，原始截取文字既零碎又會斷開前情脈絡，難以在數秒內回憶「這幾小時完成了什麼、現在為何卡在這題」。

macOS 26+ 內建的本機 Apple Intelligence（`FoundationModels`）可離線、免費且不消耗外部 LLM Token 完成短文本整理。透過背景增量整理並快取至現有 `sessions.db`，即可在開啟 **待確認面板** 時零延遲提供清楚的近期工作脈絡。

## What Changes

- **背景增量整理**：在現有本機索引流程旁新增單一背景佇列，定期以本機 Apple Intelligence 將尚未整理的 Claude Code 與 Codex 對話回合壓縮為帶時間戳的 **對話脈絡小塊**，存入 `sessions.db`。
- **工作區近期脈絡總結**：每當某個 **workspace** 產出新的 **對話脈絡小塊**，順手彙整該 **workspace** 最近 3 小時內的小塊（包含跨 `/clear` 的先前對話），產出 2 句 **工作區脈絡總結** 並寫入快取。
- **零延遲接軌待確認面板**：`lmux ask` 開啟 **待確認面板** 時，直接從 `sessions.db` 讀取快取，在 **Session 上下文補充** 中顯示 **工作區脈絡總結** 與可展開的近期 **對話脈絡小塊** 時間軸，不於開啟當下現場推論。
- **安全降級與隔離**：在 macOS 26 以下、Apple Intelligence 未啟用、模型未就緒、逾時或尚無快取時，靜默保留現有 **Session 上下文補充** 行為；預設自動啟用、不新增 UI 設定開關。

## Impact

- **Core (`LmuxSessions`)**：在 `sessions.db` 新增 **對話脈絡小塊** 與 **工作區脈絡總結** 快取資料表及查詢／清理介面；沿用既有 `forget` / `moveToTrash` / `purge` 隱私清理語意。
- **App (`LmuxUI`)**：新增本機 Apple Intelligence 摘要服務（protocol 隔離，供測試注入 mock）、背景排程器，並擴充 `AskContextBuilder`、`AskSessionContext` 與 `AskContextCardView`。
- **效能與相容性**：維持 `.macOS(.v14)` deployment target，透過 `#if canImport(FoundationModels)` 與 `@available(macOS 26, *)` 隔離；單一背景佇列＋單次輸出 token 上限與逾時保護，不影響終端機 60fps 渲染與既有測試基線。
- **範圍外**：本次不包含 `lmux-command` 指令 AI 檢查，也不新增手動設定開關。
