# ~/.zshrc

# History
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt appendhistory inc_append_history extended_history
setopt hist_ignore_space   # leading space = not saved to zsh history

# Type a directory name to cd into it
setopt auto_cd

# Basic completion
autoload -Uz compinit
compinit
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'   # case-insensitive

# fzf-tab (AUR fzf-tab) replaces the completion menu; plain arrow-key menu otherwise.
# Must load after compinit and before autosuggestions/syntax-highlighting.
if [ -f /usr/share/zsh/plugins/fzf-tab/fzf-tab.plugin.zsh ]; then
    zstyle ':completion:*' menu no
    source /usr/share/zsh/plugins/fzf-tab/fzf-tab.plugin.zsh
else
    zstyle ':completion:*' menu select
fi

# Load ZSH plugins (Arch Linux package paths)
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh 2>/dev/null
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh 2>/dev/null

# Initialize Starship prompt
eval "$(starship init zsh)"

export PATH=$PATH:/home/felix/.spicetify

# Coloured man pages
export MANPAGER="sh -c 'col -bx | bat -l man -p'"
export MANROFFOPT="-c"

# fzf: ctrl-t = pick file, alt-c = cd into dir. Loaded before atuin so atuin keeps ctrl-r.
source <(fzf --zsh)

eval "$(atuin init zsh)"
eval "$(zoxide init zsh)"
command -v direnv >/dev/null && eval "$(direnv hook zsh)"

# Tab: accept the grey autosuggestion when one is showing at the end of the line,
# otherwise normal completion (fzf ** trigger → fzf-tab)
_tab_accept_or_complete() {
    if [[ -n $POSTDISPLAY && $CURSOR -eq ${#BUFFER} ]]; then
        zle autosuggest-accept
    else
        zle fzf-completion
    fi
}
zle -N _tab_accept_or_complete
bindkey '^I' _tab_accept_or_complete
# Custom Aliases
alias ll="eza -la --icons=always"
alias h="start-hyprland"
alias f="cd /home/felix/fantasy/ && sudo ./fantasy.earthbound.out"

function y() {
	local tmp cwd; tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd" || builtin true
	command rm -f -- "$tmp"
}

# Compile and run a single C++ file: crun main.cpp
crun() {
    if [ -z "$1" ]; then
        echo "Usage: crun <file.cpp>"
        return 1
    fi
    local out="${1%.*}"
    g++ -std=c++20 -Wall -Wextra -Wpedantic -g "$1" -o "$out" && ./"$out"
}
