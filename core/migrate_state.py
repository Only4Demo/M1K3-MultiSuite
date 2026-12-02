#!/usr/bin/env python3
import datetime, glob, json, os, platform, re, shutil, sys

root = os.environ.get("M1K3_MS_ROOT", os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
host = os.environ.get("M1K3_MS_HOST", platform.node().split(".")[0])
log_dir = os.path.join(root, "logs")
state_file = os.path.join(log_dir, f"{host}_state.json")
marker_file = os.path.join(log_dir, f".{host}_migrated")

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

# Suche in logs/, optionalem M1K3_LEGACY_LOG_DIR und ~/logs
search_dirs = [log_dir]
legacy_env = os.environ.get("M1K3_LEGACY_LOG_DIR", "")
if legacy_env and os.path.isdir(legacy_env):
    search_dirs.append(legacy_env)

st = load_state()
active = {x["id"]: x for x in st.get("installed_items", [])}
migrated_sources = 0

# 1. Alte TXT-Logs (NAS / Legacy) auswerten
for d in search_dirs:
    for txt_path in sorted(glob.glob(os.path.join(d, "*.txt"))):
        base = os.path.basename(txt_path)
        if host.lower() not in base.lower() and d == legacy_env:
            continue
        is_rb_file = "rollback" in base.lower()
        try:
            with open(txt_path, encoding="utf-8", errors="ignore") as f:
                for line in f:
                    m_inst = re.search(r'(?:INSTALL|INSTALLED|OK)\s*[:|\-]\s*([a-zA-Z0-9._-]+)', line, re.I)
                    m_rem  = re.search(r'(?:ROLLBACK|REMOVED|UNINSTALL)\s*[:|\-]\s*([a-zA-Z0-9._-]+)', line, re.I)
                    if is_rb_file and m_inst:
                        active.pop(m_inst.group(1), None)
                    elif m_rem:
                        active.pop(m_rem.group(1), None)
                    elif m_inst and not is_rb_file:
                        pkg = m_inst.group(1)
                        if pkg not in active:
                            rb_cmd = detect_default_rollback(pkg)
                            if rb_cmd:
                                active[pkg] = {
                                    "id": pkg, "stage": "LegacyNAS", "run_id": "migrated-txt",
                                    "installed_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
                                    "target_path": "", "rollback_cmd": rb_cmd
                                }
            migrated_sources += 1
        except Exception:
            pass

# 2. Bisherige JSONL-Logs (*_rollout.jsonl & *_rollback.jsonl) zusammenfuehren
for jl_path in sorted(glob.glob(os.path.join(log_dir, f"{host}*_rollout.jsonl"))):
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
                        "installed_at": ev.get("ts", ""),
                        "target_path": (ev.get("state_after") or {}).get("config_path", ""),
                        "rollback_cmd": ev.get("rollback_cmd")
                    }
        migrated_sources += 1
    except Exception:
        pass

for rb_jl in sorted(glob.glob(os.path.join(log_dir, f"{host}*_rollback.jsonl"))):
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
with open(marker_file, "w", encoding="utf-8") as f:
    f.write(datetime.datetime.now().isoformat())

print(f"[MIGRATE] {host}: {len(st['installed_items'])} aktive Eintraege in {state_file} konsolidiert.")
