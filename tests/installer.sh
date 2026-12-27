#!/bin/bash
# =============================================================================
# tests/installer.sh — Quick checks of the installer's own logic
# =============================================================================
# Runs in a temporary home folder with stand-ins for everything that would
# install, ask or show something. Takes seconds and changes nothing on this Mac.
#
# Uses /bin/bash on purpose: bash 3.2 is all a new Mac has.

# shellcheck disable=SC2030,SC2031 # each test changes its settings only for itself

set -uo pipefail
IFS=$'\n\t'

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
mkdir -p "$HOME" "$TMP/bin"
FAILURES=0

# result <name> → reports the test right before it
result() {
  if [[ $? -eq 0 ]]; then echo "ok    $1"; else echo "FAIL  $1"; FAILURES=$((FAILURES + 1)); fi
}

# Everything a module expects from install.sh.
# shellcheck disable=SC2034 # read by the sourced files
setup() {
  DOTFILES="$REPO" DRY_RUN=false RECONFIGURE=false
  ERRORS=() SKIPPED=() LINKED=() INSTALLED=()
  source "$REPO/install.d/00-lib.sh"
  source "$REPO/install.d/01-modules.sh"
  source "$REPO/install.d/10-prereqs.sh"
}
setup

# ── link ─────────────────────────────────────────────────────────────────────
src="$TMP/repo/file"
mkdir -p "$TMP/repo/folder" "$TMP/other"
echo new >"$src"
echo config >"$TMP/repo/folder/config"
echo other >"$TMP/other/file"

link "$src" "$HOME/new" >/dev/null
[[ "$(readlink "$HOME/new")" == "$src" ]]
result "link: creates a link"

link "$src" "$HOME/new" >/dev/null
[[ ${#SKIPPED[@]} -eq 1 && -z "$(find "$HOME" -name 'new.bak.*')" ]]
result "link: leaves a correct link alone"

ln -s "$TMP/other/file" "$HOME/wrong"
link "$src" "$HOME/wrong" >/dev/null
[[ "$(readlink "$HOME/wrong")" == "$src" && "$(readlink "$HOME"/wrong.bak.*)" == "$TMP/other/file" &&
  "$(cat "$TMP/other/file")" == other ]]
result "link: moves a link to somewhere else aside"

ln -s /nowhere "$HOME/broken"
link "$src" "$HOME/broken" >/dev/null
[[ "$(cat "$HOME/broken")" == new ]]
result "link: replaces a broken link"

ln -s "$TMP/other" "$HOME/dir"
link "$TMP/repo/folder" "$HOME/dir" >/dev/null
[[ "$(readlink "$HOME/dir")" == "$TMP/repo/folder" && ! -e "$TMP/other/folder" ]]
result "link: replaces a link to a folder, not something inside it"

echo mine >"$HOME/file"
link "$src" "$HOME/file" >/dev/null
[[ "$(cat "$HOME"/file.bak.*)" == mine ]]
result "link: backs up a file"

ln -s "$TMP/repo/folder" "$HOME/parent"
link "$TMP/repo/folder/config" "$HOME/parent/config" >/dev/null
[[ -f "$TMP/repo/folder/config" && ! -L "$TMP/repo/folder/config" ]]
result "link: does not touch the repo when a parent folder is the link"

mkdir "$HOME/locked"
echo keep >"$HOME/locked/file"
chmod 555 "$HOME/locked"
link "$src" "$HOME/locked/file" &>/dev/null
[[ "$(cat "$HOME/locked/file")" == keep && ${#ERRORS[@]} -eq 1 ]]
result "link: keeps and reports a file it can't move"
chmod 755 "$HOME/locked"

# ── second try ───────────────────────────────────────────────────────────────
setup
PROGRESS_FILE="$TMP/progress"
echo id >"$PROGRESS_FILE"
RESUME=true
online() { true; }
tries=0
module_homebrew() {
  tries=$((tries + 1))
  ((tries > 1)) || ERRORS+=("download broke off")
}
module_apps() { ERRORS+=("not signed in"); }
module_shells() { :; }
module_macos() { :; }

for part in homebrew apps shells; do run_module "$part"; done
retry_failed >"$TMP/out"
[[ "${ERRORS[*]}" == "not signed in" ]] && grep -q 'Trying again: homebrew apps$' "$TMP/out"
result "retry: runs the failed parts again and reports what is still wrong once"

run_module macos
[[ "$(tail -n +2 "$PROGRESS_FILE" | sort | tr '\n' ' ')" == "homebrew shells " ]]
result "retry: only finished parts are marked done"

ERRORS=() FAILED=()
retry_failed >"$TMP/out"
[[ ! -s "$TMP/out" ]]
result "retry: does nothing when nothing failed"

ERRORS=("download broke off") FAILED=(homebrew) tries=0
(
  wait_online() { false; }
  retry_failed >/dev/null
  [[ $tries -eq 0 && ${#ERRORS[@]} -eq 1 ]]
)
result "retry: keeps the errors when the internet stays away"

# ── checks before the install ────────────────────────────────────────────────
# checks <commands> → runs check_internet_and_space; succeeds if it did not stop
checks() { (eval "$1"; check_internet_and_space; touch "$TMP/went-on") >"$TMP/out"; [[ -e "$TMP/went-on" ]]; }
rm -f "$TMP/went-on"

! checks 'online() { false; }' && grep -q 'No internet' "$TMP/out"
result "checks: stops without internet"
! checks 'needed_gb() { echo 80; }; free_gb() { echo 30; }' && grep -q 'Free up 50 GB' "$TMP/out"
result "checks: stops when the disk is too full"
checks 'needed_gb() { echo 80; }; free_gb() { echo 90; }'
result "checks: goes on with enough space"
rm -f "$TMP/went-on"
checks 'online() { false; }; ONLY=symlinks,macos'
result "checks: links and settings work without internet"
rm -f "$TMP/went-on"
checks 'online() { false; }; DRY_RUN=true'
result "checks: a dry run goes on"

[[ "$(HOMEBREW_PREFIX=/nowhere APPS_DIR=/nowhere needed_gb)" -gt "$(ONLY=mobile APPS_DIR=/nowhere needed_gb)" ]]
result "checks: a new Mac needs more than one part of it"
[[ "$(free_gb)" -gt 0 && "$(osascript() { false; }; free_gb)" -gt 0 ]]
result "checks: reads the free space, also without osascript"

# ── EnvPilot ─────────────────────────────────────────────────────────────────
(
  VAULT_DIR="$TMP/vault"
  source "$REPO/install.d/55-secrets.sh"
  envpilot() { false; }
  mkdir -p "$VAULT_DIR"
  touch "$VAULT_DIR/.envpilot"
  vault_download >/dev/null
  [[ -f "$VAULT_DIR/.envpilot" && "${ERRORS[*]}" == *"could not reach EnvPilot"* ]]
)
result "secrets: a dropped connection does not forget the project"

# ── notification ─────────────────────────────────────────────────────────────
# notified <commands> → runs them in a new shell as if after the sign-ins. What the
# window would say ends up in $said, the exit code in $code.
cat >"$TMP/bin/osascript" <<EOF
#!/bin/sh
for last; do :; done
echo "\$last" >>"$TMP/said"
EOF
printf '#!/bin/sh\necho "$@" >>"%s/launchctl"\n' "$TMP" >"$TMP/bin/launchctl"
chmod +x "$TMP"/bin/*
export PATH="$TMP/bin:$PATH" REPO
exit_handling="$(sed -n '/^FINISHED=false/,/^trap .exit 130/p' "$REPO/install.sh")"
# shellcheck disable=SC2016 # expanded by the shell that runs it
prepare='set -Euo pipefail; IFS=$'"'\\n\\t'"'; DOTFILES="$REPO"; DRY_RUN=false; ERRORS=(); SKIPPED=(); LINKED=(); INSTALLED=()
  source "$REPO/install.d/00-lib.sh"; source "$REPO/install.d/50-apps.sh"
  has_tty() { true; }; SIGN_INS_DONE=true; SECONDS=300'
notified() {
  rm -f "$TMP/said"
  /bin/bash -c "$prepare"$'\n'"$1" &>/dev/null
  code=$?
  sleep 0.5 # the window is started in the background
  said="$(cat "$TMP/said" 2>/dev/null)"
}

notified 'notify_user one; notify_user two'
[[ "$said" == one ]]
result "notify: once per run"
for quiet in 'SECONDS=5' 'SIGN_INS_DONE=false' 'DRY_RUN=true' 'has_tty() { false; }'; do
  notified "$quiet; notify_user text"
  [[ -z "$said" ]]
  result "notify: quiet with $quiet"
done
notified "$exit_handling"$'\nexit 1'
[[ "$said" == *"stopped before"* && $code -eq 1 ]]
result "notify: says so when the installer stops halfway"
# shellcheck disable=SC2016 # expanded by the shell that runs it
notified "$exit_handling"$'\nkill -INT $$; sleep 1'
[[ -z "$said" && $code -eq 130 ]]
result "notify: quiet after Ctrl+C"
notified "$exit_handling"$'\nFINISHED=true'
[[ -z "$said" ]]
result "notify: no stop message when it finished"
notified "$exit_handling"$'\nAPP_DOWNLOADS="$HOME/downloads"; mkdir "$APP_DOWNLOADS"; { sleep 98.7; } & APP_DOWNLOAD_PIDS=($!); exit 1'
[[ ! -d "$HOME/downloads" ]] && ! pgrep -f 'sleep 98.7' >/dev/null
result "exit: stops the downloads and removes their files"

# ── VS Code and Cursor ───────────────────────────────────────────────────────
# A stand-in for Cursor that remembers what was installed and has no "broken.one".
cat >"$TMP/bin/cursor" <<EOF
#!/bin/sh
[ "\$1" != --list-extensions ] || { cat "$TMP/extensions" 2>/dev/null; exit 0; }
for name; do
  case "\$name" in --install-extension | broken.one) ;; *) echo "\$name" >>"$TMP/extensions" ;; esac
done
EOF
chmod +x "$TMP/bin/cursor"
code_settings="$HOME/Library/Application Support/Code/User/settings.json"
cursor_settings="$HOME/Library/Application Support/Cursor/User/settings.json"
editors() {
  setup
  source "$REPO/install.d/62-editors.sh"
  module_editors >"$TMP/out"
}
backups() { find "$HOME/Library/Application Support" -name '*.bak.*' | wc -l | tr -d ' '; }

mkdir -p "$(dirname "$code_settings")"
echo '{"mssql.connections":[{"server":"localhost"}],"editor.fontSize":9,"[css]":{"editor.tabSize":3}}' >"$code_settings"
editors
[[ "$(jq -c '[."mssql.connections"[0].server, ."editor.fontSize", ."[css]"."editor.tabSize", ."workbench.colorTheme"]' "$code_settings")" == \
  '["localhost",16,3,"Tokyo Night"]' && "$(backups)" -eq 1 ]]
result "editors: merges the settings, keeps private ones, makes a backup"
[[ "$(jq -r '."workbench.colorTheme", ."workbench.iconTheme"' "$cursor_settings" | tr '\n' ' ')" == "Tokyo Night icons " &&
  "$(readlink "$(dirname "$cursor_settings")/keybindings.json")" == "$REPO/vscode/keybindings.json" ]]
result "editors: Cursor gets the same theme, icons and keys"
grep -qx 'enkia.tokyo-night' "$TMP/extensions" && [[ ${#ERRORS[@]} -eq 0 ]]
result "editors: installs the extensions in Cursor"

editors
[[ "$(backups)" -eq 1 && ${#INSTALLED[@]} -eq 0 && ${#ERRORS[@]} -eq 0 ]]
result "editors: a second run changes nothing"

printf '// mine\n{"editor.fontSize": 9,}\n' >"$code_settings"
editors
[[ "$(jq '."editor.fontSize"' "$code_settings")" -eq 16 && "$(cat "$code_settings".bak.* | grep -c '// mine')" -eq 1 ]]
result "editors: settings with comments are backed up and replaced"

(
  setup
  DOTFILES="$TMP/repo"
  source "$REPO/install.d/62-editors.sh"
  echo 'vscode "broken.one"' >"$DOTFILES/Brewfile"
  cursor_extensions >/dev/null
  [[ "${ERRORS[*]}" == *"missing: broken.one"* ]]
)
result "editors: reports an extension that did not install"

# ── loadout ──────────────────────────────────────────────────────────────────
# A stand-in, because the repo is private.
loadout="$HOME/Code/loadout"
mkdir -p "$loadout/.git" "$loadout/bin" "$HOME/.loadout"
touch "$loadout/AGENTS.md"
# shellcheck disable=SC2016 # expanded by the script this writes
printf '#!/bin/sh\necho "$1" >>"%s/loadout"\n[ "$1" != doctor ] || [ ! -e "%s/unhealthy" ]\n' "$TMP" "$TMP" >"$loadout/bin/loadout"
chmod +x "$loadout/bin/loadout"
agents() {
  setup
  CODE_DIR="$HOME/Code"
  source "$REPO/install.d/65-agents.sh"
  module_agents >/dev/null
}

agents
[[ ${#ERRORS[@]} -eq 0 && "$(tr '\n' ' ' <"$TMP/loadout")" == "link doctor watch " &&
  "$(readlink "$HOME/.claude/skills")" == "$HOME/.loadout" ]]
result "loadout: links, checks, then starts the background process"
touch "$TMP/unhealthy"
agents
[[ "${ERRORS[*]}" == *"run: loadout doctor"* ]]
result "loadout: reports wrong links"

# ── a second try must not hide a failure ─────────────────────────────────────
(
  setup
  source "$REPO/install.d/50-apps.sh"
  APPS_DIR="$TMP/apps" APP_DOWNLOADS="$TMP/downloads"
  mkdir -p "$APPS_DIR" "$APP_DOWNLOADS" "$TMP/Some.app/Contents"
  echo x >"$TMP/Some.app/Contents/x"
  ditto -c -k --keepParent "$TMP/Some.app" "$APP_DOWNLOADS/Some"
  codesign() { echo "TeamIdentifier=TEAM"; }
  spctl() { true; }
  # Breaks off halfway through the copy, not while unpacking.
  ditto() { if [[ "$1" == -x ]]; then command ditto "$@"; else mkdir -p "$2/Contents"; false; fi; }
  install_app Some TEAM &>/dev/null
  [[ ${#ERRORS[@]} -eq 1 && -z "$(ls -A "$APPS_DIR")" ]]
)
result "apps: a copy that breaks off leaves nothing behind"

(
  setup
  source "$REPO/install.d/58-mobile.sh"
  fvx() {
    case "$1" in
      install) mkdir -p "$HOME/.flutter-sdk/$2/flutter/bin" && install -m 755 /dev/null "$HOME/.flutter-sdk/$2/flutter/bin/flutter" ;;
      default) false ;;
    esac
  }
  mobile_flutter &>/dev/null
  ERRORS=()
  mobile_flutter &>/dev/null
  [[ ${#ERRORS[@]} -eq 1 ]]
)
result "mobile: Flutter without a default version is not done"

nvm_sh=/opt/homebrew/opt/nvm/nvm.sh
if [[ -s "$nvm_sh" ]]; then
  # What a Node download that broke off leaves: the name of the version.
  mkdir -p "$TMP/nvm/alias/lts"
  echo lts/krypton >"$TMP/nvm/alias/lts/*"
  echo v24.99.0 >"$TMP/nvm/alias/lts/krypton"
  # shellcheck disable=SC2016 # expanded by the shell that runs it
  [[ "$(NVM_DIR="$TMP/nvm" /bin/bash -c '. "$1" --no-use; nvm version "lts/*"' _ "$nvm_sh")" != v* ]]
  result "homebrew: a Node that did not finish downloading is not done"
fi

# ── keys and answers ─────────────────────────────────────────────────────────
(
  setup
  VAULT_DIR="$TMP/keys"
  source "$REPO/install.d/55-secrets.sh"
  VAULT_REPLACE=true VAULT_COMPLETE=true
  mkdir -p "$VAULT_DIR/ssh" "$HOME/.ssh"
  echo new >"$VAULT_DIR/ssh/id"
  echo old >"$HOME/.ssh/id"
  install() { false; }
  vault_place &>/dev/null
  [[ "$(cat "$HOME/.ssh/id")" == old && ${#ERRORS[@]} -eq 1 && "$VAULT_COMPLETE" == false ]] || exit 1
  unset -f install
  vault_place &>/dev/null
  [[ "$(cat "$HOME/.ssh/id")" == new && "$(cat "$HOME"/.ssh/id.bak.*)" == old && "$(stat -f %Lp "$HOME/.ssh/id")" == 600 ]]
)
result "secrets: a key that can't be copied is reported, and the old one stays"

# answer <code folder> → what the wizard saves for it
answer() {
  (
    setup
    source "$REPO/install.d/05-configure.sh"
    has_tty() { true; }
    rm -f "$HOME/.config/dotfiles/local.env"
    module_configure <<<"$1"$'\nJo # Smith\njo@example.com\n\n' &>/dev/null
    unset CODE_DIR
    # shellcheck disable=SC1091 # written by the line above
    source "$HOME/.config/dotfiles/local.env"
    echo "$CODE_DIR"
  )
}
# shellcheck disable=SC2088 # typed by the user, so it arrives like this
[[ "$(answer '~/My Projects')" == "$HOME/My Projects" && "$(answer Work)" == "$HOME/Work" && "$(answer /tmp/x)" == /tmp/x ]]
result "configure: understands ~ and a plain folder name"

git config --file "$HOME/.gitconfig.local" user.signingkey ABC
answer /tmp/x >/dev/null
[[ "$(git config --file "$HOME/.gitconfig.local" user.signingkey)" == ABC &&
  "$(git config --file "$HOME/.gitconfig.local" user.name)" == "Jo # Smith" ]]
result "configure: keeps the rest of ~/.gitconfig.local"

! (setup; set_only "") >/dev/null && ! (setup; set_only nope) >/dev/null && (setup; set_only apps,macos)
result "--only: needs the name of a part"

(
  setup
  source "$REPO/install.d/80-macos.sh"
  defaults() { [[ "$*" != *tapBehavior* ]]; }
  set_trackpad >/dev/null
  [[ "${ERRORS[*]}" == "macos: could not set com.apple.mouse.tapBehavior com.apple.mouse.tapBehavior" ]]
)
result "macos: names the setting that failed"

# ── scripts from the internet ────────────────────────────────────────────────
without_sudo bash -c 'exit 7'
[[ $? -eq 7 ]] && [[ "$(without_sudo echo "two words")" == "two words" ]]
result "without_sudo: passes on the output and the exit code"
# In a real terminal: the command must not have it, because sudo's password is
# remembered for the terminal.
# shellcheck disable=SC2016 # expanded by the shell that runs it
script -q /dev/null /bin/bash -c '
  source "$0/install.d/00-lib.sh"
  : </dev/tty && echo outside-has-it
  without_sudo bash -c ": </dev/tty" 2>/dev/null || echo inside-has-not' "$REPO" </dev/null >"$TMP/out" 2>&1
grep -q outside-has-it "$TMP/out" && grep -q inside-has-not "$TMP/out"
result "without_sudo: runs outside the terminal session"

# ── daily tools ──────────────────────────────────────────────────────────────
mkdir -p "$HOME/work/a/node_modules/b/node_modules" "$HOME/.nvm/lib/node_modules" "$HOME/Library/x/node_modules"
(cd "$HOME" && PATH=/usr/bin:/bin /bin/bash "$REPO/bin/clean-node-modules" -y) >"$TMP/out" 2>&1
[[ ! -e "$HOME/work/a/node_modules" && -d "$HOME/.nvm/lib/node_modules" && -d "$HOME/Library/x/node_modules" ]]
result "clean-node-modules: works on bash 3.2, and keeps npm's own"

mkdir -p "$TMP/c++ (x)"
printf 'a\nb\n' >"$TMP/c++ (x)/a.js"
[[ "$(cd "$TMP/c++ (x)" && "$REPO/bin/bigfiles" | grep 'a\.js')" =~ 2[[:space:]]+a\.js$ ]] &&
  [[ "$("$REPO/bin/bigfiles" -n 2>&1)" == "Error: -n needs a value" ]]
result "bigfiles: odd folder names and a missing value"

# In a repo of its own, with this repo's Git settings.
(
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$TMP/gitconfig"
  sed 's/^    pager .*//' "$REPO/git/.gitconfig" >"$GIT_CONFIG_GLOBAL"
  git config --global user.name t && git config --global user.email t@example.com
  git init -q "$TMP/origin" && cd "$TMP/origin" || exit
  git commit -q --allow-empty -m one
  git clone -q "$TMP/origin" "$TMP/clone" && cd "$TMP/clone" || exit
  git branch merged && git switch -q -c feature && git tag mine
  git cleanup && git fetch -q
  [[ "$(git branch --format='%(refname:short)' | tr '\n' ' ')" == "feature main " && "$(git tag)" == mine ]]
) &>/dev/null
result "git: cleanup keeps main and the current branch, fetch keeps your tags"

echo ""
if ((FAILURES > 0)); then
  echo "$FAILURES failed"
  exit 1
fi
echo "All passed"
