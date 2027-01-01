#!/usr/bin/env python3
"""The fork (game 009): a real dinner fork on a very long handle (Config: ForkLen 11.2, head 1.4 x 2.4, four even tines 0.14
wide and thick with 0.28 gaps, turning up 15 deg so a fork lying flat stands its tips 0.36 off the floor, taller than the table's RailGap).
Smooth, clean, polished silver with flowing curves and four even tines (owner: "the fork can look smoother"); a
rope-wound grip ending in a cork ball a flipper can hold. The head is hard-surface (008's hs.plate approach: a thick
2D outline on an S-curve profile with a dished palm); the neck is one flowing lathe swell from the shaft into it.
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


def _forklen():
    import re
    src = open(os.path.join(C.GAME, "src", "shared", "Config.luau")).read()
    m = re.search(r"\bForkLen\s*=\s*([\d.]+)", src)
    return float(m.group(1)) if m else 11.2


LEN = _forklen()          # Config.ForkLen: only the plain shaft changes length; the head and the grip never do
HEAD_L, HEAD_W = 2.4, 1.4
SILVER = C.rgb(226, 226, 222)      # polished silver, a touch warm
TINE_L = 1.05


TINE_W, TINE_GAP = 0.14, 0.28      # Config: 4 even tines 0.14 wide (and thick) with 0.28 gaps = 1.4


TIP_R, ROOT_R = 0.045, 0.1      # 0.14 wide at mid-length; each tine tapers in a clean straight line to a neat round point
TINE_C = [-0.7 + TINE_W / 2 + i * (TINE_W + TINE_GAP) for i in range(4)]


def head_outline():
    """The palm only (the tines are exact tapered capsules in sd2)."""
    from scipy.interpolate import PchipInterpolator
    from shapely.geometry import Polygon
    zs_k = [TINE_L + 0.1, 1.3, 1.55, 1.85, 2.1, 2.4]
    hw_k = [0.66, 0.66, 0.55, 0.3, 0.16, 0.14]
    f = PchipInterpolator(zs_k, hw_k)
    zs = np.linspace(TINE_L + 0.1, HEAD_L, 100)
    hw = f(zs)
    return Polygon(list(zip(hw, zs)) + list(zip(-hw[::-1], zs[::-1]))).buffer(0.04, join_style=1).buffer(-0.04, join_style=1)


def tine_sd(x, z):
    """Exact 2D distance to the four tapered tines (iq's uneven capsule), tip centre at z = TIP_R."""
    h = TINE_L + 0.25 - TIP_R
    bb = (TIP_R - ROOT_R) / h
    aa = np.sqrt(1 - bb * bb)
    out = np.full(len(x), 9.0)
    for c in TINE_C:
        px, py = np.abs(x - c), z - TIP_R
        k = -bb * px + aa * py
        d = np.where(k < 0, np.hypot(px, py) - TIP_R,
                     np.where(k > aa * h, np.hypot(px, py - h) - ROOT_R, aa * px + bb * py - TIP_R))
        out = np.minimum(out, d)
    return out


def head_y(x, z):
    from scipy.interpolate import PchipInterpolator
    y = PchipInterpolator([0, 0.25, 0.5, 0.8, 1.6, 2.0, 2.4], [0.29, 0.22, 0.14, 0.04, 0.0, 0.06, 0.18])
    dish = 0.05 * np.clip(x / 0.7, -1, 1) ** 2 * np.exp(-((z - 1.4) / 0.5) ** 2)
    return y(np.clip(z, 0, HEAD_L)) + dish


_SD2 = None


def _sd2_grid(res=0.003):
    """Signed 2D distance to the head outline on a fine grid (negative inside), from an exact rasterisation."""
    global _SD2
    if _SD2 is None:
        import shapely
        from scipy.ndimage import distance_transform_edt, gaussian_filter
        poly = head_outline()
        x0, z0, x1, z1 = poly.bounds
        x0, z0, x1, z1 = x0 - 0.2, z0 - 0.2, x1 + 0.2, z1 + 0.2
        xs, zs = np.arange(x0, x1, res), np.arange(z0, z1, res)
        X, Z = np.meshgrid(xs, zs, indexing="ij")
        inside = shapely.contains_xy(poly, X.ravel(), Z.ravel()).reshape(X.shape)
        sd = (distance_transform_edt(~inside) - distance_transform_edt(inside)) * res
        sd = gaussian_filter(sd, 3.0)          # the raster's stair steps would show in a polished rim
        _SD2 = (x0, z0, res, sd)
    return _SD2


def sd2(x, z):
    d = tine_sd(x, z)
    p = palm_sd(x, z)
    k = 0.11                                  # a round fillet where each tine meets the palm
    hh = np.clip(0.5 + 0.5 * (p - d) / k, 0, 1)
    return p * (1 - hh) + d * hh - k * hh * (1 - hh)


def palm_sd(x, z):
    x0, z0, res, g = _sd2_grid()
    fx = np.clip((x - x0) / res, 0, g.shape[0] - 1.001)
    fz = np.clip((z - z0) / res, 0, g.shape[1] - 1.001)
    i, j = fx.astype(int), fz.astype(int)
    u, v = fx - i, fz - j
    return (g[i, j] * (1 - u) * (1 - v) + g[i + 1, j] * u * (1 - v) + g[i, j + 1] * (1 - u) * v
            + g[i + 1, j + 1] * u * v)


def head_sdf(p):
    """The head as one smooth solid: the outline extruded along the S-curve profile with fully rounded edges."""
    p = np.asarray(p, np.float64)
    xo, yo, zo = p[:, 2], p[:, 1], LEN - p[:, 0]
    top = 0.07 + 0.03 * smoothstep(1.6, 2.4, zo)
    bot = 0.07 + 0.03 * smoothstep(1.6, 2.4, zo)
    yc = head_y(xo, zo) + (top - bot) / 2
    ht = (top + bot) / 2
    r = np.minimum(0.06, ht * 0.95)
    d2 = sd2(xo, zo)
    dy = np.abs(yo - yc) - ht
    qx, qy = d2 + r, dy + r
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    d = np.maximum(d, zo - 2.27)
    # the neck: one round tube that follows the head's own S-curve from the shaft and melts into the palm
    zc = np.clip(zo, 1.55, 3.2)
    t = np.clip((2.75 - zc) / 1.2, 0, 1)
    rt = 0.135 + 0.025 * np.sin(np.pi * np.clip(t / 0.55, 0, 1)) - 0.075 * smoothstep(0.45, 1.0, t)
    rt = rt - 0.038 * smoothstep(2.75, 3.15, zc)          # from the shaft's own radius, so the join is seamless
    ytube = np.where(zc > 2.4, 0.18, head_y(0.0, zc) + (top - bot) / 2 * smoothstep(2.4, 2.0, zc))
    tube = np.hypot(np.hypot(xo, yo - ytube), zo - zc) - rt
    k = 0.09
    h = np.clip(0.5 + 0.5 * (tube - d) / k, 0, 1)
    d = tube * (1 - h) + d * h - k * h * (1 - h)
    return d.astype(F32)


def build_head():
    part = C.organic(head_sdf, (LEN - HEAD_L - 0.85, -0.15, -0.85), (LEN + 0.1, 0.55, 0.85), 0.009, 4000, smooth=3)
    return C.bake_hi("Tines", part, 512, polished, head_sdf, reach=0.03)


def polished(p, n):
    return dict(col=np.tile(SILVER, (len(p), 1)), rough=np.full(len(p), 0.14), metal=1.0)


def neck_part():
    """The last plain stretch of shaft (the swell into the head belongs to the Tines mesh, so the join is seamless)."""
    import hs
    prof = [(0.0, LEN - 3.5), (0.1, LEN - 3.5), (0.1, LEN - 3.1), (0.0, LEN - 3.08)]
    part = hs.lathe(prof, n=28, crease=60)
    part = hs.transform(part, np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], np.float64), (0, 0.18, 0))
    part.n = C.K.vertex_normals(part.v, part.f) if part.n is None else part.n
    return part


def build():
    out = []
    gfn = lambda p: np.minimum(cork_sdf(p - V(0, 0.18, 0).astype(F32)), rope_sdf(p - V(0, 0.18, 0).astype(F32)))  # noqa: E731
    part = C.organic(gfn, (-0.1, -0.3, -0.45), (2.0, 0.65, 0.45), 0.011, 2400, smooth=2)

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
    out.append(C.bake_hi("Grip", part, 512, paint, gfn, reach=0.04))
    import hs
    prof = [(0.0, 1.9), (0.15, 1.9), (0.15, 2.0), (0.13, 2.1), (0.108, 2.22), (0.1, 2.4), (0.1, LEN - 3.45), (0.0, LEN - 3.43)]
    shaft = hs.lathe(prof, n=24, crease=60)
    shaft = hs.transform(shaft, np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], np.float64), (0, 0.18, 0))
    shaft.n = C.K.vertex_normals(shaft.v, shaft.f) if shaft.n is None else shaft.n

    out.append(C.bake("Shaft", shaft, 256, polished))
    out.append(C.bake("Neck", neck_part(), 128, polished))
    out.append(build_head())
    return out


PKL = os.path.join(C.OUT, "fork_nodes.pkl")

if __name__ == "__main__":
    nodes = {nd["name"]: nd for nd in build()}
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))
