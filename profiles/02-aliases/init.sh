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

m1k3-matrix() {
    command -v cmatrix >/dev/null 2>&1 && { cmatrix -b -C green; return; }
    python3 -c '
import random, select, shutil, sys, termios, time, tty
c = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ@#$%&*"
cols, rows = shutil.get_terminal_size((80, 24))
d = [random.randint(0, rows) for _ in range(cols)]
fd = sys.stdin.fileno()
old_t = termios.tcgetattr(fd) if sys.stdin.isatty() else None
sys.stdout.write("\033[?25l\033[2J")
try:
    if old_t: tty.setcbreak(fd)
    while True:
        if old_t and select.select([sys.stdin], [], [], 0)[0]:
            ch = sys.stdin.read(1)
            if ch in ("q", "Q", "\x1b", "\x03"): break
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
finally:
    if old_t: termios.tcsetattr(fd, termios.TCSADRAIN, old_t)
    sys.stdout.write("\033[0m\033[?25h\033[2J\033[H"); sys.stdout.flush()
'
}

m1k3-ports() {
    printf "\n\033[1;36m=== M1K3 Listening Ports (%s) ===\033[0m\n" "$(hostname)"
    local list sel pid
    if [[ "$(uname -s)" == "Darwin" ]]; then
        list=$(lsof -iTCP -sTCP:LISTEN -nP 2>/dev/null | awk 'NR>1 {p=$9; sub(/.*:/,"",p); printf "Port %-6s | PID %-7s | %s\n", p, $2, $1}' | sort -u)
    else
        list=$(ss -tlnpH 2>/dev/null | python3 -c 'import re,sys; [print(f"Port {l.split()[3].rsplit(":",1)[-1]:<6} | PID {(re.search(r"pid=(\d+)",l) or [0,"-"])[1]:<7} | {(re.search(r"\"([^\"]+)\"",l) or [0,"system"])[1]}") for l in sys.stdin if len(l.split())>=4]' | sort -u)
    fi
    if command -v fzf >/dev/null 2>&1 && [[ -n "$list" ]]; then
        sel=$(printf "%s\n" "$list" | fzf --height=40% --reverse --header="Enter = Prozess per kill -9 beenden | Esc = Nur anzeigen")
        pid=$(printf "%s" "$sel" | awk -F'|' '{print $2}' | tr -dc '0-9')
        [[ -n "$pid" ]] && kill -9 "$pid" && printf "\033[1;32mProzess PID %s beendet.\033[0m\n" "$pid"
    else
        printf "%s\n\n" "$list"
    fi
}

m1k3-ssh() {
    local hosts sel
    hosts=$(python3 - << 'PYS'
import os, re
hosts = set()
cfg = os.path.expanduser("~/.ssh/config")
kh  = os.path.expanduser("~/.ssh/known_hosts")
if os.path.isfile(cfg):
    with open(cfg, "r", errors="ignore") as f:
        for line in f:
            m = re.match(r"^\s*Host\s+(.+)$", line, re.I)
            if m:
                for h in m.group(1).split():
                    if "*" not in h and "?" not in h:
                        hosts.add(h)
if os.path.isfile(kh):
    with open(kh, "r", errors="ignore") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or line.startswith("|"):
                continue
            first = line.split()[0]
            for entry in first.split(","):
                m = re.match(r"^\[([^\]]+)\]:(\d+)$", entry)
                if m:
                    hosts.add(f"-p {m.group(2)} {m.group(1)}")
                else:
                    hosts.add(entry)
for h in sorted(hosts):
    print(h)
PYS
)
    if [[ -z "$hosts" ]]; then
        printf "\033[1;33mKeine Klartext-SSH-Hosts gefunden (Linux hasht known_hosts mit HashKnownHosts yes). Tipp: Hosts in ~/.ssh/config eintragen.\033[0m\n"
        return 1
    fi
    if command -v fzf >/dev/null 2>&1; then
        sel=$(printf "%s\n" "$hosts" | fzf --height=40% --reverse --prompt="SSH Host > ")
        [[ -n "$sel" ]] && eval "ssh $sel"
    else
        printf "%s\n" "$hosts"
    fi
}

m1k3-weather() {
    local city="${*:-Muenchen}"
    local q out geo lat lon name temp wind
    q=$(printf "%s" "$city" | tr ' ' '+')
    local u1="https://"
    u1="${u1}wttr.in/${q}?format=3&lang=de"
    out=$(command curl -fsSL -A "curl/8.0" --max-time 6 "$u1" 2>/dev/null)
    if [[ -n "$out" && "$out" != *"Unknown"* && "$out" != *"<html"* ]]; then
        printf "%s\n" "$out"
        return 0
    fi
    local u2="https://"
    u2="${u2}://open-meteo.com{q}&count=1&language=de"
    geo=$(command curl -fsSL --max-time 6 "$u2" 2>/dev/null)
    lat=$(printf "%s" "$geo" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["results"][0]["latitude"])' 2>/dev/null)
    lon=$(printf "%s" "$geo" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["results"][0]["longitude"])' 2>/dev/null)
    name=$(printf "%s" "$geo" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["results"][0]["name"])' 2>/dev/null)
    if [[ -n "$lat" && -n "$lon" ]]; then
        local u3="https://"
        u3="${u3}://open-meteo.com{lat}&longitude=${lon}&current_weather=true"
        out=$(command curl -fsSL --max-time 6 "$u3" 2>/dev/null)
        temp=$(printf "%s" "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin)["current_weather"]["temperature"])' 2>/dev/null)
        wind=$(printf "%s" "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin)["current_weather"]["windspeed"])' 2>/dev/null)
        [[ -n "$temp" ]] && printf "%s: %s°C, Wind %s km/h\n" "$name" "$temp" "$wind" && return 0
    fi
    printf "Wetterdaten nicht erreichbar.\n"
}

m1k3-qr() {
    if [[ -z "$1" ]]; then printf "Verwendung: m1k3-qr <Text oder URL>\n"; return 1; fi
    if command -v qrencode >/dev/null 2>&1; then
        qrencode -t UTF8 "$*"
        return 0
    fi
    local q u
    q=$(printf "%s" "$*" | tr ' ' '+')
    u="https://"
    u="${u}qrenco.de/${q}"
    command curl -fsSLg -A "curl/8.0" --max-time 6 "$u"
}

[ "$TERM_PROGRAM" = "Apple_Terminal" ] && command -v btop >/dev/null 2>&1 && alias btop="btop --low-color"


reload() {
    unset M1K3_AUTOSTART_DONE
    if [ -n "$ZSH_VERSION" ] && [ -f "$HOME/.zshrc" ]; then
        source "$HOME/.zshrc"
        printf "\033[1;32m[OK] Zsh-Profil neu geladen.\033[0m\n"
    elif [ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ]; then
        source "$HOME/.bashrc"
        printf "\033[1;32m[OK] Bash-Profil neu geladen.\033[0m\n"
    fi
}


m1k3-doctor() {
    printf "\n\033[1;36m=== M1K3-MultiSuite System-Check (%s) ===\033[0m\n" "$(hostname)"
    for tool in git oh-my-posh btop fastfetch eza fzf zoxide bat rg fd yazi mc lazygit trippy mosh kitty; do
        bin="$tool"
        [ "$tool" = "trippy" ] && ! command -v trippy >/dev/null 2>&1 && command -v trip >/dev/null 2>&1 && bin="trip"
        if command -v "$bin" >/dev/null 2>&1; then
            printf "  \033[1;32m[OK]\033[0m    %-15s -> %s\n" "$tool" "$(command -v "$bin")"
        else
            printf "  \033[1;33m[FEHLT]\033[0m %-15s\n" "$tool"
        fi
    done
    printf "\n"
}

help-m1k3() {
    printf "\n\033[1;36m=== M1K3-MultiSuite Befehls-Cheatsheet ===\033[0m\n"
    printf "  \033[1;33mSuite:\033[0m     m1k3-update | m1k3-doctor | m1k3-logs | reload | upall\n"
    printf "  \033[1;33mTools:\033[0m     m1k3-test | m1k3-net | m1k3-bench | m1k3-matrix | m1k3-ports | m1k3-ssh | m1k3-weather | m1k3-qr\n"
    printf "  \033[1;33mAlltag:\033[0m    ll / la / lt / lta | cat (bat) | grep (rg) | lg (lazygit) | yz (yazi) | ff (fastfetch)\n\n"
}

upall() {
    echo "Aktualisiere Systempakete..."
    if command -v brew >/dev/null 2>&1; then brew update && brew upgrade; fi
    if command -v port >/dev/null 2>&1; then sudo port selfupdate && sudo port upgrade outdated; fi
    if command -v apt-get >/dev/null 2>&1; then sudo apt-get update && sudo apt-get upgrade -y; fi
    if command -v dnf >/dev/null 2>&1; then sudo dnf upgrade --refresh -y; fi
    if command -v urpmi >/dev/null 2>&1; then sudo urpmi.update -a && sudo urpmi --auto-update; fi
    if command -v pacman >/dev/null 2>&1; then sudo pacman -Syu --noconfirm; fi
}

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
        r=$(( 255 - col * 4 )); g=$(( col * 4 )); b=$(( 128 + (col % 30) * 4 ))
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
    printf "\033[1;33mOpen Ports:\033[0m  "
    if command -v ss >/dev/null 2>&1; then ss -tlnH 2>/dev/null | awk '{print $4}' | sed 's/.*://' | sort -nu | tr '\n' ' '
    elif command -v lsof >/dev/null 2>&1; then lsof -iTCP -sTCP:LISTEN -nP 2>/dev/null | awk 'NR>1 {print $9}' | sed 's/.*://' | sort -nu | tr '\n' ' '; fi
    printf "\n\n"
}

m1k3-bench() {
    printf "\n\033[1;36m=== M1K3 Quick-Benchmark (%s) ===\033[0m\n" "$(hostname)"
    local t0 t1 tmpf
    t0=$(python3 -c 'import time; print(int(time.time()*1000))')
    "${SHELL:-/bin/sh}" -i -c 'exit' >/dev/null 2>&1 || true
    t1=$(python3 -c 'import time; print(int(time.time()*1000))')
    printf "\033[1;33mShell-Start:\033[0m  %s ms\n" "$((t1 - t0))"
    tmpf="$(mktemp /tmp/m1k3_bench.XXXXXX)"
    t0=$(python3 -c 'import time; print(time.time())')
    dd if=/dev/zero of="$tmpf" bs=1048576 count=64 >/dev/null 2>&1
    t1=$(python3 -c 'import time; print(time.time())'); rm -f "$tmpf"
    python3 -c 'import sys; dt=max(float(sys.argv[2])-float(sys.argv[1]),0.001); print(f"\033[1;33mDisk-Write:\033[0m   {64/dt:.1f} MB/s (64 MB)\n")' "$t0" "$t1"
}

m1k3-selftest() {
    printf "\n\033[1;36m=== M1K3-MultiSuite Alias & Funktions-Selftest (%s) ===\033[0m\n" "$(hostname)"
    local ok=0 fail=0

    for fn in help-m1k3 m1k3-update m1k3-doctor m1k3-logs m1k3-test m1k3-net m1k3-bench m1k3-matrix m1k3-ports m1k3-ssh m1k3-weather m1k3-qr upall reload; do
        if type "$fn" >/dev/null 2>&1; then
            printf "  \033[1;32m[GELADEN]\033[0m %-15s\n" "$fn"
            ((ok++))
        else
            printf "  \033[1;31m[FEHLT]\033[0m   %-15s\n" "$fn"
            ((fail++))
        fi
    done

    printf "\n\033[1;33mLaufzeit-Checks:\033[0m\n"
    if m1k3-net | grep -q "Lokale IPs:"; then
        printf "  \033[1;32m[OK]\033[0m      m1k3-net\n"; ((ok++))
    else
        printf "  \033[1;31m[FEHLER]\033[0m  m1k3-net\n"; ((fail++))
    fi

    local b_line
    b_line=$(m1k3-bench | grep "Disk-Write:" | sed 's/\x1b\[[0-9;]*m//g' | xargs)
    if [[ -n "$b_line" ]]; then
        printf "  \033[1;32m[OK]\033[0m      m1k3-bench (%s)\n" "$b_line"; ((ok++))
    else
        printf "  \033[1;31m[FEHLER]\033[0m  m1k3-bench\n"; ((fail++))
    fi

    local p_out
    p_out=$(M1K3_NO_FZF=1 ss -tlnH 2>/dev/null || lsof -iTCP -sTCP:LISTEN -nP 2>/dev/null)
    if [[ -n "$p_out" ]]; then
        printf "  \033[1;32m[OK]\033[0m      m1k3-ports (Datenquelle bereit)\n"; ((ok++))
    else
        printf "  \033[1;33m[WARN]\033[0m    m1k3-ports (keine Listening-Ports)\n"
    fi

    if m1k3-weather | grep -qv "nicht erreichbar"; then
        printf "  \033[1;32m[OK]\033[0m      m1k3-weather\n"; ((ok++))
    else
        printf "  \033[1;31m[FEHLER]\033[0m  m1k3-weather\n"; ((fail++))
    fi

    if m1k3-qr "mkit.de" >/dev/null 2>&1; then
        printf "  \033[1;32m[OK]\033[0m      m1k3-qr\n"; ((ok++))
    else
        printf "  \033[1;31m[FEHLER]\033[0m  m1k3-qr\n"; ((fail++))
    fi

    printf "\n\033[1;36mErgebnis: %s OK | %s Fehler\033[0m\n\n" "$ok" "$fail"
    [[ "$fail" -eq 0 ]]
}
