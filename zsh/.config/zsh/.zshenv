# vim: ft=zsh
# ~/.config/zsh/.zshenv

# -- -- -- -- -- XDG base directories -- -- -- -- --
# Centralizes config / cache / data locations
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

#-- -- -- -- -- PATH -- -- -- -- --
# Dedupe so nested shells don't keep stacking entries
typeset -U path PATH
path=(
  $HOME/.local/bin
  $HOME/.cargo/bin
  /opt/homebrew/opt/rustup/bin
  /opt/homebrew/bin
  /opt/homebrew/sbin
  /opt/homebrew/opt/sqlite/bin
  /opt/local/bin
  /opt/local/sbin
  /Applications/love.app/Contents/MacOS
  # /opt/homebrew/opt/llvm/bin
  $path
)
export PATH

# config directories
export RIPGREP_CONFIG_PATH="$XDG_CONFIG_HOME/ripgrep/.ripgreprc"

# ---------- Editor -- -- -- -- --
#Default editor used by git, crontab, etc.
export EDITOR="nvim"
export VISUAL="nvim"

# ---------- Pager ----------
if command -v bat > /dev/null 2>&1; then
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
elif command -v batcat > /dev/null 2>&1; then
  export MANPAGER="sh -c 'col -bx | batcat -l man -p'"
fi

#-- -- -- -- - MISC -- -- -- -- -- --
export VIRTUAL_ENV_DISABLE_PROMPT=1
export STARSHIP_CONFIG="$ZDOTDIR/starship.toml"

# export LDFLAGS="-L/opt/homebrew/opt/llvm/lib"
# export CPPFLAGS="-I/opt/homebrew/opt/llvm/include"
# export CMAKE_PREFIX_PATH="/opt/homebrew/opt/llvm"

. "/Users/techdeus/Library/Application Support/bob/env/env.sh"
