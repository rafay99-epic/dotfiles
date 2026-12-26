# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:$HOME/.docker/bin"
# End of Docker Desktop section.

# What `brew shellenv zsh` prints, written out because running it takes 7 ms.
# Its completions folder is added in .zshrc.
export HOMEBREW_PREFIX=/opt/homebrew HOMEBREW_CELLAR=/opt/homebrew/Cellar HOMEBREW_REPOSITORY=/opt/homebrew
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"

# Homebrew: update manually (`brew update` / `brew upgrade`), never on every command.
export HOMEBREW_NO_AUTO_UPDATE=1   # skip the background auto-update on each brew invocation
export HOMEBREW_NO_ENV_HINTS=1     # silence the "$HOMEBREW_..." env-hint footer

# Hermes Agent — ensure ~/.local/bin is on PATH
export PATH="$HOME/.local/bin:$PATH"

# .NET global tools and the local SQL Server CLI
export PATH="$PATH:$HOME/.dotnet/tools:$HOME/.sqlserver-mac/bin:$HOME/.sqlserver-mac-dev/bin"
