if (([Environment]::UserInteractive -or $env:SSH_CONNECTION -or $env:SSH_TTY) -and -not $env:M1K3_MS_NO_AUTOSTART -and -not $env:M1K3_MS_AUTOSTARTED) {
    $env:M1K3_MS_AUTOSTARTED = "1"
    if (Get-Command btop -ErrorAction SilentlyContinue) { btop }
    if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }
}
