#!/usr/bin/env bash
case "$-" in
    *i*)
        if [[ -z "${M1K3_MS_NO_AUTOSTART:-}" && -z "${M1K3_MS_AUTOSTARTED:-}" && -t 0 && -t 1 ]]; then
            export M1K3_MS_AUTOSTARTED=1
            command -v btop >/dev/null 2>&1 && btop
            command -v fastfetch >/dev/null 2>&1 && fastfetch
        fi
        ;;
esac
