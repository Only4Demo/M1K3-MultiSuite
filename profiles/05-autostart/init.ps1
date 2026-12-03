if (([Environment]::UserInteractive -or $env:SSH_CONNECTION -or $env:SSH_TTY) -and -not $env:M1K3_NO_AUTOSTART) {
    if ($env:SSH_CONNECTION -and -not $env:TERM) {
        $env:TERM = "xterm-256color"
    }
    if (Get-Command btop -ErrorAction SilentlyContinue) {
        btop
    }
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
        fastfetch
    }
}
