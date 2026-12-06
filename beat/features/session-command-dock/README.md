# Session Command Dock（底部玻璃膠囊與 Claude 指令交接）

在中央終端機下方提供置中三圖示玻璃膠囊：
- **待確認指令交接**：本機解析 Claude Code 回覆的 `lmux-command` 圍欄、舊式交接與 `## Beat Handoff` `next:`，安全貼入空白 Shell 草稿或提供複製。
- **Inspector 終端機捷徑**：快速切換右側 Inspector 的終端機分頁並保留 workspace shell。
- **Session 文件捷徑**：開啟右側 Inspector 的文件分頁並點選進入即時預覽。

規格見 [session-command-dock.feature](session-command-dock.feature)、[proposal.md](proposal.md)、[design.md](design.md)。
