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
