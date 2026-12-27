#!/usr/bin/env bash
# =============================================================================
# install.d/00-lib.sh — Shared helpers for install.sh + modules
# =============================================================================
#
# Sourced by install.sh after globals are defined and before any module runs.
# Provides:
#   - Color variables (RED, GREEN, YELLOW, BLUE, CYAN, BOLD, DIM, RESET)
#   - Logging:  info / success / warn / error / heading / dry
#   - prompt "Question?"           → Y/N (returns 0 for Y, 1 for N)
#   - notify_user <text>            → sound and window, for when you walked away
#   - link <src> <dst>              → idempotent symlink; moves whatever is in the way aside
#   - has_tty / ensure_gh           → interactive check, GitHub sign-in
#   - reset_tty                     → repairs the terminal after a sign-in
#   - apple_signed_in               → true when an Apple account is signed in
#   - keep_sudo                     → asks for the Mac password once and keeps it fresh
#   - without_sudo <command...>     → runs it where it can't use that password
#   - has_xcode                     → true when full Xcode is installed and selected
#   - fetch <curl args...>          → curl that gives up on a stalled download
#   - online / wait_online          → is there internet, wait up to 10 minutes for it
#   - install_mas <name> <id>       → App Store install with a time limit
#   - require_brew                  → exits if Homebrew is missing
#   - brew_tap <tap>                → idempotent tap
#   - brew_install <formula> [--cask] → idempotent install, populates global arrays
#   - curl_install <name> <check_cmd> <url> → install via curl|bash if check fails
#   - configure_claude_statusline   → wires Starship into ~/.claude/settings.json
#   - npm_install <name> <check_cmd> <pkg> → npm -g install if check fails
#
# Globals expected to be set by install.sh BEFORE sourcing this file:
#   DRY_RUN    (true|false)
#   ERRORS SKIPPED LINKED INSTALLED    (arrays — empty is fine)
# =============================================================================

# ── Colors ────────────────────────────────────────────────────────────────────
# ANSI-C ($'...') quoting so each variable holds the actual ESC byte.
# This way both `echo -e "$BOLD"` and `printf '%s' "$BOLD"` render correctly.
# (With plain single quotes, the variables would contain a literal "\033"
# 5-character string that only `echo -e` / `printf %b` interpret.)
if [[ -t 1 ]]; then
  RED=$'\e[0;31m'; YELLOW=$'\e[0;33m'; GREEN=$'\e[0;32m'
  BLUE=$'\e[0;34m'; CYAN=$'\e[0;36m'; BOLD=$'\e[1m'; DIM=$'\e[2m'; RESET=$'\e[0m'
else
  RED=''; YELLOW=''; GREEN=''; BLUE=''; CYAN=''; BOLD=''; RESET=''
  # shellcheck disable=SC2034 # read by 05-configure.sh, which is sourced at runtime
  DIM=''
fi

APPS_DIR="${APPS_DIR:-/Applications}"
# For ${path/#$HOME/$TILDE}: a literal ~ there is expanded back by newer bash,
# and \~ keeps its backslash in macOS's own.
TILDE='~'

# ── Logging ───────────────────────────────────────────────────────────────────
info()    { echo -e "  ${BLUE}→${RESET}  $*"; }
success() { echo -e "  ${GREEN}✓${RESET}  $*"; }
warn()    { echo -e "  ${YELLOW}⚠${RESET}  $*"; }
error()   { echo -e "  ${RED}✗${RESET}  $*"; }
heading() { echo -e "\n${BOLD}${CYAN}▸  $*${RESET}"; echo -e "  ${CYAN}$(printf '%.0s─' {1..40})${RESET}"; }
dry()     { echo -e "  ${YELLOW}(dry)${RESET} $*"; }

# ── Notification ──────────────────────────────────────────────────────────────
# notify_user <text> → plays a sound and shows a window until you click OK. Not a
# notification banner: a new Mac hides those until you allow them. Once per run,
# and only after the sign-ins, when the run was long enough to walk away from.
NOTIFIED=false
notify_user() {
  [[ "$DRY_RUN" == false && "$NOTIFIED" == false && "${SIGN_INS_DONE:-false}" == true ]] || return 0
  ((SECONDS > 120)) && has_tty || return 0
  NOTIFIED=true
  osascript -l JavaScript -e '
    ObjC.import("AppKit");
    function run([text]) {
      $.NSSound.soundNamed("Glass").play;
      $.NSApplication.sharedApplication.activateIgnoringOtherApps(true);
      const app = Application.currentApplication();
      app.includeStandardAdditions = true;
      app.displayDialog(text, { withTitle: "Dotfiles", buttons: ["OK"], defaultButton: "OK" });
    }' "$1" &>/dev/null </dev/null &
  disown "$!"
}

# ── Prompt helper ─────────────────────────────────────────────────────────────
# prompt "Question?" → returns 0 for yes, 1 for no. Enter means yes.
# Only for the start and the end of the install, never in the middle.
prompt() {
  local question="$1"
  local answer

  notify_user "Almost done. The installer has a question for you in the terminal."
  reset_tty
  echo -en "\n  ${BOLD}${BLUE}?${RESET}  ${BOLD}$question${RESET} [Y/n] "
  read -r answer </dev/tty 2>/dev/null || answer="y"
  echo ""
  [[ "${answer:-y}" =~ ^[Yy]([Ee][Ss])?$ ]]
}

# ── Symlink helper ────────────────────────────────────────────────────────────
link() {
  local src="$1"
  local dst="$2"
  local label="${dst/#$HOME/$TILDE}"

  if [[ ! -e "$src" ]]; then
    error "Source not found: $src"
    ERRORS+=("Missing source: $src")
    return 1
  fi

  # The same file, also when a folder above it is the link: moving it aside
  # would move the file in this repo.
  if [[ "$dst" -ef "$src" ]]; then
    success "Already linked: ${label}"
    SKIPPED+=("$label (already correct)")
    return 0
  fi

  # A file, a folder, or a link to somewhere else (-L also finds broken ones).
  if [[ -e "$dst" || -L "$dst" ]]; then
    local backup
    backup="${dst}.bak.$(date +%Y%m%d_%H%M%S)"
    warn "Backing up ${label} → ${backup/#$HOME/$TILDE}"
    if [[ "$DRY_RUN" == true ]]; then
      dry "mv $dst $backup"
    elif ! mv "$dst" "$backup"; then
      error "Could not move ${label} aside, leaving it alone"
      ERRORS+=("Not linked, could not move it aside: $label")
      return 1
    fi
  fi

  if [[ "$DRY_RUN" == false ]]; then
    if ! { mkdir -p "$(dirname "$dst")" && ln -s "$src" "$dst"; }; then
      error "Could not link: ${label}"
      ERRORS+=("Not linked: $label")
      return 1
    fi
    success "Linked: ${label}"
  else
    dry "ln -sf $src $dst"
  fi
  LINKED+=("$label")
}

# ── Sign-in helpers ───────────────────────────────────────────────────────────
# has_tty → can we talk to the user? (false in CI)
has_tty() { { : </dev/tty; } 2>/dev/null; }

# reset_tty → makes Enter and Ctrl+C work again. A sign-in stopped with Ctrl+C
# (envpilot login) can leave the terminal in raw mode, where both do nothing.
reset_tty() { stty sane </dev/tty 2>/dev/null || true; }

# ensure_gh → signs in to GitHub if needed; fails when nobody is there to do it,
# or when the sign-ins at the start are over (SIGN_INS_DONE)
ensure_gh() {
  command -v gh &>/dev/null || return 1
  gh auth status &>/dev/null && return 0
  [[ "${SIGN_INS_DONE:-false}" == false ]] && has_tty || return 1
  info "Sign in to GitHub (needed for your private repos)"
  gh auth login --hostname github.com --git-protocol https --web
}

# keep_sudo → asks for the Mac password if needed, then refreshes it in the
# background until the installer ends. Call it again after Homebrew installed
# something with admin rights: brew forgets the password every time it does.
keep_sudo() {
  if ! sudo -n true 2>/dev/null; then
    info "Your Mac password is needed for the steps that use admin rights"
    sudo -v || {
      warn "No admin rights for now, you will be asked again later"
      return 0
    }
  fi
  [[ -n "${SUDO_KEEPER:-}" ]] && return 0
  while kill -0 "$$" 2>/dev/null; do
    sudo -n true
    sleep 60
  done &>/dev/null </dev/null &
  SUDO_KEEPER=$!
  disown "$SUDO_KEEPER"
}

# without_sudo <command...> → for scripts from the internet. sudo remembers the
# password per terminal session, so a session of its own keeps the command from
# using it. Ctrl+C has to be passed on, and its exit code is returned.
without_sudo() {
  perl -MPOSIX -e '
    my $pid = fork() // die "fork: $!";
    if (!$pid) { setsid(); exec @ARGV or _exit(127) }
    $SIG{INT} = $SIG{TERM} = sub { kill "TERM", -$pid };
    1 while waitpid($pid, 0) == -1 && $!{EINTR};
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8)' "$@"
}

# apple_signed_in → there is no command for this, so look for what a sign-in
# leaves behind: the account linked to the user, or the store account's id.
apple_signed_in() {
  [[ "$(dscl . -read "/Users/$USER" RecordName 2>/dev/null)" == *com.apple.idms* ||
    "$(defaults read com.apple.itunescloudd 2>/dev/null)" == *dsid* ]]
}

# load_nvm → puts nvm, and the Node it installed, on PATH
load_nvm() {
  local prefix
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  prefix="$(brew --prefix nvm 2>/dev/null || true)"
  # shellcheck disable=SC1091 # installed by Homebrew, not part of this repo
  [[ -n "$prefix" && -s "$prefix/nvm.sh" ]] && source "$prefix/nvm.sh"
  return 0
}

# has_xcode → full Xcode, not just the Command Line Tools
has_xcode() { xcodebuild -version &>/dev/null; }

# ── Download helpers ──────────────────────────────────────────────────────────
# fetch → curl that gives up when a server does not answer in 20 seconds or
# sends less than 1 KB/s for a minute. Slow but moving downloads can finish.
fetch() {
  curl -fsSL --connect-timeout 20 --speed-limit 1000 --speed-time 60 --retry 2 "$@"
}

# online → can we reach GitHub? Nearly every download starts there.
online() {
  curl -fsSI --connect-timeout 10 --max-time 20 --retry 1 https://github.com &>/dev/null
}

# wait_online → gives a dropped connection up to 10 minutes to come back
wait_online() {
  local try
  online && return 0
  info "No internet. Waiting up to 10 minutes for it..."
  for ((try = 0; try < 20; try++)); do
    sleep 30
    online && return 0
  done
  warn "Still no internet"
  return 1
}

# install_mas <app name> <App Store id>
# `mas` waits forever when nobody is signed in to the App Store, so it only runs
# when somebody is, with a time limit in case the App Store asks for something.
# Later apps are skipped once one ran out of time. Kept out of the Brewfile
# because there it froze the whole install.
install_mas() {
  if [[ -d "$APPS_DIR/$1.app" ]]; then
    success "Already installed: $1"
    SKIPPED+=("$1")
  elif [[ "$DRY_RUN" == true ]]; then
    dry "mas install $2 ($1)"
  elif [[ "${APP_STORE_OUT:-false}" == false ]] && apple_signed_in &&
    timeout --foreground "${MAS_TIMEOUT:-180}" mas install "$2"; then
    success "Installed: $1"
    INSTALLED+=("$1")
  else
    # Timed out: don't wait again for the next app.
    (($? != 124)) || APP_STORE_OUT=true
    # mas runs itself again with sudo. That copy outlives the time limit and
    # keeps the terminal in raw mode.
    sudo -n pkill -f "mas install --force $2" 2>/dev/null || true
    reset_tty
    warn "$1 did not install. Sign in to the App Store, then: mas install $2"
    ERRORS+=("$1: sign in to the App Store, then run: mas install $2")
  fi
}

# ── Brew guard ────────────────────────────────────────────────────────────────
# Ensures Homebrew is available before any brew_install / brew_tap call.
require_brew() {
  if ! command -v brew &>/dev/null; then
    error "Homebrew is not installed. Cannot continue with package installation."
    exit 1
  fi
}

# ── Brew tap helper ──────────────────────────────────────────────────────────
brew_tap() {
  local tap="$1"
  require_brew
  if brew tap | grep -q "^${tap}$"; then
    return 0
  fi
  if [[ "$DRY_RUN" == false ]]; then
    info "Tapping $tap..."
    brew tap "$tap" --quiet || {
      error "Failed to tap $tap"
      ERRORS+=("brew tap $tap failed")
      return 1
    }
  else
    dry "brew tap $tap"
  fi
}

# ── Brew package helper ──────────────────────────────────────────────────────
brew_install() {
  local formula="$1"
  local flags="${2:-}"
  local name
  name="$(basename "$formula")"
  require_brew

  if [[ "$flags" == "--cask" ]]; then
    if brew list --cask "$name" &>/dev/null 2>&1; then
      success "Already installed (cask): $name"
      SKIPPED+=("$name")
      return 0
    fi
    if [[ "$DRY_RUN" == false ]]; then
      info "Installing cask: $name"
      brew install --cask --quiet "$formula" || {
        error "Failed to install cask: $name"
        ERRORS+=("brew install --cask $formula failed")
        return 1
      }
    else
      dry "brew install --cask $formula"
    fi
  else
    if brew list "$name" &>/dev/null 2>&1; then
      success "Already installed: $name"
      SKIPPED+=("$name")
      return 0
    fi
    if [[ "$DRY_RUN" == false ]]; then
      info "Installing: $name"
      brew install --quiet "$formula" || {
        error "Failed to install: $name"
        ERRORS+=("brew install $formula failed")
        return 1
      }
    else
      dry "brew install $formula"
    fi
  fi
  INSTALLED+=("$name")
  success "Installed: $name"
}

# ── curl installer helper ────────────────────────────────────────────────────
# curl_install "name" "check_cmd" "install_url"
curl_install() {
  local name="$1"
  local check_cmd="$2"
  local install_url="$3"

  if eval "$check_cmd" &>/dev/null; then
    success "Already installed: $name"
    SKIPPED+=("$name")
    return 0
  fi

  if [[ "$DRY_RUN" == false ]]; then
    info "Installing $name..."
    local script
    # Downloaded in full first, so a dropped connection never runs half a script.
    { script="$(fetch "$install_url")" && without_sudo bash -c "$script"; } || {
      error "Failed to install $name"
      ERRORS+=("$name install failed")
      return 1
    }
    INSTALLED+=("$name")
    success "Installed: $name"
  else
    dry "download and run $install_url"
  fi
}

# ── Claude Code statusline configurer ────────────────────────────────────────
# Idempotently sets ~/.claude/settings.json `statusLine` to use Starship.
# Preserves all other keys via jq merge. Skips cleanly if jq/starship missing.
configure_claude_statusline() {
  local settings_file="$HOME/.claude/settings.json"
  local desired_command="starship statusline claude-code"
  local label="Claude Code statusline"

  if ! command -v starship &>/dev/null; then
    warn "starship not installed — skipping $label config"
    return 0
  fi

  if ! command -v jq &>/dev/null; then
    warn "jq not installed — skipping $label config"
    return 0
  fi

  # Already configured the way we want?
  if [[ -f "$settings_file" ]]; then
    local current
    current="$(jq -r '.statusLine.command // ""' "$settings_file" 2>/dev/null || echo "")"
    if [[ "$current" == "$desired_command" ]]; then
      success "$label already configured"
      SKIPPED+=("$label")
      return 0
    fi
  fi

  if [[ "$DRY_RUN" == true ]]; then
    dry "merge .statusLine into $settings_file"
    return 0
  fi

  mkdir -p "$HOME/.claude"

  local tmpfile
  tmpfile="$(mktemp)"
  if [[ -f "$settings_file" ]]; then
    if jq --arg cmd "$desired_command" \
         '.statusLine = {type: "command", command: $cmd}' \
         "$settings_file" > "$tmpfile"; then
      mv "$tmpfile" "$settings_file"
    else
      rm -f "$tmpfile"
      error "Failed to update $settings_file (invalid JSON?)"
      ERRORS+=("$label config failed")
      return 1
    fi
  else
    jq -n --arg cmd "$desired_command" \
       '{statusLine: {type: "command", command: $cmd}}' \
       > "$settings_file"
  fi
  success "$label configured"
  INSTALLED+=("$label")
}

# ── npm global install helper ────────────────────────────────────────────────
# npm_install "name" "check_cmd" "npm_package"
npm_install() {
  local name="$1"
  local check_cmd="$2"
  local package="$3"

  if eval "$check_cmd" &>/dev/null; then
    success "Already installed: $name"
    SKIPPED+=("$name")
    return 0
  fi

  if ! command -v npm &>/dev/null; then
    warn "npm not found — cannot install $name. Install Node.js first, then run: npm install -g $package"
    ERRORS+=("$name not installed: npm not found")
    return 1
  fi

  if [[ "$DRY_RUN" == false ]]; then
    info "Installing $name via npm..."
    without_sudo npm install -g "$package" || {
      error "Failed to install $name"
      ERRORS+=("npm install -g $package failed")
      return 1
    }
    INSTALLED+=("$name")
    success "Installed: $name"
  else
    dry "npm install -g $package"
  fi
}
