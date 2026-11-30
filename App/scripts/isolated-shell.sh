# Sourced by the harness scripts (apptest, imetest, e2e, measure_idle, readme, bench):
# panes never start the user's login shell with their rc files and real history. A run
# used to append its test commands (and every `exit`) to ~/.zsh_history.
#
#   lmux_isolated_shell DIR [HOME]
#     writes DIR/pane-shell (zsh, ZDOTDIR=DIR/zdot whose .zshrc only sets HISTFILE inside DIR,
#     a plain prompt and Ghostty's shell integration) and exports LMUX_PANE_COMMAND to it,
#     plus SHELL_SESSIONS_DISABLE=1 (no ~/.zsh_sessions) and HISTFILE for other shell subprocesses.
#     An optional fixture HOME is restored inside the pane after login(1).
#   lmux_history_write_guard WRAPPER [HISTORY [CANARY]]
#     creates a wrapper that blocks writes to HISTORY and exports LMUX_TEST_HISTORY_GUARD.
#   history_stamp
#     size and mtime of the user's ~/.zsh_history (compare before / after a run).

lmux_isolated_shell() {
  local d="$1"
  local fixture_home="${2:-}"
  # Ghostty starts commands through a noninteractive Bash before running the fixture.
  unset BASH_ENV ENV
  mkdir -p "$d/zdot"
  : > "$d/zsh_history"
  cat > "$d/zdot/.zshenv" <<ENV
export HISTFILE='$d/zsh_history'
export SAVEHIST=0
export SHELL_SESSIONS_DISABLE=1
ENV
  cat > "$d/zdot/.zshrc" <<RC
HISTFILE='$d/zsh_history'
HISTSIZE=2000
SAVEHIST=1000
PROMPT='%~ %# '
if [ -n "\$GHOSTTY_RESOURCES_DIR" ] && [ -r "\$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration" ]; then
  source "\$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
fi
RC
  # Ghostty starts the pane through login(1), which keeps the environment but not every
  # variable a shell reads early: the isolation is set again right here.
  # macOS's global zshrc rewrites HISTFILE. Use only the generated startup files.
  {
    echo '#!/bin/sh'
    if [ -n "$fixture_home" ]; then
      printf 'export HOME=%q CFFIXED_USER_HOME=%q\n' "$fixture_home" "$fixture_home"
    fi
    cat <<SH
export ZDOTDIR='$d/zdot' HISTFILE='$d/zsh_history' SHELL_SESSIONS_DISABLE=1
exec /bin/zsh -d "\$@"
SH
  } > "$d/pane-shell"
  chmod +x "$d/pane-shell"
  export LMUX_PANE_COMMAND="$d/pane-shell" ZDOTDIR="$d/zdot" SHELL_SESSIONS_DISABLE=1 HISTFILE="$d/zsh_history"
}

# Ghostty starts login(1) before the pane command. Run the guard inside that command.
lmux_history_write_guard() {
  local wrapper="$1" history="${2:-$HOME/.zsh_history}" resolved canary
  resolved="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$history")" || return
  canary="$(python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "${3:-$resolved}")" || return
  cat > "$wrapper" <<'SH'
#!/bin/sh
exec /usr/bin/sandbox-exec \
  -D HISTORY="$LMUX_TEST_HISTORY" -D HISTORY_REAL="$LMUX_TEST_HISTORY_REAL" \
  -D CANARY="$LMUX_TEST_HISTORY_CANARY" \
  -p '(version 1)
      (allow default)
      (deny file-write* (literal (param "HISTORY")) (literal (param "HISTORY_REAL")) (literal (param "CANARY")))' "$@"
SH
  chmod +x "$wrapper"
  export LMUX_TEST_HISTORY="$history" LMUX_TEST_HISTORY_REAL="$resolved" LMUX_TEST_HISTORY_CANARY="$canary"
  export LMUX_TEST_HISTORY_GUARD="$wrapper"
}

history_stamp() { stat -Lf '%z %m' "$HOME/.zsh_history" 2>/dev/null || echo none; }

# The real history is shared with unrelated processes. Its stamp has no writer identity.
report_home_history() {
  local before="$1" after
  after="$(history_stamp)"
  if [ "$before" != "$after" ]; then
    echo "WARN  [hygiene] ~/.zsh_history changed; writer unknown ($before -> $after)"
  else
    echo "PASS  [hygiene] ~/.zsh_history untouched ($after)"
  fi
}
