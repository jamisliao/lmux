# Pull request descriptions

Write for the reviewer. Start from the issue, proposal, or acceptance criteria. Use the diff to verify claims and to calculate the size of the change.

1. **Summary**. Explain the problem, why it matters, and what the user can do after the change. Name a major design choice and its trade-off when it affects review.
2. **Size and door**. State the scope at the level the reviewer needs. Classify the change as a two-way or one-way door and explain the rollback implications. Flag persistent data, permission changes, or external side effects when they affect reversibility.
3. **Shape of the change**. Use the smallest view that explains the behavior, such as a Mermaid flow, sequence, or state diagram. A few sentences are enough for a small change.
4. **Evidence**. Show a before-and-after result. Prefer screenshots or a short recording for UI changes and focused regression tests or benchmarks for behavior and performance. Preserve the repository's `Tests` checklist and record only checks that ran, with their results and any relevant limits.
5. **Left out on purpose**. Name the likely reviewer questions that are outside the scope, intentionally deferred, or still open.

Keep the description self-contained. Link to the relevant proposal, ADR, or test evidence when it helps the reader verify a claim. Leave file-by-file detail in the diff.

Based on the Obsidian note “拒絕 Agent 流水帳 PR：Matt Pocock 與 Dex 的 PR Skills 設計與複用架構”.
