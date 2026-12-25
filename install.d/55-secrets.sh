#!/usr/bin/env bash
# =============================================================================
# install.d/55-secrets.sh — Restore keys and logins from EnvPilot
# =============================================================================
# Downloads every file in an EnvPilot project into $VAULT_DIR, then copies the
# ones with a known home (SSH keys, AI proxy logins, …) into place. Files with
# no fixed home, such as Android keystores, stay in $VAULT_DIR.
#
# The project is picked in EnvPilot's own prompt on first run, so its name is
# not stored in this public repo.

VAULT_DIR="${VAULT_DIR:-$HOME/.local/share/dotfiles/vault}"

# vault_dest <vault path> → where the file belongs; fails if it has no fixed home
vault_dest() {
  case "$1" in
    ssh/*/*)                             return 1 ;;
    ssh/*)                               echo "$HOME/.ssh/${1#ssh/}" ;;
    apple/*)                             echo "$HOME/Documents/Keys/${1#apple/}" ;;
    android/*/gradle.properties)         echo "$HOME/.gradle/gradle.properties" ;;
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

# Prints the path of every file in the linked EnvPilot project.
vault_paths() {
  (cd "$VAULT_DIR" && envpilot files list -e development </dev/null 2>/dev/null) |
    awk '/ 0[46]00 / { print $1 }'
}

# Fetches files one at a time: `envpilot files pull` fails on a large project.
vault_download() {
  local paths path try failed=0
  paths="$(vault_paths)"
  if [[ -z "$paths" ]]; then
    error "EnvPilot returned no files"
    ERRORS+=("secrets: no files in the EnvPilot project")
    return 1
  fi

  info "Downloading $(wc -l <<<"$paths" | tr -d ' ') files (about two minutes)..."
  while IFS= read -r path; do
    for try in 1 2 3; do
      # --force so a re-run picks up newer versions.
      (cd "$VAULT_DIR" && envpilot files get "$path" -e development --force) </dev/null &>/dev/null && break
      if ((try == 3)); then
        error "Could not download $path"
        failed=$((failed + 1))
      fi
      sleep "$((try * 2))"
    done
  done <<<"$paths"

  if ((failed > 0)); then
    ERRORS+=("secrets: $failed files did not download — re-run ./install.sh --only=secrets")
  fi
}

# Copies downloaded files into place. A different existing file is backed up first.
vault_place() {
  local src rel dst placed=0
  while IFS= read -r src; do
    rel="${src#"$VAULT_DIR"/}"
    dst="$(vault_dest "$rel")" || continue
    cmp -s "$src" "$dst" && continue
    mkdir -p "$(dirname "$dst")"
    [[ -e "$dst" ]] && mv "$dst" "$dst.bak.$(date +%Y%m%d_%H%M%S)"
    cp "$src" "$dst"
    if [[ "$(head -c 2 "$src")" == '#!' ]]; then chmod 700 "$dst"; else chmod 600 "$dst"; fi
    placed=$((placed + 1))
  done < <(find "$VAULT_DIR" -type f -not -name .envpilot -not -path "$VAULT_DIR/.gitignore")

  [[ -d "$HOME/.ssh" ]] && chmod 700 "$HOME/.ssh"
  [[ -d "$HOME/.cli-proxy-api" ]] && chmod 700 "$HOME/.cli-proxy-api"
  success "Placed $placed files"
  INSTALLED+=("secrets ($placed files)")
}

module_secrets() {
  heading "Keys and logins (EnvPilot)"

  if [[ "$DRY_RUN" == true ]]; then
    dry "envpilot login, download the project to $VAULT_DIR, copy files into place"
    return 0
  fi
  if ! command -v envpilot &>/dev/null; then
    error "envpilot not found. Run the homebrew module first."
    ERRORS+=("secrets: envpilot missing")
    return 0
  fi

  if ! envpilot whoami &>/dev/null; then
    envpilot login || {
      ERRORS+=("secrets: EnvPilot login failed")
      return 0
    }
  fi

  (umask 077 && mkdir -p "$VAULT_DIR")
  chmod 700 "$VAULT_DIR"
  if [[ ! -f "$VAULT_DIR/.envpilot" ]]; then
    info "Pick the project that holds your keys, with environment: development"
    (cd "$VAULT_DIR" && envpilot init </dev/tty) || {
      ERRORS+=("secrets: no EnvPilot project linked")
      return 0
    }
  fi

  vault_download || return 0
  vault_place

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
