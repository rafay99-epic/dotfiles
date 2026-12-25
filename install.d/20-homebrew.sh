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

module_homebrew() {
  # ── Homebrew ──────────────────────────────────────────────────────────────
  heading "Homebrew"

  if ! command -v brew &>/dev/null; then
    if [[ "$DRY_RUN" == false ]]; then
      info "Installing Homebrew..."
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || {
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
  else
    success "Homebrew already installed ($(brew --version | head -1))"
  fi

  require_brew

  # ── Packages and apps (via Brewfile) ─────────────────────────────────────
  # Declarative install — see ./Brewfile for the full list.
  heading "Packages and Apps (Brewfile)"

  if [[ -f "$DOTFILES/Brewfile" ]]; then
    if [[ "$DRY_RUN" == false ]]; then
      info "brew bundle --file=Brewfile..."
      if brew bundle --file="$DOTFILES/Brewfile"; then
        success "Brewfile applied"
        INSTALLED+=("Brewfile")
      else
        error "brew bundle reported errors (App Store apps need you signed in to the App Store)"
        ERRORS+=("brew bundle: some entries failed, see above")
      fi
    else
      dry "brew bundle --file=$DOTFILES/Brewfile"
    fi
  else
    error "Brewfile not found at $DOTFILES/Brewfile"
    ERRORS+=("missing Brewfile")
  fi

  # Node.js via nvm (LTS)
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  NVM_BREW_PREFIX="$(brew --prefix nvm 2>/dev/null || true)"
  if [[ -n "$NVM_BREW_PREFIX" && -s "${NVM_BREW_PREFIX}/nvm.sh" ]]; then
    # shellcheck disable=SC1091
    source "${NVM_BREW_PREFIX}/nvm.sh"
  fi
  if command -v nvm &>/dev/null; then
    if nvm ls --no-colors 2>/dev/null | grep -q "lts"; then
      success "Already installed: Node.js (LTS via nvm)"
      SKIPPED+=("node-lts")
    elif [[ "$DRY_RUN" == false ]]; then
      info "Installing Node.js LTS via nvm..."
      nvm install --lts || warn "Could not install Node.js LTS via nvm"
      INSTALLED+=("node-lts")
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
