#!/usr/bin/env python3
"""The toasting fork (game 009): 10 studs (contract), brass shaft, three tines (one crooked), rope grip, cork ball.
Owner: world-builder.

FRAME: the fork lies along +X, the cork ball's centre at x = 0.3, the tine points at x = 10; +Y up. The hand grips
the rope at GRIP_X (just in front of the cork). Nodes (contract part names): Grip (rope + cork ball), Shaft, Neck (collar + yoke), Tines.

    python3 games/009-cake-reach/assets/fork/build.py
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T, V, F32, smoothstep, mix  # noqa: E402
from tub.build import brass_paint  # noqa: E402

GRIP_X = 0.95
BRASS, ROPE, CORK = T["Brass"], T["Rope"], T["Cork"]


def cork_sdf(p):
    d = sdf.ell(p, V(0.3, 0, 0).astype(F32), V(0.31, 0.33, 0.33).astype(F32))
    pores = sdf.cellular(p.astype(F32), 0.05, 3)
    return d + 0.012 * (1 - smoothstep(0.1, 0.35, pores)) + 0.008 * sdf.fbm(p, 0.1, 2, 4)


def rope_sdf(p):
    x = p[:, 0]
    th = np.arctan2(p[:, 2], p[:, 1])
    r = np.hypot(p[:, 1], p[:, 2])
    u = x / 0.11 + th / (2 * np.pi) * 3
    bump = np.abs(np.sin(np.pi * u)) ** 0.5
    rr = 0.15 + 0.028 * bump
    d = r - rr
    d = np.maximum(d, np.maximum(0.55 - x, x - 1.95))
    return d


def neck_sdf(p):
    d = sdf.cap(p, V(8.55, 0, 0).astype(F32), V(8.95, 0, 0).astype(F32), 0.085, 0.075)
    d = sdf.smin(d, sdf.cap(p, V(8.97, 0, -0.3).astype(F32), V(8.97, 0, 0.3).astype(F32), 0.055), 0.06)
    return d


def tines_sdf(p):
    tines = [[V(8.97, 0, -0.3), V(9.3, 0, -0.32), V(9.97, 0.0, -0.3)],
             [V(8.97, 0, 0), V(10.0, 0, 0)],
             [V(8.97, 0, 0.3), V(9.25, 0.04, 0.34), V(9.6, 0.2, 0.46), V(9.85, 0.34, 0.5)]]  # the crooked one
    d = np.full(len(p), 9.0, np.float32)
    for pts in tines:
        n = len(pts)
        for i in range(n - 1):
            r1 = 0.048 - 0.026 * i / (n - 1)
            r2 = 0.048 - 0.026 * (i + 1) / (n - 1)
            d = sdf.smin(d, sdf.cap(p, pts[i].astype(F32), pts[i + 1].astype(F32), r1, max(r2, 0.012)), 0.02)
    return d


def build():
    out = []
    gfn = lambda p: np.minimum(cork_sdf(p), rope_sdf(p))  # noqa: E731
    part = C.organic(gfn, (-0.1, -0.45, -0.45), (2.0, 0.45, 0.45), 0.011, 4000, smooth=2)

    def cpaint(p, n):
        col = np.tile(CORK, (len(p), 1))
        pores = sdf.cellular(p.astype(F32), 0.05, 3)
        col[pores < 0.18] *= 0.55
        col *= (1 + 0.1 * sdf.fbm(p.astype(F32), 0.08, 3, 5))[:, None]
        return dict(col=col, rough=0.92)

    def rpaint(p, n):
        if True:
            cork = cork_sdf(p.astype(F32)) < rope_sdf(p.astype(F32))
            r = rp(p, n)
            c = cpaint(p, n)
            r["col"][cork] = c["col"][cork]
            return r

    def rp(p, n):
        x = p[:, 0]
        th = np.arctan2(p[:, 2], p[:, 1])
        u = x / 0.11 + th / (2 * np.pi) * 3
        g = np.abs(np.sin(np.pi * u)) ** 0.5
        col = np.tile(ROPE, (len(p), 1)) * (0.6 + 0.45 * g)[:, None]
        col *= (1 + 0.1 * sdf.fbm(p.astype(F32), 0.03, 2, 6))[:, None]
        return dict(col=col, rough=0.95)

    def rheight(q):
        x = q[:, 0]
        th = np.arctan2(q[:, 2], q[:, 1])
        u = x / 0.11 + th / (2 * np.pi) * 3
        fib = np.sin((u * 3 + x * 40) * np.pi)
        return 0.004 * fib * (q[:, 0] > 0.6)
    out.append(C.bake("Grip", part, 512, rpaint, height=rheight))
    prof = [(0.0, 1.85), (0.12, 1.85), (0.14, 1.93), (0.14, 2.07), (0.1, 2.15), (0.07, 2.25), (0.07, 8.6),
            (0.0, 8.62)]
    import hs
    shaft = hs.lathe([(r, x) for r, x in prof], n=24, crease=40)
    R = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], np.float64)   # loft axis +Z -> +X
    shaft = hs.transform(shaft, R)
    shaft.n = C.K.vertex_normals(shaft.v, shaft.f) if shaft.n is None else shaft.n
    out.append(C.bake("Shaft", shaft, 256, lambda p, n: dict(col=np.tile(BRASS * 0.95, (len(p), 1)), rough=0.36,
                                                             metal=1.0)))
    part = C.organic(neck_sdf, (8.4, -0.2, -0.45), (9.1, 0.2, 0.45), 0.01, 1200, smooth=2)
    out.append(C.bake("Neck", part, 128, brass_paint(neck_sdf, 0.3)))
    part = C.organic(tines_sdf, (8.85, -0.2, -0.5), (10.1, 0.5, 0.65), 0.01, 2500, smooth=2)
    out.append(C.bake("Tines", part, 256, brass_paint(tines_sdf, 0.3)))
    return out


PKL = os.path.join(C.OUT, "fork_nodes.pkl")

if __name__ == "__main__":
    nodes = {nd["name"]: nd for nd in build()}
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))
