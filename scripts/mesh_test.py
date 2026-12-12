#!/usr/bin/env python3
"""Mesh pipeline spike: build a small test .glb (3 nodes) for scripts/upload_model.py.

Usage: python3 scripts/mesh_test.py <out.glb> [--big N]
  default: Glove (vertex colours, ~5k tris), Blaster (lathe body, embedded PNG texture), Base (plain grey)
  --big N: one sphere node with about N triangles (probes the per-MeshPart triangle cap)
"""

import io
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, __import__("os").path.dirname(__file__))
from mesh_glb import icosphere, lathe, merge, write_glb  # noqa: E402


def glove():
    fist = icosphere(4).scaled(1.0, 0.85, 1.15)                       # 5120 tris
    p = fist.pos
    p[:, 0] += 0.15 * np.sin(p[:, 2] * 6) * (p[:, 1] > 0.3)           # knuckle ripples
    shade = 0.75 + 0.25 * (p[:, 1] + 1) / 2
    col = np.stack([0.85 * shade, 0.08 * shade, 0.08 * shade], 1)
    cuff = lathe([(0, -1.6), (0.55, -1.6), (0.6, -0.7), (0, -0.7)], 32).with_color((0.95, 0.95, 0.9))
    fist.col = col
    return merge([fist, cuff]).moved(0, 1.6, 0)


def blaster():
    prof = [(0, 0), (0.35, 0), (0.45, 0.4), (0.5, 1.5), (0.42, 2.6), (0.25, 3.0), (0.25, 3.6), (0, 3.6)]
    m = lathe(prof, 48)
    img = Image.new("RGB", (256, 256), (40, 200, 230))
    d = ImageDraw.Draw(img)
    for y in range(0, 256, 32):
        d.rectangle([0, y, 255, y + 10], fill=(255, 200, 40))
    d.rectangle([0, 0, 40, 255], fill=(30, 30, 40))
    buf = io.BytesIO()
    img.save(buf, "PNG")
    m.png = buf.getvalue()
    m.pos = m.pos[:, [1, 0, 2]] + [-1.8, 1.0, 3]                     # lie along X
    m.tri = m.tri[:, [0, 2, 1]]                                        # axis swap flips winding
    return m


def main():
    out = sys.argv[1]
    if "--big" in sys.argv:
        n = int(sys.argv[sys.argv.index("--big") + 1])
        sub = 0
        while 20 * 4 ** sub < n:
            sub += 1
        s = icosphere(sub).scaled(2, 2, 2).moved(0, 2, 0).with_color((0.2, 0.6, 0.9))
        tris = write_glb(out, [("BigSphere", s)])
    else:
        base = lathe([(0, 0), (2.5, 0), (2.5, 0.3), (0, 0.3)], 24).with_color((0.5, 0.5, 0.55))
        tris = write_glb(out, [("Glove", glove()), ("Blaster", blaster()), ("Base", base)])
    print(f"wrote {out}: {tris} triangles")


if __name__ == "__main__":
    main()
