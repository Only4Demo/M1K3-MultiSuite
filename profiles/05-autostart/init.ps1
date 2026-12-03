if (([Environment]::UserInteractive -or $env:SSH_CONNECTION -or $env:SSH_TTY) -and -not $env:M1K3_NO_AUTOSTART -and -not $env:M1K3_AUTOSTART_DONE) {
    $env:M1K3_AUTOSTART_DONE = "1"
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
        fastfetch
    }
}
