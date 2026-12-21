# --- Startup Timing ---
if [[ -n "$ZSH_STARTUP_DEBUG" ]]; then
  zmodload zsh/datetime
  _startup_start_time=$EPOCHREALTIME
  _startup_last_time=$_startup_start_time
  _log_time() {
    local current_time=$EPOCHREALTIME
    printf "DEBUG: %-30s | +%.4fs | Total: %.4fs\n" "$1" "$(( current_time - _startup_last_time ))" "$(( current_time - _startup_start_time ))"
    _startup_last_time=$current_time
  }
  _log_time "ZSH Start"
fi

# Define path configurations
export DOTFILES="$HOME/.akrista"
export ZDOTDIR="$DOTFILES/config/zsh"

# Source early environment settings
if [ -f "$ZDOTDIR/.zshenv" ]; then
  source "$ZDOTDIR/.zshenv"
fi

# Options & Variables
HISTFILE=~/.zsh_history
HISTDUP=erase
HISTSIZE=5000
SAVEHIST=10000

setopt SHARE_HISTORY
setopt INC_APPEND_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_SAVE_NO_DUPS
setopt HIST_REDUCE_BLANKS

setopt AUTO_CD
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

export VISUAL=nvim
export EDITOR="$VISUAL"
export COMPOSE_BAKE=true

# Oh My Zsh
export ZSH="$HOME/.oh-my-zsh"
export ZSH_DISABLE_COMPFIX="true"
ZSH_THEME="robbyrussell"
zstyle ':omz:update' mode disabled
DISABLE_UNTRACKED_FILES_DIRTY="true"
# fzf (Ctrl+R history, Ctrl+T file picker) — fzf is installed by install.ps1
# on Termux/Debian/Fedora; only enable the plugin when the binary exists.
if command -v fzf >/dev/null 2>&1; then
  plugins=('fzf')
else
  plugins=()
fi

typeset -U fpath
[ -d "$HOME/.zsh/zsh-completions/src" ] && fpath=("$HOME/.zsh/zsh-completions/src" $fpath)
[ -d "$HOME/.zsh/completions" ] && fpath=("$HOME/.zsh/completions" $fpath)
[ -d "$HOME/.local/share/zsh/site-functions" ] && fpath=("$HOME/.local/share/zsh/site-functions" $fpath)
[ -d "$HOME/.grok/completions/zsh" ] && fpath=("$HOME/.grok/completions/zsh" $fpath)

[[ -n "$ZSH_STARTUP_DEBUG" ]] && _log_time "Before Oh My Zsh"
if [ -d "$ZSH" ] && [ -f "$ZSH/oh-my-zsh.sh" ]; then
  source "$ZSH/oh-my-zsh.sh"
else
  autoload -Uz compinit && compinit -u -d "${ZDOTDIR:-$HOME}/.zcompdump"
fi
[[ -n "$ZSH_STARTUP_DEBUG" ]] && _log_time "After Oh My Zsh"

if [ -f "$ZDOTDIR/.zsh_functions" ]; then
  source "$ZDOTDIR/.zsh_functions"
fi

if [ -f "$ZDOTDIR/.zsh_aliases" ]; then
  source "$ZDOTDIR/.zsh_aliases"
fi

# --- Integrations & Add-ons ---

# Zoxide
if command -v zoxide >/dev/null 2>&1; then
  [[ -n "$ZSH_STARTUP_DEBUG" ]] && _log_time "Before Zoxide"
  eval "$(zoxide init zsh)"
  eval "$(zoxide init zsh --cmd cd)"
  [[ -n "$ZSH_STARTUP_DEBUG" ]] && _log_time "After Zoxide"
fi



# Load prompt settings
if [ -f "$ZDOTDIR/.zsh_prompt" ]; then
  source "$ZDOTDIR/.zsh_prompt"
fi


# Autosuggestions & Syntax Highlighting
SYS_PREFIX="${PREFIX:-/usr}"

if [ -f "$SYS_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$SYS_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
elif [ -f "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
  source "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi

if [ -f "$SYS_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$SYS_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
elif [ -f "$HOME/.zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
  source "$HOME/.zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi

# Trigger repository update check
if declare -f _check_update >/dev/null; then
  _check_update
fi



# Fast Node Manager (fnm)
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env --use-on-cd)"
fi

# mise
if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate zsh)"
fi


# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# dotnet
[ -d "$HOME/.dotnet" ] && export PATH="$HOME/.dotnet:$PATH"

# Grok CLI
[ -d "$HOME/.grok/bin" ] && export PATH="$HOME/.grok/bin:$PATH"

[ -d "$HOME/.gdvm/bin" ] && export PATH="$HOME/.gdvm/bin/current_godot:$HOME/.gdvm/bin:$PATH"
command -v gdvm >/dev/null 2>&1 && command -v compdef >/dev/null 2>&1 && eval "$(gdvm completions zsh)"

[ -d "$HOME/.pun/bin" ] && export PATH="$HOME/.pun/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"


# Lerd (completions already covered by the site-functions fpath + compinit above)
[ -d "$HOME/.local/share/lerd/bin" ] && export PATH="$HOME/.local/share/lerd/bin:$PATH"
