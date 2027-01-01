#!/usr/bin/env python3
"""Bartleby, the fifth character: a very round, pompous toad who crowned himself (game 009). Owner: world-builder.

Mortimer's rig (walrus/build.py) dressed with Prudence's reusable builders (prudence/build.py: body paint, sleeves,
hands, waistcoat = her cardigan shape, one-piece Lap, shins and shoes) through their palette globals. His own: the
wide head, the jaw, the bottle-cap crown and the cravat. Cartoon finish: flat colour, light texture.

Nodes:
  Body            Mortimer's body shape (a cream shirt shows at the neck and armholes)
  Head            wide flat toad head, big eyes on top in round turrets, a few soft bumps
  Muzzle          the wide closed jaw (flaps for SetTalk, pivot Pivots.Muzzle); no teeth
  Hat             crown: a big bronze bottle cap worn upside down, crimped points up (slips like Mortimer's hat)
  BrowL/R, LidL/R heavy, haughty lids and short brows (Mortimer's shapes on his eyes)
  Jumper          buttoned mustard brocade waistcoat (Prudence's cardigan shape, brocade diamonds)
  Cravat          small brick-red cravat at the neck (rides Body)
  UpperR/L, LowerR/L, TipR/L   cream puffed shirt sleeves, green hands: four soft fingers and a thumb
  Lap, ShinR/L    dark green breeches in one piece, cream-and-green striped stockings, buckled shoes

    python3 games/009-cake-reach/assets/toad/build.py [node ...]   # -> out/bartleby_nodes.pkl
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

# palette (REQUEST for art-director: Theme.Bartleby*). Nothing pink.
MOSS, MOSS_D, MOSS_L = C.rgb(112, 150, 80), C.rgb(62, 94, 46), C.rgb(196, 204, 140)
CREAM = C.rgb(240, 232, 212)
MUSTARD, MUSTARD_D = C.rgb(204, 152, 44), C.rgb(140, 96, 24)
BRICK = C.rgb(170, 70, 46)
BREECH = C.rgb(44, 78, 56)
SHOE, BUCKLE = C.rgb(46, 36, 32), C.rgb(212, 172, 80)
BRONZE = C.rgb(214, 158, 72)

EYE_C = {s: V(0.74 * s, 8.5, -1.06) for s in (1, -1)}
EYE_R, LID_R = 0.29, 0.31
BROW_MID = {s: V(0.76 * s, 8.86, -1.02) for s in (1, -1)}
JAW_ROOT = V(0, 7.3, -0.5)
HAT_BASE = V(0.0, 8.86, -0.55)
BUMPS = [V(0.9, 7.9, -0.9), V(-1.1, 7.7, -0.6), V(1.3, 7.6, -0.2), V(-0.5, 8.35, 0.4), V(0.4, 8.2, 0.7),
         V(-1.3, 7.9, 0.3), V(0.0, 8.4, -0.2)]


def flat_paint(base, fn, seed, light=None, light_w=None, dark=None):
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        if light is not None:
            col = mix(col, np.tile(light, (len(p), 1)), light_w(p, n)[:, None])
        col *= (1 + 0.03 * sdf.fbm(p.astype(F32), 0.8, 2, seed)).astype(np.float64)[:, None]
        occ = C.ao(fn, p, n)
        d = base * 0.6 if dark is None else dark
        col = mix(col, col * d / base, np.clip((1 - occ) * 1.2, 0, 0.7))
        return dict(col=col, rough=np.full(len(p), 0.6))
    return paint


def soft_h(seed):
    return lambda q: 0.004 * sdf.fbm(np.asarray(q, F32), 0.35, 2, seed).astype(np.float64)


# ------------------------------------------------------------------ HEAD + JAW
def head_sdf(p, eyes=True):
    d = ell(p, (0, 7.78, -0.42), (1.62, 0.82, 1.36))
    d = smin(d, ell(p, (0, 7.2, -0.3), (1.55, 0.55, 1.25)), 0.45)
    for s in (1, -1):
        d = smin(d, ell(p, EYE_C[s] + V(0, -0.12, 0.22), (0.4, 0.34, 0.4)), 0.3)      # eye turrets on top
        d = smax(d, -sdf.sph(p, EYE_C[s].astype(F32), EYE_R + 0.02), 0.03)
    for b in BUMPS:
        d = smin(d, sdf.sph(p, b.astype(F32), 0.12) + 0.03, 0.08)
    d = d + 0.003 * sdf.fbm(p, 0.5, 2, 805)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, EYE_C[s].astype(F32), EYE_R))
    return d


def build_head():
    part = C.organic(head_sdf, (-2.0, 6.4, -2.0), (2.0, 9.1, 1.2), 0.028, 2300, smooth=3)
    base = flat_paint(MOSS, lambda q: head_sdf(q, False), 801, light=MOSS_D,
                      light_w=lambda p, n: 0.35 * smoothstep(8.0, 8.6, p[:, 1]), dark=MOSS_D)

    def paint(p, n):
        r = base(p, n)
        for s in (1, -1):
            e = np.linalg.norm(p - EYE_C[s], axis=1) < EYE_R + 0.012
            r["col"][e] = C.rgb(196, 150, 40)                                           # golden iris ...
            pu = e & (np.abs(p[:, 1] - EYE_C[s][1]) < 0.09) & (np.abs(p[:, 0] - EYE_C[s][0]) < 0.2)
            r["col"][pu] = C.T["EyeBlack"]                                              # ... a flat toad pupil
            r["rough"][e] = 0.05
        for b in BUMPS:
            m = np.linalg.norm(p - b, axis=1) < 0.16
            r["col"][m] = mix(r["col"][m], np.tile(MOSS_D, (m.sum(), 1)), 0.5)
        return r
    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=soft_h(806), reach=0.05)


def jaw_sdf(p):
    d = ell(p, (0, 7.12, -0.95), (1.42, 0.4, 0.76))
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = d + 0.014 * gauss(y - 7.38 + 0.08 * x * x, 0.025) * (z < -1.2)                  # the long closed mouth line
    return d + 0.002 * sdf.fbm(p, 0.3, 2, 810)


def build_jaw():
    part = C.organic(jaw_sdf, (-1.8, 6.5, -2.0), (1.8, 7.7, 0.1), 0.02, 900, smooth=3)
    base = flat_paint(MOSS, jaw_sdf, 811, light=MOSS_L, light_w=lambda p, n: smoothstep(0.2, -0.6, n[:, 1]), dark=MOSS_D)

    def paint(p, n):
        r = base(p, n)
        line = (np.abs(p[:, 1] - 7.38 + 0.08 * p[:, 0] ** 2) < 0.03) & (p[:, 2] < -1.1)
        r["col"][line] = MOSS_D * 0.6
        return r
    return C.bake_hi("Muzzle", part, 512, paint, jaw_sdf, height=soft_h(812), reach=0.04)


# ------------------------------------------------------------------ CROWN (Hat): a big crimped bottle cap, flat top up
# Perched forward, between and above his eyes, tipped back a little and cocked to one side.
CROWN_C = V(0.0, 8.86, -0.55)                  # the centre of the cap's rim
CROWN_R = C.rot((1, 0, 0), -4) @ C.rot((0, 0, 1), -8)     # level-ish, the crimped skirt faces you; cocked to his left
CAP_R, CAP_H = 0.78, 0.48


def crown_sdf(p):
    q = (np.asarray(p, np.float64) - CROWN_C) @ CROWN_R          # cap frame: y up, rim at y 0, flat top at CAP_H
    th = np.arctan2(q[:, 2], q[:, 0])
    r = np.hypot(q[:, 0], q[:, 2])
    flute = 0.045 * np.cos(12.0 * th) * (1 - 0.6 * np.clip(q[:, 1] / CAP_H, 0, 1))                       # 14 crimped flutes round the skirt
    rad = CAP_R + 0.08 - 0.14 * np.clip(q[:, 1] / CAP_H, 0, 1) + flute      # the skirt flares at the rim
    bottom = -0.1 * np.maximum(np.cos(12 * th), 0) ** 2           # crimp points along the rim
    wall = np.maximum(np.abs(r - rad + 0.05) - 0.08, np.maximum(bottom - q[:, 1], q[:, 1] - CAP_H))
    top = np.maximum(r - (CAP_R - 0.08), np.abs(q[:, 1] - CAP_H + 0.06) - 0.07)
    ring = np.maximum(np.abs(r - 0.5) - 0.03, np.abs(q[:, 1] - CAP_H - 0.02) - 0.02)   # an embossed ring on the top
    return (np.minimum(np.minimum(wall, top), ring) * 0.85).astype(F32)


def build_crown():
    part = C.organic(crown_sdf, CROWN_C - V(1.05, 0.4, 1.05), CROWN_C + V(1.05, 0.7, 1.05), 0.024, 1600, smooth=0)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        q = (p - CROWN_C) @ CROWN_R
        th = np.arctan2(q[:, 2], q[:, 0])
        col = np.tile(BRONZE, (len(p), 1)) * (0.9 + 0.1 * np.cos(12.0 * th))[:, None]   # flat-shaded flutes
        topf = q[:, 1] > CAP_H - 0.06
        col[topf] = BRONZE * 1.12
        ring = topf & (np.abs(np.hypot(q[:, 0], q[:, 2]) - 0.5) < 0.05)
        col[ring] = BRONZE * 0.8
        return dict(col=col, rough=np.full(len(p), 0.45), metal=np.full(len(p), 0.15))
    return C.bake_hi("Hat", part, 512, paint, crown_sdf, height=lambda q: np.zeros(len(q)), reach=0.04)


# ------------------------------------------------------------------ CRAVAT (rides Body)
NECK_F = W._front_point(0.0, 6.35) + V(0, 0, -0.08)


FALLS = [W._front_point(0.2 * k, 5.85) + V(0, 0, -0.12) for k in (-1, 1)]


def cravat_sdf(p):
    knot = ell(p, NECK_F, (0.34, 0.26, 0.2))
    d = knot
    for k, f in zip((-1, 1), FALLS):
        top = NECK_F + V(0.08 * k, -0.15, 0.02)
        fall = cap(p, top, f, 0.2, 0.27)
        fall = np.maximum(fall, np.abs((p - (top + f) / 2) @ np.array([0, 0.25, 1.0], F32) / 1.03) - 0.07)   # flat cloth
        d = smin(d, fall.astype(F32), 0.08)
    return d


def build_cravat():
    part = C.organic(cravat_sdf, NECK_F - V(0.8, 1.3, 0.9), NECK_F + V(0.8, 0.5, 0.5), 0.014, 500, smooth=2)
    return C.bake_hi("Cravat", part, 256, flat_paint(BRICK, cravat_sdf, 820), cravat_sdf, height=soft_h(821),
                     reach=0.03)


# ------------------------------------------------------------------ LIDS + BROWS
def build_face_bits():
    keep = W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID
    W.head_sdf, W.EYE_C, W.LID_R, W.BROW_MID = head_sdf, EYE_C, LID_R, BROW_MID
    org = C.organic
    C.organic = lambda fn, lo, hi, *a, **k: org(fn, np.asarray(lo) - 0.12, np.asarray(hi) + 0.12, *a, **k)  # big lids
    try:
        W.HIDE, W.HIDE_D = MOSS, MOSS_D
        lids = [W.build_lid(1), W.build_lid(-1)]
        W.HIDE = MOSS_D
        brows = [W.build_brow(1), W.build_brow(-1)]
    finally:
        W.head_sdf, W.HIDE, W.HIDE_D, W.EYE_C, W.LID_R, W.BROW_MID = keep
        C.organic = org
    return lids + brows


def brocade(q):
    """Simple brocade: small raised diamonds on the waistcoat."""
    q = np.asarray(q, np.float64)
    s = np.arctan2(q[:, 0], -q[:, 2]) * 2.3
    a, b = (s + q[:, 1]) / 0.42, (s - q[:, 1]) / 0.42
    la, lb = np.abs(a - np.round(a)), np.abs(b - np.round(b))
    return 0.01 * (np.maximum(la, lb) < 0.18)


def sleeve_paint(fn, seed, cuff_x=None, s=1):
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(CREAM, (len(p), 1))
        occ = C.ao(fn, p, n)
        return dict(col=col * (0.55 + 0.45 * occ)[:, None], rough=np.full(len(p), 0.8))
    return paint


def recolour():
    PB.sleeve_paint = sleeve_paint
    PB.knit_h = soft_h(840)
    PB.quilt = brocade                              # the cardigan's quilting becomes brocade diamonds
    PB.PLUM, PB.PLUM_D = MUSTARD, MUSTARD_D         # waistcoat
    PB.SKIN, PB.CLAW, PB.MITTEN = MOSS, MOSS_L, False   # green hands, pale finger pads
    PB.TWEED = PB.TWEED_B = BREECH
    PB.STOCK, PB.STOCK_B = CREAM, BREECH            # striped stockings
    PB.SHOE, PB.LACE = SHOE, BUCKLE                 # buckled shoes
    PB.QUILL, PB.QUILL_D, PB.CREAM = CREAM, CREAM * 0.7, CREAM     # the shirt under it all


recolour()

BUILDERS = {
    "Body": lambda: [PB.build_body()],
    "Head": lambda: [build_head()],
    "Muzzle": lambda: [build_jaw()],
    "Hat": lambda: [build_crown()],
    "Cravat": lambda: [build_cravat()],
    "Face": build_face_bits,
    "Arms": lambda: PB.build_arm(1) + PB.build_arm(-1),
    "Jumper": lambda: [PB.build_cardigan()],
    "Legs": PB.build_legs,
    "Lap": lambda: [PB.build_lap()],
}

PIVOTS = dict(W.PIVOTS)
PIVOTS.update({"Muzzle": JAW_ROOT.tolist(), "EyeR": EYE_C[1].tolist(), "EyeL": EYE_C[-1].tolist(),
               "BrowR": BROW_MID[1].tolist(), "BrowL": BROW_MID[-1].tolist(), "HatBase": HAT_BASE.tolist()})
for k in ("TuskR", "TuskL", "Bobble"):
    PIVOTS.pop(k, None)
PIVOTS["Bobble"] = (HAT_BASE + V(0, 0.6, 0)).tolist()   # unused (no bobble), kept so the shared hat code has a pivot

PKL = os.path.join(C.OUT, "bartleby_nodes.pkl")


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
