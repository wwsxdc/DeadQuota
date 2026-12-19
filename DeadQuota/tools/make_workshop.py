#!/usr/bin/env python3
"""Lay out the mod as a Steam Workshop item for Project Zomboid's in-game uploader.
   python tools/make_workshop.py [dest]      default dest: ~/Zomboid/Workshop/DeadQuota
Layout (same as the vanilla Zomboid/Workshop/ModTemplate): workshop.txt, preview.png (256x256), Contents/mods/DeadQuota/{42,common}.
Uploading is done from the game (Main menu -> Workshop -> Create/Update workshop item), with the owner's Steam account;
the game writes the new id= line into workshop.txt after the first upload. Run build.py first."""
import shutil, sys, zipfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
ROOT = Path(__file__).resolve().parents[1]
mod_zip = ROOT.parent / "outputs" / "DeadQuota-B42.zip"
assert mod_zip.exists(), "run build.py first"
dest = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / "Zomboid/Workshop/DeadQuota"
old_id = None
_idf = ROOT / "tools/workshop_id.txt"      # the id of the already published item (kept in git, the uploader writes it only into workshop.txt)
if _idf.exists() and _idf.read_text().strip(): old_id = _idf.read_text().strip()
if (dest / "workshop.txt").exists():            # keep the id of an already uploaded item
    for l in (dest / "workshop.txt").read_text(encoding="utf8").splitlines():
        if l.startswith("id=") and l[3:].strip(): old_id = l[3:].strip()
if (dest / "Contents").exists(): shutil.rmtree(dest / "Contents")
(dest / "Contents/mods").mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(mod_zip) as z: z.extractall(dest / "Contents/mods")        # zip root is DeadQuota/
ver = (dest / "Contents/mods/DeadQuota/42/mod.info").read_text(encoding="utf8").splitlines()[0].split("=", 1)[1]
desc = ["DeadQuota - co-op extraction horror for Build 42 (multiplayer).",
        "Quota, FOB terminal, outbreaks you burn with thermite, night crates, screamers, sterilization deadline.",
        "Requires a server or co-op host with the mod enabled (Mods=DeadQuota). Version: " + ver,
        "Кооп-экстракшен на B42: квота, FOB, очаги заражения, термит, ночные ящики, крикуны, стерилизация."]
txt = ["version=1"] + (["id=" + old_id] if old_id else []) + ["title=DeadQuota"] + ["description=" + d for d in desc] + \
      ["tags=", "visibility=unlisted"]
(dest / "workshop.txt").write_text("\n".join(txt) + "\n", encoding="utf8")
# preview.png 256x256
im = Image.new("RGB", (256, 256), (22, 24, 20)); d = ImageDraw.Draw(im)
for y in range(256): d.line([(0, y), (256, y)], fill=(22 + y // 12, 24 + y // 14, 20 + y // 18))
for name, x, s in (("dq_outbreak_core.png", 128, 0.62), ("dq_fob_terminal.png", 70, 0.75), ("dq_drop_pod.png", 196, 0.62)):
    t = Image.open(ROOT / "textures" / name).convert("RGBA"); t = t.resize((int(t.width * s), int(t.height * s)), Image.NEAREST)
    im.paste(t, (x - t.width // 2, 215 - t.height), t)
try: f = ImageFont.truetype("DejaVuSans-Bold.ttf", 30)
except OSError: f = ImageFont.load_default()
d.text((128, 26), "DEADQUOTA", font=f, fill=(190, 60, 40), anchor="mm")
im.save(dest / "preview.png")
print("workshop item laid out:", dest, "| version", ver, "| id", old_id or "(none yet)")
