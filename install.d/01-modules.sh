#!/usr/bin/env bash
# =============================================================================
# install.d/01-modules.sh — The list of modules, which ones run, restart points
# =============================================================================
# A normal run does all of them, in this order. `--only=a,b` limits it, for
# re-running a part that failed.
#
# Restart points: a module that finishes without errors is written to
# PROGRESS_FILE, and the next run skips it. The first line identifies the
# dotfiles and the answers it ran with; when either changes, all modules run
# again. The file is deleted once everything has succeeded.

MODULES=(homebrew apps secrets symlinks shells agents mobile macos)
ONLY=""   # comma-separated names; empty = all
PROGRESS_FILE="$HOME/.local/state/dotfiles/progress"
RESUME=false

# selected <name>   → true when the module is part of this run
# is_done <name>    → true when an earlier, unfinished run completed it
# should_run <name> → selected and not done yet
selected() { [[ -z "$ONLY" || ",$ONLY," == *",$1,"* ]]; }
is_done() { [[ "$RESUME" == true ]] && grep -qx "$1" "$PROGRESS_FILE"; }
should_run() { selected "$1" && ! is_done "$1"; }

# start_progress → call once the answers are known. `--only` ignores restart
# points, because it is for running a part again.
start_progress() {
  local id finished
  [[ -z "$ONLY" && "$DRY_RUN" == false ]] || return 0
  id="$({
    git -C "$DOTFILES" rev-parse HEAD
    git -C "$DOTFILES" diff HEAD
    cat "$HOME/.config/dotfiles/local.env"
  } 2>/dev/null | shasum | cut -d' ' -f1)"
  RESUME=true
  if [[ "$RECONFIGURE" == true || "$(head -1 "$PROGRESS_FILE" 2>/dev/null)" != "$id" ]]; then
    mkdir -p "$(dirname "$PROGRESS_FILE")"
    echo "$id" >"$PROGRESS_FILE"
    return 0
  fi
  finished="$(tail -n +2 "$PROGRESS_FILE" | tr '\n' ' ')"
  [[ -z "$finished" ]] || info "Continuing where the last run stopped. Already done: $finished"
}

mark_done() { [[ "$RESUME" == false ]] || is_done "$1" || echo "$1" >>"$PROGRESS_FILE"; }

# run_module <name> → runs module_<name>, and marks it done if it added no errors
run_module() {
  local errors_before="${#ERRORS[@]}"
  # The Dock pins apps that earlier modules install, so macos has to run again
  # when any of them failed.
  [[ "$1" != macos ]] || errors_before=0
  "module_$1"
  ((${#ERRORS[@]} > errors_before)) || mark_done "$1"
}

# set_only <a,b,c> → checks the names and saves them; exits on an unknown one
set_only() {
  local name names
  IFS=',' read -ra names <<<"${1// /}"
  for name in ${names[@]+"${names[@]}"}; do
    if [[ " ${MODULES[*]} " != *[$' \n']"$name"[$' \n']* ]]; then
      error "Unknown module: $name (choose from: $(IFS=' '; echo "${MODULES[*]}"))"
      exit 1
    fi
  done
  ONLY="${1// /}"
}
