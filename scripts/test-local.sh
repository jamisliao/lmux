#!/bin/bash
# The CI suite on this Mac, headless: nothing shows on screen and no input source changes.
#   scripts/test-local.sh             Core, hook latency, bundle, apptest, imetest, idle, perf, docs
#   scripts/test-local.sh --quick     Core, hook latency, bundle, apptest --quick, imetest, docs
#   scripts/test-local.sh --core-only Core and hook latency
# Left out: the real-IME and real-window jobs, which need a visible window. Run those by hand
# (App/scripts/imetest.sh --visible) when nobody is using the Mac.
set -uo pipefail
cd "$(dirname "$0")/.."

quick=0
[ "${1:-}" = "--quick" ] && quick=1
core_only=0
[ "${1:-}" = "--core-only" ] && core_only=1

# swift build needs a full Xcode (the Command Line Tools lack the SwiftUI macro plugin).
if [ -z "${DEVELOPER_DIR:-}" ] && xcode-select -p 2>/dev/null | grep -q CommandLineTools; then
  xcode="$(mdfind 'kMDItemCFBundleIdentifier == "com.apple.dt.Xcode"' 2>/dev/null | head -1)"
  [ -n "$xcode" ] && export DEVELOPER_DIR="$xcode/Contents/Developer"
fi

logs="${LOGS:-$(mktemp -d -t lmux-test-local)}"
mkdir -p "$logs"
echo "Logs: $logs${DEVELOPER_DIR:+ (DEVELOPER_DIR=$DEVELOPER_DIR)}"

source_fingerprint() {
  local revision changes
  revision="$(git rev-parse HEAD)" || return
  changes="$(git diff --no-ext-diff --binary HEAD | git hash-object --stdin)" || return
  printf '%s %s\n' "$revision" "$changes"
}

initial_source=""
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  initial_source="$(source_fingerprint)" || exit 2
  printf 'Source revision and tracked diff: %s\n' "$initial_source" | tee "$logs/source.log"
fi

check_source() {
  local stage="$1" current_source
  [ -n "$initial_source" ] || return 0
  if ! current_source="$(source_fingerprint)" || [ "$current_source" != "$initial_source" ]; then
    echo "INVALID: checkout changed $stage. Results do not describe a single source revision." | tee -a "$logs/source.log" >&2
    exit 2
  fi
}

failed=()
step() {
  local name="$1"; shift
  check_source "before $name"
  printf '%-28s' "$name"
  local start=$SECONDS status=0
  "$@" > "$logs/$name.log" 2>&1 || status=$?
  check_source "during $name"
  if [ "$status" = 0 ]; then
    echo "PASS  $((SECONDS - start))s"
  else
    echo "FAIL  $((SECONDS - start))s  ($logs/$name.log)"
    failed+=("$name")
    return 1
  fi
}

hook_latency_test='SocketEndToEndTests/latency'
hook_latency() {
  local output
  if ! output=$(swift test --package-path Core --skip-build --filter "$hook_latency_test" 2>&1); then
    printf '%s\n' "$output"
    return 1
  fi
  printf '%s\n' "$output"
  # SwiftPM can exit successfully when no tests match the filter.
  if [[ "$output" != *'[lmux latency] spawn->event received'* ]]; then
    echo "Hook latency test produced no measurements"
    return 1
  fi
}

# Build and finish the functional suite before measuring process startup on its own.
if step core swift test --package-path Core --skip "$hook_latency_test"; then
  step hook-latency hook_latency
fi

# apptest.sh, imetest.sh, measure_idle.sh and perf_budget.py go headless on their own, each with a
# private LMUX_STATE_DIR. Don't export LMUX_HEADLESS here: lmux refuses it without a state dir.
if [ "$core_only" = 0 ]; then
  if step bundle App/scripts/bundle.sh; then
    if [ $quick = 1 ]; then step apptest App/scripts/apptest.sh --quick
    else step apptest App/scripts/apptest.sh; fi
    step imetest App/scripts/imetest.sh
    if [ $quick = 0 ]; then
      step idle-1  App/scripts/measure_idle.sh 20 1
      step idle-10 App/scripts/measure_idle.sh 20 10 2
      step perf    python3 App/scripts/perf_budget.py
    fi
  fi
  [ -f scripts/build-docs.py ] && step docs python3 scripts/build-docs.py --check
fi

if [ ${#failed[@]} -gt 0 ]; then
  echo "FAILED: ${failed[*]}"
  exit 1
fi
echo "All passed."
