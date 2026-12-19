#!/usr/bin/env python3
"""Merge values saved in-game (~/Zomboid/mod_storage/deadquota/DeadQuota_tune.txt, lines name|vol|dmin|dmax) into sound_tune.json,
you rebuild with build.py. Usage: python3 -I apply_tune.py"""
import json, sys
from pathlib import Path
here = Path(__file__).resolve().parent
src = Path.home() / "Zomboid/mod_storage/deadquota/DeadQuota_tune.txt"
tf = here / "sound_tune.json"
tune = json.loads(tf.read_text()) if tf.exists() else {}
n = 0
import re
for line in src.read_text().splitlines():
    p = line.strip().split("|")
    if len(p) < 4: continue
    name, vol = p[0], round(float(p[1]), 3)
    variants = [k for k in tune if re.fullmatch(re.escape(name) + r"_\d+", k)]
    if variants and not re.search(r"_\d+$", name):
        # a group sound was tuned: scale every variant by the same ratio (the panel shows the group's average baked level)
        avg = sum(tune[k]["vol"] for k in variants) / len(variants)
        ratio = vol / avg if avg else 1
        for k in variants:
            tune[k]["vol"] = round(tune[k]["vol"] * ratio, 3); tune[k]["dmin"] = int(float(p[2])); tune[k]["dmax"] = int(float(p[3]))
    else:
        tune[name] = {"vol": vol, "dmin": int(float(p[2])), "dmax": int(float(p[3]))}
    n += 1
tf.write_text(json.dumps(tune, indent=1, ensure_ascii=False))
print(n, "sounds tuned")
print("now run: python build.py   (re-bakes Sounds.txt and the scene list)")
