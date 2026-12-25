#!/usr/bin/env bash
# =============================================================================
# install.d/50-apps.sh — Apps and CLIs that Homebrew doesn't carry
# =============================================================================
# No prompts: edit the list in each_app to change what gets installed.
# Everything Homebrew has lives in ./Brewfile instead.
#
# Every downloaded app must be signed by the expected Apple developer team and
# notarized, or it is not installed. To find a team ID:
#   codesign -dv /Applications/Foo.app 2>&1 | grep TeamIdentifier

APPS_DIR="${APPS_DIR:-/Applications}"

# latest_from_appcast <feed url> → newest .dmg/.zip URL in a Sparkle feed
latest_from_appcast() {
  curl -fsSL "$1" | grep -oE 'url="[^"]+\.(dmg|zip)[^"]*"' | head -1 |
    sed -e 's/^url="//' -e 's/"$//' -e 's/&amp;/\&/g'
}

# latest_from_github <owner/repo> <asset name regex> → newest matching asset URL
latest_from_github() {
  curl -fsSL "https://api.github.com/repos/$1/releases/latest" |
    jq -r --arg re "$2" '[.assets[] | select(.name | test($re))][0].browser_download_url // empty'
}

# install_app_file <app name> <team id> <file.dmg|file.zip>
# Unpacks, checks the signature, copies to $APPS_DIR.
install_app_file() {
  local name="$1" team="$2" file="$3" dir app rc=1
  dir="$(mktemp -d)"

  if hdiutil imageinfo "$file" &>/dev/null; then
    # `yes` accepts the licence page some disk images show before mounting.
    yes 2>/dev/null | hdiutil attach "$file" -nobrowse -readonly -mountpoint "$dir" >/dev/null 2>&1
  else
    ditto -x -k "$file" "$dir"
  fi

  app="$(find "$dir" -maxdepth 2 -name '*.app' -not -name '.*' -print -quit)"
  if [[ -z "$app" ]]; then
    error "$name: no app found in the download"
  elif ! codesign --verify --deep "$app" 2>/dev/null ||
    [[ "$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')" != "$team" ]] ||
    ! spctl --assess --type execute "$app" 2>/dev/null; then
    error "$name: signature is not from team $team — not installed"
  elif ditto "$app" "$APPS_DIR/$name.app"; then
    rc=0
  fi

  hdiutil detach "$dir" -quiet 2>/dev/null || true
  rm -rf "$dir"
  return "$rc"
}

# download_app <app name> <team id> <command that prints the download URL...>
# Starts the download in the background; install_app picks up the finished file.
download_app() {
  local name="$1" file="$APP_DOWNLOADS/$1"
  shift 2
  [[ "$DRY_RUN" == true || -d "$APPS_DIR/$name.app" ]] && return 0
  info "Downloading $name..."
  {
    url="$("$@")"
    [[ -n "$url" ]] && curl -fsSL "$url" -o "$file.part" && mv "$file.part" "$file"
  } 2>/dev/null &
  APP_DOWNLOAD_PIDS+=("$!")
}

# start_app_downloads → fetch every app at once, in the background
start_app_downloads() {
  APP_DOWNLOADS="$(mktemp -d)"
  APP_DOWNLOAD_PIDS=()
  # Background jobs ignore Ctrl+C, so stop them here when the script ends.
  trap stop_app_downloads EXIT
  trap 'exit 130' INT
  each_app download_app
}

stop_app_downloads() {
  local pid
  for pid in ${APP_DOWNLOAD_PIDS[@]+"${APP_DOWNLOAD_PIDS[@]}"}; do
    pkill -P "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null
  done
  rm -rf "$APP_DOWNLOADS"
}

# install_app <app name> <team id> <command that prints the download URL...>
# Skips apps that are already installed (they update themselves).
install_app() {
  local name="$1" team="$2" file="$APP_DOWNLOADS/$1"

  if [[ -d "$APPS_DIR/$name.app" ]]; then
    success "Already installed: $name"
    SKIPPED+=("$name")
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    dry "download $name → /Applications"
    return 0
  fi

  info "Installing $name..."
  if [[ -f "$file" ]] && install_app_file "$name" "$team" "$file"; then
    success "Installed: $name"
    INSTALLED+=("$name")
  else
    error "Failed to install $name"
    ERRORS+=("$name install failed")
  fi
  rm -f "$file"
}

# FacePilot's repo is private, so its release needs a signed-in `gh`.
install_facepilot() {
  local dir
  if [[ -d "$APPS_DIR/FacePilot.app" ]]; then
    success "Already installed: FacePilot"
    SKIPPED+=("FacePilot")
    return 0
  fi
  if [[ "$DRY_RUN" == true ]]; then
    dry "gh release download -R rafay99-epic/facepilot → /Applications"
    return 0
  fi
  if ! ensure_gh; then
    warn "FacePilot needs GitHub access. Run: gh auth login, then ./install.sh --only=apps"
    ERRORS+=("FacePilot skipped: gh is not signed in")
    return 0
  fi

  info "Installing FacePilot..."
  dir="$(mktemp -d)"
  if gh release download -R rafay99-epic/facepilot -p FacePilot.dmg -D "$dir" &&
    install_app_file FacePilot MGH5K382YN "$dir/FacePilot.dmg"; then
    success "Installed: FacePilot"
    INSTALLED+=("FacePilot")
  else
    error "Failed to install FacePilot"
    ERRORS+=("FacePilot install failed")
  fi
  rm -rf "$dir"
}

# install_mas <app name> <App Store id>
# `mas` waits forever when nobody is signed in to the App Store, so it gets a
# time limit. Kept out of the Brewfile because there it froze the whole install.
install_mas() {
  if [[ -d "$APPS_DIR/$1.app" ]]; then
    success "Already installed: $1"
    SKIPPED+=("$1")
  elif [[ "$DRY_RUN" == true ]]; then
    dry "mas install $2 ($1)"
  elif timeout --foreground "${MAS_TIMEOUT:-180}" mas install "$2"; then
    success "Installed: $1"
    INSTALLED+=("$1")
  else
    warn "$1 did not install. Sign in to the App Store, then: mas install $2"
    ERRORS+=("$1: sign in to the App Store, then run: mas install $2")
  fi
}

# each_app <download_app|install_app> → runs it for every app in the list
each_app() {
  "$1" "Umbra" KYSECZZ36U \
    latest_from_appcast https://replay-umbra-distribution.s3.amazonaws.com/changelog.xml
  "$1" "Edits" 777W53UFB2 \
    latest_from_appcast https://edits.instagram.com/macos/appcast.xml
  # The launcher installs PdfCraft, CADCraft and WordCraft from its own window.
  "$1" "ArtCraft Launcher" DJ6XS33FX8 \
    latest_from_github storytold/craft-launcher 'macos-universal\.dmg$'
  "$1" "EasyCLIProxyAPI" QGB5U2U29X \
    latest_from_github router-for-me/EasyCLIProxyAPI '^EasyCLIProxyAPI-v.*Darwin-aarch64\.dmg$'
  "$1" "Command Code" LQUM87VV79 \
    latest_from_github CommandCodeAI/desktop '^CommandCode-arm64\.dmg$'
}

module_apps() {
  heading "Apps outside Homebrew"

  # Started by start_app_downloads, before Homebrew. A failed one is reported below.
  wait
  APP_DOWNLOAD_PIDS=()
  each_app install_app
  rm -rf "$APP_DOWNLOADS"
  install_facepilot

  heading "AI and mobile CLIs"
  curl_install "claude-code" "command -v claude" "https://claude.ai/install.sh"
  configure_claude_statusline
  curl_install "maestro" "[[ -x \$HOME/.maestro/bin/maestro ]]" "https://get.maestro.mobile.dev"
  npm_install "command-code" "command -v cmd" "command-code"
  npm_install "opencode" "command -v opencode" "opencode-ai"
  npm_install "backlog" "command -v backlog" "backlog.md"   # backlog MCP server

  heading "App Store"
  install_mas "TestFlight" 899247664
  install_mas "CleanMyKeyboard" 6468120888
}
