case "$-" in
    *i*)
        if [ -z "$M1K3_NO_AUTOSTART" ] && [ -z "$M1K3_AUTOSTART_DONE" ]; then
            export M1K3_AUTOSTART_DONE=1
            if [ -n "$SSH_CONNECTION" ] && [ -z "$TERM" ]; then
                export TERM="xterm-256color"
            fi
            if command -v btop >/dev/null 2>&1; then
                if [ "$TERM_PROGRAM" = "Apple_Terminal" ]; then
                    btop --low-color
                else
                    btop
                fi
                clear
            fi
            if command -v fastfetch >/dev/null 2>&1; then
                fastfetch
            fi
        fi
        ;;
esac
