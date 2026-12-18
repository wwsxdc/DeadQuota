#!/usr/bin/env python3
"""Placeholder 64x64 inventory icon for DeadQuota.FieldGPS (olive 90s handheld with a dim green LCD). Replace with real art later."""
from pathlib import Path
from PIL import Image, ImageDraw
im = Image.new("RGBA", (64, 64), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.rectangle([22, 6, 25, 20], fill=(40, 42, 36, 255))                       # antenna
d.rounded_rectangle([14, 18, 50, 58], 4, fill=(86, 92, 62, 255), outline=(30, 32, 24, 255), width=2)   # case
d.rectangle([18, 22, 46, 38], fill=(34, 38, 30, 255))                      # bezel
d.rectangle([20, 24, 44, 36], fill=(74, 138, 70, 255))                     # lcd
for x, w in ((22, 8), (32, 6), (40, 3)): d.rectangle([x, 28, x + w, 29], fill=(30, 70, 34, 255))
d.rectangle([22, 32, 36, 33], fill=(30, 70, 34, 255))
for i in range(3):
    for j in range(2): d.rectangle([20 + i * 9, 42 + j * 7, 26 + i * 9, 46 + j * 7], fill=(52, 56, 42, 255), outline=(26, 28, 20, 255))
im.save(Path(__file__).resolve().parents[1] / "textures" / "Item_DQ_FieldGPS.png")
