#!/usr/bin/env bash
if [[ -n "${ZSH_VERSION:-}" ]]; then
    HISTFILE="${HISTFILE:-$HOME/.zsh_history}"
    HISTSIZE=50000
    SAVEHIST=50000
    setopt HIST_IGNORE_ALL_DUPS SHARE_HISTORY AUTO_CD

    for zsug in \
        "/opt/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
        "/opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
        "/usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
        "/usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh"; do
        if [[ -f "$zsug" ]]; then
            source "$zsug"
            break
        fi
    done
elif [[ -n "${BASH_VERSION:-}" ]]; then
    if [[ -f "$HOME/.local/share/blesh/ble.sh" ]]; then
        source "$HOME/.local/share/blesh/ble.sh"
    fi
fi

if command -v fzf >/dev/null 2>&1; then
    if [[ -n "${ZSH_VERSION:-}" ]]; then

source <(fzf --zsh 2>/dev/null) || true
elif [[ -n "${BASH_VERSION:-}" ]]; then
eval "$(fzf --bash 2>/dev/null)" || true
fi
fi
if command -v zoxide >/dev/null 2>&1; then
if [[ -n "${ZSH_VERSION:-}" ]]; then
eval "$(zoxide init zsh)"
elif [[ -n "${BASH_VERSION:-}" ]]; then
eval "$(zoxide init bash)"
fi
fi

# Bash: Prefix-History-Suche (Pfeil hoch/runter filtert nach getipptem Befehl wie scp) & grosse Live-History
if [ -n "$BASH_VERSION" ]; then
    export HISTSIZE=50000
    export HISTFILESIZE=100000
    export HISTCONTROL=ignoredups:erasedups
    shopt -s histappend 2>/dev/null || true
    case "$PROMPT_COMMAND" in
        *"history -a"*) ;;
        *) export PROMPT_COMMAND="history -a; history -n${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
    esac
    if [[ $- == *i* ]]; then
        bind '"\e[A": history-search-backward' 2>/dev/null || true
        bind '"\e[B": history-search-forward' 2>/dev/null || true
        bind 'set show-all-if-ambiguous on' 2>/dev/null || true
        bind 'set completion-ignore-case on' 2>/dev/null || true
    fi
fi

# Zsh: Geteilte Live-History, zsh-autosuggestions (Homebrew, MacPorts & Linux) & Prefix-Suche auf Pfeil hoch/runter
if [ -n "$ZSH_VERSION" ]; then
    export HISTFILE="${HISTFILE:-$HOME/.zsh_history}"
    export HISTSIZE=50000
    export SAVEHIST=100000
    setopt SHARE_HISTORY INC_APPEND_HISTORY HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS HIST_FIND_NO_DUPS 2>/dev/null || true

    for _zas in         "/opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh"         "/usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh"         "/opt/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh"         "/usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh"; do
        if [ -r "$_zas" ]; then
            source "$_zas"
            ZSH_AUTOSUGGEST_STRATEGY=(history completion)
            break
        fi
    done
    unset _zas

    autoload -Uz up-line-or-beginning-search down-line-or-beginning-search 2>/dev/null || true
    zle -N up-line-or-beginning-search 2>/dev/null || true
    zle -N down-line-or-beginning-search 2>/dev/null || true
    bindkey "^[[A" up-line-or-beginning-search 2>/dev/null || true
    bindkey "^[[B" down-line-or-beginning-search 2>/dev/null || true
    bindkey "^[OA" up-line-or-beginning-search 2>/dev/null || true
    bindkey "^[OB" down-line-or-beginning-search 2>/dev/null || true
fi
