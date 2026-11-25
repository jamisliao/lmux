# Core / LmuxHooks

`LmuxHooks` implements lmux's non-wrapping agent integration layer: hook installation for Claude Code, Codex CLI, and Google Antigravity (`agy`), Unix socket wire framing (`lmux-hook`), payload normalization (`HookEvent`), per-pane agent state (`PaneAgent`), and live tool tracking (`ToolCallStream`).

## Hook Installers

- `HookInstaller`: Byte-preserving JSON editor (`JSONText`, `Pristine`) configured via `HookInstaller.Target` (`rootKey`, `style: .standard | .agyLifecycle`, `events`, `argument`, `appends`).
- `CodexHookInstaller`: Manages `$CODEX_HOME/hooks.json` (default `~/.codex/hooks.json`) under `"hooks"`.
- `AgyHookInstaller`: Manages `$LMUX_AGY_HOOKS_PATH` (default `~/.gemini/config/hooks.json`) under the top-level `"lmux"` group:
  - Events: `SessionStart`, `PreInvocation`, `PostInvocation`, `PreToolUse`, `PostToolUse`, `Stop`.
  - Tool events (`PreToolUse`, `PostToolUse`) wrap entries in `{"matcher":"*","hooks":[...]}`; lifecycle events use flat command handler arrays.
  - `HookInstaller.status(of:target:)` reports disabled Antigravity groups and verifies each event's command and tool coverage. Tool events require a managed handler that covers all tools. Installation can re-enable a disabled group when it contains only lmux hooks, and reports an error when it also contains other handlers.
  - Foreign groups remain byte-for-byte untouched; uninstall of an unmodified install restores the original file bytes via `Pristine`.

## Socket Wire Contract (`HookSocket` / `HookClient` / `lmux-hook`)

`lmux-hook` connects to `$LMUX_SOCKET` (default `~/Library/Application Support/lmux/lmux.sock`) and sends one newline-delimited JSON envelope per event:

```json
{"lmux":1,"pane":"<LMUX_PANE_ID>","agent":"agy","event":"PreToolUse","token":"<LMUX_PANE_NONCE>","sent_ns":0,"ppid":123,"ppgid":123,"pgroups":[],"penv":{},"hook":{...}}
```

- `"agent"`: `"codex"` or `"agy"` (omitted for Claude Code).
- `"event"`: Validated event name passed via CLI argv (`lmux-hook agy <Event>`), used as fallback by `HookEvent.parse(line:)` when stdin JSON omits `hookEventName` / `hook_event_name`.
- `"token"`: `LMUX_PANE_NONCE` (falls back to `LMUX_PANE_TOKEN`); events without the pane's nonce are dropped.

### Antigravity (`lmux-hook agy <Event>`) Stdout & Fast-Path Contract

- Outside lmux (`LMUX_PANE_ID` unset or binary missing), installed shell commands output JSON directly without launching `lmux-hook`.
- Inside lmux, `exec lmux-hook agy <Event>` replaces `sh` so `getppid()` resolves directly to `agy`.
- `PreToolUse` and `Stop` always emit `{"decision":"allow"}\n` (neutral pass-through / allow-stop per Antigravity's required `decision` schema, never `"auto_approve"`). All other Antigravity events (`SessionStart`, `PreInvocation`, `PostInvocation`, `PostToolUse`) emit `{}\n`.
