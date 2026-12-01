#!/usr/bin/env bash
if command -v oh-my-posh >/dev/null 2>&1; then
    _m1k3_theme_name="${M1K3_MS_OMP_THEME:-m1k3-default.omp.json}"
    _m1k3_theme_path="${M1K3_MS_ROOT}/assets/themes/${_m1k3_theme_name}"

    if [[ ! -f "$_m1k3_theme_path" ]]; then
        _m1k3_theme_path="${M1K3_MS_ROOT}/assets/themes/m1k3-default.omp.json"
    fi

    if [[ -n "${ZSH_VERSION:-}" ]]; then
        eval "$(oh-my-posh init zsh --config "$_m1k3_theme_path")"
    elif [[ -n "${BASH_VERSION:-}" ]]; then
        eval "$(oh-my-posh init bash --config "$_m1k3_theme_path")"
    fi
    unset _m1k3_theme_name _m1k3_theme_path
fi
