# =============================================================================
# Prometheus Dotfiles — Brewfile  (every package and app, one list)
# =============================================================================
#
#  Apply:    brew bundle --file=Brewfile
#  Verify:   brew bundle check --file=Brewfile --verbose
#  Cleanup:  brew bundle cleanup --file=Brewfile   (lists extras; --force removes)
#
#  Apps that Homebrew doesn't carry (Umbra, Edits, FacePilot, …) are downloaded
#  by install.d/50-apps.sh. Xcode is installed by install.d/58-mobile.sh.
#
#  `trusted: true` is required on third-party taps: Homebrew refuses to load
#  them on a fresh machine otherwise.
#
#  Tagged lines install first, while you are still at the keyboard: [signin] for
#  the tools the sign-ins need, [password] for apps that ask for your Mac
#  password. Tag a new app [password] if its installer is a .pkg or it writes to
#  /usr/local.
#
# =============================================================================

# ── Shell ───────────────────────────────────────────────────────────────────
brew "fish"
brew "starship"
brew "fastfetch"
brew "atuin"                        # shell history (Ctrl+R)
brew "fzf"
brew "zoxide"                       # `cd` that learns frequent dirs
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "zsh-history-substring-search" # fzf-tab has no formula: install.d/40-shells.sh

# ── CLI tools ───────────────────────────────────────────────────────────────
brew "bat"
brew "eza"
brew "lsd"
brew "jq"
brew "ripgrep"
brew "gh"                           # [signin] GitHub sign-in
brew "git-delta"                    # diff pager set in git/.gitconfig
brew "gitleaks"
brew "neovim"                       # core.editor in git/.gitconfig
brew "coreutils"                    # GNU `timeout` and friends
brew "shellcheck"                   # required before committing to this repo
brew "cloc"                         # used by bin/bigfiles
brew "mas"                          # App Store apps: see install.d/50-apps.sh
brew "mole"                         # disk cleanup

# ── Languages & runtimes ────────────────────────────────────────────────────
brew "nvm"                          # Node (zsh)
brew "fnm"                          # Node (fish)
brew "pnpm"
brew "rbenv"
brew "openjdk@17"
brew "openjdk@21"
brew "php@8.2"
brew "composer"
brew "python@3.14"
brew "python-tk@3.14"
brew "pipx"

# ── Databases & containers ──────────────────────────────────────────────────
# Installed but not started at login. Start one with `brew services run <name>`.
brew "postgresql@17"
brew "postgis"
brew "mysql"
brew "redis"
brew "colima"                       # container runtime SQLPilot uses
brew "docker"

# ── Mobile ──────────────────────────────────────────────────────────────────
brew "cocoapods"
brew "xcodegen"
brew "scrcpy"
cask "android-commandlinetools"     # sdkmanager, used by install.d/58-mobile.sh
cask "android-platform-tools"       # adb, needed by scrcpy and bin/phone-mirror
brew "cameroncooke/axe/axe", trusted: true
brew "getsentry/xcodebuildmcp/xcodebuildmcp", trusted: true

# ── Audio, video, images ────────────────────────────────────────────────────
brew "ffmpeg"
brew "flac"
brew "portaudio"
brew "potrace"
brew "whisper.cpp"

# ── AI & project CLIs ───────────────────────────────────────────────────────
brew "cliproxyapi"                  # config and logins restored by the secrets module
brew "clerk/stable/clerk", trusted: true
cask "codex"
cask "steipete/tap/codexbar", trusted: true

# ── Own apps and CLIs (rafay99-epic/apps) ───────────────────────────────────
tap  "rafay99-epic/apps", trusted: true # [signin]
brew "rafay99-epic/apps/envpilot"   # [signin] keys and logins
brew "rafay99-epic/apps/fvx"        # per-folder Flutter version
brew "rafay99-epic/apps/cvx"        # per-folder Convex account
cask "rafay99-epic/apps/coppice"
cask "rafay99-epic/apps/quill"
cask "rafay99-epic/apps/sqlpilot"
cask "rafay99-epic/apps/vitals"

# ── Windows, keyboard, menu bar ─────────────────────────────────────────────
# The full tap name matters: plain "spaceman" is an unrelated app.
cask "anomalyco/tap/spaceman", trusted: true # tiling WM (see spaceman/config.toml)
cask "rectangle"
cask "hammerspoon"                  # monitor focus (see hammerspoon/init.lua)
cask "linearmouse"
cask "raycast"
cask "maccy"                       # clipboard history
cask "shottr"
cask "vorssaint"

# ── Editors & dev apps ──────────────────────────────────────────────────────
cask "ghostty"
cask "t3-code@nightly"
cask "visual-studio-code"
vscode "enkia.tokyo-night"          # theme, set in vscode/settings.json
vscode "tal7aouy.icons"             # file icons, not in Cursor's store
vscode "envpilot.envpilot"
vscode "bradlc.vscode-tailwindcss"
vscode "dbaeumer.vscode-eslint"
vscode "esbenp.prettier-vscode"
vscode "biomejs.biome"
vscode "oxc.oxc-vscode"
vscode "ecmel.vscode-html-css"
vscode "formulahendry.auto-rename-tag"
vscode "dsznajder.es7-react-js-snippets"
vscode "yoavbls.pretty-ts-errors"
vscode "usernamehw.errorlens"
vscode "astro-build.astro-vscode"
vscode "unifiedjs.vscode-mdx"
vscode "expo.vscode-expo-tools"
vscode "dart-code.dart-code"
vscode "dart-code.flutter"
vscode "vitest.explorer"
vscode "ms-playwright.playwright"
vscode "ms-python.python"
vscode "bmewburn.vscode-intelephense-client"
vscode "swiftlang.swift-vscode"
vscode "ms-azuretools.vscode-containers"
vscode "redhat.vscode-yaml"
vscode "github.vscode-pull-request-github"
vscode "eamodio.gitlens"
cask "grok-build-app"               # Cursor's current cask name
cask "webstorm"
cask "clion"
cask "android-studio"
cask "docker-desktop"               # [password]
cask "github"                       # GitHub Desktop
cask "bruno"
cask "pgadmin4"
cask "sf-symbols"                   # [password]

# ── Everyday apps ───────────────────────────────────────────────────────────
cask "brave-browser"
cask "google-chrome"
cask "whatsapp"
cask "tailscale-app"                # [password]
cask "localsend"
cask "macpacker"
cask "obs"

# ── Fonts ───────────────────────────────────────────────────────────────────
cask "font-hack"
cask "font-hack-nerd-font"          # VS Code and Cursor
cask "font-jetbrains-mono-nerd-font"
