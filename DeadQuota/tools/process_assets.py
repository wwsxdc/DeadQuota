#!/usr/bin/env python3
"""DeadQuota asset pipeline: raw_assets/*.png -> PZ-ready tiles, tilesheet and icons.

Usage:  python3 process_assets.py [--pz /path/to/ProjectZomboid/projectzomboid]
Output goes to <mod>/42/media/... (see MOD below). Safe to re-run.
"""
import argparse
import json
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter, ImageOps

import os
HERE = Path(os.environ.get("DQ_RAW", Path.home() / "Zomboid" / "raw_assets"))   # folder with raw_*.png (not in git, ~35 MB)
ROOT = Path(__file__).resolve().parents[1]
TEX = ROOT / "textures"
SRC = ROOT / "assets" / "tiles"  # tilesheet for TileZed / .pack tooling (not loaded by the game)

SATURATION = 0.85
CONTRAST = 0.92
TILE_W, TILE_H = 128, 256          # PZ 2x tile; iso diamond centre is at (64, 224)
FIT_W, FIT_H = 120, 232            # max sprite box inside the tile
FOOT_Y = 244                       # sprite bottom edge (inside the diamond, above its tip)
ICON = 64
ICON_FIT = 58

# name -> (raw file, tile slug or None, icon file)
ASSETS = {
    "fob_terminal": ("raw_fob_terminal.png", "dq_fob_terminal", "Item_DQ_FOBTerminal.png"),
    "drop_pod": ("raw_drop_pod.png", "dq_drop_pod", "Item_DQ_DropPod.png"),
    "thermite_rig": ("raw_thermite_rig.png", "dq_thermite_rig", "Item_DQ_ThermiteRig.png"),
    "night_crate": ("raw_night_crate.png", "dq_night_crate", None),
    "outbreak_core": ("raw_outbreak_core.png", "dq_outbreak_core", None),
    "outbreak_core_burned": ("raw_outbreak_core_burned.png", "dq_outbreak_core_burned", None),
    "biomass_patch": ("raw_biomass_patch.png", "dq_biomass_patch", None),
    "biosample": ("raw_biosample.png", None, "Item_DQ_BioSample.png"),
    "black_box": ("raw_black_box.png", None, "Item_DQ_BlackBox.png"),
}
TILE_ORDER = ["fob_terminal", "drop_pod", "thermite_rig", "night_crate", "outbreak_core",
              "outbreak_core_burned", "biomass_patch"]
# oversized props: key -> (max width, max height, foot y). The PNG grows beyond 128x256 and
# DQ_SpriteOffsets.lua (generated) shifts it with Texture:setOffsetX/Y so the anchor stays on the tile.
BIG = {"outbreak_core": (232, 210, 238), "outbreak_core_burned": (232, 120, 238)}
FLAT = {"biomass_patch"}  # floor overlay: centred on the iso diamond (64, 224), not bottom-anchored


def clean_alpha(img: Image.Image) -> Image.Image:
    """Drop faint fringe and stray specks (keep big connected parts only)."""
    a = np.asarray(img.getchannel("A"))
    mask = a > 40
    small = np.asarray(
        Image.fromarray((mask * 255).astype("uint8")).resize((256, 256), Image.BOX)
    ) > 0
    seen = np.zeros_like(small, dtype=bool)
    comps = []
    for sy, sx in zip(*np.nonzero(small)):
        if seen[sy, sx]:
            continue
        q, cells = deque([(sy, sx)]), []
        seen[sy, sx] = True
        while q:
            y, x = q.popleft()
            cells.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < 256 and 0 <= nx < 256 and small[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    q.append((ny, nx))
        comps.append(cells)
    biggest = max(len(c) for c in comps)
    keep = np.zeros((256, 256), dtype="uint8")
    for c in comps:
        if len(c) >= biggest * 0.03:
            for y, x in c:
                keep[y, x] = 255
    keep_full = Image.fromarray(keep).resize(img.size, Image.NEAREST).filter(ImageFilter.MaxFilter(9))
    out = img.copy()
    alpha = np.minimum(np.asarray(out.getchannel("A")), np.asarray(keep_full))
    alpha = np.where(alpha < 24, 0, alpha).astype("uint8")
    out.putalpha(Image.fromarray(alpha))
    return out


def grade(img: Image.Image) -> Image.Image:
    a = img.getchannel("A")
    rgb = img.convert("RGB")
    rgb = ImageEnhance.Color(rgb).enhance(SATURATION)
    rgb = ImageEnhance.Contrast(rgb).enhance(CONTRAST)
    rgb.putalpha(a)
    return rgb


def crop_alpha(img: Image.Image) -> Image.Image:
    return img.crop(img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())


def fit(img: Image.Image, w: int, h: int) -> Image.Image:
    s = min(w / img.width, h / img.height)
    return img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)


def finalize(img: Image.Image) -> Image.Image:
    """Hard 1-bit alpha + colour bleed: no half-transparent fringe pixels (they render as a white halo in PZ)."""
    a = np.asarray(img.getchannel("A"))
    solid = a >= 140
    rgb = np.asarray(img.convert("RGB")).astype("float32")
    known = solid.copy()
    for _ in range(4):  # bleed colour from solid pixels outwards
        acc = np.zeros_like(rgb); cnt = np.zeros(a.shape, "float32")
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                k = np.roll(np.roll(known, dy, 0), dx, 1)
                acc += np.roll(np.roll(rgb * known[..., None], dy, 0), dx, 1); cnt += k
        fill = (~known) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][..., None]; known |= fill
    out = Image.fromarray(rgb.clip(0, 255).astype("uint8"), "RGB").convert("RGBA")
    out.putalpha(Image.fromarray((solid * 255).astype("uint8")))
    return out


def make_big_tile(img: Image.Image, w: int, h: int, foot: int):
    spr = finalize(fit(img, w, h))
    W = max(TILE_W, spr.width + 4); H = max(TILE_H, spr.height + 20)
    W += W % 2
    tile = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tile.alpha_composite(spr, ((W - spr.width) // 2, H - (TILE_H - foot) - spr.height))
    return tile, (-(W - TILE_W) // 2, -(H - TILE_H))


def make_tile(img: Image.Image, flat: bool = False) -> Image.Image:
    tile = Image.new("RGBA", (TILE_W, TILE_H), (0, 0, 0, 0))
    if flat:
        spr = fit(img, TILE_W, 64)
        tile.alpha_composite(spr, ((TILE_W - spr.width) // 2, 224 - spr.height // 2))
        return finalize(tile)
    spr = fit(img, FIT_W, FIT_H)
    tile.alpha_composite(spr, ((TILE_W - spr.width) // 2, FOOT_Y - spr.height))
    return finalize(tile)


def make_icon(img: Image.Image) -> Image.Image:
    spr = fit(img, ICON_FIT, ICON_FIT)
    icon = Image.new("RGBA", (ICON, ICON), (0, 0, 0, 0))
    icon.alpha_composite(spr, ((ICON - spr.width) // 2, (ICON - spr.height) // 2))
    return finalize(icon)


def tint_world_texture(pz: Path, src_rel: str, dst: Path, dark, light):
    """Recolour a vanilla item texture (keeps UVs valid for the vanilla mesh)."""
    src = pz / "media" / "textures" / src_rel
    if not src.exists():
        print(f"  skip {dst.name}: {src} not found")
        return
    im = Image.open(src).convert("RGBA")
    col = ImageOps.colorize(ImageOps.autocontrast(im.convert("L")), dark, light).convert("RGBA")
    col.putalpha(im.getchannel("A"))
    dst.parent.mkdir(parents=True, exist_ok=True)
    col.save(dst)
    print("  world texture", dst.relative_to(MOD))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pz", default=str(Path.home() / ".steam/steam/steamapps/common/ProjectZomboid/projectzomboid"))
    args = ap.parse_args()

    TEX.mkdir(parents=True, exist_ok=True)
    SRC.mkdir(parents=True, exist_ok=True)
    tiles, manifest, offsets = {}, {}, {}
    for key, (raw, slug, icon_name) in ASSETS.items():
        img = Image.open(HERE / raw).convert("RGBA")
        img = crop_alpha(grade(clean_alpha(img)))
        print(f"{key}: cropped to {img.size}")
        if icon_name:
            make_icon(img).save(TEX / icon_name)
        if slug and key in BIG:
            tile, off = make_big_tile(img, *BIG[key])
            tile.save(TEX / f"{slug}.png")
            offsets[slug] = off
            manifest[slug] = {"sprite": f"media/textures/{slug}.png", "size": list(tile.size), "offset": list(off)}
        elif slug:
            tile = make_tile(img, key in FLAT)
            tile.save(TEX / f"{slug}.png")
            tiles[key] = tile
            manifest[slug] = {"sprite": f"media/textures/{slug}.png", "size": [TILE_W, TILE_H]}

    order = [k for k in TILE_ORDER if k in tiles]
    sheet = Image.new("RGBA", (TILE_W * len(order), TILE_H), (0, 0, 0, 0))
    for i, k in enumerate(order):
        sheet.alpha_composite(tiles[k], (i * TILE_W, 0))
    sheet.save(SRC / "dq_objects_0.png")
    (SRC / "dq_objects_0.json").write_text(
        json.dumps({"sheet": "dq_objects_0.png", "tile": [TILE_W, TILE_H],
                    "order": [f"dq_objects_0_{i}={ASSETS[k][1]}" for i, k in enumerate(order)],
                    "tiles": manifest}, indent=2))

    (ROOT / "assets" / "sprite_offsets.json").write_text(json.dumps(offsets, indent=1))   # build.py -> DQ_SpriteOffsets.lua

    # world-item textures now come from blender/glb_to_pz.py (Tripo3D models)
    print("done ->", TEX)


if __name__ == "__main__":
    main()
