#!/usr/bin/env python3
"""Mortimer's seat: a big, creaky, handmade wooden captain's chair with a worn cushion (game 009).
Owner: world-builder.

FRAME = WORLD (floor y = 0), the chair centre at the origin, Mortimer faces -Z (the game turns the model to face -X).
Config: ChairSeatY 2.1 (cushion top where he sits), ChairArmY 3.2, ChairBackY 6.0. Width and depth are sized for
Mortimer's 6.4-stud belly: 7.4 x 5.4 outside (REQUEST for engineer: ChairW 7.4, ChairD 5.4).
A comb-back windsor: turned splayed legs with H stretchers, a D-shaped seat board, a horseshoe arm bow on spindles,
tall back spindles up to a carved comb. Slightly crooked on purpose (seeded jitter).

Nodes: ChairLegs, ChairSeat, Cushion, ChairArms, ChairBack.
SDFs for the clip tests and for squashing the belly: seat_sdf, arms_sdf, chair_sdf (world frame).

    python3 games/009-cake-reach/assets/chair/build.py [names]
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, V, F32, smoothstep, mix  # noqa: E402

SEAT_Y = 2.1
BOARD = (1.72, 1.95)
ARM_Y = 3.06            # arm bow centreline (top = 3.2)
BACK_Y = 6.0
HX, FZ, BZ = 3.65, -2.6, 2.55     # seat half width, front z, back z (ellipse)
OAK = C.rgb(98, 66, 44)
OAK_WORN = C.rgb(158, 116, 76)
CUSHION = C.rgb(72, 108, 100)
RNG = np.random.default_rng(9)


def gauss(x, w):
    return np.exp(-(x / w) ** 2)


def plan(x, z, inset=0.0):
    a, fz, b = HX - inset, FZ + inset, BZ - inset
    r = 0.7
    qx, qz = np.abs(x) - (a - r), (-z) - (-fz - r)
    rect = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - r
    ell = (np.hypot(x / a, z / b) - 1) * b
    return np.where(z < 0, rect, ell)


def slab(d2, y, y0, y1, r=0.05):
    dy = np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2 + r
    dd = d2 + r
    return np.hypot(np.maximum(dd, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dd, dy), 0) - r


def board_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    dish = 0.05 * np.clip(1 - (x / 3.0) ** 2 - (z / 2.2) ** 2, 0, 1)
    return slab(plan(x, z), y + dish, BOARD[0], BOARD[1], 0.07) + 0.004 * sdf.fbm(p, 0.4, 2, 3)


# where Mortimer's bottom presses the cushion flat (an ellipse in x, z); outside it the cushion puffs up
FOOT = (0.0, 0.25, 2.35, 1.55)


def cushion_top(x, z):
    fx, fz, a, b = FOOT
    out = (np.hypot((x - fx) / a, (z - fz) / b) - 1) * b
    top = SEAT_Y + 0.14 * smoothstep(0.0, 0.7, out)
    edge = plan(x, z, 0.32)
    return top - 0.13 * smoothstep(-0.45, 0.0, edge)


def cushion_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    d2 = plan(x, z, 0.32)
    top = cushion_top(x, z)
    d = np.maximum(d2, np.maximum(BOARD[1] - y, y - top))
    return d + 0.006 * sdf.fbm(p, 0.3, 2, 5)


def seat_sdf(p):
    return np.minimum(board_sdf(p), cushion_sdf(p))


def turned(p, a, b, r_fn):
    """A turned spindle from a to b: radius r_fn(t), t = 0 at a."""
    a, b = np.asarray(a, np.float64), np.asarray(b, np.float64)
    ba = b - a
    L2 = ba @ ba
    pa = p.astype(np.float64) - a
    t = np.clip(pa @ ba / L2, 0, 1)
    d = np.linalg.norm(pa - t[:, None] * ba[None], axis=1) - r_fn(t)
    return d


def leg_r(t):
    return 0.15 + 0.045 * gauss(t - 0.22, 0.07) + 0.035 * gauss(t - 0.68, 0.08) - 0.025 * gauss(t - 0.45, 0.12) \
        + 0.02 * smoothstep(0.9, 1.0, t)


def spindle_r(t):
    return 0.065 + 0.025 * gauss(t - 0.35, 0.18) - 0.012 * gauss(t - 0.8, 0.1)


LEGS = []
for sx in (1, -1):
    for z0, z1 in ((-2.35, -2.0), (2.25, 1.85)):
        j = RNG.normal(0, 0.03, 2)
        LEGS.append((V(sx * 3.25 + j[0], 0.0, z0 + j[1]), V(sx * 2.85, BOARD[0] + 0.05, z1)))


def legs_sdf(p):
    d = np.full(len(p), 9.0)
    for a, b in LEGS:
        d = np.minimum(d, turned(p, a, b, leg_r))
    yS = 0.75
    pts = []
    for a, b in LEGS:
        t = yS / b[1]
        pts.append(a + (b - a) * t)
    fl, bl, fr, br = pts[2], pts[3], pts[0], pts[1]
    for a, b in ((fl, bl), (fr, br)):
        d = sdf.smin(d, turned(p, a, b, lambda t: 0.085 + 0.03 * gauss(t - 0.5, 0.15)), 0.05)
    ml, mr = (fl + bl) / 2, (fr + br) / 2
    d = sdf.smin(d, turned(p, ml, mr, lambda t: 0.08 + 0.03 * gauss(t - 0.5, 0.12)), 0.05)
    return d + 0.004 * sdf.fbm(p, 0.3, 2, 7)


def bow_curve(n=60):
    side = [(-3.42, -2.15), (-3.48, -1.2), (-3.5, -0.3)]
    t = np.linspace(np.pi, 0, n)
    back = [(3.5 * np.cos(a), -0.3 + 2.68 * np.sin(a)) for a in t]
    return np.array(side + back + [(3.48, -1.2), (3.42, -2.15)])


BOW = bow_curve()


def dist2_poly(x, z, pts):
    d = np.full(len(x), 9.0)
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * dx, z - az - t * dz))
    return d


SIDE_SPINDLES = []
for sx in (1, -1):
    for z in (-1.15, -0.25):
        SIDE_SPINDLES.append((V(sx * 3.4, BOARD[1] - 0.05, z), V(sx * 3.49 + RNG.normal(0, 0.03), ARM_Y, z + RNG.normal(0, 0.04))))
    a = np.radians(90 + sx * 58)
    SIDE_SPINDLES.append((V(3.25 * np.cos(a), BOARD[1] - 0.05, -0.3 + 2.4 * np.sin(a)),
                          V(3.5 * np.cos(a), ARM_Y, -0.3 + 2.68 * np.sin(a))))
POSTS = [(V(sx * 3.36, BOARD[1] - 0.05, -2.05), V(sx * 3.42, ARM_Y - 0.05, -2.12)) for sx in (1, -1)]


def arms_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    d2 = dist2_poly(x, z, BOW)
    yc = ARM_Y + 0.05 * smoothstep(-0.5, 2.0, z) + 0.015 * np.sin(x * 1.7)
    d = (np.hypot(d2 / 0.27, (y - yc) / 0.14) - 1) * 0.14
    for sx in (1, -1):   # scrolled hand holds
        d = sdf.smin(d, sdf.ell(p, V(sx * 3.42, ARM_Y - 0.02, -2.22).astype(F32), V(0.3, 0.17, 0.3).astype(F32)), 0.1)
    for a, b in SIDE_SPINDLES:
        d = sdf.smin(d, turned(p, a, b, spindle_r), 0.03)
    for a, b in POSTS:
        d = sdf.smin(d, turned(p, a, b, lambda t: 0.12 + 0.04 * gauss(t - 0.3, 0.12) + 0.03 * gauss(t - 0.75, 0.08)), 0.04)
    return d + 0.004 * sdf.fbm(p, 0.3, 2, 11)


BACK_SPINDLES = []
for i, x0 in enumerate((-1.7, -0.85, 0.0, 0.85, 1.7)):
    zb = -0.3 + 2.68 * np.sqrt(max(1 - (x0 / 3.5) ** 2, 0))
    BACK_SPINDLES.append((V(x0 * 0.9, BOARD[1] - 0.05, zb - 0.18), V(x0 * 1.15 + RNG.normal(0, 0.04), BACK_Y - 0.25,
                                                                      zb + 0.5 + RNG.normal(0, 0.03))))


def comb_z(x):
    return -0.3 + 2.68 * np.sqrt(np.clip(1 - (x / 3.5) ** 2, 0, 1)) + 0.5


def back_sdf(p):
    x, y, z = (p[:, i].astype(np.float64) for i in range(3))
    d = np.full(len(p), 9.0)
    for a, b in BACK_SPINDLES:
        d = np.minimum(d, turned(p, a, b, lambda t: 0.06 + 0.02 * gauss(t - 0.25, 0.15) + 0.012 * gauss(t - 0.7, 0.1)))
    # the comb: a curved board with carved ears and a scalloped top
    top = BACK_Y - 0.06 * np.cos(x * 2.2) ** 2 + 0.12 * smoothstep(1.6, 2.25, np.abs(x))
    zc = comb_z(x * 0.95)
    comb = np.maximum(np.abs(z - zc) - 0.11, np.maximum(BACK_Y - 0.55 - y, y - top))
    comb = np.maximum(comb, np.abs(x) - 2.35)
    d = sdf.smin(d, comb - 0.02, 0.05)
    return d + 0.004 * sdf.fbm(p, 0.3, 2, 13)


def chair_sdf(p):
    return np.minimum(np.minimum(np.minimum(seat_sdf(p), legs_sdf(p)), arms_sdf(p)), back_sdf(p))


# ------------------------------------------------------------------ paint
def wood_paint(fn, grain=(1, 8, 1), seed=0):
    g = np.asarray(grain, np.float64)

    def paint(p, n):
        q = p * g
        gr = sdf.fbm(q.astype(F32), 0.6, 3, seed).astype(np.float64)
        col = np.tile(OAK, (len(p), 1)) * (1 + 0.18 * gr)[:, None]
        occ = C.ao(fn, p, n, (0.03, 0.08, 0.16))
        wear = np.clip(smoothstep(0.3, 0.95, n[:, 1]) * 0.5 + (1 - occ) * -1.0 + smoothstep(0.85, 1.0, occ) * 0.25, 0, 1)
        wear *= smoothstep(-0.3, 0.4, sdf.fbm(p.astype(F32), 0.35, 2, seed + 3).astype(np.float64))
        col = mix(col, np.tile(OAK_WORN, (len(p), 1)), wear * 0.7)
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=0.62 - 0.22 * wear)
    return paint


def wood_height(grain, seed):
    g = np.asarray(grain, np.float64)

    def h(q):
        a = np.abs(sdf.vnoise((q * g).astype(F32), 0.25, seed + 5).astype(np.float64))
        return -0.004 * (1 - smoothstep(0.0, 0.15, a)) + 0.002 * sdf.fbm(q.astype(F32), 0.08, 2, seed + 6)
    return h


def build(name):
    if name == "ChairLegs":
        part = C.organic(legs_sdf, (-3.7, -0.05, -2.7), (3.7, 1.9, 2.6), 0.025, 7000, smooth=2)
        return C.bake(name, part, 512, wood_paint(legs_sdf, (8, 0.6, 8), 20), height=wood_height((8, 0.6, 8), 20))
    if name == "ChairSeat":
        part = C.organic(board_sdf, (-3.85, 1.6, -2.8), (3.85, 2.05, 2.75), 0.025, 4000, smooth=2)
        return C.bake(name, part, 512, wood_paint(board_sdf, (0.6, 8, 8), 30), height=wood_height((0.6, 8, 8), 30))
    if name == "Cushion":
        part = C.organic(cushion_sdf, (-3.5, 1.9, -2.4), (3.5, 2.35, 2.4), 0.025, 5000, smooth=3)

        def paint(p, n):
            col = np.tile(CUSHION, (len(p), 1)) * (1 + 0.06 * sdf.fbm(p.astype(F32), 0.3, 3, 40))[:, None]
            worn = smoothstep(0.6, -0.3, np.hypot((p[:, 0]) / 2.3, (p[:, 2] - 0.25) / 1.5) - 0.6)
            col = mix(col, col * C.rgb(220, 214, 190) / CUSHION * 0.55, worn * 0.35)
            edge = np.abs(plan(p[:, 0], p[:, 2], 0.32)) < 0.04
            col[edge] *= 0.7
            occ = C.ao(cushion_sdf, p, n, (0.03, 0.08, 0.16))
            col *= (0.55 + 0.45 * occ)[:, None]
            return dict(col=col, rough=0.95)

        def h(q):
            th = np.arctan2(q[:, 2], q[:, 0])
            return 0.003 * np.sin(q[:, 0] * 60) * np.sin(q[:, 2] * 60) + 0.002 * np.sin(th * 3)
        return C.bake(name, part, 512, paint, height=h)
    if name == "ChairArms":
        part = C.organic(arms_sdf, (-3.95, 1.8, -2.65), (3.95, 3.35, 2.65), 0.02, 9000, smooth=2)
        return C.bake(name, part, 512, wood_paint(arms_sdf, (2, 8, 2), 50), height=wood_height((2, 8, 2), 50))
    if name == "ChairBack":
        part = C.organic(back_sdf, (-2.6, 1.8, 1.2), (2.6, 6.2, 3.4), 0.02, 7000, smooth=2)
        return C.bake(name, part, 512, wood_paint(back_sdf, (8, 0.6, 8), 60), height=wood_height((8, 0.6, 8), 60))
    raise KeyError(name)


NAMES = ["ChairLegs", "ChairSeat", "Cushion", "ChairArms", "ChairBack"]
PKL = os.path.join(C.OUT, "chair_nodes.pkl")


def main(which):
    nodes = pickle.load(open(PKL, "rb")) if os.path.exists(PKL) else {}
    for k in which or NAMES:
        print(k, flush=True)
        nodes[k] = build(k)
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
