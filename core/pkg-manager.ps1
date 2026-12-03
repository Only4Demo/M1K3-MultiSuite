function Update-M1K3SessionPath {
    $machinePath = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath    = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:PATH    = "$userPath;$machinePath"
}

function Install-M1K3Package {
    param([string]$Stage, [string]$Name, [string]$Cmd, [string]$WingetId)

        if ($Name -eq "google-chrome") {
        $chromePaths = @(
            "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
            "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
            "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
        )
        if ($chromePaths | Where-Object { Test-Path -LiteralPath $_ }) {
            Write-M1K3Log -Level "INFO" -Stage $Stage -Module "pkg-manager" -Action "CHECK" -Target $Name -PkgSource "winget" -Message "Bereits installiert (chrome.exe)"
            return
        }
    }

    if ([string]::IsNullOrWhiteSpace($WingetId)) {
        Write-M1K3Log -Level "INFO" -Stage $Stage -Module "pkg-manager" -Action "SKIP" -Target $Name -PkgSource "winget" -Message "Kein winget-Mapping"
        return
    }

    Update-M1K3SessionPath
    if (-not [string]::IsNullOrWhiteSpace($Cmd)) {
        $existing = Get-Command $Cmd -ErrorAction SilentlyContinue
        if ($existing) {
            Write-M1K3Log -Level "INFO" -Stage $Stage -Module "pkg-manager" -Action "CHECK" -Target $Name -PkgSource "winget" `
                -Message "Bereits installiert" -StateBefore @{ installed = $true; version = "existing" } `
                -StateAfter @{ installed = $true; version = "existing"; config_path = $existing.Source }
            return
        }
    }

    Write-Host "[INSTALL] Lade & installiere $Name ($WingetId)..." -ForegroundColor Cyan
    Invoke-M1K3TrackedAction -Stage $Stage -Module "pkg-manager" -Action "INSTALL" -Target $Name -PkgSource "winget" `
        -StateBefore @{ installed = $false; version = $null } `
        -RollbackCmd "winget uninstall --id $WingetId --silent" `
        -Command {
            winget install --id $WingetId --exact --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
                winget install --id $WingetId --exact --silent --scope user --accept-package-agreements --accept-source-agreements; if ($LASTEXITCODE -eq -1978335189) { $global:LASTEXITCODE = 0 }
            }
            if ($LASTEXITCODE -eq -1978335189) { $global:LASTEXITCODE = 0 }
            Update-M1K3SessionPath
        } `
        -StateAfterProbe {
            $after = if ($Cmd) { Get-Command $Cmd -ErrorAction SilentlyContinue } else { $null }
            return @{ installed = $true; version = "latest"; config_path = if ($after) { $after.Source } else { $WingetId } }
        } | Out-Null
}

