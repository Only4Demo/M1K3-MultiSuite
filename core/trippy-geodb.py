#!/usr/bin/env python3
import os, shutil, sys, urllib.request

home = os.path.expanduser("~")
if os.name == "nt":
    cfg_dir = os.path.join(os.environ.get("APPDATA", os.path.join(home, "AppData", "Roaming")), "trippy")
else:
    cfg_dir = os.path.join(home, ".config", "trippy")

os.makedirs(cfg_dir, exist_ok=True)
mmdb_path = os.path.join(cfg_dir, "GeoLite2-City.mmdb")
toml_path = os.path.join(cfg_dir, "trippy.toml")

if not os.path.exists(mmdb_path):
    url = "https://" + "github.com/" + "P3TERX/GeoLite.mmdb/raw/download/GeoLite2-City.mmdb"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "M1K3-MultiSuite/1.0"})
        with urllib.request.urlopen(req, timeout=45) as r, open(mmdb_path, "wb") as out:
            shutil.copyfileobj(r, out)
    except Exception:
        if os.path.exists(mmdb_path):
            os.remove(mmdb_path)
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
