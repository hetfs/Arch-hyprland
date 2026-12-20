
# ============================================================
# Environment
# ============================================================

# If you come from Bash, you might have to change your $PATH.
# export PATH="$HOME/bin:/usr/local/bin:$PATH"

export ZSH="$HOME/.oh-my-zsh"

# ============================================================
# Oh My Zsh
# ============================================================

ZSH_THEME="agnosterzak"

plugins=(
    git
    archlinux
    zsh-autosuggestions
    zsh-syntax-highlighting
)

source "$ZSH/oh-my-zsh.sh"

# Arch Linux plugin documentation:
# https://github.com/ohmyzsh/ohmyzsh/tree/master/plugins/archlinux

# ============================================================
# Terminal Startup
# ============================================================

# Pokemon Color Scripts:
# https://gitlab.com/phoneybadger/pokemon-colorscripts

# Display Pokemon without Fastfetch.
# pokemon-colorscripts --no-title -s -r

# Display Pokemon with Fastfetch.
# Enable with the HETFS zsh_pokemon.sh installer.
# pokemon-colorscripts --no-title -s -r | fastfetch -c $HOME/.config/fastfetch/config-pokemon.jsonc --logo-type file-raw --logo-height 10 --logo-width 5 --logo -

# Default compact Fastfetch startup.
# Disabled automatically when Pokemon integration is enabled.
fastfetch -c "$HOME/.config/fastfetch/config-compact.jsonc"

# ============================================================
# Aliases
# ============================================================

# File and directory listings.
alias ls='lsd'
alias l='ls -l'
alias la='ls -a'
alias lla='ls -la'
alias lt='ls --tree'

# ============================================================
# FZF
# ============================================================

# CTRL+R: Fuzzy history search.
source <(fzf --zsh)

# ============================================================
# History
# ============================================================

HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000

setopt APPEND_HISTORY
