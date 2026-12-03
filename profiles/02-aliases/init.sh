#!/usr/bin/env bash
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -lh --icons --group-directories-first --git'
    alias la='eza -lah --icons --group-directories-first --git'
    alias lt='eza --tree --level=2 --icons'
    alias lta='eza --tree --level=2 -a --icons'
fi

if command -v bat >/dev/null 2>&1; then
    alias cat='bat --paging=never'
elif command -v batcat >/dev/null 2>&1; then
    alias bat='batcat'
    alias cat='batcat --paging=never'
fi

command -v rg >/dev/null 2>&1        && alias grep='rg'
command -v lazygit >/dev/null 2>&1   && alias lg='lazygit'
command -v yazi >/dev/null 2>&1      && alias yz='yazi'
command -v fastfetch >/dev/null 2>&1 && alias ff='fastfetch'

m1k3-update() {
    if [[ -n "${M1K3_MS_ROOT:-}" && -d "$M1K3_MS_ROOT" ]]; then
        echo "Aktualisiere M1K3-MultiSuite unter $M1K3_MS_ROOT ..."
        git -C "$M1K3_MS_ROOT" pull --ff-only
    else
        echo "Fehler: M1K3_MS_ROOT ist nicht gesetzt." >&2
    fi
}

m1k3-logs() {
    ls -lh "${M1K3_MS_ROOT}/logs/"
}

m1k3-doctor / m1k3-test / m1k3-net / m1k3-bench / m1k3-matrix() {
    echo "=== M1K3-MultiSuite Health-Check ==="
    echo "Root:      ${M1K3_MS_ROOT:-NICHT GESETZT}"
    echo "Shell:     ${SHELL:-unknown}"
    echo "Theme:     ${M1K3_MS_OMP_THEME:-m1k3-default.omp.json}"
    for tool in oh-my-posh btop fastfetch eza bat rg fd zoxide fzf yazi lazygit jq; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf "  [OK]   %-12s -> %s\n" "$tool" "$(command -v "$tool")"
        else
            printf "  [MISS] %-12s\n" "$tool"
        fi
    done
}

unalias upall 2>/dev/null || true
upall() {
    echo "=== M1K3-MultiSuite: System- & Tool-Update (upall) ==="
    if command -v port >/dev/null 2>&1; then
        sudo port selfupdate && sudo port upgrade outdated
    elif command -v brew >/dev/null 2>&1; then
        brew trust --formula jandedobbeleer/oh-my-posh/oh-my-posh >/dev/null 2>&1 || true; brew update && brew upgrade
    elif command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update && sudo apt-get upgrade -y && sudo apt-get autoremove -y
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf upgrade -y
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Syu --noconfirm
    fi
    command -v tldr >/dev/null 2>&1 && tldr --update >/dev/null 2>&1 || true
    m1k3-update
}

# === M1K3 POWER-USER ALIASES & FUNKTIONEN (MIGRIERT) ===
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias c="clear"
alias hosts="sudo nano /etc/hosts"
command -v doggo >/dev/null 2>&1 && alias dig="doggo"
command -v xh >/dev/null 2>&1 && alias http="xh"

# === M1K3 POWER-USER ALIASES & FUNKTIONEN ===
alias ..="cd .."
alias ...="cd ../.."
alias ....="cd ../../.."
alias c="clear"
alias hosts="sudo nano /etc/hosts"
command -v doggo >/dev/null 2>&1 && alias dig="doggo"
command -v xh >/dev/null 2>&1 && alias http="xh"
command -v jq >/dev/null 2>&1 && alias json="jq ."
command -v yq >/dev/null 2>&1 && alias yaml="yq ."

reload() {
    unset M1K3_MS_AUTOSTARTED
    if [[ -n "${ZSH_VERSION:-}" ]]; then
        source "$HOME/.zshrc" && echo -e "\033[0;32m[OK] Zsh-Profil neu geladen.\033[0m"
    else
        source "$HOME/.bashrc" && echo -e "\033[0;32m[OK] Bash-Profil neu geladen.\033[0m"
    fi
}

y() {
    local tmp cwd
    tmp="$(mktemp -t yazi-cwd.XXXXXX 2>/dev/null || mktemp)"
    yazi "$@" --cwd-file="$tmp"
    cwd="$(command cat -- "$tmp")"
    if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
        builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
}

extract() {
    if [[ -z "${1:-}" || ! -f "$1" ]]; then
        echo "Verwendung: extract <archivdatei>"; return 1
    fi
    if command -v ouch >/dev/null 2>&1; then
        ouch decompress "$1"
    else
        case "$1" in
            *.tar.bz2|*.tbz2) tar xjf "$1" ;;
            *.tar.gz|*.tgz)   tar xzf "$1" ;;
            *.tar.xz|*.txz)   tar xJf "$1" ;;
            *.tar)            tar xf "$1" ;;
            *.zip)            unzip "$1" ;;
            *.7z)             7zz x "$1" || 7z x "$1" ;;
            *)                echo "Unbekanntes Archivformat: $1" ;;
        esac
    fi
}

myip() {
    local local_ip pub_ip sub="api" dom="ipify.org"
    if [[ "$(uname -s)" == "Darwin" ]]; then
        local def_if
        def_if="$(route -n get default 2>/dev/null | awk '/interface:/ {print $2; exit}')"
        local_ip="$(ipconfig getifaddr "${def_if:-en0}" 2>/dev/null || ipconfig getifaddr en0 2>/dev/null || echo "nicht verbunden")"
    else
        local_ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
    fi
    pub_ip="$(curl -fsSL --max-time 4 "https://${sub}.${dom}" 2>/dev/null || echo "nicht erreichbar")"
    echo -e "\033[0;36mLokal:      \033[0m ${local_ip:-unbekannt}"
    echo -e "\033[0;32mOeffentlich:\033[0m $pub_ip"
}

ports() {
    local filter="${1:-}"
    if [[ "$(uname -s)" == "Darwin" ]]; then
        if [[ -n "$filter" ]]; then sudo lsof -iTCP -sTCP:LISTEN -P -n | grep -i "$filter"; else sudo lsof -iTCP -sTCP:LISTEN -P -n; fi
    else
        if [[ -n "$filter" ]]; then sudo ss -tulpn | grep -i "$filter"; else sudo ss -tulpn; fi
    fi
}

portcheck() {
    if [[ -z "${1:-}" || -z "${2:-}" ]]; then echo "Verwendung: portcheck <host> <port>"; return 1; fi
    nc -zv -w 3 "$1" "$2"
}

tailf() {
    if [[ -z "${1:-}" ]]; then echo "Verwendung: tailf <logdatei>"; return 1; fi
    tail -f "$1"
}

if [[ "$(uname -s)" == "Darwin" ]]; then
    alias wireshark="open -a Wireshark"
    flushdns() {
        sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder
        echo -e "\033[0;32m[OK] macOS DNS-Cache geleert.\033[0m"
    }
    macerrors() {
        log show --predicate 'eventType == logEvent and messageType == error' --last "${1:-1}h" --style compact
    }
    iftop-live() {
        local iface="${1:-$(route -n get default 2>/dev/null | awk '/interface:/ {print $2; exit}')}"
        sudo iftop -i "${iface:-en0}"
    }
    trippy-mode() {
        local mode="${1:-}" toml="$HOME/.config/trippy/trippy.toml"
        [[ ! -f "$toml" ]] && echo "Trippy-Konfiguration nicht gefunden: $toml" && return 1
        case "$mode" in
            short|long) sed -i '' 's/tui-geoip-mode = ".*"/tui-geoip-mode = "'"$mode"'"/' "$toml" ;;
            asn)        sed -i '' 's/tui-as-mode = ".*"/tui-as-mode = "asn"/;s/tui-custom-columns = ".*"/tui-custom-columns = "holsravbwdt"/' "$toml" ;;
            noasn)      sed -i '' 's/tui-custom-columns = ".*"/tui-custom-columns = "holsravbwd"/' "$toml" ;;
            *)          echo "Verwendung: trippy-mode <short|long|asn|noasn>" ;;
        esac
    }
fi

help-m1k3() {
    local filter="${1:-}"
    local table="Kategorie|Befehl|Beschreibung
Navigation|.. / ... / ....|1, 2 oder 3 Verzeichnisebenen nach oben wechseln
Navigation|z <ordner> / zi|Intelligenter Verzeichnissprung (zoxide / interaktiv)
Navigation|y / mc|Yazi (mit cd beim Beenden) oder Midnight Commander starten
Dateien|ls / ll / la / lt / lta|Dateien mit Icons, Details, versteckten Dateien oder Baumansicht (eza)
Dateien|cat <datei> / extract <f>|Syntax-Highlighting (bat) oder Archive entpacken
Git|lg / gs / ga / gc / gp|Lazygit & Git-Kurzformen
Daten|json <f> / yaml <f>|JSON (jq) oder YAML (yq) farbig formatieren
System|btop / fastfetch|Systemmonitor & Systeminfo
Suite|m1k3-doctor / upall / reload|Health-Check, System-Update & Profil neu laden
Netzwerk|myip / ports / portcheck|IP-Adressen, offene Ports & TCP-Verbindungstest
Netzwerk|flushdns / tailf / macerrors|DNS-Cache leeren, Live-Log & macOS-Fehlerlog
Netzwerk|mosh / trippy / dig / http|Mosh, Trippy, Doggo & xh"

    echo -e "\n\033[1;36m=== M1K3-MultiSuite Cheatsheet ===\033[0m"
    if [[ -n "$filter" ]]; then
        { echo "$table" | head -n 1; echo "$table" | tail -n +2 | grep -i "$filter"; } | column -t -s "|"
    else
        echo "$table" | column -t -s "|"
    fi
    echo ""
}

unalias trippy 2>/dev/null || true
if command -v trip >/dev/null 2>&1; then
    trippy() {
        if [[ "$(uname -s)" == "Darwin" ]]; then sudo trip "$@"; else trip "$@"; fi
        local rc=$?
        tput rmcup 2>/dev/null || true
        clear
        return $rc
    }
fi


m1k3-test() {
    printf "\n\033[1;36m=== M1K3-MultiSuite ANSI 256-Color & TrueColor Terminal-Test ===\033[0m\n"
    printf "\033[90mStandard & High-Intensity (000-015):\033[0m\n"
    for i in $(seq 0 15); do
        fg=15; [ "$i" -ge 7 ] && [ "$i" -ne 8 ] && [ "$i" -ne 12 ] && fg=0
        printf "\033[48;5;%sm\033[38;5;%sm %03d \033[0m" "$i" "$fg" "$i"
        [ "$i" -eq 7 ] && printf "\n"
    done
    printf "\n\n\033[90m216-Color Cube (016-231):\033[0m\n"
    for i in $(seq 16 231); do
        fg=15; [ $(( (i - 16) % 36 )) -ge 18 ] && fg=0
        printf "\033[48;5;%sm\033[38;5;%sm %03d \033[0m" "$i" "$fg" "$i"
        [ $(( (i - 15) % 12 )) -eq 0 ] && printf "\n"
    done
    printf "\n\033[90mGrayscale Ramp (232-255):\033[0m\n"
    for i in $(seq 232 255); do
        fg=15; [ "$i" -ge 244 ] && fg=0
        printf "\033[48;5;%sm\033[38;5;%sm %03d \033[0m" "$i" "$fg" "$i"
        [ "$i" -eq 243 ] && printf "\n"
    done
    printf "\n\n\033[90mTrueColor (24-Bit) & Nerd-Font Check:\033[0m\n"
    for col in $(seq 0 59); do
        r=$(( 255 - col * 4 ))
        g=$(( col * 4 ))
        b=$(( 128 + (col % 30) * 4 ))
        printf "\033[48;2;%s;%s;%sm \033[0m" "$r" "$g" "$b"
    done
    printf "\n\033[1;32m  macOS   Linux   Windows   Git   Folder   Admin   Ready\033[0m\n\n"
}

m1k3-net() {
    printf "\n\033[1;36m=== M1K3 Netzwerk-Steckbrief (%s) ===\033[0m\n" "$(hostname)"
    if [[ "$(uname -s)" == "Darwin" ]]; then
        printf "\033[1;33mLokale IPs:\033[0m  %s\n" "$(ifconfig | awk '/inet / && $2 != "127.0.0.1" {printf "%s ", $2}')"
        printf "\033[1;33mGateway:\033[0m     %s\n" "$(route -n get default 2>/dev/null | awk '/gateway:/ {print $2}')"
        printf "\033[1;33mDNS-Server:\033[0m  %s\n" "$(scutil --dns 2>/dev/null | awk '/nameserver\[[0-9]+\]/ {print $3}' | sort -u | tr '\n' ' ')"
    else
        printf "\033[1;33mLokale IPs:\033[0m  %s\n" "$(hostname -I 2>/dev/null || ip -4 -o addr show scope global | awk '{print $4}' | tr '\n' ' ')"
        printf "\033[1;33mGateway:\033[0m     %s\n" "$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')"
        printf "\033[1;33mDNS-Server:\033[0m  %s\n" "$(awk '/^nameserver/ {print $2}' /etc/resolv.conf 2>/dev/null | tr '\n' ' ')"
    fi
    printf "\033[1;33mPublic IP:\033[0m   %s\n" "$(curl -fsSL --max-time 3 https://ipinfo.io 2>/dev/null | tr -d '\n' | sed -E 's/.*"ip": *"([^"]+)".*"org": *"([^"]+)".*/\1 (\2)/' || echo 'offline')"
    printf "\033[1;33mOpen Ports:\033[0m  "
    if command -v ss >/dev/null 2>&1; then ss -tlnH 2>/dev/null | awk '{print $4}' | sed 's/.*://' | sort -nu | tr '\n' ' '
    elif command -v lsof >/dev/null 2>&1; then lsof -iTCP -sTCP:LISTEN -nP 2>/dev/null | awk 'NR>1 {print $9}' | sed 's/.*://' | sort -nu | tr '\n' ' '; fi
    printf "\n\n"
}

m1k3-bench() {
    printf "\n\033[1;36m=== M1K3 Quick-Benchmark (%s) ===\033[0m\n" "$(hostname)"
    local t0 t1 tmpf dl_bps
    t0=$(python3 -c 'import time; print(int(time.time()*1000))')
    "${SHELL:-/bin/sh}" -i -c 'exit' >/dev/null 2>&1 || true
    t1=$(python3 -c 'import time; print(int(time.time()*1000))')
    printf "\033[1;33mShell-Start:\033[0m  %s ms\n" "$((t1 - t0))"
    tmpf="$(mktemp /tmp/m1k3_bench.XXXXXX)"
    t0=$(python3 -c 'import time; print(time.time())')
    dd if=/dev/zero of="$tmpf" bs=1048576 count=64 >/dev/null 2>&1
    t1=$(python3 -c 'import time; print(time.time())'); rm -f "$tmpf"
    python3 -c "dt=max(float('$t1')-float('$t0'),0.001); print(f'\033[1;33mDisk-Write:\033[0m   {64/dt:.1f} MB/s (64 MB)')"
    t0=$(python3 -c 'import time; print(int(time.time()*1000))')
    python3 -c 'import socket; socket.gethostbyname("github.com")' 2>/dev/null || true
    t1=$(python3 -c 'import time; print(int(time.time()*1000))')
    printf "\033[1;33mDNS-Lookup:\033[0m   %s ms (github.com)\n" "$((t1 - t0))"
    dl_bps=$(curl -fsSL --max-time 6 -o /dev/null -w '%{speed_download}' 'https://cloudflare.com' 2>/dev/null || echo 0)
    python3 -c "mb=(float('$dl_bps')*8)/1e6; print(f'\033[1;33mInternet-DL:\033[0m  {mb:.1f} Mbit/s\n')"
}

m1k3-matrix() {
    command -v cmatrix >/dev/null 2>&1 && { cmatrix -b -C green; return; }
    python3 -c '
import random, shutil, sys, time
c = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ@#$%&*"
cols, rows = shutil.get_terminal_size((80, 24))
d = [random.randint(0, rows) for _ in range(cols)]
sys.stdout.write("\033[?25l\033[2J")
try:
    while True:
        o = []
        for x in range(cols):
            y = d[x]
            if 1 <= y <= rows: o.append(f"\033[{y};{x+1}H\033[1;97m{random.choice(c)}")
            if 1 <= y-1 <= rows: o.append(f"\033[{y-1};{x+1}H\033[0;32m{random.choice(c)}")
            t = y - random.randint(6, 14)
            if 1 <= t <= rows: o.append(f"\033[{t};{x+1}H ")
            d[x] = 1 if y > rows + random.randint(2, 10) else y + 1
        sys.stdout.write("".join(o)); sys.stdout.flush(); time.sleep(0.05)
except KeyboardInterrupt: pass
finally: sys.stdout.write("\033[0m\033[?25h\033[2J\033[H"); sys.stdout.flush()
'
}
