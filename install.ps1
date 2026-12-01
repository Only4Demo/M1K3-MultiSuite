[CmdletBinding()]
param(
[ValidateSet("Must2Have", "Nice4Have")]
[string]$Stage = "Must2Have",
[string]$RollbackFile = ""
)
$ErrorActionPreference = "Stop"
$env:M1K3_MS_ROOT = $PSScriptRoot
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

$fontCheck = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\Windows\Fonts", "$env:WINDIR\Fonts" -Filter "CaskaydiaCove" -ErrorAction SilentlyContinue
if (-not $fontCheck) {
Invoke-M1K3TrackedAction -Stage "Must2Have" -Module "fonts" -Action "INSTALL" -Target "CaskaydiaCove Nerd Font Mono" -PkgSource "oh-my-posh" -StateBefore @{ installed = $false; version = $null }
-Command { if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { oh-my-posh font install CascadiaCode } } `
-StateAfterProbe { return @{ installed = $true; version = "NerdFont"; config_path = "Windows Fonts" } } | Out-Null
}
$profileDir = Split-Path -Parent $PROFILE
if (-not (Test-Path -LiteralPath $profileDir)) { New-Item -ItemType Directory -Path $profileDir -Force | Out-Null }
if (-not (Test-Path -LiteralPath $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force | Out-Null }
$profileContent = Get-Content -LiteralPath $PROFILE -Raw -ErrorAction SilentlyContinue
if ($profileContent -notmatch "M1K3-MultiSuite") {
$bak = Backup-M1K3Target -Path $PROFILE
$hook = "n# >>> M1K3-MultiSuite >>>n$env:M1K3_MS_ROOT = "$PSScriptRoot"n. "$env:M1K3_MS_ROOT\profiles\load-all.ps1"n# <<< M1K3-MultiSuite <<<n" Add-Content -LiteralPath $PROFILE -Value $hook -Encoding UTF8 Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "profile-hook" -Action "LINK" -Target $PROFILE -PkgSource "file" 
-Message "4-Bausteine-Profil verknuepft" -StateBefore @{ installed = $false; config_backup = $bak } -StateAfter @{ installed = $true; config_path = $PROFILE }
}
Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "installer" -Action "FINISH" -Target "M1K3-MultiSuite" -PkgSource "winget" `
-Message "Deployment abgeschlossen. Log: $($script:M1K3_MS_JsonLog)"
