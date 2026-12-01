#!/usr/bin/env bash
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

for p in "/opt/local/bin" "/opt/local/sbin" "/opt/homebrew/bin" "/usr/local/bin" "$HOME/.local/bin"; do
    if [[ -d "$p" && ":$PATH:" != *":$p:"* ]]; then
        export PATH="$p:$PATH"
    fi
done

if command -v nvim >/dev/null 2>&1; then
    export EDITOR="nvim"
elif command -v vim >/dev/null 2>&1; then
    export EDITOR="vim"
else
    export EDITOR="nano"
fi
export VISUAL="$EDITOR"

if [[ -n "${M1K3_MS_ROOT:-}" && -f "${M1K3_MS_ROOT}/config/local.env" ]]; then
    source "${M1K3_MS_ROOT}/config/local.env"
fi
