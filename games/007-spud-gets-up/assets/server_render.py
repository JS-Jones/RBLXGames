#!/usr/bin/env python3
"""Render a part dump from a real Roblox server (what Models built there) with the offline renderer, so the meshes AND
the part fallbacks can be checked from the play camera. MeshParts are drawn with our node meshes (scaled to the
dumped Size); Block / Ball / Cylinder / Ellipsoid parts are tessellated.

The dump is a JSON {"parts": [[name, shape, cframe12, size3, hexColour, transparency, material, topModel, node]]},
written by a Luau probe (see the world-builder's verification step in the 007 log).

    python3 games/007-spud-gets-up/assets/server_render.py dump.json out.png --target X,Y,Z --height H [--size WxH]
        [--only TopModelPrefix]
"""
import argparse
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import common as C  # noqa: E402
from common import T, K  # noqa: E402

PACKS = {}
for pk in ("spud", "chair", "fork", "cakes"):
    pth = os.path.join(C.OUT, f"{pk}_nodes.pkl")
    if os.path.exists(pth):
        for nd in pickle.load(open(pth, "rb")):
            PACKS[nd["name"]] = nd


def hexcol(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float64) / 255


def prim(shape, size):
    sx, sy, sz = np.asarray(size, np.float64) / 2
    if shape == "Block":
        p = K.rbox((0, 0, 0), (sx, sy, sz), min(0.02, sx, sy, sz) * 0.5 + 1e-3, n=2)
    elif shape in ("Ball",):
        r = min(sx, sy, sz)
        p = C.M.sphere((0, 0, 0), r, 20, 12)
    elif shape == "Ellipsoid":
        p = C.M.sphere((0, 0, 0), 1.0, 24, 14)
        p.v = p.v * np.array([sx, sy, sz])
        p.n = None
    elif shape == "Cylinder":
        r = min(sy, sz)
        p = K.lathe([(0, -sx), (r, -sx), (r, sx), (0, sx)], 20, axis=(1, 0, 0))
    else:
        p = K.rbox((0, 0, 0), (sx, sy, sz), 0.01, n=1)
    n = K.vertex_normals(p.v, p.f)
    return p.v, p.f, n


def to_inst(row):
    name, shape, cf, size, hx, tr, mat, top, node = row
    pos = np.array(cf[:3])
    R = np.array(cf[3:]).reshape(3, 3)
    if shape == "MeshPart":
        key = name
        if top.startswith("CakeMesh_") and name == "Body":
            key = top.split("_", 1)[1]
        nd = PACKS.get(key)
        if nd is None:
            return None
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        c, base = (lo + hi) / 2, np.maximum(hi - lo, 1e-6)
        s = np.asarray(size) / base
        v = ((nd["v"] - c) * s) @ R.T + pos
        n = (nd["n"] / s) @ R.T
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        col = C.colour_of(nd, hexcol(hx))
        if mat == "Neon":
            col = np.minimum(np.tile(hexcol(hx) * 1.6, (2, 2, 1)), 1).astype(np.float32)
        return dict(name=name, v=v, n=n, f=nd["f"], uv=nd["uv"], col=col.astype(np.float32))
    v, f, n = prim(shape, size)
    col = hexcol(hx)
    if mat == "Neon":
        col = np.minimum(col * 1.6, 1)
    return dict(name=name, v=v @ R.T + pos, n=n @ R.T, f=f, uv=np.zeros((len(v), 2)) + 0.5,
                col=np.tile(col.astype(np.float32), (2, 2, 1)))


def main():
    import json
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("out")
    ap.add_argument("--target", default="0,0.5,0")
    ap.add_argument("--height", type=float, default=8)
    ap.add_argument("--size", default="1200x800")
    ap.add_argument("--only", default="")
    ap.add_argument("--label", default="")
    ap.add_argument("--floor", type=float, default=None)
    a = ap.parse_args()
    info = json.load(open(a.dump))
    inst = []
    for row in info["parts"]:
        if a.only and not any(row[7].startswith(o) for o in a.only.split(",")):
            continue
        d = to_inst(row)
        if d is not None:
            inst.append(d)
    W_, H_ = (int(x) for x in a.size.split("x"))
    tgt = [float(x) for x in a.target.split(",")]
    img = C.view(inst, tgt, a.height, W_, H_, label=a.label, wall=T["BlushPink"], floor_y=a.floor)
    img.save(a.out)
    print("->", a.out, len(inst), "parts")


if __name__ == "__main__":
    main()
