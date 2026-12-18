#!/usr/bin/env python3
"""Post-process the screamer-back texture: muted colours + bright 'fleshy red' glow (bone-attached static meshes have no emissive).
Usage: python3 tools/glow_texture.py textures/DQ_ScreamerBack.png"""
import sys
import numpy as np
from PIL import Image, ImageEnhance
p = sys.argv[1]
im = Image.open(p).convert("RGB")
im = ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(0.9)).enhance(0.95)
a = np.asarray(im).astype("float32"); r, g, b = a[..., 0], a[..., 1], a[..., 2]
glow = np.clip((r - np.maximum(g, b)) / 90.0, 0, 1) ** 0.8
a[..., 0] = np.clip(r + glow * 110, 0, 255); a[..., 1] = np.clip(g + glow * 12, 0, 255); a[..., 2] = np.clip(b + glow * 10, 0, 255)
Image.fromarray(a.astype("uint8")).save(p)
