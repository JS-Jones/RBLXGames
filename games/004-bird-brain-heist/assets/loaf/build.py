#!/usr/bin/env python3
"""The Golden Loaf (game 004 hero mesh): one node `Loaf`, a plump bread loaf with 3 scoring slashes, a glossy LoafGold
crust, toasted edges and a painted shine streak. SDF + marching cubes, one baked colour PNG.

    python3 games/004-bird-brain-heist/assets/loaf/build.py [--render-only]

Roblox frame (+Y up, long axis Z, facing -Z, studs); origin = bottom centre (y 0). 5.0 L x 2.8 H x 3.0 W.
Export negates Z (Roblox mirrors Z on glTF import). Beacon, PointLight, pedestal and crumbs are code-made.
"""
import argparse
import json
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import meshlib as M  # noqa: E402
from meshlib import sdf, rgb  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
GOLD, TOAST, CRUMB, SHINE = rgb(255, 198, 40), rgb(214, 140, 40), rgb(255, 232, 160), rgb(255, 250, 225)
SLASHES = [(-1.45, 30), (0.0, 30), (1.45, 30)]      # (z centre, angle deg) across the top


def slash_d(p, zc, ang):
    a = np.radians(ang)
    d = np.array([np.sin(a), 0, np.cos(a)])           # direction across the loaf (mostly X)
    d = np.array([np.cos(a), 0, np.sin(a)])
    c = np.array([0, 2.75, zc])
    return sdf.cap(p, c - d * 1.15, c + d * 1.15, 0.16)


def loaf_sdf(p):
    body = sdf.rbox(p, (0, 0.75, 0), (1.42, 0.75, 2.4), 0.55)
    top = sdf.ell(p, (0, 1.45, 0), (1.5, 1.35, 2.5))
    d = sdf.smin(body, top, 0.45)
    for zc, ang in SLASHES:
        d = sdf.smax(d, -slash_d(p, zc, ang), 0.08)
    return np.maximum(d, -p[:, 1])


def ao(p, n):
    base = loaf_sdf(p.astype(np.float32))
    acc = np.zeros(len(p))
    for i, d in enumerate((0.08, 0.2, 0.45)):
        v = loaf_sdf((p + n * d).astype(np.float32)) - base
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.6, 0, 1)


def paint(p, n, mat):
    p = p.astype(np.float64)
    occ = ao(p, n)
    # crust: bright gold on top, toasted toward the bottom edges and the ends
    t = np.clip((1.0 - p[:, 1]) / 1.0, 0, 1) * 0.8 + np.clip((np.abs(p[:, 2]) - 1.9) / 0.6, 0, 1) * 0.35
    t = np.clip(t + 0.12 * sdf.fbm(p.astype(np.float32), 0.6, 3, 2), 0, 1)
    col = GOLD * (1 - t)[:, None] + TOAST * t[:, None]
    # inside the slashes: pale crumb
    sd = np.min([slash_d(p.astype(np.float32), zc, a) for zc, a in SLASHES], axis=0)
    inside = np.clip(1 - (sd + 0.05) / 0.12, 0, 1)
    col = col + (CRUMB - col) * inside[:, None]
    # slash lips toasted
    lip = np.clip(1 - np.abs(sd - 0.12) / 0.07, 0, 1) * (p[:, 1] > 2.2)
    col = col + (TOAST - col) * (lip * 0.6)[:, None]
    col = col * (0.55 + 0.45 * occ)[:, None]
    # shine streak: a painted highlight along the upper side ridge
    sh = np.clip(1 - np.abs(np.einsum("ij,j->i", n, sdf.nrm((-0.45, 0.85, -0.2)).astype(np.float64)) - 0.97) / 0.03, 0, 1)
    sh *= (np.abs(p[:, 2]) < 2.0) * (inside < 0.2)
    col = col + (SHINE - col) * (sh * 0.85)[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


def build():
    part = M.organic(loaf_sdf, (-1.8, -0.1, -2.8), (1.8, 3.0, 2.8), 0.035, 3000, 0, smooth=4)
    return M.build_node("Loaf", part, 512, paint)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--render-only", action="store_true")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    pk = os.path.join(OUT, "Loaf.pkl")
    if a.render_only and os.path.exists(pk):
        nd = pickle.load(open(pk, "rb"))
    else:
        nd = build()
        pickle.dump(nd, open(pk, "wb"))
    tris = M.export([nd], os.path.join(OUT, "loaf.glb"))
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    piv = {"frame": "Roblox studs: +Y up, long axis Z, origin = bottom centre (y 0)",
           "nodes": {"Loaf": {"centre": ((lo + hi) / 2).round(3).tolist(), "size": (hi - lo).round(3).tolist(), "tris": tris}},
           "note": "carried scale 0.8 (MeshPart.Size *= 0.8); beacon/light/pedestal/crumbs are code parts"}
    json.dump(piv, open(os.path.join(HERE, "pivots.json"), "w"), indent=1)
    print(f"loaf.glb: {tris} tris, size {(hi - lo).round(2)}")
    I3 = (np.eye(3), np.zeros(3))
    for key, eye, lab in (("iso", (-7, 6, -8), "Golden Loaf iso"), ("side", (-10, 1.6, 0.0), "Side")):
        im = M.shot([M.as_render(nd)], {"Loaf": I3}, eye, (0, 1.3, 0), 900, 700, 34, lab)
        M.with_inset(im, 64, 3).save(os.path.join(HERE, f"preview_{key}.png"))


if __name__ == "__main__":
    main()
