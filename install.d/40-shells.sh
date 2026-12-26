#!/usr/bin/env bash
# =============================================================================
# install.d/40-shells.sh — Shell plugins that don't live in Homebrew
# =============================================================================
# fzf-tab and the Neovim config (NvChad). For fzf-tab there's no `brew install fzf-tab`, so we git-clone
# it into ~/.local/share/zsh/. The zsh config already knows how to source it
# from there.

module_shells() {
  # ── No "Last login" line in new terminals ─────────────────────────────────
  if [[ "$DRY_RUN" == false ]]; then
    touch "$HOME/.hushlogin"
  else
    dry "touch ~/.hushlogin"
  fi

  # ── fzf-tab plugin (no brew formula — git clone idempotently) ─────────────
  FZF_TAB_DIR="$HOME/.local/share/zsh/fzf-tab"
  if [[ ! -d "$FZF_TAB_DIR" ]]; then
    if [[ "$DRY_RUN" == false ]]; then
      mkdir -p "$HOME/.local/share/zsh"
      git clone --depth=1 https://github.com/Aloxaf/fzf-tab "$FZF_TAB_DIR" 2>/dev/null ||
        ERRORS+=("fzf-tab clone failed")
    else
      dry "git clone --depth=1 https://github.com/Aloxaf/fzf-tab $FZF_TAB_DIR"
    fi
  fi

  # ── Neovim: NvChad starter plus our theme file ────────────────────────────
  if [[ ! -d "$HOME/.config/nvim" ]]; then
    if [[ "$DRY_RUN" == false ]]; then
      git clone --quiet --depth=1 https://github.com/NvChad/starter "$HOME/.config/nvim" ||
        ERRORS+=("NvChad clone failed")
    else
      dry "git clone --depth=1 https://github.com/NvChad/starter ~/.config/nvim"
    fi
  fi
  [[ -d "$HOME/.config/nvim" ]] && link "$DOTFILES/nvim/chadrc.lua" "$HOME/.config/nvim/lua/chadrc.lua"
  return 0
}
