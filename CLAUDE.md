# Prometheus Dotfiles — Claude Context

## Documentation

The docs site has been **extracted into a separate repository**: `~/Code/prometheus-docs/` (Astro + Tailwind, deployed to [dotfiles.rafay99.com](https://dotfiles.rafay99.com)). This repo no longer ships the docs — there is no `docs/` directory, no `vercel.json`, no `middleware.js`.

- **Live site**: [dotfiles.rafay99.com](https://dotfiles.rafay99.com)
- **Source repo**: `~/Code/prometheus-docs/`
- **Content lives in**: `~/Code/prometheus-docs/src/content/docs/` (MDX files organised under `configuration/`, `installation/`, `installing/`, `questions/`, `reference/`)
- **Key pages**:
  - `configuration/maintenance.mdx` — Brewfile, gitconfig, `bin/update`, installer modules
  - `configuration/customize.mdx` — `local.env` keys and per-machine config
  - `installation/*` — install flow + portability notes
  - `questions/*` — first-run wizard reference

**When a user asks about any config, tool, or behaviour in this repo**, the authoritative explanation lives in the prometheus-docs repo. Read the relevant `.mdx` file there before changing code here — and remember to update both this repo's code/`CLAUDE.md` *and* the matching `.mdx` page in prometheus-docs when you make a change that needs to be visible to readers.

The docs repo has its own `CLAUDE.md` for site-specific architecture (Astro, Tailwind 4, Pagefind search, OG image generation, etc.). For deployment, build, and content-style conventions of the site itself, consult that file.

## Project Overview
Dotfiles for a 14" MacBook with two external 1080p monitors (27" + 24").
- **Day**: laptop only (built-in screen)
- **Evening**: docked, lid closed, two external monitors

## Structure

```
dotfiles/
├── atuin/
│   └── config.toml             # shell history, local-only, Ctrl+R bound, up-arrow untouched
├── bin/
│   ├── killport                # kill whatever's on a TCP port
│   ├── update                  # one-command updater (git pull + brew + bun + npm)
│   ├── clean-node-modules      # scan $PWD for node_modules, show sizes, delete after confirm
│   └── bigfiles                # rank largest source files (by line count); skips deps/builds; --cloc passthrough
├── fastfetch/                  # system info banner config
├── fish/
│   ├── config.fish
│   ├── completions/
│   └── functions/              # killport · dev · etc.
├── ghostty/                    # GPU terminal config
├── git/.gitconfig              # delta diffs · sensible defaults · aliases
├── local.env.example                # template reference for ~/.config/dotfiles/local.env
├── bin/lib/dotfiles-config.sh        # shared loader; defines all config vars + defaults
├── lsd/                        # better-ls config
├── spaceman/config.toml        # tiling WM rules (symlinked to ~/Library/Application Support/Spaceman/)
├── vscode/                     # settings and keys for VS Code and Cursor
├── starship/                   # prompt config
├── zsh/
│   ├── .zshrc                  # interactive shell config
│   ├── .zprofile               # login shell — brew shellenv
│   └── .zshenv                 # every shell — PATH, EnvPilot MCP key from the Keychain
├── Brewfile                    # every package and app Homebrew carries
├── install.sh                  # orchestrator — parses flags, picks modules, runs them in order
├── install.d/                  # installer modules — each defines module_<name>()
│   ├── 00-lib.sh               # shared helpers: colors, logging, link, brew_*, npm_install
│   ├── 01-modules.sh           # the module list, and --only
│   ├── 05-configure.sh         # first-run + --reconfigure wizard; writes ~/.config/dotfiles/local.env
│   ├── 10-prereqs.sh           # always-on: macOS check, Xcode CLT, banner
│   ├── 15-signin.sh            # Mac password and sign-ins, asked up front
│   ├── 20-homebrew.sh          # Homebrew + Brewfile + Node (nvm) + Bun
│   ├── 40-shells.sh            # fzf-tab, NvChad
│   ├── 50-apps.sh              # Apps and CLIs Homebrew doesn't carry (signature-checked downloads)
│   ├── 55-secrets.sh           # Restores keys and logins from EnvPilot
│   ├── 58-mobile.sh            # Xcode, Flutter (fvx), Android SDK + emulators, iOS simulator
│   ├── 60-symlinks.sh          # All `link` calls — the heart of dotfiles management
│   ├── 62-editors.sh           # VS Code and Cursor: settings, keys, Cursor's extensions
│   ├── 65-agents.sh            # Clones loadout, links skills + AGENTS.md into every AI agent
│   └── 80-macos.sh             # Mac name, firewall, trackpad, Dock, Finder, …
├── macos/
│   └── no-apple-intelligence.mobileconfig  # profile the user approves; 80-macos.sh opens it
├── man/
│   └── install.1               # real groff man page with framed ASCII logo (--man flag)
└── CLAUDE.md                   # this file
```

## Key Decisions

### Local config — `~/.config/dotfiles/local.env`
Per-machine values live in one file outside this repo, mode 0600, written by a short wizard (`install.d/05-configure.sh`) on the first run: `CODE_DIR`, `GIT_USER_NAME`, `GIT_USER_EMAIL`, `COMPUTER_NAME`.

- `./install.sh --reconfigure` asks again, with the current values as defaults.
- `bin/lib/dotfiles-config.sh` loads it and holds the defaults. `COMPUTER_NAME` defaults to "Prometheus Macbook".
- `local.env.example` documents every key.
- **Git identity**: the wizard writes `~/.gitconfig.local`, which the committed `git/.gitconfig` includes. No personal name or email is in the repo.
- **Shell aliases**: per-project shortcuts live in `~/.config/dotfiles/aliases.local.{sh,fish}`. The committed shellrcs never reference user-specific projects.

### One Brewfile, no per-app prompts
- `Brewfile` lists every package and app. To add or drop one, edit that file. There are no Y/N prompts for apps.
- Third-party taps need `trusted: true`, or Homebrew refuses to load them on a fresh machine.
- The tiling WM is `anomalyco/tap/spaceman`. Plain `spaceman` is an unrelated app.
- Tagged lines install first, while the user is at the keyboard: `[signin]` for the sign-in tools, `[password]` for casks that need the Mac password (`.pkg` installers, or files in `/usr/local`). `brew` throws away the cached sudo password each time a cask needs it, so `keep_sudo` can't cover them. Tag any new cask like that.
- The `[password]` apps go after the sign-ins: Tailscale opens itself once installed and its windows cover the Terminal.
- `swiftlint` is installed by `58-mobile.sh`, because Homebrew refuses it until Xcode is there.
- Databases are installed but never started at login. Use `brew services run <name>`.
- Apps Homebrew doesn't carry go in `install.d/50-apps.sh` with their Apple team ID. A download with a different signature is not installed.

### One installer flow, nobody waits in the middle
- `./install.sh` does everything. There is no menu and there are no per-setting questions. `--only=a,b` is for repairing one part. Don't add modes back.
- Anything that asks goes in `15-signin.sh` at the start, or after all modules at the end (the MCP sign-ins). It ends by setting `SIGN_INS_DONE`, and from then on a skipped sign-in is reported, never asked again.
- No Apple account signed in: `module_signin` says so, opens the App Store and exits before installing anything. Signing in is the user's job, so never wait for it. `apple_signed_in` looks for traces of a sign-in, because macOS has no command for it.
- Restart points (`01-modules.sh`): a module that adds nothing to `ERRORS` is marked done, and the next run skips it. So a module must add to `ERRORS` whenever something is missing, not only `warn`. New commits, local edits, new answers or `--reconfigure` start over, and `--only` ignores them.
- `retry_failed` runs every module that added errors once more, before `macos`. So a module must work when it runs twice in one run, and must not keep state from the first try.
- `10-prereqs.sh` stops when there is no internet or too little disk space. `needed_gb` holds the sizes, measured on a finished Mac. Update them when something big is added or dropped.
- `link` moves whatever is in the way to `<name>.bak.<date>`, links included.
- `notify_user` tells the user once per run that it is done, has a question or stopped. `prompt` calls it by itself. `install.sh` owns the `EXIT` and `INT` traps, so don't set them in a module.
- `keep_sudo` runs a background loop until the installer exits, so never use a bare `wait`. Wait for specific PIDs.
- Use `fetch`, not `curl`, for downloads: it gives up when a transfer stalls.
- `install.sh` runs `caffeinate`, or the Mac sleeps halfway through. Once an App Store install times out, the later ones are skipped, or Xcode would wait two hours.
- With `curl | bash`, stdin is the rest of the script. `install.sh` switches stdin to the terminal by its real name (`/dev/ttys001`), because Bun programs such as `claude` crash on `/dev/tty`. Don't redirect commands from `/dev/tty`. Also, the wizard saves nothing when there is no terminal.
- Three-finger swipe up needs three-finger drag off. macOS can't do both.
- Apple Intelligence is turned off by a profile, because macOS 27 has no `defaults` key for it. Don't add `allowAssistant` to it: that can break Spotlight.

### Secrets restore
- `install.d/55-secrets.sh` downloads an EnvPilot project to `~/.local/share/dotfiles/vault` and copies each file to its home (`vault_dest` holds the mapping).
- It fetches files one at a time because `envpilot files pull` returns a server error on a large project.
- It also merges the saved MCP servers into `~/.claude.json` and runs `claude mcp login` for the ones that use a browser login.
- The project is picked in EnvPilot's prompt. Don't write its name in this repo: the repo is public.
- The first restore asks once whether to replace files already on the Mac. After it, `$VAULT_DIR/.restored` exists and existing files are kept, because their logins can be newer.

### VS Code and Cursor
- Both use `vscode/`. `62-editors.sh` merges `settings.json` into each editor's own file and does not link it: extensions save things like database connections there, and this repo is public. Our values win, other settings stay. `keybindings.json` is a link.
- `settings.json` has to stay plain JSON without comments, because `jq` reads it.
- Cursor's app and cask are called Grok Build. Its command (`cursor`) and settings folder (`Cursor`) kept their names.
- Extensions go in the Brewfile. Homebrew installs them in VS Code only, so `62-editors.sh` installs them in Cursor. CI fails when one is deprecated: replace it with the one its page names, after checking who publishes that.

### Atuin (shell history)
- Configured in `atuin/config.toml`, symlinked by `install.sh` to `~/.config/atuin/config.toml`.
- **Local-only** — `auto_sync = false`. No account, no server. To switch to sync later: `atuin register` then flip `auto_sync = true`.
- Init in both shells: `atuin init {zsh,fish} --disable-up-arrow` — Ctrl+R is replaced by Atuin's TUI; up-arrow does not open Atuin.

### Zsh starts fast, keep it that way
- About 85 ms to the first prompt. Don't add `eval "$(tool init zsh)"` to `zsh/.zshrc`: use `_cached`, which saves the output and makes it again when the tool or the file changes.
- `nvm.sh` takes 200 ms, so it loads on the first `nvm` command. `node` and `npm` are on PATH without it.
- `RPROMPT` is drawn by Zsh. Starship's own `right_format` starts a second process for every prompt (Fish still uses it).
- Starship's `sudo` module stays off: it runs `sudo -n true` for every prompt, which keeps the sudo password cached.
- `↑` searches the history for what is typed (zsh-history-substring-search), as Fish does. On an empty line it is the normal history.
- `~/.hushlogin` hides the "Last login" line. `40-shells.sh` creates it.
- In Ghostty, `⌥` with a number belongs to Spaceman (workspaces). Don't bind it.

### Flutter versions: fvx, not a dotfiles script
- Handled by **fvx** (`~/Code/fvx`, `brew "rafay99-epic/apps/fvx"` in `Brewfile`). `fvx setup` puts `flutter`/`dart` shims at `$HOME/.fvx/shims` first on PATH (lines in `~/.zshenv`, `zsh/.zshrc`, `fish/config.fish`). Each call resolves the SDK from the current folder (`.fvmrc`, `pubspec.yaml`, ...), falling back to the `~/.flutter-sdk/current` symlink (`fvx default`).
- SDKs live in `~/.flutter-sdk/<version>/flutter`. Nothing in this repo puts an SDK `bin/` on PATH; the shims do it.
- The old `bin/flutter-switch` script and its completions were removed. Don't bring them back.


### Cross-machine portability — no hardcoded usernames
- **Rule:** no config file in this repo may contain `/Users/<username>/` or any other absolute path that bakes in the author's environment. Use `$HOME` / `~` / `fish_add_path $HOME/...` instead.
- **Why:** the repo is cloned across multiple Macs with different usernames. A hardcoded `/Users/prometheus/...` PATH entry silently resolves to nothing on a fresh machine — the failure is invisible (the binary just isn't on `$PATH`) and painful to track down.
- **Coverage:** the rule applies to `zsh/.zshrc`, `fish/config.fish`, and any other file that gets symlinked or read at runtime.
- **`install.sh`:** uses `$HOME` and `$DOTFILES` throughout. Never assumes the repo lives at `~/dotfiles` — it resolves its own path via `${BASH_SOURCE[0]}`.
- **Maintainer metadata (`.github/SECURITY.md`, `.github/CODE_OF_CONDUCT.md`)** still references the repo owner's contact email. That's intentional — these are GitHub "report-an-issue" files and DO need a real contact. Forks should edit them to point at the fork's maintainer.

### Script & config quality standards (CI-enforced)
Any new or modified shell script or Brewfile must pass these checks **before commit**. The same checks run on every push/PR via `.github/workflows/{shellcheck,brewfile-check}.yml`, and a red CI on `main` is treated as a release blocker.

After changing the installer, run `./tests/installer.sh` on a Mac. It takes seconds and installs nothing. Don't run the installer on GitHub Actions: its Macs have too little disk space and no accounts. A real install is tested in a virtual machine.

- **Shell scripts** (`install.sh`, `install.d/`, anything in `bin/`):
  ```bash
  shellcheck -x -S style install.sh install.d/*.sh bin/lib/*.sh tests/*.sh $(grep -lE '^#!.*(bash|sh)$' bin/* 2>/dev/null)
  ```
  Must exit 0. `-S style` means warnings and info-level findings also fail — not just errors. Use inline `# shellcheck disable=SCxxxx` **only** with a short comment justifying *why* the lint is wrong (e.g. tilde-as-display-label in `install.sh:930`).
- **Brewfile**:
  ```bash
  brew bundle check --file=Brewfile --verbose
  ```
  This only shows what is missing on your Mac. CI looks every name up in Homebrew and the VS Code marketplace, which catches renamed/removed formulae before someone re-runs `install.sh` on a fresh machine and discovers it the hard way.
- **From this point onward** — any script Claude writes for this repo must meet the bar above. Run the relevant check locally and confirm it passes before reporting the task done. Don't silence findings with `# shellcheck disable` to make CI green; either fix the code or justify the disable in the same line's comment.
- **Release notes:** Commit messages drive `git-cliff` (`cliff.toml`). Push a tag like `v0.2.0` and `.github/workflows/release.yml` runs git-cliff to group commits since the previous tag by Conventional Commits prefix (`feat:` → Features, `fix:` → Fixes, `chore:` → Maintenance, `docs:` → Docs, `refactor:` → Refactor, `ci:` → CI), then publishes a GitHub Release with that body, marked Latest. **No PRs required** — direct commits to `main` are picked up. Cut a release with `git tag v0.2.0 && git push --tags`.

### Docs are multi-page, not a SPA
Static HTML + Tailwind CDN + ~700 lines of vanilla JS in `script.js`. **No React, no build step.** The cost of a framework was assessed and rejected — the site is content, not an app. See decision rationale in conversation history (or just compare bundle sizes).

## Install

```bash
./install.sh                    # set up everything
./install.sh --dry-run          # show what it would do, change nothing
./install.sh --reconfigure      # ask the setup questions again
./install.sh --only=mobile      # repair one part
./install.sh --man              # man page (man/install.1)
```

Safe to re-run. Must work in the stock `/bin/bash` 3.2, since that is all a fresh Mac has.

New module: add `install.d/NN-name.sh` defining `module_name()`, its name in `01-modules.sh`, and a `should_run` block in `install.sh`.

## Shells
Both zsh (`zsh/.zshrc`) and fish (`fish/config.fish`) are kept in sync.
Fish functions live in `fish/functions/` and are symlinked to `~/.config/fish/functions/`.

## Deployment
This repo is not deployed anywhere — it's pure dotfiles. The documentation site that used to live in `docs/` was moved to `~/Code/prometheus-docs/` (see the **Documentation** section at the top) and is deployed from that repo. Nothing in this repo needs CI/CD beyond the lint workflows already in `.github/workflows/`.
