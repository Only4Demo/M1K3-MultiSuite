param(
    [string]$Stage = "Must2Have"
)
$ErrorActionPreference = "Stop"
$RepoUrl = "https://github.com" + "/Only4Demo/M1K3-MultiSuite.git"
$DestDir = "C:\Dev\M1K3-MultiSuite"

Write-Host "=== M1K3-MultiSuite Windows Bootstrap (Stage: $Stage) ===" -ForegroundColor Cyan

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "[1/3] Installiere Git im Benutzerkontext (ohne UAC)..." -ForegroundColor Yellow
    winget install --id Git.Git -e --scope user --silent --accept-package-agreements --accept-source-agreements --override "/VERYSILENT /NORESTART /CURRENTUSER /DIR=`"$env:LOCALAPPDATA\Programs\Git`"" | Out-Null
    $env:PATH = "$env:LOCALAPPDATA\Programs\Git\cmd;$env:ProgramFiles\Git\cmd;$env:PATH"
}

if (-not (Test-Path -LiteralPath "C:\Dev")) {
    New-Item -ItemType Directory -Path "C:\Dev" -Force | Out-Null
}

if (Test-Path -LiteralPath (Join-Path $DestDir ".git")) {
    Write-Host "[2/3] Aktualisiere bestehendes Repository..." -ForegroundColor Yellow
    git -C $DestDir pull
} else {
    if (Test-Path -LiteralPath $DestDir) { Remove-Item -LiteralPath $DestDir -Recurse -Force }
    Write-Host "[2/3] Klone Repository nach $DestDir..." -ForegroundColor Yellow
    git clone $RepoUrl $DestDir
}

Write-Host "[3/3] Starte Installation (-Stage $Stage)..." -ForegroundColor Green
Set-Location $DestDir
powershell -ExecutionPolicy Bypass -File (Join-Path $DestDir "install.ps1") -Stage $Stage
