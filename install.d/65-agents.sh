#!/usr/bin/env bash
# =============================================================================
# install.d/65-agents.sh — Point every AI agent at the shared loadout repo
# =============================================================================
# Clones the private loadout repo (skills and AGENTS.md) and links it into each
# agent's config folder, checks the links, then starts loadout's background
# process, which links new skills by itself and comes back at every login.

module_agents() {
  heading "AI agents (loadout)"
  local code="${CODE_DIR:-$HOME/Code}" tool
  local repo="$code/loadout"

  if [[ "$DRY_RUN" == true ]]; then
    dry "clone loadout to $repo, link skills and AGENTS.md into each agent"
    return 0
  fi

  if [[ ! -d "$repo/.git" ]]; then
    if ensure_gh && mkdir -p "$code" && gh repo clone rafay99-epic/loadout "$repo" -- --quiet; then
      INSTALLED+=("loadout")
    else
      error "Could not clone loadout (is gh signed in?)"
      ERRORS+=("loadout not cloned: run gh auth login, then ./install.sh --only=agents")
      return 0
    fi
  fi

  "$repo/bin/loadout" link || ERRORS+=("loadout link failed")
  for tool in .claude .codex .cursor .opencode .commandcode .agents; do
    link "$HOME/.loadout" "$HOME/$tool/skills"
    link "$repo/AGENTS.md" "$HOME/$tool/AGENTS.md"
  done
  link "$repo/AGENTS.md" "$HOME/.claude/CLAUDE.md"
  link "$repo/AGENTS.md" "$HOME/.commandcode/CLAUDE.md"
  link "$repo/AGENTS.md" "$HOME/AGENTS.md"
  # Before `watch`, which rebuilds the links in the background.
  "$repo/bin/loadout" doctor || ERRORS+=("loadout: some links are wrong, run: loadout doctor")
  "$repo/bin/loadout" watch || ERRORS+=("loadout watcher failed to start")
}
