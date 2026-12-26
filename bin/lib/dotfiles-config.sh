#!/usr/bin/env bash
# dotfiles-config.sh — sourced by every script that reads user config.
#
# Loads ~/.config/dotfiles/local.env if it exists. Applies sensible
# defaults for anything not set. Never fails or exits — callers can
# always rely on the documented variables being defined after sourcing
# this file (empty string if the user opted out of a feature).
#
# Usage from any script:
#
#   # near the top, after `set -uo pipefail`:
#   # shellcheck source=lib/dotfiles-config.sh
#   . "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/dotfiles-config.sh"
#
#   # …then refer to the variables this exposes (CODE_DIR, COMPUTER_NAME, etc.)
#
# The config file is written by install.d/05-configure.sh on first run
# (or whenever the user passes ./install.sh --reconfigure).

# Where the user config lives. Override DOTFILES_CONFIG in the calling
# environment if you keep it elsewhere; useful for testing.
DOTFILES_CONFIG="${DOTFILES_CONFIG:-$HOME/.config/dotfiles/local.env}"

# Source the file if present. We don't error when it's missing —
# scripts should still be runnable on a fresh machine before the
# wizard has run, falling back to the defaults below.
if [[ -r "$DOTFILES_CONFIG" ]]; then
  # shellcheck disable=SC1090
  . "$DOTFILES_CONFIG"
fi

# ── Defaults ──────────────────────────────────────────────────────────────────
# The `:=` parameter expansion sets the variable only if it's unset or
# empty. So values from local.env take precedence; defaults fill the rest.

# Code projects
: "${CODE_DIR:=$HOME/Code}"

# Git identity — empty by default. Callers that need this should check
# and prompt the user (or the install wizard will fill it in).
: "${GIT_USER_NAME:=}"
: "${GIT_USER_EMAIL:=}"

# Name shown on the network, in AirDrop and in the terminal.
: "${COMPUTER_NAME:=Prometheus Macbook}"

# Helper: the canonical local.env path, exposed so the install wizard
# and any reporter can show it without duplicating the constant.
dotfiles_config_path() {
  printf '%s' "$DOTFILES_CONFIG"
}
