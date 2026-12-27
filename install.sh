#!/usr/bin/env bash
# =============================================================================
# Prometheus Dotfiles — install.sh (orchestrator)
# =============================================================================
#
#  Clone the repo, run this script. It sets up the whole Mac in one go.
#
#  Usage:
#    ./install.sh                  — set up everything
#    ./install.sh --dry-run        — show what it would do, change nothing
#    ./install.sh --reconfigure    — ask the setup questions again first
#    ./install.sh --only=a,b       — run only these parts, to repair one
#    ./install.sh --man            — open the full man page
#    ./install.sh --help           — show this message
#
#  Remote one-liner (clones the repo, then runs this script):
#    curl -fsSL https://dotfiles.rafay99.com/install.sh | bash
#
#  Safe to re-run: it continues with the parts that are not done.
#
#  Each install.d/<NN-name>.sh defines one function, module_<name>().
#
# =============================================================================

set -Euo pipefail
IFS=$'\n\t'

# ── Global state ──────────────────────────────────────────────────────────────
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=false
# shellcheck disable=SC2034
# (SC2034: RECONFIGURE *is* read — by install.d/05-configure.sh, which is
# sourced dynamically below. The static checker can't see across that boundary.)
RECONFIGURE=false         # --reconfigure → re-prompt wizard, overwrite local.env
ERRORS=()
SKIPPED=()
LINKED=()
INSTALLED=()

# ── Shared library + module list ──────────────────────────────────────────
# shellcheck source=install.d/00-lib.sh
source "$DOTFILES/install.d/00-lib.sh"
# shellcheck source=install.d/01-modules.sh
source "$DOTFILES/install.d/01-modules.sh"

# ── Environment ──────────────────────────────────────────────────────────────
# Tools installed during this run land here, and a fresh Mac has none of these
# on PATH until the dotfiles are linked and a new terminal is opened.
export PATH="$PATH:/opt/homebrew/bin:/opt/homebrew/sbin:$HOME/.local/bin:$HOME/.bun/bin"

# With `curl … | bash`, stdin is the rest of that script. Read from the terminal
# instead, or the script's own lines become the answers to our questions. By its
# real name (/dev/ttys001): Claude Code crashes when its stdin is /dev/tty.
if [[ ! -t 0 ]] && has_tty; then exec <"/dev/$(ps -o tty= -p $$ | tr -d ' ')"; fi

# ── Argument parsing ──────────────────────────────────────────────────────────
print_help() {
  sed -n '6,20p' "$0" | sed 's/^# \{0,1\}//'
  echo "  Parts: $(IFS=' '; echo "${MODULES[*]}")"
}

for arg in "$@"; do
  case "$arg" in
    --dry-run)        DRY_RUN=true ;;
    --reconfigure)    RECONFIGURE=true ;;
    --only=*)         set_only "${arg#--only=}" ;;
    --man)
      if [[ ! -r "$DOTFILES/man/install.1" ]]; then
        error "Man page not found at $DOTFILES/man/install.1"
        exit 1
      fi
      # macOS's BSD `man` accepts an absolute path directly — no `-l` flag
      # needed (and not supported). On Linux, `man` also accepts a path
      # argument as of recent versions, so this form is portable. Fall back
      # to `mandoc` (always on macOS) if `man` rejects the file for any reason.
      if ! exec man "$DOTFILES/man/install.1" 2>/dev/null; then
        exec mandoc "$DOTFILES/man/install.1" | ${PAGER:-less -R}
      fi
      ;;
    --help|-h)        print_help; exit 0 ;;
    *) error "Unknown argument: $arg"; echo "Try: ./install.sh --help" >&2; exit 1 ;;
  esac
done

# Keep the Mac awake until this script ends, or it sleeps while nobody is there.
[[ "$DRY_RUN" == true ]] || caffeinate -is -w $$ &>/dev/null </dev/null &

# ── Prereqs (always run, never optional) ──────────────────────────────────────
# shellcheck source=install.d/10-prereqs.sh
source "$DOTFILES/install.d/10-prereqs.sh"
module_prereqs

# ── Configure (always run, does nothing once the config exists)
# Asks the setup questions and saves them to ~/.config/dotfiles/local.env.
# shellcheck source=install.d/05-configure.sh
source "$DOTFILES/install.d/05-configure.sh"
module_configure
start_progress

# =============================================================================
# Run modules in order
# =============================================================================
#   - sign-ins come first, so the long middle part needs nobody at the keyboard
#   - packages come before everything that uses them (jq, gh, npm, envpilot)
#   - mobile waits on the App Store, so the dotfiles are linked before it
#   - the MCP sign-ins open a browser, so they come last

if should_run homebrew; then
  # shellcheck source=install.d/20-homebrew.sh
  source "$DOTFILES/install.d/20-homebrew.sh"
fi
if should_run secrets; then
  # shellcheck source=install.d/55-secrets.sh
  source "$DOTFILES/install.d/55-secrets.sh"
fi

# shellcheck source=install.d/15-signin.sh
source "$DOTFILES/install.d/15-signin.sh"
module_signin

# From here on nobody is watching, so say so when the script stops halfway.
FINISHED=false
on_exit() {
  local code=$?
  [[ -z "${APP_DOWNLOADS:-}" ]] || stop_app_downloads
  [[ "$FINISHED" == true || "$code" == 130 ]] ||
    notify_user "The installer stopped before it was done. The terminal shows why."
}
trap on_exit EXIT
trap 'exit 130' INT

# npm is needed below, also when the homebrew part was done by an earlier run.
[[ "$DRY_RUN" == true ]] || load_nvm

# App downloads run in the background while Homebrew works.
if should_run apps; then
  # shellcheck source=install.d/50-apps.sh
  source "$DOTFILES/install.d/50-apps.sh"
  start_app_downloads
fi

if should_run homebrew; then
  run_module homebrew
fi

if should_run apps; then
  run_module apps
fi

if should_run secrets; then
  run_module secrets
fi

if should_run symlinks; then
  # shellcheck source=install.d/60-symlinks.sh
  source "$DOTFILES/install.d/60-symlinks.sh"
  run_module symlinks
fi

if should_run shells; then
  # shellcheck source=install.d/40-shells.sh
  source "$DOTFILES/install.d/40-shells.sh"
  run_module shells
fi

if should_run editors; then
  # shellcheck source=install.d/62-editors.sh
  source "$DOTFILES/install.d/62-editors.sh"
  run_module editors
fi

if should_run agents; then
  # shellcheck source=install.d/65-agents.sh
  source "$DOTFILES/install.d/65-agents.sh"
  run_module agents
fi

if should_run mobile; then
  # shellcheck source=install.d/58-mobile.sh
  source "$DOTFILES/install.d/58-mobile.sh"
  run_module mobile
fi

# Before macos, which pins the installed apps to the Dock.
retry_failed

if should_run macos; then
  # shellcheck source=install.d/80-macos.sh
  source "$DOTFILES/install.d/80-macos.sh"
  run_module macos
fi

if selected secrets && ! is_done mcp; then
  # shellcheck source=install.d/55-secrets.sh
  source "$DOTFILES/install.d/55-secrets.sh"
  sign_in_mcp_servers
  # The server list comes from the secrets part.
  ! is_done secrets || mark_done mcp
fi

# =============================================================================
# Summary
# =============================================================================
FINISHED=true
heading "Summary"
echo ""

if [[ ${#INSTALLED[@]} -gt 0 ]]; then
  echo -e "  ${GREEN}Installed (${#INSTALLED[@]})${RESET}"
  for item in "${INSTALLED[@]}"; do echo "    • $item"; done
  echo ""
fi

if [[ ${#LINKED[@]} -gt 0 ]]; then
  verb="Linked"
  [[ "$DRY_RUN" == false ]] || verb="Would link"
  echo -e "  ${BLUE}$verb (${#LINKED[@]})${RESET}"
  for item in "${LINKED[@]}"; do echo "    • $item"; done
  echo ""
fi

if [[ ${#SKIPPED[@]} -gt 0 ]]; then
  echo -e "  ${YELLOW}Already up to date (${#SKIPPED[@]})${RESET}"
  for item in "${SKIPPED[@]}"; do echo "    • $item"; done
  echo ""
fi

if [[ ${#ERRORS[@]} -gt 0 ]]; then
  echo -e "  ${RED}Errors (${#ERRORS[@]}) — action required${RESET}"
  for item in "${ERRORS[@]}"; do echo "    • $item"; done
  echo ""
  echo -e "${RED}${BOLD}Setup is not finished. Fix the above, then run this again: ${DOTFILES/#$HOME/$TILDE}/install.sh${RESET}"
  echo "It skips the parts that are done."
  notify_user "Setup is not finished: ${#ERRORS[@]} left to fix. The terminal shows what to do."
  exit 1
fi

if [[ "$DRY_RUN" == true ]]; then
  echo -e "${GREEN}${BOLD}That is what it would do. Nothing was changed.${RESET}"
  exit 0
fi

notify_user "Your Mac is set up. Open a new terminal, and log out and back in."

# Everything worked, so the next run starts from the beginning.
[[ "$RESUME" == false ]] || rm -f "$PROGRESS_FILE"

echo ""
echo -e "${GREEN}${BOLD}╭──────────────────────────────────────────────╮${RESET}"
echo -e "${GREEN}${BOLD}│          All done!  Setup complete.          │${RESET}"
echo -e "${GREEN}${BOLD}│                                              │${RESET}"
echo -e "${GREEN}${BOLD}│  Open a new terminal tab and log out/back in │${RESET}"
echo -e "${GREEN}${BOLD}│  for all changes to take effect.             │${RESET}"
echo -e "${GREEN}${BOLD}╰──────────────────────────────────────────────╯${RESET}"
echo ""
