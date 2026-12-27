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
2. Ask four things: your code folder, git name, git email and a name for this Mac
3. Check that your Apple account is signed in, then ask for GitHub, EnvPilot and your Mac password
4. Install and set up everything by itself, then open the MCP sign-in pages at the end

After it finishes, open a new terminal tab and log out / back in.

### After the first install

Run `./install.sh` again any time. It skips what is done, applies the macOS settings again, and keeps your logins.

```bash
./install.sh --dry-run        # show what it would do
./install.sh --reconfigure    # ask the four questions again
./install.sh --only=mobile    # repair one part
```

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

The repo **is** the source of truth. `install.sh` creates symlinks from `~/.config/*` back into this repo — every edit inside `~/dotfiles/` is instantly live, and every change is automatically tracked by git. A file or link already in that place is renamed to `<name>.bak.<date>`.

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

Run `./install.sh`. It needs you for the first few minutes and at the end, and runs alone in between. A sound and a window tell you when it is done or needs you. It first checks that you are online and have enough free space, about 80 GB on a new Mac.

1. **You:** the four questions, GitHub and EnvPilot sign-ins, then your Mac password. If your Apple account is not signed in, the installer opens the App Store and stops. Sign in and run it again.
2. `homebrew` installs everything in the [Brewfile](Brewfile).
3. `apps` downloads the apps Homebrew doesn't carry and checks each one's developer signature.
4. `secrets` puts SSH keys, signing keys, AI proxy logins and agent configs back in place.
5. `symlinks`, `shells`, `editors` and `agents` put the dotfiles, Neovim config, VS Code and Cursor settings and loadout skills where each tool looks for them.
6. `mobile` installs Xcode from the App Store, Flutter, the Android SDK with two emulators, and the iOS simulator.
7. `macos` names the Mac, turns on the firewall, sets up the trackpad, Dock, Finder, menu bar and more, and opens the profile that turns off Apple Intelligence. Approve it in System Settings.
8. **You:** your MCP servers open their sign-in pages.

A part that fails is tried once more before the end. Anything still wrong is listed in the summary with the command that fixes it. Run `./install.sh` again and it continues with the parts that are not done. ArtCraft Launcher installs PdfCraft, CADCraft and WordCraft from its own window.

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
