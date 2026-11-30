#!/bin/bash
# Run the lmux IME checklist in-process and headless: no window is shown, no
# focus is taken, nothing appears in the Dock (prohibited activation policy,
# borderless off-screen windows). Exit code 0 = all checks passed.
#
#   App/scripts/imetest.sh                       simulated Korean 2-Set, Pinyin and Japanese IMEs (default)
#   App/scripts/imetest.sh --visible             + checks against the REAL Korean IME
#                                                (shows a window, takes focus and
#                                                temporarily switches the input source)
#   App/scripts/imetest.sh --visible --probe     print the real IME's call traces, then run every shortcut
#                                                (Shortcuts.swift) against it: about 3 minutes
set -euo pipefail
APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-$(xcode-select -p)}"
source "$APP_DIR/scripts/swift-sdk.sh"
cd "$APP_DIR"
swift build --product lmux-imetest >/dev/null
BIN="$(swift build --show-bin-path)/lmux-imetest"
# Everything the harness writes to the temp dir (sink scripts, pasted images) goes in one run dir.
export TMPDIR="$(mktemp -d /tmp/lmux-imetest-run.XXXXXX)"
trap 'rm -rf "$TMPDIR"' EXIT
# Isolate shell startup and history even when a fixture runs a shell.
source "$APP_DIR/scripts/isolated-shell.sh"
HIST0="$(history_stamp)"
lmux_isolated_shell "$TMPDIR/shell"
# Apply the write restriction inside each pane, after Ghostty starts its login process.
export LMUX_IMETEST_HISTORY="$HOME/.zsh_history"
LMUX_IMETEST_HISTORY_REAL="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$LMUX_IMETEST_HISTORY")"
export LMUX_IMETEST_HISTORY_REAL
export LMUX_IMETEST_PANE_WRAPPER="$TMPDIR/ime-pane"
cat > "$LMUX_IMETEST_PANE_WRAPPER" <<'SH'
#!/bin/sh
exec /usr/bin/sandbox-exec \
  -D HISTORY="$LMUX_IMETEST_HISTORY" -D HISTORY_REAL="$LMUX_IMETEST_HISTORY_REAL" \
  -p '(version 1)
      (allow default)
      (deny file-write* (literal (param "HISTORY")) (literal (param "HISTORY_REAL")))' "$@"
SH
chmod +x "$LMUX_IMETEST_PANE_WRAPPER"
# Fonts are normally registered from lmux.app/Contents/Resources/Fonts.
export LMUX_FONTS_DIR="$APP_DIR/Resources/Fonts"
export LMUX_HEADLESS=1
# Use lmux defaults and the checklist's simulated overrides. The empty XDG directory
# also prevents a user theme named Nord from shadowing the bundled theme.
export LMUX_IGNORE_GHOSTTY_CONFIG=1 LMUX_CONFIG_FILE="$TMPDIR/lmux-config"
export XDG_CONFIG_HOME="$TMPDIR/xdg"
mkdir -p "$XDG_CONFIG_HOME"
# Theme files as bundled in lmux.app (Contents/Resources/ghostty/themes).
RES="$APP_DIR/build/test-resources/ghostty"
mkdir -p "$RES/themes" && cp "$APP_DIR/Resources/themes/"* "$RES/themes/"
export GHOSTTY_RESOURCES_DIR="$RES"
set +e
ERRLOG="$TMPDIR/stderr.log"
touch "$ERRLOG.start"
"$BIN" "$@" 2>"$ERRLOG" | grep -v '^\(info\|debug\|warning\)('
st=${PIPESTATUS[0]}
set -e
# 0 = passed, 1 = a check failed; anything else is the harness dying mid-run: show what it said last.
if [ "$st" -gt 1 ]; then
  echo "FAIL  [harness] lmux-imetest exited $st before reporting (a crash?); its last stderr lines:"
  grep -v '^\(info\|debug\)(' "$ERRLOG" | tail -25 | sed 's/^/      /'
  # …and the crash report macOS wrote for it, if any: why it stopped and the crashed thread's top frames.
  IPS="$(ls -t "$HOME/Library/Logs/DiagnosticReports"/lmux-imetest*.ips 2>/dev/null | head -1 || true)"
  if [ -n "$IPS" ] && [ "$IPS" -nt "$ERRLOG.start" ]; then
    echo "      crash report: $IPS"
    python3 - "$IPS" <<'PY' | sed 's/^/      /'
import json, sys
raw = open(sys.argv[1]).read()
body = json.loads(raw[raw.index('\n') + 1:])
print("exception:", body.get("exception"), "termination:", body.get("termination", {}).get("indicator"))
print("asi:", body.get("asi"))
images = body.get("usedImages", [])
for t in body.get("threads", []):
    if t.get("triggered"):
        for f in t.get("frames", [])[:15]:
            img = images[f["imageIndex"]].get("name", "?") if f.get("imageIndex") is not None and f["imageIndex"] < len(images) else "?"
            print(f"{img}  {f.get('symbol', '?')}  +{f.get('symbolLocation', '')}")
PY
  fi
fi
if ls -d "$TMPDIR"/lmux-imetest-* >/dev/null 2>&1; then
  echo "FAIL  [hygiene] the harness left its temp dir behind: $(ls -d "$TMPDIR"/lmux-imetest-*)"; st=1
else
  echo "PASS  [hygiene] the harness removed its temp dir"
fi
HIST1="$(history_stamp)"
if [ "$HIST1" != "$HIST0" ]; then
  echo "FAIL  [hygiene] ~/.zsh_history changed during the run ($HIST0 -> $HIST1)"
  st=1
else
  echo "PASS  [hygiene] ~/.zsh_history untouched ($HIST1)"
fi
exit $st
