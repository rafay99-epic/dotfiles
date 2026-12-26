#!/usr/bin/env bash
# =============================================================================
# install.d/15-signin.sh — Everything that waits for you, asked up front
# =============================================================================
# After this the install runs alone. Only the MCP sign-ins wait, at the very end.

module_signin() {
  heading "Passwords and sign-ins"
  if [[ "$DRY_RUN" == true ]]; then
    dry "ask for the Mac password, GitHub, EnvPilot and App Store sign-ins"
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
  if should_run homebrew || should_run apps || should_run mobile || should_run macos; then
    keep_sudo
  fi

  # A failure here is not final: each module checks again and reports it.
  if should_run apps || should_run agents; then ensure_gh || true; fi
  if should_run secrets && link_envpilot; then ask_vault_replace; fi

  if { should_run apps && [[ ! -d "$APPS_DIR/TestFlight.app" || ! -d "$APPS_DIR/CleanMyKeyboard.app" ]]; } ||
    { should_run mobile && ! has_xcode && [[ ! -d "$APPS_DIR/Xcode.app" ]]; }; then
    open -a "App Store" || true
    echo -en "\n  ${BOLD}${BLUE}?${RESET}  ${BOLD}Sign in to the App Store (it is open now), then press Enter...${RESET} "
    read -r </dev/tty || true
  fi
  success "That was the last question for a while, you can walk away"
}
