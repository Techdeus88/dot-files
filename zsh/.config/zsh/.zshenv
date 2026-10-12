# ~/.config/zsh/.zshenv

# ---------- XDG base directories ----------
# Centralizes config/cache/data locations
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# config directories
export RIPGREP_CONFIG_PATH="$HOME/.config/ripgrep/.ripgreprc"
export PATH="/Applications/love.app/Contents/MacOS:$PATH"

# ---------- Editor ----------
# Default editor used by git, crontab, etc.
export EDITOR="nvim"
export VISUAL="nvim"

# ---------- Pager ----------
if command -v bat >/dev/null 2>&1; then
  export MANPAGER="bat -l man -p"
elif command -v batcat >/dev/null 2>&1; then
  export MANPAGER="batcat -l man -p"
fi

# ---------- GPG ----------
export GPG_TTY=$(tty)

# ---------- PATH ----------
# Personal binaries/scripts
export PATH="$HOME/.local/bin:$PATH"

# ---------MISC------------
export VIRTUAL_ENV_DISABLE_PROMPT=1
export STARSHIP_CONFIG="$ZDOTDIR/starship.toml"
