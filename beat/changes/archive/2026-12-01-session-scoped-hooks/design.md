# Design：Claude hook 只在 lmux 的終端機 tab 生效

## Approach

把 Claude hook 從「所有 claude 都讀的全域 settings」移到「只有 lmux 終端機 tab 裡的 claude 才讀的 hook 設定檔」。
帶入方式是 Claude Code 的 `--settings` 參數：它的 hook 會和全域 settings 的 hook 一起執行（2026-11-27 以 Claude Code 2.1.328 實測：`--settings` 指定的 HTTP hook 收到 4 個事件，同時全域 settings 的 Stop hook 照常觸發）。

```
lmux 啟動 ──寫出──▶ <stateDir>/claude-hooks.json（0600，指向這次啟動的 lmux-hook）
   │
   └─ makePane ──env──▶ LMUX_CLAUDE_SETTINGS=<上面的路徑>
                            │
                 互動 shell 讀 ~/.zshrc / ~/.bashrc / ~/.bash_profile
                            │  lmux 啟動區塊：變數有值才定義 claude()
                            ▼
              使用者輸入 claude ──▶ command claude --settings "$LMUX_CLAUDE_SETTINGS" "$@"
                                                │
                                   Claude Code 執行 16 個 Claude hook ──▶ lmux-hook ──socket──▶ lmux
```

為什麼不用 PATH 上的包裝程式：lmux 把自己的 bin 放在終端機 tab 的 PATH 最前面（`App/Sources/LmuxUI/Controller.swift:498-501`），但使用者的 shell 啟動檔常會再把別的目錄加到更前面。實例：`~/.zshrc:251-265` 把 `$HOME/.local/bin`（真正的 `claude` 所在）放在繼承的 `$PATH` 之前，包裝程式永遠不會被找到。shell 函式的優先序高於 PATH，不受這個影響。

## Key Decisions

1. **lmux 啟動區塊只讀環境變數，不寫路徑**
   區塊內容固定（見 Components 2）。lmux 移動位置、換版本、改狀態資料夾，都只影響 hook 設定檔和環境變數，不用再改 shell 啟動檔。代價：以後要改函式本身（例如加參數）就得再改一次 shell 啟動檔。
   另一個選項是區塊 `source` 一個 lmux 寫的檔案，lmux 可以隨時改函式；不選的原因是每開一個 shell 都會執行一次 lmux 寫的檔案，而且區塊裡要寫死狀態資料夾的路徑。
2. **讀不到 hook 設定檔就照常啟動 claude**
   函式執行時先檢查 `-f` 和 `-r`，讀不到就 `command claude "$@"`。理由：Claude Code 對讀不到的 `--settings` 檔案的行為沒有實測；寧可這次沒有 lmux 狀態，也不能讓 claude 起不來。
3. **驗證成功後才取代全域 settings**
   使用者同意安裝後先寫入啟動區塊，並用普通的終端機啟動流程開啟驗證 pane。只有該 pane 的 SessionStart 帶有本次 scoped 設定的驗證識別碼，才允許移除舊 hook。驗證設定只增加一個驗證事件，驗證事件不更新 agent 狀態。設定版本、登入檔或原 settings 變了，或驗證未完成，就保留舊 hook。指令列可準備啟動區塊，透過 App 的實際 pane 完成驗證。
4. **寫入哪些 shell 啟動檔**
   寫入已存在的 `~/.zshrc`、`~/.bashrc`、`~/.bash_profile`。lmux 開的是登入 shell（`/usr/bin/login`），bash 的登入 shell 讀 `.bash_profile`、不讀 `.bashrc`，所以兩個都寫；`.bash_profile` 有 source `.bashrc` 時函式會定義兩次，結果相同。三個都不存在時依登入 shell（`$SHELL` 的檔名）建立 `~/.zshrc` 或 `~/.bash_profile`；不是 zsh 也不是 bash 時建立 `~/.zshrc` 並在畫面上說明不支援該 shell。
   遷移前檢查選定的檔案是否包含目前登入 shell 會讀的啟動檔。只有 Bash 的 .bashrc、zsh 只有 Bash 啟動檔、Bash 的 .bash_login／.profile 會被新建檔案遮蔽，已知的自訂 ZDOTDIR，以及不支援的登入 shell，均先提示原因並保留舊 hook。使用者可補上登入檔後重新預覽。

5. **支援 zsh 與 Bash**：fish 等其他 shell 的啟動方式不同。

**ADR gate**：Key Decision 1＋3 合起來（改用 shell 啟動檔＋`--settings`，取代全域 settings）三個條件都成立：
- 難以回頭：已經寫進使用者的 shell 啟動檔。
- 不看脈絡會意外：一般 Claude Code 整合都寫全域 settings。
- 有真實取捨：PATH 包裝程式、HTTP hook、維持全域 settings 都評估過。
→ 使用者同意，見 `docs/adr/0002-claude-hooks-via-shell-function.md`。

## Components

1. **`Core/Sources/LmuxHooks/SessionHooks.swift`（新）**
   - `settingsJSON(hookPath:) -> String`：`{"hooks": {<事件>: [<group>]}}`，事件清單與每個 group 沿用 `HookInstaller.events`、`HookInstaller.group(hookPath:)`，不另寫一份。
   - `write(to:hookPath:)`：用 `LmuxPrivateFile` 原子寫入、權限 0600。
2. **`Core/Sources/LmuxHooks/ShellStartupInstaller.swift`（新）**
   - zsh 與 Bash 共用以下區塊。既有 alias 或自訂函式保留。
     ```sh
     # >>> lmux: Claude Code hooks in lmux tabs >>>
     if [ -n "${LMUX_CLAUDE_SETTINGS:-}" ] && ! typeset -f claude >/dev/null 2>&1; then
       function claude {
         if [ -f "$LMUX_CLAUDE_SETTINGS" ] && [ -r "$LMUX_CLAUDE_SETTINGS" ]; then
           command claude --settings "$LMUX_CLAUDE_SETTINGS" "$@"
         else
           command claude "$@"
         fi
       }
     fi
     # <<< lmux <<<
     ```
   - `targets(home:loginShell:fileExists:) -> [String]`：Key Decision 4 的規則。
   - `planInstall(home:loginShell:) -> [HookInstaller.Change]`：已有區塊的檔案不產生變更（`changed == false`）；區塊加在檔案最後，前面補一個空行。
   - `planUninstall(home:) -> [HookInstaller.Change]`：移除兩個標記之間（含標記）的內容，並移除可從原始內容確認由 lmux 補上的分隔。安裝後未修改的檔案直接還原原始位元組，由 lmux 建立且未修改的檔案則刪除。App 和 CLI 共用使用者私有的 `~/Library/Application Support/lmux/claude-shell-pristine`，沿用 `HookInstaller` 的 `Pristine` 機制與檔案路徑鍵。舊版紀錄仍可從原 state directory 查找。
   - 套用沿用 `HookInstaller.apply`。App 和 CLI 使用共用還原目錄的鎖，讓啟動檔和還原紀錄依序更新。寫入前確認啟動檔與舊設定仍指向預覽的檔案。移除舊設定前再次確認登入檔包含完整啟動區塊，並檢查登入檔及家目錄內可靜態解析的 `source` 檔案是否定義自訂 `claude` 函式。掃描會辨識命令替換與參數展開的邊界。zsh 的雙引號內，參數展開沿用外層引號規則，內層命令替換有自己的引號規則。掃描會略過註解，並依登入 shell 的續行與 tab 規則辨識 heredoc 內容。ANSI-C 引號的 heredoc 結束標記支援文字及可確認產生單行結果的跳脫。若掃描無法確認範圍或結束標記，則停止遷移。掃描只讀取使用者的 shell 程式碼，動態載入的定義仍須手動確認。
3. **`Core/Sources/lmux-hook/main.swift`**
   - `install`（Claude 目標）：`--dry-run` 顯示啟動檔變更與驗證後預計移除的舊 hook。實際套用只寫入啟動區塊，並提示如何從 App 繼續。
   - `uninstall`：只移除 lmux 啟動區塊。
   - `status`：列出每個 shell 啟動檔有沒有區塊、全域 settings 還有沒有 lmux 的 Claude hook。
   - Claude CLI 從同一個 home 解析預設啟動檔與 .claude/settings.json。遷移曾另外安裝的設定時，使用 `lmux-hook install --settings <path>` 指定來源。
4. **`App/Sources/LmuxUI/Paths.swift`、`Controller.swift`**
   - `Paths.claudeHooksSettings = stateDir/claude-hooks.json`。
   - lmux 啟動時（建立第一個終端機 tab 之前）寫出 hook 設定檔；寫入失敗只記 log，不阻擋啟動。
   - `makePane` 的環境變數加 `LMUX_CLAUDE_SETTINGS`；`inheritedNames` 加入同名，lmux 啟動時從自己的環境移除。
5. **`App/Sources/LmuxUI/HooksSetup.swift`**
   - `planInstall` 回傳多個 `Change`；確認畫面依序顯示每個檔案的 diff；同意後全部套用，任一個失敗就停下並顯示錯誤（已套用的保持套用，畫面列出哪些成功）。
   - `isInstalled`：目前登入 shell 會讀的啟動檔有區塊，且所選的全域 settings 沒有 lmux 的 Claude hook。
   - 啟動時的提議：全域 settings 還有 lmux 的 Claude hook → 提議改成新方式；沿用 `updateOfferedKey`，鍵值改成「lmux-hook 路徑＋`session-scoped`」，所以同一個位置的 lmux 只提一次。原本 `installedHookIsStale`（全域 settings 指向別的 lmux-hook）的提議移除：hook 設定檔每次啟動都重寫，不會過期。
   - Claude 首次安裝或遷移的提示結束後接續 Codex 引導。準備預覽或套用檔案失敗時，等錯誤提示關閉再接續。若準備失敗，保留 Claude 首次引導資格，修復後可在下次啟動展示預覽。
6. **`App/Sources/LmuxUI/HooksHint.swift`**：提示卡的動作改成開啟安裝畫面；移除「Install There… / Choose Folder…」（裝到另一個 `CLAUDE_CONFIG_DIR`）。
7. **`App/Sources/LmuxUI/SettingsWindow.swift`**：Claude Code hook 區塊的說明文字與狀態改成 shell 啟動檔。
8. **文件**：`README.md`、`docs/features.md`、`docs/agent-guide.md`。這次預計修改的檔案（含 beat 產出物與測試）約 21 個，超過單次 20 個的上限，所以文件拆成獨立的後續變更，這次不改。

## 邊緣情況（實作時要測）

| 情況 | 預期 | 狀態 |
|---|---|---|
| 使用者自己也傳 `--settings` | Claude Code 2.1.328 只讀最後一個設定檔。lmux 加在前面，因此使用者自己的檔案優先，該次啟動沒有 lmux scoped hook | 本機 mock API 驗證兩種順序與尾端空設定檔 |
| 使用者的 rc 定義了 `alias claude=…` | zsh／bash 的 alias 先於函式展開，函式不會被用到 | 已知限制，文件說明 |
| 使用者在登入啟動檔或可解析的家目錄來源檔定義自己的 `claude` 函式 | 保留自訂函式和現有全域 hook，提示手動整合 | zsh／Bash 啟動與遷移測試 |
| 巢狀 lmux 共用同一個狀態資料夾 | 第二次啟動交回既有 instance，保留其設定檔。使用不同狀態資料夾時，內層 tab 使用自己的設定檔 | apptest |
| `.bash_profile` source `.bashrc` | 已定義的 Claude 函式保留，重複載入不會加第二次參數 | zsh／Bash subprocess 測試 |
| 使用者自訂 zsh 啟動流程 | 啟動區塊需要能在登入 shell 執行。執行到區塊前就返回、或啟動時才改寫 ZDOTDIR，需要使用者調整啟動流程 | 安裝器可辨認繼承的 ZDOTDIR |
| lmux 還原 tab 時輸入 `claude --resume <id>` | 經過函式，有 hook | 捕捉到 lmux 注入的開頭 `--settings` 時，Restore／Fork 保留後續使用者旗標，並用裸 `claude` 讓新 tab 取得自己的路徑。其他顯式絕對路徑維持原樣 |

## 測試

- Core 單元測試：`SessionHooks` 產生的 JSON 含 16 個事件、指令與 `HookInstaller.command` 相同；`ShellStartupInstaller` 的 targets 規則、安裝不重複、解除安裝保留使用者後加的內容、沒被改過時還原原始位元組、lmux 建立的檔案會刪除。
- shell 實測：在 zsh 與 bash 以 `-ic` 載入區塊，有變數時 `type claude` 是函式、沒變數時不是；檔案讀不到時執行 `command claude`。
- apptest：終端機 tab 的環境有 `LMUX_CLAUDE_SETTINGS` 且檔案存在；安裝流程把全域 settings 的 lmux hook 移除。
- 手動：在 lmux 終端機 tab 跑 claude，sidebar 出現進行中。
