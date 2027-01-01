#!/usr/bin/env python3
"""Pip, the third character: a very round, impatient toddler penguin chick (game 009). Owner: world-builder.

Mortimer's rig again (frame, pivots, seat contact, arm and leg lengths from walrus/build.py), dressed with
Prudence's reusable clothing builders (prudence/build.py: sleeves, legs, body paint) recoloured through their palette
globals. Only the head, beak, down tufts, romper and scarf are his own.

Nodes:
  Body            Mortimer's body shape (teal under the romper, grey down at the neck)
  Head            big round grey head, white heart-shaped face mask, huge glossy eyes (no teeth)
  Muzzle          small blunt orange beak (flaps for SetTalk, pivot = Pivots.Muzzle)
  Tufts           fluffy grey down as sculpted clay tufts: a crown cowlick, cheek puffs, the back of the head (rides Head)
  BrowL/R, LidL/R heavy sulky brows and lids (Mortimer's shapes, fitted to his bigger eyes)
  Jumper          chunky knitted teal romper: big front pocket, two wooden buttons
  Scarf           over-long mustard scarf wrapped twice round the neck, one end hanging down his front (rides Body)
  UpperR/L, LowerR/L, TipR/L   flippers in teal knitted sleeves, mustard mitten tips (Mortimer's arm shapes)
  Lap             teal romper shorts: one piece over his lap and both knees (Prudence's Lap; no thigh nodes)
  ShinR/L         orange legs and big orange webbed feet (Mortimer's shin and shoe shapes)

    python3 games/009-cake-reach/assets/penguin/build.py [node ...]   # -> out/pip_nodes.pkl
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, V, F32, smoothstep, mix  # noqa: E402
from walrus import build as W  # noqa: E402
from prudence import build as PB  # noqa: E402

ell, rell, cap, smin, smax, gauss = W.ell, W.rell, W.cap, W.smin, W.smax, W.gauss

# palette (REQUEST for art-director: Theme.Pip*). No pink.
GREY, GREY_D, GREY_L = C.rgb(120, 122, 130), C.rgb(70, 72, 80), C.rgb(184, 186, 192)
WHITE = C.rgb(238, 234, 224)
TEAL, TEAL_D = C.rgb(34, 110, 114), C.rgb(18, 60, 64)
MUSTARD = C.rgb(206, 154, 48)
ORANGE = C.rgb(230, 122, 36)
WOOD = C.rgb(128, 86, 52)

# his own face pivots: bigger eyes, set wider
EYE_C = {s: V(0.64 * s, 7.98, -1.5) for s in (1, -1)}
EYE_R, LID_R = 0.27, 0.305
BROW_MID = {s: V(0.66 * s, 8.36, -1.5) for s in (1, -1)}
BEAK_ROOT = V(0, 7.55, -1.62)
HEAD_C = V(0, 7.9, -0.3)


# ------------------------------------------------------------------ HEAD
def head_sdf(p, eyes=True):
    d = ell(p, HEAD_C, (1.6, 1.36, 1.45))
    d = smin(d, ell(p, (0, 7.05, -0.35), (1.55, 0.6, 1.3)), 0.5)             # chubby jowls onto the collar
    for s in (1, -1):
        d = smin(d, ell(p, (0.95 * s, 7.35, -0.95), (0.7, 0.62, 0.68)), 0.35)   # round cheeks
        d = smax(d, -sdf.sph(p, EYE_C[s].astype(F32), EYE_R + 0.02), 0.04)
        d = smin(d, ell(p, BROW_MID[s] + V(0, -0.04, 0.12), (0.4, 0.12, 0.18)), 0.12)
    d = d + 0.006 * sdf.fbm(p, 0.5, 2, 505)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, EYE_C[s].astype(F32), EYE_R))
    return d


def mask_w(p, n):
    """White heart-shaped face mask round the eyes and beak; grey down everywhere else."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    top = 8.62 - 0.35 * gauss(x, 0.28)                                   # a grey dip between the eyes
    e = np.hypot(x / 1.35, (y - 7.55) / 1.15)
    return smoothstep(-0.7, -1.15, z) * smoothstep(1.02, 0.94, e) * smoothstep(top + 0.05, top - 0.08, y)


def build_head():
    part = C.organic(head_sdf, (-1.9, 6.3, -2.0), (1.9, 9.4, 1.3), 0.028, 2200, smooth=3)
    pr = W.Prints(part.v, 5, 533, r=(0.22, 0.4), warts=0)
    base = PB._freeze(PB.paint_with(GREY, lambda q: head_sdf(q, False), pr, light=WHITE, light_w=mask_w, seed=533),
                      GREY_D)

    def paint(p, n):
        r = base(p, n)
        col, rough = r["col"], r["rough"]
        for s in (1, -1):
            e = np.linalg.norm(p - EYE_C[s], axis=1) < EYE_R + 0.012
            col[e] = C.T["EyeBlack"]
            rough[e] = 0.05
            for off, rad, c in ((V(-0.1, 0.11, -0.22), 0.06, (225, 228, 235)), (V(0.08, -0.08, -0.25), 0.03, (170, 178, 190))):
                g = e & (np.linalg.norm(p - (EYE_C[s] + off), axis=1) < rad)
                col[g] = C.rgb(*c)
        return dict(col=col, rough=rough)

    def height(q):
        h = pr.height(q, 0.2, (0, 1, 0), scrape=0.2)
        for s in (1, -1):
            h = np.where(np.linalg.norm(q - EYE_C[s], axis=1) < EYE_R + 0.01, 0.0, h)
        return h
    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=height, reach=0.06)


# ------------------------------------------------------------------ BEAK (the muzzle node)
def beak_sdf(p):
    d = rell(p, (0, 7.52, -1.78), (0.34, 0.2, 0.36), C.rot((1, 0, 0), 10))
    d = smin(d, rell(p, (0, 7.42, -2.02), (0.22, 0.13, 0.2), C.rot((1, 0, 0), 18)), 0.12)   # blunt tip
    return d + 0.003 * sdf.fbm(p, 0.2, 2, 540)


def build_beak():
    part = C.organic(beak_sdf, (-0.5, 7.1, -2.35), (0.5, 7.85, -1.3), 0.014, 500, smooth=3)
    paint = PB._freeze(PB.paint_with(ORANGE, beak_sdf, None, seed=541, rough=0.5), ORANGE * 0.6)

    def p2(p, n):
        r = paint(p, n)
        line = np.abs(p[:, 1] - (7.48 - 0.25 * (p[:, 2] + 1.8))) < 0.012        # where the two halves meet
        r["col"][line] *= 0.55
        return r
    return C.bake_hi("Muzzle", part, 512, p2, beak_sdf, height=lambda q: 0.004 * sdf.fbm(q.astype(F32), 0.1, 2, 542),
                     reach=0.04)


# ------------------------------------------------------------------ DOWN TUFTS (rides Head)
def _tufts():
    rng = np.random.default_rng(550)
    out = []
    top = V(0, 9.18, -0.35)
    for k, (dx, dz, L, tilt) in enumerate(((0, 0, 0.75, 0), (-0.26, 0.12, 0.6, -30), (0.26, 0.1, 0.62, 28),
                                         (0, 0.32, 0.55, 0), (-0.12, -0.24, 0.5, -12), (0.14, -0.22, 0.48, 14))):
        a = top + V(dx, -0.2, dz)
        d = V(np.sin(np.radians(tilt)), 1.0, 0.35 + 0.2 * dz)
        d = d / np.linalg.norm(d)
        tip = a + d * L + V(0, 0, 0.18)                            # curl back like a cowlick
        out.append((a, tip, 0.24))
    for s in (1, -1):                                            # cheek puffs, sticking out and down
        for (y, z, L) in ((7.55, -0.65, 0.5), (7.2, -0.55, 0.45), (7.85, -0.45, 0.42), (7.35, -0.2, 0.4)):
            a = V(1.35 * s, y, z)
            d = V(s * 1.0, -0.35, 0.25)
            out.append((a, a + d / np.linalg.norm(d) * L * 0.8, 0.24))
    for i in range(16):                                          # fluff over the back of the head
        el, az = np.radians(rng.uniform(-10, 60)), np.radians(rng.uniform(-120, 120))
        u = V(np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el))
        a = HEAD_C + u * V(1.5, 1.26, 1.36)
        if a[2] < -0.5:
            continue
        d = u * 0.7 + V(0, -0.3, 0.6)
        out.append((a - u * 0.1, a + d / np.linalg.norm(d) * rng.uniform(0.22, 0.3), 0.25))
    return out


TUFTS = _tufts()


def tufts_sdf(p):
    d = np.full(len(p), 9.0, F32)
    for a, b, r in TUFTS:
        lo, hi = np.minimum(a, b) - 0.35, np.maximum(a, b) + 0.35
        m = np.all((p > lo) & (p < hi), axis=1)
        if m.any():
            dq = np.full(len(p), 9.0, F32)
            dq[m] = sdf.cap(p[m], a.astype(F32), b.astype(F32), r, 0.11)
            d = smin(d, dq, 0.1)
    d = smax(d, -(W.body_sdf(p) - 0.06), 0.05)
    return d + 0.005 * sdf.fbm(p, 0.2, 2, 551)


def build_tufts():
    part = C.organic(tufts_sdf, (-2.4, 6.6, -1.3), (2.4, 10.3, 1.9), 0.026, 1400, smooth=2)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        t = np.clip(head_sdf(p.astype(F32), False).astype(np.float64) / 0.45, 0, 1)
        col = mix(np.tile(GREY, (len(p), 1)), np.tile(GREY_L, (len(p), 1)), 0.45 * smoothstep(0.3, 1.0, t)[:, None])
        col *= (1 + 0.06 * sdf.fbm(p.astype(F32), 0.2, 3, 552)).astype(np.float64)[:, None]
        occ = C.ao(tufts_sdf, p, n)
        return dict(col=col * (0.5 + 0.5 * occ)[:, None], rough=np.full(len(p), 0.8))
    return C.bake_hi("Tufts", part, 512, paint, tufts_sdf,
                     height=lambda q: 0.008 * sdf.fbm((q * [1, 3, 1]).astype(F32), 0.08, 2, 553).astype(np.float64),
                     reach=0.05)


# ------------------------------------------------------------------ LIDS + BROWS (Mortimer's shapes on his eyes)
def build_face_bits():
    keep = W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID
    W.head_sdf, W.EYE_C, W.LID_R, W.BROW_MID = head_sdf, EYE_C, LID_R, BROW_MID
    org = C.organic
    C.organic = lambda fn, lo, hi, *a, **k: org(fn, np.asarray(lo) - 0.12, np.asarray(hi) + 0.12, *a, **k)  # bigger lids
    try:
        W.HIDE, W.HIDE_D = GREY_L, GREY_D
        lids = [W.build_lid(1), W.build_lid(-1)]
        W.HIDE = GREY_D * 0.9                       # dark, heavy, sulky brows
        brows = [W.build_brow(1), W.build_brow(-1)]
    finally:
        W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID = keep
        C.organic = org
    return lids + brows


# ------------------------------------------------------------------ ROMPER (the Jumper slot)
HEM_Y = 3.35
POCKET_C = W._front_point(0.0, 4.55)
BUTTONS = [W._front_point(0.85 * s, 5.85) + V(0, 0, -0.14) for s in (1, -1)]


def romper_sdf(p):
    b = W.body_sdf(p)
    d = b - 0.1
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = smax(d, (HEM_Y - 0.25 * smoothstep(-0.5, 1.5, z)) - y, 0.03)
    d = smax(d, y - 6.75, 0.03)                                             # the scarf covers the neck line
    for s in (1, -1):
        d = smax(d, -(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.12)), 0.04)
    cuffs = np.min(np.stack([np.maximum(np.abs(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.15)) - 0.1, b - 0.17)
                             for s in (1, -1)]), 0)
    d = np.minimum(d, cuffs)
    # the big front pocket: a padded patch on the belly
    pk = np.maximum(np.maximum(np.abs(x) - 0.95, np.abs(y - 4.5) - 0.55), b - 0.2) - 0.04
    pk = np.maximum(pk, z - POCKET_C[2] - 0.9)
    d = smin(d, pk, 0.03)
    d = smax(d, -(W.ARMS_L(p) - 0.012), 0.08)
    d = smax(d, -(W.SEAT_L(p) - 0.006), 0.06)
    d = smax(d, -(W.thigh_sdf(p) - 0.012), 0.08)
    for bc in BUTTONS:
        d = np.minimum(d, sdf.cyl(p, bc.astype(F32), (bc + V(0, 0.02, -0.12)).astype(F32), 0.2) - 0.04)
    return d


def chunky_knit(q):
    q = np.asarray(q, np.float64)
    th = np.arctan2(q[:, 0], -q[:, 2]) * 7.0
    v = np.abs(np.sin(th * np.pi) * 0.5 + np.sin(q[:, 1] * 18 + np.abs(np.sin(th * np.pi)) * 2))
    return 0.012 * v + 0.004 * sdf.fbm(q.astype(F32), 0.1, 2, 560).astype(np.float64)


def build_romper():
    part = C.organic(romper_sdf, (-3.75, 3.0, -3.4), (3.75, 7.0, 2.6), 0.035, 2400, smooth=3)
    bz = [np.asarray(b) for b in BUTTONS]

    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(TEAL, (len(p), 1)) * (0.88 + 8.0 * chunky_knit(p))[:, None]
        rough = np.full(len(p), 0.95)
        pe = (np.abs(np.abs(p[:, 0]) - 0.95) < 0.05) & (np.abs(p[:, 1] - 4.5) < 0.6) | \
             (np.abs(np.abs(p[:, 1] - 4.5) - 0.55) < 0.05) & (np.abs(p[:, 0]) < 1.0)
        col[pe & (p[:, 2] < -1.0)] *= 0.7                                  # the pocket seam
        for bc in bz:
            m = (np.linalg.norm(p - bc, axis=1) < 0.3) & (p[:, 2] < bc[2] + 0.05)
            col[m] = WOOD * (1 + 0.2 * np.sin((p[m, 0] + p[m, 1]) * 40))[:, None]
            rough[m] = 0.55
            for hx in (-0.07, 0.07):
                col[m & (np.hypot(p[:, 0] - bc[0] - hx, p[:, 1] - bc[1]) < 0.035)] *= 0.35
        occ = C.ao(romper_sdf, p, n)
        col = mix(col, col * TEAL_D / TEAL, np.clip((1 - occ) * 1.2, 0, 0.8))
        return dict(col=col, rough=rough)
    return C.bake_hi("Jumper", part, 1024, paint, romper_sdf, height=chunky_knit, reach=0.06)


# ------------------------------------------------------------------ SCARF (rides Body)
def _ring(p, y0, rx, rz, band=(0.2, 0.17), tilt=0.0):
    x, y, z = p[:, 0], p[:, 1], p[:, 2] + 0.2
    th = np.arctan2(x / rx, z / rz)
    cx, cz = rx * np.sin(th), rz * np.cos(th)
    cy = y0 + tilt * np.cos(th)
    rr = np.hypot(x - cx, z - cz)
    return (np.hypot(rr / band[1], (y - cy) / band[0]) - 1.0) * min(band)


def _tail_pts():
    pts = []
    for y, x in ((6.7, -0.75), (6.1, -0.95), (5.4, -1.05), (4.7, -1.1), (4.0, -1.12)):
        q = W._front_point(x, y)
        pts.append(q + V(0, 0, -0.28))
    return pts


TAIL = _tail_pts()


def scarf_sdf(p):
    d = _ring(p, 6.82, 1.98, 1.78, tilt=-0.08)
    d = smin(d, _ring(p, 7.18, 1.84, 1.66, tilt=-0.12), 0.08)
    t = W.chain(p, TAIL, [0.2, 0.19, 0.18, 0.18, 0.18], 0.1)
    qy = p[:, 2] - np.interp(p[:, 1], [TAIL[-1][1], TAIL[0][1]], [TAIL[-1][2], TAIL[0][2]])
    t = np.maximum(t, np.abs(qy) - 0.12)                                    # a flat knitted band
    fringe = np.full(len(p), 9.0, F32)
    for k in range(5):
        a = TAIL[-1] + V(-0.15 + 0.075 * k, -0.08, 0)
        fringe = np.minimum(fringe, sdf.cap(p, a.astype(F32), (a + V(0.0, -0.3, -0.02)).astype(F32), 0.04, 0.03))
    d = smin(d, smin(t.astype(F32), fringe, 0.04), 0.1)
    d = smax(d, -(head_sdf(p, False) - 0.05), 0.05)
    d = smax(d, -(W.body_sdf(p) - 0.04), 0.05)
    return d + 0.004 * sdf.fbm(p, 0.2, 2, 570)


def build_scarf():
    part = C.organic(scarf_sdf, (-2.5, 3.3, -3.2), (2.5, 7.6, 2.0), 0.024, 1800, smooth=2)

    def rib(q):
        q = np.asarray(q, np.float64)
        return 0.01 * np.abs(np.sin(np.arctan2(q[:, 0], q[:, 2] + 0.2) * 60 + q[:, 1] * 25))

    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(MUSTARD, (len(p), 1)) * (0.85 + 15 * rib(p))[:, None]
        stripe = (np.abs(p[:, 1] - 4.9) < 0.12) | (np.abs(p[:, 1] - 4.45) < 0.08)
        col[stripe & (p[:, 1] < 6.4)] = TEAL * 1.1
        occ = C.ao(scarf_sdf, p, n)
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=np.full(len(p), 0.95))
    return C.bake_hi("Scarf", part, 1024, paint, scarf_sdf, height=rib, reach=0.05)


# ------------------------------------------------------------------ reused from Prudence, recoloured
def recolour():
    PB.PLUM, PB.PLUM_D = TEAL, TEAL_D            # sleeves, armholes
    PB.SKIN, PB.QUILL_TIP = MUSTARD, MUSTARD * 1.1   # mitten tips
    PB.TWEED = PB.TWEED_B = TEAL                 # trousers (plain)
    PB.STOCK, PB.SHOE, PB.LACE = ORANGE, ORANGE, ORANGE * 0.85   # legs, big webbed feet
    PB.QUILL, PB.QUILL_D, PB.CREAM = GREY, GREY_D, WHITE
    PB.MITTEN = True                              # knitted mittens with a free thumb


recolour()

BUILDERS = {
    "Body": lambda: [PB.build_body()],
    "Head": lambda: [build_head()],
    "Muzzle": lambda: [build_beak()],
    "Tufts": lambda: [build_tufts()],
    "Scarf": lambda: [build_scarf()],
    "Face": build_face_bits,
    "Arms": lambda: PB.build_arm(1) + PB.build_arm(-1),
    "Jumper": lambda: [build_romper()],
    "Legs": PB.build_legs,
    "Lap": lambda: [PB.build_lap()],           # teal romper shorts: one piece over his lap and both knees
}

PIVOTS = dict(W.PIVOTS)
PIVOTS.update({"Muzzle": BEAK_ROOT.tolist(), "EyeR": EYE_C[1].tolist(), "EyeL": EYE_C[-1].tolist(),
               "BrowR": BROW_MID[1].tolist(), "BrowL": BROW_MID[-1].tolist()})
for k in ("TuskR", "TuskL", "HatBase", "Bobble"):
    PIVOTS.pop(k, None)

PKL = os.path.join(C.OUT, "pip_nodes.pkl")


def main(which):
    nodes = pickle.load(open(PKL, "rb")) if os.path.exists(PKL) else {}
    for k in ("ThighR", "ThighL"):
        nodes.pop(k, None)
    for k in which or BUILDERS:
        print(k, flush=True)
        for nd in BUILDERS[k]():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print({k: len(v["f"]) for k, v in sorted(nodes.items())})
    print("nodes:", len(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
