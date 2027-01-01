#!/usr/bin/env python3
"""Yuzu, the fourth character: a very round, serene, sleepy capybara who has never hurried (game 009).
Owner: world-builder.

Mortimer's rig (walrus/build.py: frame, pivots, seat contact, arm and leg lengths) dressed with Prudence's reusable
builders (prudence/build.py: body paint, sleeves, hands, one-piece Lap, shins and slippers) through their palette
globals. Her own: the head, the boxy muzzle, the dressing gown and sash, the citrus on her head. Cartoon finish:
flat, clean colour, a light skin texture, simple stripes.

Nodes:
  Body            Mortimer's body shape, warm brown fur (gown over it)
  Head            rounded boxy head, small round ears, small sleepy eyes (no teeth)
  Muzzle          big blunt boxy muzzle with nostrils and a calm mouth line (flaps for SetTalk, pivot Pivots.Muzzle)
  Hat             a small yellow citrus balanced on her head (slips like Mortimer's hat, pivot Pivots.HatBase)
  Bobble          its stalk and leaf (wobbles, pivot Pivots.Bobble)
  BrowL/R, LidL/R heavy calm lids and soft brows (Mortimer's shapes on her eyes)
  Jumper          striped cream and teal cotton dressing gown, shawl collar, loosely tied mustard sash
  UpperR/L, LowerR/L, TipR/L   striped gown sleeves, Prudence's hands in brown
  Lap, ShinR/L    sage pyjama trousers as one piece over the lap and knees, woolly slippers

    python3 games/009-cake-reach/assets/capybara/build.py [node ...]   # -> out/yuzu_nodes.pkl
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

# palette (REQUEST for art-director: Theme.Yuzu*). Nothing pink.
FUR, FUR_D, FUR_L = C.rgb(150, 100, 62), C.rgb(96, 62, 38), C.rgb(178, 128, 86)
SKIN = C.rgb(112, 74, 48)
CREAM, TEAL, TEAL_D = C.rgb(238, 228, 204), C.rgb(52, 132, 134), C.rgb(30, 80, 82)
MUSTARD = C.rgb(214, 162, 52)
SAGE, SAGE_L = C.rgb(128, 156, 136), C.rgb(196, 210, 192)
SLIPPER = C.rgb(226, 206, 160)
YUZU, LEAF = C.rgb(246, 204, 48), C.rgb(86, 140, 60)
NOSE = C.rgb(52, 34, 26)

EYE_C = {s: V(0.78 * s, 8.18, -1.02) for s in (1, -1)}
EYE_R, LID_R = 0.15, 0.17
BROW_MID = {s: V(0.8 * s, 8.42, -1.0) for s in (1, -1)}
MUZ_ROOT = V(0, 7.75, -1.05)
HAT_BASE = V(0.12, 9.08, -0.25)
BOBBLE_C = V(0.2, 9.78, -0.25)


def flat_paint(base, fn, seed, light=None, light_w=None, dark=None):
    """Cartoon clay: flat colour, a soft baked AO and a whisper of variation."""
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        if light is not None:
            col = mix(col, np.tile(light, (len(p), 1)), light_w(p, n)[:, None])
        col *= (1 + 0.03 * sdf.fbm(p.astype(F32), 0.8, 2, seed)).astype(np.float64)[:, None]
        occ = C.ao(fn, p, n)
        d = base * 0.6 if dark is None else dark
        col = mix(col, col * d / base, np.clip((1 - occ) * 1.2, 0, 0.7))
        return dict(col=col, rough=np.full(len(p), 0.7))
    return paint


def soft_h(seed):
    return lambda q: 0.004 * sdf.fbm(np.asarray(q, F32), 0.35, 2, seed).astype(np.float64)


# ------------------------------------------------------------------ HEAD + MUZZLE
def head_sdf(p, eyes=True):
    d = sdf.rbox(p, V(0, 8.0, -0.3).astype(F32), V(1.0, 0.72, 0.95).astype(F32), 0.5)      # rounded boxy cranium
    d = smin(d, ell(p, (0, 7.15, -0.3), (1.5, 0.62, 1.3)), 0.5)                               # cheeks onto the collar
    for s in (1, -1):
        d = smin(d, ell(p, (0.95 * s, 9.05, 0.05), (0.24, 0.2, 0.14)), 0.1)                   # small round ears
        d = smax(d, -sdf.sph(p, EYE_C[s].astype(F32), EYE_R + 0.02), 0.03)
    d = d + 0.004 * sdf.fbm(p, 0.5, 2, 705)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, EYE_C[s].astype(F32), EYE_R))
    return d


def build_head():
    part = C.organic(head_sdf, (-1.9, 6.4, -1.9), (1.9, 9.5, 1.4), 0.028, 2300, smooth=3)
    base = flat_paint(FUR, lambda q: head_sdf(q, False), 701, light=FUR_L,
                      light_w=lambda p, n: 0.5 * smoothstep(-0.6, -1.3, p[:, 2]) * smoothstep(8.4, 7.6, p[:, 1]),
                      dark=FUR_D)

    def paint(p, n):
        r = base(p, n)
        for s in (1, -1):
            e = np.linalg.norm(p - EYE_C[s], axis=1) < EYE_R + 0.012
            r["col"][e] = C.T["EyeBlack"]
            r["rough"][e] = 0.05
            g = e & (np.linalg.norm(p - (EYE_C[s] + V(-0.04 * s, 0.05, -0.12)), axis=1) < 0.03)
            r["col"][g] = C.rgb(225, 228, 235)
            ear = np.linalg.norm((p - V(0.95 * s, 9.05, -0.02)) / [0.2, 0.16, 0.12], axis=1) < 1.0
            r["col"][ear] = SKIN
        return r
    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=soft_h(706), reach=0.05)


NOSTRIL = {s: V(0.34 * s, 7.88, -2.14) for s in (1, -1)}


def muzzle_sdf(p):
    d = sdf.rbox(p, V(0, 7.55, -1.6).astype(F32), V(0.62, 0.38, 0.42).astype(F32), 0.32)
    for s in (1, -1):
        d = smax(d, -ell(p, NOSTRIL[s], (0.09, 0.05, 0.08)), 0.03)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = d + 0.012 * gauss(y - 7.32, 0.02) * (np.abs(x) < 0.55) * (z < -1.9)                # the calm mouth line
    return d + 0.003 * sdf.fbm(p, 0.3, 2, 710)


def build_muzzle():
    part = C.organic(muzzle_sdf, (-1.1, 6.9, -2.5), (1.1, 8.2, -0.9), 0.02, 900, smooth=3)
    base = flat_paint(FUR_L, muzzle_sdf, 711, dark=FUR_D)

    def paint(p, n):
        r = base(p, n)
        nose = (p[:, 1] > 7.7) & (p[:, 2] < -1.95) & (np.abs(p[:, 0]) < 0.52)
        r["col"][nose] = mix(r["col"][nose], np.tile(SKIN, (nose.sum(), 1)), 0.7)
        for s in (1, -1):
            m = np.linalg.norm((p - NOSTRIL[s]) / [0.12, 0.08, 0.1], axis=1) < 1.0
            r["col"][m] = NOSE
        return r
    return C.bake_hi("Muzzle", part, 512, paint, muzzle_sdf, height=soft_h(712), reach=0.04)


# ------------------------------------------------------------------ CITRUS (Hat) + STALK AND LEAF (Bobble)
CITRUS_C = HAT_BASE + V(0, 0.36, 0)


def citrus_sdf(p):
    d = ell(p, CITRUS_C, (0.44, 0.38, 0.44))
    return smax(d, -(ell(p, CITRUS_C + V(0, 0.38, 0), (0.08, 0.05, 0.08))), 0.04)          # the stalk dimple


def peel_h(q):
    return -0.006 * (sdf.cellular(np.asarray(q, F32), 0.04, 720).astype(np.float64) < 0.2)


def build_citrus():
    part = C.organic(citrus_sdf, CITRUS_C - 0.6, CITRUS_C + 0.6, 0.016, 600, smooth=3)
    paint = flat_paint(YUZU, citrus_sdf, 721, light=C.rgb(255, 236, 120),
                       light_w=lambda p, n: 0.4 * smoothstep(0.2, 0.9, n[:, 1]), dark=C.rgb(176, 120, 20))

    def p2(p, n):
        r = paint(p, n)
        r["rough"][:] = 0.45
        return r
    return C.bake_hi("Hat", part, 256, p2, citrus_sdf, height=peel_h, reach=0.03)


def leaf_sdf(p):
    top = CITRUS_C + V(0, 0.36, 0)
    stalk = cap(p, top, top + V(0.02, 0.16, 0), 0.035, 0.03)
    q = (p - (top + V(0.2, 0.2, 0))) @ C.rot((0, 0, 1), 25)
    leaf = np.maximum(np.hypot(q[:, 0] / 0.22, q[:, 2] / 0.11) - 1.0, np.abs(q[:, 1] + 0.02 * (q[:, 0] / 0.22) ** 2) / 0.03 - 1.0) * 0.03
    return smin(stalk, leaf.astype(F32), 0.03)


def build_leaf():
    top = CITRUS_C + V(0, 0.36, 0)
    part = C.organic(leaf_sdf, top - V(0.2, 0.1, 0.3), top + V(0.55, 0.5, 0.3), 0.008, 200, smooth=1)

    def paint(p, n):
        col = np.tile(LEAF, (len(p), 1))
        col[np.asarray(p)[:, 1] < top[1] + 0.1] = C.rgb(96, 70, 40)
        return dict(col=col, rough=np.full(len(p), 0.5))
    return C.bake("Bobble", part, 128, paint)


# ------------------------------------------------------------------ LIDS + BROWS
def build_face_bits():
    keep = W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID
    W.head_sdf, W.EYE_C, W.LID_R, W.BROW_MID = head_sdf, EYE_C, LID_R, BROW_MID
    try:
        W.HIDE, W.HIDE_D = FUR, FUR_D
        lids = [W.build_lid(1), W.build_lid(-1)]
        W.HIDE = FUR_D
        brows = [W.build_brow(1), W.build_brow(-1)]
    finally:
        W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID = keep
    return lids + brows


# ------------------------------------------------------------------ DRESSING GOWN (the Jumper slot)
HEM_Y, SASH_Y = 3.4, 4.62
KNOT = W._front_point(-0.75, SASH_Y) + V(0, 0, -0.18)


def _neck(x, z):
    return 6.7 - 1.7 * smoothstep(1.1, 0.0, np.abs(x)) * smoothstep(-0.6, -1.5, z)          # a deep wrap V


def gown_sdf(p):
    b = W.body_sdf(p)
    d = b - 0.1
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    hem = HEM_Y - 0.25 * smoothstep(-0.5, 1.5, z)
    d = smax(d, hem - y, 0.03)
    neck = _neck(x, z)
    d = smax(d, y - neck, 0.03)
    for s in (1, -1):
        d = smax(d, -(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.12)), 0.04)
    collar = np.maximum(np.abs(y - neck + 0.14) - 0.17, b - 0.24)                             # rolled shawl collar
    sash = np.maximum(np.abs(y - SASH_Y - 0.03 * x) - 0.13, b - 0.22)
    knot = ell(p, KNOT, (0.24, 0.2, 0.16))
    ends = np.minimum(cap(p, KNOT, KNOT + V(-0.18, -0.75, -0.08), 0.1, 0.08),
                      cap(p, KNOT, KNOT + V(0.12, -0.62, -0.1), 0.1, 0.08))
    cuffs = np.min(np.stack([np.maximum(np.abs(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.15)) - 0.1, b - 0.17)
                             for s in (1, -1)]), 0)
    d = np.minimum(np.minimum(d, collar), np.minimum(sash, cuffs))
    d = smin(d, np.minimum(knot, ends), 0.05)
    d = smax(d, -(W.ARMS_L(p) - 0.012), 0.08)
    d = smax(d, -(W.SEAT_L(p) - 0.006), 0.06)
    d = smax(d, -(W.thigh_sdf(p) - 0.012), 0.08)
    return d


def stripes(th, k=12.0):
    return np.abs(np.sin(th * k)) > 0.55


def build_gown():
    part = C.organic(gown_sdf, (-3.75, 3.1, -3.4), (3.75, 7.0, 2.6), 0.035, 2900, smooth=3)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        col = np.where(stripes(np.arctan2(x, -z))[:, None], TEAL, CREAM)
        collar = np.abs(y - _neck(x, z) + 0.14) < 0.19
        col[collar] = TEAL
        sash = (np.abs(y - SASH_Y - 0.03 * x) < 0.15) | (np.linalg.norm(p - KNOT, axis=1) < 0.3) | \
            ((np.abs(x - KNOT[0]) < 0.35) & (y < SASH_Y) & (y > SASH_Y - 0.9) & (z < KNOT[2] + 0.12))
        col[sash] = MUSTARD
        occ = C.ao(gown_sdf, p, n)
        col = col * (0.55 + 0.45 * occ)[:, None]
        return dict(col=col, rough=np.full(len(p), 0.85))
    return C.bake_hi("Jumper", part, 1024, paint, gown_sdf, height=soft_h(730), reach=0.06)


def sleeve_paint(fn, seed, cuff_x=None, s=1):
    """Gown sleeves: lengthwise stripes (they stretch cleanly with the soft elbow), a teal cuff."""
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.where(stripes(np.arctan2(p[:, 1] - 5.7, p[:, 2]), 5.0)[:, None], TEAL, CREAM)
        if cuff_x is not None:
            col[np.abs(p[:, 0] * s - cuff_x) < 0.2] = TEAL
        occ = C.ao(fn, p, n)
        return dict(col=col * (0.55 + 0.45 * occ)[:, None], rough=np.full(len(p), 0.85))
    return paint


# ------------------------------------------------------------------ reused from Prudence, recoloured
def recolour():
    PB.sleeve_paint = sleeve_paint
    PB.knit_h = soft_h(740)
    PB.PLUM, PB.PLUM_D = CREAM, TEAL_D                 # armholes under the gown
    PB.SKIN, PB.CLAW, PB.MITTEN = SKIN, C.rgb(60, 40, 28), False
    PB.TWEED, PB.TWEED_B = SAGE, SAGE_L                # pyjama check
    PB.STOCK, PB.SHOE, PB.LACE = SAGE, SLIPPER, SLIPPER
    PB.QUILL, PB.QUILL_D, PB.CREAM = FUR, FUR_D, FUR_L


recolour()

BUILDERS = {
    "Body": lambda: [PB.build_body()],
    "Head": lambda: [build_head()],
    "Muzzle": lambda: [build_muzzle()],
    "Hat": lambda: [build_citrus(), build_leaf()],
    "Face": build_face_bits,
    "Arms": lambda: PB.build_arm(1) + PB.build_arm(-1),
    "Jumper": lambda: [build_gown()],
    "Legs": PB.build_legs,
    "Lap": lambda: [PB.build_lap()],
}

PIVOTS = dict(W.PIVOTS)
PIVOTS.update({"Muzzle": MUZ_ROOT.tolist(), "EyeR": EYE_C[1].tolist(), "EyeL": EYE_C[-1].tolist(),
               "BrowR": BROW_MID[1].tolist(), "BrowL": BROW_MID[-1].tolist(), "HatBase": HAT_BASE.tolist(),
               "Bobble": BOBBLE_C.tolist()})
for k in ("TuskR", "TuskL"):
    PIVOTS.pop(k, None)

PKL = os.path.join(C.OUT, "yuzu_nodes.pkl")


def main(which):
    nodes = pickle.load(open(PKL, "rb")) if os.path.exists(PKL) else {}
    for k in which or BUILDERS:
        print(k, flush=True)
        for nd in BUILDERS[k]():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print({k: len(v["f"]) for k, v in sorted(nodes.items())})
    print("nodes:", len(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
