#!/usr/bin/env python3
"""Mortimer, the starter walrus (game 009). Owner: world-builder.

FRAME = the shared seat frame (Theme.Rig): origin = the seat (tub) centre on the floor, +Y up, Mortimer faces -Z,
studs. Sides: "L" = Mortimer's own left = -X, "R" = +X. Rig numbers (Config wins): hip pivot (0, 3.2, 0), torso 2.5 so
shoulders (+-1.6, 5.7, 0), upper arm 2.5, forearm 2.7 (hand sphere at the wrist), head pivot height 7.4, rim top 3.0.
Upper and Lower stretch like clay: the game scales them along X (rest about 0.72 / 0.5, full reach 1.0).

Nodes (one MeshPart each; names are the Luau API). Every node is authored in the BIND pose (arms straight out to the
sides at shoulder height, palms down, lids half closed):
  Body            pear: hips in the tub, belly over the front rim, chest, a fat collar the head sits in
  Head            cranium, jowls, muzzle, nostrils, pouting lower lip, glossy bead eyes
  Moustache       two-lobed whisker pad with pressed bristle dimples (puff = scale about its root)
  TuskL / TuskR   ivory, TuskL chipped short
  BrowL / BrowR   clay sausages (rotate about their middle, along the face normal)
  LidL / LidR     heavy hooded lids (rotate about X through the eye centre)
  Hat, Bobble     too-small knitted felt hat (saffron, one navy stripe) and its bobble
  UpperR/L, LowerR/L, TipR/L   flipper: thick stump grown from the body, ringed stretchy limb, webbed paddle
                               (5 finger ridges, blunt claws, pale palm) hinged at the wrist
  Jumper          clothing slot (swappable per character): too-small navy fisherman's jumper, patch, big button
  Hind            hind flippers resting on the seat's front corners (root frame: they do not lean)
Pivots go to out/walrus.json "extra".

    python3 games/009-cake-reach/assets/walrus/build.py [node ...]     # build (all or some nodes) -> out/walrus_nodes.pkl
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from chair import build as CH  # noqa: E402
from common import sdf, T, V, F32, smoothstep, mix  # noqa: E402

# walrus hide (grey-brown, darker back, pale muzzle). REQUEST for art-director: put these in Theme.Hide*.
HIDE, HIDE_L, HIDE_D = C.rgb(124, 104, 92), C.rgb(184, 168, 150), C.rgb(72, 58, 52)
WHISKER = C.rgb(206, 194, 172)
STRIPE_A, STRIPE_B = T["Navy"], T["Paper"]
IVORY, EYE, KNIT, NAVY = T["Ivory"], T["EyeBlack"], T["Knit"], T["Navy"]
LIP = C.rgb(150, 82, 84)
CINNAMON = np.array([0.95, 0.86, 0.78])

# ------------------------------------------------------------------ rig numbers
# Model frame: seat (cushion) top at y = 3.0. In the world the chair's seat is Config.ChairSeatY 2.1, so the
# walrus is placed at OFFSET. Rig: hip pivot 3.6 here = Config.HipY 2.7 in the world; shoulders hip + 2.5.
OFFSET = V(0, -0.9, 0)
HIP = V(0, 3.6, 0)
LEAN_PIVOT = V(0, 3.0, -2.55)   # the seat's front edge: leaning forward rolls the belly over it, never into it
NECK = V(0, 7.4, -0.1)
# Config wins: torso 2.5 (hip -> shoulder), upper arm 2.5, forearm 2.7 (the hand sphere sits at the wrist)
# The visual flipper root sits ON the body's side (the rig's shoulder is inside such a round body): the clay limb
# stretches from here to the rig's hand. The flipper SDFs are authored with the root at (1.6, 5.7, 0), then moved.
def ARM_D(s):
    return V(0.95 * s, 0.3, -0.2)


SH = {s: V(2.55 * s, 6.0, -0.2) for s in (1, -1)}
EL = {s: V(5.05 * s, 6.0, -0.2) for s in (1, -1)}
WR = {s: V(7.75 * s, 6.0, -0.2) for s in (1, -1)}
GRIP = {s: V(8.2 * s, 5.8, -0.2) for s in (1, -1)}
EYE_C = {s: V(0.6 * s, 7.98, -1.35) for s in (1, -1)}
EYE_R = 0.18
LID_R = 0.212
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
        h += leather(p, self.seed)
        return h * amp


def leather(p, seed, amp=1.0):
    """Walrus hide: a network of ridged wrinkles (thick, leathery) plus fine crinkles."""
    q = np.asarray(p, np.float64)
    w = q * [0.45, 2.2, 0.45] + 0.15 * np.stack([sdf.vnoise(q.astype(F32), 0.5, seed + k) for k in (1, 2, 3)], 1)
    a = np.abs(sdf.vnoise(w.astype(F32), 0.3, seed + 40).astype(np.float64))
    b = np.abs(sdf.vnoise((q * [1, 1.8, 1]).astype(F32), 0.07, seed + 41).astype(np.float64))
    return amp * (-0.007 * (1 - smoothstep(0.0, 0.1, a)) - 0.0025 * (1 - smoothstep(0.0, 0.1, b)))


def crease_shade(fn, p, n, strength=0.6):
    """Baked AO in the creases, tinted toward HideDark."""
    occ = C.ao(fn, p, n)
    return occ, strength


def clay_paint(fn, base, prints=None, light=None, light_w=None, var=0.06, rough=0.75, seed=1, dark_w=None):
    """Hide clay: +-6 % colour variation, warm-dark crease AO, specks, glossier thumb-smoothed patches."""
    def paint(p, n):
        p = np.asarray(p, np.float64)
        col = np.tile(base, (len(p), 1))
        if light is not None:
            col = mix(col, np.tile(light, (len(p), 1)), light_w(p, n))
        v = sdf.fbm(p.astype(F32), 0.9, 3, seed + 11).astype(np.float64)
        col = col * (1 + var * v)[:, None]
        if dark_w is not None:
            col = mix(col, np.tile(HIDE_D * 1.1, (len(p), 1)), dark_w(p, n))
        blot = 1 - smoothstep(0.15, 0.45, sdf.cellular(p.astype(F32), 0.55, seed + 7).astype(np.float64))
        col = col * (1 - 0.16 * blot)[:, None]
        wq = p * [0.45, 2.2, 0.45] + 0.15 * np.stack([sdf.vnoise(p.astype(F32), 0.5, seed + k) for k in (1, 2, 3)], 1)
        wr = 1 - smoothstep(0.0, 0.1, np.abs(sdf.vnoise(wq.astype(F32), 0.3, seed + 40).astype(np.float64)))
        col = col * (1 - 0.07 * wr)[:, None]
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


def chair_local(fn):
    """A chair SDF (world frame) evaluated in the walrus model frame."""
    return lambda p: fn((p + OFFSET).astype(F32))


SEAT_L = chair_local(CH.seat_sdf)
ARMS_L = chair_local(CH.arms_sdf)


def body_shape(p):
    hips = ell(p, (0, 3.75, 0.3), (2.85, 1.05, 1.65))
    belly = ell(p, (0, 4.45, -0.4), (3.35, 1.6, 2.2))
    chest = ell(p, (0, 5.7, -0.05), (2.45, 1.55, 1.8))
    collar = ell(p, (0, 6.72, -0.2), (1.85, 0.55, 1.6))
    d = smin(hips, belly, 0.7)
    d = smin(d, chest, 0.9)
    d = smin(d, collar, 0.35)
    sag = ell(p, (0, 3.4, -2.3), (2.2, 0.5, 0.55))           # the belly sags over the front edge of the seat
    d = smin(d, sag, 0.6)
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    yc = 5.05 - 0.35 * np.clip(1 - (x / 2.8) ** 2, 0, 1) + 0.05 * np.sin(x * 2.1)
    front = smoothstep(0.6, -0.8, z)
    d = d + 0.07 * gauss(y - yc, 0.07) * front
    yc2 = 3.95 + 0.12 * np.abs(x)
    d = d + 0.05 * gauss(y - yc2, 0.08) * smoothstep(1.6, 2.6, np.abs(x)) * smoothstep(1.5, -0.5, z)
    for yy, a in ((6.05, 0.07), (6.33, 0.09), (6.6, 0.07)):
        d = d + a * gauss(y - yy - 0.06 * np.sin(x * 2.3 + yy), 0.055)
    for k in (0.0, 0.32):
        u = (np.abs(x) - 1.9 - k) * 0.8 + (y - 6.0) * 0.6
        d = d + 0.07 * gauss(u, 0.05) * smoothstep(5.0, 5.6, y) * smoothstep(7.0, 6.4, y)
    return d + 0.012 * sdf.fbm(p, 0.7, 2, 3)


def body_sdf(p):
    """Seated: the weight flattens him onto the cushion and squashes his sides a little against the arm bow."""
    d = body_shape(p)
    d = smax(d, -(SEAT_L(p) - 0.02), 0.12)
    d = smax(d, -(ARMS_L(p) - 0.03), 0.16)
    return d


def build_body():
    lo, hi = (-3.6, 2.6, -3.2), (3.6, 7.45, 2.4)
    part = C.organic(body_sdf, lo, hi, 0.04, 9000, smooth=4)
    pr = Prints(part.v, 9, 21, warts=4)
    belly_light = lambda p, n: 0.25 * smoothstep(0.0, -2.0, p[:, 2]) * smoothstep(5.5, 3.4, p[:, 1])  # noqa: E731
    back = lambda p, n: 0.75 * smoothstep(-0.2, 1.2, p[:, 2]) + 0.25 * smoothstep(5.0, 7.0, p[:, 1])  # noqa: E731
    paint = clay_paint(body_sdf, HIDE, pr, light=HIDE_L, light_w=belly_light, seed=21, dark_w=back)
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
        d = smax(d, -sdf.sph(p, V(*EYE_C[s]).astype(F32), 0.2), 0.04)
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

    top = lambda p, n: 0.5 * smoothstep(7.9, 8.7, p[:, 1]) * smoothstep(-1.2, 0.2, p[:, 2])  # noqa: E731
    base = clay_paint(lambda q: head_sdf(q, False), HIDE, pr, light=HIDE_L, light_w=muzzle_w, seed=33, dark_w=top)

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
        R = C.rot((0, 0, 1), -22 * s) @ C.rot((0, 1, 0), 18 * s)
        lobe = rell(p, (0.54 * s, 6.95, -1.89), (0.8, 0.5, 0.35), R)
        droop = rell(p, (1.0 * s, 6.62, -2.03), (0.36, 0.44, 0.23), C.rot((0, 0, 1), 12 * s) @ R)
        tail = rell(p, (1.08 * s, 6.36, -2.03), (0.18, 0.26, 0.17), C.rot((0, 0, 1), 18 * s))
        lobe = smin(smin(lobe, droop, 0.22), tail, 0.14)
        d = lobe if d is None else smin(d, lobe, 0.1)
    x = p[:, 0]
    d = d + 0.05 * gauss(x, 0.05) * smoothstep(-1.6, -2.1, p[:, 2])
    d = d + 0.006 * sdf.fbm(p, 0.3, 2, 9)
    return np.minimum(d, whisker_sdf(p))


def _whiskers():
    out = []
    rng = np.random.default_rng(7)
    for s in (1, -1):
        for i, (x, y) in enumerate([(0.22, 6.6), (0.46, 6.55), (0.7, 6.46), (0.92, 6.34), (1.05, 6.2)]):
            root = V(x * s, y, -2.06 + 0.12 * (x / 1.1) ** 2)
            d = C.V(0.15 * s, -0.8, -0.6 - 0.25 * (x / 1.1))
            d = d / np.linalg.norm(d)
            L = rng.uniform(0.26, 0.34)
            out.append((root - d * 0.08, root + d * L, root + d * L * 0.5 + C.V(0, 0, -0.03)))
    return out


WHISKERS = _whiskers()


def whisker_sdf(p):
    d = np.full(len(p), 9.0, np.float32)
    for a, b, m in WHISKERS:
        d = np.minimum(d, np.minimum(cap(p, a, m, 0.05, 0.042), cap(p, m, b, 0.042, 0.028)))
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
    lo, hi = (-1.6, 5.4, -2.75), (1.6, 7.65, -1.0)
    part = C.organic(mous_sdf, lo, hi, 0.014, 7000, smooth=2)
    base_c = HIDE_L * 0.98

    def paint(p, n):
        col = np.tile(base_c, (len(p), 1))
        v = sdf.fbm(p.astype(F32), 0.5, 3, 43).astype(np.float64)
        col *= (1 + 0.06 * v)[:, None]
        pit = -bristle(p) / 0.018
        front = smoothstep(-1.65, -2.0, p[:, 2])
        col = mix(col, col * 0.62, pit * 0.7 * front)
        occ = C.ao(mous_sdf, p, n)
        col = mix(col, col * HIDE_D / HIDE * 0.75, np.clip((1 - occ) * 1.4, 0, 0.8))
        wk = whisker_sdf(p.astype(F32)) < 0.01
        col[wk] = WHISKER
        return dict(col=col, rough=np.where(wk, 0.45, 0.78 + 0.1 * pit))

    def height(q):
        front = smoothstep(-1.6, -1.95, q[:, 2])
        return bristle(q) * front + 0.006 * sdf.fbm(q.astype(F32), 0.12, 2, 45)

    return C.bake("Moustache", part, 512, paint, height=height)


# ------------------------------------------------------------------ TUSKS
def tusk_pts(s):
    r = TUSK_ROOT[s]
    pts = [r, r + V(0.04 * s, -0.45, -0.28), r + V(0.03 * s, -0.95, -0.55), r + V(0.0, -1.4, -0.78),
           r + V(-0.05 * s, -1.75, -0.9)]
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
            pl = (p - (TUSK_ROOT[s] + V(0, -0.85, -0.5))) @ n.astype(F32)
            pl = pl + 0.025 * sdf.vnoise(p, 0.06, 7)
            d = smax(d, -pl, 0.015)
        return d
    return fn


def build_tusk(s):
    fn = tusk_sdf(s)
    r = TUSK_ROOT[s]
    lo, hi = r + V(-0.45, -2.1, -1.25), r + V(0.45, 0.25, 0.35)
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
            pl = (p - (TUSK_ROOT[s] + V(0, -0.85, -0.5))) @ n_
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
        q = (p - c.astype(F32)) / F32([1.4, 1.0, 1.0])
        r = np.linalg.norm(q, axis=1)
        shell = np.abs(r - LID_R) - 0.024
        rq = np.hypot(np.hypot(q[:, 0], q[:, 2]) - LID_R, q[:, 1]) - 0.034     # the lid edge
        d = smin(shell, rq, 0.03)
        d = smax(d, -q[:, 1] - 0.045, 0.02)
        d = smax(d, head_sdf(p, False) - 0.19, 0.03)
        return d + 0.003 * sdf.fbm(p, 0.08, 2, 70 + s)
    return fn


def build_lid(s):
    fn = lid_sdf(s)
    c = EYE_C[s]
    part = C.organic(fn, c - 0.4, c + 0.4, 0.011, 1200, smooth=3)
    paint = clay_paint(fn, HIDE * 0.9, None, seed=72 + s)

    def p2(p, n):
        r = paint(p, n)
        q = p - c
        edge = smoothstep(0.03, -0.04, q[:, 1])
        r["col"] = mix(r["col"], r["col"] * 0.7, edge * 0.6)      # a darker line where the lid meets the eye
        return r
    def height(q):
        lq = q - c
        psi = np.arctan2(lq[:, 1], -lq[:, 2])            # 0 at the lid edge (front), up = positive
        return -0.012 * (1 - smoothstep(0.0, 0.35, np.abs(np.sin(psi * 4.0)))) * (psi > 0.15) \
            + 0.003 * sdf.fbm(q.astype(F32), 0.05, 2, 74)
    return C.bake("Lid" + ("R" if s == 1 else "L"), part, 256, p2, height=height)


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
# No human shoulder, elbow or wrist: a thick stump that grows out of the body (Upper), a ringed clay limb that
# stretches (Lower: the game scales it along X, rest ~0.5, full reach 1.0) and a broad webbed paddle (Tip).
def ring_folds(x, x0, x1, step, depth, w=0.045):
    t = (x - x0) / step
    f = depth * gauss((t - np.round(t)) * step, w)
    return f * smoothstep(x0 - 0.1, x0 + 0.1, x) * smoothstep(x1 + 0.1, x1 - 0.1, x)


def upper_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        d = cap(q, (1.6, 5.7, 0), (4.1, 5.7, 0), 1.08, 0.66)
        d = smin(d, sdf.sph(q, V(4.1, 5.7, 0).astype(F32), 0.64), 0.15)
        # a fat underside that hangs (no armpit)
        d = smin(d, ell(q, (2.7, 5.35, 0.05), (1.1, 0.55, 0.7)), 0.4)
        d = d + ring_folds(q[:, 0], 2.9, 4.0, 0.33, 0.05)
        return d + 0.01 * sdf.fbm(p, 0.4, 2, 100 + s)
    return fn


def lower_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        d = sdf.sph(q, V(4.1, 5.7, 0).astype(F32), 0.62)
        d = smin(d, cap(q, (4.1, 5.7, 0), (6.8, 5.68, 0), 0.62, 0.5), 0.1)
        d = d + ring_folds(q[:, 0], 4.4, 6.6, 0.28, 0.055)
        d = smax(d, q[:, 0] - 6.92, 0.06)
        return d + 0.008 * sdf.fbm(p, 0.3, 2, 110 + s)
    return fn


FINGERS = (-38, -19, 0, 19, 38)     # fan angles of the 5 finger ridges


def _finger_end(a, L=1.05):
    r = np.radians(a)
    return V(6.8 + L * np.cos(r), 5.66, L * np.sin(r))


def tip_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        # the broad paddle: a flat fan from the wrist (wider than long)
        d = ell(q, (7.25, 5.66, 0), (0.62, 0.2, 0.82))
        d = smin(d, ell(q, (6.85, 5.68, 0), (0.42, 0.34, 0.6)), 0.2)
        for a in FINGERS:
            e = _finger_end(a)
            d = smin(d, cap(q, (6.9, 5.72, 0), e + V(0, 0.03, 0), 0.11, 0.085), 0.05)      # finger ridges
            d = smin(d, ell(q, e + V(0.05 * np.cos(np.radians(a)), 0.02, 0.05 * np.sin(np.radians(a))),
                            (0.1, 0.07, 0.09)), 0.02)                                       # blunt claws
        return d + 0.005 * sdf.fbm(p, 0.25, 2, 120 + s)
    return fn


def flipper_paint(fn, s, seed, claws=False):
    base = clay_paint(fn, HIDE, None, light=HIDE_L,
                      light_w=lambda p, n: 0.7 * smoothstep(0.1, -0.5, n[:, 1]) * smoothstep(6.6, 6.9, p[:, 0] * s),
                      seed=seed, dark_w=lambda p, n: 0.5 * smoothstep(0.0, 0.7, n[:, 1]))

    def paint(p, n):
        r = base(p, n)
        if claws:
            q = p.copy()
            q[:, 0] *= s
            for a in FINGERS:
                e = _finger_end(a)
                c = e + V(0.05 * np.cos(np.radians(a)), 0.02, 0.05 * np.sin(np.radians(a)))
                m = ell(q.astype(F32), c, (0.11, 0.08, 0.1)) < 0.004
                r["col"][m] = C.rgb(70, 60, 54)
                r["rough"][m] = 0.4
        return r
    return paint


def build_flipper(s):
    tag = "R" if s == 1 else "L"
    out = []
    fu = upper_sdf(s)
    lo = V(min(0.3 * s, 5.1 * s), 4.3, -1.3)
    hi = V(max(0.3 * s, 5.1 * s), 7.0, 1.3)
    part = C.organic(fu, lo, hi, 0.035, 2400, smooth=3)
    pr = Prints(part.v, 2, 130 + s)
    out.append(C.bake("Upper" + tag, part, 512, clay_paint(fu, HIDE, pr, seed=131 + s,
                                                           dark_w=lambda p, n: 0.5 * smoothstep(0, 0.7, n[:, 1])),
                      height=lambda q: pr.height(q, 1.0, (1, 0, 0))))
    fl = lower_sdf(s)
    lo = V(min(3.3 * s, 7.3 * s), 4.9, -0.8)
    hi = V(max(3.3 * s, 7.3 * s), 6.5, 0.8)
    part = C.organic(fl, lo, hi, 0.028, 2400, smooth=3)
    pr2 = Prints(part.v, 2, 140 + s, r=(0.2, 0.32))
    out.append(C.bake("Lower" + tag, part, 512, flipper_paint(fl, s, 141 + s),
                      height=lambda q: pr2.height(q, 1.0, (1, 0, 0))))
    ft = tip_sdf(s)
    lo = V(min(6.2 * s, 8.2 * s), 5.2, -1.2)
    hi = V(max(6.2 * s, 8.2 * s), 6.15, 1.2)
    part = C.organic(ft, lo, hi, 0.016, 2400, smooth=2)

    def tip_h(q):
        qq = q.copy()
        qq[:, 0] *= s
        ang = np.degrees(np.arctan2(qq[:, 2], qq[:, 0] - 6.8))
        web = 0.006 * np.cos(np.radians((ang + 9.5) * 360 / 19)) * smoothstep(0.35, 0.75, np.hypot(qq[:, 0] - 6.8, qq[:, 2]))        # webbing dips between the fingers
        return web + leather(q, 150 + s, 0.6)
    out.append(C.bake("Tip" + tag, part, 512, flipper_paint(ft, s, 151 + s, claws=True), height=tip_h))
    for nd in out:
        nd["v"] = nd["v"] + ARM_D(s)
    return out


# ------------------------------------------------------------------ HIND FLIPPERS (root frame: they rest on the seat)
HIND_TOES = [(-40 + k * 20) for k in range(5)]


def _hind_toe(k):
    a = np.radians(HIND_TOES[k])
    return V(2.45 + 0.7 * np.sin(a), 3.06 + 0.06 * np.cos(a * 2), -2.55 - 0.72 * np.cos(a))


def hind_sdf(p):
    """Two hind flippers tucked on the seat's front corners: a fat ankle under the belly, a broad webbed fan of five
    toes fanning over the seat's edge, the tips curled up a little, blunt dark claws."""
    d = np.full(len(p), 9.0, np.float32)
    for s in (1, -1):
        q = p.copy()
        q[:, 0] *= s
        ankle = rell(q, (2.15, 3.24, -1.75), (0.58, 0.3, 0.8), C.rot((0, 1, 0), -16))
        web = rell(q, (2.45, 3.08, -2.6), (0.74, 0.11, 0.62), C.rot((0, 1, 0), -12))
        dd = smin(ankle, web, 0.3)
        for k in range(5):
            e = _hind_toe(k)
            dd = smin(dd, cap(q, V(2.4, 3.12, -2.35), e, 0.1, 0.075), 0.05)            # toe ridges
            dd = smin(dd, ell(q, e + V(0, 0.05, -0.04), (0.08, 0.06, 0.07)), 0.02)       # claws
        d = np.minimum(d, dd)
    d = smax(d, -(SEAT_L(p) - 0.02), 0.08)
    return d + 0.006 * sdf.fbm(p, 0.25, 2, 170)


def build_hind():
    part = C.organic(hind_sdf, (-3.8, 2.6, -3.6), (3.8, 3.7, -0.8), 0.02, 3600, smooth=2)
    base = clay_paint(hind_sdf, HIDE, None, light=HIDE_L, light_w=lambda p, n: 0.75 * smoothstep(0.2, -0.6, n[:, 1]),
                      seed=171, dark_w=lambda p, n: 0.45 * smoothstep(0.1, 0.8, n[:, 1]))

    def paint(p, n):
        r = base(p, n)
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        for k in range(5):
            e = _hind_toe(k)
            m = ell(q.astype(F32), e + V(0, 0.05, -0.04), (0.09, 0.07, 0.08)) < 0.006
            r["col"][m] = C.rgb(58, 48, 44)
            r["rough"][m] = 0.4
        return r

    def h(q):
        qq = q.copy()
        qq[:, 0] = np.abs(qq[:, 0])
        ang = np.degrees(np.arctan2(qq[:, 0] - 2.45, -(qq[:, 2] + 2.55)))
        web = 0.007 * np.cos(np.radians((ang + 10) * 360 / 20))
        return web * smoothstep(0.25, 0.6, np.hypot(qq[:, 0] - 2.45, qq[:, 2] + 2.55)) + leather(q, 172, 0.8)
    return C.bake("Hind", part, 512, paint, height=h)


# ------------------------------------------------------------------ JUMPER (swappable clothing slot)
# A navy fisherman's jumper, a size too small: it rides up and shows a strip of hide over his lap, the sleeves are
# mere cuffs, a patch on the side, one big horn button. A thin offset of the body (hidden inside it), so it follows
# the Body joint.
HEM_Y = 3.85
SHOULDERS = {s: V(2.45 * s, 6.0, -0.2) for s in (1, -1)}


def _front_point(x, y):
    z = -4.0
    for _ in range(60):
        z += float(body_sdf(np.array([[x, y, z]], F32))[0]) * 0.8
    return V(x, y, z)


BUTTON_C = _front_point(1.0, 5.3) + V(0, 0, -0.1)
PATCH_C = V(-2.0, 4.55, -1.2)


def neck_y(z):
    return 6.58 - 0.24 * smoothstep(-0.6, -1.5, z)


def jumper_shape(p):
    d = body_sdf(p) - 0.08
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    hem = HEM_Y + 0.1 * np.sin(x * 1.3) - 0.35 * smoothstep(-0.5, 1.5, z)
    d = smax(d, hem - y, 0.03)
    d = smax(d, y - neck_y(z) - 0.1, 0.03)                              # crew neck, dipping at the front
    for s in (1, -1):
        d = smax(d, -(sdf.sph(p, SHOULDERS[s].astype(F32), 1.12)), 0.04)  # arm holes
    return d, hem


def jumper_sdf(p):
    d, hem = jumper_shape(p)
    b = body_sdf(p)
    y = p[:, 1]
    band = np.maximum(np.abs(y - hem - 0.12) - 0.13, b - 0.14)          # ribbed hem band (thicker)
    band = np.maximum(band, -(np.minimum(*[sdf.sph(p, SHOULDERS[s].astype(F32), 1.12) for s in (1, -1)])))
    neck = np.maximum(np.abs(y - neck_y(p[:, 2])) - 0.12, b - 0.14 + 0.05 * smoothstep(-0.8, -1.6, p[:, 2]))  # ribbed collar, flatter at the front
    cuffs = np.min(np.stack([np.maximum(np.abs(sdf.sph(p, SHOULDERS[s].astype(F32), 1.15)) - 0.1, b - 0.16)
                             for s in (1, -1)]), 0)
    d = np.minimum(d, np.minimum(band, np.minimum(neck, cuffs)))
    d = smax(d, -(ARMS_L(p) - 0.012), 0.08)
    d = smax(d, -(SEAT_L(p) - 0.006), 0.06)
    btn = sdf.cyl(p, BUTTON_C.astype(F32), (BUTTON_C + V(0, 0.04, -0.16)).astype(F32), 0.3) - 0.035
    for hx, hy in ((-0.08, 0.0), (0.08, 0.0)):
        btn = smax(btn, -sdf.cap(p, (BUTTON_C + V(hx, hy, -0.4)).astype(F32), (BUTTON_C + V(hx, hy, 0.1)).astype(F32),
                                 0.035), 0.01)
    return np.minimum(d, btn)


def cable(p):
    """Fisherman's knit: cable columns (two crossing strands) between moss stitch, ribbing at the edges."""
    q = np.asarray(p, np.float64)
    th = np.arctan2(q[:, 0], -q[:, 2])
    u = th * 2.6                                   # column coordinate (about 0.85 stud per column on the belly)
    col = np.floor(u + 0.5)
    lu = u - col
    is_cable = (np.abs(col) % 2) == 0
    y = q[:, 1]
    off = 0.22 * np.cos(np.pi * y / 0.42)
    st = np.maximum(np.exp(-((lu - off) / 0.11) ** 2), np.exp(-((lu + off) / 0.11) ** 2))
    moss = 0.5 + 0.5 * np.sign(np.sin(q[:, 0] * 45) * np.sin(y * 45) * np.sin(q[:, 2] * 45))
    h = np.where(is_cable, 0.022 * st, 0.006 * moss)
    h -= 0.012 * np.exp(-((np.abs(lu) - 0.5) / 0.04) ** 2)
    return h


def build_jumper():
    part = C.organic(jumper_sdf, (-3.7, 3.4, -3.2), (3.7, 7.0, 2.6), 0.035, 10000, smooth=3)
    navy = T["Navy"] * 1.05

    def paint(p, n):
        col = np.tile(navy, (len(p), 1)) * (1 + 0.08 * sdf.fbm(p.astype(F32), 0.2, 3, 160))[:, None]
        h = cable(p)
        col *= (0.85 + 0.25 * h / 0.022)[:, None]
        rough = np.full(len(p), 0.95)
        metal = np.zeros(len(p))
        pt = (np.abs(p[:, 1] - PATCH_C[1]) < 0.4) & (np.abs(p[:, 2] - PATCH_C[2]) < 0.45) & (p[:, 0] < -1.5)
        col[pt] = T["Paper"] * 0.88 * (1 + 0.06 * sdf.fbm(p[pt].astype(F32), 0.05, 2, 162))[:, None]
        edge = pt & ((np.abs(np.abs(p[:, 1] - PATCH_C[1]) - 0.36) < 0.03) | (np.abs(np.abs(p[:, 2] - PATCH_C[2]) - 0.41) < 0.03))
        dash = np.sin((p[:, 1] + p[:, 2]) * 55) > 0
        col[edge & dash] = T["Knit"] * 0.9
        bt = (np.linalg.norm(p - BUTTON_C - V(0, 0.02, -0.08), axis=1) < 0.4) & (p[:, 2] < BUTTON_C[2] + 0.03)
        col[bt] = C.rgb(120, 86, 52) * (1 + 0.15 * sdf.fbm(p[bt].astype(F32), 0.05, 2, 163))[:, None]
        rough[bt] = 0.45
        occ = C.ao(jumper_sdf, p, n)
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=rough, metal=metal)

    def height(q):
        y = q[:, 1]
        hem = HEM_Y + 0.1 * np.sin(q[:, 0] * 1.3) - 0.35 * smoothstep(-0.5, 1.5, q[:, 2])
        rib_zone = (np.abs(y - hem - 0.12) < 0.16) | (np.abs(y - neck_y(q[:, 2])) < 0.14)
        rib = 0.008 * np.abs(np.sin(np.arctan2(q[:, 0], -q[:, 2]) * 70))
        return np.where(rib_zone, rib, cable(q)) + 0.002 * sdf.fbm(q.astype(F32), 0.05, 2, 161)

    return C.bake("Jumper", part, 1024, paint, height=height)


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
    "Jumper": lambda: [build_jumper()],
    "Hind": lambda: [build_hind()],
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
