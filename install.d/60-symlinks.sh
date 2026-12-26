#!/usr/bin/env bash
# =============================================================================
# install.d/60-symlinks.sh — All dotfile symlinks
# =============================================================================
# This is the core of dotfiles management. Everything uses the per-file `link`
# helper from 00-lib.sh.

module_symlinks() {
  heading "Symlinks"

  # Individual file symlinks
  link "$DOTFILES/lsd/config.yaml"                    "$HOME/.config/lsd/config.yaml"
  link "$DOTFILES/starship/starship.toml"             "$HOME/.config/starship.toml"
  link "$DOTFILES/atuin/config.toml"                  "$HOME/.config/atuin/config.toml"
  link "$DOTFILES/fastfetch/config.jsonc"             "$HOME/.config/fastfetch/config.jsonc"
  link "$DOTFILES/fastfetch/eldritch.png"             "$HOME/.config/fastfetch/eldritch.png"
  link "$DOTFILES/ghostty/config"                     "$HOME/.config/ghostty/config"
  link "$DOTFILES/zsh/.zshrc"                         "$HOME/.zshrc"
  link "$DOTFILES/zsh/.zprofile"                      "$HOME/.zprofile"
  link "$DOTFILES/zsh/.zshenv"                        "$HOME/.zshenv"
  link "$DOTFILES/fish/config.fish"                   "$HOME/.config/fish/config.fish"
  link "$DOTFILES/fish/completions/bun.fish"          "$HOME/.config/fish/completions/bun.fish"
  link "$DOTFILES/git/.gitconfig"                     "$HOME/.gitconfig"
  link "$DOTFILES/git/.gitignore_global"              "$HOME/.gitignore_global"
  link "$DOTFILES/hammerspoon/init.lua"               "$HOME/.hammerspoon/init.lua"
  link "$DOTFILES/spaceman/config.toml"               "$HOME/Library/Application Support/Spaceman/config.toml"
  # ── Always-on helpers ─────────────────────────────────────────────────────
  link "$DOTFILES/bin/update"                         "$HOME/.local/bin/update"
  link "$DOTFILES/bin/killport"                       "$HOME/.local/bin/killport"
  link "$DOTFILES/bin/clean-node-modules"             "$HOME/.local/bin/clean-node-modules"
  link "$DOTFILES/bin/bigfiles"                       "$HOME/.local/bin/bigfiles"
  link "$DOTFILES/bin/fix-space-hotkeys"              "$HOME/.local/bin/fix-space-hotkeys"
  link "$DOTFILES/bin/devlease"                       "$HOME/.local/bin/devlease"
  if [[ "$DRY_RUN" == false ]]; then
    chmod +x \
      "$HOME/.local/bin/update" \
      "$HOME/.local/bin/killport" \
      "$HOME/.local/bin/clean-node-modules" \
      "$HOME/.local/bin/bigfiles" \
      "$HOME/.local/bin/fix-space-hotkeys" \
      "$HOME/.local/bin/devlease" \
      2>/dev/null || true
  fi

  # The shared loader library that bin/* scripts source. Always linked so
  # any future bin/* tool can use it.
  link "$DOTFILES/bin/lib/dotfiles-config.sh"         "$HOME/.local/bin/lib/dotfiles-config.sh"

  # Fish functions
  link "$DOTFILES/fish/functions/killport.fish"       "$HOME/.config/fish/functions/killport.fish"
  link "$DOTFILES/fish/functions/bigfiles.fish"       "$HOME/.config/fish/functions/bigfiles.fish"
  link "$DOTFILES/fish/functions/dev.fish"            "$HOME/.config/fish/functions/dev.fish"
  link "$DOTFILES/fish/functions/gm.fish"             "$HOME/.config/fish/functions/gm.fish"
  link "$DOTFILES/fish/completions/dev.fish"          "$HOME/.config/fish/completions/dev.fish"
  if [[ "$DRY_RUN" == false ]]; then
    chmod +x "$HOME/.local/bin/killport" 2>/dev/null || true
  fi
}
