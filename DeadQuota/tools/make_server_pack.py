#!/usr/bin/env python3
"""Pack the dedicated-server test kit (mod + dq04 server profile + README + log collector).
   python tools/make_server_pack.py  ->  ../outputs/DeadQuota-dq04-server-pack.zip   (run build.py first: it uses ../outputs/DeadQuota-B42.zip)"""
import zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT.parent / "outputs"
mod = OUT / "DeadQuota-B42.zip"
assert mod.exists(), "run build.py first"
prof = ROOT / "tools/server_profile"
import sys
NO_MOD = "--no-mod" in sys.argv        # Workshop install: the pack carries only the server profile, README and the log collector
dst = OUT / ("DeadQuota-dq04-host-pack.zip" if NO_MOD else "DeadQuota-dq04-server-pack.zip")
with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as z, zipfile.ZipFile(mod) as m:
    for i in ([] if NO_MOD else m.infolist()):
        if not i.is_dir(): z.writestr("DeadQuota-dq04-pack/Zomboid/mods/" + i.filename, m.read(i))
    for f in sorted(prof.iterdir()):
        if f.name.startswith("README") or f.name.endswith(".bat"): z.write(f, "DeadQuota-dq04-pack/" + f.name)
        else: z.write(f, "DeadQuota-dq04-pack/Zomboid/Server/" + f.name)
    z.write(ROOT / "Collect-DeadQuota.ps1", "DeadQuota-dq04-pack/Collect-DeadQuota.ps1")
with zipfile.ZipFile(dst) as z:
    assert z.testzip() is None
    n = z.namelist()
    assert (NO_MOD or any(x.endswith("mods/DeadQuota/42/mod.info") for x in n)) and any(x.endswith("Server/dq04.ini") for x in n)
    print(dst, dst.stat().st_size // 1024, "KB,", len(n), "files")
