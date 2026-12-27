#!/usr/bin/env bash
# =============================================================================
# install.d/80-macos.sh — macOS Preferences via `defaults write`
# =============================================================================
# Applies every setting without asking. To drop one, delete its lines here.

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

# pref <defaults arguments> → `defaults`, and remembers a setting that failed
# applied <text> → ends a group of them: success, or an error naming those
PREF_FAILED=""
pref() {
  defaults "$@" && return 0
  [[ "$1" != -currentHost ]] || shift
  PREF_FAILED+=" $3"
}
applied() {
  if [[ -z "$PREF_FAILED" ]]; then
    success "$1"
  else
    error "Could not set:$PREF_FAILED"
    ERRORS+=("macos: could not set$PREF_FAILED")
    PREF_FAILED=""
  fi
}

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
  backup="$HOME/dock-settings-backup-$(date +%Y%m%d_%H%M%S).plist"
  if ! defaults export com.apple.dock "$backup"; then
    error "Could not back up the Dock, leaving it alone"
    ERRORS+=("macos: Dock apps not pinned, backup failed")
    return 0
  fi
  pref write com.apple.dock persistent-apps -array "${tiles[@]}"
  applied "Dock: pinned ${#tiles[@]} apps (old Dock saved to ${backup/#$HOME/~})"
}

# Every Spotlight category except apps (System.applications).
SPOTLIGHT_OFF=(
  Custom.relatedContents System.files System.folders System.iphoneApps System.menuItems
  com.apple.AppStore com.apple.iBooksX com.apple.calculator com.apple.iCal
  com.apple.AddressBook com.apple.Dictionary com.apple.games com.apple.mail
  com.apple.MobileSMS com.apple.Music com.apple.Notes com.apple.mobilephone
  com.apple.Photos com.apple.podcasts com.apple.reminders com.apple.Safari
  com.apple.shortcuts com.apple.systempreferences com.apple.tips com.apple.VoiceMemos
)

# true_tone_off → turns True Tone off through the private CoreBrightness
# framework, because no `defaults` key exists. Fails if it is still on after.
true_tone_off() {
  local state
  state="$(osascript -l JavaScript -e '
    ObjC.import("Foundation");
    $.NSBundle.bundleWithPath("/System/Library/PrivateFrameworks/CoreBrightness.framework").load;
    const client = $.NSClassFromString("CBTrueToneClient").alloc.init;
    if (client.enabled) client.setEnabled(false);
    client.enabled' 2>/dev/null)" && [[ "$state" == false ]]
}

# set_mac_name → the name on the network, in AirDrop and in the terminal
set_mac_name() {
  local host
  # The network name only allows letters, digits and dashes.
  host="$(printf '%s' "$COMPUTER_NAME" | LC_ALL=C tr -cs 'A-Za-z0-9' '-')"
  host="${host#-}"
  host="${host%-}"
  if [[ "$(scutil --get ComputerName 2>/dev/null)" == "$COMPUTER_NAME" &&
    "$(scutil --get LocalHostName 2>/dev/null)" == "$host" ]]; then
    success "Mac name: $COMPUTER_NAME"
  elif [[ -n "$host" ]] && sudo scutil --set ComputerName "$COMPUTER_NAME" &&
    sudo scutil --set LocalHostName "$host"; then
    success "Mac name: $COMPUTER_NAME ($host.local)"
  else
    error "Could not name this Mac \"$COMPUTER_NAME\""
    ERRORS+=("macos: Mac name not set, change it in System Settings → General → About")
  fi
}

firewall_on() {
  local firewall=/usr/libexec/ApplicationFirewall/socketfilterfw
  [[ "$("$firewall" --getglobalstate)" == *enabled* ]] || sudo "$firewall" --setglobalstate on >/dev/null
  if [[ "$("$firewall" --getglobalstate)" == *enabled* ]]; then
    success "Firewall: on"
  else
    error "The firewall is still off"
    ERRORS+=("macos: firewall is off, turn it on in System Settings → Network → Firewall")
  fi
}

# Tap to click, three fingers up for Mission Control, four fingers down for the
# windows of the current app. The settings are per finger count, not per
# direction, so three down and four up work too. macOS can't use three fingers
# for both dragging and swiping, so three-finger drag is off.
set_trackpad() {
  local domain
  # The built-in trackpad, then a Bluetooth one.
  for domain in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
    pref write "$domain" Clicking -bool true
    pref write "$domain" TrackpadThreeFingerDrag -bool false
    pref write "$domain" TrackpadThreeFingerVertSwipeGesture -int 2
    pref write "$domain" TrackpadFourFingerVertSwipeGesture -int 2
  done
  pref write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
  pref -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
  pref -currentHost write NSGlobalDomain com.apple.trackpad.threeFingerDragGesture -bool false
  pref -currentHost write NSGlobalDomain com.apple.trackpad.threeFingerVertSwipeGesture -int 2
  pref -currentHost write NSGlobalDomain com.apple.trackpad.fourFingerVertSwipeGesture -int 2
  pref write com.apple.dock showMissionControlGestureEnabled -bool true
  pref write com.apple.dock showAppExposeGestureEnabled -bool true
  # Pointer and scroll speed
  pref write NSGlobalDomain com.apple.trackpad.scaling -float 2.5
  pref write NSGlobalDomain com.apple.trackpad.scrolling -float 0.4412
  applied "Trackpad: tap to click, three fingers up for Mission Control, four down for app windows, faster pointer"
}

# apple_intelligence_off → opens the profile that turns Apple Intelligence off.
# macOS only installs a profile when the user approves it in System Settings.
apple_intelligence_off() {
  local managed
  for managed in "/Library/Managed Preferences" "/Library/Managed Preferences/$USER"; do
    if [[ "$(plutil -extract allowWritingTools raw "$managed/com.apple.applicationaccess.plist" 2>/dev/null)" == false ]]; then
      success "Apple Intelligence: off"
      return 0
    fi
  done
  open "$DOTFILES/macos/no-apple-intelligence.mobileconfig" &&
    open "x-apple.systempreferences:com.apple.Profiles-Settings.extension"
  warn "Apple Intelligence: approve \"No Apple Intelligence\" in System Settings to turn it off"
}

module_macos() {
  heading "macOS Preferences"
  if [[ "$DRY_RUN" == true ]]; then
    dry "name this Mac \"$COMPUTER_NAME\" and turn on the firewall"
    dry "set up the trackpad, Dock, Finder, menu bar, Spotlight, Maccy, screenshots and windows"
    dry "turn on dark mode, turn off Siri, True Tone and Apple Intelligence"
    return 0
  fi

  set_mac_name
  firewall_on
  set_trackpad

  # ── Appearance and windows ──────────────────────────────────────────────
  pref write NSGlobalDomain AppleInterfaceStyle -string Dark
  pref write NSGlobalDomain AppleIconAppearanceTheme -string RegularDark
  # Spaceman and Rectangle place the windows, so macOS's own tiling is off.
  pref write com.apple.WindowManager EnableTilingByEdgeDrag -bool false
  pref write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false
  pref write com.apple.WindowManager EnableTilingOptionAccelerator -bool false
  pref write com.apple.WindowManager EnableTiledWindowMargins -bool false
  applied "Dark mode, and no built-in window tiling"

  # ── Dock and Mission Control ────────────────────────────────────────────
  pref write com.apple.dock autohide -bool true
  pref write com.apple.dock autohide-delay -float 0
  # Slide animation length in seconds (0 = instant)
  pref write com.apple.dock autohide-time-modifier -float 0.15
  pref write com.apple.dock show-recents -bool false
  pref write com.apple.dock tilesize -int 55
  pref write com.apple.dock magnification -bool true
  pref write com.apple.dock largesize -int 41
  pref write com.apple.dock mineffect -string scale
  # Keep Spaces in a fixed order
  pref write com.apple.dock mru-spaces -bool false
  # Hot corner, top right: 13 = Lock Screen, 1048576 = only while Cmd is held
  pref write com.apple.dock wvous-tr-corner -int 13
  pref write com.apple.dock wvous-tr-modifier -int 1048576
  applied "Dock: fast auto-hide, no recent apps. Cmd + top-right corner locks the screen"
  pin_dock_apps

  # ── Finder ──────────────────────────────────────────────────────────────
  pref write com.apple.finder ShowPathbar -bool true
  pref write com.apple.finder ShowStatusBar -bool true
  pref write com.apple.finder AppleShowAllFiles -bool true
  pref write com.apple.finder _FXShowPosixPathInTitle -bool true
  # Default view → list (Nlsv=list, icnv=icon, clmv=column, glyv=gallery)
  pref write com.apple.finder FXPreferredViewStyle -string "Nlsv"
  # New windows open to home folder (PfHm=home, PfDe=desktop, PfLo=custom path)
  pref write com.apple.finder NewWindowTarget -string "PfHm"
  pref write com.apple.finder NewWindowTargetPath -string "file://$HOME/"
  # Hide the Tags section in the sidebar
  pref write com.apple.finder ShowRecentTags -bool false
  pref write com.apple.finder _FXSortFoldersFirst -bool true
  # Search the current folder by default (SCcf), not the whole Mac
  pref write com.apple.finder FXDefaultSearchScope -string "SCcf"
  pref write NSGlobalDomain AppleShowAllExtensions -bool true
  # No .DS_Store files on network or USB drives
  pref write com.apple.desktopservices DSDontWriteNetworkStores -bool true
  pref write com.apple.desktopservices DSDontWriteUSBStores -bool true
  applied "Finder: path bar, hidden files, list view, home folder, folders first"

  # ── Screenshots ─────────────────────────────────────────────────────────
  mkdir -p "$HOME/Pictures/Screenshots"
  pref write com.apple.screencapture location -string "$HOME/Pictures/Screenshots"
  pref write com.apple.screencapture type -string png
  pref write com.apple.screencapture disable-shadow -bool true
  applied "Screenshots: PNG, no shadow, saved to ~/Pictures/Screenshots"

  # ── Menu bar ────────────────────────────────────────────────────────────
  pref write com.apple.menuextra.clock ShowSeconds -bool true
  pref write com.apple.controlcenter BatteryShowPercentage -bool true
  # Rectangle reads this at launch. Open the app again to reach its settings.
  pref write com.knollsoft.Rectangle hideMenubarIcon -bool true
  pref write com.apple.TextInputMenu visible -bool false
  pref write com.apple.TextInputMenuAgent "NSStatusItem VisibleCC Item-0" -bool false
  applied "Menu bar: seconds, battery percentage, no Rectangle or keyboard icon"

  # ── Spotlight ───────────────────────────────────────────────────────────
  # Despite its name, this key lists the categories that are turned off.
  pref write com.apple.Spotlight EnabledPreferenceRules -array "${SPOTLIGHT_OFF[@]}"
  pref write com.apple.Spotlight PasteboardHistoryEnabled -bool false
  applied "Spotlight: apps only"

  # ── Clipboard history ───────────────────────────────────────────────────
  if [[ -d /Applications/Maccy.app ]]; then
    # 999 is the most its own settings window accepts.
    killall Maccy 2>/dev/null || true
    pref write org.p0deje.Maccy historySize -int 999
    # In the background: the first launch waits until you click a macOS prompt.
    {
      open -g -a Maccy
      osascript -e 'tell application "System Events" to if not (exists login item "Maccy") then make login item at end with properties {path:"/Applications/Maccy.app", hidden:true}'
    } &>/dev/null </dev/null &
    applied "Maccy: 999 items, open it with Shift+Cmd+C. Click Open or Allow if macOS asks about it"
  else
    warn "Maccy is not installed, run ./install.sh --only=homebrew,macos"
  fi

  # ── Siri and True Tone ──────────────────────────────────────────────────
  pref write com.apple.assistant.support "Assistant Enabled" -bool false
  pref write com.apple.Siri StatusMenuVisible -bool false
  pref write com.apple.Siri VoiceTriggerUserEnabled -bool false
  applied "Siri: off"
  if true_tone_off; then
    success "True Tone: off"
  else
    warn "Could not turn off True Tone, use System Settings → Displays"
  fi

  # ── Apply now ───────────────────────────────────────────────────────────
  # Makes trackpad changes take effect without logging out.
  /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true
  # These only read their settings when they start. macOS reopens them. On
  # macOS 27 the Spotlight window belongs to "Siri AI".
  local process
  for process in Dock Finder SystemUIServer TextInputMenuAgent MenuBarAgent ControlCenter WindowManager "Siri AI" Spotlight; do
    killall "$process" 2>/dev/null || true
  done
  apple_intelligence_off
  INSTALLED+=("macOS preferences")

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
  echo -e "    ${BOLD}Apple Intelligence${RESET}"
  echo -e "      • Approve the \"No Apple Intelligence\" profile → General → Device Management"
  echo ""
  echo -e "    ${BOLD}Safari${RESET}"
  echo -e "      • Turn on the Bitwarden extension → Safari → Settings → Extensions"
  echo ""
  echo -e "    ${BOLD}Keyboard${RESET}"
  echo -e "      • Adjust keyboard brightness in low light → Keyboard → toggle on"
  echo -e "      • Turn keyboard backlight off after inactivity → Keyboard → set to 15 seconds"
  echo ""
  echo -e "    ${BOLD}Battery${RESET}"
  echo -e "      • Optimize video streaming while on battery → Battery → toggle on"
  echo ""
}
