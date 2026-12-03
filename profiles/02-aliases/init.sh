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
