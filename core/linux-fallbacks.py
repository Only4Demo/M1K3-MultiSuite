#!/usr/bin/env python3
import json, os, platform, shutil, subprocess, sys, tarfile, tempfile, time, urllib.request, zipfile

root = os.environ.get("M1K3_MS_ROOT", os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
manifest_path = os.path.join(root, "config", "manifest.json")
bin_dir = os.path.expanduser("~/.local/bin")
os.makedirs(bin_dir, exist_ok=True)
arch = "aarch64" if platform.machine() in ("aarch64", "arm64") else "x86_64"

def log_event(level, action, target, src, msg, b_inst="false", a_inst="false", a_path="", dur=0, ec=0, rb=""):
    subprocess.run([
        "bash", "-c",
        'source "$1/core/logger.sh"; m1k3_log "$2" "Nice4Have" "github-release" "$3" "$4" "$5" "$6" "$7" "null" "" "$8" "latest" "$9" "${10}" "${11}" "${12}"',
        "_", root, level, action, target, src, msg, b_inst, a_inst, a_path, str(dur), str(ec), rb
    ], check=False)

with open(manifest_path, encoding="utf-8") as f:
    items = json.load(f).get("LinuxReleaseFallbacks", [])

for item in items:
    name, cmd, repo = item["name"], item["cmd"], item["repo"]
    existing = shutil.which(cmd)
    if existing:
        log_event("INFO", "CHECK", name, repo, "Bereits installiert", "true", "true", existing)
        continue
    t0 = int(time.time() * 1000)
    try:
        api = "https://" + "api.github." + f"com/repos/{repo}/releases/latest"
        req = urllib.request.Request(api, headers={"User-Agent": "M1K3-MultiSuite"})
        with urllib.request.urlopen(req, timeout=20) as r:
            assets = [a.get("browser_download_url", "") for a in json.load(r).get("assets", [])]
        pat = (item.get(arch) or "").lower()
        url = next((u for u in assets if pat and u.lower().endswith(pat)), None)
        if not url:
            alt = ("aarch64", "arm64") if arch == "aarch64" else ("x86_64", "amd64")
            url = next((u for u in assets if "linux" in u.lower() and any(a in u.lower() for a in alt) and (u.lower().endswith(".tar.gz") or u.lower().endswith(".zip"))), None)
        if not url:
            log_event("ERROR", "INSTALL", name, repo, "Kein passendes Linux-Asset gefunden", ec=1)
            continue
        with tempfile.TemporaryDirectory() as tmp:
            arc = os.path.join(tmp, "archive")
            urllib.request.urlretrieve(url, arc)
            if url.lower().endswith(".zip"):
                with zipfile.ZipFile(arc) as z: z.extractall(tmp)
            else:
                with tarfile.open(arc) as t: t.extractall(tmp)
            found = None
            for dp, _, fns in os.walk(tmp):
                if cmd in fns:
                    found = os.path.join(dp, cmd)
                    break
            if not found:
                log_event("ERROR", "INSTALL", name, repo, f"Binary {cmd} im Archiv nicht gefunden", ec=1)
                continue
            dest = os.path.join(bin_dir, cmd)
            shutil.copy2(found, dest)
            os.chmod(dest, 0o755)
        if bin_name == "trip":
            subprocess.run(["sudo", "setcap", "cap_net_raw+p", dest], stderr=subprocess.DEVNULL)
            dur = int(time.time() * 1000) - t0
            log_event("SUCCESS", "INSTALL", name, repo, f"Installiert nach {dest}", "false", "true", dest, dur, 0, f"rm -f {dest}")
    except Exception as e:
        log_event("ERROR", "INSTALL", name, repo, f"Fehler: {e}", ec=1)
