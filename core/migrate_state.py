#!/usr/bin/env python3
import datetime, glob, json, os, platform, re, shutil

root = os.environ.get("M1K3_MS_ROOT", os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
host = os.environ.get("M1K3_MS_HOST", platform.node().split(".")[0])
log_dir = os.path.join(root, "logs")
state_file = os.path.join(log_dir, f"{host}_state.json")
ansi_re = re.compile(r'\x1b\[[0-9;]*m')

IGNORE_TOKENS = {
    "homebrew", "webmin", "trippy", "wireshark", "caskaydiacove", "alle",
    "zentrale", "theme", "oh", "mosh/ssh", "macos", "x86_64-apple-darwin",
    "arm64-apple-darwin", "ressourcenmonitor", "prozessmonitor", "systeminfos",
    "prompt", "textsuche", "dateifinder", "terminal-dateimanager",
    "universal-entpacker", "netzwerkanalyse", "dropdown-vorschlaege",
    "speedtest", "git", "7-zip"
}

def detect_default_rollback(pkg):
    sys_name = platform.system().lower()
    if sys_name == "darwin":
        if shutil.which("port"): return f"sudo port uninstall {pkg}"
        if shutil.which("brew"): return f"brew uninstall {pkg}"
    elif sys_name == "linux":
        if shutil.which("apt-get"): return f"sudo apt-get remove -y {pkg}"
        if shutil.which("dnf"): return f"sudo dnf remove -y {pkg}"
        if shutil.which("urpme"): return f"sudo urpme --auto {pkg}"
        if shutil.which("pacman"): return f"sudo pacman -R --noconfirm {pkg}"
    elif sys_name == "windows":
        return f"winget uninstall --id {pkg} --exact --silent"
    return ""

def load_state():
    if os.path.exists(state_file):
        try:
            with open(state_file, encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            pass
    return {"host": host, "updated_at": "", "installed_items": []}

def save_state(data):
    os.makedirs(log_dir, exist_ok=True)
    data["updated_at"] = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    with open(state_file, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)

home = os.path.expanduser("~")
search_dirs = [
    log_dir,
    os.path.join(home, "Desktop", "_Logs"),
    os.path.join(home, "Schreibtisch", "_Logs"),
]
legacy_env = os.environ.get("M1K3_LEGACY_LOG_DIR", "")
if legacy_env and os.path.isdir(legacy_env):
    search_dirs.append(legacy_env)

# Eigener Hostname ohne optionales -LAN / -2 Suffix fuer striktes Matching
base_host = re.sub(r'(-?lan|-\d+)$', '', host.lower())

st = load_state()
# Bereinige evtl. zuvor falsch migrierte LegacyNAS-Eintraege vor dem Neuaufbau
active = {x["id"]: x for x in st.get("installed_items", []) if x.get("stage") != "LegacyNAS"}

txt_files = []
for d in search_dirs:
    if not os.path.isdir(d):
        continue
    for p in glob.glob(os.path.join(d, "*.txt")):
        base = os.path.basename(p).lower()
        if host.lower() in base or (len(base_host) >= 6 and base_host in base):
            txt_files.append(p)

txt_files.sort(key=lambda p: os.path.basename(p))

for txt_path in txt_files:
    base = os.path.basename(txt_path).lower()
    is_remove = "remove" in base or "rollback" in base
    try:
        with open(txt_path, encoding="utf-8", errors="ignore") as f:
            for raw_line in f:
                line = ansi_re.sub("", raw_line).strip()
                if not line:
                    continue

                if is_remove:
                    m_win = re.search(r'Deinstalliere\s+([A-Za-z0-9._-]+)', line)
                    if m_win:
                        pkg = m_win.group(1).rstrip(".")
                        active.pop(pkg, None)
                        short = pkg.split(".")[-1].lower()
                        for k in list(active.keys()):
                            if k.lower() == short:
                                active.pop(k, None)
                    m_gen = re.search(r'(?:ROLLBACK|REMOVED|UNINSTALL)\s*[:|\-]\s*([a-zA-Z0-9._-]+)', line, re.I)
                    if m_gen:
                        active.pop(m_gen.group(1), None)
                else:
                    # 1) APT-Paket 'btop' / Brew-Formel 'btop'
                    m_pkg = re.search(r"(?:APT-Paket|Brew-Formel)\s+'([^']+)'", line)
                    # 2) Installiere Beschreibung (paketname)... -> Gruppe in Klammern!
                    m_par = re.search(r"Installiere\s+[^()]+\(([a-z0-9._-]+)\)", line)
                    # 3) [INFO] paketname ist bereits installiert / [OK] paketname installiert
                    m_bin = re.search(r"\[(?:INFO|OK)\]\s+([a-z0-9._-]+)\s+(?:ist bereits installiert|erfolgreich installiert|installiert)", line)

                    pkg = None
                    if m_pkg:
                        pkg = m_pkg.group(1)
                    elif m_par:
                        pkg = m_par.group(1)
                    elif m_bin:
                        pkg = m_bin.group(1)

                    if pkg and pkg.lower() not in IGNORE_TOKENS and pkg not in active:
                        rb_cmd = detect_default_rollback(pkg)
                        if rb_cmd:
                            active[pkg] = {
                                "id": pkg,
                                "stage": "LegacyNAS",
                                "run_id": os.path.basename(txt_path),
                                "installed_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
                                "target_path": "",
                                "rollback_cmd": rb_cmd
                            }
    except Exception:
        pass

for jl_path in sorted([p for p in glob.glob(os.path.join(log_dir, "*_rollout.jsonl")) if host.lower() in os.path.basename(p).lower()]):
    try:
        with open(jl_path, encoding="utf-8") as f:
            for line in f:
                ev = json.loads(line)
                if ev.get("level") == "SUCCESS" and ev.get("rollback_cmd"):
                    tid = ev.get("target")
                    active[tid] = {
                        "id": tid,
                        "stage": ev.get("stage", "Must2Have"),
                        "run_id": ev.get("run_id", "migrated-jsonl"),
                        "installed_at": ev.get("timestamp", ev.get("ts", "")),
                        "target_path": (ev.get("state_after") or {}).get("config_path", ""),
                        "rollback_cmd": ev.get("rollback_cmd")
                    }
    except Exception:
        pass

for rb_jl in sorted([p for p in glob.glob(os.path.join(log_dir, "*_rollback.jsonl")) if host.lower() in os.path.basename(p).lower()]):
    try:
        with open(rb_jl, encoding="utf-8") as f:
            for line in f:
                ev = json.loads(line)
                if ev.get("level") == "SUCCESS":
                    active.pop(ev.get("target"), None)
    except Exception:
        pass

st["installed_items"] = list(active.values())
save_state(st)
print(f"[MIGRATE] {host}: {len(st['installed_items'])} aktive Eintraege in {state_file} konsolidiert.")
