#!/usr/bin/env bash
# =============================================================================
# install.d/15-signin.sh — Everything that waits for you, asked up front
# =============================================================================
# Not in the picker: it only asks for what the selected modules need. After it,
# the install runs alone until the MCP and Time Machine steps at the very end.

module_signin() {
  should_run homebrew || should_run apps || should_run secrets ||
    should_run mobile || should_run agents || should_run launchd || return 0

  heading "Passwords and sign-ins"
  if [[ "$DRY_RUN" == true ]]; then
    dry "ask for the Mac password, GitHub, EnvPilot and App Store sign-ins the selected modules need"
    return 0
  fi
  if ! has_tty; then
    info "No terminal to ask in, skipping"
    return 0
  fi

  if should_run homebrew; then
    install_homebrew
    info "First the sign-in tools and the apps that need your password..."
    brew_early
  fi
  # After Homebrew, which asks by itself and forgets the password afterwards.
  if should_run homebrew || should_run apps || should_run mobile ||
    { should_run launchd && is_truthy "${HAS_TIMEMACHINE_NAS:-false}"; }; then
    keep_sudo
  fi

  # A failure here is not final: each module checks again and reports it.
  if should_run apps || should_run agents; then ensure_gh || true; fi
  if should_run secrets; then link_envpilot || true; fi

  if { should_run apps && [[ ! -d "$APPS_DIR/TestFlight.app" || ! -d "$APPS_DIR/CleanMyKeyboard.app" ]]; } ||
    { should_run mobile && ! has_xcode && [[ ! -d "$APPS_DIR/Xcode.app" ]]; }; then
    open -a "App Store" || true
    echo -en "\n  ${BOLD}${BLUE}?${RESET}  ${BOLD}Sign in to the App Store (it is open now), then press Enter...${RESET} "
    read -r </dev/tty || true
  fi

  if [[ "$YES_ALL" == false ]] && { should_run secrets || should_run mobile || should_run macos; } &&
    prompt "Say yes to all later questions, so you can walk away? (replaces your Dock apps and any saved key files, with backups)"; then
    YES_ALL=true
  fi
}
