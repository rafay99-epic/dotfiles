#!/usr/bin/env bash
# =============================================================================
# install.d/15-signin.sh — Everything that waits for you, asked up front
# =============================================================================
# After this the install runs alone. Only the MCP sign-ins wait, at the very end.

# needs_app_store → true when this run still has App Store apps to install
needs_app_store() {
  { should_run apps && [[ ! -d "$APPS_DIR/TestFlight.app" || ! -d "$APPS_DIR/CleanMyKeyboard.app" ]]; } ||
    { should_run mobile && ! has_xcode && [[ ! -d "$APPS_DIR/Xcode.app" ]]; }
}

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

  # First, before anything is installed. Signing in is up to the user, and
  # waiting for it would only look like the install is stuck.
  if needs_app_store && ! apple_signed_in; then
    local command="${DOTFILES/#$HOME/$TILDE}/install.sh"
    open -a "App Store" || true
    echo ""
    warn "${BOLD}You are not signed in to your Apple account.${RESET}"
    echo "     Xcode, TestFlight and CleanMyKeyboard come from the App Store, which needs it."
    echo ""
    echo "     1. Sign in, in the App Store window that just opened."
    echo "     2. Run this again, it continues from here: ${BOLD}$command${RESET}"
    echo ""
    echo "     To set up everything except apps and mobile without it:"
    echo "     $command --only=homebrew,secrets,symlinks,shells,editors,agents,macos"
    exit 1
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
