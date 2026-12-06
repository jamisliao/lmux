# 暗色底部玻璃膠囊與 Claude 指令交接

## Why

使用者想從 Claude Code 回覆接續手動指令，先在原 session 檢查再送出。也需要快速開啟右側終端機與找回目前 Session 產生的文件。已確認的暗色原型把這三個入口集中到中央終端機底部。

## What Changes

- 將已確認的暗色玻璃外觀移植到原生 App，包含更通透的標題列與中央畫布、較厚的終端機底色、窄邊距及導覽控制項的局部高光。
- 在中央終端機底部加上三圖示玻璃膠囊。依序為待確認指令、Inspector 終端機、Session 文件。
- 從 Claude Code 助理回覆並行讀取完整的 `lmux-command` 圍欄，以及舊回覆中的明確交接措辭和指令邊界。
- 從同一回覆的 `## Beat Handoff` 區塊擷取 `next:` 欄位，讓使用者檢視並複製完整的 Beat 斜線指令與參數。
- 從同一 Claude Code session、空白的 Shell 模式輸入框填入可編輯草稿。使用者自行確認與送出。畫面無法確認為可貼入狀態時，可複製指令。
- 讓終端機與文件捷徑接到既有右側 Inspector。保留底部狀態列、快速鍵及已開啟的側欄 shell。

## Impact

- 影響原生 App 中央畫布、暗色材質和右側 Inspector 捷徑，並擴充 Claude transcript 的本機指令辨識。
- 基於 `feat/preview-liquid-glass` 上的 Session 文件功能。沿用既有 Session 文件抽取、Inspector 終端機和可編輯輸入框判斷。
- 既有本機全域 Claude Code 與 Codex 指示已要求輸出交接句加 `lmux-command`。應用程式可讀取標記與舊回覆，無須安裝階段改動其他人的設定檔。
- 此次功能只支援 Claude Code 的指令交接。暗色原型見 [mockup.html](mockup.html)。
