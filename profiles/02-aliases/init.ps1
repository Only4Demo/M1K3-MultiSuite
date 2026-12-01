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
