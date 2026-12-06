# vim: ft=zsh

# {Powerful zsh configuration}
# Author: Marlon Sullivan
# Github: https://github.com/techdeus88
#
# Uses:
#   Plugin manager: zinit (Homebrew)
#   Plugins:        zsh-completions, fzf-tab, deja, zsh-syntax-highlighting
#   Prompt:         oh-my-posh (or starship)
#   Navigation:     zoxide, fzf, fd
#   CLI tools:      eza, bat, nvim, ripgrep
#   Node:           nvm
export DYLD_LIBRARY_PATH="$(brew --prefix)/lib:$DYLD_LIBRARY_PATH"
# GPG needs the terminal; only meaningful in interactive shells
export GPG_TTY=$TTY

# =========================================================
# Homebrew
# =========================================================
[[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv)"

# Cache/state locations (fallbacks in case .zshenv wasn't read)
ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
ZSH_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/zsh"
mkdir -p "$ZSH_CACHE_DIR" "$ZSH_STATE_DIR"

# =========================================================
# zinit
# =========================================================
source /opt/homebrew/opt/zinit/zinit.zsh

# =========================================================
# Completion
# =========================================================
zinit light zsh-users/zsh-completions

zstyle ':completion:*' cache-path "$ZSH_CACHE_DIR/zcompcache"
fpath+=~/.zfunc
autoload -Uz compinit
compinit -d "$ZSH_CACHE_DIR/zcompdump"
zinit cdreplay -q

# Load zsh-vi-mode (once: re-sourcing makes its zle-line-finish wrapper call itself)
(( ${+functions[zvm_init]} )) || zinit light jeffreytse/zsh-vi-mode

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza --icons --color=always $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'eza --icons --color=always $realpath'

# =========================================================
# deja (history suggestions) — loads right after the first prompt
# =========================================================
export DEJA_ACCEPT_KEY=^L
export DEJA_CYCLE_KEY=^N
export DEJA_CYCLE_FUZZY_KEY=
export DEJA_CYCLE_FUZZY_KEY_BACK=
export DEJA_TOGGLE_EMPTY_KEY=

zinit ice wait"0" lucid depth=1 pick"deja.plugin.zsh"
zinit light Giammarco-Ferranti/deja

# =========================================================
# History
# =========================================================
HISTFILE="$ZSH_STATE_DIR/history"
HISTSIZE=100000
SAVEHIST=100000
FUNCNEST=100

setopt SHARE_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_IGNORE_SPACE
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_FIND_NO_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS

# =========================================================
# Shell behavior
# =========================================================
setopt NOBEEP
setopt NUMERIC_GLOB_SORT  # sort file10 after file9, not after file1

# =========================================================
# Keybindings
# =========================================================

# Cursor shape per vi mode
ZVM_INSERT_MODE_CURSOR=$ZVM_CURSOR_BEAM
ZVM_NORMAL_MODE_CURSOR=$ZVM_CURSOR_BLOCK
ZVM_VISUAL_MODE_CURSOR=$ZVM_CURSOR_BLOCK

# Disable command mode line highlight
ZVM_VI_HIGHLIGHT_BACKGROUND=none
ZVM_VI_HIGHLIGHT_FOREGROUND=none
ZVM_VI_HIGHLIGHT_EXTRASTYLE=none

# zsh-vi-mode resets all bindings on init, so custom bindings
# must be registered via this hook to survive.
zvm_after_init() {
  zinit light Aloxaf/fzf-tab
  # =========================================================
  # Syntax highlighting — must be loaded last
  # =========================================================
  zinit light zsh-users/zsh-syntax-highlighting
  zinit light zsh-users/zsh-history-substring-search

  # Keybindings
  
  bindkey '^K' up-line-or-history
  bindkey '^p' history-search-backward
  bindkey '^n' history-search-forward
  bindkey '^[w' kill-region

  # Ctrl+Right -> move forward one word (^[[1;5C is the terminal escape code)
  bindkey '^[[1;5C' forward-word

  # Ctrl+Left -> move backward one word (^[[1;5D is the terminal escape code)
  bindkey '^[[1;5D' backward-word

  # Ctrl+F -> fzf file picker (no hidden files)
  bindkey '^F' _fzf_file_no_hidden

  # Ctrl+\ -> toggle autosuggestions (useful for screen recordings)
  bindkey '^\' autosuggest-toggle

  # Up/Down -> history search by substring (^[[A/^[[B are up/down arrow escape codes)
  bindkey '^[[A' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
}

# =========================================================
# Aliases
# =========================================================
# Misc
alias sq='sqlite3'
alias br='brew'

# eza instead of ls
alias ls='eza --icons=always --group-directories-first'
alias la='eza --all --icons=always --group-directories-first'
alias ll='eza --long --all --git --icons=always --group-directories-first'
alias tree='eza --tree --icons'

alias n='nvim'
alias nn='nvim'
alias vim='nvim'
alias lg='lazygit'
alias tms='bash "$HOME/.config/tmux/sessionizer.sh"'

alias cat='bat'
alias cl='clear'
alias hist='history -i 1 | less +G'

alias diff='diff --color=auto'
alias df='df -h'

alias -- -='cd -'  # -- stops - being parsed as a flag

# Git
alias g='git'
compdef g=git
alias gst'=git status'
alias gcm='git commit'
alias gpu='git push'
alias glog='PAGER="less -F -X" git log'  # -F quit if one screen, -X no clear on exit
alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'
alias dotfiles='git -C $HOME/.dotfiles'

# =========================================================
# Functions
# =========================================================

# lf: cd into the directory lf was in when it quit
lf() {
  local tmp dir
  tmp=$(mktemp)
  command lf -last-dir-path="$tmp" "$@"
  if [[ -f "$tmp" ]]; then
    dir=$(<"$tmp")
    rm -f "$tmp"
    [[ -d "$dir" && "$dir" != "$PWD" ]] && cd "$dir"
  fi
}

# =========================================================
# Node / NVM
# (nvm's bash_completion is left out: it runs compinit a second time)
# =========================================================
export NVM_DIR="$HOME/.nvm"
[[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"

# pnpm
export PNPM_HOME='/Users/techdeus/.local/share/pnpm'
case ":$PATH:" in
  ":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end
# =========================================================
# Shell integrations
# =========================================================

# fzf
export FZF_DEFAULT_OPTS='
  --height=60%
  --layout=reverse
  --border=rounded
  --prompt="  "
  --pointer="  "
  --preview-window=right:65%:wrap:border-left
'
eval "$(fzf --zsh)"

# zoxide (replaces cd)
eval "$(zoxide init --cmd cd zsh)"

# starship -> prompt
eval "$(starship init zsh)"

# Starship transient prompt: redraw finished prompts with the `transient` profile
_starship_full_prompt=$PROMPT
_starship_transient_prompt() {
  [[ $CONTEXT == start ]] || return 0
  PROMPT='$(starship prompt --profile transient --status="$STARSHIP_CMD_STATUS")'
  RPROMPT=
  zle .reset-prompt
}
_starship_restore_prompt() { 
    PROMPT=$_starship_full_prompt 
}
# Pick a Neovim config (~/.config/nvim-*) with fzf and launch it
function nvim-s() {
  # Glob flags: `-/` dirs incl. symlinks (stow), `N` no error if none, `:t` basename
  local dirs=( $HOME/.config/nvim-*(N-/:t) )
  local items=( default ${dirs#nvim-} )

  local choice
  choice=$(print -l -- $items | fzf --prompt=" Select Neovim Config: " --height=40% --layout=reverse --border) || return

  if [[ $choice == default ]]; then
    nvim "$@"
  else
    NVIM_APPNAME="nvim-$choice" nvim "$@"
  fi
}
# Short alias to easily invoke it
alias nvims="nvim-s"
alias ns="nvim-s"

# Plain widget, not add-zle-hook-widget: zsh-vi-mode wraps it and recurses through azhw's dispatcher
zle -N zle-line-finish _starship_transient_prompt
autoload -Uz add-zsh-hook
add-zsh-hook precmd _starship_restore_prompt
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion
