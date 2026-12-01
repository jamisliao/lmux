# Claude hook 只在 lmux 的終端機 tab 生效

## Why

1. **每個 Claude Code session 都要付 lmux 的成本**：lmux 把 16 個 **Claude hook** 寫進 **全域 settings**。Claude Desktop、其他終端機裡的 claude 也會執行它們：每個事件先開一個 `sh` 檢查 `LMUX_PANE_ID`，不在 lmux 裡就結束。2026-11-27 用 Microsoft Defender 的 `mdatp diagnostic hot-event-sources` 量 30 分鐘：`lmux-hook` 產生 39,593 個事件，`/bin/sh` 每秒 46.7 個事件（含其他來源）。
2. **全域 settings 指到哪個 lmux，取決於最後一次安裝的是哪個 lmux**：2026-11-27 實際的全域 settings 指向 `.worktrees/feat/preview-liquid-glass/App/build/lmux-beta.app/…/lmux-hook`（開發中的 build），不是安裝版。那個 worktree 刪掉或重新 build 失敗後，hook 不會報錯，sidebar 就收不到狀態。
3. **全域 settings 不分 Claude Code 的啟動方式**：Claude Desktop 與 CLI 讀同一份 `~/.claude/settings.json`，沒有「只在某個終端機生效」的設定。

## What Changes

1. **hook 設定檔**
   - lmux 每次啟動時，在狀態資料夾寫出 **hook 設定檔**，內容是 lmux 的 16 個 Claude hook，指向這次啟動的 lmux 自己的 `lmux-hook`。
   - 檔案只有使用者自己能讀寫。
2. **終端機 tab 的環境變數**
   - lmux 開 **終端機 tab** 時設定 `LMUX_CLAUDE_SETTINGS`，值是 hook 設定檔的路徑。
   - lmux 啟動時從自己的環境移除這個變數（lmux 從另一個 lmux 的終端機 tab 啟動時，不沿用外層的值）。
3. **lmux 啟動區塊**
   - lmux 在 **shell 啟動檔** 加一段以標記包起來的 **lmux 啟動區塊**：`LMUX_CLAUDE_SETTINGS` 有值時，定義 `claude` 函式，執行時加上 `--settings "$LMUX_CLAUDE_SETTINGS"`。
   - 函式執行時 hook 設定檔讀不到，就直接執行原本的 `claude`，不加參數。
   - 寫入已存在的 `~/.zshrc`、`~/.bashrc`、`~/.bash_profile`；三個都不存在時，依使用者的登入 shell 建立 `~/.zshrc` 或 `~/.bash_profile`。
   - 已經有 lmux 啟動區塊的檔案不重複加。
4. **安裝取代全域 settings**
   - 確認畫面一次列出 shell 啟動區塊與預計移除的舊 hook。同意後先寫入啟動區塊，使用者在新開的驗證 pane 執行 `claude`。lmux 接到本次 scoped 設定的驗證事件後才移除全域 settings 裡的舊 hook。
   - 解除安裝：移除每個 shell 啟動檔裡的 lmux 啟動區塊。
   - lmux 啟動時發現全域 settings 還有 lmux 的 Claude hook，就提議改成新的安裝方式（同一個位置的 lmux 只提一次，維持現有「Not Now 會記住」的行為）。
   - `lmux-hook install` 可準備啟動區塊。舊 hook 會保留，直到使用者透過 lmux 驗證 pane 並完成遷移。
5. **收不到 hook 的提示卡**
   - 終端機 tab 裡的 claude 跑了一段時間都沒有 hook 事件時，提示卡改為提議安裝 lmux 啟動區塊。原本「裝到另一個 `CLAUDE_CONFIG_DIR`」的選項移除：hook 設定檔透過 `--settings` 帶入，不受 `CLAUDE_CONFIG_DIR` 影響。

## 不變

- Codex 的 hook（`~/.codex/hooks.json`）、它的安裝流程與信任紀錄完全不變。
- hook 事件的內容、`lmux-hook` 的轉送方式、sidebar 的 agent 狀態規則不變。
- 確認畫面仍先顯示完整差異，使用者同意才寫入；解除安裝時檔案沒被改過就還原成安裝前的內容。

## Impact

- **Core**：`LmuxHooks` 新增 hook 設定檔的產生與 shell 啟動檔的安裝／解除；`HookInstaller` 的 Claude 目標改為「從全域 settings 移除」。`lmux-hook` CLI 的 install／uninstall／status。
- **App**：`HooksSetup`（確認畫面、狀態判斷、升級提議）、`Controller.makePane`（環境變數）、`HooksHint`（提示卡）、Settings 視窗的 Claude Code hook 區塊。
- **使用者可見的改變**：claude 只有從 lmux 終端機 tab 的互動 shell 啟動時才有 lmux 狀態；用絕對路徑或非互動 shell 啟動的 claude 不會有。
- **文件**：`README.md`、`docs/features.md`、`docs/agent-guide.md`（英文版）拆成後續變更，這次不改（檔案數超過單次上限，見 design.md Components 8）。其他語言的 README 不改。
- **測試**：Core 單元測試（hook 設定檔內容、啟動區塊的新增／解除／不重複）；apptest（終端機 tab 的環境變數、安裝取代全域 settings）。
