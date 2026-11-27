# Maintenance routine config

## Verification

Run from the repository root on macOS with full Xcode selected. The repository
has no standalone lint command. On a fresh checkout, prepare the pinned Ghostty
dependency before running either verification command below.

```bash
if [ ! -f App/Frameworks/GhosttyKit.xcframework/Info.plist ] ||
   [ ! -d vendor/ghostty/zig-out/share/terminfo ] ||
   [ ! -d vendor/ghostty/zig-out/share/ghostty/shell-integration ]; then
  scripts/bootstrap.sh || exit 1
fi
```

For `dead-code-removal` limited to `Core/Sources/LmuxTranscript` or
`Core/Sources/LmuxSessions`, run the full Core tests and build the release app
both at HEAD and after the proposed change. The app build checks that its
SwiftPM targets can still compile and link against Core.

```bash
(cd Core && swift test) && App/scripts/bundle.sh release
```

For any other routine or scope, run the complete local suite before and after
the change. Also require this suite before merging a Core maintenance PR. It
covers Core, headless App and IME, idle behavior, and performance budgets.
Real-window and real-IME checks still run in GitHub Actions.

```bash
scripts/test-local.sh
```

## Forbidden paths

| Path | Why |
| --- | --- |
| `.github/**`, `release/**`, `scripts/**`, `App/scripts/**` | Preserve CI, release, build, and test entry points, including performance budgets. |
| `beat/**`, `docs/**`, `GLOSSARY.md`, `CONTRIBUTING.md`, `SECURITY.md`, `README*.md`, `App/README.md`, `App/IME_CHECKLIST.md`, `Core/Sources/LmuxTranscript/FORMAT.md`, `.claude/routines.md` | Preserve requirements, architecture decisions, verification records, and routine settings. |
| `App/Package.swift`, `Core/Package.swift`, `GHOSTTY_COMMIT`, `App/Frameworks/**`, `vendor/**`, `.tools/**` | Preserve SwiftPM target boundaries and the pinned native dependency. |
| `App/.build/**`, `Core/.build/**`, `App/build/**` | Generated build products. |
| `App/Resources/**`, `assets/**`, `Core/Tests/**/Fixtures/**` | Runtime resources, artwork, and representative external payloads. |
| `App/Sources/lmux/**`, `App/Sources/lmux-cli/**`, `Core/Sources/lmux-hook/**`, `Core/Sources/lmux-transcript/**` | Native app, CLI, and hook entry points used outside the Swift call graph. |
| `App/Sources/LmuxTerminal/**` | Native Ghostty callbacks, input methods, and rendering have runtime entry points and visible behavior beyond headless coverage. |

## Spec sources

| What | Where |
| --- | --- |
| Swift package and target boundaries | `App/Package.swift`, `Core/Package.swift`, `beat/ARCHITECTURE.md` |
| Design decisions and feature behavior | `docs/adr/`, `beat/features/` |
| Domain terms and transcript formats | `GLOSSARY.md`, `Core/Sources/LmuxTranscript/FORMAT.md` |
| Security model, performance budgets, and test expectations | `CONTRIBUTING.md`, `SECURITY.md`, `App/IME_CHECKLIST.md` |

## Commit conventions

Follow the existing `type(scope): summary` style where it fits. Use the affected
module or feature as the scope and keep each commit focused. Follow the
archetype's title format for its PR.

## Dynamic-reference traps

Skip the following when assessing reachability:

- SwiftPM products and public API in Core. Inspect both package manifests, App
  call sites, and all test targets. An absent local caller does not establish
  that a public API is unused.
- Claude Code and Codex hooks, CLI and socket command names, environment
  variables, and keys in agent JSONL. These can originate outside the repo.
  Check hook installers, CLI dispatch, fixtures, scripts, and documentation.
- AppKit responder methods and delegates, `@objc` and selector-based actions,
  notification observers, and Ghostty C callbacks. Look for registration,
  overrides, protocol requirements, and callback fields.
- Persisted layout and session values, Codable keys, legacy decoders, SQLite
  schema fields, and compatibility aliases. Existing user state and older
  agent versions can still exercise them.
- Bundled resources, launch helpers, and test harness entry points. Check
  SwiftPM resource declarations, bundle and test scripts, and CI for names
  supplied at runtime.
- Fallbacks with comments documenting ordering, race conditions, known
  regressions, or planned migrations.

## Per-routine

### dead-code-removal

Start with one directory per run from `Core/Sources/LmuxTranscript` and
`Core/Sources/LmuxSessions`. Prefer the directory least recently changed in
Git history. Consider only non-public helpers or provably unreachable internal
branches that pass the checks above. Search the full repo for callers, including
tests, scripts, configuration, and docs. Skip untracked files as edit targets.
