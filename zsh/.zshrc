# =============================================================================
# zsh/.zshrc: interactive Zsh. Fish mirrors it in fish/config.fish.
# =============================================================================
# Order matters: PATH, completion, fzf-tab, autosuggestions, highlighting,
# history search, and zoxide near the end because it replaces `cd`.

# ── Cached init scripts ──────────────────────────────────────────────────────
# _cached <tool> <command...>: sources what <command> prints. Tools like
# starship print the same script every time, so it is saved in ~/.cache/zsh and
# only made again when the tool or this file changes. The first line of the
# saved file is the tool's real path, which has the version in it.
_cached() {
  local bin=${commands[$1]:A} file="$HOME/.cache/zsh/$1.zsh" saved_for script
  shift
  [[ -n $bin ]] || return 0
  [[ -r $file ]] && read -r saved_for <"$file"
  if [[ $saved_for != "# $bin" || $bin -nt $file || $HOME/.zshrc -nt $file ]]; then
    script="$("$@")" || return 0
    mkdir -p "$HOME/.cache/zsh"
    print -r -- "# $bin"$'\n'"$script" >|"$file"
  fi
  source "$file"
}

# ── PATH ─────────────────────────────────────────────────────────────────────
export LANG=en_US.UTF-8
export BUN_INSTALL="$HOME/.bun"
export ANDROID_HOME="$HOME/Library/Android/sdk"
export NVM_DIR="$HOME/.nvm"

# Node: the version of nvm's `default` alias (lts/* → lts/krypton → v24.1.0),
# or the newest installed one. nvm itself takes ~200 ms, so it loads on first use.
_node=default
while [[ -r "$NVM_DIR/alias/$_node" ]]; do _node=$(<"$NVM_DIR/alias/$_node"); done
_nodes=("$NVM_DIR/versions/node/$_node/bin"(N-/) "$NVM_DIR"/versions/node/*/bin(N-/nOn))
nvm() {
  unfunction nvm
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    source "$NVM_DIR/nvm.sh"
  elif [[ -s /opt/homebrew/opt/nvm/nvm.sh ]]; then
    source /opt/homebrew/opt/nvm/nvm.sh
  fi
  nvm "$@"
}

# The code folder you chose in the installer (its other answers stay in here).
() {
  local GIT_USER_NAME GIT_USER_EMAIL COMPUTER_NAME file="$HOME/.config/dotfiles/local.env"
  [[ -r $file ]] && source "$file"
  : ${CODE_DIR:=$HOME/Code}
}

# (N-/) leaves out folders that don't exist. The first match wins.
typeset -U path fpath
path=(
  $CODE_DIR/loadout/bin(N-/)
  $HOME/.cubic/bin(N-/)
  $HOME/.opencode/bin(N-/)
  $HOME/.kimi-code/bin(N-/)
  $HOME/.bun/bin(N-/)
  $HOME/.rbenv/shims(N-/) # enough for ruby, gem and bundle
  $HOME/.rbenv/bin(N-/)
  /opt/homebrew/opt/openjdk@17/bin(N-/)
  $HOME/.local/bin
  ${_nodes[1]}
  /opt/homebrew/bin
  /opt/homebrew/sbin
  $HOME/.cargo/bin(N-/)
  $path
  $HOME/.maestro/bin(N-/)
  $ANDROID_HOME/emulator(N-/)
  $ANDROID_HOME/platform-tools(N-/)
  $HOME/.lmstudio/bin(N-/)
)
unset _node _nodes

# Flutter/Dart shims: resolve the SDK per folder (.fvmrc, pubspec, ...), falling
# back to ~/.flutter-sdk/current. `fvx setup` rewrites the block below, so keep
# comments out of it.
# --- fvx ---
export PATH="$HOME/.fvx/shims":"$PATH"
# --- end fvx ---

# Convex account for this folder (see convex-switch below). Takes 10 ms, so it
# starts here and is read at the end.
(( $+commands[cvx] )) && exec {_cvx_fd}< <(command cvx activate -q --env)

# rbenv: the shims above do the work. `rbenv init` only adds `rbenv shell`.
rbenv() { unfunction rbenv; eval "$(command rbenv init - zsh)"; rbenv "$@"; }

# ── History ──────────────────────────────────────────────────────────────────
# Used by the grey suggestions and by ↑. Ctrl+R uses Atuin's own history.
HISTSIZE=100000
SAVEHIST=100000
setopt INC_APPEND_HISTORY     # saved right away, not when the shell closes
setopt HIST_FCNTL_LOCK        # no lock file: a killed shell leaves one behind,
                              # and the next ones wait seconds for it
setopt HIST_IGNORE_ALL_DUPS   # keep only the latest of the same command
setopt HIST_IGNORE_SPACE      # a space in front keeps a command out of it
setopt HIST_REDUCE_BLANKS

setopt INTERACTIVE_COMMENTS   # pasted commands can contain # comments
setopt AUTO_CD                # `..` or a folder name alone goes there

# ── Prompt ───────────────────────────────────────────────────────────────────
# Starship draws the left side. By default it also starts once more for every
# prompt to draw the clock, and once for PROMPT2 (an unfinished command).
_starship_init() { starship init zsh --print-full-init | grep -v '^PROMPT2=' }
_cached starship _starship_init
RPROMPT='%F{#565f89}%D{%H:%M}%f'
PROMPT2='%F{#565f89}∙%f '
unfunction _starship_init

# ── fzf and Atuin ────────────────────────────────────────────────────────────
export FZF_DEFAULT_OPTS="--color=fg:#CBE0F0,bg:#011628,hl:#B388FF,fg+:#CBE0F0,bg+:#143652,hl+:#B388FF,info:#06BCE4,prompt:#2CF9ED,pointer:#2CF9ED,marker:#2CF9ED,spinner:#2CF9ED,header:#2CF9ED"
_cached fzf fzf --zsh
# Ctrl+R opens Atuin. ↑ keeps the normal history. Config: atuin/config.toml
_cached atuin atuin init zsh --disable-up-arrow

# ── Completion ───────────────────────────────────────────────────────────────
# The full check (~20 ms) runs once a day, or when this file changes. Otherwise
# the saved list is used. For a tool you just installed, delete ~/.zcompdump.
fpath=($HOME/.docker/completions(N-/) $HOME/.bun(N-/) /opt/homebrew/share/zsh/site-functions $fpath)
autoload -Uz compinit
_dump=("$HOME"/.zcompdump(N.mh-24))
if [[ -n $_dump && $_dump -nt $HOME/.zshrc ]]; then
  compinit -C -d "$HOME/.zcompdump"
else
  # compinit leaves the date alone when nothing changed, and would then run the
  # full check in every new shell.
  compinit -d "$HOME/.zcompdump" && touch "$HOME/.zcompdump"
fi
unset _dump

zstyle ':completion:*' matcher-list 'm:{a-z-}={A-Z_}' # doc finds Documents
zstyle ':completion:*' menu no
zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*:descriptions' format '[%d]'

# Tab opens an fzf list with a preview. Cloned by install.d/40-shells.sh.
if [[ -f "$HOME/.local/share/zsh/fzf-tab/fzf-tab.plugin.zsh" ]]; then
  source "$HOME/.local/share/zsh/fzf-tab/fzf-tab.plugin.zsh"
  zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza --icons=always --tree --level=2 --color=always $realpath 2>/dev/null || ls -la $realpath'
  zstyle ':fzf-tab:complete:(bat|cat|less|vim|nvim|code):*' fzf-preview 'bat --style=numbers --color=always --line-range :200 $realpath 2>/dev/null || cat $realpath'
  zstyle ':fzf-tab:*' switch-group ',' '.'
fi

# ── Suggestions, colors, history search ──────────────────────────────────────
_plugins=/opt/homebrew/share
if [[ -f $_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#565f89'
  ZSH_AUTOSUGGEST_MANUAL_REBIND=1 # set its keys up once, not at every prompt
  source $_plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  bindkey '^F' autosuggest-accept
  bindkey '^[[C' forward-char # don't let → trigger accept-or-forward bug
fi
[[ -f $_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
  source $_plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
if [[ -f $_plugins/zsh-history-substring-search/zsh-history-substring-search.zsh ]]; then
  source $_plugins/zsh-history-substring-search/zsh-history-substring-search.zsh
  # ↑ and ↓ find commands that contain what you typed, as in Fish. On an empty
  # line they walk the history as usual. Not Ctrl+↑: that is Mission Control.
  # Two codes per key, because terminals send either one.
  bindkey '^[[A' history-substring-search-up
  bindkey '^[OA' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
  bindkey '^[OB' history-substring-search-down
fi
unset _plugins

# ── Aliases ──────────────────────────────────────────────────────────────────
alias cc="claude --dangerously-skip-permissions"
alias scrcpy120="scrcpy --video-codec=h265 --max-size=1920 --max-fps"
alias mirror="$HOME/dotfiles/bin/phone-mirror" # waits for the phone on USB

alias gs="git status"
alias g="git"
alias gc="git clone"
alias ga="git add ." # this folder, with hidden and deleted files
alias branch="git branch -r"
gm() { git commit -m "$1" && git push }

# dev [folder]: go to your code folder or one in it. `dev full stack` → ~/Code/full stack
dev() { cd "$CODE_DIR${*:+/$*}" }
_dev() { _path_files -W "$CODE_DIR" -/ }
compdef _dev dev

# ── eza (ls) ─────────────────────────────────────────────────────────────────
export EZA_BASE="--icons=always --group-directories-first --classify=auto --color=always --color-scale=all --color-scale-mode=gradient --hyperlink"
export EZA_ICON_SPACING=2
# Tokyo Night colors, in LS_COLORS syntax. First match wins.
export EZA_COLORS="\
di=1;38;2;122;162;247:\
ex=1;38;2;158;206;106:\
ln=38;2;125;207;255:\
or=38;2;247;118;142:\
pi=38;2;224;175;104:\
so=38;2;187;154;247:\
bd=38;2;255;158;100:\
cd=38;2;255;158;100:\
ur=38;2;224;175;104:uw=38;2;255;158;100:ux=38;2;158;206;106:ue=38;2;158;206;106:\
gr=38;2;224;175;104:gw=38;2;255;158;100:gx=38;2;158;206;106:\
tr=38;2;224;175;104:tw=38;2;255;158;100:tx=38;2;158;206;106:\
ga=38;2;158;206;106:gm=38;2;224;175;104:gd=38;2;247;118;142:gv=38;2;187;154;247:gt=38;2;125;207;255:\
xx=38;2;86;95;137:da=38;2;125;207;255:sn=38;2;224;175;104:sb=38;2;255;158;100:\
uu=38;2;187;154;247:un=38;2;86;95;137:gu=38;2;187;154;247:gn=38;2;86;95;137:\
*.md=1;38;2;187;154;247:*.markdown=1;38;2;187;154;247:*.rst=38;2;187;154;247:\
*.txt=38;2;192;202;245:*.pdf=38;2;247;118;142:\
*.json=38;2;255;158;100:*.jsonc=38;2;255;158;100:*.toml=38;2;255;158;100:\
*.yaml=38;2;255;158;100:*.yml=38;2;255;158;100:*.ini=38;2;255;158;100:\
*.conf=38;2;255;158;100:*.cfg=38;2;255;158;100:*.env=1;38;2;247;118;142:\
*.js=38;2;224;175;104:*.mjs=38;2;224;175;104:*.cjs=38;2;224;175;104:*.jsx=38;2;224;175;104:\
*.ts=38;2;125;207;255:*.tsx=38;2;125;207;255:\
*.py=38;2;125;207;255:*.rs=38;2;255;158;100:*.go=38;2;125;207;255:*.rb=38;2;247;118;142:\
*.lua=38;2;122;162;247:*.fish=38;2;158;206;106:*.sh=38;2;158;206;106:\
*.zsh=38;2;158;206;106:*.bash=38;2;158;206;106:\
*.c=38;2;125;207;255:*.h=38;2;125;207;255:*.cpp=38;2;125;207;255:\
*.swift=38;2;255;158;100:*.kt=38;2;187;154;247:*.dart=38;2;125;207;255:\
*.html=38;2;255;158;100:*.css=38;2;125;207;255:*.scss=38;2;187;154;247:\
*.vue=38;2;158;206;106:*.svelte=38;2;255;158;100:\
*.png=38;2;187;154;247:*.jpg=38;2;187;154;247:*.jpeg=38;2;187;154;247:\
*.webp=38;2;187;154;247:*.gif=38;2;187;154;247:*.svg=38;2;187;154;247:*.ico=38;2;187;154;247:\
*.mp4=1;38;2;187;154;247:*.mkv=1;38;2;187;154;247:*.mov=1;38;2;187;154;247:\
*.mp3=38;2;224;175;104:*.wav=38;2;224;175;104:*.flac=38;2;224;175;104:\
*.zip=1;38;2;247;118;142:*.tar=1;38;2;247;118;142:*.gz=1;38;2;247;118;142:\
*.tgz=1;38;2;247;118;142:*.bz2=1;38;2;247;118;142:*.xz=1;38;2;247;118;142:\
*.7z=1;38;2;247;118;142:*.rar=1;38;2;247;118;142:\
*.dmg=38;2;247;118;142:*.iso=38;2;247;118;142:\
*.lock=38;2;86;95;137:*.log=38;2;86;95;137:*.bak=38;2;86;95;137:*.tmp=38;2;86;95;137:\
.DS_Store=38;2;86;95;137:\
*Dockerfile=38;2;125;207;255:*Makefile=38;2;255;158;100:\
*README.md=1;4;38;2;158;206;106:*LICENSE=38;2;224;175;104"

# Only for people. Agent shells (no terminal, or CLAUDECODE set) keep the plain
# cat and ls: no color codes in their output, and no need for bat or eza.
if [[ -z $CLAUDECODE && -t 1 ]]; then
  alias cat="bat"
  _long="eza $EZA_BASE --long --header --git --time-style=relative"
  alias ls="$_long"
  alias ll="$_long"
  alias la="$_long --all"
  alias lla="$_long --all"
  alias lr="$_long --sort=modified --reverse"
  alias lS="$_long --sort=size --reverse"
  alias lg="$_long --git-repos"
  alias ld="eza $EZA_BASE --long --header --only-dirs"
  alias l="eza $EZA_BASE --oneline"
  alias lG="eza $EZA_BASE"
  # Trees have a depth limit, because node_modules has none.
  alias lt="eza $EZA_BASE --tree --level=2"
  alias lt3="eza $EZA_BASE --tree --level=3"
  alias lta="eza $EZA_BASE --tree --level=2 --all --git-ignore"
  alias ltd="eza $EZA_BASE --tree --level=2 --only-dirs"
  unset _long
fi

# ── zoxide ───────────────────────────────────────────────────────────────────
# `cd foo` jumps to the best match among the folders you use, `cdi` opens a list.
_cached zoxide zoxide init zsh --cmd cd

# --- convex-switch ---------------------------------------------------------
# Auto-activate the linked Convex account when you cd into a project, and
# re-sync at the prompt if another terminal switched the global config.
__CVX_STAMP="${TMPDIR:-/tmp}/.cvx-stamp-${USER:-u}-$$"
_convex_switch_hook() {
  (( $+commands[cvx] )) || return 0
  eval "$(command cvx activate -q --env)"
  : >| "$__CVX_STAMP"
}
_convex_switch_precmd() {
  [[ "${CVX_HOME:-$HOME}/.convex/config.json" -nt "$__CVX_STAMP" ]] && _convex_switch_hook
}
autoload -Uz add-zsh-hook 2>/dev/null &&
  add-zsh-hook chpwd _convex_switch_hook &&
  add-zsh-hook precmd _convex_switch_precmd
# Once for the current folder: read what the one started above printed.
if [[ -n $_cvx_fd ]]; then
  eval "$(<&$_cvx_fd)"
  exec {_cvx_fd}<&-
  unset _cvx_fd
  : >| "$__CVX_STAMP"
fi
# --- end convex-switch -----------------------------------------------------

# Your own shortcuts for this Mac only, for example: alias blog="cd ~/Code/blog"
[[ -r "$HOME/.config/dotfiles/aliases.local.sh" ]] &&
  source "$HOME/.config/dotfiles/aliases.local.sh"
unfunction _cached
