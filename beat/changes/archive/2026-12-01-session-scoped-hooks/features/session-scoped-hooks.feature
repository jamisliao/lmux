# language: zh-TW
功能: Claude hook 只在 lmux 的終端機 tab 生效

  lmux 不再把 Claude hook 寫進全域 settings。lmux 每次啟動時寫出一份 hook 設定檔，
  在終端機 tab 設定環境變數 `LMUX_CLAUDE_SETTINGS` 指向它；shell 啟動檔裡的 lmux 啟動區塊
  只在這個變數有值時定義 `claude` 函式，讓 claude 以 `--settings` 讀 hook 設定檔。
  Claude Desktop、其他終端機裡的 claude 完全不執行 lmux 的 Claude hook。

  作為 同時用 lmux、Claude Desktop 與其他終端機跑 Claude Code 的使用者
  我想要 lmux 的 Claude hook 只在 lmux 的終端機 tab 裡執行
  這樣 其他地方的 Claude Code 不用為 lmux 多開程式，也不會因為某個開發版 lmux 被刪掉而失去狀態

  執行流程:
    1. lmux 啟動 → 寫出 hook 設定檔（指向這次啟動的 lmux 的 lmux-hook）
    2. lmux 開終端機 tab → 設定 `LMUX_CLAUDE_SETTINGS`
    3. 互動 shell 讀 shell 啟動檔 → lmux 啟動區塊定義 `claude` 函式
    4. 使用者輸入 `claude` → 函式加上 `--settings` → Claude Code 執行 Claude hook → lmux-hook → lmux

  關鍵決策:
    **rc 裡不寫路徑**：lmux 啟動區塊只讀環境變數，lmux 換位置、換版本都不用再改 shell 啟動檔。
    **讀不到 hook 設定檔就照常啟動**：寧可這次沒有 lmux 狀態，也不讓 claude 起不來。
    **安裝即取代**：同意安裝時一併從全域 settings 移除 lmux 的 Claude hook，避免同一個終端機 tab 收到兩份事件。

  不在範圍:
    用絕對路徑、`command claude` 或非互動 shell 啟動的 claude 不經過 lmux 啟動區塊，沒有 lmux 狀態。
    fish 等 zsh、bash 以外的 shell。

  # --- 終端機 tab 裡的 claude ---

  @e2e @happy-path
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 在終端機 tab 啟動 claude，sidebar 顯示 agent 狀態
    假設 已安裝 **lmux 啟動區塊**
    當 使用者在 **終端機 tab** 的 shell 輸入 claude 並送出一則訊息
    那麼 claude 讀取 **hook 設定檔**
    而且 這個 tab 顯示 **進行中**

  @behavior @happy-path
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 終端機 tab 以外的 claude 不執行 Claude hook
    假設 已安裝 **lmux 啟動區塊**，**全域 settings** 裡沒有 **Claude hook**
    當 使用者在 Claude Desktop 或另一個終端機程式裡使用 claude
    那麼 Claude Code 不執行任何 **Claude hook**

  @behavior @error-handling
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: hook 設定檔讀不到時，claude 照常啟動
    假設 已安裝 **lmux 啟動區塊**，**終端機 tab** 已開啟
    而且 **hook 設定檔** 已被刪除
    當 使用者在這個終端機 tab 輸入 claude
    那麼 claude 照常啟動，不顯示錯誤
    而且 這個 tab 沒有 agent 狀態

  @e2e @happy-path
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 終端機 tab 收不到 Claude hook 時，提議安裝 lmux 啟動區塊
    假設 沒有安裝 **lmux 啟動區塊**
    當 使用者在 **終端機 tab** 執行 claude 一段時間，lmux 都沒收到 **Claude hook** 事件
    那麼 這個 tab 出現提示卡，提議安裝 **lmux 啟動區塊**
    而且 提示卡不再提供「裝到另一個 Claude 設定資料夾」的選項

  @behavior @edge-case
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: hook 設定檔永遠指向這次啟動的 lmux
    假設 **hook 設定檔** 指向另一個位置的 lmux
    當 lmux 啟動
    那麼 **hook 設定檔** 指向這次啟動的 lmux 自己的 lmux-hook

  @behavior @edge-case
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 從終端機 tab 裡啟動另一個 lmux，不沿用外層 lmux 的 hook 設定檔
    假設 使用者在一個 lmux 的 **終端機 tab** 裡啟動另一個 lmux
    當 第二個 lmux 開出 **終端機 tab**
    那麼 這些 tab 裡的 claude 讀第二個 lmux 的 **hook 設定檔**

  # --- 安裝與解除安裝 ---

  @e2e @happy-path
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 安裝時一次列出兩邊的變更，同意後才寫入
    假設 **全域 settings** 裡有 lmux 的 **Claude hook** 和使用者自己的 hook
    而且 使用者的家目錄有 `~/.zshrc`
    當 使用者打開安裝畫面
    那麼 畫面列出 `~/.zshrc` 要加入的 **lmux 啟動區塊**，以及 **全域 settings** 要移除的 **Claude hook**
    當 使用者同意
    那麼 `~/.zshrc` 有一個 **lmux 啟動區塊**
    而且 **全域 settings** 的內容原樣保留
    當 使用者在新開的驗證 pane 啟動 claude 且 lmux 收到這次驗證的 scoped hook
    那麼 **全域 settings** 裡沒有 lmux 的 **Claude hook**，使用者自己的 hook 原樣保留

  @behavior @error-handling
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 在安裝畫面取消，不改任何檔案
    假設 使用者打開安裝畫面
    當 使用者取消
    那麼 **shell 啟動檔** 與 **全域 settings** 的內容都不變

  @behavior @happy-path
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 寫入每個已存在的 shell 啟動檔
    假設 使用者的家目錄有 `~/.zshrc` 和 `~/.bash_profile`，沒有 `~/.bashrc`
    當 使用者同意安裝
    那麼 `~/.zshrc` 和 `~/.bash_profile` 各有一個 **lmux 啟動區塊**
    而且 lmux 不建立 `~/.bashrc`

  @behavior @edge-case
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 沒有任何 shell 啟動檔時，依登入 shell 建立一個
    假設 使用者的家目錄沒有任何 **shell 啟動檔**，登入 shell 是 bash
    當 使用者同意安裝
    那麼 lmux 建立 `~/.bash_profile`，內容只有 **lmux 啟動區塊**

  @behavior @edge-case
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 已經有 lmux 啟動區塊的檔案不重複加
    假設 `~/.zshrc` 已有一個 **lmux 啟動區塊**
    當 使用者再次同意安裝
    那麼 `~/.zshrc` 仍只有一個 **lmux 啟動區塊**

  @behavior @happy-path
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 解除安裝移除 lmux 啟動區塊
    假設 `~/.zshrc` 有一個 **lmux 啟動區塊**，安裝後使用者在檔案其他地方加了內容
    當 使用者解除安裝
    那麼 `~/.zshrc` 不再有 **lmux 啟動區塊**
    而且 使用者後來加的內容保留

  @behavior @happy-path
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: 安裝後沒被改過的 shell 啟動檔，解除安裝時還原成安裝前的內容
    假設 lmux 安裝後，`~/.zshrc` 沒有被其他人改過
    當 使用者解除安裝
    那麼 `~/.zshrc` 與安裝前的內容完全相同

  @behavior @happy-path
  # @covered-by: App/Sources/lmux-apptest/NewUser.swift
  場景: 升級後發現全域 settings 還有舊的 Claude hook，提議改成新的安裝方式
    假設 **全域 settings** 裡還有 lmux 的 **Claude hook**
    當 lmux 啟動
    那麼 lmux 提議改成 **lmux 啟動區塊** 的安裝方式
    當 使用者選擇 Not Now
    那麼 同一個位置的 lmux 之後啟動不再提議

  @behavior @happy-path
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: lmux-hook 指令列安裝採用同一套行為
    假設 使用者的家目錄有 `~/.zshrc`
    而且 **全域 settings** 裡有 lmux 的 **Claude hook**
    當 使用者執行 lmux-hook install
    那麼 `~/.zshrc` 有一個 **lmux 啟動區塊**
    而且 **全域 settings** 的內容原樣保留
    而且 指令提示使用者在 lmux 驗證 pane 後完成遷移

  @behavior @edge-case
  # @covered-by: Core/Tests/LmuxHooksTests/SessionHooksTests.swift
  場景: Codex 的 hook 不受影響
    假設 使用者已安裝 Codex 的 lmux hook
    當 使用者安裝或解除安裝 **lmux 啟動區塊**
    那麼 Codex 的 hook 設定與信任紀錄不變
