---
change: agy-cli-support
date: 2026-11-25
sha: 4cad0ad
mode: full
round: 1
findings:
  - { id: F1, severity: CRITICAL, dimension: 2, scenario: "", file: "Core/Sources/lmux-hook/main.swift:54", fix: "Carry the recognized Antigravity event argument through the hook envelope and cover all six documented payload shapes through the real socket.", status: open }
  - { id: F2, severity: WARNING, dimension: 3, scenario: "Antigravity 工具執行失敗時在執行記錄正確標記為失敗", file: "Core/Sources/LmuxHooks/HookEvent.swift:145", fix: "Verify the trajectory step identity on pre- and post-tool events and use it to correlate overlapping calls when tool IDs are absent.", status: open, reach: reachable }
  - { id: F3, severity: WARNING, dimension: 3, scenario: "在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出", file: "Core/Sources/LmuxHooks/HookInstaller.swift:110", fix: "Verify the neutral Stop output accepted by the supported Antigravity clients and align the shell fallback, bridge, tests and specification.", status: open, reach: reachable }
  - { id: F4, severity: WARNING, dimension: 3, scenario: "Antigravity 多輪工具迴圈執行與正常結束的狀態轉換", file: "Core/Sources/LmuxHooks/AgentState.swift:239", fix: "Honor Stop with fullyIdle false before sending a completion notification or finalizing active tool entries.", status: open, reach: reachable }
  - { id: F5, severity: WARNING, dimension: 4, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "App/Sources/LmuxUI/AgyCommand.swift:22", fix: "Match the real CLI flag arities and aliases so discarding prompt and remote options preserves the following session options.", status: open, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 2, scenario: "", file: "App/Sources/LmuxUI/WindowFooterView.swift:169", fix: "Drive footer presentation from the selected pane state and cover waiting, failed and interrupted presentations.", status: open, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 3, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/LmuxUI/HooksSetup.swift:202", fix: "Continue startup setup for other agents after a stale hook update sheet closes.", status: open, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 3, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/LmuxUI/HooksSetup.swift:121", fix: "Use the selected agent name in the temporary-copy installation warning.", status: open, reach: reachable }
  - { id: F9, severity: WARNING, dimension: 1C, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/lmux-apptest/Agy.swift:246", fix: "Fail explicitly on plan or apply errors and exercise the setup actions and rendered pane surfaces described by the scenario.", status: open, reach: reachable }
  - { id: F10, severity: SUGGESTION, dimension: 1C, scenario: "Antigravity 因錯誤結束時顯示失敗，使用者中斷時靜默回到閒置", file: "Core/Tests/LmuxHooksTests/AgyStateTests.swift:73", fix: "Assert that the unfocused error transition emits the failure notification.", status: open, reach: reachable }
  - { id: F11, severity: SUGGESTION, dimension: 1A, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:72", fix: "Tag the restart scenario as E2E or scope it to generating a sanitized restore command.", status: open, reach: reachable }
  - { id: F12, severity: WARNING, dimension: 5A, scenario: "", file: "GLOSSARY.md:69", fix: "Define Antigravity and Agent 遙測 in the living glossary and use its established waiting-state term in the feature.", status: open, reach: reachable }
  - { id: F13, severity: WARNING, dimension: 5A, scenario: "", file: "beat/CONTEXT.md:68", fix: "Describe Antigravity telemetry as hook-derived and reserve transcript metrics for agents with transcript parsers.", status: open, reach: reachable }
  - { id: F14, severity: WARNING, dimension: 5C, scenario: "", file: "beat/ARCHITECTURE.md:9", fix: "Add Antigravity to the architecture hook socket path and the LmuxHooks module description.", status: open, reach: reachable }
  - { id: F15, severity: SUGGESTION, dimension: 5C, scenario: "", file: "Core/Sources/LmuxHooks/AgyHookInstaller.swift:7", fix: "Document the public Antigravity installer and socket contract in a Core LmuxHooks module README.", status: open, reach: reachable }
  - { id: F16, severity: WARNING, dimension: 1A, scenario: "", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:1", fix: "Teach Beat lint to recognize the feature’s existing Traditional Chinese user story.", status: open, reach: reachable }
  - { id: F17, severity: SUGGESTION, dimension: 1B, scenario: "在既有 hooks.json 安裝與移除 Antigravity Hook 時保留其他設定", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:14", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F18, severity: SUGGESTION, dimension: 1B, scenario: "在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:26", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F19, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 多輪工具迴圈執行與正常結束的狀態轉換", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:36", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F20, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 提出問題或權限請求時顯示待輸入，作答後恢復進行中", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:47", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F21, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 因錯誤結束時顯示失敗，使用者中斷時靜默回到閒置", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:56", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F22, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 工具執行失敗時在執行記錄正確標記為失敗", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:66", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F23, severity: SUGGESTION, dimension: 1B, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:73", fix: "Teach Beat lint to recognize headless Swift tests under App/Sources/lmux-apptest.", status: open, reach: reachable }
  - { id: F24, severity: SUGGESTION, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:1", fix: "Use explicit change selection while multiple Beat changes are active.", status: open, reach: reachable }
  - { id: F25, severity: SUGGESTION, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:3", fix: "Record the intended preset if it should be explicit in the change metadata.", status: open, reach: reachable }
  - { id: F26, severity: WARNING, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:9", fix: "Record the verification SHA for this full run.", status: fixed, reach: reachable }
  - { id: F27, severity: WARNING, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:9", fix: "Write the matching verification report and record its outcome together.", status: fixed, reach: reachable }
  - { id: F28, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxHooks/HookInstaller.swift:230", fix: "Surface disabled groups and validate each installed command against its expected hook event.", status: open, reach: reachable }
  - { id: F29, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Contrast.swift:395", fix: "Repeat the timing check in an isolated App phase.", status: fixed }
  - { id: F30, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/PreviewPersistence.swift:185", fix: "Check that the split preview click reaches the WebView link handler in the headless harness.", status: fixed }
  - { id: F31, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Tests.swift:1090", fix: "Repeat the synthetic Claude restore using a clean process environment and verify the command and pane variables.", status: fixed }
  - { id: F32, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:53", fix: "Keep Core test temp directories outside the App harness hygiene scan by running the suites without overlap or with isolated outer temp roots.", status: fixed }
  - { id: F33, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:77", fix: "Repeat the full shell history hygiene check in a controlled session and trace any writes made by the harness.", status: open }
  - { id: F34, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:191", fix: "Repeat the full Core suite after concurrent compiler activity subsides.", status: fixed }
---

## Full verification — agy-cli-support

Both independent reviewers examined the current worktree, including uncommitted implementation and spec changes, against the change artifacts. The existing verification entry carried no SHA or report, so this is the first recorded round. The committed comparison starts at `9d48646`. Review started at `b868289`, and the worktree changes were committed as `4cad0ad` during the run. The reviewed implementation and spec content matches `4cad0ad`. The implementation and spec diff reviewed here has SHA-256 `7953aa277ecef7b8b9b4d46b3ebc2a92d92f4fd9d39111376ed44937a6f13fbe` (excluding the Beat verification artifacts).

| Dimension | Result |
| --- | --- |
| 1. Gherkin and coverage | Eight scenarios have executable checks. The headless UI checks exercise helper methods and settings plans, with gaps in user-facing actions and rendered status. Fixture payloads include synthetic event metadata. |
| 2. Proposal alignment | Published hook payloads fail at the normal ingress. The installer, lifecycle, UI and resume integration are present. The footer misses waiting and failure state. |
| 3. Design adherence | The shared installer and passive `PreToolUse` reply match the design. Stop handling, tool correlation and startup setup have gaps. |
| 4. Code quality | Resume option parsing and installer status checks have reachable issues. |
| 5. Living docs (advisory) | App README covers Antigravity. The glossary, telemetry context and architecture overview need updates. The reviewers identified no decision meeting the ADR criteria. |

### Critical findings

- **F1. Antigravity hooks fail to reach the pane with the published stdin format.** `lmux-hook agy <Event>` receives the event in argv. The bridge uses it for the stdout response and forwards the raw JSON. The parser then requires `hookEventName` or `hook_event_name`. Google’s schemas and examples omit that field, while the test fixtures insert it. Use the validated argv event during parsing and exercise the published shapes through the socket. [Bridge](../../../Core/Sources/lmux-hook/main.swift#L54) · [Parser](../../../Core/Sources/LmuxHooks/HookEvent.swift#L128) · [App fixture](../../../App/Sources/lmux-apptest/Agy.swift#L277) · [Antigravity hook contract](https://antigravity.google/docs/hooks.md)

- **F33. Full App shell-history check remains unresolved.** The harness observed a change in the size and modification time of `~/.zsh_history`. Metadata also changed after the full harness exited. The check measures the shared history file, so the result does not establish which process wrote it. Verify the full harness in a controlled shell session before relying on this check. [Harness history check](../../../App/scripts/apptest.sh#L77)

### Open warnings

- **F2. Tool result correlation.** Published pre- and post-tool payloads carry `stepIdx` and omit `toolCall.id`. The stream falls back to the last running call with the same tool name, so overlapping calls can swap outcomes. [Payload parsing](../../../Core/Sources/LmuxHooks/HookEvent.swift#L145) · [Tool stream](../../../Core/Sources/LmuxHooks/ToolCallStream.swift#L120) · [Antigravity hook contract](https://antigravity.google/docs/hooks.md)
- **F3. Stop stdout contract.** Google lists a required `decision`, while the spec, shell fallback and bridge emit `{}`. This review established a documentation mismatch. Verify the neutral response against the CLI and other clients sharing the global config. [Shell fallback](../../../Core/Sources/LmuxHooks/HookInstaller.swift#L110) · [Swift bridge](../../../Core/Sources/lmux-hook/main.swift#L17) · [Antigravity Stop contract](https://antigravity.google/docs/hooks.md#stop)
- **F4. Early completion.** `Stop` with `fullyIdle: false` indicates background work. The current path can mark the pane done, finalize active tool records and suppress the later completion notification. [Pane state](../../../Core/Sources/LmuxHooks/AgentState.swift#L239) · [Tool stream](../../../Core/Sources/LmuxHooks/ToolCallStream.swift#L142) · [Antigravity Stop contract](https://antigravity.google/docs/hooks.md#stop)
- **F5. Resume option arity.** `--remote-agent` is a switch and the parser consumes the next argument as its value. `--print` takes a prompt and the parser can treat that prompt as an option. Include `--prompt-interactive` in prompt filtering. The installed `agy` 1.5.16 help confirms `--resume` is an alias for `--conversation`. [Resume builder](../../../App/Sources/LmuxUI/AgyCommand.swift#L22) · [Antigravity CLI flags](https://antigravity.google/docs/cli/reference/#command-line-flags)
- **F6. Footer lifecycle status.** The footer uses an active Boolean and the last tool result. It can miss a pending question or failed turn and show a successful checkmark for an interrupted tool. [Footer](../../../App/Sources/LmuxUI/WindowFooterView.swift#L169)
- **F7. Startup sequencing.** Dismissing a stale Claude or Codex update sheet during startup can defer subsequent agent setup to another launch. [Setup flow](../../../App/Sources/LmuxUI/HooksSetup.swift#L202)
- **F8. Installer warning identity.** The temporary-copy warning names Claude Code when installing Antigravity hooks. [Setup warning](../../../App/Sources/LmuxUI/HooksSetup.swift#L121)
- **F9. Partial UI coverage.** The headless Antigravity phase checks menu titles and calls plan and controller methods directly. An uninstall planning error can skip assertions. Exercise the setup actions, close confirmation, pane title and rendered Inspector. [UI test phase](../../../App/Sources/lmux-apptest/Agy.swift#L246)
- **F12–F14. Living docs.** Define the Antigravity and agent telemetry terms, describe Antigravity’s hook-derived telemetry and add Antigravity to the architecture’s hook ingress. [Glossary](../../../GLOSSARY.md#L69) · [Context](../../CONTEXT.md#L68) · [Architecture](../../ARCHITECTURE.md#L9)
- **F16. Feature lint locale detection.** Beat reports `Feature description missing user story (As a / I want / So that)` for a feature with an existing Traditional Chinese user story. [Feature](features/agy-cli-support.feature#L1)
- **F28. Installer status can report inactive or miswired hooks as healthy.** The check counts commands inside an explicitly disabled group, and staleness compares an aggregate set of commands that can miss swapped event assignments. [Installer status](../../../Core/Sources/LmuxHooks/HookInstaller.swift#L230) · [Staleness check](../../../App/Sources/LmuxUI/AgySetup.swift#L24) · [Antigravity hook configuration](https://antigravity.google/docs/hooks.md)

### Open suggestions

- **F10–F11. Test coverage refinements.** Assert failure notification delivery and tag the actual restart path as E2E. [State tests](../../../Core/Tests/LmuxHooksTests/AgyStateTests.swift#L73) · [Restore scenario](features/agy-cli-support.feature#L72)
- **F15. Core module docs.** Document the public installer and its socket contract in a LmuxHooks README. [Installer facade](../../../Core/Sources/LmuxHooks/AgyHookInstaller.swift#L7)
- **F17–F23. Coverage lint classification.** Beat reports `@covered-by points at a non-test artifact (add "# @covered-by-structural: <why>" if intentional)` on lines 14, 26, 36, 47, 56, 66 and 73. The referenced Swift files contain executable assertions. [Feature](features/agy-cli-support.feature#L14)
- **F24–F25. Beat metadata.** Two changes are active and this change uses the default standard preset. Explicitly selecting `agy-cli-support` resolved change selection for this run. [Change status](status.yaml)

### Checks

- **Behavior.** `swift test --package-path Core` exited 0 on the full rerun (268 tests). The first run failed the existing socket latency check at p95 136.1 ms against a 100 ms limit. The rerun measured 52.8 ms (F34).
- **End to end.** The full `App/scripts/apptest.sh` exited 1. Antigravity lifecycle passed 54/54 and Antigravity restore passed 3/3. The harness used the already-built local Ghostty test resources via a temporary link.

  - Contrast exceeded its 30-second limit at 46.5 seconds in the full run. `App/scripts/apptest.sh --contrast` passed 14/14 in 28.2 seconds (F29).
  - The split WebView click missed its expected handler in the full run. `App/scripts/apptest.sh --preview` passed the preview check, WebKit verification, preview 153/153 and preview restore 7/7 (F30).
  - Claude restore missed the command and environment checks in the full run. An isolated retry restored the command and expected directory. The remaining assertion matched an inherited environment variable name containing its sentinel text. A clean-environment retry of the saved fixture passed 11/11 (F31).
  - The App temp directory scan picked up the Codex trust fixture created by the overlapping Core rerun. Its creation time matched that run and its contents matched the fixture. The generated directory was removed (F32). The shell-history check remains open (F33).
- **Lint.** Initial `validate-beat.mjs --change` exited 0 with four warnings. F26 and F27 are resolved by recording this report and its SHA. Feature lint exited 1 with one locale-detection error and seven Swift test classification warnings.
- **Testing context.** Gherkin-driven, coverage required by default, seven `@behavior` scenarios and one `@e2e` scenario. There were no modified living feature backups to compare. The CLI contract review used published hook schemas and installed CLI help. The automated App phases use fixture traffic.

Beat recorded **issues-found** with **2 open critical findings**, **13 open warnings** and **12 open suggestions**. The hook contract and shell-history check remain open before archive.
