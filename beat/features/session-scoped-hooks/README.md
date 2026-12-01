# session-scoped-hooks

Claude Code hook 隨 lmux 的互動終端機 tab 載入。安裝會先更新 shell 啟動檔，並在 lmux 收到該次驗證事件後移除舊的全域 hook。

- [功能規格](session-scoped-hooks.feature)涵蓋啟動、安裝、遷移與解除安裝。
- [提案](proposal.md)記錄變更背景，[設計](design.md)記錄實作方式。
