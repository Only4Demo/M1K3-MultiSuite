$wgLinks = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links"
if ((Test-Path -LiteralPath $wgLinks) -and ($env:PATH -notlike "*$wgLinks*")) {
    $env:PATH = "$wgLinks;$env:PATH"
}

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$env:XDG_CONFIG_HOME = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME ".config" }

$userBin = Join-Path $HOME ".local\bin"
if ((Test-Path $userBin) -and ($env:PATH -notlike "*$userBin*")) {
    $env:PATH = "$userBin;$env:PATH"
}

if (Get-Command nvim -ErrorAction SilentlyContinue) { $env:EDITOR = "nvim" }
elseif (Get-Command code -ErrorAction SilentlyContinue) { $env:EDITOR = "code --wait" }
else { $env:EDITOR = "notepad" }

if ($env:M1K3_MS_ROOT) {
    $localEnv = Join-Path $env:M1K3_MS_ROOT "config\local.env"
    if (Test-Path -LiteralPath $localEnv) {
        Get-Content -LiteralPath $localEnv | ForEach-Object {
            if ($_ -match '^\s*export\s+([A-Za-z_][A-Za-z0-9_]*)="(.*)"\s*$') {
                [System.Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], "Process")
            }
        }
    }
}
