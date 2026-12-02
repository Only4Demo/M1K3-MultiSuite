#!/usr/bin/env python3
import datetime, gzip, os, shutil, sys, urllib.request

home = os.path.expanduser("~")
if os.name == "nt":
    cfg_dir = os.path.join(os.environ.get("APPDATA", os.path.join(home, "AppData", "Roaming")), "trippy")
else:
    cfg_dir = os.path.join(home, ".config", "trippy")

os.makedirs(cfg_dir, exist_ok=True)
mmdb_path = os.path.join(cfg_dir, "dbip-city-lite.mmdb")
toml_path = os.path.join(cfg_dir, "trippy.toml")

if not os.path.exists(mmdb_path):
    now = datetime.datetime.now(datetime.timezone.utc)
    months = [now.strftime("%Y-%m"), (now.replace(day=1) - datetime.timedelta(days=1)).strftime("%Y-%m")]
    downloaded = False
    for ym in months:
        url = "https://" + "download.db-ip." + f"com/free/dbip-city-lite-{ym}.mmdb.gz"
        gz_path = mmdb_path + ".gz"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "M1K3-MultiSuite/1.0"})
            with urllib.request.urlopen(req, timeout=30) as r, open(gz_path, "wb") as out:
                shutil.copyfileobj(r, out)
            with gzip.open(gz_path, "rb") as f_in, open(mmdb_path, "wb") as f_out:
                shutil.copyfileobj(f_in, f_out)
            os.remove(gz_path)
            downloaded = True
            break
        except Exception:
            if os.path.exists(gz_path):
                os.remove(gz_path)
    if not downloaded:
        sys.exit(1)

if not os.path.exists(toml_path):
    mmdb_toml_val = mmdb_path.replace("\\", "/")
    toml_content = f'''[tui]
tui-geoip-mode = "short"
tui-as-mode = "asn"
tui-custom-columns = "holsravbwdt"
geoip-mmdb-file = "{mmdb_toml_val}"

[dns]
dns-resolve-method = "resolv"
dns-lookup-as-info = true
'''
    with open(toml_path, "w", encoding="utf-8") as f:
        f.write(toml_content)

print(mmdb_path)
