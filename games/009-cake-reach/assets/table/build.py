#!/usr/bin/env python3
"""The cake table (game 009): a sturdy handmade kitchen table with character. Owner: world-builder.

FRAME = WORLD (floor y = 0), table centre at the origin, long side along X. Sizes are Config's:
TableW 3.6 (X), TableD 3.0 (Z), TableTopY 2.6, TableTopThick 0.3, LegSize 0.3,
LipInset 0.15 + LipDepth 0.35: the apron sits 0.15 in from the top's edge and hangs 0.35 under the top, so the
overhang is a real slot the tines catch under; RailGap 0.1 + RailThick 0.35: a low rail all round, 0.35 tall and deep, its underside
0.1 off the floor (tines can't slip under it): the fork lies flat and its upturned tips hook behind it.
Thick worn two-plank top (rounded rubbed edges, a knife-scarred, ring-stained surface), turned legs with square
blocks where the apron and rail join, a beaded lip along the apron's lower edge. Slightly crooked on purpose.

Nodes: TableTop, TableFrame.   SDFs: top_sdf, frame_sdf, table_sdf (clip tests).

    python3 games/009-cake-reach/assets/table/build.py
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, V, F32, smoothstep, mix  # noqa: E402

def _cfg(key, default):
    import re as _re
    src = open(os.path.join(C.GAME, "src", "shared", "Config.luau")).read()
    m = _re.search(r"\b" + key + r"\s*=\s*([0-9.]+)", src)
    return float(m.group(1)) if m else default


W, D, TOP_Y, THICK = _cfg("TableW", 3.6), _cfg("TableD", 3.0), _cfg("TableTopY", 2.6), _cfg("TableTopThick", 0.3)
LIP_INSET, LIP_DEPTH, LEG = 0.15, 0.35, 0.3
RAIL_GAP, RAIL_T = 0.1, 0.35
UNDER = TOP_Y - THICK                      # 2.3
APRON = (UNDER - LIP_DEPTH, UNDER)         # 1.95 .. 2.3
LX, LZ = W / 2 - LIP_INSET - LEG / 2, D / 2 - LIP_INSET - LEG / 2    # leg centres 1.5, 1.2
RAIL_X, RAIL_Z = LX + LEG / 2 - RAIL_T / 2, LZ + LEG / 2 - RAIL_T / 2   # rails flush with the legs' outer faces (Props)
WOOD = C.rgb(112, 74, 48)
WOOD_WORN = C.rgb(170, 128, 86)


def gauss(x, w):
    return np.exp(-(x / w) ** 2)


def rbox(p, c, h, r):
    return sdf.rbox(p, V(*c).astype(F32), V(*h).astype(F32), r)


def top_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    bow = 0.02 * (1 - (x / (W / 2)) ** 2)
    q = p.copy()
    q[:, 1] = (y - bow).astype(F32)
    d = rbox(q, (0, TOP_Y - THICK / 2, 0), (W / 2, THICK / 2, D / 2), 0.07)
    d = d + 0.012 * gauss(z, 0.02) * smoothstep(TOP_Y - 0.05, TOP_Y, y)          # the seam between the planks
    return d + 0.005 * sdf.fbm(p, 0.4, 2, 2)


def turned_leg(p, cx, cz):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    r2 = np.hypot(x - cx, z - cz)
    t = np.clip((y - (RAIL_GAP + RAIL_T)) / (APRON[0] - RAIL_GAP - RAIL_T), 0, 1)
    rad = 0.12 + 0.035 * gauss(t - 0.2, 0.08) + 0.04 * gauss(t - 0.62, 0.1) - 0.02 * gauss(t - 0.42, 0.1)
    turned = np.maximum(r2 - rad, np.maximum(RAIL_GAP + RAIL_T - 0.05 - y, y - APRON[0] - 0.05))
    blockT = rbox(p, (cx, (APRON[0] + UNDER) / 2, cz), (LEG / 2, (UNDER - APRON[0]) / 2, LEG / 2), 0.03)
    blockB = rbox(p, (cx, (RAIL_T + RAIL_GAP) / 2, cz), (LEG / 2, (RAIL_T + RAIL_GAP) / 2, LEG / 2), 0.03)
    foot = np.maximum(r2 - (0.13 - 0.02 * (y < 0.05)), -y)
    return np.minimum(np.minimum(turned, blockT), np.minimum(blockB, foot))


def frame_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    d = np.full(len(p), 9.0)
    for sx in (1, -1):
        for sz in (1, -1):
            d = np.minimum(d, turned_leg(p, sx * LX, sz * LZ))
    ay = (APRON[0] + APRON[1]) / 2
    ah = (APRON[1] - APRON[0]) / 2
    ox, oz = W / 2 - LIP_INSET, D / 2 - LIP_INSET
    for sz in (1, -1):
        d = np.minimum(d, rbox(p, (0, ay, sz * (oz - 0.05)), (LX, ah, 0.05), 0.02))
        d = np.minimum(d, sdf.cap(p, V(-LX, APRON[0] + 0.03, sz * (oz - 0.02)).astype(F32),
                                  V(LX, APRON[0] + 0.03, sz * (oz - 0.02)).astype(F32), 0.035))     # beaded lip
    for sx in (1, -1):
        d = np.minimum(d, rbox(p, (sx * (ox - 0.05), ay, 0), (0.05, ah, LZ), 0.02))
        d = np.minimum(d, sdf.cap(p, V(sx * (ox - 0.02), APRON[0] + 0.03, -LZ).astype(F32),
                                  V(sx * (ox - 0.02), APRON[0] + 0.03, LZ).astype(F32), 0.035))
    ry = RAIL_GAP + RAIL_T / 2
    wob = 0.01 * np.sin(x * 3.1) + 0.01 * np.sin(z * 2.7)
    for sz in (1, -1):
        d = np.minimum(d, rbox(p, (0, ry, sz * RAIL_Z), (LX, RAIL_T / 2, RAIL_T / 2), 0.04) + wob)
    for sx in (1, -1):
        d = np.minimum(d, rbox(p, (sx * RAIL_X, ry, 0), (RAIL_T / 2, RAIL_T / 2, LZ), 0.04) + wob)
    return d + 0.004 * sdf.fbm(p, 0.3, 2, 4)


def table_sdf(p):
    return np.minimum(top_sdf(p), frame_sdf(p))


def wood_paint(fn, grain, seed):
    g = np.asarray(grain, np.float64)

    def paint(p, n):
        gr = sdf.fbm((p * g).astype(F32), 0.6, 3, seed).astype(np.float64)
        col = np.tile(WOOD, (len(p), 1)) * (1 + 0.2 * gr)[:, None]
        occ = C.ao(fn, p, n, (0.03, 0.08, 0.16))
        wear = np.clip(smoothstep(0.85, 1.0, occ) * 0.3 + smoothstep(0.5, 1.0, n[:, 1]) * 0.35, 0, 1)
        wear *= smoothstep(-0.4, 0.4, sdf.fbm(p.astype(F32), 0.3, 2, seed + 1).astype(np.float64))
        col = mix(col, np.tile(WOOD_WORN, (len(p), 1)), wear * 0.75)
        if fn is top_sdf:      # ring stains on the top
            for cx, cz, r in ((0.9, 0.4, 0.28), (-1.1, -0.5, 0.22), (-0.2, 0.7, 0.18)):
                ring = gauss(np.hypot(p[:, 0] - cx, p[:, 2] - cz) - r, 0.025) * (p[:, 1] > TOP_Y - 0.02)
                col *= (1 - 0.25 * ring)[:, None]
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=0.6 - 0.2 * wear)
    return paint


def wood_height(grain, seed, knife=False):
    g = np.asarray(grain, np.float64)

    def h(q):
        a = np.abs(sdf.vnoise((q * g).astype(F32), 0.25, seed + 5).astype(np.float64))
        out = -0.004 * (1 - smoothstep(0.0, 0.15, a)) + 0.002 * sdf.fbm(q.astype(F32), 0.08, 2, seed + 6)
        if knife:
            rng = np.random.default_rng(seed)
            for _ in range(14):
                c = rng.uniform([-1.5, -1.0], [1.5, 1.0])
                ang = rng.uniform(0, np.pi)
                L = rng.uniform(0.15, 0.45)
                dx, dz = np.cos(ang), np.sin(ang)
                u = (q[:, 0] - c[0]) * dx + (q[:, 2] - c[1]) * dz
                v = -(q[:, 0] - c[0]) * dz + (q[:, 2] - c[1]) * dx
                out -= 0.0018 * gauss(v, 0.014) * smoothstep(L, L * 0.6, np.abs(u)) * (q[:, 1] > TOP_Y - 0.02)
        return out
    return h


def build():
    part = C.organic(top_sdf, (-W / 2 - 0.15, 2.2, -D / 2 - 0.15), (W / 2 + 0.15, TOP_Y + 0.1, D / 2 + 0.15), 0.02, 4000, smooth=2)
    top = C.bake("TableTop", part, 512, wood_paint(top_sdf, (0.5, 8, 8), 70), height=wood_height((0.5, 8, 8), 70, True))
    part = C.organic(frame_sdf, (-W / 2 - 0.1, -0.02, -D / 2 - 0.1), (W / 2 + 0.1, UNDER + 0.05, D / 2 + 0.1), 0.018, 9000, smooth=2)
    frame = C.bake("TableFrame", part, 512, wood_paint(frame_sdf, (8, 0.6, 8), 80), height=wood_height((8, 0.6, 8), 80))
    return [top, frame]


PKL = os.path.join(C.OUT, "table_nodes.pkl")

if __name__ == "__main__":
    nodes = {nd["name"]: nd for nd in build()}
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))
