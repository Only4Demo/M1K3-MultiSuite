param(
    [string]$Stage = "Must2Have"
)
$ErrorActionPreference = "Stop"
$RepoUrl = "https://github.com" + "/Only4Demo/M1K3-MultiSuite.git"
$ZipUrl  = "https://github.com" + "/Only4Demo/M1K3-MultiSuite/archive/refs/heads/main.zip"
$DestDir = "C:\Dev\M1K3-MultiSuite"

Write-Host "=== M1K3-MultiSuite Windows Bootstrap (Stage: $Stage) ===" -ForegroundColor Cyan

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "[1/3] Installiere Git via winget..." -ForegroundColor Yellow
    try {
        winget install --id Git.Git -e --scope user --silent --accept-package-agreements --accept-source-agreements | Out-Null
        $env:PATH = "$env:ProgramFiles\Git\cmd;$env:LOCALAPPDATA\Programs\Git\cmd;$env:PATH"
    } catch {}
}

if (-not (Test-Path -LiteralPath "C:\Dev")) {
    New-Item -ItemType Directory -Path "C:\Dev" -Force | Out-Null
}

if (Get-Command git -ErrorAction SilentlyContinue) {
    if (Test-Path -LiteralPath (Join-Path $DestDir ".git")) {
        Write-Host "[2/3] Aktualisiere bestehendes Repository..." -ForegroundColor Yellow
        git -C $DestDir pull
    } else {
        if (Test-Path -LiteralPath $DestDir) { Remove-Item -LiteralPath $DestDir -Recurse -Force }
        Write-Host "[2/3] Klone Repository nach $DestDir..." -ForegroundColor Yellow
        git clone $RepoUrl $DestDir
    }
} else {
    Write-Host "[2/3] Git nicht verfuegbar - lade ZIP-Archiv..." -ForegroundColor Yellow
    $zipFile = Join-Path $env:TEMP "M1K3-MultiSuite.zip"
    Invoke-WebRequest -Uri $ZipUrl -OutFile $zipFile -UseBasicParsing
    if (Test-Path -LiteralPath $DestDir) { Remove-Item -LiteralPath $DestDir -Recurse -Force }
    Expand-Archive -Path $zipFile -DestinationPath "C:\Dev" -Force
    Rename-Item -Path "C:\Dev\M1K3-MultiSuite-main" -NewName "M1K3-MultiSuite"
    Remove-Item -LiteralPath $zipFile -Force -ErrorAction SilentlyContinue
}

Write-Host "[3/3] Starte Installation (-Stage $Stage)..." -ForegroundColor Green
Set-Location $DestDir
powershell -ExecutionPolicy Bypass -File (Join-Path $DestDir "install.ps1") -Stage $Stage
