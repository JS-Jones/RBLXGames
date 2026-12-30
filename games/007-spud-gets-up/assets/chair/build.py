#!/usr/bin/env python3
"""The wheelie chair (game 007): a plump office chair whose casters are wrapped by roots (the wheels never roll).
Owner: world-builder.

FRAME = the RIG frame (see assets/spud/build.py): origin = centre of mass = fork pivot, +Y up, front = -Z, studs.
The floor is y = -2.05 (the sim's wheel circles: (+-1.0, -1.55) r 0.5, so the drawn casters touch y -2.05 and the two
side casters sit at x = +-1.0 like the colliders).

Nodes: Seat, Back (tinted: shading-only alpha, MeshPart.Color = the chair skin, default Theme Plum), Arms, Lift, Base,
Casters, Roots, GoldRim (rebirth repeats, hidden by default), Flower (rebirth perk, hidden by default).

    python3 games/007-spud-gets-up/assets/chair/build.py
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T  # noqa: E402

V = lambda *a: np.array(a, np.float64)  # noqa: E731
F32 = np.float32
FLOOR = -2.05
WHEEL_R = 0.27
WHEEL_Y = FLOOR + WHEEL_R
LEG_Y = -1.42
HUB = V(0, -1.38, 0.1)
SEAT_C, SEAT_B = V(0, -0.75, 0.08), V(1.66, 0.28, 1.52)
BACK_TILT = 8.0
BACK_C = V(0, 1.02, 1.42)
R_BASE = 1.05
CASTERS = [V(R_BASE * np.sin(np.radians(a)), WHEEL_Y, HUB[2] - R_BASE * np.cos(np.radians(a))) for a in (0, 72, 144, 216, 288)]
STEEL = T["ForkSteel"]
RUBBER = T["Ink"] * 1.15
PAD = C.rgb(84, 54, 84)
ROOT = T["RootBrown"]


def seat_sdf(p):
    d = sdf.rbox(p, SEAT_C, SEAT_B, 0.27)
    # puffy top: a gentle dome plus a soft dip where Spud sits
    d = d - 0.06 * np.clip(1 - ((p[:, 0] / 1.6) ** 2 + ((p[:, 2] - 0.08) / 1.45) ** 2), 0, 1)
    return d


def back_sdf(p):
    R = sdf.rot((1, 0, 0), -BACK_TILT)
    q = (p - BACK_C.astype(F32)) @ R
    d = sdf.rbox(q, (0, -0.1, 0), (1.62, 1.25, 0.24), 0.24)
    d = sdf.smin(d, sdf.ell(q, (0, 0.95, 0), (1.62, 0.65, 0.24)), 0.25)   # arched top
    stem = sdf.cap(p, V(0, -0.95, 0.95), V(0, -0.2, 1.38), 0.12)
    return np.minimum(d, stem)


def arms_sdf(p):
    d = None
    for s in (-1, 1):
        post = sdf.cap(p, V(s * 1.5, -0.8, 0.35), V(s * 1.58, 0.12, 0.3), 0.1)
        pad = sdf.rbox(p, (s * 1.6, 0.24, 0.15), (0.2, 0.11, 0.72), 0.1)
        e = sdf.smin(post, pad, 0.08)
        d = e if d is None else np.minimum(d, e)
    return d


def lift_sdf(p):
    gas = sdf.cyl(p, HUB + V(0, 0.1, 0), V(0, -1.0, 0.1), 0.15)
    bell = sdf.cyl(p, HUB + V(0, 0.12, 0), HUB + V(0, 0.3, 0), 0.21) - 0.02
    plate = sdf.rbox(p, (0, -1.05, 0.1), (0.55, 0.05, 0.5), 0.04)
    return np.minimum(np.minimum(gas, bell), plate)


def base_sdf(p):
    d = sdf.cyl(p, HUB + V(0, -0.1, 0), HUB + V(0, 0.12, 0), 0.27) - 0.03
    for c in CASTERS:
        end = V(c[0], LEG_Y, c[2])
        leg = sdf.cap(p, HUB, end, 0.13, 0.1)
        stem = sdf.cap(p, end, end + V(0, -0.12, 0), 0.08)
        d = sdf.smin(d, np.minimum(leg, stem), 0.06)
    return d


def wheel_axes():
    out = []
    for c in CASTERS:
        radial = V(c[0], 0, c[2] - HUB[2])
        radial /= max(np.linalg.norm(radial), 1e-6)
        out.append(np.cross(radial, V(0, 1, 0)))    # axle: tangent to the base ring
    return out


def casters_sdf(p):
    d = None
    for c, ax in zip(CASTERS, wheel_axes()):
        a, b = c - ax * 0.1, c + ax * 0.1
        w = sdf.cyl(p, a, b, WHEEL_R - 0.06) - 0.06
        hood = sdf.rbox(p, c + V(0, 0.2, 0), (0.12, 0.08, 0.12), 0.05)
        e = np.minimum(w, hood)
        d = e if d is None else np.minimum(d, e)
    return d


def root_paths():
    """Root centre lines: two spirals round the gas lift, one branch per caster wrapping over and through the wheel
    and curling out on the floor, plus two short curls over the seat's front edge from under Spud."""
    rng = np.random.default_rng(7)
    paths = []
    for k, c in enumerate(CASTERS):
        ax = wheel_axes()[k]
        radial = V(c[0], 0, c[2] - HUB[2])
        radial /= max(np.linalg.norm(radial), 1e-6)
        a0 = np.radians(k * 72 + 20)
        top = [V(0.2 * np.sin(a0), -1.1, HUB[2] + 0.2 * -np.cos(a0)), V(0.24 * np.sin(a0 + 1.2), -1.25, HUB[2] - 0.24 * np.cos(a0 + 1.2))]
        mid = HUB * 0 + V(c[0] * 0.55, LEG_Y + 0.12, HUB[2] + (c[2] - HUB[2]) * 0.55)
        over = c + V(0, WHEEL_R + 0.06, 0) - radial * 0.05
        front = c + radial * (WHEEL_R + 0.05) + V(0, 0.05, 0)
        through = c + ax * 0.0 - V(0, WHEEL_R * 0.4, 0) + radial * 0.02
        floor1 = c + radial * 0.45 + V(0, FLOOR - c[1] + 0.06, 0) + ax * (0.15 if k % 2 else -0.15)
        tip = c + radial * (0.8 + 0.2 * rng.random()) + V(0, FLOOR - c[1] + 0.04, 0) + ax * 0.25
        curl = tip + ax * 0.12 + radial * 0.08 + V(0, 0.08, 0)
        paths.append(([*top, mid, over, front, through, floor1, tip, curl], (0.09, 0.03)))
    for s in (-1, 1):
        paths.append(([V(s * 0.32, -0.47, -1.15), V(s * 0.38, -0.5, -1.56), V(s * 0.42, -0.82, -1.64),
                       V(s * 0.36, -1.06, -1.52), V(s * 0.26, -1.0, -1.4)], (0.075, 0.03)))
    return paths


def roots_sdf(p):
    d = None
    for pts, (r0, r1) in root_paths():
        pts = C.K.catmull(np.asarray(pts), 28)
        n = len(pts)
        for i in range(n - 1):
            t0, t1 = i / (n - 1), (i + 1) / (n - 1)
            e = sdf.cap(p, pts[i], pts[i + 1], r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1)
            d = e if d is None else sdf.smin(d, e, 0.02)
    return d


def flower_sdf(p):
    b = V(-1.3, 2.25, 1.55)
    top = V(-1.55, 3.0, 1.45)
    st = sdf.cap(p, b, b + V(-0.05, 0.4, 0), 0.06, 0.05)
    st = sdf.smin(st, sdf.cap(p, b + V(-0.05, 0.4, 0), top, 0.05, 0.04), 0.03)
    lf = sdf.mus(p, b + V(-0.04, 0.3, 0), b + V(0.35, 0.55, -0.05), 0.035, 0.12, up=(0, 1, 0))
    d = sdf.smin(st, lf, 0.03)
    for i in range(5):
        a = np.radians(90 + i * 72)
        tip = top + V(np.cos(a) * 0.32, np.sin(a) * 0.32, -0.05)
        d = np.minimum(d, sdf.mus(p, top, tip, 0.035, 0.13, up=(0, 0, 1)))
    d = np.minimum(d, sdf.sph(p, top + V(0, 0, -0.08), 0.09))
    return d


def goldrim_sdf(p):
    ring = np.abs(sdf.rbox(p, SEAT_C, SEAT_B + 0.015, 0.285)) - 0.04
    band = np.abs(p[:, 1] - (SEAT_C[1] + SEAT_B[1] - 0.06)) - 0.05
    return np.maximum(ring, band)


# ------------------------------------------------------------------ painters
def fabric_k(fn, quilt=True):
    def k(p, n, m):
        occ = C.ao_sdf(fn, p, n, (0.05, 0.14, 0.3))
        kk = (1 - (1 - occ) * 0.45) * (0.9 + 0.14 * np.clip(n[:, 1], -1, 1))
        weave = 0.035 * (np.sin(p[:, 0] * 60) * np.sin(p[:, 2] * 60 + p[:, 1] * 60))
        kk = kk * (1 + weave)
        # piping: a darker cord with a light top edge where the curved rim meets the flat faces
        rim = np.abs(np.abs(n[:, 1]) - 0.55) < 0.12
        kk = np.where(rim, kk * 0.8, kk)
        if quilt:
            # diamond quilting stitches with button tufts on the big faces
            u = p[:, 0] + p[:, 2] * (np.abs(n[:, 1]) > 0.6) + p[:, 1] * (np.abs(n[:, 1]) <= 0.6)
            v = p[:, 0] - (p[:, 2] * (np.abs(n[:, 1]) > 0.6) + p[:, 1] * (np.abs(n[:, 1]) <= 0.6))
            fu, fv = (u / 0.9) % 1, (v / 0.9) % 1
            stitch = ((np.minimum(fu, 1 - fu) < 0.02) | (np.minimum(fv, 1 - fv) < 0.02))
            dash = (np.sin((u + v) * 40) > 0)
            kk = np.where(stitch & dash, kk * 0.78, kk)
            btn = np.hypot(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv)) < 0.05
            kk = np.where(btn, kk * 0.7, kk)
        return kk
    return k


def steel_paint(fn, base=STEEL):
    def paint(p, n, m):
        occ = C.ao_sdf(fn, p, n, (0.04, 0.1, 0.2))
        col = np.tile(base, (len(p), 1)) * (1 - (1 - occ) * 0.45)[:, None]
        col = col * (0.82 + 0.22 * np.clip(n[:, 1], -1, 1))[:, None]
        hl = np.clip((n[:, 1] - 0.55) / 0.3, 0, 1) * 0.25
        col = col + hl[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))
    return paint


def arms_paint(p, n, m):
    col = np.where((p[:, 1] > 0.1)[:, None], PAD[None], STEEL[None])
    occ = C.ao_sdf(arms_sdf, p, n, (0.04, 0.1, 0.2))
    col = col * (1 - (1 - occ) * 0.4)[:, None] * (0.85 + 0.2 * np.clip(n[:, 1], -1, 1))[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


def casters_paint(p, n, m):
    col = np.tile(RUBBER, (len(p), 1))
    # steel hub caps on the wheel faces, steel hoods
    out = np.zeros(len(p), bool)
    for c, ax in zip(CASTERS, wheel_axes()):
        q = p - c
        side = np.abs(q @ ax) > 0.08
        rr = np.linalg.norm(q - np.outer(q @ ax, ax), axis=1)
        out |= side & (rr < 0.13)
        out |= q[:, 1] > WHEEL_R + 0.05
    col[out] = STEEL
    col = col * (0.85 + 0.25 * np.clip(n[:, 1], -1, 1))[:, None]
    tread = (~out) & (np.sin(np.arctan2(p[:, 1] - WHEEL_Y, p[:, 0]) * 30) > 0.7)
    col[tread] *= 0.8
    return np.clip(col, 0, 1), np.ones(len(p))


def roots_paint(p, n, m):
    col = np.tile(ROOT, (len(p), 1))
    bark = sdf.fbm(p.astype(F32) * np.array([3, 1, 3], F32), 0.25, 3, 51).astype(np.float64)
    col = col * (1 + 0.18 * bark)[:, None]
    spiral = np.sin((p[:, 0] + p[:, 2]) * 25 + p[:, 1] * 18) > 0.75
    col[spiral] *= 0.75
    occ = C.ao_sdf(roots_sdf, p, n, (0.03, 0.08, 0.15))
    col = col * (1 - (1 - occ) * 0.4)[:, None] * (0.85 + 0.2 * np.clip(n[:, 1], -1, 1))[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


def flower_paint(p, n, m):
    top = V(-1.55, 3.0, 1.45)
    d = np.linalg.norm(p - top, axis=1)
    col = np.tile(T["LeafGreen"], (len(p), 1))
    pet = (d < 0.5) & (p[:, 1] > 2.55)
    col[pet] = T["MumLilac"] * (0.9 + 0.2 * np.clip(d[pet] / 0.4, 0, 1))[:, None]
    col[d < 0.13] = T["FlowerYolk"]
    return np.clip(col, 0, 1), np.ones(len(p))


def build():
    nodes = [
        C.node("Seat", seat_sdf, (-2.0, -1.15, -1.6), (2.0, -0.3, 1.75), 0.03, 900, 512, C.tinted(fabric_k(seat_sdf))),
        C.node("Back", back_sdf, (-1.95, -1.1, 0.7), (1.95, 2.85, 2.1), 0.03, 1000, 512, C.tinted(fabric_k(back_sdf))),
        C.node("Arms", arms_sdf, (-1.9, -0.95, -0.7), (1.9, 0.45, 1.0), 0.02, 500, 128, arms_paint),
        C.node("Lift", lift_sdf, (-0.7, -1.6, -0.5), (0.7, -0.95, 0.7), 0.015, 400, 128, steel_paint(lift_sdf)),
        C.node("Base", base_sdf, (-1.4, -1.75, -1.2), (1.4, -1.1, 1.4), 0.018, 700, 256, steel_paint(base_sdf)),
        C.node("Casters", casters_sdf, (-1.45, -2.15, -1.4), (1.45, -1.3, 1.4), 0.016, 900, 128, casters_paint),
        C.node("Roots", roots_sdf, (-2.3, -2.15, -2.3), (2.3, -0.3, 2.3), 0.016, 1400, 256, roots_paint, smooth=2),
        C.node("GoldRim", goldrim_sdf, (-2.0, -0.7, -1.6), (2.0, -0.3, 1.75), 0.016, 500, 64, steel_paint(goldrim_sdf, T["CrumbGold"])),
        C.node("Flower", flower_sdf, (-2.1, 2.1, 0.9), (-0.8, 3.5, 1.9), 0.014, 600, 128, flower_paint),
    ]
    return nodes


def main():
    cache = os.path.join(C.OUT, "chair_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "chair")
        C.W.save_json({"Floor": FLOOR, "Casters": [c.round(3).tolist() for c in CASTERS]},
                      os.path.join(C.OUT, "chair_pivots.json"))
    show = [C.inst(nd, T["Plum"] if nd["name"] in ("Seat", "Back") else None) for nd in nodes
            if nd["name"] not in ("GoldRim", "Flower")]
    a = C.view(show, (0, 0.2, 0), 6.5, 700, 700, label="Chair (play camera)", wall=T["BlushPink"], floor_y=FLOOR)
    perk = [C.inst(nd, T["Plum"] if nd["name"] in ("Seat", "Back") else None) for nd in nodes]
    b = C.view(perk, (0, 0.4, 0), 7.0, 700, 700, label="with GoldRim + Flower", wall=T["BlushPink"], floor_y=FLOOR,
               eye=(-9, 4, -22))
    C.sheet([a, b], 2, os.path.join(C.REN, "chair.png"))
    print("-> reviews/renders/chair.png")


if __name__ == "__main__":
    main()
