# Claude hook 限於 lmux 終端機 tab 的實作計畫

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**目標**　Claude Code 在 lmux 的互動終端機 tab 內透過獨立設定檔傳送 hook 事件，安裝時清除舊的全域 lmux hook。

**架構**　LmuxHooks 產生設定檔並提供 CLI 與 App 共用的安裝計畫。App 在首次建立或還原 tab 前寫入設定檔。shell 啟動區塊從環境取得路徑，沿用既有 hook payload、socket 和 sidebar 狀態判定。

**技術**　Swift 6、Swift Testing、AppKit／SwiftUI、zsh／bash、Ghostty 與既有 apptest harness。

規格見 [proposal.md](proposal.md)、[design.md](design.md) 與 [feature](features/)。shell 函式與全域遷移的權衡已記錄於 [ADR 0002](../../../../docs/adr/0002-claude-hooks-via-shell-function.md)。

## Quality Principles

**Testing:** Tests verify behavior (return values, state changes, responses), not wiring.
If the main assertion is `toHaveBeenCalledWith`, rewrite to assert on the function's output.

**Code:** No single new file exceeds ~300 lines. If it grows past that, split into focused sub-modules.

原計畫涵蓋 13 個實作與測試檔案。實作時新增三個既有檔案的必要變更：`Agent.swift` 過濾會阻斷 Restore／Fork 的暫存參數，`RealWindow.swift` 驗證顯示檔案清單後的確認畫面尺寸，`Regressions.swift` 移除已停用的設定資料夾提示檢查。連同 7 個規格、計畫、ADR 與詞彙表檔案，從基底算起共 23 個檔案。

每項先新增對應的失敗測試，通過下列指定檢查後再提交該項檔案。App 測試套用 Task 6 的隔離 fixture。對於涉及既有測試呼叫者的 API，先保留相容入口並在最後一個呼叫者遷移後一併移除。

## 實作前確認

- 用隔離的 home 跑實際 bash 與 zsh 登入 shell。依現行目標規則，只有 .bashrc 的 Bash 登入 shell、只有 Bash 啟動檔的 zsh、以及 fish 都可能在移除舊 hook 後讀不到新區塊。另測 .bash_login／.profile，因新增 .bash_profile 可能改變 Bash 的載入順序。Task 2 與 Task 5 開始前應先確認這些情況的提示、成功狀態及何時清除舊 hook。現有選檔規則列於 design。
- 先用 `App/scripts/claude-api-mock.py`、暫存 Claude config 和匿名 fixture，對 `claude -p` 傳兩個各有可辨識 hook 標記的 `--settings` 檔案，各跑一種順序。記下版本和結果，再確認如何保留使用者原有參數。另用 `ClaudeCommand.resume` 的現有邏輯分析正常啟動後捕捉到的 argv，確認 Restore／Fork 能否沿用當次設定並保留使用者傳入的檔案。若需更動持久化或 resume 的行為，先確認規格與檔案範圍，再實作 Task 2。既有 alias 及自訂函式也納入 preflight，確認區塊載入與使用者自訂啟動參數的相容範圍。
- 舊版提示曾讓使用者把 hook 裝到其他 Claude 設定資料夾。此計畫以現有標準設定解析及 CLI 明確指定的 `--settings <path>` 為遷移來源。確認畫面列出實際清理的路徑，並說明曾另行安裝的設定可指定路徑遷移。若需要自動掃描多個額外設定資料夾，先確認範圍與使用者同意方式。

實作採用登入檔檢查來保留仍可用的舊 hook。Claude Code 2.1.328 僅讀取最後一個 `--settings`，因此使用者明確選定的設定優先。實際捕捉的 argv 包含 lmux 注入路徑，Restore／Fork 已改在新 tab 重新載入。結果見 [design.md](design.md)。

### Task 1 — 產生私有 Claude hook 設定檔

**檔案**

- 新增 `Core/Sources/LmuxHooks/SessionHooks.swift`
- 新增 `Core/Tests/LmuxHooksTests/SessionHooksTests.swift`

- [x] 先在暫存目錄種入指向舊 binary 的 0644 檔案，呼叫新 API 後解析 JSON。斷言根物件只有 `hooks`，事件集合為 `HookInstaller.events` 的 16 項，每個事件只有一個 group 與一個等同現有 `HookInstaller.group` 的 handler。以含空格和單引號的 binary 路徑確認序列化和 shell 引號，斷言檔案權限是 0600。
- [x] 沿用空白設定的既有渲染分支與原子寫入。

```swift
public enum SessionHooks {
    public static func settingsJSON(hookPath: String) -> String {
        let group = HookInstaller.group(hookPath: hookPath)
        let events = HookInstaller.events.map { JSONValue.Member($0, .array([group])) }
        return JSONValue.object([.init("hooks", .object(events))]).render() + "\n"
    }

    public static func write(to url: URL, hookPath: String) throws {
        try PrivateFile.replace(url, Data(settingsJSON(hookPath: hookPath).utf8), mode: 0o600)
    }
}
```

- [x] 執行 `swift test --package-path Core --filter SessionHooksTests`，預期 16 個事件與私有檔案檢查通過。

### Task 2 — 規劃 shell 啟動區塊的安裝

**檔案**

- 新增 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift`
- 修改 `Core/Tests/LmuxHooksTests/SessionHooksTests.swift`

- [x] 在暫存 home 測試三份檔案各自存在、同時存在及全都不存在。另用只有 .zshrc 與 .bash_profile 的 fixture 實際套用，確認兩檔各有一個區塊且 .bashrc 仍不存在，重跑比較位元組。以 `/bin/bash`、`/bin/zsh`、fish 做無檔案案例。斷言現有檔案按 .zshrc、.bashrc、.bash_profile 的順序取用，Bash fallback 只建立 .bash_profile，其他 fallback 只建立 .zshrc。重跑安裝最多留一個完整區塊。
- [x] 以 `targets(home:loginShell:fileExists:)` 決定新增目標，提供同一份三檔清單供後續查狀態及規劃移除。同一實體檔案若有兩個啟動檔路徑指向它，依實體路徑只產生一筆變更，並測試 symlink 保留。使用 `HookInstaller.read` 保留 BOM 並回報無法解碼的檔案。以獨立的標記行辨認完整區塊，保留原有位元組並在後面加空行與區塊。新檔只含區塊和結尾換行。
- [x] 用 .zshrc 和 .bashrc 的隔離 fixture 載入下列區塊，以暫存 PATH 下的 `claude` 記錄逐個 argv。測試沒有變數、空值、設定可讀、路徑有空格、設定消失、既有 alias、`set -u`，以及 bash profile 載入 bashrc 後再定義一次。沒有變數時以沒有函式且直接執行 fixture 證明參數原樣傳遞。有 alias 時保留其優先序，且 shell 啟動成功。zsh 以 `claude() {` 在已有 alias 時會在解析階段報錯，因此用兩個 shell 均支援的 `function` 語法。

```sh
# >>> lmux: Claude Code hooks in lmux tabs >>>
if [ -n "${LMUX_CLAUDE_SETTINGS:-}" ]; then
  function claude {
    if [ -r "$LMUX_CLAUDE_SETTINGS" ]; then
      command claude --settings "$LMUX_CLAUDE_SETTINGS" "$@"
    else
      command claude "$@"
    fi
  }
fi
# <<< lmux <<<
```

- [x] 執行 `swift test --package-path Core --filter ShellStartupInstallerTests`，預期檔案選擇、重複安裝與 shell subprocess 檢查通過。

### Task 3 — 解除安裝並還原 shell 啟動檔

**檔案**

- 修改 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift`
- 修改 `Core/Tests/LmuxHooksTests/SessionHooksTests.swift`

- [x] 安裝到同一個暫存 home 的多份檔案後逐一解除，斷言未編輯檔逐位元組還原、lmux 建立且未編輯的檔案被刪除、含使用者新增行的檔案保留那些行。覆蓋使用者把內容加在區塊前面、後面，以及最後一行原先沒有換行。遇到不完整標記時回報路徑並保留原檔。
- [x] 在 `planUninstall(home:pristineDirectory:)` 先比對 `HookInstaller.Pristine.digest`。符合時用原始內容或 `removesFile`，其餘只裁掉標記區塊及確定由安裝加入的相鄰分隔。沿用 `HookInstaller.apply(_:pristineDirectory:)` 的逐檔寫入、模式保留和檔案更動檢查。
- [x] 執行 `swift test --package-path Core --filter ShellStartupInstallerTests`，預期多檔還原、使用者修改保留與 stale-file 檢查通過。

### Task 4 — 共用 Claude 遷移計畫

**檔案**

- 修改 `Core/Sources/LmuxHooks/ShellStartupInstaller.swift`、`Core/Tests/LmuxHooksTests/SessionHooksTests.swift`

- [x] 新增共用入口 `planMigration(home:loginShell:settingsPath:pristineDirectory:)`。先完整規劃 shell 變更，確認舊設定有 lmux hook 才呼叫 `HookInstaller.planUninstall`，最後附上有差異的全域移除變更。提供按路徑回報區塊存在及舊 hook 存在的狀態，App 與 CLI 都以「至少一份檔有區塊、舊 hook 已清除」判定安裝完成。
- [x] 以同一個 group 含 lmux 和使用者 handler、其他事件、使用者空容器及非 hook 設定的 fixture 驗證清除精度。測試所有變更可先預覽且零寫入，無法讀取或解析舊設定時規劃階段回報錯誤，部分套用後重規劃僅列出尚未完成的變更。將 Codex 的 `hooks.json` 和 `config.toml` 放入同一 fixture，安裝及解除 Claude 啟動區塊後比較兩檔原始 bytes。
- [x] 執行 `swift test --package-path Core --filter 'ShellStartupInstallerTests|InstallerTests|CodexTests'`，預期上述斷言和既有 JSON／trust 回歸檢查通過。

### Task 5 — 遷移 `lmux-hook` Claude 子命令

**檔案**

- 修改 `Core/Sources/lmux-hook/main.swift`
- 修改 `Core/Tests/LmuxHooksTests/SessionHooksTests.swift`

- [x] 參考 `CodexTests.hookBinaryTagsCodexEvents` 取得 SwiftPM 編譯的 binary。在 subprocess 明確傳入暫存 `HOME`、`SHELL`、`LMUX_STATE_DIR` 和舊設定路徑。依序執行 `status`、`install --dry-run`、`install`、再一次 `install`、`status`、`uninstall --dry-run`、`uninstall`。斷言 dry-run 印出各路徑且 fixture bytes 不變，安裝移除舊 hook，status 列出三個 startup path 與舊 hook 狀態，未完成沿用退出碼 3，解除只移除區塊。另用不同的預設及 legacy alternate settings 夾驗證 `--settings` 只清除指定路徑的 lmux hook，使用者 hook 及另一份設定保留。
- [x] 在 Claude 分支取 `HOME`／`SHELL` 與共用 planner。保留 `--settings` 作為舊 settings 遷移來源，`--hook-path` 用於現有 Codex 安裝，更新 help。照預覽順序套用有差異的變更，輸出成功路徑；遇錯保留已寫入檔案、輸出出錯路徑並停止。Codex 繼續經原有單檔流程。
- [x] 執行 `swift test --package-path Core --filter 'SessionHooksCLITests|CodexTests'`，預期 CLI 與 Codex tag／trust 檢查通過。

### Task 6 — 隔離 apptest 的 shell 啟動檔

**檔案**

- 修改 `App/scripts/apptest.sh`

- [x] 先配置與既有 settings fixture 同層的暫存 shell home，種入 `.zshrc`。對會呼叫 Claude 安裝計畫的 harness 傳入該 home，且維持 `lmux_isolated_shell` 的 ZDOTDIR、HISTFILE、資源及原有 hygiene checks。對 App 內啟動安裝時使用明確的測試 home 注入（Task 8 的 controller 測試進入點），包含 RealWindow 既有 sheet 測試。任何可套用安裝的 headless 測試都先確認測試 home 位於該輪暫存目錄。
- [x] 執行 `bash -n App/scripts/apptest.sh`，預期退出碼 0。在暫存目錄單獨執行 fixture 初始化，確認 rc 與 Claude settings 的解析路徑都位於同一測試根目錄。

### Task 7 — 映射 App 啟動、嵌套環境及 tab 設定

**檔案**

- 修改 `App/Sources/LmuxUI/Paths.swift`、`App/Sources/LmuxUI/Controller.swift`
- 修改 `App/Sources/lmux-apptest/NewUser.swift`、`App/scripts/apptest.sh`

- [x] 讓 `App/scripts/apptest.sh --session-hooks` 用隔離 fixture 執行既有 `lmux-apptest --newuser` 路線，透過測試專用環境旗標只執行 session hook 案例，預設套件也走過相同案例。以外層路徑作為程序繼承值，同時預先在本輪 state dir 寫入錯誤 binary 路徑的設定。讀取真實 tab 的環境與設定檔，斷言子程序看到本輪 `<stateDir>/claude-hooks.json`、其內容指向本輪 `hookBinary`，權限為 0600。以真實 tab 執行假 Claude，核對 argv 只含內層的設定檔。刪除該檔後從同一 tab 重啟假 Claude，確認啟動成功且沒有 `--settings` 或 agent 狀態。另讓設定輸出位置無法替換，斷言 App 仍能開出終端機 tab。
- [x] `LmuxPaths.claudeHooksSettings` 使用 `stateDir.appendingPathComponent("claude-hooks.json")`。在 `start` 通過 state dir 和單一 instance 檢查後、還原或建立任何 pane 前呼叫 `SessionHooks.write`，失敗記錄到現有 log。`inheritedNames` 加入 `LMUX_CLAUDE_SETTINGS`，沿用 `ghostty_init` 前清理；`makePane` 為一般與還原的 terminal pane 使用本輪路徑。
- [x] 執行 `App/scripts/apptest.sh --session-hooks`，預期首個 tab、覆寫舊檔、內層環境和寫入失敗案例均通過。同一 state dir 第二次啟動若由 control socket 交回既有 instance，斷言該次啟動不覆寫設定；巢狀 instance 用不同的 state dir。

### Task 8 — App 預覽並套用遷移

**檔案**

- 修改 `App/Sources/LmuxUI/HooksSetup.swift`
- 修改 `App/Sources/lmux-apptest/NewUser.swift`、`App/Sources/lmux-apptest/Tests.swift`

- [x] 由既有安裝測試搬出 Claude 舊版全域安裝斷言，改用實際 sheet 的資料與確認動作。用 .zshrc 和含個人 Stop handler 的舊 settings 驗證同一畫面有兩檔差異，開啟與取消後 bytes 原樣，確認後 .zshrc 恰有一個區塊且 Stop handler 保留。打開後修改第二份檔，驗證 UI 報告先前成功的路徑及失敗檔，保留修改且停止後續寫入，再次打開可完成遷移。
- [x] Claude 使用 Task 3 的多檔計畫；確認畫面按順序顯示所有有差異的檔案與合併 diff。將 sheet 建構及確認處理留在可由 harness 掛到測試 window 的內部方法，正式入口保留 headless 守衛，在此任務加入明確的測試 home 注入。沿用 sheet 的使用者同意程序，每次套用確認過的 `Change`。遇到 `changedSincePlanned` 停止且顯示可重新開啟預覽的錯誤。Codex 的單檔 diff、確認、重規劃與 trust 流程沿用現有入口。沿用 RealWindow 的 sheet 建構入口和折疊預設，讓既有尺寸、取消後焦點檢查使用 Task 6 的 fixture。Claude 文案列出實際路徑、可重新開啟預覽的選單、解除時移除 shell 區塊，以及安裝後新開 tab 的步驟。失敗顯示檔案、原因和已完成的路徑。
- [x] 執行 `App/scripts/apptest.sh --session-hooks`，預期預覽、取消、部分成功、重試均通過。在既有 RealWindow CI job 驗收 sheet 的實際操作。在 verify 另檢視多檔 diff 的展開、捲動、取消及失敗後重開預覽。

### Task 9 — 更新啟動遷移提示

**檔案**

- 修改 `App/Sources/LmuxUI/HooksSetup.swift`、`App/Sources/lmux-apptest/NewUser.swift`

- [x] 先建立含單一舊 lmux handler 的設定，將遷移判定與接受的寫入共用化，以隔離的 UserDefaults 驗證首次會提議遷移，Not Now 後相同 binary 路徑再次啟動不提議，路徑 A、B 各提示一次，回到 A 時維持記錄，移除舊 hook 後不再出現遷移提示。包含只有舊 CLI 安裝、從未設定首次啟動畫面偏好的情況。
- [x] 將 `installedHookIsStale` 的觸發改成共用狀態的舊 hook 判斷，沿用可見 key window 與 `updateOfferedKey`，以本輪 `hookBinary` 加上 `session-scoped` 為每個位置的紀錄，讀取舊偏好格式。只要還有舊 hook 就走遷移判定，避免按 Not Now 後落到首次安裝。Claude 的暫存 app binary 路徑在本次啟動產生的 JSON 使用，安裝進 rc 的區塊本身與 app 路徑無關；清除 Claude 文案中「會永久寫入 binary 路徑」的描述。保留既有 Codex 安裝與 translocation 處理。
- [x] 執行 `App/scripts/apptest.sh --session-hooks`，預期遷移提示 fixture 通過。

### Task 10 — 顯示 Claude 安裝狀態

**檔案**

- 修改 `App/Sources/LmuxUI/SettingsWindow.swift`、`App/Sources/lmux-apptest/NewUser.swift`

- [x] 驗證 Settings 對未安裝、部分遷移與完成遷移的狀態。以 Task 4 的共用判定顯示 shell 啟動區塊，說明需在新開啟的互動終端機 tab 使用 `claude`，並依 preflight 確認的目標規則說明受限的登入 shell。
- [x] 執行 `App/scripts/apptest.sh --session-hooks`，預期 Settings fixture 通過。

### Task 11 — 更新收不到 hook 的提示卡

**檔案**

- 修改 `App/Sources/LmuxUI/HooksHint.swift`、`App/Sources/LmuxUI/Controller.swift`
- 修改 `App/Sources/lmux-apptest/NewUser.swift`

- [x] 沿用 `runNewUser` 的假 Claude 終端機程式，將已有提示卡情境抽成可由 `--session-hooks` 呼叫的檢查。assert 使用者看到安裝啟動區塊的動作、點擊在測試 window 掛上 Task 8 的實際安裝 sheet；沒有 Install There／Choose Folder 動作。保留 dismiss、焦點留在 terminal、已收到 hook 與 Codex 不出現 Claude 提示的檢查。
- [x] 保留判斷 Claude 程序、等待 hook 以及被動卡片生命週期。把確認動作改成 `presentHooksSheet(install: true)`，移除只用在此提示的 config dir 推測、測試 override 和選擇資料夾動作。已安裝的使用者提示重新打開終端機 tab 再啟動 Claude，讓 shell 重新讀取區塊。
- [x] 執行 `App/scripts/apptest.sh --session-hooks`，預期提示卡文字、操作及抑制條件通過。

### Task 12 — 用真實 Claude CLI 驗證 tab 到 sidebar

**檔案**

- 修改 `App/scripts/e2etest.sh`、`App/Sources/lmux-apptest/NewUser.swift`

- [x] 與 Task 5 的 CLI 切換一同驗證 fixture。把 e2e script 由「安裝到 temp Claude settings」改為用 Task 5 的 CLI 安裝到 temp home，並由 `lmux_isolated_shell` 產生在 ZDOTDIR 的 .zshrc 載入 temp HOME/.zshrc。在 fixture PATH 提供名為 `claude` 的 wrapper，仍以原有暫存 HOME／CLAUDE_CONFIG_DIR、mock API 及獨立暫存目錄執行真實 binary。讓 `LMUX_E2E_CLAUDE_CMD` 使用裸 `claude`，確保真實互動 shell 走函式，保留 Fork Session 使用相同 fixture 的相容性。依本輪唯一的 fixture 路徑及模型值辨認清理目標，涵蓋新增參數後的 argv 順序。
- [x] 執行真實 CLI，由既有 `--newuser` 路線執行新增的真實 CLI 斷言，再跑既有 e2e 檢查。等待 `SessionStart`，在 mock API 保持請求中的期間斷言該 tab 進入 `.running` 且 sidebar 顯示對應狀態，回應完成後既有 rewind 檢查繼續。fixture 先以舊全域 lmux hook 加一個可標記的個人 hook 開始，遷移後驗證單次 SessionStart 只轉送一次且個人 hook 也實際觸發。再以同一 fixture 的外部互動 shell 做對照，移除 `LMUX_CLAUDE_SETTINGS`，確認個人標記出現、lmux 標記為零。
- [x] 將 preflight 確認的參數行為寫回 design 的邊緣情況。測試一般 `claude --resume` 及 Fork 使用目前 tab 的設定檔與使用者原先提供的設定，依確認的 CLI 版本行為設定斷言；不把測試 binary 或真實帳號資料寫到規格中。
- [x] 執行 `bash -n App/scripts/e2etest.sh` 、`App/scripts/e2etest.sh` 及共用 launcher 的 `--running` 與 `--hover` 模式，預期無需網路或帳號即可觀察新的 hook 管道和通過既有互動流程。

## 驗收與情境對照

| Feature 情境 | 任務與測試入口 |
| --- | --- |
| 在終端機 tab 啟動 claude，sidebar 顯示 agent 狀態 | Task 7 真實 tab fixture、Task 12 真實 CLI e2etest |
| 終端機 tab 以外的 claude 不執行 Claude hook | Task 2 shell subprocess、Task 12 外部對照 |
| hook 設定檔讀不到時，claude 照常啟動 | Task 2 shell subprocess、Task 7 真實 tab fixture |
| 終端機 tab 收不到 Claude hook 時，提議安裝 lmux 啟動區塊 | Task 11 提示卡 apptest |
| hook 設定檔永遠指向這次啟動的 lmux | Task 1 Swift Testing、Task 7 真實 tab fixture |
| 從終端機 tab 裡啟動另一個 lmux，不沿用外層 lmux 的 hook 設定檔 | Task 7 真實 tab fixture |
| 安裝時一次列出兩邊的變更，同意後才寫入 | Task 8 安裝 sheet apptest |
| 在安裝畫面取消，不改任何檔案 | Task 8 安裝 sheet apptest |
| 寫入每個已存在的 shell 啟動檔 | Task 2 Swift Testing |
| 沒有任何 shell 啟動檔時，依登入 shell 建立一個 | Task 2 Swift Testing |
| 已經有 lmux 啟動區塊的檔案不重複加 | Task 2 Swift Testing |
| 解除安裝移除 lmux 啟動區塊 | Task 3 Swift Testing |
| 安裝後沒被改過的 shell 啟動檔，解除安裝時還原成安裝前的內容 | Task 3 Swift Testing |
| 升級後發現全域 settings 還有舊的 Claude hook，提議改成新的安裝方式 | Task 9 遷移 apptest |
| lmux-hook 指令列安裝採用同一套行為 | Task 5 CLI subprocess |
| Codex 的 hook 不受影響 | Task 4 Swift Testing、Task 5 CodexTests |

- 實作各項測試時，以 repo 既有的 Gherkin 註解方式註明對應情境。
- `/beat:apply` 結尾執行 `App/scripts/apptest.sh` 與 `App/scripts/e2etest.sh`。專用端對端測試需要已安裝的真實 Claude CLI 與 repo 的 GhosttyKit。
- `/beat:verify` 執行本機完整 `scripts/test-local.sh`，以及 `App/scripts/e2etest.sh`。CI 照現有 job 分層，e2e job 由既有 `e2e` input 啟用，本機 wrap-up 的 e2etest 仍為本變更的驗收步驟。
