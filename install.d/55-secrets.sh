#!/usr/bin/env bash
# =============================================================================
# install.d/55-secrets.sh — Restore keys and logins from EnvPilot
# =============================================================================
# 1. Signs in to EnvPilot and downloads every file in one project to $VAULT_DIR.
# 2. Copies files with a known home (SSH keys, AI proxy and agent configs) into
#    place. The rest, such as Android keystores, stay in $VAULT_DIR.
# 3. Adds the saved MCP servers to Claude Code and signs in to the ones that
#    use a browser login.
#
# The project is picked in EnvPilot's own prompt on first run, so its name is
# not stored in this public repo.

VAULT_DIR="${VAULT_DIR:-$HOME/.local/share/dotfiles/vault}"
VAULT_REPLACE=false

# vault_dest <vault path> → where the file belongs; fails if it has no fixed home
vault_dest() {
  case "$1" in
    ssh/*/*)                             return 1 ;;
    ssh/*)                               echo "$HOME/.ssh/${1#ssh/}" ;;
    apple/*)                             echo "$HOME/Documents/Keys/${1#apple/}" ;;
    android/*/gradle.properties)         echo "$HOME/.gradle/gradle.properties" ;;
    agents/claude/settings.json)         echo "$HOME/.claude/settings.json" ;;
    agents/codex/config.toml)            echo "$HOME/.codex/config.toml" ;;
    agents/t3/settings.json)             echo "$HOME/.t3/userdata/settings.json" ;;
    shell/*)                             echo "$HOME/.config/dotfiles/${1#shell/}" ;;
    ai-proxy/cliproxyapi/*)              echo "$(brew --prefix)/etc/${1##*/}" ;;
    ai-proxy/cli-proxy-api/codex-refresh/*)
      echo "$HOME/.cli-proxy-api/.codex-refresh/${1#ai-proxy/cli-proxy-api/codex-refresh/}" ;;
    ai-proxy/cli-proxy-api/*)            echo "$HOME/.cli-proxy-api/${1#ai-proxy/cli-proxy-api/}" ;;
    ai-proxy/cliproxy-hub/*)             echo "${CODE_DIR:-$HOME/Code}/cliproxy-hub/${1##*/}" ;;
    ai-proxy/commandcode/*)              echo "$HOME/.commandcode/${1#ai-proxy/commandcode/}" ;;
    ai-proxy/opencode/config/*)          echo "$HOME/.config/opencode/${1#ai-proxy/opencode/config/}" ;;
    ai-proxy/opencode/share/*)           echo "$HOME/.local/share/opencode/${1##*/}" ;;
    *)                                   return 1 ;;
  esac
}

# Prints the path of every file in the linked EnvPilot project. Fails when
# EnvPilot can't be reached.
vault_paths() {
  (cd "$VAULT_DIR" && envpilot files list -e development </dev/null 2>/dev/null) |
    awk '/ 0[46]00 / { print $1 }'
}

# vault_get <path> → downloads one file, with retries; prints "ok <path>" or "failed <path>"
vault_get() {
  local try
  for try in 1 2 3; do
    # --force so a re-run picks up newer versions.
    if (cd "$VAULT_DIR" && envpilot files get "$1" -e development --force) </dev/null &>/dev/null; then
      echo "ok $1"
      return 0
    fi
    sleep "$((try * 2))"
  done
  echo "failed $1"
}

# Fetches files one by one, five at a time: `envpilot files pull` fails on a large project.
vault_download() {
  local paths path result total count=0 failed=0
  if ! paths="$(vault_paths)"; then
    error "EnvPilot did not send the list of files"
    ERRORS+=("secrets: could not reach EnvPilot, run ./install.sh --only=secrets")
    return 1
  fi
  if [[ -z "$paths" ]]; then
    # Forget the link, so the next run asks for the project again.
    rm -f "$VAULT_DIR/.envpilot"
    error "That EnvPilot project has no files in development"
    ERRORS+=("secrets: wrong project? Re-run ./install.sh --only=secrets to pick again")
    return 1
  fi

  total="$(wc -l <<<"$paths" | tr -d ' ')"
  info "Downloading $total files..."
  export VAULT_DIR
  export -f vault_get
  # shellcheck disable=SC2016 # $1 is expanded by the bash that xargs starts, not here
  while IFS=' ' read -r result path; do
    count=$((count + 1))
    if [[ "$result" == ok ]]; then
      success "[$count/$total] $path"
    else
      error "[$count/$total] Could not download $path"
      failed=$((failed + 1))
    fi
  done < <(tr '\n' '\0' <<<"$paths" | xargs -0 -n1 -P5 bash -c 'vault_get "$1"' _)

  if ((failed == 0)); then
    VAULT_COMPLETE=true
  else
    ERRORS+=("secrets: $failed files did not download — re-run ./install.sh --only=secrets")
  fi
}

# Asked at the start, and only until the first restore is complete. Fresh tools put
# default configs in place, so a new Mac wants yes. On a Mac already in use, its
# logins can be newer than the saved ones.
ask_vault_replace() {
  [[ -f "$VAULT_DIR/.restored" ]] && return 0
  if prompt "Replace key and login files already on this Mac with the saved ones? (backups are kept)"; then
    VAULT_REPLACE=true
  fi
}

# Copies downloaded files into place. After the first restore, files already on
# this Mac are kept, because a login here can be newer than the saved copy. To
# restore everything again, delete $VAULT_DIR/.restored first.
vault_place() {
  local src rel dst mode placed=0 kept=0
  while IFS= read -r src; do
    rel="${src#"$VAULT_DIR"/}"
    dst="$(vault_dest "$rel")" || continue
    cmp -s "$src" "$dst" && continue
    if [[ -e "$dst" ]]; then
      if [[ "$VAULT_REPLACE" == false ]]; then
        kept=$((kept + 1))
        continue
      fi
    fi
    mode=600
    [[ "$(head -c 2 "$src")" != '#!' ]] || mode=700
    # Copied next to its place first, so a failed copy never costs the old file.
    if mkdir -p "$(dirname "$dst")" && install -m "$mode" "$src" "$dst.part" &&
      { [[ ! -e "$dst" ]] || mv "$dst" "$dst.bak.$(date +%Y%m%d_%H%M%S)"; } && mv "$dst.part" "$dst"; then
      placed=$((placed + 1))
    else
      rm -f "$dst.part"
      error "Could not put $rel in place"
      ERRORS+=("secrets: could not write ${dst/#$HOME/$TILDE}")
      VAULT_COMPLETE=false # or the next run would keep the old file
    fi
  done < <(find "$VAULT_DIR" -type f -not -name .envpilot -not -path "$VAULT_DIR/.gitignore")

  [[ -d "$HOME/.ssh" ]] && chmod 700 "$HOME/.ssh"
  [[ -d "$HOME/.cli-proxy-api" ]] && chmod 700 "$HOME/.cli-proxy-api"
  success "Placed $placed files, kept $kept that differ from the saved copy"
  INSTALLED+=("secrets ($placed files)")
}

# Adds the saved MCP servers to Claude Code. Servers already set up are kept.
restore_mcp_servers() {
  local saved="$VAULT_DIR/agents/claude/mcp-servers.json" cfg="$HOME/.claude.json" tmp
  [[ -f "$saved" ]] || return 0
  [[ -s "$cfg" ]] || (umask 077 && echo '{}' >"$cfg")
  tmp="$(mktemp)"
  if jq --slurpfile saved "$saved" '.mcpServers = $saved[0] + (.mcpServers // {})' "$cfg" >"$tmp" && [[ -s "$tmp" ]]; then
    mv "$tmp" "$cfg"
    success "MCP servers: $(jq -r 'keys | join(", ")' "$saved")"
  else
    rm -f "$tmp"
    error "Could not add MCP servers to $cfg"
    ERRORS+=("MCP servers not restored")
  fi
}

# Saved MCP servers that sign in through the browser: remote, with no token header.
mcp_login_names() {
  jq -r 'to_entries[] | select(.value.url and ((.value.headers // {}) == {})) | .key' \
    "$VAULT_DIR/agents/claude/mcp-servers.json" 2>/dev/null
}

# Runs last (see install.sh), because every sign-in waits for the user.
sign_in_mcp_servers() {
  local names name
  heading "MCP server sign-ins"
  if [[ "$DRY_RUN" == true ]]; then
    dry "claude mcp login for each saved server that uses the browser"
    return 0
  fi
  names="$(mcp_login_names)"

  if ! has_tty; then
    warn "MCP servers still need sign-in: re-run ./install.sh --only=secrets in a terminal"
    return 0
  fi

  if [[ -n "$names" ]] && command -v claude &>/dev/null &&
    prompt "Sign in to these MCP servers now: ${names//$'\n'/, }?"; then
    trap : INT # Ctrl+C skips one sign-in, not the rest
    for name in $names; do
      claude mcp login "$name" || warn "$name: not signed in. Later: claude mcp login $name"
      reset_tty
    done
  fi

  # OpenCode reads its EnvPilot key from the Keychain (see zsh/.zshenv).
  if ! security find-generic-password -s envpilot-mcp-api-key -a "$USER" &>/dev/null &&
    prompt "Add an EnvPilot API key for OpenCode? (create one in the EnvPilot dashboard first)"; then
    # A bare -w makes `security` ask for the key, so it never shows up in `ps`.
    security add-generic-password -s envpilot-mcp-api-key -a "$USER" -w ||
      warn "EnvPilot API key not saved"
  fi
}

# Signs in to EnvPilot and picks the project. Does nothing when both are done.
link_envpilot() {
  if ! command -v envpilot &>/dev/null; then
    error "envpilot not found. Run the homebrew module first."
    return 1
  fi

  # Skipped or failed at the start, and nobody is here now.
  if [[ "${SIGN_INS_DONE:-false}" == true ]] &&
    { [[ ! -f "$VAULT_DIR/.envpilot" ]] || ! envpilot whoami &>/dev/null; }; then
    warn "Skipped: EnvPilot was not signed in at the start"
    return 1
  fi

  if ! envpilot whoami &>/dev/null; then
    envpilot login || return 1
  fi

  (umask 077 && mkdir -p "$VAULT_DIR")
  chmod 700 "$VAULT_DIR"
  if [[ ! -f "$VAULT_DIR/.envpilot" ]]; then
    info "Pick the project that holds your keys, with environment: development"
    (cd "$VAULT_DIR" && envpilot init) || return 1
  fi
}

module_secrets() {
  heading "Keys and logins (EnvPilot)"

  if [[ "$DRY_RUN" == true ]]; then
    dry "envpilot login, download the project to $VAULT_DIR, copy files into place"
    return 0
  fi
  link_envpilot || {
    ERRORS+=("secrets: keys and logins not restored. Sign in to EnvPilot and pick the project: ./install.sh --only=secrets")
    return 0
  }

  vault_download || return 0
  vault_place
  [[ "${VAULT_COMPLETE:-false}" == true ]] && touch "$VAULT_DIR/.restored"
  restore_mcp_servers

  # cliproxy-hub reads its keys from .env; they are stored as variables.
  local hub="${CODE_DIR:-$HOME/Code}/cliproxy-hub"
  if [[ -d "$hub" && ! -e "$hub/.env" ]]; then
    (cd "$VAULT_DIR" && envpilot pull -e development -f "$hub/.env" --force) </dev/null &>/dev/null &&
      chmod 600 "$hub/.env" && success "Wrote cliproxy-hub/.env"
  fi

  # The proxy starts with a default config when installed; restart it on the real one.
  if brew list cliproxyapi &>/dev/null; then
    brew services restart cliproxyapi >/dev/null && success "cliproxyapi restarted"
  fi
  info "Files without a fixed home (Android keystores, …) are in ${VAULT_DIR/#$HOME/~}"
}
