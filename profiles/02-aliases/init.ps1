if (Get-Command eza -ErrorAction SilentlyContinue) {
    Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
    function ls { eza --icons --group-directories-first @args }
    function ll { eza -lh --icons --group-directories-first --git @args }
    function la { eza -lah --icons --group-directories-first --git @args }
    function lt { eza --tree --level=2 --icons @args }
    function lta { eza --tree --level=2 -a --icons @args }
}

if (Get-Command bat -ErrorAction SilentlyContinue) {
    Remove-Item Alias:cat -Force -ErrorAction SilentlyContinue
    function cat { bat --paging=never @args }
}

if (Get-Command lazygit -ErrorAction SilentlyContinue)   { Set-Alias -Name lg -Value lazygit }
if (Get-Command yazi -ErrorAction SilentlyContinue)      { Set-Alias -Name yz -Value yazi }
if (Get-Command fastfetch -ErrorAction SilentlyContinue) { Set-Alias -Name ff -Value fastfetch }

function m1k3-update {
    if ($env:M1K3_MS_ROOT -and (Test-Path $env:M1K3_MS_ROOT)) {
        Write-Host "Aktualisiere M1K3-MultiSuite unter $env:M1K3_MS_ROOT ..." -ForegroundColor Cyan
        git -C $env:M1K3_MS_ROOT pull --ff-only
    } else {
        Write-Warning "M1K3_MS_ROOT ist nicht gesetzt."
    }
}

function m1k3-logs {
    Get-ChildItem -Path (Join-Path $env:M1K3_MS_ROOT "logs") | Sort-Object LastWriteTime -Descending
}

function m1k3-doctor / m1k3-test {
    Write-Host "=== M1K3-MultiSuite Health-Check ===" -ForegroundColor Cyan
    Write-Host "Root:      $($env:M1K3_MS_ROOT)"
    Write-Host "PS-Ver:    $($PSVersionTable.PSVersion)"
    $tools = @("oh-my-posh", "btop", "fastfetch", "eza", "bat", "rg", "fd", "zoxide", "fzf", "yazi", "lazygit", "jq", "gsudo")
    foreach ($t in $tools) {
        $cmd = Get-Command $t -ErrorAction SilentlyContinue
        if ($cmd) {
            Write-Host ("  [OK]   {0,-12} -> {1}" -f $t, $cmd.Source) -ForegroundColor Green
        } else {
            Write-Host ("  [MISS] {0,-12}" -f $t) -ForegroundColor DarkGray
        }
    }
}

function upall {
    Write-Host "=== M1K3-MultiSuite: System- & Tool-Update (upall) ===" -ForegroundColor Cyan
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        winget upgrade --all --include-unknown --accept-package-agreements --accept-source-agreements
    }
    if (Get-Command tldr -ErrorAction SilentlyContinue) { tldr --update }
    m1k3-update
}

# === M1K3 POWER-USER FUNKTIONEN & CHEATSHEET (WINDOWS) ===
function .. { Set-Location .. }
function ... { Set-Location ..\.. }
function .... { Set-Location ..\..\.. }
Set-Alias -Name c -Value Clear-Host -Option AllScope -ErrorAction SilentlyContinue
if (Get-Command doggo -ErrorAction SilentlyContinue) { Set-Alias -Name dig -Value doggo -Option AllScope }
if (Get-Command xh -ErrorAction SilentlyContinue) { Set-Alias -Name http -Value xh -Option AllScope }
if (Get-Command trip -ErrorAction SilentlyContinue) {
    Remove-Item Alias:trippy -Force -ErrorAction SilentlyContinue
    function trippy {
        trip @args
        [Console]::Write("`e[?1049l")
        Clear-Host
    }
}

function reload {
    $env:M1K3_MS_AUTOSTARTED = $null
    . $PROFILE
    Write-Host "[OK] PowerShell-Profil neu geladen." -ForegroundColor Green
}

function y {
    $tmp = [System.IO.Path]::GetTempFileName()
    yazi @args --cwd-file="$tmp"
    $cwd = Get-Content -LiteralPath $tmp -ErrorAction SilentlyContinue
    if ($cwd -and (Test-Path -LiteralPath $cwd) -and ($cwd -ne $PWD.Path)) {
        Set-Location -LiteralPath $cwd
    }
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}

function myip {
    $localIp = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.InterfaceAlias -notmatch "Loopback|vEthernet" -and $_.PrefixOrigin -ne "WellKnown" } |
        Select-Object -First 1 -ExpandProperty IPAddress)
    $pubIp = try { (Invoke-RestMethod -Uri "https://ipify.org" -TimeoutSec 4) } catch { "nicht erreichbar" }
    Write-Host "Lokal:       $(if ($localIp) { $localIp } else { 'unbekannt' })" -ForegroundColor Cyan
    Write-Host "Oeffentlich: $pubIp" -ForegroundColor Green
}

function ports {
    param([string]$Filter = "")
    $conns = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
        Select-Object LocalAddress, LocalPort, OwningProcess, @{Name="Process";Expression={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} |
        Sort-Object LocalPort
    if ($Filter) {
        $conns | Where-Object { $_.Process -match $Filter -or $_.LocalPort -match $Filter } | Format-Table -AutoSize
    } else {
        $conns | Format-Table -AutoSize
    }
}

function portcheck {
    param([Parameter(Mandatory)][string]$TargetHost, [Parameter(Mandatory)][int]$Port)
    Test-NetConnection -ComputerName $TargetHost -Port $Port
}

function tailf {
    param([Parameter(Mandatory)][string]$Path)
    Get-Content -LiteralPath $Path -Wait -Tail 25
}

function help-m1k3 {
    param([string]$Filter = "")
    $items = @(
        [PSCustomObject]@{ Kategorie = "Navigation"; Befehl = ".. / ... / ....";          Beschreibung = "1, 2 oder 3 Verzeichnisebenen nach oben wechseln" }
        [PSCustomObject]@{ Kategorie = "Navigation"; Befehl = "z <ordner> / zi";          Beschreibung = "Intelligenter Verzeichnissprung (zoxide / interaktiv)" }
        [PSCustomObject]@{ Kategorie = "Navigation"; Befehl = "y";                        Beschreibung = "Yazi starten (mit Verzeichniswechsel beim Beenden)" }
        [PSCustomObject]@{ Kategorie = "Dateien";    Befehl = "ls / ll / la / lt / lta";  Beschreibung = "Dateien mit Icons, Details, versteckten Dateien oder Baumansicht (eza)" }
        [PSCustomObject]@{ Kategorie = "Dateien";    Befehl = "cat <datei>";              Beschreibung = "Syntax-Highlighting mit bat" }
        [PSCustomObject]@{ Kategorie = "Git";        Befehl = "lg / gs / ga / gc / gp";   Beschreibung = "Lazygit & Git-Kurzformen" }
        [PSCustomObject]@{ Kategorie = "System";     Befehl = "btop / fastfetch / gsudo"; Beschreibung = "Systemmonitor, Systeminfo & Admin-Ausfuehrung" }
        [PSCustomObject]@{ Kategorie = "Suite";      Befehl = "m1k3-doctor / upall / reload"; Beschreibung = "Health-Check, System-Update & Profil neu laden" }
        [PSCustomObject]@{ Kategorie = "Netzwerk";   Befehl = "myip / ports / portcheck"; Beschreibung = "IP-Adressen, offene Ports & TCP-Verbindungstest" }
        [PSCustomObject]@{ Kategorie = "Netzwerk";   Befehl = "tailf / trippy / dig / http"; Beschreibung = "Live-Log, Trippy, Doggo & xh" }
    )
    Write-Host "`n=== M1K3-MultiSuite Cheatsheet ===" -ForegroundColor Cyan
    if ($Filter) {
        $items | Where-Object { $_.Kategorie -match $Filter -or $_.Befehl -match $Filter -or $_.Beschreibung -match $Filter } | Format-Table -AutoSize
    } else {
        $items | Format-Table -AutoSize
    }
}


function m1k3-test {
    $e = [char]27
    Write-Host "`n=== M1K3-MultiSuite ANSI 256-Color & TrueColor Terminal-Test ===" -ForegroundColor Cyan
    Write-Host "Standard & High-Intensity (000-015):" -ForegroundColor DarkGray
    for ($i = 0; $i -le 15; $i++) {
        $fg = if ($i -ge 7 -and $i -ne 8 -and $i -ne 12) { 0 } else { 15 }
        $num = $i.ToString("000")
        Write-Host -NoNewline "$e[48;5;${i}m$e[38;5;${fg}m $num $e[0m"
        if ($i -eq 7) { Write-Host "" }
    }
    Write-Host "`n`n216-Color Cube (016-231):" -ForegroundColor DarkGray
    for ($i = 16; $i -le 231; $i++) {
        $fg = if ((($i - 16) % 36) -ge 18) { 0 } else { 15 }
        $num = $i.ToString("000")
        Write-Host -NoNewline "$e[48;5;${i}m$e[38;5;${fg}m $num $e[0m"
        if ((($i - 15) % 12) -eq 0) { Write-Host "" }
    }
    Write-Host "`nGrayscale Ramp (232-255):" -ForegroundColor DarkGray
    for ($i = 232; $i -le 255; $i++) {
        $fg = if ($i -ge 244) { 0 } else { 15 }
        $num = $i.ToString("000")
        Write-Host -NoNewline "$e[48;5;${i}m$e[38;5;${fg}m $num $e[0m"
        if ($i -eq 243) { Write-Host "" }
    }
    Write-Host "`n`nTrueColor (24-Bit) & Nerd-Font Check:" -ForegroundColor DarkGray
    for ($col = 0; $col -lt 60; $col++) {
        $r = 255 - ($col * 4)
        $g = $col * 4
        $b = 128 + (($col % 30) * 4)
        Write-Host -NoNewline "$e[48;2;${r};${g};${b}m $e[0m"
    }
    Write-Host "`n  macOS   Linux   Windows   Git   Folder   Admin   Ready`n" -ForegroundColor Green
}
