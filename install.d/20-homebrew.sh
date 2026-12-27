#!/usr/bin/env bash
# =============================================================================
# install.d/20-homebrew.sh — Homebrew + Brewfile + Node + Bun
# =============================================================================
# Installs:
#   - Homebrew itself (if missing)
#   - Brewfile (every package and app Homebrew carries)
#   - Node.js LTS via nvm
#   - Bun via the official installer
#   - fish registration in /etc/shells

# prefetch_cask <cask> <mirror url, with VERSION as a placeholder>
# One slow server holds up the whole `brew bundle`, so get the file from a faster
# mirror and put it in Homebrew's cache. Only kept if it matches the cask's own
# checksum; on any problem Homebrew just downloads it the normal way.
prefetch_cask() {
  local cask="$1" url="$2" file version sha tmp
  if [[ "$DRY_RUN" == true ]]; then
    dry "prefetch $cask from a faster mirror"
    return 0
  fi
  brew list --cask "$cask" &>/dev/null && return 0
  file="$(brew --cache --cask "$cask" 2>/dev/null)" || return 0
  [[ -z "$file" || -f "$file" ]] && return 0
  IFS=$'\t' read -r version sha < <(brew info --json=v2 --cask "$cask" 2>/dev/null |
    jq -r '.casks[0] | [.version, .sha256] | @tsv' 2>/dev/null) || return 0

  info "Downloading $cask from a faster mirror..."
  tmp="$(mktemp)"
  if fetch --max-time 600 "${url//VERSION/$version}" -o "$tmp" &&
    [[ "$(shasum -a 256 "$tmp" | cut -d' ' -f1)" == "$sha" ]]; then
    mkdir -p "$(dirname "$file")"
    mv "$tmp" "$file"
    success "Downloaded: $cask"
  else
    rm -f "$tmp"
    warn "$cask: mirror did not work, Homebrew will download it instead"
  fi
  return 0
}

# brew_progress <Brewfile> <log file>
# Reads `brew bundle --verbose` output and prints one "[12/93] Installing fish"
# line per package. The full output goes to the log file.
brew_progress() {
  local brewfile="$1" log="$2" line name pending total done=0 ready=0 clear=""
  [[ -t 1 ]] && clear=$'\r\e[K'
  # Package names without their tap, as " fish starship … ".
  pending=" $(sed -nE 's/^(brew|cask) +"([^"]*\/)?([^"\/]+)".*/\3/p' "$brewfile" | tr '\n' ' ')"
  total="$(wc -w <<<"$pending" | tr -d ' ')"
  : >"$log"

  while IFS= read -r line; do
    printf '%s\n' "$line" >>"$log"
    case "$line" in
      "==> Installing dependencies"*) continue ;;
      "==> Installing "*" dependency: "*) name="${line##* dependency: }" ;;
      "==> Installing Cask "*)           name="${line#==> Installing Cask }" ;;
      "==> Installing "*)                name="${line#==> Installing }" ;;
      # Packages with no dependencies only get a "Pouring" line.
      "==> Pouring "*)                   name="${line#==> Pouring }"; name="${name%%--*}" ;;
      "Using "*)                         name="${line#Using }" ;;
      "✔"*)
        ready=$((ready + 1))
        [[ -n "$clear" ]] && printf '%s  %s↓%s  %s files downloaded' "$clear" "$BLUE" "$RESET" "$ready"
        continue
        ;;
      "==> Moving App "*)
        printf '%s' "$clear"
        echo "       copying ${line#==> Moving App }"
        continue
        ;;
      Error:* | *"has failed!"* | *"failed to install"*)
        printf '%s' "$clear"
        error "$line"
        continue
        ;;
      *) continue ;;
    esac

    name="${name%% *}"
    name="${name##*/}"
    printf '%s' "$clear"
    if [[ "$pending" == *" $name "* ]]; then
      pending="${pending/ $name / }"
      done=$((done + 1))
      if [[ "$line" == "Using "* ]]; then
        success "[$done/$total] Already installed: $name"
      else
        info "${BOLD}[$done/$total]${RESET} Installing $name"
      fi
    elif [[ "$line" == *" dependency: "* ]]; then
      echo "       needs $name"
    fi
  done
  printf '%s' "$clear"
}

install_homebrew() {
  if ! command -v brew &>/dev/null; then
    if [[ "$DRY_RUN" == false ]]; then
      info "Installing Homebrew..."
      /bin/bash -c "$(fetch https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || {
        error "Homebrew installation failed."
        exit 1
      }
      # Add brew to PATH immediately (Apple Silicon + Intel)
      if [[ -f /opt/homebrew/bin/brew ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [[ -f /usr/local/bin/brew ]]; then
        eval "$(/usr/local/bin/brew shellenv)"
      fi
      success "Homebrew installed"
    else
      dry "/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
    fi
  fi
  require_brew
}

# brew_tagged <tag> → installs only the Brewfile lines with that tag, while the
# user is still at the keyboard. [signin]: tools the sign-ins need. [password]:
# apps that ask for the Mac password.
brew_tagged() {
  local packages
  packages="$(grep -F "[$1]" "$DOTFILES/Brewfile")"
  # Twice: without these tools the sign-ins can't happen, and nobody is here later.
  brew bundle --file=- <<<"$packages" || brew bundle --file=- <<<"$packages" ||
    warn "Some of the first packages failed, they are tried again below"
}

module_homebrew() {
  # ── Homebrew ──────────────────────────────────────────────────────────────
  heading "Homebrew"
  install_homebrew
  success "Homebrew $(brew --version | sed -n '1s/^Homebrew //p')"

  # ── Packages and apps (via Brewfile) ─────────────────────────────────────
  # Declarative install — see ./Brewfile for the full list.
  heading "Packages and Apps (Brewfile)"

  if [[ -f "$DOTFILES/Brewfile" ]]; then
    # OBS's own server can drop to ~20 KB/s.
    prefetch_cask obs \
      "https://github.com/obsproject/obs-studio/releases/download/VERSION/OBS-Studio-VERSION-macOS-Apple.dmg"
    if [[ "$DRY_RUN" == false ]]; then
      local line log="$HOME/Library/Logs/dotfiles-brew.log"
      info "Installing packages and apps (full log: ${log/#$HOME/~})"
      if brew bundle --verbose --file="$DOTFILES/Brewfile" 2>&1 | brew_progress "$DOTFILES/Brewfile" "$log"; then
        success "Brewfile applied"
        # Homebrew keeps every download, and the mobile part needs that space.
        rm -rf "$(brew --cache)"
        INSTALLED+=("Brewfile")
      else
        error "brew bundle reported errors"
        ERRORS+=("brew bundle: some entries failed, see ~/Library/Logs/dotfiles-brew.log")
        # Homebrew takes over apps installed by hand, except when the versions differ.
        while IFS= read -r line; do
          ERRORS+=("brew: ${line#→ }")
        done < <(brew bundle check --verbose --file="$DOTFILES/Brewfile" 2>&1 | grep '^→')
        if grep -q 'is different from the one being installed' "$log"; then
          ERRORS+=("brew: an app installed by hand has another version. Replace it with: brew install --cask --force <name>")
        fi
      fi
    else
      dry "brew bundle --file=$DOTFILES/Brewfile"
    fi
  else
    error "Brewfile not found at $DOTFILES/Brewfile"
    ERRORS+=("missing Brewfile")
  fi

  # Node.js via nvm (LTS)
  load_nvm
  if command -v nvm &>/dev/null; then
    # Not `nvm ls`: it also names versions that did not finish downloading.
    if [[ "$(nvm version 'lts/*' 2>/dev/null)" == v* ]]; then
      success "Already installed: Node.js (LTS via nvm)"
      SKIPPED+=("node-lts")
    elif [[ "$DRY_RUN" == false ]]; then
      info "Installing Node.js LTS via nvm..."
      if nvm install --lts; then
        INSTALLED+=("node-lts")
      else
        error "Could not install Node.js LTS via nvm"
        ERRORS+=("Node.js not installed, run: nvm install --lts")
      fi
    else
      dry "nvm install --lts"
    fi
  else
    warn "nvm not available in this shell — install Node.js LTS manually: nvm install --lts"
  fi

  # Bun (via official installer — not in Homebrew)
  curl_install "bun" "command -v bun" "https://bun.sh/install"

  # ── Register fish in /etc/shells ───────────────────────────────────────
  if command -v fish &>/dev/null; then
    FISH_PATH="$(command -v fish)"
    if ! grep -qF "$FISH_PATH" /etc/shells; then
      if [[ "$DRY_RUN" == false ]]; then
        info "Registering fish in /etc/shells (requires sudo)..."
        echo "$FISH_PATH" | sudo tee -a /etc/shells > /dev/null
        success "fish registered in /etc/shells"
      else
        dry "echo $FISH_PATH | sudo tee -a /etc/shells"
      fi
    else
      success "fish already registered in /etc/shells"
    fi
  fi
}
