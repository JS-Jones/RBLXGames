#!/usr/bin/env python3
"""The fork (game 009): a real dinner fork on a very long handle (Config: ForkLen 11.2, head 1.4 x 2.4, tines 0.14
thick turning up 15 deg so a fork lying flat stands its tips 0.36 off the floor, taller than the table's RailGap).
Old worn silver with dents and one slightly bent tine; a rope-wound grip ending in a cork ball a flipper can hold.
The head is hard-surface (008's hs.plate approach: a thick 2D outline on an S-curve profile with a dished palm).
Owner: world-builder.

FRAME: the fork lies along +X, the cork ball's centre at x = 0.3, the tine tips at x = 11.2; +Y up. The hand grips
the rope at GRIP_X (just in front of the cork). Nodes (contract part names): Grip (rope + cork ball), Shaft, Neck (collar), Tines (the whole head).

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


LEN = 11.2
HEAD_L, HEAD_W = 2.4, 1.4
SILVER = C.rgb(232, 230, 222)      # bright old silver, a touch warm so it reads against the teal tiles
TIP_X = (-0.6, -0.2, 0.2, 0.6)
ROOT_X = (-0.62, -0.21, 0.21, 0.63)
TINE_L = 1.05


def head_outline():
    from scipy.interpolate import PchipInterpolator
    from shapely.geometry import LineString, Point, Polygon
    from shapely.ops import unary_union
    zs_k = [0.06, 0.6, 1.05, 1.25, 1.55, 1.85, 2.1, 2.4]
    hw_k = [0.67, 0.69, 0.7, 0.69, 0.55, 0.3, 0.16, 0.14]
    f = PchipInterpolator(zs_k, hw_k)
    zs = np.linspace(0.06, HEAD_L, 120)
    hw = f(zs)
    sil = Polygon(list(zip(hw, zs)) + list(zip(-hw[::-1], zs[::-1])))
    head = unary_union([sil] + [Point(x, 0.04).buffer(0.035, 32) for x in TIP_X])
    for i in range(3):
        # tapered slots: 0.34 wide at the tips, 0.24 at the root (Config: wider than the 0.2 rail everywhere), so the
        # tines are thick at the root and come to sharp points
        mt, mr = (TIP_X[i] + TIP_X[i + 1]) / 2, (ROOT_X[i] + ROOT_X[i + 1]) / 2
        slot = Polygon([(mt - 0.17, -0.6), (mt + 0.17, -0.6), (mr + 0.12, TINE_L - 0.1), (mr - 0.12, TINE_L - 0.1)])
        head = head.difference(slot.union(Point(mr, TINE_L - 0.1).buffer(0.12, 32)))
    # sharpen the outer tines' outside edges toward the tips
    head = head.difference(Polygon([(0.75, -0.2), (1.0, -0.2), (1.0, 0.7), (0.71, 0.7)]))
    head = head.difference(Polygon([(-0.75, -0.2), (-1.0, -0.2), (-1.0, 0.7), (-0.71, 0.7)]))
    head = head.buffer(0.025, join_style=1).buffer(-0.025, join_style=1)
    return head.simplify(0.002)


def head_y(x, z):
    from scipy.interpolate import PchipInterpolator
    y = PchipInterpolator([0, 0.25, 0.5, 0.8, 1.6, 2.0, 2.4], [0.29, 0.22, 0.14, 0.04, 0.0, 0.06, 0.18])
    dish = 0.05 * np.clip(x / 0.7, -1, 1) ** 2 * np.exp(-((z - 1.4) / 0.5) ** 2)
    return y(np.clip(z, 0, HEAD_L)) + dish


def build_head():
    import hs
    part = hs.plate(head_outline(), head_y, lambda x, z: 0.07 + 0.03 * smoothstep(1.6, 2.4, z),
                    lambda x, z: 0.06 + 0.03 * smoothstep(1.6, 2.4, z), edge=0.03, grid=0.06)
    v = part.v.copy()
    # the bent tine (outer +x one) and a few dents
    bend = (v[:, 0] > 0.42) & (v[:, 2] < 0.9)
    k = np.clip(0.9 - v[:, 2], 0, 1)
    v[bend, 0] += 0.06 * k[bend]
    v[bend, 1] += 0.05 * k[bend]
    rng = np.random.default_rng(4)
    for _ in range(5):
        c = np.array([rng.uniform(-0.5, 0.5), 0, rng.uniform(1.1, 1.9)])
        d = np.hypot(v[:, 0] - c[0], v[:, 2] - c[2])
        v[:, 1] -= 0.018 * np.exp(-(d / 0.09) ** 2)
    part.v = v
    R = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], np.float64)
    part = hs.transform(part, R, (LEN, 0, 0))
    part.n = C.K.vertex_normals(part.v, part.f)

    def paint(p, n):
        col = np.tile(SILVER, (len(p), 1))
        v = sdf.fbm(p.astype(F32), 0.5, 2, 31).astype(np.float64)
        tarnish = smoothstep(0.2, 0.9, v) * 0.25 + 0.2 * smoothstep(-0.3, -0.9, n[:, 1])
        col = mix(col, col * C.rgb(150, 140, 120) / SILVER, np.clip(tarnish, 0, 1) * 0.5)
        return dict(col=col, rough=0.22 + 0.2 * np.clip(tarnish, 0, 1), metal=1.0)

    def height(q):
        sc = np.abs(sdf.vnoise((q * [1, 1, 4]).astype(F32), 0.12, 33).astype(np.float64))
        return -0.001 * (1 - smoothstep(0, 0.06, sc))

    return C.bake("Tines", part, 512, paint, height=height)


def neck_sdf(p):
    return sdf.cap(p, V(8.7, 0.18, 0).astype(F32), V(8.95, 0.18, 0).astype(F32), 0.15, 0.13)


def build():
    out = []
    gfn = lambda p: np.minimum(cork_sdf(p - V(0, 0.18, 0).astype(F32)), rope_sdf(p - V(0, 0.18, 0).astype(F32)))  # noqa: E731
    part = C.organic(gfn, (-0.1, -0.3, -0.45), (2.0, 0.65, 0.45), 0.011, 4000, smooth=2)

    def paint(p, n):
        q = p - V(0, 0.18, 0)
        cork = cork_sdf(q.astype(F32)) < rope_sdf(q.astype(F32))
        x = q[:, 0]
        th = np.arctan2(q[:, 2], q[:, 1])
        g = np.abs(np.sin(np.pi * (x / 0.11 + th / (2 * np.pi) * 3))) ** 0.5
        col = np.tile(ROPE, (len(p), 1)) * (0.6 + 0.45 * g)[:, None]
        pores = sdf.cellular(q.astype(F32), 0.05, 3)
        cc = np.tile(CORK, (len(p), 1)) * np.where(pores < 0.18, 0.55, 1.0)[:, None]
        col[cork] = cc[cork]
        return dict(col=col * (1 + 0.1 * sdf.fbm(p.astype(F32), 0.04, 2, 6))[:, None], rough=0.93)
    out.append(C.bake("Grip", part, 512, paint))
    import hs
    prof = [(0.0, 1.9), (0.15, 1.9), (0.15, 2.1), (0.1, 2.2), (0.1, 8.3), (0.125, 8.8), (0.0, 8.85)]
    shaft = hs.lathe(prof, n=28, crease=40)
    shaft = hs.transform(shaft, np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], np.float64), (0, 0.18, 0))
    shaft.n = C.K.vertex_normals(shaft.v, shaft.f) if shaft.n is None else shaft.n

    def spaint(p, n):
        v = sdf.fbm(p.astype(F32), 0.3, 3, 35).astype(np.float64)
        col = np.tile(SILVER, (len(p), 1)) * (0.93 + 0.07 * v)[:, None]
        return dict(col=col, rough=0.25 + 0.08 * v, metal=1.0)
    out.append(C.bake("Shaft", shaft, 256, spaint))
    part = C.organic(neck_sdf, (8.5, -0.05, -0.25), (9.1, 0.4, 0.25), 0.01, 800, smooth=2)
    out.append(C.bake("Neck", part, 128, spaint))
    out.append(build_head())
    return out


PKL = os.path.join(C.OUT, "fork_nodes.pkl")

if __name__ == "__main__":
    nodes = {nd["name"]: nd for nd in build()}
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))
