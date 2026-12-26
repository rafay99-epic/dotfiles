#!/usr/bin/env bash
# =============================================================================
# install.d/01-modules.sh — The list of modules, and which ones run
# =============================================================================
# A normal run does all of them, in this order. `--only=a,b` limits it, for
# re-running a part that failed.

MODULES=(homebrew apps secrets symlinks shells agents mobile macos)
ONLY=""   # comma-separated names; empty = all

# should_run <name> → true when the module is part of this run
should_run() { [[ -z "$ONLY" || ",$ONLY," == *",$1,"* ]]; }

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
