#!/usr/bin/env bash
# =============================================================================
# install.d/80-macos.sh — macOS Preferences via `defaults write`
# =============================================================================
# Y/N prompts for Dock, Finder, Trackpad, Screenshots, Mission Control, Menu Bar
# Clock and Battery percentage.
#
# Process restarts (Dock, Finder, SystemUIServer) happen at the end based on
# which tweaks actually changed.

module_macos() {
  heading "macOS Preferences"

  # ── Optional tweaks (user picks) ──────────────────────────────────────────
  echo ""
  echo -e "  ${CYAN}Optional system tweaks:${RESET}"
  echo ""

  # Track changes that need specific process restarts
  NEEDS_DOCK_RESTART=false
  NEEDS_FINDER_RESTART=false
  NEEDS_SYSTEMUI_RESTART=false

  # ── Dock ────────────────────────────────────────────────────────────────
  if prompt "Remove Dock auto-hide delay (instant Dock appear/disappear)?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.dock autohide-delay -float 0
      success "Dock auto-hide delay removed"
      INSTALLED+=("macos: no dock delay")
    else
      dry "defaults write com.apple.dock autohide-delay -float 0"
    fi
    NEEDS_DOCK_RESTART=true
  fi

  # ── Finder ──────────────────────────────────────────────────────────────
  if prompt "Apply Finder tweaks (path bar, status bar, hidden files, list view, open to home)?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.finder ShowPathbar -bool true
      defaults write com.apple.finder ShowStatusBar -bool true
      defaults write com.apple.finder AppleShowAllFiles -bool true
      defaults write com.apple.finder _FXShowPosixPathInTitle -bool true
      # Default view → list (Nlsv=list, icnv=icon, clmv=column, glyv=gallery)
      defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"
      # New windows open to home folder (PfHm=home, PfDe=desktop, PfLo=custom path)
      defaults write com.apple.finder NewWindowTarget -string "PfHm"
      defaults write com.apple.finder NewWindowTargetPath -string "file://$HOME/"
      success "Finder: path bar, status bar, hidden files, full path, list view, home folder"
      INSTALLED+=("macos: finder tweaks")
    else
      dry "defaults write com.apple.finder ShowPathbar/ShowStatusBar/AppleShowAllFiles/FXShowPosixPathInTitle/FXPreferredViewStyle/NewWindowTarget"
    fi
    NEEDS_FINDER_RESTART=true
  fi

  # ── Trackpad ────────────────────────────────────────────────────────────
  if prompt "Enable tap-to-click on trackpad?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
      defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
      defaults write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
      success "Trackpad tap-to-click enabled"
      INSTALLED+=("macos: tap to click")
    else
      dry "defaults write trackpad Clicking -bool true"
    fi
  fi

  # ── Screenshots ─────────────────────────────────────────────────────────
  if prompt "Configure screenshots (PNG, no shadow, save to ~/Pictures/Screenshots)?"; then
    SCREENSHOT_DIR="$HOME/Pictures/Screenshots"
    if [[ "$DRY_RUN" == false ]]; then
      mkdir -p "$SCREENSHOT_DIR"
      defaults write com.apple.screencapture location -string "$SCREENSHOT_DIR"
      defaults write com.apple.screencapture type -string png
      defaults write com.apple.screencapture disable-shadow -bool true
      success "Screenshots: PNG format, no shadow, saved to ~/Pictures/Screenshots"
      INSTALLED+=("macos: screenshot config")
    else
      dry "mkdir -p $SCREENSHOT_DIR"
      dry "defaults write com.apple.screencapture location/type/disable-shadow"
    fi
    NEEDS_SYSTEMUI_RESTART=true
  fi

  # ── Mission Control ─────────────────────────────────────────────────────
  if prompt "Prevent Mission Control from auto-rearranging Spaces?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.dock mru-spaces -bool false
      success "Mission Control: Spaces will not auto-rearrange"
      INSTALLED+=("macos: fixed spaces order")
    else
      dry "defaults write com.apple.dock mru-spaces -bool false"
    fi
    NEEDS_DOCK_RESTART=true
  fi

  # ── Menu Bar Clock ──────────────────────────────────────────────────────
  if prompt "Show seconds in menu bar clock?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.menuextra.clock ShowSeconds -bool true
      success "Menu bar clock: seconds enabled"
      INSTALLED+=("macos: clock seconds")
    else
      dry "defaults write com.apple.menuextra.clock ShowSeconds -bool true"
    fi
    NEEDS_SYSTEMUI_RESTART=true
  fi

  # ── Battery ─────────────────────────────────────────────────────────────
  if prompt "Show battery percentage in menu bar?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.controlcenter BatteryShowPercentage -bool true
      success "Battery percentage visible in menu bar"
      INSTALLED+=("macos: battery percentage")
    else
      dry "defaults write com.apple.controlcenter BatteryShowPercentage -bool true"
    fi
    NEEDS_SYSTEMUI_RESTART=true
  fi

  # ── Manual tweaks reminder ──────────────────────────────────────────────
  # These settings cannot be scripted via defaults write / pmset — GUI only.
  echo ""
  echo -e "  ${YELLOW}The following tweaks must be set manually in System Settings:${RESET}"
  echo ""
  echo -e "    ${BOLD}Displays${RESET}"
  echo -e "      • Disable True Tone → Displays → uncheck True Tone"
  echo ""
  echo -e "    ${BOLD}Keyboard${RESET}"
  echo -e "      • Adjust keyboard brightness in low light → Keyboard → toggle on"
  echo -e "      • Turn keyboard backlight off after inactivity → Keyboard → set to 15 seconds"
  echo ""
  echo -e "    ${BOLD}Battery${RESET}"
  echo -e "      • Optimize video streaming while on battery → Battery → toggle on"
  echo ""

  # ── Restart affected processes ──────────────────────────────────────────
  if [[ "$DRY_RUN" == false ]]; then
    if [[ "$NEEDS_DOCK_RESTART" == true ]]; then
      killall Dock 2>/dev/null || true
      info "Dock restarted"
    fi
    if [[ "$NEEDS_FINDER_RESTART" == true ]]; then
      killall Finder 2>/dev/null || true
      info "Finder restarted"
    fi
    if [[ "$NEEDS_SYSTEMUI_RESTART" == true ]]; then
      killall SystemUIServer 2>/dev/null || true
      info "SystemUIServer restarted"
    fi
  fi
}
