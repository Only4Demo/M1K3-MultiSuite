function Install-M1K3Package {
    param([string]$Stage, [string]$Name, [string]$Cmd, [string]$WingetId)
    if ([string]::IsNullOrWhiteSpace($WingetId)) {
        Write-M1K3Log -Level "INFO" -Stage $Stage -Module "pkg-manager" -Action "SKIP" -Target $Name -PkgSource "winget" -Message "Kein winget-Mapping"
        return
    }
    if (-not [string]::IsNullOrWhiteSpace($Cmd)) {
        $existing = Get-Command $Cmd -ErrorAction SilentlyContinue
        if ($existing) {
            Write-M1K3Log -Level "INFO" -Stage $Stage -Module "pkg-manager" -Action "CHECK" -Target $Name -PkgSource "winget" `
                -Message "Bereits installiert" -StateBefore @{ installed = $true; version = "existing" } `
                -StateAfter @{ installed = $true; version = "existing"; config_path = $existing.Source }
            return
        }
    }
    Invoke-M1K3TrackedAction -Stage $Stage -Module "pkg-manager" -Action "INSTALL" -Target $Name -PkgSource "winget" `
        -StateBefore @{ installed = $false; version = $null } `
        -RollbackCmd "winget uninstall --id $WingetId --silent" `
        -Command { winget install --id $WingetId --exact --silent --accept-package-agreements --accept-source-agreements } `
        -StateAfterProbe {
            $after = if ($Cmd) { Get-Command $Cmd -ErrorAction SilentlyContinue } else { $null }
            return @{ installed = $true; version = "latest"; config_path = if ($after) { $after.Source } else { $WingetId } }
        } | Out-Null
}
