#!/usr/bin/env bash
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -lh --icons --group-directories-first --git'
    alias la='eza -lah --icons --group-directories-first --git'
    alias lt='eza --tree --level=2 --icons'
    alias lta='eza --tree --level=2 -a --icons'
fi

if command -v bat >/dev/null 2>&1; then
    alias cat='bat --paging=never'
elif command -v batcat >/dev/null 2>&1; then
    alias bat='batcat'
    alias cat='batcat --paging=never'
fi

command -v rg >/dev/null 2>&1        && alias grep='rg'
command -v lazygit >/dev/null 2>&1   && alias lg='lazygit'
command -v yazi >/dev/null 2>&1      && alias yz='yazi'
command -v fastfetch >/dev/null 2>&1 && alias ff='fastfetch'

m1k3-update() {
    if [[ -n "${M1K3_MS_ROOT:-}" && -d "$M1K3_MS_ROOT" ]]; then
        echo "Aktualisiere M1K3-MultiSuite unter $M1K3_MS_ROOT ..."
        git -C "$M1K3_MS_ROOT" pull --ff-only
    else
        echo "Fehler: M1K3_MS_ROOT ist nicht gesetzt." >&2
    fi
}

m1k3-logs() {
    ls -lh "${M1K3_MS_ROOT}/logs/"
}

m1k3-doctor() {
    echo "=== M1K3-MultiSuite Health-Check ==="
    echo "Root:      ${M1K3_MS_ROOT:-NICHT GESETZT}"
    echo "Shell:     ${SHELL:-unknown}"
    echo "Theme:     ${M1K3_MS_OMP_THEME:-m1k3-default.omp.json}"
    for tool in oh-my-posh btop fastfetch eza bat rg fd zoxide fzf yazi lazygit jq; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf "  [OK]   %-12s -> %s\n" "$tool" "$(command -v "$tool")"
        else
            printf "  [MISS] %-12s\n" "$tool"
        fi
    done
}

unalias upall 2>/dev/null || true
upall() {
    echo "=== M1K3-MultiSuite: System- & Tool-Update (upall) ==="
    if command -v port >/dev/null 2>&1; then
        sudo port selfupdate && sudo port upgrade outdated
    elif command -v brew >/dev/null 2>&1; then
        brew update && brew upgrade
    elif command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf upgrade -y
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Syu --noconfirm
    fi
    command -v tldr >/dev/null 2>&1 && tldr --update >/dev/null 2>&1 || true
    m1k3-update
}

# === M1K3 POWER-USER ALIASES & FUNKTIONEN (MIGRIERT) ===
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias c="clear"
alias hosts="sudo nano /etc/hosts"
command -v doggo >/dev/null 2>&1 && alias dig="doggo"
command -v xh >/dev/null 2>&1 && alias http="xh"

unalias trippy 2>/dev/null || true
if command -v trip >/dev/null 2>&1; then
    trippy() {
        if [[ "$(uname -s)" == "Darwin" ]]; then sudo trip "$@"; else trip "$@"; fi
        local rc=$?
        tput rmcup 2>/dev/null || true
        clear
        return $rc
    }
fi
