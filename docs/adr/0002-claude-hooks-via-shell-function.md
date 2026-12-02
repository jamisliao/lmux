---
status: accepted
date: 2026-11-27
source: beat/changes/archive/2026-12-01-session-scoped-hooks
---

# Claude hook 改由 shell 啟動檔的函式加上 `--settings` 帶入，不再寫進全域 settings

lmux 的 Claude hook 原本寫在 `~/.claude/settings.json`，Claude Desktop 與其他終端機的每個 Claude Code 事件都會多開一個 `sh`；而且 hook 指向最後一次安裝的 lmux，開發版被刪掉後 sidebar 就默默收不到狀態。我們改成：lmux 每次啟動寫出只含 hook 的設定檔，在終端機 tab 設定 `LMUX_CLAUDE_SETTINGS`，shell 啟動檔裡固定的一段只在這個變數有值時定義 `claude` 函式並加上 `--settings`。代價是要改使用者的 `~/.zshrc`／`~/.bashrc`／`~/.bash_profile`，而且用絕對路徑、`command claude` 或非互動 shell 啟動的 claude 不會有 lmux 狀態。

## Considered Options

2026-12-01 補充。先寫入啟動區塊，再由新 pane 的 Claude Code 實際送出 scoped 驗證事件。lmux 收到本次驗證的事件且啟動環境與原設定仍符合預覽時，才會移除舊 hook。只收到舊 hook、驗證逾時或設定有變動，都保留舊 hook。

- **維持寫進全域 settings**：不用改 shell 啟動檔，但 lmux 以外的每個 Claude Code 事件都要開一個 `sh`，hook 路徑也可能指向已刪除的 lmux。
- **PATH 上放 `claude` 包裝程式**：不用改 shell 啟動檔，但使用者的 shell 啟動檔常把別的目錄加到 PATH 更前面（實例：`~/.zshrc` 把 `$HOME/.local/bin` 放在繼承的 PATH 之前），包裝程式找不到。
- **HTTP hook**：完全不開程式，但仍要寫進全域 settings；lmux 沒開時，每次 PreToolUse 都會顯示「A hook gave no usable answer」（2026-11-27 以 Claude Code 2.1.328 實測）。
- **shell 啟動檔改成 source 一個 lmux 寫的檔案**：lmux 可隨時改函式，但每開一個 shell 都會執行 lmux 寫的檔案，而且要寫死狀態資料夾路徑。

來源：`beat/changes/archive/2026-12-01-session-scoped-hooks/design.md` 的 Key Decisions 1、3（2026-11-27）。
