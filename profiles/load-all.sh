#!/usr/bin/env bash
export M1K3_MS_ROOT="${M1K3_MS_ROOT:-$(cd "$(dirname "${BASH_SOURCE}")/.." && pwd)}"

for module in 01-core 02-aliases 03-prompt 04-completion 05-autostart; do
    _m1k3_mod_file="${M1K3_MS_ROOT}/profiles/${module}/init.sh"
    if [[ -f "$_m1k3_mod_file" ]]; then
        source "$_m1k3_mod_file"
    fi
done
unset _m1k3_mod_file

