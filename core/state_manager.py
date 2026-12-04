#!/usr/bin/env python3
import datetime, json, os, subprocess, sys

root = os.environ.get("M1K3_MS_ROOT", os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import subprocess as _sp
host = os.environ.get("M1K3_MS_HOST") or _sp.check_output(["hostname", "-s"], text=True).strip()
state_file = os.path.join(root, "logs", f"{host}_state.json")

def load_state():
    if os.path.exists(state_file):
        try:
            with open(state_file, encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            pass
    return {"host": host, "updated_at": "", "installed_items": []}

def save_state(data):
    os.makedirs(os.path.dirname(state_file), exist_ok=True)
    data["updated_at"] = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    with open(state_file, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)

cmd = sys.argv[1] if len(sys.argv) > 1 else ""

if cmd == "record":
    args = sys.argv[2:] + ["", "", "", "", ""]
    item_id, stage, run_id, target_path, rollback_cmd = args[:5]
    if not rollback_cmd.strip():
        sys.exit(0)
    st = load_state()
    st["installed_items"] = [x for x in st["installed_items"] if x.get("id") != item_id]
    st["installed_items"].append({
        "id": item_id,
        "stage": stage,
        "run_id": run_id,
        "installed_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
        "target_path": target_path,
        "rollback_cmd": rollback_cmd
    })
    save_state(st)

elif cmd == "plan":
    scope = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else "all"
    st = load_state()
    items = st.get("installed_items", [])
    if scope == "all":
        to_remove = list(items)
    elif scope == "last":
        last_run = items[-1].get("run_id") if items else ""
        to_remove = [x for x in items if x.get("run_id") == last_run]
    elif scope.lower() in ("must2have", "nice4have", "addonapps", "legacynas"):
        to_remove = [x for x in items if x.get("stage", "").lower() == scope.lower()]
    else:
        to_remove = [x for x in items if x.get("id", "").lower() == scope.lower()]

    print(f"=== M1K3-MultiSuite Rollback-Plan ({host} | Scope: {scope}) ===")
    protected_remote = {"openssh-server", "openssh", "mosh"}
    if scope.lower() in ("all", "last", "must2have", "nice4have", "addonapps", "legacynas"):
        to_remove = [x for x in to_remove if x.get("id", "").lower() not in protected_remote]

    if not to_remove:
        print("Keine installierten Komponenten fuer diesen Scope im State gefunden.")
        sys.exit(0)
    for idx, entry in enumerate(reversed(to_remove), 1):
        print(f"  {idx:02d}. [{entry.get('stage')}] {entry.get('id')} -> {entry.get('rollback_cmd')}")
    print(f"Gesamt: {len(to_remove)} Eintrag/Eintraege (State-Datei: {state_file})")

elif cmd == "rollback":
    scope = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else "all"
    st = load_state()
    items = st.get("installed_items", [])
    if not items:
        print(f"[INFO] Keine installierten Komponenten in {state_file} gefunden.")
        sys.exit(0)

    if scope == "all":
        to_remove = list(items)
    elif scope == "last":
        last_run = items[-1].get("run_id")
        to_remove = [x for x in items if x.get("run_id") == last_run]
    elif scope.lower() in ("must2have", "nice4have", "addonapps", "legacynas"):
        to_remove = [x for x in items if x.get("stage", "").lower() == scope.lower()]
    else:
        to_remove = [x for x in items if x.get("id", "").lower() == scope.lower()]

    protected_remote = {"openssh-server", "openssh", "mosh"}
    if scope.lower() in ("all", "last", "must2have", "nice4have", "addonapps", "legacynas"):
        to_remove = [x for x in to_remove if x.get("id", "").lower() not in protected_remote]

    if not to_remove:
        print(f"[INFO] Keine passenden Eintraege fuer Scope '{scope}' gefunden.")
        sys.exit(0)

    removed_ids = set()
    for entry in reversed(to_remove):
        rb = entry.get("rollback_cmd", "")
        print(f"[ROLLBACK] ({entry.get('stage')}/{entry.get('id')}) -> {rb}")
        res = subprocess.run(rb, shell=True)
        if res.returncode == 0:
            removed_ids.add(entry.get("id"))
        else:
            print(f"[WARN] Rueckbau fehlgeschlagen (Exit {res.returncode}): {entry.get('id')}")

    st["installed_items"] = [x for x in items if x.get("id") not in removed_ids]
    save_state(st)
    print(f"[SUCCESS] Rollback abgeschlossen. Verbleibende Eintraege in State: {len(st['installed_items'])}")
