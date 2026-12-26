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
    SIGN_INS_DONE=true
    return 0
  fi

  if should_run homebrew; then
    install_homebrew
    info "First the sign-in tools..."
    brew_tagged signin
  fi

  # A sign-in you skip is not asked again later. The parts that need it report it.
  info "Ctrl+C skips a sign-in"
  trap : INT # it stops the sign-in, not this script
  if should_run apps || should_run agents; then ensure_gh || true; fi
  if should_run secrets && link_envpilot; then ask_vault_replace; fi
  reset_tty

  if { should_run apps && [[ ! -d "$APPS_DIR/TestFlight.app" || ! -d "$APPS_DIR/CleanMyKeyboard.app" ]]; } ||
    { should_run mobile && ! has_xcode && [[ ! -d "$APPS_DIR/Xcode.app" ]]; }; then
    open -a "App Store" || true
    echo -en "\n  ${BOLD}${BLUE}?${RESET}  ${BOLD}Sign in to the App Store (it is open now), then press Enter...${RESET} "
    read -r </dev/tty || true
  fi
  trap - INT

  # Last, because Tailscale opens itself and its windows would cover the sign-ins.
  if should_run homebrew; then
    info "Now the apps that need your Mac password. It asks once they are downloaded..."
    brew_tagged password
  fi
  # After Homebrew, which asks by itself and forgets the password afterwards.
  if should_run homebrew || should_run apps || should_run mobile || should_run macos; then
    keep_sudo
  fi
  # shellcheck disable=SC2034 # read by ensure_gh and link_envpilot in other files
  SIGN_INS_DONE=true
  success "That was the last question for a while, you can walk away"
}
