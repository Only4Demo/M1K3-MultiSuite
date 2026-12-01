$env:M1K3_MS_ROOT = if ($env:M1K3_MS_ROOT) { $env:M1K3_MS_ROOT } else { Split-Path -Parent $PSScriptRoot }

foreach ($module in @("01-core", "02-aliases", "03-prompt", "04-completion", "05-autostart")) {
    $modFile = Join-Path $env:M1K3_MS_ROOT "profiles\$module\init.ps1"
    if (Test-Path -LiteralPath $modFile) {
        . $modFile
    }
}

