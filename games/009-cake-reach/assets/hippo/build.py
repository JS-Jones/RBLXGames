#!/usr/bin/env python3
"""Dolores, the sixth character: a grand, very round opera-diva hippo (game 009). Owner: world-builder.

Mortimer's rig (walrus/build.py) dressed with Prudence's reusable builders (prudence/build.py: body paint, arms,
hands, one-piece Lap, shins and slippers) through their palette globals. Her own: the head, the big soft muzzle, the
jewelled turban and its plume, the velvet gown with gold trim and brooch, the feather boa. Cartoon finish: flat colour.

Nodes:
  Body            Mortimer's body shape, warm grey-violet skin
  Head            round head, small ears, eyes with heavy teal-painted lids (no teeth)
  Muzzle          big soft muzzle with nostrils and a closed mouth line (flaps for SetTalk, pivot Pivots.Muzzle)
  Hat             a tall wrapped turban in deep teal with a gold-set jewel (slips like Mortimer's hat)
  Bobble          a short cream feather plume at the jewel (wobbles)
  BrowL/R, LidL/R heavy teal lids and arched brows (Mortimer's shapes on her eyes)
  Jumper          midnight-blue velvet gown: scoop neck, simple gold trim, a big brass brooch
  Boa             short cream feather boa round her shoulders (rides Body)
  UpperR/L        bare upper arms; LowerR/L + TipR/L long cream gloves (Prudence's hands: four fingers, a thumb)
  Lap, ShinR/L    the gown over her lap and knees in one piece, gold evening slippers

    python3 games/009-cake-reach/assets/hippo/build.py [node ...]   # -> out/dolores_nodes.pkl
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

# palette (REQUEST for art-director: Theme.Dolores*). Nothing pink.
SKIN, SKIN_D, SKIN_L = C.rgb(138, 126, 150), C.rgb(88, 78, 102), C.rgb(178, 166, 186)
TEAL = C.rgb(26, 104, 108)
MIDNIGHT, MIDNIGHT_D = C.rgb(32, 40, 92), C.rgb(18, 22, 54)
GOLD = C.rgb(214, 172, 72)
CREAM = C.rgb(244, 236, 216)
NOSE = C.rgb(70, 58, 80)

EYE_C = {s: V(0.62 * s, 8.5, -1.18) for s in (1, -1)}
EYE_R, LID_R = 0.2, 0.225
BROW_MID = {s: V(0.64 * s, 8.78, -1.14) for s in (1, -1)}
MUZ_ROOT = V(0, 7.7, -0.95)
HAT_BASE = V(0.0, 8.95, -0.2)
JEWEL = V(0.0, 9.35, -1.12)
BOBBLE_C = JEWEL + V(0.1, 0.45, 0.05)


def flat_paint(base, fn, seed, light=None, light_w=None, dark=None, rough=0.7):
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        if light is not None:
            col = mix(col, np.tile(light, (len(p), 1)), light_w(p, n)[:, None])
        col *= (1 + 0.03 * sdf.fbm(p.astype(F32), 0.8, 2, seed)).astype(np.float64)[:, None]
        occ = C.ao(fn, p, n)
        d = base * 0.6 if dark is None else dark
        col = mix(col, col * d / base, np.clip((1 - occ) * 1.2, 0, 0.7))
        return dict(col=col, rough=np.full(len(p), rough))
    return paint


def soft_h(seed):
    return lambda q: 0.004 * sdf.fbm(np.asarray(q, F32), 0.35, 2, seed).astype(np.float64)


# ------------------------------------------------------------------ HEAD + MUZZLE
def head_sdf(p, eyes=True):
    d = ell(p, (0, 8.2, -0.35), (1.3, 0.95, 1.2))
    d = smin(d, ell(p, (0, 7.2, -0.3), (1.55, 0.62, 1.3)), 0.55)
    for s in (1, -1):
        d = smin(d, ell(p, (0.82 * s, 9.02, 0.05), (0.2, 0.2, 0.13)), 0.1)             # small round ears
        d = smin(d, ell(p, EYE_C[s] + V(0, -0.02, 0.12), (0.3, 0.27, 0.28)), 0.2)       # soft eye mounds
        d = smax(d, -sdf.sph(p, EYE_C[s].astype(F32), EYE_R + 0.02), 0.03)
    d = d + 0.003 * sdf.fbm(p, 0.5, 2, 905)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, EYE_C[s].astype(F32), EYE_R))
    return d


def build_head():
    part = C.organic(head_sdf, (-1.9, 6.4, -1.9), (1.9, 9.4, 1.3), 0.028, 2300, smooth=3)
    base = flat_paint(SKIN, lambda q: head_sdf(q, False), 901, dark=SKIN_D)

    def paint(p, n):
        r = base(p, n)
        for s in (1, -1):
            e = np.linalg.norm(p - EYE_C[s], axis=1) < EYE_R + 0.012
            r["col"][e] = C.T["EyeBlack"]
            r["rough"][e] = 0.05
            g = e & (np.linalg.norm(p - (EYE_C[s] + V(-0.05 * s, 0.06, -0.16)), axis=1) < 0.035)
            r["col"][g] = C.rgb(225, 228, 235)
            ear = np.linalg.norm((p - V(0.82 * s, 9.02, -0.02)) / [0.17, 0.17, 0.1], axis=1) < 1.0
            r["col"][ear] = SKIN_D
        return r
    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=soft_h(906), reach=0.05)


NOSTRIL = {s: V(0.42 * s, 7.92, -2.08) for s in (1, -1)}


def muzzle_sdf(p):
    d = sdf.rbox(p, V(0, 7.45, -1.62).astype(F32), V(0.95, 0.58, 0.62).astype(F32), 0.5)
    for s in (1, -1):
        d = smin(d, ell(p, NOSTRIL[s] + V(0, -0.05, 0.08), (0.22, 0.16, 0.2)), 0.12)      # nostril mounds
        d = smax(d, -ell(p, NOSTRIL[s], (0.08, 0.05, 0.07)), 0.03)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = d + 0.013 * gauss(y - 7.12 - 0.06 * x * x, 0.022) * (np.abs(x) < 0.85) * (z < -1.9)   # closed mouth, a small smile
    return d + 0.003 * sdf.fbm(p, 0.3, 2, 910)


def build_muzzle():
    part = C.organic(muzzle_sdf, (-1.5, 6.7, -2.5), (1.5, 8.3, -0.8), 0.022, 1000, smooth=3)
    base = flat_paint(SKIN_L, muzzle_sdf, 911, dark=SKIN_D)

    def paint(p, n):
        r = base(p, n)
        for s in (1, -1):
            m = np.linalg.norm((p - NOSTRIL[s]) / [0.11, 0.08, 0.1], axis=1) < 1.0
            r["col"][m] = NOSE
        return r
    return C.bake_hi("Muzzle", part, 512, paint, muzzle_sdf, height=soft_h(912), reach=0.04)


# ------------------------------------------------------------------ TURBAN (Hat) + PLUME (Bobble)
def turban_sdf(p):
    d = ell(p, HAT_BASE + V(0, 0.42, 0.05), (1.02, 0.62, 0.98))
    d = smin(d, ell(p, HAT_BASE + V(0.0, 0.95, 0.15), (0.72, 0.5, 0.7)), 0.3)             # swept up high
    q = np.asarray(p, np.float64) - HAT_BASE
    wrap = np.sin(np.arctan2(q[:, 2], q[:, 0]) * 1.0 + q[:, 1] * 6.0)                       # diagonal wrapped folds
    d = d + 0.025 * wrap * smoothstep(0.0, 0.3, q[:, 1])
    d = smax(d, -(head_sdf(p, False) - 0.02), 0.06)
    jewel = smin(sdf.cyl(p, JEWEL.astype(F32), (JEWEL + V(0, 0.0, -0.1)).astype(F32), 0.22) - 0.02,
                 sdf.sph(p, (JEWEL + V(0, 0, -0.1)).astype(F32), 0.13), 0.04)
    return np.minimum(d, jewel).astype(F32)


def build_turban():
    part = C.organic(turban_sdf, HAT_BASE - V(1.3, 0.3, 1.3), HAT_BASE + V(1.3, 1.6, 1.3), 0.024, 1400, smooth=2)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        q = p - HAT_BASE
        wrap = np.sin(np.arctan2(q[:, 2], q[:, 0]) + q[:, 1] * 6.0)
        col = np.tile(TEAL, (len(p), 1)) * (0.88 + 0.14 * wrap)[:, None]
        jw = np.linalg.norm(p - JEWEL, axis=1) < 0.3
        col[jw] = GOLD
        gem = np.linalg.norm(p - (JEWEL + V(0, 0, -0.1)), axis=1) < 0.15
        col[gem] = C.rgb(40, 150, 150)
        rough = np.where(jw, 0.3, 0.8)
        metal = np.where(jw & ~gem, 0.5, 0.0)
        occ = C.ao(turban_sdf, p, n)
        return dict(col=col * (0.55 + 0.45 * occ)[:, None], rough=rough, metal=metal)
    return C.bake_hi("Hat", part, 512, paint, turban_sdf, height=soft_h(920), reach=0.04)


def plume_sdf(p):
    d = np.full(len(p), 9.0, F32)
    for k, ang in enumerate((-18, 0, 20)):
        a = JEWEL + V(0.04 * k - 0.04, 0.12, 0.05)
        b = a + C.rot((0, 0, 1), ang) @ V(0, 0.7, 0.12)
        d = smin(d, cap(p, a, b, 0.05, 0.12) + 0.02 * sdf.fbm(p, 0.05, 2, 930 + k), 0.06)
    return d


def build_plume():
    part = C.organic(plume_sdf, JEWEL - V(0.6, 0.1, 0.4), JEWEL + V(0.6, 1.0, 0.6), 0.016, 500, smooth=2)
    return C.bake_hi("Bobble", part, 256, flat_paint(CREAM, plume_sdf, 931, dark=CREAM * 0.7), plume_sdf,
                     height=lambda q: 0.01 * sdf.fbm(np.asarray(q, F32), 0.04, 2, 932).astype(np.float64), reach=0.05)


# ------------------------------------------------------------------ LIDS + BROWS
def build_face_bits():
    keep = W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID
    W.head_sdf, W.EYE_C, W.LID_R, W.BROW_MID = head_sdf, EYE_C, LID_R, BROW_MID
    try:
        W.HIDE, W.HIDE_D = TEAL * 1.15, TEAL * 0.6          # painted teal lids
        lids = [W.build_lid(1), W.build_lid(-1)]
        W.HIDE = SKIN_D * 0.8
        brows = [W.build_brow(1), W.build_brow(-1)]
    finally:
        W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID = keep
    return lids + brows


# ------------------------------------------------------------------ GOWN (the Jumper slot) + BROOCH
HEM_Y = 3.45
BROOCH = W._front_point(-0.85, 5.75) + V(0, 0, -0.12)


def _neck(x, z):
    return 6.45 - 0.55 * smoothstep(1.5, 0.0, np.abs(x)) * smoothstep(-0.4, -1.4, z)       # a wide scoop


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
    trim = np.maximum(np.abs(y - neck + 0.08) - 0.09, b - 0.17)
    cuffs = np.min(np.stack([np.maximum(np.abs(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.15)) - 0.08, b - 0.16)
                             for s in (1, -1)]), 0)
    d = np.minimum(d, np.minimum(trim, cuffs))
    d = smax(d, -(W.ARMS_L(p) - 0.012), 0.08)
    d = smax(d, -(W.SEAT_L(p) - 0.006), 0.06)
    d = smax(d, -(W.thigh_sdf(p) - 0.012), 0.08)
    br = smin(sdf.cyl(p, BROOCH.astype(F32), (BROOCH + V(0, 0.02, -0.12)).astype(F32), 0.32) - 0.03,
              sdf.sph(p, (BROOCH + V(0, 0.01, -0.14)).astype(F32), 0.15), 0.04)
    return np.minimum(d, br)


def build_gown():
    part = C.organic(gown_sdf, (-3.75, 3.1, -3.4), (3.75, 7.0, 2.6), 0.035, 2600, smooth=3)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        col = np.tile(MIDNIGHT, (len(p), 1)) * (0.9 + 0.25 * np.clip(-n[:, 2], 0, 1) ** 2)[:, None]   # velvet sheen
        trim = (np.abs(y - _neck(x, z) + 0.08) < 0.11) | (np.abs(y - HEM_Y + 0.25 * smoothstep(-0.5, 1.5, z)) < 0.08)
        col[trim] = GOLD
        rough = np.where(trim, 0.4, 0.9)
        br = np.linalg.norm(p - BROOCH, axis=1) < 0.36
        col[br] = GOLD * 0.95
        gem = np.linalg.norm(p - (BROOCH + V(0, 0.01, -0.14)), axis=1) < 0.17
        col[gem] = C.rgb(40, 150, 150)
        rough[br] = 0.3
        metal = np.where(br & ~gem, 0.6, 0.0)
        occ = C.ao(gown_sdf, p, n)
        col = mix(col, col * 0.55, np.clip((1 - occ) * 1.2, 0, 0.7))
        return dict(col=col, rough=rough, metal=metal)
    return C.bake_hi("Jumper", part, 1024, paint, gown_sdf, height=soft_h(940), reach=0.06)


# ------------------------------------------------------------------ BOA (rides Body)
def _ring(p, y0, rx, rz, rad):
    x, y, z = p[:, 0], p[:, 1], p[:, 2] + 0.2
    th = np.arctan2(x / rx, z / rz)
    cx, cz = rx * np.sin(th), rz * np.cos(th)
    return np.hypot(np.hypot(x - cx, z - cz), y - y0) - rad, th


def boa_sdf(p):
    d, th = _ring(p, 6.62, 2.02, 1.74, 0.26)
    d = d - 0.07 * sdf.fbm(p, 0.09, 2, 950)                                               # fluffy feathers
    front = np.abs(np.degrees(np.pi - np.abs(th))) < 16                                    # open at the front
    d = np.where(front, np.maximum(d, 0.3), d)
    d = smax(d, -(head_sdf(p, False) - 0.05), 0.05)
    d = smax(d, -(W.body_sdf(p) - 0.03), 0.05)
    return d.astype(F32)


def build_boa():
    part = C.organic(boa_sdf, (-2.6, 5.9, -2.4), (2.6, 7.4, 2.0), 0.024, 1200, smooth=2)
    return C.bake_hi("Boa", part, 512, flat_paint(CREAM, boa_sdf, 951, dark=CREAM * 0.65), boa_sdf,
                     height=lambda q: 0.01 * sdf.fbm(np.asarray(q, F32), 0.05, 2, 952).astype(np.float64), reach=0.05)


# ------------------------------------------------------------------ reused from Prudence, recoloured
def sleeve_paint(fn, seed, cuff_x=None, s=1):
    """Bare upper arms (skin); forearms in long cream gloves."""
    base = SKIN if cuff_x is None else CREAM

    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        occ = C.ao(fn, p, n)
        return dict(col=col * (0.6 + 0.4 * occ)[:, None], rough=np.full(len(p), 0.7 if cuff_x is None else 0.5))
    return paint


def recolour():
    PB.sleeve_paint = sleeve_paint
    PB.knit_h = soft_h(960)
    PB.PLUM, PB.PLUM_D = SKIN, SKIN_D                  # armholes: bare shoulders
    PB.SKIN, PB.CLAW, PB.MITTEN = CREAM, CREAM * 0.9, False   # gloved hands
    PB.TWEED = PB.TWEED_B = MIDNIGHT                   # the gown over her lap
    PB.STOCK, PB.STOCK_B = SKIN, None
    PB.SHOE, PB.LACE = GOLD, GOLD * 1.1                # gold evening slippers
    PB.QUILL, PB.QUILL_D, PB.CREAM = SKIN, SKIN_D, SKIN_L


recolour()

BUILDERS = {
    "Body": lambda: [PB.build_body()],
    "Head": lambda: [build_head()],
    "Muzzle": lambda: [build_muzzle()],
    "Hat": lambda: [build_turban(), build_plume()],
    "Boa": lambda: [build_boa()],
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

PKL = os.path.join(C.OUT, "dolores_nodes.pkl")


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
