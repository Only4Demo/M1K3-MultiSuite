[CmdletBinding()]
param(
    [ValidateSet("Must2Have", "Nice4Have")]
    [string]$Stage = "Must2Have",
    [string]$RollbackFile = ""
)

$ErrorActionPreference = "Continue"
$env:M1K3_MS_ROOT = $PSScriptRoot
$env:M1K3_MS_MODE = if ([string]::IsNullOrWhiteSpace($RollbackFile)) { "rollout" } else { "rollback" }

. (Join-Path $PSScriptRoot "core\logger.ps1")
. (Join-Path $PSScriptRoot "core\pkg-manager.ps1")

if (-not [string]::IsNullOrWhiteSpace($RollbackFile)) {
    if (-not (Test-Path -LiteralPath $RollbackFile)) { throw "Rollback-Datei nicht gefunden: $RollbackFile" }
    Write-M1K3Log -Level "ACTION" -Stage "Rollback" -Module "installer" -Action "START" -Target $RollbackFile -Message "Starte Rollback"
    $lines = Get-Content -LiteralPath $RollbackFile | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    [array]::Reverse($lines)
    foreach ($line in $lines) {
        $entry = $line | ConvertFrom-Json
        if ($entry.rollback_cmd) {
            Write-Host "[ROLLBACK] Fuehre aus: $($entry.rollback_cmd)" -ForegroundColor Yellow
            Invoke-Expression $entry.rollback_cmd
        }
    }
    Write-M1K3Log -Level "SUCCESS" -Stage "Rollback" -Module "installer" -Action "DONE" -Target $RollbackFile -Message "Rollback abgeschlossen"
    exit 0
}

Write-M1K3Log -Level "INFO" -Stage $Stage -Module "installer" -Action "START" -Target "M1K3-MultiSuite" -PkgSource "winget" `
    -Message "Starte Deployment auf $($script:M1K3_MS_OsInfo.distro) ($($script:M1K3_MS_OsInfo.build))"

$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot "config\manifest.json") -Raw | ConvertFrom-Json
$stagesToRun = if ($Stage -eq "Nice4Have") { @("Must2Have", "Nice4Have") } else { @("Must2Have") }

foreach ($st in $stagesToRun) {
    foreach ($pkg in $manifest.$st) {
        Install-M1K3Package -Stage $st -Name $pkg.name -Cmd $pkg.cmd -WingetId $pkg.winget
    }
}

Update-M1K3SessionPath
$fontCheck = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\Windows\Fonts", "$env:WINDIR\Fonts" -Filter "*CaskaydiaCove*" -ErrorAction SilentlyContinue
if (-not $fontCheck) {
    Invoke-M1K3TrackedAction -Stage "Must2Have" -Module "fonts" -Action "INSTALL" -Target "CaskaydiaCove Nerd Font Mono" -PkgSource "oh-my-posh" `
        -StateBefore @{ installed = $false; version = $null } `
        -Command {
            $omp = Get-Command oh-my-posh -ErrorAction SilentlyContinue
            if ($omp) { & $omp.Source font install CascadiaCode }
        } `
        -StateAfterProbe { return @{ installed = $true; version = "NerdFont"; config_path = "Windows Fonts" } } | Out-Null
}

$profileDir = Split-Path -Parent $PROFILE
if (-not (Test-Path -LiteralPath $profileDir)) { New-Item -ItemType Directory -Path $profileDir -Force | Out-Null }
if (-not (Test-Path -LiteralPath $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force | Out-Null }

$profileContent = Get-Content -LiteralPath $PROFILE -Raw -ErrorAction SilentlyContinue
if ($profileContent -notmatch "M1K3-MultiSuite") {
    $bak = Backup-M1K3Target -Path $PROFILE
    $hook = @"

# >>> M1K3-MultiSuite >>>
`$env:M1K3_MS_ROOT = "$PSScriptRoot"
. "`$env:M1K3_MS_ROOT\profiles\load-all.ps1"
# <<< M1K3-MultiSuite <<<
"@
    Add-Content -LiteralPath $PROFILE -Value $hook -Encoding UTF8
    Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "profile-hook" -Action "LINK" -Target $PROFILE -PkgSource "file" `
        -Message "4-Bausteine-Profil verknuepft" -StateBefore @{ installed = $false; config_backup = $bak } -StateAfter @{ installed = $true; config_path = $PROFILE }
}

$wtSettings = Get-ChildItem -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal*\LocalState\settings.json" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($wtSettings) {
    try {
        $bakWt = Backup-M1K3Target -Path $wtSettings.FullName
        $wtJson = Get-Content -LiteralPath $wtSettings.FullName -Raw | ConvertFrom-Json
        if (-not $wtJson.profiles.defaults) { $wtJson.profiles | Add-Member -NotePropertyName "defaults" -NotePropertyValue ([PSCustomObject]@{}) -Force }
        if (-not $wtJson.profiles.defaults.font) { $wtJson.profiles.defaults | Add-Member -NotePropertyName "font" -NotePropertyValue ([PSCustomObject]@{}) -Force }
        $wtJson.profiles.defaults.font | Add-Member -NotePropertyName "face" -NotePropertyValue "CaskaydiaCove Nerd Font Mono" -Force
        $wtJson | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $wtSettings.FullName -Encoding UTF8
        Write-M1K3Log -Level "SUCCESS" -Stage "Must2Have" -Module "terminal-font" -Action "CONFIG" -Target "Windows Terminal" -PkgSource "json" `
            -Message "Font auf CaskaydiaCove Nerd Font Mono gesetzt" -StateBefore @{ installed = $false; config_backup = $bakWt } -StateAfter @{ installed = $true; config_path = $wtSettings.FullName }
    } catch {
        Write-M1K3Log -Level "WARN" -Stage "Must2Have" -Module "terminal-font" -Action "CONFIG" -Target "Windows Terminal" -PkgSource "json" -Message "Konnte settings.json nicht anpassen: $($_.Exception.Message)"
    }
}

Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "installer" -Action "FINISH" -Target "M1K3-MultiSuite" -PkgSource "winget" `
    -Message "Deployment abgeschlossen. Log: $($script:M1K3_MS_JsonLog)"
