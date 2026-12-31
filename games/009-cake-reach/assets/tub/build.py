#!/usr/bin/env python3
"""Mortimer's seat: a navy cast-iron clawfoot bathtub (game 009). Owner: world-builder.

FRAME = the shared seat frame: origin = tub centre on the floor, +Y up, the long axis along X (8 studs), the front
(Mortimer's belly side) at -Z, rim top y = 3.0 (Theme.Rig.SeatHeight). Footprint 8 x 4.4.

Nodes: Tub (enamel shell: navy outside, cream inside, rolled rim), Water (still teal with a clay meniscus ring around
Mortimer at rest), Foot (brass ball-and-claw, used 4 times: FootFR/FL/BR/BL transforms in out/tub.json),
Taps (brass, at the +X end), Towel (cream terry with navy stripes, over the back rim).

    python3 games/009-cake-reach/assets/tub/build.py [Tub Water Foot Taps Towel]
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T, V, F32, smoothstep, mix  # noqa: E402
import hs  # noqa: E402  (008 hard-surface helpers, by path)

A, B, E = 4.0, 2.1, 2.7          # rim half sizes (x, z) and superellipse exponent
NAVY, BRASS, PAPER = T["Navy"], T["Brass"], T["Paper"]
ENAMEL_IN = C.rgb(232, 226, 210)
WATER = T["Water"]

# profile (offset from the rim plan, y): outer wall up, rolled rim, inner wall down to the floor
PROFILE = [(-1.25, 0.72), (-1.0, 0.74), (-0.82, 0.8), (-0.62, 0.98), (-0.45, 1.3), (-0.3, 1.75), (-0.17, 2.25),
           (-0.07, 2.65), (0.02, 2.84), (0.1, 2.9), (0.155, 2.96), (0.17, 3.02), (0.15, 3.08), (0.09, 3.115),
           (0.02, 3.12), (-0.05, 3.09), (-0.1, 3.02), (-0.13, 2.92), (-0.2, 2.6), (-0.35, 2.0), (-0.52, 1.45),
           (-0.72, 1.1), (-0.92, 0.98), (-1.25, 0.94)]


def se_mult(e):
    return lambda th: (np.abs(np.cos(th)) ** e + np.abs(np.sin(th)) ** e) ** (-1 / e)


def build_tub():
    rng = np.random.default_rng(5)
    secs = []
    for o, y in PROFILE:
        ph = rng.uniform(0, 6.28, 3)
        base = se_mult(E)

        def shape(th, base=base, ph=ph):
            return base(th) * (1 + 0.004 * np.sin(3 * th + ph[0]) + 0.003 * np.sin(5 * th + ph[1]))
        secs.append((y, A + o, B + o, shape))
    part = hs.yup(hs.loft(secs, n=160, crease=None))
    part.n = C.K.vertex_normals(part.v, part.f)

    def paint(p, n):
        radial = p.copy()
        radial[:, 1] = 0
        radial[:, 0] /= A ** 2
        radial[:, 2] /= B ** 2
        out = np.einsum("ij,ij->i", n, radial) > 0
        top = p[:, 1] > 2.97
        col = np.where(out[:, None], NAVY, ENAMEL_IN)
        col = np.where((top & (n[:, 1] > 0.2))[:, None] | (top & ~out)[:, None], ENAMEL_IN, col)
        # hand-painted: slow brush streaks, a darker band toward the floor, chips on the rim
        v = sdf.fbm((p * [0.3, 4.0, 0.3]).astype(F32), 0.5, 3, 7).astype(np.float64)
        col = col * (1 + 0.05 * v)[:, None]
        col = col * (0.75 + 0.25 * smoothstep(0.7, 2.0, p[:, 1]))[:, None]
        chip = (sdf.cellular(p.astype(F32), 0.4, 9) < 0.08) & top & out
        col[chip] = C.rgb(40, 36, 40)
        return dict(col=col, rough=np.where(out, 0.32, 0.25) + 0.05 * v)

    def height(q):
        return 0.002 * sdf.fbm((q * [0.4, 5.0, 0.4]).astype(F32), 0.4, 3, 8).astype(np.float64)

    return C.bake("Tub", part, 1024, paint, height=height)


# ------------------------------------------------------------------ WATER
WATER_Y = 2.45


def water_plan(p, inset):
    a, b = A - inset, B - inset
    q = (np.abs(p[:, 0]) / a) ** E + (np.abs(p[:, 2]) / b) ** E
    return (q ** (1 / E) - 1) * min(a, b)


def water_sdf(p):
    d = np.maximum(water_plan(p, 0.36), np.abs(p[:, 1] - WATER_Y) - 0.04)
    from walrus import build as WB
    bd = WB.body_sdf(p)
    ring = np.hypot(np.maximum(bd, 0), (p[:, 1] - WATER_Y - 0.02) * 1.4) - 0.09
    ring = ring + 0.015 * sdf.fbm(p, 0.25, 2, 12)
    d = sdf.smin(d, ring, 0.06)
    return d


def build_water():
    part = C.organic(water_sdf, (-3.8, 2.2, -2.0), (3.8, 2.7, 2.0), 0.03, 5000, smooth=3)
    from walrus import build as WB

    def paint(p, n):
        bd = WB.body_sdf(p.astype(F32))
        ring = bd < 0.16
        col = np.tile(WATER * 0.62, (len(p), 1))
        col = mix(col, np.tile(WATER * 0.95, (len(p), 1)), smoothstep(0.6, 0.0, bd))
        col[ring] = mix(col[ring], np.tile(C.rgb(170, 200, 196), (ring.sum(), 1)), 0.6)
        return dict(col=col, rough=np.where(ring, 0.3, 0.06))

    def height(q):
        bd = WB.body_sdf(q.astype(F32)).astype(np.float64)
        rip = 0.006 * np.sin(bd * 18) * np.exp(-bd * 1.2)
        return rip + 0.002 * sdf.fbm(q.astype(F32), 0.3, 2, 14).astype(np.float64)

    return C.bake("Water", part, 512, paint, height=height)


# ------------------------------------------------------------------ FOOT (local: ball at origin floor, faces +X)
def foot_sdf(p):
    ball = sdf.sph(p, V(0, 0.22, 0).astype(F32), 0.22)
    d = ball
    for ang in (-50, 0, 50):
        R = C.rot((0, 1, 0), ang)
        pts = [V(0.05, 0.62, 0), V(0.22, 0.5, 0), V(0.27, 0.3, 0), V(0.2, 0.1, 0), V(0.1, 0.02, 0)]
        pts = [R @ q for q in pts]
        rads = [0.075, 0.07, 0.06, 0.045, 0.025]
        for i in range(len(pts) - 1):
            d = sdf.smin(d, sdf.cap(p, pts[i].astype(F32), pts[i + 1].astype(F32), rads[i], rads[i + 1]), 0.03)
    leg = sdf.cap(p, V(0.0, 0.5, 0).astype(F32), V(-0.12, 0.9, 0).astype(F32), 0.13, 0.17)
    d = sdf.smin(d, leg, 0.08)
    # scalloped bracket that meets the tub's belly
    br = sdf.ell(p, V(-0.2, 0.95, 0).astype(F32), V(0.18, 0.2, 0.32).astype(F32))
    d = sdf.smin(d, br, 0.08)
    d = d + 0.008 * np.sin(np.arctan2(p[:, 2], p[:, 0] + 0.2) * 6) * smoothstep(0.75, 0.95, p[:, 1])
    return d + 0.004 * sdf.fbm(p, 0.1, 2, 20)


FEET = {}
for nm, sx, sz in (("FootFR", 1, -1), ("FootFL", -1, -1), ("FootBR", 1, 1), ("FootBL", -1, 1)):
    yaw = np.degrees(np.arctan2(-sz * 0.6, sx * 1.0))
    FEET[nm] = dict(pos=[2.75 * sx, 0.0, 1.05 * sz], yaw=float(yaw))


def brass_paint(fn, scale=1.0):
    def paint(p, n):
        col = np.tile(BRASS, (len(p), 1))
        occ = C.ao(fn, p, n, (0.02 * scale, 0.05 * scale, 0.1 * scale))
        col *= (0.45 + 0.55 * occ)[:, None]
        v = sdf.fbm(p.astype(F32), 0.15 * scale, 3, 22).astype(np.float64)
        tarnish = smoothstep(0.75, 0.4, occ)
        col = mix(col, col * C.rgb(90, 80, 60) / BRASS, tarnish * 0.5)
        return dict(col=col * (1 + 0.06 * v)[:, None], rough=0.34 + 0.12 * v + 0.25 * tarnish, metal=1.0)
    return paint


def build_foot():
    part = C.organic(foot_sdf, (-0.5, -0.05, -0.5), (0.5, 1.25, 0.5), 0.012, 2500, smooth=3)
    return C.bake("Foot", part, 256, brass_paint(foot_sdf, 0.5),
                  height=lambda q: 0.002 * sdf.fbm(q.astype(F32), 0.05, 2, 24).astype(np.float64))


# ------------------------------------------------------------------ TAPS (+X end)
TX = 3.72


def taps_sdf(p):
    d = None
    for z in (-0.42, 0.42):
        post = sdf.cap(p, V(TX, 3.05, z).astype(F32), V(TX, 3.55, z).astype(F32), 0.07, 0.06)
        base = sdf.ell(p, V(TX, 3.1, z).astype(F32), V(0.15, 0.06, 0.15).astype(F32))
        cup = sdf.ell(p, V(TX, 3.6, z).astype(F32), V(0.11, 0.08, 0.11).astype(F32))
        cross = np.minimum(sdf.cap(p, V(TX - 0.2, 3.7, z).astype(F32), V(TX + 0.2, 3.7, z).astype(F32), 0.035),
                           sdf.cap(p, V(TX, 3.7, z - 0.2).astype(F32), V(TX, 3.7, z + 0.2).astype(F32), 0.035))
        knobs = np.min(np.stack([sdf.sph(p, V(TX + a, 3.7, z + b).astype(F32), 0.055)
                                 for a, b in ((0.2, 0), (-0.2, 0), (0, 0.2), (0, -0.2))]), 0)
        t = sdf.smin(sdf.smin(post, base, 0.05), cup, 0.04)
        t = np.minimum(t, sdf.smin(cross, knobs, 0.02))
        t = np.minimum(t, sdf.cap(p, V(TX, 3.62, z).astype(F32), V(TX, 3.72, z).astype(F32), 0.03))
        d = t if d is None else np.minimum(d, t)
    # the spout: a goose neck between the taps, curling over the rim into the tub
    pts = [V(TX + 0.02, 3.05, 0), V(TX + 0.02, 3.5, 0), V(TX - 0.12, 3.75, 0), V(TX - 0.42, 3.72, 0), V(TX - 0.6, 3.5, 0)]
    rads = [0.1, 0.085, 0.08, 0.075, 0.08]
    for i in range(len(pts) - 1):
        d = sdf.smin(d, sdf.cap(p, pts[i].astype(F32), pts[i + 1].astype(F32), rads[i], rads[i + 1]), 0.04)
    d = sdf.smax(d, -sdf.cap(p, V(TX - 0.6, 3.6, 0).astype(F32), V(TX - 0.62, 3.3, 0).astype(F32), 0.045), 0.01)
    d = sdf.smin(d, sdf.cap(p, V(TX - 0.0, 3.05, -0.45).astype(F32), V(TX, 3.05, 0.45).astype(F32), 0.06), 0.05)
    return d


def build_taps():
    part = C.organic(taps_sdf, (TX - 0.9, 2.9, -0.75), (TX + 0.4, 3.9, 0.75), 0.012, 4000, smooth=2)
    return C.bake("Taps", part, 256, brass_paint(taps_sdf, 0.4))


# ------------------------------------------------------------------ TOWEL (over the back rim, x -3.2 .. -1.6)
TOWEL_CURVE = [(1.72, 2.35), (1.83, 2.85), (1.95, 3.12), (2.12, 3.22), (2.3, 3.08), (2.36, 2.7), (2.34, 2.2),
               (2.36, 1.75)]


def towel_sdf(p):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    cx = -2.35 + 0.08 * np.sin(y * 2.0)
    pts = np.array(TOWEL_CURVE)
    d2 = np.full(len(p), 9.0)
    for i in range(len(pts) - 1):
        (az, ay), (bz, by) = pts[i], pts[i + 1]
        dz, dy = bz - az, by - ay
        t = np.clip(((z - az) * dz + (y - ay) * dy) / (dz * dz + dy * dy), 0, 1)
        d2 = np.minimum(d2, np.hypot(z - az - t * dz, y - ay - t * dy))
    fold = 0.05 * np.sin(x * 5.0 + y * 1.5) * smoothstep(3.0, 2.0, y)
    sheet = d2 + fold * 0 - 0.05
    hem = 1.75 + 0.1 * np.sin(x * 4.0)
    halfw = 0.72 + 0.06 * smoothstep(3.0, 1.8, y)
    d = np.maximum(sheet, np.abs(x - cx) - halfw)
    d = np.maximum(d, hem - y)
    d = d - 0.02 + 0.03 * np.sin((x - cx) * 6.0) * smoothstep(2.9, 2.0, y) * (z > 2.2)
    return d


def build_towel():
    part = C.organic(towel_sdf, (-3.4, 1.55, 1.5), (-1.3, 3.4, 2.6), 0.018, 3500, smooth=3)

    def paint(p, n):
        col = np.tile(PAPER * 0.97, (len(p), 1))
        cx = -2.35 + 0.08 * np.sin(p[:, 1] * 2.0)
        u = np.abs(p[:, 0] - cx)
        stripe = ((u > 0.45) & (u < 0.55)) | ((u > 0.33) & (u < 0.37))
        col[stripe] = NAVY * 1.2
        occ = C.ao(towel_sdf, p, n, (0.03, 0.08, 0.16))
        col *= (0.5 + 0.5 * occ)[:, None]
        col *= (1 + 0.06 * sdf.fbm(p.astype(F32), 0.04, 2, 30))[:, None]
        return dict(col=col, rough=0.95)

    def height(q):
        c = sdf.cellular(q.astype(F32), 0.025, 31).astype(np.float64)
        return 0.006 * (1 - smoothstep(0.1, 0.5, c))

    return C.bake("Towel", part, 512, paint, height=height)


BUILDERS = {"Tub": build_tub, "Water": build_water, "Foot": build_foot, "Taps": build_taps, "Towel": build_towel}
PKL = os.path.join(C.OUT, "tub_nodes.pkl")


def main(which):
    nodes = pickle.load(open(PKL, "rb")) if os.path.exists(PKL) else {}
    for k in which or BUILDERS:
        print(k, flush=True)
        nd = BUILDERS[k]()
        nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
