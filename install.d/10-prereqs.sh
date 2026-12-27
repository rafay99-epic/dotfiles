#!/usr/bin/env bash
# =============================================================================
# install.d/10-prereqs.sh — Prerequisites (always runs, never optional)
# =============================================================================
# macOS check · root-user refusal · internet · disk space · Xcode CLT · git/curl
# · dotfiles dir · banner

# free_gb → free space in GB, counting what macOS clears by itself when a disk
# fills up (as Finder does). `df` leaves that out, and is the fallback.
free_gb() {
  local free
  free="$(osascript -l JavaScript -e '
    ObjC.import("Foundation");
    const key = "NSURLVolumeAvailableCapacityForImportantUsageKey";
    const home = $.NSURL.fileURLWithPath($.NSHomeDirectory());
    Math.floor(home.resourceValuesForKeysError([key], null).objectForKey(key).js / 1e9)' 2>/dev/null)"
  [[ "$free" =~ ^[1-9][0-9]*$ ]] || free="$(($(df -k "$HOME" | awk 'END { print $4 }') / 976563))"
  echo "$free"
}

# needed_gb → roughly what this run still has to put on the disk, in GB. Measured
# on a finished Mac. Homebrew is 37 GB plus 15 GB of downloads, which stay until
# all its packages are in. Installed parts count as 0, so a second run is not
# stopped for space the first one used.
needed_gb() {
  local need=0 total=0 missing=0 name brew="${HOMEBREW_PREFIX:-/opt/homebrew}"
  if selected homebrew; then
    while IFS= read -r name; do
      total=$((total + 1))
      [[ -d "$brew/Cellar/$name" || -d "$brew/Caskroom/$name" ]] || missing=$((missing + 1))
    done < <(sed -nE 's/^(brew|cask) +"([^"]*\/)?([^"\/]+)".*/\3/p' "$DOTFILES/Brewfile")
    ((total == 0)) || need=$((52 * missing / total))
  fi
  if selected mobile; then
    [[ -d "$HOME/.flutter-sdk" ]] || need=$((need + 4))
    [[ -d "$HOME/Library/Android/sdk/ndk" ]] || need=$((need + 12))
    [[ -d "$APPS_DIR/Xcode.app" ]] || need=$((need + 13)) # with the iOS simulator
  fi
  echo "$need"
}

# preflight_failed <what is wrong> <what to do> → stops, or only says so in a dry run
preflight_failed() {
  error "$1"
  echo "     $2"
  [[ "$DRY_RUN" == true ]] || exit 1
}

# Finds out now, not an hour into the install.
check_internet_and_space() {
  local module free need
  # The other modules only use what is on this Mac.
  for module in homebrew apps secrets shells editors agents mobile; do
    selected "$module" || continue
    online || preflight_failed "No internet: could not reach github.com" \
      "Connect, then run this again. Without internet you can run: ./install.sh --only=symlinks,macos"
    break
  done

  need="$(needed_gb)"
  ((need > 0)) || return 0
  free="$(free_gb)"
  if ((free < need)); then
    preflight_failed "Not enough disk space: $free GB free, this needs about $need GB" \
      "Free up $((need - free)) GB, then run this again."
  else
    success "Disk space: $free GB free, this needs about $need GB"
  fi
}

module_prereqs() {
  # ── macOS only ────────────────────────────────────────────────────────────
  if [[ "$(uname)" != "Darwin" ]]; then
    error "This script only supports macOS."
    exit 1
  fi

  # Homebrew's paths, the Android images and several apps are arm64 only.
  if [[ "$(uname -m)" != "arm64" ]]; then
    error "This needs a Mac with Apple silicon (M1 or newer)."
    echo "     On one of those, turn off \"Open using Rosetta\" for the Terminal app."
    exit 1
  fi

  if [[ "$EUID" -eq 0 ]]; then
    error "Do not run this script as root / sudo."
    exit 1
  fi

  check_internet_and_space

  # ── Xcode Command Line Tools ─────────────────────────────────────────────
  # Required for git, clang, make, etc. On a blank system the Xcode licence
  # must be accepted and the CLT package installed before anything else works.
  if ! xcode-select -p &>/dev/null; then
    warn "Xcode Command Line Tools not found."
    info "Installing Xcode Command Line Tools (you may be prompted)..."
    xcode-select --install 2>/dev/null || true
    # Wait for the install to finish (GUI installer runs in background)
    echo -en "\n  ${BOLD}${BLUE}?${RESET}  ${BOLD}Press Enter after the Xcode CLT installer finishes...${RESET} "
    read -r </dev/tty 2>/dev/null || true
    if ! xcode-select -p &>/dev/null; then
      error "Xcode Command Line Tools installation failed. Please install manually:"
      error "  xcode-select --install"
      exit 1
    fi
    success "Xcode Command Line Tools installed"
  else
    # Ensure the licence has been accepted
    # (No pipe to grep: clang exits non-zero here, which pipefail would report.)
    if [[ "$(/usr/bin/xcrun clang 2>&1)" != *"no input files"* ]]; then
      if [[ "$DRY_RUN" == true ]]; then
        dry "sudo xcodebuild -license accept"
      else
        info "Accepting Xcode licence (requires sudo)..."
        sudo xcodebuild -license accept 2>/dev/null || {
          error "Could not accept Xcode licence. Run: sudo xcodebuild -license accept"
          exit 1
        }
        success "Xcode licence accepted"
      fi
    fi
  fi

  # ── Verify critical commands ─────────────────────────────────────────────
  for cmd in git curl; do
    if ! command -v "$cmd" &>/dev/null; then
      error "'$cmd' is required but not found."
      error "Install Xcode CLT (xcode-select --install) and retry."
      exit 1
    fi
  done

  # ── Validate dotfiles directory ──────────────────────────────────────────
  if [[ ! -d "$DOTFILES" ]]; then
    error "Dotfiles directory not found: $DOTFILES"
    exit 1
  fi

  # ── Banner ────────────────────────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}╭────────────────────────────────────────────╮${RESET}"
  echo -e "${BOLD}│       Prometheus Dotfiles — Setup          │${RESET}"
  echo -e "${BOLD}│       github.com/rafay99-epic              │${RESET}"
  echo -e "${BOLD}╰────────────────────────────────────────────╯${RESET}"
  echo ""
  [[ "$DRY_RUN" == true ]] && warn "DRY RUN — no changes will be made\n"
}
