#!/usr/bin/env python3
"""Prudence, the second character: an elderly, disapproving, very chubby hedgehog lady (game 009). Owner: world-builder.

She is Mortimer's rig with new clothes and a new head: the SAME frame, pivots, seat contact and arm / leg lengths
(everything rig-shaped is imported from walrus/build.py, never copied), so reach, physics, the captain's chair and
the clip test work unchanged. Her Body is Mortimer's body SDF (so her belly meets the seat exactly as his does).

Nodes (names are the Luau API; the Mortimer names wherever the part plays the same role):
  Body            Mortimer's body shape: cream belly and chest, brown-grey sides and back
  Head            round cream face, chubby cheeks, small ears, a pursed disapproving mouth, bead eyes (no teeth)
  Muzzle          the pointed snout and its small dark button nose (flaps for SetTalk, pivot = Pivots.Moustache)
  Quills          chunky sculpted clay quills in overlapping rows over the crown, back of the head and nape (rides Head)
  Glasses         tortoiseshell cat-eye glasses on a little brass bead chain (rides Head, slips down on Strain)
  BrowL/R, LidL/R heavy unimpressed lids and short grey brows (Mortimer's shapes, re-fitted to her head)
  Jumper          plum quilted cardigan: V-neck, button band, four big brass buttons (the clothing slot)
  UpperR/L, LowerR/L   smooth arms in plum cardigan sleeves (Mortimer's arm shapes), a ribbed cuff at the wrist
  TipR/L          her hands (Mortimer's paddle: same grip sphere), brown skin, darker nails
  Lap             navy / grey check skirt: one piece over her lap and both knees (root frame; no thigh nodes)
  ShinR/L         mustard ribbed woolly stockings and brown lace-up shoes (Mortimer's shin and shoe shapes)

    python3 games/009-cake-reach/assets/prudence/build.py [node ...]   # -> out/prudence_nodes.pkl
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, V, F32, smoothstep, mix  # noqa: E402
from walrus import build as W  # noqa: E402

ell, rell, cap, smin, smax, gauss, Prints = W.ell, W.rell, W.cap, W.smin, W.smax, W.gauss, W.Prints
EYE_C, EYE_R, BROW_MID, MOUS_ROOT = W.EYE_C, W.EYE_R, W.BROW_MID, W.MOUS_ROOT

# palette (REQUEST for art-director: Theme.Prudence*). Never pink: pink is the cake's.
CREAM, CREAM_D = C.rgb(232, 214, 184), C.rgb(196, 170, 136)
QUILL, QUILL_D, QUILL_TIP = C.rgb(104, 88, 76), C.rgb(66, 54, 48), C.rgb(204, 192, 172)
SKIN = C.rgb(118, 92, 80)
NOSE = C.rgb(38, 30, 28)
PLUM, PLUM_D = C.rgb(76, 42, 54), C.rgb(44, 24, 30)
TWEED, TWEED_B = C.rgb(62, 70, 92), C.rgb(150, 150, 146)   # navy / grey check
STOCK = C.rgb(96, 98, 84)   # muted moss-grey wool
SHOE, LACE = C.rgb(70, 44, 32), C.rgb(222, 208, 180)
FRAME_C, FRAME_L = C.rgb(70, 38, 22), C.rgb(168, 100, 44)
BRASS = C.T["Brass"]


def paint_with(base, fn, prints=None, light=None, light_w=None, seed=1, dark=None, dark_w=None, var=0.06, rough=0.75):
    """walrus clay_paint with another colour: its crease tint follows W.HIDE_D / W.HIDE (a neutral darkening)."""
    hd = W.HIDE_D
    try:
        if dark is not None:
            W.HIDE_D = dark / 1.1
        return W.clay_paint(fn, base, prints, light=light, light_w=light_w, seed=seed, dark_w=dark_w, var=var,
                            rough=rough)
    finally:
        W.HIDE_D = hd


def _freeze(paint, dark):
    """clay_paint reads HIDE_D when it runs, so hold the swap for every call."""
    def p(q, n):
        hd = W.HIDE_D
        W.HIDE_D = dark / 1.1
        try:
            return paint(q, n)
        finally:
            W.HIDE_D = hd
    return p


# ------------------------------------------------------------------ HEAD
HEAD_C = V(0, 7.72, -0.3)


def head_sdf(p, eyes=True):
    cran = ell(p, (0, 7.8, -0.28), (1.46, 1.02, 1.28))
    base = ell(p, (0, 6.98, -0.25), (1.58, 0.64, 1.36))
    d = smin(cran, base, 0.45)
    for s in (1, -1):
        d = smin(d, ell(p, (0.9 * s, 7.08, -0.86), (0.8, 0.74, 0.8)), 0.42)           # chubby cheeks
        e = rell(p, (1.08 * s, 8.38, -0.55), (0.26, 0.26, 0.12), C.rot((0, 0, 1), -40 * s))  # small round ears
        d = smin(d, e, 0.1)
        d = smax(d, -sdf.sph(p, V(*EYE_C[s]).astype(F32), 0.2), 0.04)
        d = smin(d, ell(p, (0.62 * s, 8.18, -1.2), (0.34, 0.11, 0.17)), 0.12)          # brow ridge
    d = smin(d, ell(p, (0, 7.42, -1.02), (1.0, 0.78, 0.64)), 0.4)                       # the face
    d = smin(d, ell(p, (0, 7.2, -1.42), (0.5, 0.38, 0.42)), 0.25)                       # snout base
    d = smin(d, ell(p, (0, 6.7, -1.42), (0.3, 0.1, 0.2)), 0.1)                          # pursed lower lip
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    d = d - 0.012 * gauss(y - 6.82 - 0.35 * x * x, 0.025) * (np.abs(x) < 0.42) * (z < -1.2)   # mouth line, turned down
    d = d + 0.006 * sdf.fbm(p, 0.5, 2, 305)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, V(*EYE_C[s]).astype(F32), EYE_R))
    return d


def face_w(p, n):
    """1 on the cream face mask (with a widow's peak up the forehead), 0 on the brown crown."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    peak = 8.45 - 0.55 * np.abs(x)
    front = smoothstep(-0.55, -1.05, z)
    return front * smoothstep(peak + 0.08, peak - 0.12, y)


def build_head():
    part = C.organic(head_sdf, (-1.85, 6.2, -2.0), (1.85, 9.1, 1.2), 0.028, 2400, smooth=3)
    pr = Prints(part.v, 5, 333, r=(0.22, 0.4), warts=0)
    base = _freeze(paint_with(QUILL, lambda q: head_sdf(q, False), pr, light=CREAM, light_w=face_w, seed=333),
                   QUILL_D)

    def paint(p, n):
        r = base(p, n)
        col, rough = r["col"], r["rough"]
        ear = np.zeros(len(p), bool)
        for s in (1, -1):
            d = np.linalg.norm(p - EYE_C[s], axis=1)
            e = d < EYE_R + 0.012
            col[e] = C.T["EyeBlack"]
            rough[e] = 0.06
            gl = np.linalg.norm(p - (EYE_C[s] + V(-0.07, 0.09, -0.15)), axis=1) < 0.035
            col[e & gl] = C.rgb(200, 205, 215)
            ear |= np.linalg.norm((p - V(1.08 * s, 8.38, -0.6)) / [0.3, 0.3, 0.18], axis=1) < 1.0
        col[ear] = mix(col[ear], np.tile(SKIN, (ear.sum(), 1)), 0.8)
        lip = ell(p.astype(F32), (0, 6.7, -1.42), (0.32, 0.12, 0.22)) < 0.01
        col[lip] = mix(col[lip], np.tile(SKIN, (lip.sum(), 1)), 0.6)
        return dict(col=col, rough=rough)

    def height(q):
        h = pr.height(q, 0.22, (0, 1, 0), scrape=0.2)
        for s in (1, -1):
            h = np.where(np.linalg.norm(q - EYE_C[s], axis=1) < EYE_R + 0.01, 0.0, h)
        return h
    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=height, reach=0.06)


# ------------------------------------------------------------------ MUZZLE (snout + button nose)
NOSE_C = V(0, 7.3, -2.3)


def muzzle_sdf(p):
    d = rell(p, (0, 7.2, -1.85), (0.36, 0.3, 0.5), C.rot((1, 0, 0), 8))
    d = smin(d, sdf.sph(p, NOSE_C.astype(F32), 0.16), 0.08)
    return d + 0.004 * sdf.fbm(p, 0.3, 2, 340)


def build_muzzle():
    part = C.organic(muzzle_sdf, (-0.55, 6.75, -2.55), (0.55, 7.65, -1.3), 0.016, 700, smooth=3)
    pr = Prints(part.v, 2, 341, r=(0.12, 0.2))
    base = _freeze(paint_with(CREAM, muzzle_sdf, pr, seed=341), CREAM_D)

    def paint(p, n):
        r = base(p, n)
        m = np.linalg.norm(p - NOSE_C, axis=1) < 0.2
        r["col"][m] = NOSE * (1 + 0.1 * sdf.fbm(p[m].astype(F32), 0.05, 2, 342))[:, None]
        r["rough"][m] = 0.18
        under = smoothstep(7.05, 6.95, p[:, 1]) * smoothstep(-1.6, -1.9, p[:, 2])
        r["col"] = mix(r["col"], r["col"] * 0.85, under[:, None] * np.ones((1, 3)))
        return r
    return C.bake_hi("Muzzle", part, 512, paint, muzzle_sdf, height=lambda q: pr.height(q, 0.4, (0, 0, 1), scrape=0.2),
                     reach=0.04)


# ------------------------------------------------------------------ QUILLS (rows of chunky clay quills, rides Head)
def _quills():
    rng = np.random.default_rng(350)
    out = []
    rows = [(84, 6, 0.8), (70, 10, 0.95), (55, 13, 1.05), (40, 14, 1.1), (25, 15, 1.1), (10, 15, 1.05), (-5, 14, 1.0), (-20, 12, 0.9), (-34, 10, 0.75)]
    for i, (el, n, L) in enumerate(rows):
        span = 118 if el > 0 else 104
        for j in range(n):
            az = -span + (2 * span) * (j + 0.5 * (i % 2) + 0.25) / (n + 0.5)
            a, b = np.radians(el), np.radians(az + rng.normal(0, 3))
            u = V(np.sin(b) * np.cos(a), np.sin(a), np.cos(b) * np.cos(a))
            base = HEAD_C + u * V(1.34, 0.98, 1.2)
            if base[2] < -1.0 or (base[2] < -0.55 and base[1] < 8.3):
                continue                                           # keep the face clear
            sweep = V(0.25 * np.sign(base[0]) * abs(np.sin(b)), -0.35, 1.0)
            dvec = u * 0.8 + sweep / np.linalg.norm(sweep) * 0.75
            dvec = dvec / np.linalg.norm(dvec)
            ln = L * rng.uniform(0.85, 1.1)
            out.append((base - dvec * 0.12, base + dvec * ln, rng.uniform(0.27, 0.3)))
    return out


QUILL_LIST = _quills()
QA = np.array([q[0] for q in QUILL_LIST], F32)
QB = np.array([q[1] for q in QUILL_LIST], F32)
QR = np.array([q[2] for q in QUILL_LIST], F32)


def quill_shell(p):
    d = ell(p, (0, 7.82, -0.12), (1.38, 1.0, 1.24))
    d = smin(d, ell(p, (0, 7.05, 0.35), (1.42, 0.62, 0.95)), 0.4)      # down over the nape
    d = smax(d, -(p[:, 2] + 0.55 - 0.5 * smoothstep(8.5, 9.0, p[:, 1])), 0.2)   # open at the front (the face)
    return d


def quills_sdf(p):
    d = quill_shell(p)
    for a, b, r in zip(QA, QB, QR):
        lo = np.minimum(a, b) - 0.35
        hi = np.maximum(a, b) + 0.35
        m = np.all((p > lo) & (p < hi), axis=1)
        if not m.any():
            continue
        dq = np.full(len(p), 9.0, F32)
        dq[m] = sdf.cap(p[m], a, b, r, 0.05)
        d = smin(d, dq, 0.07)
    d = smax(d, -(head_sdf(p, False) - 0.04), 0.05)          # never inside the face
    d = smax(d, -(W.body_sdf(p) - 0.08), 0.06)               # nor in the collar (head turns stay clear)
    return d + 0.004 * sdf.fbm(p, 0.25, 2, 351)


def build_quills():
    part = C.organic(quills_sdf, (-2.9, 5.8, -1.9), (2.9, 10.3, 3.1), 0.034, 2600, smooth=2)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        t = np.clip(quill_shell(p.astype(F32)).astype(np.float64) / 0.9, 0, 1)   # 0 at the root, 1 at the tips
        col = mix(np.tile(QUILL_D, (len(p), 1)), np.tile(QUILL, (len(p), 1)), smoothstep(0.0, 0.35, t)[:, None])
        col = mix(col, np.tile(QUILL_TIP, (len(p), 1)), smoothstep(0.55, 0.9, t)[:, None])
        col *= (1 + 0.06 * sdf.fbm(p.astype(F32), 0.3, 3, 352)).astype(np.float64)[:, None]
        occ = C.ao(quills_sdf, p, n)
        col *= (0.45 + 0.55 * occ)[:, None]
        return dict(col=col, rough=0.62 - 0.15 * t)

    def height(q):
        # tool strokes running along each quill, and fingertip dents
        return 0.006 * sdf.vnoise((q * [4, 1, 1]).astype(F32), 0.08, 353).astype(np.float64) \
            + 0.008 * sdf.fbm(q.astype(F32), 0.2, 2, 354).astype(np.float64)
    return C.bake_hi("Quills", part, 1024, paint, quills_sdf, height=height, reach=0.05)


# ------------------------------------------------------------------ GLASSES (cat-eye, on a bead chain; rides Head)
GZ = -1.66


def _lens(p, s):
    """Cat-eye lens outline in the glasses plane: distance to the rim curve (u outward, v up)."""
    c = EYE_C[s]
    u = (p[:, 0] - c[0]) * s
    v = p[:, 1] - c[1] + 0.02
    v = v - 0.9 * np.clip(u, 0, None) ** 2 - 0.1 * u                       # sweep the outer corner up
    e = np.hypot(u / 0.36, v / 0.25)
    return (e - 1.0) * 0.27


def glasses_sdf(p):
    p64 = p.astype(np.float64)
    z = p64[:, 2] - (GZ + 0.06 * (p64[:, 0] ** 2))                                   # the front wraps a little
    d = None
    for s in (1, -1):
        rim = np.maximum(np.abs(_lens(p64, s)) - 0.05, np.abs(z) - 0.045)
        d = rim if d is None else np.minimum(d, rim)
        hinge = EYE_C[s] + V(0.4 * s, 0.2, GZ - EYE_C[s][2])
        d = np.minimum(d, sdf.cap(p, hinge.astype(F32), (hinge + V(0.22 * s, -0.02, 1.05)).astype(F32), 0.035, 0.03))
    bridge = sdf.cap(p, V(-0.26, 7.92, GZ - 0.02).astype(F32), V(0.26, 7.92, GZ - 0.02).astype(F32), 0.04, 0.04)
    bridge = bridge + 0.0 * p64[:, 0]
    d = np.minimum(d, bridge)
    d = np.minimum(d, CHAIN_SDF(p))
    return d.astype(F32)


def _chain_pts():
    """One unbroken drooping curve per side: from the hinge down the cheek, round to the back of the neck,
    kept 0.09 off the head (the two sides meet at the nape)."""
    hf = lambda x: np.asarray(np.minimum(head_sdf(np.asarray(x, F32), False), W.body_sdf(np.asarray(x, F32))), np.float64)  # noqa: E731
    pts = []
    for s in (1, -1):
        ctrl = [EYE_C[s] + V(0.62 * s, 0.2, 0.3 - 0.0), V(1.5 * s, 7.0, -0.9), V(1.45 * s, 6.55, 0.2),
                V(0.8 * s, 7.0, 1.0), V(0.0, 7.15, 1.2)]
        for i in range(len(ctrl) - 1):
            for t in np.linspace(0, 1, 7, endpoint=False):
                q = (1 - t) * ctrl[i] + t * ctrl[i + 1]
                for _ in range(6):
                    g = C.grad3(hf, q[None], 0.01)[0]
                    q = q - g / max(np.linalg.norm(g), 1e-6) * (hf(q[None])[0] - 0.12)
                pts.append(q)

    return np.array(pts, F32)


BEADS = _chain_pts()


def CHAIN_SDF(p):
    d = np.full(len(p), 9.0, F32)
    half = len(BEADS) // 2
    for k in range(len(BEADS) - 1):
        if k == half - 1:
            continue
        d = np.minimum(d, sdf.cap(p, BEADS[k], BEADS[k + 1], 0.03, 0.03))
    return d


def build_glasses():
    lo = np.minimum(BEADS.min(0), V(-1.5, 7.5, -2.0)) - 0.12
    hi = np.maximum(BEADS.max(0), V(1.5, 8.5, -0.7)) + 0.12
    part = C.organic(glasses_sdf, lo, hi, 0.012, 880, smooth=1)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        chain = CHAIN_SDF(p.astype(F32)) < 0.02
        tort = smoothstep(0.35, 0.7, sdf.fbm((p * [1, 3, 1]).astype(F32), 0.09, 3, 360).astype(np.float64))
        col = mix(np.tile(FRAME_C, (len(p), 1)), np.tile(FRAME_L, (len(p), 1)), tort[:, None])
        col[chain] = BRASS
        rough = np.where(chain, 0.3, 0.22)
        metal = np.where(chain, 1.0, 0.0)
        return dict(col=col, rough=rough, metal=metal)
    return C.bake("Glasses", part, 256, paint)


# ------------------------------------------------------------------ LIDS + BROWS (Mortimer's shapes on her head)
def build_face_bits():
    old = W.head_sdf, W.HIDE, W.HIDE_D
    W.head_sdf = head_sdf
    try:
        W.HIDE, W.HIDE_D = QUILL * 1.25, QUILL_D
        lids = [W.build_lid(1), W.build_lid(-1)]
        W.HIDE = C.rgb(196, 192, 184)          # grey-white old-lady brows
        brows = [W.build_brow(1), W.build_brow(-1)]
    finally:
        W.head_sdf, W.HIDE, W.HIDE_D = old
    return lids + brows


# ------------------------------------------------------------------ BODY (Mortimer's shape: the same seat contact)
def build_body():
    part = C.organic(W.body_sdf, (-3.6, 2.6, -3.2), (3.6, 7.45, 2.4), 0.04, 1700, smooth=4)
    pr = Prints(part.v, 6, 321, warts=0)
    front = lambda p, n: smoothstep(0.2, -1.0, p[:, 2])  # noqa: E731
    base = _freeze(paint_with(QUILL, W.body_sdf, pr, light=CREAM, light_w=front, seed=321), QUILL_D)

    def paint(p, n):
        r = base(p, n)
        sk = p[:, 1] < HEM_Y + 0.35 - 0.25 * smoothstep(-0.5, 1.5, p[:, 2])       # the skirt's waist under the hem
        t = tweed_h(p[sk])
        r["col"][sk] = check_col(p[sk]) * 0.9 + 0.0 * t[:, None]
        r["rough"][sk] = 0.95
        arm = np.min(np.stack([np.linalg.norm(p - W.SHOULDERS[t], axis=1) for t in (1, -1)]), 0) < 1.35
        r["col"][arm] = PLUM_D * 1.1                                            # the armholes: no pale gap
        r["rough"][arm] = 0.93
        return r
    return C.bake_hi("Body", part, 512, paint, W.body_sdf, height=lambda q: pr.height(q, 0.5, (0, 1, 0), scrape=0.3))


# ------------------------------------------------------------------ CARDIGAN (the Jumper slot)
HEM_Y = 3.6


def _vneck(x, z):
    return 6.62 - 1.35 * smoothstep(0.95, 0.0, np.abs(x)) * smoothstep(-0.6, -1.5, z)


BUTTONS = [W._front_point(0.0, y) + V(0, 0, -0.14) for y in (5.55, 4.95, 4.35, 3.85)]


def cardigan_sdf(p):
    b = W.body_sdf(p)
    d = b - 0.1
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    hem = HEM_Y + 0.06 * np.sin(x * 1.3) - 0.25 * smoothstep(-0.5, 1.5, z)
    d = smax(d, hem - y, 0.03)
    neck = _vneck(x, z)
    d = smax(d, y - neck, 0.03)
    for s in (1, -1):
        d = smax(d, -(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.12)), 0.04)
    # the collar / front band: a raised strip along the V and down the centre front
    vband = np.maximum(np.abs(y - neck + 0.1) - 0.12, b - 0.18)
    cband = np.maximum(np.maximum(np.abs(x) - 0.2, b - 0.17), np.maximum(y - neck + 0.05, hem - y))
    cband = np.maximum(cband, z + 0.3)
    hband = np.maximum(np.abs(y - hem - 0.1) - 0.12, b - 0.16)
    cuffs = np.min(np.stack([np.maximum(np.abs(sdf.sph(p, W.SHOULDERS[s].astype(F32), 1.15)) - 0.1, b - 0.17)
                             for s in (1, -1)]), 0)
    d = np.minimum(d, np.minimum(np.minimum(vband, cband), np.minimum(hband, cuffs)))
    d = smax(d, -(W.ARMS_L(p) - 0.012), 0.08)
    d = smax(d, -(W.SEAT_L(p) - 0.006), 0.06)
    d = smax(d, -(W.thigh_sdf(p) - 0.012), 0.08)
    for bc in BUTTONS:
        btn = sdf.cyl(p, bc.astype(F32), (bc + V(0, 0.02, -0.12)).astype(F32), 0.19) - 0.04
        d = np.minimum(d, btn)
    return d


def quilt(q):
    q = np.asarray(q, np.float64)
    s = np.arctan2(q[:, 0], -q[:, 2]) * 2.3
    a, b = (s + q[:, 1]) / 0.62, (s - q[:, 1]) / 0.62
    la = np.abs(a - np.round(a))
    lb = np.abs(b - np.round(b))
    line = np.exp(-(np.minimum(la, lb) / 0.06) ** 2)
    puff = 0.012 * (1 - 4 * np.minimum(la, lb) ** 2)
    knit = 0.003 * np.abs(np.sin(q[:, 0] * 60) * np.sin(q[:, 1] * 60))
    return -0.018 * line + puff * 0.4 + knit


def build_cardigan():
    part = C.organic(cardigan_sdf, (-3.75, 3.2, -3.3), (3.75, 7.0, 2.6), 0.035, 2500, smooth=3)
    bz = [np.asarray(b) for b in BUTTONS]

    def in_band(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        hem = HEM_Y + 0.06 * np.sin(x * 1.3) - 0.25 * smoothstep(-0.5, 1.5, z)
        neck = _vneck(x, z)
        return (np.abs(y - neck + 0.1) < 0.13) | ((np.abs(x) < 0.21) & (z < -0.3)) | (np.abs(y - hem - 0.1) < 0.13)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(PLUM, (len(p), 1)) * (1 + 0.07 * sdf.fbm(p.astype(F32), 0.25, 3, 370))[:, None]
        h = quilt(p)
        band = in_band(p)
        col *= np.where(band, 0.92, 0.9 + 6.0 * h)[:, None]
        rough = np.full(len(p), 0.93)
        metal = np.zeros(len(p))
        for bc in bz:
            m = (np.linalg.norm(p - bc, axis=1) < 0.3) & (p[:, 2] < bc[2] + 0.05)
            r = np.hypot(p[m, 0] - bc[0], p[m, 1] - bc[1])
            col[m] = BRASS * (0.8 + 0.35 * smoothstep(0.2, 0.05, r))[:, None]
            rough[m] = 0.35
            metal[m] = 0.9
        occ = C.ao(cardigan_sdf, p, n)
        col = mix(col, col * PLUM_D / PLUM, np.clip((1 - occ) * 1.2, 0, 0.8))
        return dict(col=col, rough=rough, metal=metal)

    def height(q):
        rib = 0.007 * np.abs(np.sin(np.arctan2(q[:, 0], -q[:, 2]) * 70 + q[:, 1] * 0.0))
        return np.where(in_band(q), rib, quilt(q))
    return C.bake_hi("Jumper", part, 1024, paint, cardigan_sdf, height=height, reach=0.06)


# ------------------------------------------------------------------ ARMS (Mortimer's arm shapes in cardigan sleeves)
def knit_h(q):
    q = np.asarray(q, np.float64)
    return 0.004 * np.abs(np.sin(q[:, 0] * 40) * np.sin(q[:, 1] * 40 + q[:, 2] * 40)) \
        + 0.004 * sdf.fbm(q.astype(F32), 0.2, 2, 380).astype(np.float64)


def sleeve_paint(fn, seed, cuff_x=None, s=1):
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(PLUM, (len(p), 1)) * (1 + 0.07 * sdf.fbm(p.astype(F32), 0.25, 3, seed))[:, None]
        occ = C.ao(fn, p, n)
        col = mix(col, col * PLUM_D / PLUM, np.clip((1 - occ) * 1.3, 0, 0.8))
        if cuff_x is not None:
            c = np.abs(p[:, 0] * s - cuff_x) < 0.2
            col[c] *= 0.88 + 0.12 * np.abs(np.sin(np.arctan2(p[c, 1] - 5.7, p[c, 2]) * 14))[:, None]
        return dict(col=col, rough=np.full(len(p), 0.93))
    return paint


CLAW = C.rgb(40, 32, 30)
STOCK_B = None          # a second stocking colour: horizontal stripes
MITTEN = False          # True: the fingers melt into one knitted mitten (the thumb stays free), no claws


def _fingers():
    """(base, knuckle, tip) of four short rounded fingers and the thumb, authored for the right hand (palm down,
    arm along +X at y 5.7, z 0). The fingers curl down 45 deg past the knuckle, so when the wrist curls 80 deg round
    the grip they close round the fork handle; the thumb sits on the front (-Z) side and hooks under."""
    A = W.A_WR
    out = []
    for z in (-0.3, -0.1, 0.1, 0.3):
        L = 0.2 if abs(z) > 0.2 else 0.24
        base = V(A + 0.7 - 0.08 * abs(z) / 0.3, 5.66, z * 1.05)
        kn = base + V(L, -0.02, z * 0.15)
        tip = kn + V(0.2 * np.cos(np.radians(50)), -0.2 * np.sin(np.radians(50)), 0)
        out.append((base, kn, tip, 0.1))
    tb = V(A + 0.28, 5.62, -0.36)
    out.append((tb, tb + V(0.2, -0.05, -0.2), tb + V(0.36, -0.2, -0.16), 0.11))
    return out


FINGERS5 = _fingers()


def claw_sdf(q):
    d = np.full(len(q), 9.0, F32)
    for base, kn, tip, r in FINGERS5:
        dv = (tip - kn) / np.linalg.norm(tip - kn)
        d = np.minimum(d, sdf.cap(q, (tip - dv * 0.02).astype(F32), (tip + dv * 0.1).astype(F32), 0.055, 0.02))
    return d


def hand_sdf(s):
    """A sculpted paw: a soft palm with a wrist going into the cuff, four separate short fingers, a thumb, claws."""
    A = W.A_WR

    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        wrist = sdf.cap(q, V(A - 0.3, 5.7, 0).astype(F32), V(A + 0.15, 5.68, 0).astype(F32), 0.32, 0.34)
        palm = ell(q, (A + 0.42, 5.66, 0.0), (0.42, 0.19, 0.44))
        d = smin(wrist, palm, 0.18)
        fing = np.full(len(q), 9.0, F32)
        for base, kn, tip, r in FINGERS5:
            f = smin(sdf.cap(q, base.astype(F32), kn.astype(F32), r, r * 0.92),
                     sdf.cap(q, kn.astype(F32), tip.astype(F32), r * 0.92, r * 0.8), 0.04)
            fing = smin(fing, f, 0.16) if MITTEN else np.minimum(fing, f)   # separate fingers (or one mitten)
        d = smin(d, fing, 0.06)
        if not MITTEN:
            d = np.minimum(d, claw_sdf(q))
        d = d - 0.012 * gauss(q[:, 0] - (A + 0.66), 0.03) * (q[:, 1] > 5.7)   # knuckle crease
        return d + 0.003 * sdf.fbm(p, 0.15, 2, 396)
    return fn


def build_arm(s):
    tag = "R" if s == 1 else "L"
    A_EL, A_WR = W.A_EL, W.A_WR
    out = []
    fu0 = W.upper_sdf(s)

    def fu(p):
        x = p[:, 0] * s
        top = 5.7 + 0.5 + 0.12 * smoothstep(1.6, W.A_EL, x)          # a sloping, slimmer shoulder cap
        q = p.copy()
        k = 1.0 / (0.8 + 0.2 * smoothstep(1.6, W.A_EL, x))                # slimmer at the shoulder cap
        q[:, 1] = 5.7 + (p[:, 1] - 5.7) * k
        q[:, 2] = p[:, 2] * k
        return smax(fu0(q) / k, (p[:, 1] - top).astype(F32), 0.3)
    lo, hi = V(min(0.3 * s, (A_EL + 1.0) * s), 4.3, -1.3), V(max(0.3 * s, (A_EL + 1.0) * s), 7.0, 1.3)
    part = C.organic(fu, lo, hi, 0.035, 850, smooth=4)
    out.append(C.bake_hi("Upper" + tag, part, 512, sleeve_paint(fu, 390 + s), fu, height=knit_h))
    base_l = W.lower_sdf(s)
    cx = A_WR - 0.2

    def fl(p):
        q = p.copy()
        q[:, 0] *= s
        ring = np.hypot(np.hypot(q[:, 1] - 5.7, q[:, 2] / 1.1) - 0.44, (q[:, 0] - cx) / 1.0) - 0.13   # ribbed cuff
        return smin(base_l(p), ring.astype(F32), 0.05)
    lo, hi = V(min((A_EL - 0.8) * s, (A_WR + 0.4) * s), 4.9, -0.85), V(max((A_EL - 0.8) * s, (A_WR + 0.4) * s), 6.5, 0.85)
    part = C.organic(fl, lo, hi, 0.028, 700, smooth=4)

    def lh(q):
        c = np.abs(q[:, 0] * s - cx) < 0.2
        rib = 0.008 * np.abs(np.sin(np.arctan2(q[:, 1] - 5.7, q[:, 2]) * 14))
        return np.where(c, rib, knit_h(q))
    out.append(C.bake_hi("Lower" + tag, part, 512, sleeve_paint(fl, 394 + s, cx, s), fl, height=lh))
    ft = hand_sdf(s)
    lo, hi = V(min((A_WR - 0.5) * s, (A_WR + 1.35) * s), 5.0, -1.0), V(max((A_WR - 0.5) * s, (A_WR + 1.35) * s), 6.15, 0.75)
    part = C.organic(ft, lo, hi, 0.014, 780, smooth=2)
    tp = _freeze(paint_with(SKIN, ft, None, seed=398 + s, rough=0.6), SKIN * 0.55)

    def tip_paint(p, n):
        r = tp(p, n)
        q = p.copy()
        q[:, 0] *= s
        m = (claw_sdf(q.astype(F32)) < 0.01) & (not MITTEN)
        r["col"][m] = CLAW
        r["rough"][m] = 0.3
        pad = (q[:, 1] < 5.52) & (np.abs(q[:, 0] - (A_WR + 0.42)) < 0.34) & (np.abs(q[:, 2]) < 0.34)
        r["col"][pad] *= 0.82                                              # a darker palm pad underneath
        return r
    out.append(C.bake_hi("Tip" + tag, part, 512, tip_paint, ft, height=lambda q: W.leather(q, 399 + s, 0.25)))
    for nd in out:
        nd["v"] = nd["v"] + W.ARM_D(s)
    return out


# ------------------------------------------------------------------ LEGS (Mortimer's leg shapes: tweed skirt, stockings, shoes)
def check_col(p):
    """Navy / grey check: light grey bands every 0.36 studs in two directions over the navy-grey ground."""
    p = np.asarray(p, np.float64)
    a = np.abs(np.sin((p[:, 0] + 0.3 * p[:, 2]) * np.pi / 0.36))
    b = np.abs(np.sin((p[:, 1] - 0.3 * p[:, 2]) * np.pi / 0.36))
    band = (smoothstep(0.92, 0.98, a) + smoothstep(0.92, 0.98, b)) * 0.5
    col = mix(np.tile(TWEED, (len(p), 1)), np.tile(TWEED_B, (len(p), 1)), band[:, None])
    return col * (0.9 + 0.15 * tweed_h(p) / 0.008)[:, None]


def tweed_h(q):
    q = np.asarray(q, np.float64)
    a = np.floor(q[:, 1] / 0.14)
    her = np.abs(np.sin((q[:, 0] + q[:, 2]) * 30 * np.where(a % 2 == 0, 1, -1) + q[:, 1] * 30))
    return 0.004 * her + 0.004 * sdf.fbm(q.astype(F32), 0.08, 2, 400).astype(np.float64)


def build_legs():
    out = []
    for s, tag in ((1, "R"), (-1, "L")):
        fn2 = lambda p, s=s: W.shin_sdf(p, s)  # noqa: E731
        a = W.ANKLE[s]
        lo, hi = a + V(-0.7, -0.75, -1.2), W.KNEE[s] + V(0.7, 0.65, 0.7)
        part = C.organic(fn2, np.minimum(lo, hi), np.maximum(lo, hi), 0.022, 820, smooth=3)

        def shoe_mask(p, s=s, a=a):
            ps = p.astype(F32)
            m = (W.slipper_sdf(ps, s) < W.shin_sdf_no_slipper(ps, s) + 0.01) & (p[:, 1] < a[1] + 0.02)
            return m, m & (p[:, 1] < a[1] - 0.47)

        def sp(p, n, fn2=fn2, a=a, shoe_mask=shoe_mask, s=s):
            p = np.asarray(p, np.float64)
            m, sole = shoe_mask(p)
            rib = np.abs(np.sin(np.arctan2(p[:, 0] - a[0], p[:, 2] - a[2]) * 18))
            col = np.tile(STOCK, (len(p), 1)) * (0.9 + 0.12 * rib)[:, None]
            if STOCK_B is not None:                 # striped stockings (Bartleby)
                col[(np.floor(p[:, 1] / 0.2) % 2) == 0] = STOCK_B
            col *= (1 + 0.08 * sdf.fbm(p.astype(F32), 0.1, 2, 402)).astype(np.float64)[:, None]
            leather = np.tile(SHOE, (len(p), 1)) * (1 + 0.15 * sdf.fbm(p.astype(F32), 0.2, 3, 403)).astype(np.float64)[:, None]
            x, z = p[:, 0] - a[0], p[:, 2] - a[2]
            yl = p[:, 1] - a[1]
            lace = m & (np.abs(x) < 0.16) & (z < -0.2) & (z > -0.62) & (yl > -0.3) \
                & (np.abs(np.sin((z + yl) * 30)) > 0.55)
            leather[lace] = LACE
            leather[sole] = C.rgb(40, 30, 26)
            col[m] = leather[m]
            k = W.KNEE[s]
            hemy = k[1] - 0.3 + 0.05 * np.sin((p[:, 0] - k[0]) * 9)
            sk = p[:, 1] > hemy                                                  # the skirt's hem over the knee
            tw = check_col(p)
            del sk, tw                              # the Lap covers the knees now
            occ = C.ao(fn2, p, n)
            col *= (0.55 + 0.45 * occ)[:, None]
            return dict(col=col, rough=np.where(m, np.where(sole, 0.8, 0.4), 0.95))

        def sh(q, a=a, shoe_mask=shoe_mask):
            m, _ = shoe_mask(q)
            rib = 0.006 * np.abs(np.sin(np.arctan2(q[:, 0] - a[0], q[:, 2] - a[2]) * 18))
            return np.where(m, 0.003 * sdf.fbm(q.astype(F32), 0.1, 2, 404).astype(np.float64), rib)
        out.append(C.bake_hi("Shin" + tag, part, 512, sp, fn2, height=sh))
    return out


# ------------------------------------------------------------------ LAP (one piece of skirt cloth, root frame)
LAP_TOP = 4.15


def lap_sdf(p):
    """The skirt from under the cardigan hem over the lap and both knees as one piece: the thighs inflated, a lap
    panel between them and a drape bar from knee to knee, kept out of the seat. Tucked up high under the hem, so
    leaning never opens a gap; the hem ends just past the knees (the shins' knee caps turn inside it)."""
    th = W.thigh_sdf(p) - 0.1
    lap = ell(p, (0, 3.42, -1.6), (2.3, 0.58, 1.45))
    sag = ell(p, (0, 3.02, -2.95), (1.45, 0.5, 0.42))                       # cloth hanging between the knees
    knees = W.cap(p, W.KNEE[1] + V(0, 0.05, 0), W.KNEE[-1] + V(0, 0.05, 0), 0.56, 0.56)
    d = smin(smin(smin(th, lap, 0.35), knees, 0.3), sag, 0.35)
    d = smax(d, p[:, 1] - LAP_TOP, 0.05)
    d = smax(d, -(W.SEAT_L(p) - 0.01), 0.06)
    x, z = p[:, 0], p[:, 2]
    d = d + 0.025 * np.sin(x * 5.0) * smoothstep(-2.2, -3.4, z) * gauss(np.abs(x) - 1.2, 1.0)   # soft drape folds
    return d


def build_lap():
    part = C.organic(lap_sdf, (-3.4, 2.4, -3.9), (3.4, 4.4, 1.2), 0.03, 1000, smooth=3)

    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = check_col(p)
        occ = C.ao(lap_sdf, p, n)
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=np.full(len(p), 0.95))
    return C.bake_hi("Lap", part, 1024, paint, lap_sdf, height=tweed_h, reach=0.06)


# ------------------------------------------------------------------ main
BUILDERS = {
    "Body": lambda: [build_body()],
    "Head": lambda: [build_head()],
    "Muzzle": lambda: [build_muzzle()],
    "Quills": lambda: [build_quills()],
    "Glasses": lambda: [build_glasses()],
    "Face": build_face_bits,
    "Arms": lambda: build_arm(1) + build_arm(-1),
    "Jumper": lambda: [build_cardigan()],
    "Legs": build_legs,
    "Lap": lambda: [build_lap()],
}

PIVOTS = dict(W.PIVOTS)
PIVOTS.update({"Muzzle": MOUS_ROOT.tolist(), "Glasses": V(0, 8.05, GZ).tolist()})
for k in ("TuskR", "TuskL", "HatBase", "Bobble"):
    PIVOTS.pop(k, None)

PKL = os.path.join(C.OUT, "prudence_nodes.pkl")


def main(which):
    nodes = pickle.load(open(PKL, "rb")) if os.path.exists(PKL) else {}
    for k in ("ThighR", "ThighL"):
        nodes.pop(k, None)                 # hidden inside the Lap: not exported
    for k in which or BUILDERS:
        print(k, flush=True)
        for nd in BUILDERS[k]():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print({k: len(v["f"]) for k, v in sorted(nodes.items())})
    print("nodes:", len(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
