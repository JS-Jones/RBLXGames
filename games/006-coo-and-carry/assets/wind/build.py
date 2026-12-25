#!/usr/bin/env python3
"""ImageIds.WindChevron: the tailwind ribbon texture (game 006). Soft white chevrons on transparency, pointing along +U
(the Beam's flow direction, Attachment0 -> Attachment1), tileable along U, faded at the ribbon's edges. Owner:
world-builder.   python3 games/006-coo-and-carry/assets/wind/build.py  -> out/wind_chevron.png (256 x 128)"""
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 256, 128
y, x = np.mgrid[0:H, 0:W].astype(np.float64)
v = (y / (H - 1)) * 2 - 1                      # -1 .. 1 across the ribbon
a = np.zeros((H, W))
for k in range(2):                             # two chevrons per tile (tiles seamlessly: period W / 2)
    cx = W * (0.3 + 0.5 * k)
    d = (x - cx) + np.abs(v) * 46.0            # ">" shape: arms swept back
    d = (d + W / 2) % W - W / 2
    a = np.maximum(a, np.clip(1 - np.abs(d) / 9.0, 0, 1))
streak = 0.25 * np.clip(1 - np.abs(v) / 0.12, 0, 1)        # a faint centre streak between chevrons
a = np.maximum(a, streak)
a *= np.clip(1 - np.abs(v) ** 6, 0, 1)                      # soft ribbon edges
img = np.zeros((H, W, 4), np.uint8)
img[..., :3] = 255
img[..., 3] = (np.clip(a, 0, 1) * 235).astype(np.uint8)
im = Image.fromarray(img, "RGBA").filter(ImageFilter.GaussianBlur(1.6))
os.makedirs(os.path.join(HERE, "out"), exist_ok=True)
im.save(os.path.join(HERE, "out", "wind_chevron.png"))
print("out/wind_chevron.png")
