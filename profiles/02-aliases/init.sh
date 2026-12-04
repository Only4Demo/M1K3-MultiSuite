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

m1k3-doctor / m1k3-test / m1k3-net / m1k3-bench / m1k3-matrix / m1k3-ports / m1k3-ssh / m1k3-weather / m1k3-qr() {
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
        list=$(ss -tlnpH 2>/dev/null | awk '{match($0,/pid=([0-9]+)/,p); match($0,/"([^"]+)"/,n); sub(/.*:/,"",$4); printf "Port %-6s | PID %-7s | %s\n", $4, (p[1]?p[1]:"-"), (n[1]?n[1]:"system")}' | sort -u)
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
        printf "\033[1;33mKeine SSH-Hosts in ~/.ssh/config oder known_hosts gefunden.\033[0m\n"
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
