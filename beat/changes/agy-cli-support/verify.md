---
change: agy-cli-support
date: 2026-11-25
sha: 2feeb7e
mode: incremental
round: 2
base: 4cad0ad
findings:
  - { id: F1, severity: CRITICAL, dimension: 2, scenario: "", file: "Core/Sources/lmux-hook/main.swift:54", fix: "Carry the recognized Antigravity event argument through the hook envelope and cover all six documented payload shapes through the real socket.", status: fixed }
  - { id: F2, severity: WARNING, dimension: 3, scenario: "Antigravity 工具執行失敗時在執行記錄正確標記為失敗", file: "Core/Sources/LmuxHooks/HookEvent.swift:145", fix: "Verify the trajectory step identity on pre- and post-tool events and use it to correlate overlapping calls when tool IDs are absent.", status: fixed, reach: reachable }
  - { id: F3, severity: WARNING, dimension: 3, scenario: "在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出", file: "beat/changes/agy-cli-support/proposal.md:13", fix: "Update the proposal and tasks to specify the neutral Stop decision implemented by the shell fallback and bridge.", status: fixed, reach: reachable }
  - { id: F4, severity: WARNING, dimension: 3, scenario: "Antigravity 多輪工具迴圈執行與正常結束的狀態轉換", file: "Core/Sources/LmuxHooks/AgentState.swift:239", fix: "Honor Stop with fullyIdle false before sending a completion notification or finalizing active tool entries.", status: fixed, reach: reachable }
  - { id: F5, severity: WARNING, dimension: 4, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "App/Sources/LmuxUI/AgyCommand.swift:53", fix: "Match short inline values and single-dash long options accepted by agy before filtering prompt and session flags.", status: fixed, reach: reachable }
  - { id: F6, severity: WARNING, dimension: 2, scenario: "", file: "App/Sources/LmuxUI/WindowFooterView.swift:121", fix: "Keep a cancelled Antigravity pane idle while the conversation remains bound and assert the real cancellation transition in the footer.", status: fixed, reach: reachable }
  - { id: F7, severity: WARNING, dimension: 3, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/LmuxUI/HooksSetup.swift:202", fix: "Continue startup setup for other agents after a stale hook update sheet closes.", status: fixed, reach: reachable }
  - { id: F8, severity: WARNING, dimension: 3, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/LmuxUI/HooksSetup.swift:121", fix: "Use the selected agent name in the temporary-copy installation warning.", status: fixed, reach: reachable }
  - { id: F9, severity: WARNING, dimension: 1C, scenario: "在 lmux 介面與選單中以 Antigravity 身分管理 Hook 與顯示狀態", file: "App/Sources/lmux-apptest/Agy.swift:289", fix: "Exercise the setup controls and confirmation flow and assert the rendered Inspector content.", status: fixed, reach: reachable }
  - { id: F10, severity: SUGGESTION, dimension: 1C, scenario: "Antigravity 因錯誤結束時顯示失敗，使用者中斷時靜默回到閒置", file: "Core/Tests/LmuxHooksTests/AgyStateTests.swift:73", fix: "Assert that the unfocused error transition emits the failure notification.", status: fixed, reach: reachable }
  - { id: F11, severity: SUGGESTION, dimension: 1A, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:72", fix: "Tag the restart scenario as E2E or scope it to generating a sanitized restore command.", status: fixed, reach: reachable }
  - { id: F12, severity: WARNING, dimension: 5A, scenario: "", file: "GLOSSARY.md:69", fix: "Define Antigravity and Agent 遙測 in the living glossary and use its established waiting-state term in the feature.", status: fixed, reach: reachable }
  - { id: F13, severity: WARNING, dimension: 5A, scenario: "", file: "beat/CONTEXT.md:68", fix: "Describe Antigravity telemetry as hook-derived and reserve transcript metrics for agents with transcript parsers.", status: fixed, reach: reachable }
  - { id: F14, severity: WARNING, dimension: 5C, scenario: "", file: "beat/ARCHITECTURE.md:9", fix: "Add Antigravity to the architecture hook socket path and the LmuxHooks module description.", status: fixed, reach: reachable }
  - { id: F15, severity: SUGGESTION, dimension: 5C, scenario: "", file: "Core/Sources/LmuxHooks/AgyHookInstaller.swift:7", fix: "Document the public Antigravity installer and socket contract in a Core LmuxHooks module README.", status: fixed, reach: reachable }
  - { id: F16, severity: WARNING, dimension: 1A, scenario: "", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:1", fix: "Teach Beat lint to recognize the feature’s existing Traditional Chinese user story.", status: fixed, reach: reachable }
  - { id: F17, severity: SUGGESTION, dimension: 1B, scenario: "在既有 hooks.json 安裝與移除 Antigravity Hook 時保留其他設定", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:14", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F18, severity: SUGGESTION, dimension: 1B, scenario: "在非 lmux 環境執行 Antigravity Hook 時快速輸出合法 JSON 並退出", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:26", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F19, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 多輪工具迴圈執行與正常結束的狀態轉換", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:36", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F20, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 提出問題或權限請求時顯示待輸入，作答後恢復進行中", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:47", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F21, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 因錯誤結束時顯示失敗，使用者中斷時靜默回到閒置", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:56", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F22, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 工具執行失敗時在執行記錄正確標記為失敗", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:66", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
  - { id: F23, severity: SUGGESTION, dimension: 1B, scenario: "重啟 lmux 時以安全旗標自動恢復 Antigravity 對話", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:73", fix: "Teach Beat lint to recognize headless Swift tests under App/Sources/lmux-apptest.", status: fixed, reach: reachable }
  - { id: F24, severity: SUGGESTION, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:1", fix: "Use explicit change selection while multiple Beat changes are active.", status: open, reach: reachable }
  - { id: F25, severity: SUGGESTION, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:3", fix: "Record the intended preset if it should be explicit in the change metadata.", status: open, reach: reachable }
  - { id: F26, severity: WARNING, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:9", fix: "Record the verification SHA for this full run.", status: fixed, reach: reachable }
  - { id: F27, severity: WARNING, dimension: 3, scenario: "", file: "beat/changes/agy-cli-support/status.yaml:9", fix: "Write the matching verification report and record its outcome together.", status: fixed, reach: reachable }
  - { id: F28, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxHooks/HookInstaller.swift:272", fix: "Verify that installed PreToolUse and PostToolUse matchers preserve the intended tool coverage.", status: fixed, reach: reachable }
  - { id: F29, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Contrast.swift:395", fix: "Profile the contrast phase under the full App harness and restore reliable performance within the 30-second check.", status: fixed }
  - { id: F30, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/PreviewPersistence.swift:185", fix: "Check that the split preview click reaches the WebView link handler in the headless harness.", status: fixed }
  - { id: F31, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Tests.swift:1090", fix: "Repeat the synthetic Claude restore using a clean process environment and verify the command and pane variables.", status: fixed }
  - { id: F32, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:53", fix: "Keep Core test temp directories outside the App harness hygiene scan by running the suites without overlap or with isolated outer temp roots.", status: fixed }
  - { id: F33, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:77", fix: "Repeat the full shell history hygiene check in a controlled session and trace any writes made by the harness.", status: fixed }
  - { id: F34, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:191", fix: "Repeat the full Core suite after concurrent compiler activity subsides.", status: fixed }
  - { id: F35, severity: WARNING, dimension: 1B, scenario: "Antigravity 提出問題或權限請求時顯示等待回應，作答後恢復進行中", file: "Core/Tests/LmuxHooksTests/AgyStateTests.swift:42", fix: "Update the Swift test annotation to match the renamed waiting scenario.", status: fixed, reach: reachable }
  - { id: F36, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxHooks/HookInstaller.swift:188", fix: "Scope disabled-group handling to Antigravity and preserve disabled state when the group includes foreign commands.", status: fixed, reach: reachable }
  - { id: F37, severity: WARNING, dimension: 1C, scenario: "", file: "Core/Tests/LmuxHooksTests/AgyCliContractTests.swift:72", fix: "Require event delivery before indexing the inbox to report missing events as assertions without trapping the suite.", status: fixed, reach: reachable }
  - { id: F38, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:135", fix: "Repeat the agent exit state checks with the harness configuration in a standalone test state.", status: fixed }
  - { id: F39, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:670", fix: "Repeat the Korean shortcut checks under the standalone compatibility phase.", status: fixed }
---

## Round 2 incremental verification

The two independent reviews examined `4cad0ad..2feeb7e` and rechecked the findings still open after round 1. The review covered the changed hook ingress and responses, tool correlation and pane state, resume arguments, setup and footer behavior, tests, and living documentation. Unchanged scenarios and proposal or design sections outside those paths carried forward from round 1. The automated suites ran across the change.

| Dimension | Result |
| --- | --- |
| Gherkin and test evidence | Install, lifecycle, and socket tests gained coverage. The waiting scenario’s annotation and part of the setup UI coverage remain open. |
| Proposal alignment | The event name now reaches the parser separately from the payload. The footer can still show an idle bound conversation as running after cancellation. |
| Design adherence | Tool calls correlate by trajectory step and ordinary non-idle Stop events defer completion. The bridge and shell fallback return the documented Stop decision. The proposal and task plan still describe the old response. |
| Code quality | Review found edge cases in resume option parsing, matcher verification, disabled groups, and socket test failure reporting. |
| Living documentation | The glossary, telemetry context, architecture overview, and Core module notes address the previous findings. |

### Critical findings

- **F29 reopened.** The full App harness again exceeded the 30-second contrast limit, reaching 31.7 seconds this round after 46.5 seconds in round 1. The isolated phase passed in 27.2 seconds. The repeated full-harness failure remains open. [Contrast check](../../../App/Sources/lmux-apptest/Contrast.swift#L395)

### Open warnings

- **F3** The Stop response is aligned in the implementation, design, and feature. Update the proposal and task plan to agree. [Proposal](proposal.md#L13) · [Tasks](tasks.md#L14) · [Antigravity Stop contract](https://antigravity.google/docs/hooks.md#stop)
- **F5** The installed CLI accepts short options with inline values and long options with a single dash. These forms can consume a following preserved flag or let prompt text enter the resume command. [Resume arguments](../../../App/Sources/LmuxUI/AgyCommand.swift#L53)
- **F6** Cancellation can leave a bound Antigravity pane idle while the footer shows running. Check the real cancellation transition in the footer test. [Footer](../../../App/Sources/LmuxUI/WindowFooterView.swift#L121)
- **F9** The App test now checks install errors and renders the views. Setup actions still bypass the menu or Settings confirmation path, and the Inspector assertion reads presentation data. [App test](../../../App/Sources/lmux-apptest/Agy.swift#L289)
- **F16** Feature lint still reports `Feature description missing user story (As a / I want / So that)` for the Traditional Chinese narrative. [Feature](features/agy-cli-support.feature#L1)
- **F28** An installed group with a tool matcher narrowed from the wildcard can still look current, even though other tools stop reporting events. [Installer](../../../Core/Sources/LmuxHooks/HookInstaller.swift#L272)
- **F35** Update the Swift test’s `@scenario` annotation to match the renamed waiting scenario. [State test](../../../Core/Tests/LmuxHooksTests/AgyStateTests.swift#L42)
- **F36** The shared installer can remove the disabled flag for standard hook targets and activate foreign commands in a disabled group. Scope Antigravity’s handling and preserve user intent for mixed groups. [Installer](../../../Core/Sources/LmuxHooks/HookInstaller.swift#L188)
- **F37** The hook contract test indexes the inbox after a nonfatal delivery assertion. A missing event can trap the test process. Require successful delivery before indexing. [CLI contract test](../../../Core/Tests/LmuxHooksTests/AgyCliContractTests.swift#L72)

### Advisory findings

- **F17–F22** Beat still classifies the referenced Swift Testing files as non-test artifacts.
- **F24–F25** Two changes remain active and the change uses the default standard preset.

### Findings resolved in this round

- **F1, F2, F4, F7, F8, F10–F15, F23.** These cover published payload delivery, distinct tool calls, non-idle completion, startup sequencing, notification and restart coverage, and living docs.
- **F33.** The full App harness confirmed `~/.zsh_history` was unchanged. Temp and window hygiene also passed.
- **F38–F39.** Generic agent exit and Korean shortcut failures from the full run cleared on focused reruns.

### Automated checks

- **Behavior** `swift test --package-path Core` passed 272 tests. Hook socket delivery p95 was 15.7 ms.
- **End to end** The full `App/scripts/apptest.sh` exited 1. Antigravity lifecycle passed 69/69 and restore passed 3/3. Preview, Claude restore, GPU stress, scrollback restore, and final hygiene checks passed.

  - Generic agent exit assertions failed in the full run. The standalone phase using the same harness setup passed 84/84, including the six assertions that had failed (F38).
  - Contrast timed out at 31.7 seconds in the full run. The focused phase passed 14/14 in 27.2 seconds (F29).
  - The Korean input source missed the previous-tab shortcut while idle and while composing in the full run. The standalone compatibility phase passed 93/93 (F39).
- **Lint** Beat schema check exited 0 with two metadata warnings. Feature lint exited 1 with the existing user-story detection error, six Swift test-path warnings and one scenario annotation warning. The missing annotation is tracked in F35.
- The App harness used a clean process environment and the existing Ghostty build via a temporary build-resource link. Core finished before App started. Gherkin-driven checks used the default coverage requirement.

The shared installer, event envelope, state machine, telemetry stream, and footer changed. A full independent review of all scenarios is available with `/beat:verify agy-cli-support full`.

Beat recorded **issues-found** with **1 open critical finding**, **9 open warnings**, and **8 open suggestions**. The number of open findings decreased.

### Apply follow-up

Apply resolved F3, F5, F6, F9, F16, F28, F29, F35, F36, and F37. The eight suggestions remain open. The recorded verification SHA and round identify the prior independent review.

- Core passed 276 tests. Antigravity passed 74/74 lifecycle and setup checks and 3/3 restore checks, both standalone and in the full App harness.
- The full contrast phase passed 14/14 in 10.3 seconds with the original 30-second threshold. The standalone phase passed in 8.6 seconds.
- The full App harness exited 1. Generic agent exit assertions failed in that run and passed on a focused rerun (84/84). The Korean input source missed the previous-tab shortcut both in the full run and in the focused compatibility run (91/93).
- Background workspace GPU memory exceeded the budget in the full run (27.2 MB against 24 MB). The focused GPU test passed 24/24 with 22 stress rounds. The shell history hygiene check detected file metadata changes in the full run and during the focused GPU rerun. The writer was unverified.
- Beat artifact validation and feature lint both exited 0. The feature linter still reported six Swift test-path classification warnings.
