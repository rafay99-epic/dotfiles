#!/usr/bin/env bash
# =============================================================================
# install.d/62-editors.sh — Settings, keys and extensions for VS Code and Cursor
# =============================================================================
# Both editors get the same files from vscode/. Cursor's app is called Grok Build
# now, but its command and settings folder are still named after Cursor.
#
# VS Code's own extensions come from the Brewfile. Cursor gets the same list here.

# Extensions that Cursor's own store doesn't have.
NOT_FOR_CURSOR="tal7aouy.icons"

module_editors() {
  heading "VS Code and Cursor"
  local support="$HOME/Library/Application Support"
  editor_settings "VS Code" "$support/Code/User/settings.json" .
  # Without the icon theme it doesn't have.
  editor_settings Cursor "$support/Cursor/User/settings.json" 'del(."workbench.iconTheme")'
  link "$DOTFILES/vscode/keybindings.json" "$support/Code/User/keybindings.json"
  link "$DOTFILES/vscode/keybindings.json" "$support/Cursor/User/keybindings.json"
  cursor_extensions
}

# editor_settings <editor> <settings.json> <jq filter for our settings>
# Merges vscode/settings.json into the file. Not a link: editors and extensions
# save private things in there, such as database connections, and this repo is
# public. Settings that are only in the file stay.
editor_settings() {
  local name="$1" file="$2" ours tmp
  if [[ "$DRY_RUN" == true ]]; then
    dry "merge vscode/settings.json into the settings of $name"
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  tmp="$(mktemp)"
  ours="$(jq "$3" "$DOTFILES/vscode/settings.json")"
  if [[ ! -s "$file" ]]; then
    echo "$ours" >"$tmp"
  elif ! jq --argjson ours "$ours" '. * $ours' "$file" >"$tmp" 2>/dev/null; then
    # Comments are allowed in this file, but jq can't read them.
    warn "$name: the old settings have comments, so they were replaced (a backup is next to them)"
    echo "$ours" >"$tmp"
  fi

  if cmp -s "$tmp" "$file"; then
    success "$name: settings are up to date"
    SKIPPED+=("$name settings")
  elif { [[ ! -s "$file" ]] || cp "$file" "$file.bak.$(date +%Y%m%d_%H%M%S)"; } && cat "$tmp" >"$file"; then
    success "$name: settings and Tokyo Night theme"
    INSTALLED+=("$name settings")
  else
    error "$name: could not write the settings"
    ERRORS+=("editors: could not write $file")
  fi
  rm -f "$tmp"
}

# missing_extensions → the Brewfile's extensions that Cursor doesn't have
missing_extensions() {
  sed -nE 's/^vscode +"([^"]+)".*/\1/p' "$DOTFILES/Brewfile" |
    grep -vixF -f <(cursor --list-extensions 2>/dev/null; echo "$NOT_FOR_CURSOR")
}

cursor_extensions() {
  local name missing args=()
  if [[ "$DRY_RUN" == true ]]; then
    dry "install the Brewfile's VS Code extensions in Cursor"
    return 0
  fi
  if ! command -v cursor &>/dev/null; then
    error "Cursor is not installed"
    ERRORS+=("editors: Cursor is missing, run ./install.sh --only=homebrew,editors")
    return 0
  fi
  while IFS= read -r name; do args+=(--install-extension "$name"); done < <(missing_extensions)
  if ((${#args[@]} == 0)); then
    success "Cursor: extensions are up to date"
    SKIPPED+=("Cursor extensions")
    return 0
  fi

  info "Installing $((${#args[@]} / 2)) extensions in Cursor..."
  cursor "${args[@]}" &>/dev/null
  # Its exit code doesn't say which one failed, so look again.
  missing="$(missing_extensions | tr '\n' ' ')"
  if [[ -z "$missing" ]]; then
    success "Cursor: extensions"
    INSTALLED+=("Cursor extensions")
  else
    error "Cursor: could not install $missing"
    ERRORS+=("editors: Cursor extensions missing: $missing")
  fi
}
