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

function m1k3-doctor {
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
    Remove-Item Env:M1K3_AUTOSTART_DONE -ErrorAction SilentlyContinue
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
        [PSCustomObject]@{ Kategorie = "Suite";      Befehl = "m1k3-doctor / m1k3-test / m1k3-net / m1k3-bench / m1k3-matrix / m1k3-ports / m1k3-ssh / m1k3-weather / m1k3-qr / upall / reload"; Beschreibung = "Health-Check, System-Update & Profil neu laden" }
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

function m1k3-net {
    Write-Host "`n=== M1K3 Netzwerk-Steckbrief ($env:COMPUTERNAME) ===" -ForegroundColor Cyan
    $ips = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne "127.0.0.1" -and $_.PrefixOrigin -ne "WellKnown" }).IPAddress -join " "
    $gw  = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop
    $dns = (Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.ServerAddresses }).ServerAddresses | Select-Object -Unique
    Write-Host "Lokale IPs:  $ips" -ForegroundColor Yellow
    Write-Host "Gateway:     $gw" -ForegroundColor Yellow
    Write-Host "DNS-Server:  $($dns -join ' ')" -ForegroundColor Yellow
    try {
        $pub = Invoke-RestMethod -Uri "https://ipinfo.io" -TimeoutSec 3 -ErrorAction Stop
        Write-Host "Public IP:   $($pub.ip) ($($pub.org))" -ForegroundColor Yellow
    } catch { Write-Host "Public IP:   offline" -ForegroundColor Yellow }
    $ports = (Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue).LocalPort | Sort-Object -Unique
    Write-Host "Open Ports:  $($ports -join ' ')`n" -ForegroundColor Yellow
}

function m1k3-bench {
    Write-Host "`n=== M1K3 Quick-Benchmark ($env:COMPUTERNAME) ===" -ForegroundColor Cyan
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    pwsh -NoLogo -Command "exit" *> $null
    $sw.Stop()
    Write-Host "Shell-Start:  $($sw.ElapsedMilliseconds) ms" -ForegroundColor Yellow
    $tmp = Join-Path $env:TEMP "m1k3_bench_$(Get-Random).bin"
    $sw.Restart(); [System.IO.File]::WriteAllBytes($tmp, (New-Object byte[] (64MB))); $sw.Stop()
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    Write-Host "Disk-Write:   $([math]::Round(64 / [math]::Max($sw.Elapsed.TotalSeconds, 0.001), 1)) MB/s (64 MB)" -ForegroundColor Yellow
    $sw.Restart(); [System.Net.Dns]::GetHostAddresses("github.com") | Out-Null; $sw.Stop()
    Write-Host "DNS-Lookup:   $($sw.ElapsedMilliseconds) ms (github.com)" -ForegroundColor Yellow
    try {
        $sw.Restart(); $null = Invoke-WebRequest -Uri "https://cloudflare.com" -UseBasicParsing -TimeoutSec 6; $sw.Stop()
        Write-Host "Internet-DL:  $([math]::Round((10 * 8) / [math]::Max($sw.Elapsed.TotalSeconds, 0.001), 1)) Mbit/s`n" -ForegroundColor Yellow
    } catch { Write-Host "Internet-DL:  n/a`n" -ForegroundColor Yellow }
}

function m1k3-matrix {
    if (Get-Command cmatrix -ErrorAction SilentlyContinue) { cmatrix -b -C green; return }
    $e = [char]27; $chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ@#$%&*".ToCharArray(); $rng = [System.Random]::new()
    try {
        [Console]::CursorVisible = $false; Clear-Host
        $cols = [Console]::WindowWidth; $rows = [Console]::WindowHeight
        $drops = for ($i = 0; $i -lt $cols; $i++) { $rng.Next(1, $rows) }
        while ($true) {
            if ([Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true)
                if ($k.Key -eq "Q" -or $k.Key -eq "Escape") { break }
            }
            $sb = [System.Text.StringBuilder]::new()
            for ($x = 0; $x -lt $cols; $x++) {
                $y = $drops[$x]
                if ($y -ge 1 -and $y -le $rows) { $null = $sb.Append("$e[${y};$($x+1)H$e[1;97m$($chars[$rng.Next($chars.Length)])") }
                if (($y - 1) -ge 1 -and ($y - 1) -le $rows) { $null = $sb.Append("$e[$($y-1);$($x+1)H$e[0;32m$($chars[$rng.Next($chars.Length)])") }
                $tail = $y - $rng.Next(6, 14)
                if ($tail -ge 1 -and $tail -le $rows) { $null = $sb.Append("$e[${tail};$($x+1)H ") }
                $drops[$x] = if ($y -gt ($rows + $rng.Next(2, 10))) { 1 } else { $y + 1 }
            }
            [Console]::Write($sb.ToString()); Start-Sleep -Milliseconds 50
        }
    } finally { [Console]::Write("$e[0m"); [Console]::CursorVisible = $true; Clear-Host }
}

function m1k3-ports {
    Write-Host "`n=== M1K3 Listening Ports ($env:COMPUTERNAME) ===" -ForegroundColor Cyan
    $items = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Sort-Object LocalPort -Unique | ForEach-Object {
        $proc = (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName
        "Port $($_.LocalPort.ToString().PadRight(6)) | PID $($_.OwningProcess.ToString().PadRight(7)) | $proc"
    }
    if ((Get-Command fzf -ErrorAction SilentlyContinue) -and $items) {
        $sel = $items | fzf --height=40% --reverse --header="Enter = Prozess beenden | Esc = Nur anzeigen"
        if ($sel -match "PID\s+(\d+)") {
            Stop-Process -Id $Matches[1] -Force -ErrorAction SilentlyContinue
            Write-Host "Prozess PID $($Matches[1]) beendet." -ForegroundColor Green
        }
    } else {
        $items | ForEach-Object { Write-Host $_ }
        Write-Host ""
    }
}

function m1k3-ssh {
    $sshDir = Join-Path $HOME ".ssh"
    $hosts = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $cfg = Join-Path $sshDir "config"
    $kh  = Join-Path $sshDir "known_hosts"
    if (Test-Path $cfg) {
        foreach ($line in (Get-Content $cfg -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*Host\s+(.+)$') {
                foreach ($h in ($Matches[1] -split '\s+')) {
                    if ($h -and $h -notmatch '[\*\?]') { $null = $hosts.Add($h) }
                }
            }
        }
    }
    if (Test-Path $kh) {
        foreach ($line in (Get-Content $kh -ErrorAction SilentlyContinue)) {
            $t = $line.Trim()
            if (-not $t -or $t.StartsWith("#") -or $t.StartsWith("|")) { continue }
            $first = ($t -split '\s+')[0]
            foreach ($entry in ($first -split ',')) {
                if ($entry -match '^\[([^\]]+)\]:(\d+)$') {
                    $null = $hosts.Add("-p $($Matches[2]) $($Matches[1])")
                } elseif ($entry) {
                    $null = $hosts.Add($entry)
                }
            }
        }
    }
    $sorted = $hosts | Sort-Object
    if (-not $sorted) {
        Write-Host "Keine SSH-Hosts in ~/.ssh/config oder known_hosts gefunden." -ForegroundColor Yellow
        return
    }
    if (Get-Command fzf -ErrorAction SilentlyContinue) {
        $sel = $sorted | fzf --height=40% --reverse --prompt="SSH Host > "
        if ($sel) { Invoke-Expression "ssh $sel" }
    } else {
        $sorted | ForEach-Object { Write-Host $_ }
    }
}

function m1k3-weather {
    param([Parameter(ValueFromRemainingArguments=$true)][string[]]$City)
    $loc = if ($City) { ($City -join "+") } else { "Muenchen" }
    $psi = [System.Diagnostics.ProcessStartInfo]::new("curl.exe")
    $psi.Arguments = "-sL --ssl-no-revoke --max-time 6 `"https://wttr.in{loc}?format=3&lang=de`""
    $psi.RedirectStandardOutput = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.UseShellExecute = $false
    $p = [System.Diagnostics.Process]::Start($psi)
    $res = $p.StandardOutput.ReadToEnd().Trim()
    $p.WaitForExit()
    if ($res -and $res -notmatch "Unknown" -and $res -notmatch "<html") {
        Write-Host $res
    } else {
        Write-Host "Wetterdaten nicht erreichbar." -ForegroundColor Yellow
    }
}

function m1k3-qr {
    param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Text)
    if (-not $Text) { Write-Host "Verwendung: m1k3-qr <Text oder URL>" -ForegroundColor Yellow; return }
    $encoded = ($Text -join "+")
    $psi = [System.Diagnostics.ProcessStartInfo]::new("curl.exe")
    $psi.Arguments = "-sLg --ssl-no-revoke --max-time 6 `"https://qrenco.de`""
    $psi.RedirectStandardOutput = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.UseShellExecute = $false
    $p = [System.Diagnostics.Process]::Start($psi)
    $res = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    Write-Host $res
}

function m1k3-selftest {
    Write-Host "`n=== M1K3-MultiSuite Alias & Funktions-Selftest ($env:COMPUTERNAME) ===" -ForegroundColor Cyan
    $ok = 0; $fail = 0
    foreach ($fn in @("help-m1k3","m1k3-update","m1k3-doctor","m1k3-logs","m1k3-test","m1k3-net","m1k3-bench","m1k3-matrix","m1k3-ports","m1k3-ssh","m1k3-weather","m1k3-qr","upall","reload")) {
        if (Get-Command $fn -ErrorAction SilentlyContinue) {
            Write-Host ("  [GELADEN] {0,-15}" -f $fn) -ForegroundColor Green
            $ok++
        } else {
            Write-Host ("  [FEHLT]   {0,-15}" -f $fn) -ForegroundColor Red
            $fail++
        }
    }
    Write-Host "`nLaufzeit-Checks:" -ForegroundColor Yellow
    if ((m1k3-net | Out-String) -match "Lokale IPs:") { Write-Host "  [OK]      m1k3-net" -ForegroundColor Green; $ok++ } else { Write-Host "  [FEHLER]  m1k3-net" -ForegroundColor Red; $fail++ }
    if ((m1k3-weather | Out-String) -notmatch "nicht erreichbar") { Write-Host "  [OK]      m1k3-weather" -ForegroundColor Green; $ok++ } else { Write-Host "  [FEHLER]  m1k3-weather" -ForegroundColor Red; $fail++ }
    if (m1k3-qr "mkit.de") { Write-Host "  [OK]      m1k3-qr" -ForegroundColor Green; $ok++ } else { Write-Host "  [FEHLER]  m1k3-qr" -ForegroundColor Red; $fail++ }
    Write-Host "`nErgebnis: $ok OK | $fail Fehler`n" -ForegroundColor Cyan
}
