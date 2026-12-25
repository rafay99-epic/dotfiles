#!/usr/bin/env bash
# =============================================================================
# install.d/80-macos.sh — macOS Preferences via `defaults write`
# =============================================================================
# Y/N prompts for Dock, Finder, Trackpad, Screenshots, Mission Control, Menu Bar
# Clock and Battery percentage.
#
# Process restarts (Dock, Finder, SystemUIServer) happen at the end based on
# which tweaks actually changed.

# Apps pinned to the Dock, left to right. Ones that aren't installed are skipped.
DOCK_APPS=(
  "Google Chrome"
  "T3 Code (Nightly)"
  "Ghostty"
  "Visual Studio Code"
  "Grok Build"
  "WebStorm"
  "CLion"
  "Xcode"
  "Android Studio"
  "GitHub Desktop"
  "Docker"
  "Bruno"
  "SQLPilot"
)

# pin_dock_apps → replaces the Dock's pinned apps with DOCK_APPS.
# Saves the old Dock settings first, and changes nothing if that fails.
pin_dock_apps() {
  local name app backup tiles=()
  for name in "${DOCK_APPS[@]}"; do
    app="/Applications/$name.app"
    if [[ -d "$app" ]]; then
      tiles+=("<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict><key>tile-type</key><string>file-tile</string></dict>")
    else
      warn "Not installed, skipping in Dock: $name"
    fi
  done
  if ((${#tiles[@]} == 0)); then
    warn "None of the Dock apps are installed, leaving the Dock alone"
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    dry "defaults write com.apple.dock persistent-apps (${#tiles[@]} apps)"
    return 0
  fi

  backup="$HOME/dock-settings-backup-$(date +%Y%m%d_%H%M%S).plist"
  if ! defaults export com.apple.dock "$backup"; then
    error "Could not back up the Dock, leaving it alone"
    ERRORS+=("macos: Dock apps not pinned, backup failed")
    return 0
  fi
  defaults write com.apple.dock persistent-apps -array "${tiles[@]}"
  NEEDS_DOCK_RESTART=true
  success "Dock: pinned ${#tiles[@]} apps (old Dock saved to ${backup/#$HOME/~})"
  INSTALLED+=("macos: dock apps")
}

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
  if prompt "Auto-hide the Dock with no delay, a fast animation and no recent apps?"; then
    if [[ "$DRY_RUN" == false ]]; then
      defaults write com.apple.dock autohide -bool true
      defaults write com.apple.dock autohide-delay -float 0
      # Slide animation length in seconds (0 = instant)
      defaults write com.apple.dock autohide-time-modifier -float 0.15
      defaults write com.apple.dock show-recents -bool false
      success "Dock: auto-hide on, no delay, fast animation, no recent apps"
      INSTALLED+=("macos: fast dock auto-hide")
    else
      dry "defaults write com.apple.dock autohide/autohide-delay/autohide-time-modifier/show-recents"
    fi
    NEEDS_DOCK_RESTART=true
  fi

  if prompt "Pin dev apps to the Dock (replaces the apps pinned now)?"; then
    pin_dock_apps
  fi

  if prompt "Lock the Mac with Cmd + the top-right corner?"; then
    if [[ "$DRY_RUN" == false ]]; then
      # 13 = Lock Screen, 1048576 = only while Cmd is held
      defaults write com.apple.dock wvous-tr-corner -int 13
      defaults write com.apple.dock wvous-tr-modifier -int 1048576
      success "Hot corner: Cmd + top-right locks the screen"
      INSTALLED+=("macos: lock hot corner")
    else
      dry "defaults write com.apple.dock wvous-tr-corner/wvous-tr-modifier"
    fi
    NEEDS_DOCK_RESTART=true
  fi

  # ── Finder ──────────────────────────────────────────────────────────────
  if prompt "Apply Finder tweaks (path bar, status bar, hidden files, list view, open to home, no sidebar tags, folders first, extensions, no .DS_Store on external drives)?"; then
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
      # Hide the Tags section in the sidebar
      defaults write com.apple.finder ShowRecentTags -bool false
      defaults write com.apple.finder _FXSortFoldersFirst -bool true
      # Search the current folder by default (SCcf), not the whole Mac
      defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"
      defaults write NSGlobalDomain AppleShowAllExtensions -bool true
      # No .DS_Store files on network or USB drives
      defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
      defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true
      success "Finder: path bar, status bar, hidden files, full path, list view, home folder, no tags, folders first, extensions"
      INSTALLED+=("macos: finder tweaks")
    else
      dry "defaults write com.apple.finder ShowPathbar/ShowStatusBar/AppleShowAllFiles/FXShowPosixPathInTitle/FXPreferredViewStyle/NewWindowTarget/ShowRecentTags/_FXSortFoldersFirst/FXDefaultSearchScope"
      dry "defaults write NSGlobalDomain AppleShowAllExtensions"
      dry "defaults write com.apple.desktopservices DSDontWriteNetworkStores/DSDontWriteUSBStores"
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

  # ── Menu Bar Icons ──────────────────────────────────────────────────────
  if prompt "Hide the Rectangle and keyboard input icons in the menu bar?"; then
    if [[ "$DRY_RUN" == false ]]; then
      # Rectangle reads this at launch. Open the app again to reach its settings.
      defaults write com.knollsoft.Rectangle hideMenubarIcon -bool true
      defaults write com.apple.TextInputMenu visible -bool false
      defaults write com.apple.TextInputMenuAgent "NSStatusItem VisibleCC Item-0" -bool false
      # These draw the menu bar and only pick up changes on restart. macOS reopens them.
      killall TextInputMenuAgent MenuBarAgent ControlCenter 2>/dev/null || true
      success "Menu bar: Rectangle and keyboard input icons hidden (restart Rectangle if it is open)"
      INSTALLED+=("macos: fewer menu bar icons")
    else
      dry "defaults write com.knollsoft.Rectangle hideMenubarIcon"
      dry "defaults write com.apple.TextInputMenu visible"
      dry "defaults write com.apple.TextInputMenuAgent NSStatusItem VisibleCC Item-0"
    fi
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
  echo -e "  ${YELLOW}The following tweaks must be set manually:${RESET}"
  echo ""
  echo -e "    ${BOLD}Finder${RESET}"
  echo -e "      • Remove Recents → right-click it in the sidebar → Remove from Sidebar"
  echo ""
  echo -e "    ${BOLD}Menu Bar${RESET}"
  echo -e "      • Hide Bitwarden, Shottr and EasyCLIProxyAPI → System Settings → Menu Bar → turn each one off, then reopen the app"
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
