#!/bin/bash
# =============================================================================
# tests/installer.sh — Quick checks of the installer's own logic
# =============================================================================
# Runs in a temporary home folder with stand-ins for everything that would
# install, ask or show something. Takes seconds and changes nothing on this Mac.
#
# Uses /bin/bash on purpose: bash 3.2 is all a new Mac has.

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
[[ "$(jq -r '."workbench.colorTheme", ."workbench.iconTheme"' "$cursor_settings" | tr '\n' ' ')" == "Tokyo Night null " &&
  "$(readlink "$(dirname "$cursor_settings")/keybindings.json")" == "$REPO/vscode/keybindings.json" ]]
result "editors: Cursor gets the theme and keys, but not the icons it lacks"
grep -qx 'enkia.tokyo-night' "$TMP/extensions" && ! grep -q 'tal7aouy' "$TMP/extensions" && [[ ${#ERRORS[@]} -eq 0 ]]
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

echo ""
if ((FAILURES > 0)); then
  echo "$FAILURES failed"
  exit 1
fi
echo "All passed"
