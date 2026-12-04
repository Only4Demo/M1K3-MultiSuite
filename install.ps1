[CmdletBinding()]
param(
    [ValidateSet("Must2Have", "Nice4Have", "Nice2Have", "AddonApps", "all")]
    [string]$Stage = "Must2Have",
    [string]$App = "",
    [switch]$Rollback,
    [switch]$RollbackPlan,
    [string]$RollbackScope = "all",
    [string]$RollbackFile = ""
)

$ErrorActionPreference = "Continue"

function Get-M1K3Prop($obj, [string]$prop) {
    Set-StrictMode -Off
    if ($null -eq $obj) { return $null }
    return $obj.$prop
}
$env:M1K3_MS_ROOT = $PSScriptRoot
$env:M1K3_MS_MODE = if ($Rollback -or -not [string]::IsNullOrWhiteSpace($RollbackFile)) { "rollback" } else { "rollout" }

. (Join-Path $PSScriptRoot "core\logger.ps1")
. (Join-Path $PSScriptRoot "core\pkg-manager.ps1")

Invoke-M1K3MigrateState
if ($RollbackPlan) {
    Invoke-M1K3MigrateState
    Write-Host "=== M1K3-MultiSuite Rollback-Plan ($($env:COMPUTERNAME) | Scope: $RollbackScope) ===" -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $script:M1K3_MS_StateFile)) {
        Write-Host "Keine zentrale State-Datei gefunden: $($script:M1K3_MS_StateFile)" -ForegroundColor Yellow
        exit 0
    }
    $state = Get-Content -LiteralPath $script:M1K3_MS_StateFile -Raw | ConvertFrom-Json
    $items = @($state.installed_items)
    $toRemove = switch -Regex ($RollbackScope) {
        "^all$" { $items; break }
        "^last$" { $lastRun = ($items | Select-Object -Last 1).run_id; @($items | Where-Object { $_.run_id -eq $lastRun }); break }
        "^(Must2Have|Nice4Have|AddonApps|LegacyNAS)$" { @($items | Where-Object { $_.stage -ieq $RollbackScope }); break }
        default { @($items | Where-Object { $_.id -ieq $RollbackScope }) }
    }
    [array]::Reverse($toRemove)
    if ($toRemove.Count -eq 0) {
        Write-Host "Keine installierten Komponenten fuer diesen Scope im State gefunden." -ForegroundColor Yellow
        exit 0
    }
    $i = 1
    foreach ($entry in $toRemove) {
        Write-Host ("  {0:D2}. [{1}] {2} -> {3}" -f $i, $entry.stage, $entry.id, $entry.rollback_cmd)
        $i++
    }
    Write-Host "Gesamt: $($toRemove.Count) Eintrag/Eintraege (State-Datei: $($script:M1K3_MS_StateFile))" -ForegroundColor Green
    exit 0
}

if ($Rollback) {
    Write-M1K3Log -Level "ACTION" -Stage "Rollback" -Module "state-manager" -Action "START" -Target $RollbackScope -Message "Starte zentralen Rollback (Scope: $RollbackScope)"
    if (-not (Test-Path -LiteralPath $script:M1K3_MS_StateFile)) {
        Write-Host "[INFO] Keine zentrale State-Datei gefunden: $($script:M1K3_MS_StateFile)" -ForegroundColor Yellow
        exit 0
    }
    $state = Get-Content -LiteralPath $script:M1K3_MS_StateFile -Raw | ConvertFrom-Json
    $items = @($state.installed_items)
    $toRemove = switch -Regex ($RollbackScope) {
        "^all$" { $items; break }
        "^last$" { $lastRun = ($items | Select-Object -Last 1).run_id; @($items | Where-Object { $_.run_id -eq $lastRun }); break }
        "^(Must2Have|Nice4Have|AddonApps|LegacyNAS)$" { @($items | Where-Object { $_.stage -ieq $RollbackScope }); break }
        default { @($items | Where-Object { $_.id -ieq $RollbackScope }) }
    }
    [array]::Reverse($toRemove)
    $removedIds = @()
    foreach ($entry in $toRemove) {
        Write-Host "[ROLLBACK] ($($entry.stage)/$($entry.id)) -> $($entry.rollback_cmd)" -ForegroundColor Yellow
        $cmdToRun = $entry.rollback_cmd
            if ($cmdToRun -match "Docker\.DockerDesktop" -and $cmdToRun -notmatch "--override") {
                $cmdToRun = 'winget uninstall --id Docker.DockerDesktop --exact --silent --accept-source-agreements --override "uninstall --quiet"'
            } elseif ($cmdToRun -match "Insecure\.Nmap" -and $cmdToRun -notmatch "uninstall\.exe") {
                $cmdToRun = '$un = @("$env:ProgramFiles\Nmap\uninstall.exe", "${env:ProgramFiles(x86)}\Nmap\uninstall.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1; if ($un) { Start-Process -FilePath $un -ArgumentList "/S" -Wait } else { winget uninstall --id Insecure.Nmap --exact --silent --accept-source-agreements --override "/S" }'
            }
            Invoke-Expression $cmdToRun
        if ($LASTEXITCODE -eq 0 -or $null -eq $LASTEXITCODE) { $removedIds += $entry.id }
    }
    $state.installed_items = @($items | Where-Object { $removedIds -notcontains $_.id })
    $state.updated_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:M1K3_MS_StateFile -Encoding UTF8
    Write-M1K3Log -Level "SUCCESS" -Stage "Rollback" -Module "state-manager" -Action "DONE" -Target $RollbackScope -Message "Zentraler Rollback abgeschlossen"
    exit 0
}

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
$stagesToRun = if ($App -or $Stage -in @("AddonApps", "all")) { @("Must2Have", "Nice4Have", "AddonApps") } elseif ($Stage -in @("Nice4Have", "Nice2Have")) { @("Must2Have", "Nice4Have") } else { @("Must2Have") }

if ((-not $App -and $Stage -in @("AddonApps", "all")) -or $App -eq "docker-desktop") {
    $wslOk = $false
    try {
        wsl.exe --status *> $null
        if ($LASTEXITCODE -eq 0) { $wslOk = $true }
    } catch {}
    if (-not $wslOk) {
        Write-Host "[SETUP] Aktiviere WSL2-Unterbau fuer Docker Desktop (Admin-Bestaetigung erforderlich)..." -ForegroundColor Cyan
        try {
            Start-Process -FilePath "wsl.exe" -ArgumentList "--install --no-distribution" -Verb RunAs -Wait -ErrorAction Stop
            Write-M1K3Log -Level "SUCCESS" -Stage "AddonApps" -Module "wsl2" -Action "INSTALL" -Target "WSL2" -PkgSource "windows" -Message "WSL2 aktiviert (Neustart fuer Docker Desktop erforderlich)"
        } catch {
            Write-M1K3Log -Level "WARN" -Stage "AddonApps" -Module "wsl2" -Action "INSTALL" -Target "WSL2" -PkgSource "windows" -Message "WSL2 konnte nicht automatisch aktiviert werden: $($_.Exception.Message)"
        }
    }
}

foreach ($st in $stagesToRun) {
    foreach ($pkg in $manifest.$st) {
        if ($pkg.name -eq "webmin") { continue }
        if ($App -and $pkg.name -ne $App) { continue }
        Install-M1K3Package -Stage $st -Name $pkg.name -Cmd (Get-M1K3Prop $pkg "cmd") -WingetId (Get-M1K3Prop $pkg "winget")
    }
}

if ((-not $App -and $Stage -in @("Nice4Have", "Nice2Have", "AddonApps", "all")) -or $App -eq "openssh-server") {
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-M1K3Log -Level "WARN" -Stage "Nice4Have" -Module "openssh-server" -Action "SKIP" -Target "openssh-server" -PkgSource "windows-capability" -Message "Uebersprungen (Administrator-Rechte erforderlich)"
} else {
Write-Host "[SETUP] Pruefe/Installiere & starte OpenSSH-Server..." -ForegroundColor Cyan
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $sshdSvc = Get-Service sshd -ErrorAction SilentlyContinue

if (-not $isAdmin -and (Get-Command gsudo -ErrorAction SilentlyContinue)) {
    Write-Host "[SETUP] Eskaliere OpenSSH-Server-Start/Setup per gsudo..." -ForegroundColor Cyan
    gsudo powershell -NoProfile -ExecutionPolicy Bypass -Command {
        if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) {
            dism.exe /Online /Add-Capability /CapabilityName:OpenSSH.Server~~~~0.0.1.0 /Quiet /NoRestart | Out-Null
            if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) {
                winget install --id Microsoft.OpenSSH.Preview -e --silent --accept-package-agreements --accept-source-agreements | Out-Null
            }
        }
        sc.exe config sshd start= auto | Out-Null
        sc.exe start sshd | Out-Null
        if (-not (Get-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -ErrorAction SilentlyContinue)) {
            New-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -DisplayName "OpenSSH Server (sshd)" -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22 -ErrorAction SilentlyContinue | Out-Null
        }
        $pw = (Get-Command pwsh.exe -ErrorAction SilentlyContinue).Source
        if (-not $pw) { $pw = (Get-Command powershell.exe -ErrorAction SilentlyContinue).Source }
        if ($pw) {
            New-Item -Path "HKLM:\SOFTWARE\OpenSSH" -Force -ErrorAction SilentlyContinue | Out-Null
            New-ItemProperty -Path "HKLM:\SOFTWARE\OpenSSH" -Name "DefaultShell" -Value $pw -PropertyType String -Force -ErrorAction SilentlyContinue | Out-Null
        }
    } | Out-Null
} elseif (-not $isAdmin) {
    Write-M1K3Log -Level "WARN" -Stage "Nice4Have" -Module "openssh-server" -Action "SKIP" -Target "openssh-server" -PkgSource "dism" -Message "Uebersprungen (Admin-Terminal oder gsudo erforderlich)"
} else {
    if (-not $sshdSvc) {
        Invoke-M1K3TrackedAction -Stage "Nice4Have" -Module "openssh-server" -Action "INSTALL" -Target "openssh-server" -PkgSource "dism" `
            -StateBefore @{ installed = $false; version = $null } `
            -Command {
                dism.exe /Online /Add-Capability /CapabilityName:OpenSSH.Server~~~~0.0.1.0 /Quiet /NoRestart | Out-Null
                if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) {
                    winget install --id Microsoft.OpenSSH.Preview -e --silent --accept-package-agreements --accept-source-agreements | Out-Null
                }
            } `
            -RollbackCmd "sc.exe stop sshd; dism.exe /Online /Remove-Capability /CapabilityName:OpenSSH.Server~~~~0.0.1.0 /Quiet /NoRestart" `
            -StateAfterProbe { return @{ installed = $true; version = "OpenSSH"; config_path = "sshd (Port 22)" } } | Out-Null
    }
    sc.exe config sshd start= auto | Out-Null
    sc.exe start sshd | Out-Null
    if (-not (Get-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -Name "OpenSSH-Server-In-TCP" -DisplayName "OpenSSH Server (sshd)" -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22 -ErrorAction SilentlyContinue | Out-Null
    }
    $pwshPath = (Get-Command pwsh.exe -ErrorAction SilentlyContinue).Source
    if (-not $pwshPath) { $pwshPath = (Get-Command powershell.exe -ErrorAction SilentlyContinue).Source }
    if ($pwshPath) {
        New-Item -Path "HKLM:\SOFTWARE\OpenSSH" -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -Path "HKLM:\SOFTWARE\OpenSSH" -Name "DefaultShell" -Value $pwshPath -PropertyType String -Force -ErrorAction SilentlyContinue | Out-Null
    }
}

$sshdSvc = Get-Service sshd -ErrorAction SilentlyContinue
if ($sshdSvc -and ($sshdSvc.Status -eq "Running")) { Write-M1K3Log -Level "SUCCESS" -Stage "Nice4Have" -Module "openssh-server" -Action "START" -Target "openssh-server" -PkgSource "dism" -Message "OpenSSH-Server aktiv (Running & Automatic)" } elseif ($sshdSvc) {
    Write-M1K3Log -Level "WARN" -Stage "Nice4Have" -Module "openssh-server" -Action "CHECK" -Target "openssh-server" -PkgSource "dism" -Message "Installiert, aber sshd steht noch auf $($sshdSvc.Status) (Admin-Terminal erforderlich)"
}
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

try {
    if ((Get-ExecutionPolicy -Scope CurrentUser) -in @("Restricted", "Undefined")) {
        Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force -ErrorAction SilentlyContinue
    }
} catch {}

$docsDir = [Environment]::GetFolderPath("MyDocuments")
$docRoots = @($docsDir, (Join-Path $env:USERPROFILE "Documents"))
if ($env:OneDrive) { $docRoots += (Join-Path $env:OneDrive "Documents") }
[string[]]$allProfiles = @([string]$PROFILE | Where-Object { $_ -and $_ -notmatch "WindowsApps" })
foreach ($dr in ($docRoots | Where-Object { $_ } | Select-Object -Unique)) {
    $allProfiles += (Join-Path $dr "WindowsPowerShell\Microsoft.PowerShell_profile.ps1")
    $allProfiles += (Join-Path $dr "PowerShell\Microsoft.PowerShell_profile.ps1")
}
$allProfiles = $allProfiles | Select-Object -Unique

foreach ($targetProf in $allProfiles) {
    $pDir = Split-Path -Parent $targetProf
    if (-not (Test-Path -LiteralPath $pDir)) { New-Item -ItemType Directory -Path $pDir -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $targetProf)) { New-Item -ItemType File -Path $targetProf -Force | Out-Null }
    [string]$pContent = Get-Content -LiteralPath $targetProf -Raw -ErrorAction SilentlyContinue
    if ($pContent -notmatch "M1K3-MultiSuite") {
        $bak = Backup-M1K3Target -Path $targetProf
        $hook = @"

# >>> M1K3-MultiSuite >>>
`$env:M1K3_MS_ROOT = "$PSScriptRoot"
. "`$env:M1K3_MS_ROOT\profiles\load-all.ps1"
# <<< M1K3-MultiSuite <<<
"@
        Add-Content -LiteralPath $targetProf -Value $hook -Encoding UTF8
        Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "profile-hook" -Action "LINK" -Target $targetProf -PkgSource "file" `
            -Message "5-Bausteine-Profil verknuepft" -StateBefore @{ installed = $false; config_backup = $bak } -StateAfter @{ installed = $true; config_path = $targetProf }
    }
}

$wtSettings = Get-ChildItem -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal*\LocalState\settings.json" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($wtSettings) {
    try {
        $bakWt = Backup-M1K3Target -Path $wtSettings.FullName
        $wtJson = Get-Content -LiteralPath $wtSettings.FullName -Raw | ConvertFrom-Json
        if (-not (Get-M1K3Prop $wtJson.profiles "defaults")) {
            $wtJson.profiles | Add-Member -NotePropertyName "defaults" -NotePropertyValue ([PSCustomObject]@{}) -Force
        }
        $wtJson.profiles.defaults | Add-Member -NotePropertyName "font" -NotePropertyValue ([PSCustomObject]@{ face = "CaskaydiaCove Nerd Font Mono"; size = 13 }) -Force
        $wtJson | Add-Member -NotePropertyName "initialCols" -NotePropertyValue 112 -Force
        $wtJson | Add-Member -NotePropertyName "initialRows" -NotePropertyValue 32 -Force
        $wtJson | Add-Member -NotePropertyName "startOnUserLogin" -NotePropertyValue $false -Force
        $wtJson | Add-Member -NotePropertyName "firstWindowPreference" -NotePropertyValue "defaultProfile" -Force
        $wtJson | Add-Member -NotePropertyName "centerOnLaunch" -NotePropertyValue $true -Force
        $pwsh7Guid = $null
        foreach ($p in $wtJson.profiles.list) {
            if ((Get-M1K3Prop $p "name") -match "PowerShell" -or (Get-M1K3Prop $p "source") -match "Powershell" -or (Get-M1K3Prop $p "commandline") -match "pwsh|powershell") {
                $isPs7 = ((Get-M1K3Prop $p "source") -match "PowershellCore" -or (Get-M1K3Prop $p "name") -eq "PowerShell" -or (Get-M1K3Prop $p "commandline") -match "pwsh")
                $exe = if ($isPs7) { "pwsh.exe" } else { "powershell.exe" }
                $p | Add-Member -NotePropertyName "commandline" -NotePropertyValue "$exe -NoLogo" -Force
                if ($isPs7 -and (Get-M1K3Prop $p "guid")) {
                    $pwsh7Guid = Get-M1K3Prop $p "guid"
                }
            }
        }
        if ($pwsh7Guid) {
            $wtJson | Add-Member -NotePropertyName "defaultProfile" -NotePropertyValue $pwsh7Guid -Force
        }
        $wtJson | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $wtSettings.FullName -Encoding UTF8
        Write-M1K3Log -Level "SUCCESS" -Stage "Must2Have" -Module "terminal-font" -Action "CONFIG" -Target "Windows Terminal" -PkgSource "json" `
            -Message "Font auf CaskaydiaCove Nerd Font Mono (13pt), Groesse 112x32 und Autostart gesetzt" -StateBefore @{ installed = $false; config_backup = $bakWt } -StateAfter @{ installed = $true; config_path = $wtSettings.FullName }
        New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "M1K3-WindowsTerminal" -Value "wt.exe" -PropertyType String -Force -ErrorAction SilentlyContinue | Out-Null
    } catch {
        Write-M1K3Log -Level "WARN" -Stage "Must2Have" -Module "terminal-font" -Action "CONFIG" -Target "Windows Terminal" -PkgSource "json" -Message "Konnte settings.json nicht anpassen: $($_.Exception.Message)"
    }
}

if ($Stage -in @("Nice4Have", "Nice2Have", "AddonApps", "all")) {
    $trippyMmdb = Join-Path $env:APPDATA "trippy\GeoLite2-City.mmdb"
    if (-not (Test-Path -LiteralPath $trippyMmdb)) {
        Invoke-M1K3TrackedAction -Stage "Nice4Have" -Module "trippy-geodb" -Action "INSTALL" -Target "trippy-geodb" -PkgSource "db-ip" `
            -StateBefore @{ installed = $false; version = $null } `
            -RollbackCmd "Remove-Item -Path '$env:APPDATA\trippy' -Recurse -Force -ErrorAction SilentlyContinue" `
            -Command {
                $tDir = Join-Path $env:APPDATA "trippy"
                New-Item -ItemType Directory -Path $tDir -Force | Out-Null
                $mmdb = Join-Path $tDir "GeoLite2-City.mmdb"
                $u = "https://github.com"
                Invoke-WebRequest -Uri $u -OutFile $mmdb -UseBasicParsing
                $toml = Join-Path $tDir "trippy.toml"
                if (-not (Test-Path -LiteralPath $toml)) {
                    $mmdbSlash = $mmdb -replace '\\', '/'
                    @"
[tui]
tui-geoip-mode = "short"
tui-as-mode = "asn"
tui-custom-columns = "holsravbwdgt"
geoip-mmdb-file = "$mmdbSlash"

[dns]
dns-resolve-method = "resolv"
dns-lookup-as-info = true
"@ | Set-Content -LiteralPath $toml -Encoding UTF8
                }
            } `
            -StateAfterProbe { return @{ installed = $true; version = "latest"; config_path = $trippyMmdb } } | Out-Null
    }
}

Write-M1K3Log -Level "SUCCESS" -Stage $Stage -Module "installer" -Action "FINISH" -Target "M1K3-MultiSuite" -PkgSource "winget" `
    -Message "Deployment abgeschlossen. Log: $($script:M1K3_MS_JsonLog)"

$logToScan = if ($script:M1K3_MS_TextLog) { $script:M1K3_MS_TextLog } else { $script:M1K3_MS_JsonLog }
if ($logToScan -and (Get-Content -LiteralPath $logToScan -Raw -ErrorAction SilentlyContinue) -match "profile-hook|terminal-font") {
    $esc = [char]27
    Write-Host "`n$esc[5;1;33m>>> WICHTIG: Bitte Windows Terminal komplett neu starten (bzw. 'reload' ausfuehren), damit Profil & Nerd-Font aktiv werden! <<<$esc[0m`n"
}
