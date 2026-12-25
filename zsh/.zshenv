[[ -r "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# Envpilot MCP clients use the production API key from macOS Keychain.
if [[ -x /usr/bin/security ]]; then
  _envpilot_mcp_key="$(/usr/bin/security find-generic-password -s envpilot-mcp-api-key -a "$USER" -w 2>/dev/null)"
  if [[ -n "$_envpilot_mcp_key" ]]; then
    export ENVPILOT_API_KEY="$_envpilot_mcp_key"
  fi
  unset _envpilot_mcp_key
fi

# Homebrew + ~/.local/bin on every zsh, not just login shells, so agent
# shells (Claude Code, Codex, T3 subagents) always find gh, bat, adb, etc.
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$HOME/.local/bin:$PATH"
typeset -U path   # drop duplicate PATH entries

# Agent shells: unmatched globs pass through like bash instead of erroring.
[[ -n $CLAUDECODE ]] && setopt no_nomatch

# --- fvx ---
export PATH="$HOME/.fvx/shims":"$PATH"
# --- end fvx ---
