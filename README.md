# Prometheus Dotfiles

> macOS dotfiles — one Brewfile, a tiling WM, GPU terminal, and shell configs for Zsh & Fish.

[![Docs](https://img.shields.io/badge/docs-dotfiles.rafay99.com-7aa2f7?style=flat-square)](https://dotfiles.rafay99.com)
![macOS](https://img.shields.io/badge/macOS-Sequoia-black?style=flat-square&logo=apple)
![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)

**[dotfiles.rafay99.com](https://dotfiles.rafay99.com)** — full documentation, screenshots, and install reference.

## Quick Install

Paste this into your terminal — no cloning, no setup, just one command:

```bash
curl -fsSL https://dotfiles.rafay99.com/install.sh | bash
```

The script will:

1. Clone this repo into `~/dotfiles`
2. **Run the first-run config wizard** — asks a handful of questions (code dir, git identity, NAS yes/no + IP/user/share, Time Machine, archive-project) and writes your answers to `~/.config/dotfiles/local.env` (mode 0600, never committed)
3. Show the interactive module picker — pick which install modules to run (Homebrew, apps, keys and logins, symlinks, LaunchAgents, macOS tweaks, …)
4. Run each selected module — modules whose feature you said "no" to in the wizard skip themselves silently

After it finishes, open a new terminal tab and log out / back in.

### After the first install

`./install.sh` is **idempotent** — re-running it loads your existing `~/.config/dotfiles/local.env` silently (one yellow line: `→ Loaded existing config — pass --reconfigure to re-ask`) and goes straight to the module picker. **It will not re-prompt the wizard questions.**

To re-prompt the wizard (after changing NAS, fixing an email typo, flipping a feature on/off):

```bash
./install.sh --reconfigure
```

Your current values are pre-filled as the defaults — press Enter through every question you don't want to change.

To inspect or edit your config by hand:

```bash
cat ~/.config/dotfiles/local.env       # see your answers
$EDITOR ~/.config/dotfiles/local.env   # edit directly
```

The committed `local.env.example` lists every supported key with comments — a reference for what you can put in your real file.

## What's Included

| Tool | Purpose |
|------|---------|
| [Spaceman](https://anoma.ly/spaceman) | Tiling window manager |
| [Ghostty](https://ghostty.org) | GPU-accelerated terminal — tabs, splits, blur |
| [Starship](https://starship.rs) | Cross-shell prompt (Zsh + Fish) |
| [Fastfetch](https://github.com/fastfetch-cli/fastfetch) | System info on every shell open |
| [bat](https://github.com/sharkdp/bat) | Syntax-highlighted `cat` replacement |
| [eza](https://github.com/eza-community/eza) | Modern `ls` with icons |
| [fzf](https://github.com/junegunn/fzf) | Fuzzy finder — Ctrl+R, Ctrl+T |
| [lsd](https://github.com/lsd-rs/lsd) | Alternative `ls` replacement |
| [CodexBar](https://github.com/steipete/CodexBar) | AI token usage tracker in menu bar |

## How Symlinks Work

The repo **is** the source of truth. `install.sh` creates symlinks from `~/.config/*` back into this repo — every edit inside `~/dotfiles/` is instantly live, and every change is automatically tracked by git.

```
~/dotfiles/spaceman/config.toml      <── ~/Library/Application Support/Spaceman/config.toml
~/dotfiles/ghostty/config            <── ~/.config/ghostty/config
~/dotfiles/starship/starship.toml    <── ~/.config/starship.toml
~/dotfiles/fish/config.fish          <── ~/.config/fish/config.fish
~/dotfiles/zsh/.zshrc                <── ~/.zshrc
~/dotfiles/zsh/.zshenv               <── ~/.zshenv
~/dotfiles/git/.gitconfig            <── ~/.gitconfig
~/Code/loadout/AGENTS.md             <── ~/.claude/CLAUDE.md, ~/.codex/AGENTS.md, …
```

## Fresh Mac

Run the installer and select every module. It needs you at the start and at the end, and runs alone in between.

1. **Start:** it installs Homebrew, then asks for your Mac password, GitHub, EnvPilot and App Store sign-ins. Say yes to "walk away" to skip all later questions.
2. `homebrew` installs everything in the [Brewfile](Brewfile).
3. `apps` downloads the apps Homebrew doesn't carry and checks each one's developer signature.
4. `secrets` puts SSH keys, signing keys, AI proxy logins and agent configs back in place.
5. `symlinks`, `shells` and `agents` put the dotfiles, Neovim config and loadout skills where each tool looks for them.
6. `mobile` installs Xcode from the App Store, Flutter, the Android SDK with two emulators, and the iOS simulator.
7. **End:** Time Machine asks for your NAS password if it has no backup disk, and your MCP servers open their sign-in pages.

Anything that failed is listed in the summary with the command that fixes it.

By hand: ArtCraft Launcher installs PdfCraft, CADCraft and WordCraft. For Time Machine, give your terminal Full Disk Access (System Settings, Privacy & Security).

## Shell Configs

Both Zsh and Fish are fully mirrored — same PATH, same aliases, same tools.

| Feature | Zsh | Fish |
|---------|-----|------|
| Prompt | `starship init zsh` | `starship init fish` |
| Node manager | nvm | fnm (`brew install fnm`) |
| Ruby | rbenv | rbenv |
| Python | conda | conda |
| Fuzzy finder | `fzf --zsh` | `fzf --fish` |

**Shared aliases**

| Alias | Command |
|-------|---------|
| `ls` | `eza --icons=always` |
| `ll` | `eza --icons=always -la` |
| `lt` | `eza --icons=always --tree` |
| `cat` | `bat` |
| `cc` | `claude` |
| `gs` | `git status` |
| `g` | `git` |
| `gc` | `git clone` |
| `ga` | `git commit -a` |

## Useful Commands

```bash
# Install anything new in the Brewfile
brew bundle --file=~/dotfiles/Brewfile

# List installed packages that are not in the Brewfile
brew bundle cleanup --file=~/dotfiles/Brewfile

# Verify all symlinks are correct
readlink ~/.config/ghostty/config
readlink ~/.config/starship.toml
readlink ~/.config/fish/config.fish
readlink ~/.zshrc
```


## License

MIT — [rafay99-epic](https://github.com/rafay99-epic)
