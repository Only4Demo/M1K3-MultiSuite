#Requires -Version 5.1
Set-StrictMode -Version Latest

if (-not $env:M1K3_MS_ROOT) {
    $env:M1K3_MS_ROOT = Split-Path -Parent $PSScriptRoot
}

$script:M1K3_MS_RunId      = Get-Date -Format "yyyyMMdd-HHmmss"
$script:M1K3_MS_LogDir     = Join-Path $env:M1K3_MS_ROOT "logs"
$script:M1K3_MS_BackupDir  = Join-Path $script:M1K3_MS_LogDir "backups\$($script:M1K3_MS_RunId)"
$script:M1K3_MS_Host       = $env:COMPUTERNAME
$script:M1K3_MS_Mode       = if ($env:M1K3_MS_MODE) { $env:M1K3_MS_MODE } else { "rollout" }
$script:M1K3_MS_TextLog    = Join-Path $script:M1K3_MS_LogDir "$($script:M1K3_MS_Host)_M1K3-MultiSuite_$($script:M1K3_MS_RunId)_$($script:M1K3_MS_Mode).log"
$script:M1K3_MS_JsonLog    = Join-Path $script:M1K3_MS_LogDir "$($script:M1K3_MS_Host)_M1K3-MultiSuite_$($script:M1K3_MS_RunId)_$($script:M1K3_MS_Mode).jsonl"

foreach ($dir in @($script:M1K3_MS_LogDir, $script:M1K3_MS_BackupDir)) {
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

function Get-M1K3OsInfo {
    $cv = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -ErrorAction SilentlyContinue
    $build = if ($cv) { "$($cv.CurrentBuildNumber).$($cv.UBR)" } else { [System.Environment]::OSVersion.Version.ToString() }
    $caption = if ($cv) { $cv.ProductName } else { "Windows" }
    $arch = if ([Environment]::Is64BitOperatingSystem) { "x64" } else { "x86" }

    return [ordered]@{
        platform = "Windows"
        distro   = $caption
        build    = $build
        arch     = $arch
        ps_ver   = $PSVersionTable.PSVersion.ToString()
    }
}

$script:M1K3_MS_OsInfo = Get-M1K3OsInfo

function Backup-M1K3Target {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    if (Test-Path -LiteralPath $Path) {
        $safeName = ($Path -replace '[:\\\/]', '_').Trim('_')
        $dest = Join-Path $script:M1K3_MS_BackupDir $safeName
        Copy-Item -LiteralPath $Path -Destination $dest -Recurse -Force
        return $dest
    }
    return $null
}


$script:M1K3_MS_StateFile = Join-Path $script:M1K3_MS_LogDir "$($script:M1K3_MS_Host)_state.json"

function Update-M1K3StateRecord {
    param([string]$Id, [string]$Stage, [string]$TargetPath, [string]$RollbackCmd)
    if ([string]::IsNullOrWhiteSpace($RollbackCmd)) { return }
    $state = if (Test-Path -LiteralPath $script:M1K3_MS_StateFile) {
        Get-Content -LiteralPath $script:M1K3_MS_StateFile -Raw | ConvertFrom-Json
    } else {
        [PSCustomObject]@{ host = $script:M1K3_MS_Host; updated_at = ""; installed_items = @() }
    }
    $filtered = @($state.installed_items | Where-Object { $_.id -ne $Id })
    $filtered += [PSCustomObject]@{
        id           = $Id
        stage        = $Stage
        run_id       = $script:M1K3_MS_RunId
        installed_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
        target_path  = $TargetPath
        rollback_cmd = $RollbackCmd
    }
    $state.updated_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
    $state.installed_items = $filtered
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:M1K3_MS_StateFile -Encoding UTF8
}

function Write-M1K3Log {
    [CmdletBinding()]
    param(
        [ValidateSet("INFO", "WARN", "ERROR", "SUCCESS", "ACTION")]
        [string]$Level = "INFO",

        [string]$Stage = "Core",
        [string]$Module = "system",
        [string]$Action = "LOG",
        [string]$Target = "-",
        [string]$PkgSource = "none",
        [string]$Message = "",

        [hashtable]$StateBefore = @{ installed = $false; version = $null; config_backup = $null },
        [hashtable]$StateAfter  = @{ installed = $false; version = $null; config_path = $null },

        [int]$DurationMs = 0,
        [int]$ExitCode = 0,
        [string]$RollbackCmd = ""
    )

    $timestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ss.fffzzz"

    $colorMap = @{
        "INFO"    = "Cyan"
        "WARN"    = "Yellow"
        "ERROR"   = "Red"
        "SUCCESS" = "Green"
        "ACTION"  = "Magenta"
    }
    $consoleLine = "[$($timestamp.Substring(11,8))] [$Level] [$Stage/$Module] $Target : $Message"
    if ($DurationMs -gt 0) { $consoleLine += " (${DurationMs}ms, Exit: $ExitCode)" }
    Write-Host $consoleLine -ForegroundColor $colorMap[$Level]

    $textLine = "$timestamp | $Level | $Stage | $Module | $Action | $Target | Src:$PkgSource | Dur:${DurationMs}ms | Exit:$ExitCode | $Message"
    Add-Content -LiteralPath $script:M1K3_MS_TextLog -Value $textLine -Encoding UTF8

    $effectiveRollback = $null
    if ($ExitCode -eq 0 -and -not $StateBefore.installed -and -not [string]::IsNullOrWhiteSpace($RollbackCmd)) {
        $effectiveRollback = $RollbackCmd
    }

    $entry = [ordered]@{
        timestamp    = $timestamp
        run_id       = $script:M1K3_MS_RunId
        level        = $Level
        stage        = $Stage
        module       = $Module
        action       = $Action
        target       = $Target
        message      = $Message
        os_info      = $script:M1K3_MS_OsInfo
        pkg_source   = $PkgSource
        state_before = $StateBefore
        state_after  = $StateAfter
        duration_ms  = $DurationMs
        exit_code    = $ExitCode
        rollback_cmd = $effectiveRollback
    }

    $jsonLine = $entry | ConvertTo-Json -Compress -Depth 5
    Add-Content -LiteralPath $script:M1K3_MS_JsonLog -Value $jsonLine -Encoding UTF8
}

function Invoke-M1K3TrackedAction {
    [CmdletBinding()]
    param(
        [string]$Stage,
        [string]$Module,
        [string]$Action,
        [string]$Target,
        [string]$PkgSource,
        [scriptblock]$Command,
        [hashtable]$StateBefore,
        [scriptblock]$StateAfterProbe,
        [string]$RollbackCmd = ""
    )

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $exitCode = 0
    $errMsg = "OK"

    try {
        & $Command
        if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
            $exitCode = $LASTEXITCODE
            $errMsg = "Befehl beendet mit Exit-Code $exitCode"
        }
    }
    catch {
        $exitCode = 1
        $errMsg = $_.Exception.Message
    }

    $sw.Stop()
    $stateAfter = if ($StateAfterProbe) { & $StateAfterProbe } else { @{ installed = ($exitCode -eq 0); version = $null } }
    $lvl = if ($exitCode -eq 0) { "SUCCESS" } else { "ERROR" }

    Write-M1K3Log -Level $lvl -Stage $Stage -Module $Module -Action $Action -Target $Target `
        -PkgSource $PkgSource -Message $errMsg -StateBefore $StateBefore -StateAfter $stateAfter `
        -DurationMs ([int]$sw.ElapsedMilliseconds) -ExitCode $exitCode -RollbackCmd $RollbackCmd

    return $exitCode
}



function Invoke-M1K3MigrateState {
    $state = if (Test-Path -LiteralPath $script:M1K3_MS_StateFile) {
        Get-Content -LiteralPath $script:M1K3_MS_StateFile -Raw | ConvertFrom-Json
    } else {
        [PSCustomObject]@{ host = $script:M1K3_MS_Host; updated_at = ""; installed_items = @() }
    }
    $active = @{}
    foreach ($it in @($state.installed_items)) { if ($it.id -and -not ($it.stage -eq "LegacyNAS" -and $it.id -notmatch "\.")) { $active[$it.id] = $it } }

    # 1. Alte Desktop\_Logs\*.txt auswerten
    $legacyDirs = @(
        (Join-Path $env:USERPROFILE "Desktop\_Logs"),
        $script:M1K3_MS_LogDir
    )
    if ($env:M1K3_LEGACY_LOG_DIR -and (Test-Path -LiteralPath $env:M1K3_LEGACY_LOG_DIR)) {
        $legacyDirs += $env:M1K3_LEGACY_LOG_DIR
    }
    $txtFiles = foreach ($d in $legacyDirs) {
        if (Test-Path -LiteralPath $d) {
            Get-ChildItem -Path $d -Filter "*.txt" -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $script:M1K3_MS_Host }
        }
    }
    foreach ($tf in ($txtFiles | Sort-Object Name)) {
        $isRemove = $tf.Name -match "Remove|Rollback"
        foreach ($rawLine in (Get-Content -LiteralPath $tf.FullName -ErrorAction SilentlyContinue)) {
            $line = $rawLine -replace '\x1b\[[0-9;]*m', ''
            if ($isRemove) {
                if ($line -match 'Deinstalliere\s+([A-Za-z0-9._-]+)') {
                    $pkg = $Matches[1].TrimEnd('.')
                    $active.Remove($pkg)
                }
            } else {
                if ($line -match 'Installiere\s+[^()]+\(([A-Za-z0-9_-]+\.[A-Za-z0-9._-]+)\)') {
                    $pkg = $Matches[1]
                    if (-not $active.ContainsKey($pkg)) {
                        $active[$pkg] = [PSCustomObject]@{
                            id           = $pkg
                            stage        = "LegacyNAS"
                            run_id       = $tf.Name
                            installed_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
                            target_path  = ""
                            rollback_cmd = "winget uninstall --id $pkg --exact --silent"
                        }
                    }
                }
            }
        }
    }

    # 2. Bisherige *_rollout.jsonl und *_rollback.jsonl konsolidieren
    Get-ChildItem -Path $script:M1K3_MS_LogDir -Filter "*_rollout.jsonl" -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
        foreach ($line in (Get-Content -LiteralPath $_.FullName -ErrorAction SilentlyContinue)) {
            try {
                $ev = $line | ConvertFrom-Json
                if ($ev.level -eq "SUCCESS" -and -not [string]::IsNullOrWhiteSpace($ev.rollback_cmd)) {
                    $active[$ev.target] = [PSCustomObject]@{
                        id           = $ev.target
                        stage        = $ev.stage
                        run_id       = $ev.run_id
                        installed_at = $ev.timestamp
                        target_path  = $ev.state_after.config_path
                        rollback_cmd = $ev.rollback_cmd
                    }
                }
            } catch {}
        }
    }

    $state.updated_at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
    $state.installed_items = @($active.Values)
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $script:M1K3_MS_StateFile -Encoding UTF8
}
