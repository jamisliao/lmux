---
change: agy-cli-support
date: 2026-11-26
sha: 5f031bf
mode: incremental
round: 4
base: 5f031bf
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
  - { id: F20, severity: SUGGESTION, dimension: 1B, scenario: "Antigravity 提出問題或權限請求時顯示等待回應，作答後恢復進行中", file: "beat/changes/agy-cli-support/features/agy-cli-support.feature:47", fix: "Teach Beat lint to recognize Swift Testing tests under Core/Tests.", status: open, reach: reachable }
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
  - { id: F32, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:53", fix: "Run the App hygiene scan with an isolated outer temp root and ensure the Core Codex trust fixture removes its scratch directory.", status: fixed }
  - { id: F33, severity: CRITICAL, dimension: 4, scenario: "", file: "App/scripts/apptest.sh:77", fix: "Trace changes to the shared shell history file during a controlled App harness run and keep test subprocesses on isolated history paths.", status: fixed }
  - { id: F34, severity: CRITICAL, dimension: 4, scenario: "", file: "Core/Tests/LmuxHooksTests/SocketEndToEndTests.swift:191", fix: "Repeat the full Core suite after concurrent compiler activity subsides.", status: fixed }
  - { id: F35, severity: WARNING, dimension: 1B, scenario: "Antigravity 提出問題或權限請求時顯示等待回應，作答後恢復進行中", file: "Core/Tests/LmuxHooksTests/AgyStateTests.swift:42", fix: "Update the Swift test annotation to match the renamed waiting scenario.", status: fixed, reach: reachable }
  - { id: F36, severity: WARNING, dimension: 4, scenario: "", file: "Core/Sources/LmuxHooks/HookInstaller.swift:188", fix: "Scope disabled-group handling to Antigravity and preserve disabled state when the group includes foreign commands.", status: fixed, reach: reachable }
  - { id: F37, severity: WARNING, dimension: 1C, scenario: "", file: "Core/Tests/LmuxHooksTests/AgyCliContractTests.swift:72", fix: "Require event delivery before indexing the inbox to report missing events as assertions without trapping the suite.", status: fixed, reach: reachable }
  - { id: F38, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Agents.swift:194", fix: "Diagnose the generic agent reporter exit and child-job attribution assertions that fail in the full App harness.", status: open }
  - { id: F39, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Compat.swift:670", fix: "Correct Korean shifted bracket routing so Previous Tab and Next Tab reach the tab actions in the compatibility suite.", status: open }
  - { id: F40, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/Regressions.swift:84", fix: "Investigate why restoring an untrusted Codex pane omits its hook-trust hint and rerun the regression phase.", status: open }
  - { id: F41, severity: CRITICAL, dimension: 4, scenario: "", file: "App/Sources/lmux-apptest/GpuIdle.swift:318", fix: "Diagnose the rise in the GPU idle memory floor across release and rebuild cycles and rerun the full stress phase.", status: open }
---

## Round 4 incremental verification

Both independent reviewers examined the four uncommitted implementation and test files against HEAD `5f031bf`, the recorded round 3 base. The branch had no new commits. Unchanged scenarios and previous implementation checks carried forward. Core and the headless App harness ran in full.

| Dimension | Result |
| --- | --- |
| Gherkin and coverage | Scenario coverage carried forward. Beat still reports six Swift test-path classification advisories. |
| Proposal alignment | The independent review found no new alignment issues in the changed files. |
| Design adherence | The review covered common keyboard dispatch, pane-shell initialization and Core fixture cleanup. It reported no new design deviations. |
| Code quality | The independent review found no new static findings. Four App test phases failed. |
| Living docs | The incremental review found no new documentation drift in the reviewed scope. |

### Open critical findings

- **F38 reopened.** The OSC 7501 agent phase passed 81/84. Two assertions found that a killed reporter kept its running state and header. A third found that a child report in the reporter's job did not count.
- **F39 remains open.** The compatibility phase passed 90/93. Korean previous-tab focus failed while idle and composing. The menu audit additionally mapped both shifted bracket shortcuts to pane actions.
- **F40 opened.** The regression phase passed 29/30. The restored Codex pane was identified as untrusted, but the expected hook-trust hint was absent.
- **F41 opened.** The GPU idle memory floor rose from 164.3 MB to 174.3 MB across release and rebuild cycles, exceeding the 6 MB allowance.

### Closed critical findings and advisories

- **F32 fixed.** The Core trust fixture now removes its scratch directory, and the full App harness passed its temporary-directory scan with an isolated outer temp root.
- **F33 fixed.** The pane shell now isolates history during zsh startup, and the full App harness observed unchanged history size and modification time. The earlier writer remains unidentified.
- **F17–F22, F24 and F25** remain open. These eight advisories cover Swift test-path classification, change selection and the default preset.

### Automated checks

- **Behavior.** `swift test --package-path Core` exited 0 with 288 tests passed. Hook socket delivery p95 was 35.86 ms.
- **End to end.** `App/scripts/apptest.sh` exited 1. Antigravity lifecycle and setup passed 74/74, restore passed 3/3, and all three hygiene checks passed. The four failed phases are recorded above. App ran after Core with a clean inherited environment and an isolated outer temp root. A temporary link to the existing local Ghostty runtime resources supplied terminfo and shell integration to the late phases.
- **Lint.** Beat schema and feature lint exited 0. They reported two metadata advisories and six Swift test-path advisories.

The pending changes touch shared window key dispatch in `Controller.swift` and pane-shell initialization in `isolated-shell.sh`. A full spec re-review is available via `/beat:verify agy-cli-support full`.

Beat recorded **issues-found**, with **4 open critical findings**, **0 open warnings**, and **8 open suggestions**. The open total rose from 11 to 12. F38 reopened and F40–F41 appeared while F32–F33 closed. Review the current uncommitted fix diff against `5f031bf` before another verification round. This round still produced critical failures across multiple test areas, which supports splitting follow-up work after this change.
