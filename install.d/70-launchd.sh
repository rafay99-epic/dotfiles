#!/usr/bin/env bash
# =============================================================================
# install.d/70-launchd.sh — LaunchAgents / LaunchDaemons
# =============================================================================
# Two background services:
#
#   tm-monthly       LaunchDaemon (/Library/LaunchDaemons/) — root-owned.
#                    Replaces Apple's hourly Time Machine schedule with one
#                    backup on the 1st of each month at 03:00. Also calls
#                    `sudo tmutil disable` to kill the hourly auto-backup.
#
#   nas-mount        LaunchAgent (~/Library/LaunchAgents/) — user-scoped.
#                    Retries mounting the NAS share at login (the .inetloc
#                    Login Item often loses the race with Wi-Fi association).
#
# Plist source files use __HOME__ as a placeholder; we sed-substitute $HOME
# at install time for the LaunchAgent (the LaunchDaemon doesn't need
# user-path templating).
#
# NOTE: auto-sorting ~/Downloads onto the NAS is no longer done here. It moved
# to the dedicated Porter app (~/Code/porter) — a GUI-session menu-bar app that
# can write to the Finder-mounted SMB share, which a launchd-spawned agent
# cannot. sort-downloads and its LaunchAgent have been retired.

# Every step is checked, so a failed one ends up in the summary.
install_tm_schedule() {
  local label=com.prometheus.tm-monthly out url
  local src="$DOTFILES/launchd/$label.plist" dst="/Library/LaunchDaemons/$label.plist"

  if [[ "$DRY_RUN" == true ]]; then
    dry "install $dst, sudo tmutil disable, set the backup disk if there is none"
    return 0
  fi

  if ! cmp -s "$src" "$dst"; then
    info "Installing monthly Time Machine LaunchDaemon (requires sudo)..."
    sudo launchctl unload "$dst" 2>/dev/null
    sudo install -o root -g wheel -m 644 "$src" "$dst" && sudo launchctl load "$dst"
  fi
  # `launchctl load` reports success even when it fails, so ask launchd itself.
  if ! sudo launchctl print "system/$label" &>/dev/null; then
    error "The monthly Time Machine schedule did not load"
    ERRORS+=("Time Machine: schedule not loaded, re-run ./install.sh --only=launchd")
    return 0
  fi

  if ! out="$(sudo tmutil disable 2>&1)" || [[ "$out" == *"Full Disk Access"* ]]; then
    error "Could not turn off the hourly backups: $out"
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
    ERRORS+=("Time Machine: give your terminal Full Disk Access (Settings is open), restart it, then run ./install.sh --only=launchd")
    return 0
  fi
  success "Time Machine backs up on the 1st of each month at 03:00"
  INSTALLED+=("tm-monthly LaunchDaemon")

  if [[ "$(tmutil destinationinfo 2>&1)" == *"No destinations configured"* ]]; then
    url="$(dotfiles_smb_url "$NAS_SHARE_TM")"
    info "Time Machine has no backup disk yet. Type the NAS password to use $url"
    # -p asks for the password, so it never shows up in `ps`.
    if [[ -n "$url" ]] && has_tty && sudo tmutil setdestination -p "$url"; then
      success "Backup disk: $url"
    else
      error "Time Machine still has no backup disk"
      ERRORS+=("Time Machine: no backup disk, run: sudo tmutil setdestination -p '$url'")
    fi
  fi
}

module_launchd() {
  heading "LaunchAgents"

  # ── Time Machine: monthly LaunchDaemon ────────────────────────────────────
  # Gated on HAS_TIMEMACHINE_NAS + TM_SCHEDULE_MONTHLY. Without both flags
  # set, we don't touch /Library/LaunchDaemons/ — Apple's default schedule
  # (or whatever the user already has) is left alone.
  if is_truthy "${HAS_TIMEMACHINE_NAS:-false}" && is_truthy "${TM_SCHEDULE_MONTHLY:-false}"; then
    install_tm_schedule
  else
    info "Skipping Time Machine LaunchDaemon — HAS_TIMEMACHINE_NAS / TM_SCHEDULE_MONTHLY not set."
  fi

  # ── NAS auto-mount retry: LaunchAgent ─────────────────────────────────────
  # The .inetloc Login Item (installed by 60-symlinks.sh) fires at login but
  # often loses the race with Wi-Fi association on a fresh boot. This agent
  # runs `nas-mount` which retries with backoff until the share comes up.
  # Idempotent — if the .inetloc already succeeded, nas-mount exits in ~1 ms.
  if is_truthy "${HAS_NAS:-false}"; then
    NM_PLIST_SRC="$DOTFILES/launchd/com.prometheus.nas-mount.plist"
    NM_PLIST_DST="$HOME/Library/LaunchAgents/com.prometheus.nas-mount.plist"
    if [[ -f "$NM_PLIST_SRC" ]]; then
      if [[ "$DRY_RUN" == false ]]; then
        mkdir -p "$HOME/Library/LaunchAgents"
        NM_RENDERED="$(mktemp -t nas-mount-plist.XXXXXX)"
        sed "s|__HOME__|$HOME|g" "$NM_PLIST_SRC" > "$NM_RENDERED"
        if [[ -f "$NM_PLIST_DST" ]] && cmp -s "$NM_RENDERED" "$NM_PLIST_DST"; then
          success "Already installed: NAS auto-mount retry LaunchAgent"
          SKIPPED+=("nas-mount LaunchAgent")
          rm -f "$NM_RENDERED"
        else
          info "Installing NAS auto-mount retry LaunchAgent..."
          launchctl unload "$NM_PLIST_DST" 2>/dev/null || true
          mv "$NM_RENDERED" "$NM_PLIST_DST"
          chmod 644 "$NM_PLIST_DST"
          if launchctl load "$NM_PLIST_DST"; then
            success "NAS auto-mount retry LaunchAgent loaded"
            INSTALLED+=("nas-mount LaunchAgent")
          else
            error "Failed to load $NM_PLIST_DST"
            ERRORS+=("nas-mount LaunchAgent did not load")
          fi
        fi
      else
        dry "install $NM_PLIST_DST (templated) + launchctl load"
      fi
    fi
  fi
}
