#!/usr/bin/env python3
"""Mortimer, the starter walrus (game 009). Owner: world-builder.

FRAME = the shared seat frame (Theme.Rig): origin = the seat (tub) centre on the floor, +Y up, Mortimer faces -Z,
studs. Sides: "L" = Mortimer's own left = -X, "R" = +X. Rig numbers: hip pivot (0, 3.2, 0), shoulders (+-1.6, 6.4, 0),
upper arm 2.2, forearm 2.0, hand 0.9, head pivot height 7.4, tub rim top 3.0.

Nodes (one MeshPart each; names are the Luau API). Every node is authored in the BIND pose (arms straight out to the
sides at shoulder height, palms down, lids half closed):
  Body            pear: hips in the tub, belly over the front rim, chest, a fat collar the head sits in
  Head            cranium, jowls, muzzle, nostrils, pouting lower lip, glossy bead eyes
  Moustache       two-lobed whisker pad with pressed bristle dimples (puff = scale about its root)
  TuskL / TuskR   ivory, TuskL chipped short
  BrowL / BrowR   clay sausages (rotate about their middle, along the face normal)
  LidL / LidR     heavy hooded lids (rotate about X through the eye centre)
  Hat, Bobble     too-small knitted felt hat (saffron, one navy stripe) and its bobble
  UpperR/L, LowerR/L, TipR/L   flipper: upper arm, forearm + paddle (palm pale), curling tip with 5 nails
Pivots go to out/walrus.json "extra".

    python3 games/009-cake-reach/assets/walrus/build.py [node ...]     # build (all or some nodes) -> out/walrus_nodes.pkl
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T, V, F32, smoothstep, mix  # noqa: E402

HIDE, HIDE_L, HIDE_D = T["Hide"], T["HideLight"], T["HideDark"]
IVORY, EYE, KNIT, NAVY = T["Ivory"], T["EyeBlack"], T["Knit"], T["Navy"]
LIP = C.rgb(150, 82, 84)
CINNAMON = np.array([0.95, 0.86, 0.78])

# ------------------------------------------------------------------ rig numbers
HIP = V(0, 3.2, 0)
NECK = V(0, 7.4, -0.1)
SH = {s: V(1.6 * s, 6.4, 0) for s in (1, -1)}
EL = {s: V(3.8 * s, 6.4, 0) for s in (1, -1)}
WR = {s: V(5.8 * s, 6.4, 0) for s in (1, -1)}
GRIP = {s: V(6.55 * s, 6.25, 0) for s in (1, -1)}
EYE_C = {s: V(0.6 * s, 7.98, -1.39) for s in (1, -1)}
EYE_R = 0.19
LID_R = 0.235
BROW_MID = {s: V(0.63 * s, 8.24, -1.31) for s in (1, -1)}
MOUS_ROOT = V(0, 7.15, -1.6)
HAT_BASE = V(0.15, 8.5, -0.28)
HAT_TILT = (C.rot((0, 0, 1), -9) @ C.rot((1, 0, 0), -7))
TUSK_ROOT = {s: V(0.4 * s, 6.72, -1.82) for s in (1, -1)}


def ell(p, c, r):
    return sdf.ell(p, V(*c).astype(F32), V(*r).astype(F32))


def rell(p, c, r, R):
    q = ((p - V(*c)) @ np.asarray(R)).astype(F32)
    return sdf.ell(q, np.zeros(3, F32), V(*r).astype(F32))


def cap(p, a, b, r1, r2=None):
    return sdf.cap(p, V(*a).astype(F32), V(*b).astype(F32), r1, r2)


def smin(a, b, k):
    return sdf.smin(a, b, k)


def smax(a, b, k):
    return sdf.smax(a, b, k)


def chain(p, pts, rads, k=0.05):
    d = None
    for i in range(len(pts) - 1):
        v = cap(p, pts[i], pts[i + 1], rads[i], rads[i + 1])
        d = v if d is None else smin(d, v, k)
    return d


def gauss(x, w):
    return np.exp(-(x / w) ** 2)


# ------------------------------------------------------------------ clay surface (height field for the normal map)
class Prints:
    """Thumbprints (a shallow dish with concentric ridges), tool scrapes and warts, at points on a surface."""

    def __init__(self, verts, n_prints, seed, r=(0.28, 0.5), warts=0, ridge=0.065):
        rng = np.random.default_rng(seed)
        idx = rng.choice(len(verts), n_prints + warts, replace=False)
        self.c = verts[idx[:n_prints]]
        self.r = rng.uniform(*r, n_prints)
        self.sq = rng.uniform(0.7, 1.0, n_prints)      # elliptical squash
        self.ax = rng.normal(size=(n_prints, 3))
        self.ax /= np.linalg.norm(self.ax, axis=1, keepdims=True)
        self.w = verts[idx[n_prints:]]
        self.ridge = ridge
        self.seed = seed

    def smooth_mask(self, p):
        m = np.zeros(len(p))
        for c, r in zip(self.c, self.r):
            d = np.linalg.norm(p - c, axis=1)
            m = np.maximum(m, 1 - smoothstep(r * 0.5, r, d))
        return m

    def height(self, p, amp=1.0, scrape_dir=(0, 1, 0), scrape=1.0):
        p = np.asarray(p, np.float64)
        h = 0.010 * sdf.fbm(p.astype(F32), 0.55, 3, self.seed).astype(np.float64)
        # tool scrapes: streaks stretched across scrape_dir (they run around the form)
        sd = np.asarray(scrape_dir, np.float64)
        sd /= np.linalg.norm(sd)
        q = p + sd[None] * (p @ sd)[:, None] * 7.0
        h += scrape * 0.0005 * sdf.vnoise((q * 1.0).astype(F32), 0.09, self.seed + 3).astype(np.float64)
        h += scrape * 0.0003 * sdf.vnoise((q * 1.0).astype(F32), 0.035, self.seed + 5).astype(np.float64)
        for c, r, sq, ax in zip(self.c, self.r, self.sq, self.ax):
            dv = p - c
            dv = dv - np.outer(dv @ ax, ax) * (1 - sq)
            d = np.linalg.norm(dv, axis=1)
            win = 1 - smoothstep(r * 0.55, r, d)
            ang = np.arctan2(dv @ np.cross(ax, [0.3, 1, 0.1]), dv @ np.cross(ax, np.cross(ax, [0.3, 1, 0.1])))
            part = smoothstep(-0.2, 0.6, np.sin(ang + c[0] * 7))
            h += win * (-0.009 * (1 - (d / r) ** 2) + 0.0016 * part * np.sin(2 * np.pi * d / self.ridge))
        for c in self.w:
            d = np.linalg.norm(p - c, axis=1)
            h += 0.035 * gauss(d, 0.055)
        return h * amp


def crease_shade(fn, p, n, strength=0.6):
    """Baked AO in the creases, tinted toward HideDark."""
    occ = C.ao(fn, p, n)
    return occ, strength


def clay_paint(fn, base, prints=None, light=None, light_w=None, var=0.06, rough=0.75, seed=1):
    """Hide clay: +-6 % colour variation, warm-dark crease AO, specks, glossier thumb-smoothed patches."""
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        if light is not None:
            col = mix(col, np.tile(light, (len(p), 1)), light_w(p, n))
        v = sdf.fbm(p.astype(F32), 0.9, 3, seed + 11).astype(np.float64)
        col = col * (1 + var * v)[:, None]
        cin = smoothstep(-0.1, 0.5, sdf.fbm(p.astype(F32), 1.4, 2, seed + 7).astype(np.float64))
        col = mix(col, col * CINNAMON, 0.35 * cin)
        col = col * (1 + 0.025 * sdf.vnoise(p.astype(F32), 0.12, seed + 13))[:, None]
        occ = C.ao(fn, p, n)
        crease = np.clip(1 - occ, 0, 1) ** 0.8
        col = mix(col, col * HIDE_D / HIDE * 0.8, np.clip(crease * 1.3, 0, 0.85))
        speck = sdf.cellular(p.astype(F32), 0.07, seed + 17)
        col = col * (1 - 0.18 * (speck < 0.12))[:, None]
        r = np.full(len(p), rough) + 0.05 * v
        if prints is not None:
            r = r - 0.16 * prints.smooth_mask(p)
        r = r + 0.1 * crease
        return dict(col=col, rough=r)
    return paint


# ------------------------------------------------------------------ BODY
def tub_wall(p):
    """The tub's wall and rolled rim (approximate SDF): the belly is squashed where it meets them."""
    a, b, e = 3.98, 2.08, 2.7
    q = (np.abs(p[:, 0]) / a) ** e + (np.abs(p[:, 2]) / b) ** e
    se = (q ** (1 / e) - 1) * b
    shell = np.abs(se + 0.06) - 0.12
    return np.maximum(shell, p[:, 1] - 3.12)


def body_sdf(p):
    hips = ell(p, (0, 2.45, 0.35), (2.75, 1.5, 1.72))
    belly = ell(p, (0, 3.95, -0.45), (3.2, 2.05, 2.25))
    chest = ell(p, (0, 5.55, -0.05), (2.5, 1.7, 1.85))
    collar = ell(p, (0, 6.72, -0.2), (1.85, 0.55, 1.6))
    d = smin(hips, belly, 0.7)
    d = smin(d, chest, 0.9)
    d = smin(d, collar, 0.35)
    over = ell(p, (0, 3.0, -2.3), (2.2, 0.58, 0.55))
    d = smin(d, over, 0.6)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    # the fold where the chest sags onto the belly: a smile-shaped crease across the front and round the sides
    yc = 4.95 - 0.35 * np.clip(1 - (x / 2.8) ** 2, 0, 1) + 0.05 * np.sin(x * 2.1)
    front = smoothstep(0.6, -0.8, z)
    d = d + 0.07 * gauss(y - yc, 0.07) * front
    # a softer second roll under it on the sides (love handles)
    yc2 = 3.75 + 0.12 * np.abs(x)
    d = d + 0.045 * gauss(y - yc2, 0.08) * smoothstep(1.6, 2.6, np.abs(x)) * smoothstep(1.5, -0.5, z)
    # neck rolls under the collar at the back and sides
    d = d + 0.05 * gauss(y - 6.38, 0.06) * smoothstep(-0.4, 0.6, z + 0.4 * np.abs(x))
    # the rim presses a groove into the belly
    d = smax(d, -(tub_wall(p) - 0.02), 0.16)
    d = d + 0.012 * sdf.fbm(p, 0.7, 2, 3)
    return d


def build_body():
    lo, hi = (-3.6, 1.3, -3.2), (3.6, 7.45, 2.4)
    part = C.organic(body_sdf, lo, hi, 0.045, 9000, smooth=4)
    pr = Prints(part.v, 9, 21, warts=4)
    belly_light = lambda p, n: 0.35 * smoothstep(0.0, -2.0, p[:, 2]) * smoothstep(5.4, 3.0, p[:, 1])  # noqa: E731
    paint = clay_paint(body_sdf, HIDE, pr, light=HIDE_L, light_w=belly_light, seed=21)
    return C.bake("Body", part, 1024, paint, height=lambda q: pr.height(q, 1.0, (0, 1, 0)), hscale=1.0)


# ------------------------------------------------------------------ HEAD
def head_sdf(p, eyes=True):
    cran = ell(p, (0, 7.78, -0.3), (1.5, 0.95, 1.3))
    base = ell(p, (0, 6.95, -0.25), (1.55, 0.62, 1.35))
    d = smin(cran, base, 0.45)
    for s in (1, -1):
        d = smin(d, ell(p, (0.92 * s, 7.05, -0.9), (0.78, 0.72, 0.78)), 0.4)
    d = smin(d, ell(p, (0, 7.2, -1.25), (1.08, 0.66, 0.72)), 0.35)
    # pouting lower lip under the moustache
    d = smin(d, ell(p, (0, 6.4, -1.62), (0.36, 0.19, 0.34)), 0.12)
    for s in (1, -1):
        # eye sockets and a brow-fold bulge above each eye
        d = smax(d, -sdf.sph(p, V(*EYE_C[s]).astype(F32), 0.225), 0.05)
        d = smin(d, ell(p, (0.62 * s, 8.2, -1.22), (0.36, 0.12, 0.18)), 0.12)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    # forehead worry creases
    d = d + 0.018 * gauss(y - 8.52 - 0.04 * np.cos(x * 3), 0.025) * smoothstep(-0.5, -1.2, z) * (np.abs(x) < 0.9)
    d = d + 0.014 * gauss(y - 8.64 - 0.05 * np.cos(x * 3), 0.022) * smoothstep(-0.4, -1.1, z) * (np.abs(x) < 0.7)
    d = d + 0.008 * sdf.fbm(p, 0.5, 2, 5)
    if eyes:
        for s in (1, -1):
            d = np.minimum(d, sdf.sph(p, V(*EYE_C[s]).astype(F32), EYE_R))
    return d


def build_head():
    lo, hi = (-1.85, 6.2, -2.1), (1.85, 8.85, 1.2)
    part = C.organic(head_sdf, lo, hi, 0.028, 8000, smooth=3)
    pr = Prints(part.v[(part.v[:, 2] > -1.0) | (part.v[:, 1] > 8.2)], 6, 33, r=(0.22, 0.4), warts=3)

    def muzzle_w(p, n):
        m = smoothstep(-0.9, -1.5, p[:, 2]) * smoothstep(7.9, 7.4, p[:, 1])
        return 0.75 * m

    base = clay_paint(lambda q: head_sdf(q, False), HIDE, pr, light=HIDE_L, light_w=muzzle_w, seed=33)

    def paint(p, n):
        r = base(p, n)
        col, rough = r["col"], r["rough"]
        for s in (1, -1):
            d = np.linalg.norm(p - EYE_C[s], axis=1)
            e = d < EYE_R + 0.012
            col[e] = EYE * 1.0
            rough[e] = 0.06
            gl = np.linalg.norm(p - (EYE_C[s] + V(-0.07, 0.09, -0.15)), axis=1) < 0.035
            gl2 = np.linalg.norm(p - (EYE_C[s] + V(-0.06, -0.05, -0.17)), axis=1) < 0.022
            col[e & gl] = C.rgb(200, 205, 215)
            col[e & gl2] = C.rgb(150, 160, 175)
        lip = ell(p.astype(F32), (0, 6.4, -1.62), (0.38, 0.21, 0.36)) < 0.01
        col[lip] = mix(col[lip], np.tile(LIP, (lip.sum(), 1)), 0.55)
        return dict(col=col, rough=rough)

    def height(q):
        h = pr.height(q, 0.8, (0, 1, 0))
        for s in (1, -1):
            d = np.linalg.norm(q - EYE_C[s], axis=1)
            h = np.where(d < EYE_R + 0.01, 0.0, h)
        return h

    return C.bake("Head", part, 1024, paint, height=height)


# ------------------------------------------------------------------ MOUSTACHE
def mous_sdf(p):
    d = None
    for s in (1, -1):
        R = C.rot((0, 0, 1), -14 * s) @ C.rot((0, 1, 0), 18 * s)
        lobe = rell(p, (0.54 * s, 6.95, -1.8), (0.8, 0.5, 0.35), R)
        droop = rell(p, (0.95 * s, 6.68, -1.6), (0.4, 0.4, 0.32), R)
        lobe = smin(lobe, droop, 0.18)
        d = lobe if d is None else smin(d, lobe, 0.1)
    x = p[:, 0]
    d = d + 0.05 * gauss(x, 0.05) * smoothstep(-1.6, -2.1, p[:, 2])
    d = d + 0.006 * sdf.fbm(p, 0.3, 2, 9)
    return d


def bristle(p):
    # whisker dimples in staggered, slightly wavy rows that follow each lobe (pressed with a stick, not hairs)
    p = np.asarray(p, np.float64)
    s = np.where(p[:, 0] >= 0, 1.0, -1.0)
    lx = p[:, 0] - 0.54 * s
    ly = p[:, 1] - 6.95
    rad = np.hypot(lx / 1.5, ly)
    ang = np.arctan2(ly, lx * s)
    row = rad / 0.095
    ri = np.floor(row + 0.5)
    k = np.maximum(ri, 1) * 2.2
    col = ang / (2 * np.pi) * k * 2.4 + ri * 0.5
    jit = 0.12 * np.sin(ri * 12.9 + np.floor(col + 0.5) * 7.3)
    du = (col - np.floor(col + 0.5) + jit) * (2 * np.pi * np.maximum(rad, 0.05)) / (k * 2.4) * 1.5
    dv = (row - ri) * 0.095
    dd = np.hypot(du, dv)
    keep = (ri >= 1) & (ly < 0.25 + 0.1 * np.abs(lx))
    return -0.02 * (1 - smoothstep(0.012, 0.03, dd)) * keep


def build_moustache():
    lo, hi = (-1.45, 6.2, -2.4), (1.45, 7.65, -1.0)
    part = C.organic(mous_sdf, lo, hi, 0.022, 5000, smooth=3)
    base_c = mix(HIDE_L[None], HIDE[None], 0.18)[0]

    def paint(p, n):
        col = np.tile(base_c, (len(p), 1))
        v = sdf.fbm(p.astype(F32), 0.5, 3, 43).astype(np.float64)
        col *= (1 + 0.06 * v)[:, None]
        pit = -bristle(p) / 0.018
        front = smoothstep(-1.65, -2.0, p[:, 2])
        col = mix(col, col * 0.62, pit * 0.7 * front)
        occ = C.ao(mous_sdf, p, n)
        col = mix(col, col * HIDE_D / HIDE * 0.75, np.clip((1 - occ) * 1.4, 0, 0.8))
        return dict(col=col, rough=0.78 + 0.1 * pit)

    def height(q):
        front = smoothstep(-1.6, -1.95, q[:, 2])
        return bristle(q) * front + 0.006 * sdf.fbm(q.astype(F32), 0.12, 2, 45)

    return C.bake("Moustache", part, 512, paint, height=height)


# ------------------------------------------------------------------ TUSKS
def tusk_pts(s):
    r = TUSK_ROOT[s]
    pts = [r, r + V(0.04 * s, -0.55, -0.2), r + V(0.03 * s, -1.15, -0.34), r + V(-0.02 * s, -1.68, -0.38),
           r + V(-0.07 * s, -2.05, -0.3)]
    rads = [0.19, 0.175, 0.145, 0.1, 0.05]
    return pts, rads


def tusk_sdf(s):
    pts, rads = tusk_pts(s)

    def fn(p):
        d = chain(p, pts, rads, 0.04)
        if s == -1:
            # chipped: a slanted, slightly jagged break
            n = C.V(0.35, 1.0, -0.25)
            n /= np.linalg.norm(n)
            pl = (p - (TUSK_ROOT[s] + V(0, -0.95, -0.18))) @ n.astype(F32)
            pl = pl + 0.025 * sdf.vnoise(p, 0.06, 7)
            d = smax(d, -pl, 0.015)
        return d
    return fn


def build_tusk(s):
    fn = tusk_sdf(s)
    r = TUSK_ROOT[s]
    lo, hi = r + V(-0.45, -2.3, -0.55), r + V(0.45, 0.25, 0.35)
    part = C.organic(fn, lo, hi, 0.018, 1400, smooth=3)

    def crack(p):
        a = np.abs(sdf.vnoise(p.astype(F32), 0.35, 50 + s).astype(np.float64))
        return 1 - smoothstep(0.0, 0.035, a)

    def paint(p, n):
        col = np.tile(IVORY, (len(p), 1))
        t = np.clip((r[1] - p[:, 1]) / 2.0, 0, 1)
        col = mix(col, col * C.rgb(214, 196, 160) / IVORY, 0.5 * (1 - t))   # a little yellower at the root
        col *= (1 + 0.04 * sdf.fbm(p.astype(F32), 0.3, 2, 52))[:, None]
        col = mix(col, col * 0.62, crack(p) * 0.6 * (t > 0.08))
        if s == -1:
            n_ = C.V(0.35, 1.0, -0.25)
            n_ /= np.linalg.norm(n_)
            pl = (p - (TUSK_ROOT[s] + V(0, -0.95, -0.18))) @ n_
            col = mix(col, col * C.rgb(230, 220, 200) / IVORY * 1.02, smoothstep(0.03, -0.01, -pl))
        return dict(col=col, rough=0.38 + 0.2 * crack(p))

    return C.bake("Tusk" + ("R" if s == 1 else "L"), part, 256, paint,
                  height=lambda q: -0.006 * crack(q) + 0.002 * sdf.fbm(q.astype(F32), 0.15, 2, 54))


# ------------------------------------------------------------------ BROWS
def brow_pts(s):
    m = BROW_MID[s]
    return [m + V(-0.36 * s, -0.04, -0.06), m, m + V(0.32 * s, -0.12, 0.2)], [0.13, 0.15, 0.09]


def build_brow(s):
    pts, rads = brow_pts(s)
    fn = lambda p: smax(chain(p, pts, rads, 0.08), head_sdf(p, False) - 0.17, 0.04) + 0.006 * sdf.fbm(p, 0.2, 2, 60 + s)  # noqa: E731
    m = BROW_MID[s]
    part = C.organic(fn, m - 0.62, m + 0.62, 0.016, 900, smooth=3)
    pr = Prints(part.v, 1, 61 + s, r=(0.12, 0.16))
    paint = clay_paint(fn, HIDE * 0.8, pr, seed=62 + s)
    return C.bake("Brow" + ("R" if s == 1 else "L"), part, 256, paint,
                  height=lambda q: pr.height(q, 0.7, (1, 0, 0)))


# ------------------------------------------------------------------ LIDS (authored half closed: edge at the eye's equator)
def lid_sdf(s):
    c = EYE_C[s]

    def fn(p):
        q = (p - c.astype(F32)) / F32([1.08, 1.0, 1.0])
        r = np.linalg.norm(q, axis=1)
        shell = np.abs(r - LID_R) - 0.03
        rq = np.hypot(np.hypot(q[:, 0], q[:, 2]) - LID_R, q[:, 1]) - 0.042     # the fat lid edge
        d = smin(shell, rq, 0.03)
        d = smax(d, -q[:, 1] - 0.045, 0.02)
        d = smax(d, head_sdf(p, False) - 0.19, 0.03)
        return d + 0.003 * sdf.fbm(p, 0.08, 2, 70 + s)
    return fn


def build_lid(s):
    fn = lid_sdf(s)
    c = EYE_C[s]
    part = C.organic(fn, c - 0.4, c + 0.4, 0.011, 1200, smooth=3)
    paint = clay_paint(fn, HIDE * 0.97, None, seed=72 + s)

    def p2(p, n):
        r = paint(p, n)
        q = p - c
        edge = smoothstep(0.03, -0.04, q[:, 1])
        r["col"] = mix(r["col"], r["col"] * 0.7, edge * 0.6)      # a darker line where the lid meets the eye
        return r
    return C.bake("Lid" + ("R" if s == 1 else "L"), part, 128, p2,
                  height=lambda q: 0.004 * sdf.fbm(q.astype(F32), 0.05, 2, 74))


# ------------------------------------------------------------------ HAT + BOBBLE (felt knit)
def hat_local(p):
    return ((p - HAT_BASE) @ HAT_TILT).astype(F32)


def hat_sdf(p):
    q = hat_local(p)
    dome = sdf.ell(q, V(0, 0.0, 0).astype(F32), V(0.94, 0.74, 0.9).astype(F32))
    dome = smax(dome, -q[:, 1] - 0.02, 0.05)
    rr = np.hypot(q[:, 0] / 0.94, q[:, 2] / 0.9)
    cuff = np.hypot((rr - 1.0) * 0.94, (q[:, 1] - 0.1) / 1.4) - 0.15
    d = smin(dome, cuff, 0.06)
    d = smax(d, -q[:, 1] - 0.1, 0.04)
    return d + 0.01 * sdf.fbm(p, 0.35, 2, 80)


def knit_height(p):
    q = hat_local(p).astype(np.float64)
    th = np.arctan2(q[:, 2], q[:, 0])
    y = q[:, 1]
    cuffm = smoothstep(0.32, 0.26, y)
    # stocking stitch: columns of V loops
    ncol = 34
    u = (th / (2 * np.pi) * ncol) % 1.0
    a = np.abs(u - 0.5) * 2
    loop = (y / 0.085 + a * 0.55) % 1.0
    vst = np.sin(np.pi * loop) ** 0.8 * (1 - a ** 6)
    # 2x2 rib on the cuff
    ur = (th / (2 * np.pi) * 48) % 1.0
    rib = np.abs(np.sin(np.pi * ur)) ** 0.6
    h = (1 - cuffm) * vst * 0.018 + cuffm * rib * 0.024
    h += 0.004 * sdf.fbm(p.astype(F32), 0.03, 2, 82)
    return h


def build_hat():
    part = C.organic(hat_sdf, HAT_BASE + V(-1.45, -0.6, -1.45), HAT_BASE + V(1.45, 1.1, 1.45), 0.03, 4000, smooth=3)

    def paint(p, n):
        q = hat_local(p).astype(np.float64)
        col = np.tile(KNIT, (len(p), 1))
        stripe = smoothstep(0.42, 0.45, q[:, 1]) * smoothstep(0.6, 0.57, q[:, 1])
        col = mix(col, np.tile(NAVY * 1.15, (len(p), 1)), stripe)
        h = knit_height(p)
        col *= (0.8 + 0.25 * h / 0.02)[:, None]
        col *= (1 + 0.05 * sdf.fbm(p.astype(F32), 0.2, 3, 84))[:, None]
        occ = C.ao(hat_sdf, p, n)
        col *= (0.55 + 0.45 * occ)[:, None]
        return dict(col=col, rough=0.95)

    return C.bake("Hat", part, 512, paint, height=knit_height, hscale=1.0)


BOBBLE_C = HAT_BASE + HAT_TILT @ V(0.0, 0.94, 0.0)


def bobble_sdf(p):
    d = sdf.sph(p, BOBBLE_C.astype(F32), 0.34)
    return d + 0.05 * sdf.fbm(p, 0.12, 3, 90) + 0.02 * sdf.vnoise(p, 0.04, 91)


def build_bobble():
    part = C.organic(bobble_sdf, BOBBLE_C - 0.55, BOBBLE_C + 0.55, 0.014, 1600, smooth=2)

    def paint(p, n):
        col = np.tile(KNIT * 1.04, (len(p), 1))
        fl = sdf.cellular(p.astype(F32), 0.09, 93) < 0.22
        col[fl] = NAVY * 1.2
        col *= (1 + 0.12 * sdf.fbm(p.astype(F32), 0.05, 2, 94))[:, None]
        occ = C.ao(bobble_sdf, p, n, (0.02, 0.05, 0.1))
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=0.97)

    return C.bake("Bobble", part, 256, paint,
                  height=lambda q: 0.012 * sdf.fbm(q.astype(F32), 0.03, 3, 95).astype(np.float64))


# ------------------------------------------------------------------ FLIPPERS (bind: right arm along +X, palm -Y)
def upper_sdf(s):
    a, b = SH[s], EL[s]

    def fn(p):
        d = cap(p, a, b, 0.84, 0.6)
        d = smin(d, sdf.sph(p, b.astype(F32), 0.6), 0.1)
        x = np.abs(p[:, 0])
        d = d + 0.04 * gauss(x - 3.35, 0.06) * smoothstep(6.4, 5.9, p[:, 1])     # a fold inside the elbow
        return d + 0.01 * sdf.fbm(p, 0.4, 2, 100 + s)
    return fn


def lower_sdf(s):
    e = EL[s]

    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        d = sdf.sph(q, V(3.8, 6.4, 0).astype(F32), 0.58)
        d = smin(d, cap(q, (3.8, 6.4, 0), (5.2, 6.38, 0), 0.58, 0.48), 0.1)
        pad = ell(q, (5.45, 6.36, 0), (0.62, 0.3, 0.66))
        d = smin(d, pad, 0.3)
        d = smax(d, q[:, 0] - 6.0, 0.08)
        return d + 0.008 * sdf.fbm(p, 0.3, 2, 110 + s)
    return fn


NAILS_Z = (-0.46, -0.24, 0.0, 0.24, 0.46)


def tip_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        d = ell(q, (6.2, 6.36, 0), (0.6, 0.24, 0.64))
        d = smin(d, ell(q, (5.82, 6.37, 0), (0.25, 0.27, 0.6)), 0.1)
        for i, z in enumerate(NAILS_Z):
            xn = 6.68 - 0.1 * abs(z)
            d = smin(d, ell(q, (xn, 6.44, z), (0.1, 0.06, 0.075)), 0.03)
        # digit grooves between the nails (top side)
        for z in (-0.35, -0.12, 0.12, 0.35):
            d = d + 0.02 * gauss(q[:, 2] - z, 0.03) * smoothstep(6.1, 6.5, q[:, 0])
        return d + 0.006 * sdf.fbm(p, 0.25, 2, 120 + s)
    return fn


def flipper_paint(fn, s, seed, nails=False):
    base = clay_paint(fn, HIDE, None, light=HIDE_L,
                      light_w=lambda p, n: 0.85 * smoothstep(0.1, -0.5, n[:, 1]) * smoothstep(4.9, 5.4, p[:, 0] * s),
                      seed=seed)

    def paint(p, n):
        r = base(p, n)
        if nails:
            q = p.copy()
            q[:, 0] *= s
            for z in NAILS_Z:
                xn = 6.68 - 0.1 * abs(z)
                m = ell(q.astype(F32), (xn, 6.44, z), (0.11, 0.07, 0.085)) < 0.004
                r["col"][m] = IVORY * C.rgb(200, 180, 150) / IVORY * 0.85
                r["rough"][m] = 0.4
        return r
    return paint


def build_flipper(s):
    tag = "R" if s == 1 else "L"
    out = []
    fu = upper_sdf(s)
    lo = np.minimum(SH[s], EL[s]) + V(-0.95, -0.95, -0.95)
    hi = np.maximum(SH[s], EL[s]) + V(0.95, 0.95, 0.95)
    part = C.organic(fu, lo, hi, 0.035, 2000, smooth=3)
    pr = Prints(part.v, 3, 130 + s)
    out.append(C.bake("Upper" + tag, part, 512, clay_paint(fu, HIDE, pr, seed=131 + s),
                      height=lambda q: pr.height(q, 1.0, (1, 0, 0))))
    fl = lower_sdf(s)
    lo = np.minimum(EL[s], WR[s]) + V(-0.75, -0.75, -0.85)
    hi = np.maximum(EL[s], WR[s]) + V(0.75, 0.75, 0.85)
    part = C.organic(fl, lo, hi, 0.03, 2000, smooth=3)
    pr2 = Prints(part.v, 2, 140 + s, r=(0.2, 0.32))
    out.append(C.bake("Lower" + tag, part, 512, flipper_paint(fl, s, 141 + s),
                      height=lambda q: pr2.height(q, 1.0, (1, 0, 0))))
    ft = tip_sdf(s)
    c = V(6.25 * s, 6.38, 0)
    part = C.organic(ft, c - V(0.8, 0.5, 0.85), c + V(0.8, 0.5, 0.85), 0.018, 1800, smooth=3)
    pr3 = Prints(part.v, 1, 150 + s, r=(0.18, 0.26))
    out.append(C.bake("Tip" + tag, part, 256, flipper_paint(ft, s, 151 + s, nails=True),
                      height=lambda q: pr3.height(q, 0.8, (1, 0, 0))))
    return out


# ------------------------------------------------------------------ main
BUILDERS = {
    "Body": lambda: [build_body()],
    "Head": lambda: [build_head()],
    "Moustache": lambda: [build_moustache()],
    "Tusks": lambda: [build_tusk(1), build_tusk(-1)],
    "Brows": lambda: [build_brow(1), build_brow(-1)],
    "Lids": lambda: [build_lid(1), build_lid(-1)],
    "Hat": lambda: [build_hat(), build_bobble()],
    "Flippers": lambda: build_flipper(1) + build_flipper(-1),
}

PIVOTS = {
    "Hip": HIP.tolist(), "Neck": NECK.tolist(), "EyeR": EYE_C[1].tolist(), "EyeL": EYE_C[-1].tolist(),
    "BrowR": BROW_MID[1].tolist(), "BrowL": BROW_MID[-1].tolist(), "Moustache": MOUS_ROOT.tolist(),
    "TuskR": TUSK_ROOT[1].tolist(), "TuskL": TUSK_ROOT[-1].tolist(), "HatBase": HAT_BASE.tolist(),
    "Bobble": BOBBLE_C.tolist(),
    "ShoulderR": SH[1].tolist(), "ElbowR": EL[1].tolist(), "WristR": WR[1].tolist(), "GripR": GRIP[1].tolist(),
    "ShoulderL": SH[-1].tolist(), "ElbowL": EL[-1].tolist(), "WristL": WR[-1].tolist(), "GripL": GRIP[-1].tolist(),
}

PKL = os.path.join(C.OUT, "walrus_nodes.pkl")


def main(which):
    nodes = {}
    if os.path.exists(PKL):
        nodes = pickle.load(open(PKL, "rb"))
    for k in which or BUILDERS:
        print(k, flush=True)
        for nd in BUILDERS[k]():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
