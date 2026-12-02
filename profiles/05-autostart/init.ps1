if ([Environment]::UserInteractive -and -not $env:M1K3_MS_NO_AUTOSTART -and -not $env:M1K3_MS_AUTOSTARTED) {
    $env:M1K3_MS_AUTOSTARTED = "1"
    $script:M1K3_OrigPrompt = $function:prompt
    function global:prompt {
        $function:prompt = $script:M1K3_OrigPrompt
        if (Get-Command btop -ErrorAction SilentlyContinue) { btop }
        if (Get-Command fastfetch -ErrorAction SilentlyContinue) { fastfetch }
        & $function:prompt
    }
}
