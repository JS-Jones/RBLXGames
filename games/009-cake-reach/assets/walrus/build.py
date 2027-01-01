#!/usr/bin/env python3
"""Mortimer, the starter walrus (game 009). Owner: world-builder.

FRAME = the shared seat frame (Theme.Rig): origin = the seat centre on the floor, +Y up, Mortimer faces -Z, studs.
Sides: "L" = Mortimer's own left = -X, "R" = +X. Rig numbers are read from src/shared/Config.luau (Config wins):
UpperArm / ForeArm set the flipper segment lengths, LeanPivotForward / LeanPivotY the lean pivot. Upper and Lower
stretch like clay: the game scales them along X (rest about 0.78 / 0.57, full reach 1.0).

Nodes (one MeshPart each; names are the Luau API). Every node is authored in the BIND pose (arms straight out to the
sides at shoulder height, palms down, lids half closed, shins hanging straight down):
  Body            pear: hips on the cushion, belly over the front edge resting on the thighs, chest, a fat collar
  Head            cranium, jowls, muzzle, nostrils, pouting lower lip, glossy bead eyes
  Moustache       two-lobed pad with pressed bristle dimples, no whiskers (puff = scale about its root)
  TuskL / TuskR   ivory, TuskL chipped short
  BrowL / BrowR   clay sausages (rotate about their middle, along the face normal)
  LidL / LidR     heavy hooded lids (rotate about X through the eye centre)
  Hat, Bobble     too-small knitted felt hat (saffron, one navy stripe) and its bobble
  UpperR/L, LowerR/L, TipR/L   flipper: a soft round limb grown from the body (Upper), a smooth limb that thins like
                               pulled clay toward the wrist (Lower), a webbed paddle with 5 soft nail bumps (Tip,
                               hinged at the wrist). No ring folds: one gentle crease at the elbow and the wrist.
  Jumper          clothing slot (swappable per character): too-small navy fisherman's jumper, patch, big button
  ThighR/L        brown corduroy trouser thighs lying on the cushion under the belly (root frame: they do not lean)
  ShinR/L         corduroy shin with a turned-up cuff and a worn felt slipper, hinged at Knee (root frame).
                  Animate: rotate about +X through KneeR/L. swing > 0 swings the foot forward (toward -Z) and up;
                  never below 0 (the seat's front edge is behind the calf). Idle: swing 0..14 deg, slow, out of phase.
                  Strain / leaning: lift 30..45 deg and splay (rotate about Z through the knee, foot outward) 15..25 deg,
                  so the belly rolls over the front edge between the knees. Measured with cliptest in every pose.
Pivots go to out/walrus.json "extra" (Knee*, Shoulder*, Elbow*, Wrist*, Grip*, Hip, Neck, LeanPivot, ...).

    python3 games/009-cake-reach/assets/walrus/build.py [node ...]     # build (all or some nodes) -> out/walrus_nodes.pkl
"""
import os
import pickle
import re
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from chair import build as CH  # noqa: E402
from common import sdf, T, V, F32, smoothstep, mix  # noqa: E402

# walrus hide (grey-brown, darker back, pale muzzle). REQUEST for art-director: put these in Theme.Hide*.
HIDE, HIDE_L, HIDE_D = C.rgb(124, 104, 92), C.rgb(184, 168, 150), C.rgb(72, 58, 52)
STRIPE_A, STRIPE_B = T["Navy"], T["Paper"]
IVORY, EYE, KNIT, NAVY = T["Ivory"], T["EyeBlack"], T["Knit"], T["Navy"]
LIP = C.rgb(150, 82, 84)
CINNAMON = np.array([0.95, 0.86, 0.78])

# ------------------------------------------------------------------ rig numbers
def _config():
    src = open(os.path.join(C.GAME, "src", "shared", "Config.luau")).read()
    out = {}
    for k, v in re.findall(r"\b(\w+)\s*=\s*(-?\d+(?:\.\d+)?)\b", src):
        out.setdefault(k, float(v))
    return out


CFG = _config()
UA = 2.5       # AUTHORED segment lengths (pinned so the mesh pivots never move; the game scales the
FA = 2.7       # segments to Config.UpperArm / ForeArm at runtime)
# Model frame: seat (cushion) top at y = 3.0. In the world the chair's seat is Config.ChairSeatY 2.1, so the
# walrus is placed at OFFSET. Rig: hip pivot 3.6 here = Config.HipY 2.7 in the world; shoulders hip + 2.5.
OFFSET = V(0, CFG.get("ChairSeatY", 2.1) - 3.0, 0)
HIP = V(0, CFG.get("HipY", 2.7) - OFFSET[1], 0)
# the seat's front edge: leaning forward rolls the belly over it, never into it
LEAN_PIVOT = V(0, CFG.get("LeanPivotY", 2.1) - OFFSET[1], -CFG.get("LeanPivotForward", 2.55))
NECK = V(0, 7.4, -0.1)
# The visual flipper root sits ON the body's side (the rig's shoulder is inside such a round body): the clay limb
# stretches from here to the rig's hand. The flipper SDFs are authored with the root at (1.6, 5.7, 0), then moved.
A_EL = 1.6 + UA                     # authored elbow and wrist x
A_WR = A_EL + FA


def ARM_D(s):
    return V(0.95 * s, 0.3, -0.2)


SH = {s: V(2.55 * s, 6.0, -0.2) for s in (1, -1)}
EL = {s: V((2.55 + UA) * s, 6.0, -0.2) for s in (1, -1)}
WR = {s: V((2.55 + UA + FA) * s, 6.0, -0.2) for s in (1, -1)}
GRIP = {s: WR[s] + V(0.45 * s, -0.2, 0) for s in (1, -1)}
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
    d = smax(d, -(thigh_sdf(p) - 0.03), 0.14)      # the belly rests on his thighs
    return d


def build_body():
    lo, hi = (-3.6, 2.6, -3.2), (3.6, 7.45, 2.4)
    part = C.organic(body_sdf, lo, hi, 0.04, 2000, smooth=4)
    pr = Prints(part.v, 9, 21, warts=4)
    belly_light = lambda p, n: 0.25 * smoothstep(0.0, -2.0, p[:, 2]) * smoothstep(5.5, 3.4, p[:, 1])  # noqa: E731
    back = lambda p, n: 0.75 * smoothstep(-0.2, 1.2, p[:, 2]) + 0.25 * smoothstep(5.0, 7.0, p[:, 1])  # noqa: E731
    paint = clay_paint(body_sdf, HIDE, pr, light=HIDE_L, light_w=belly_light, seed=21, dark_w=back)
    return C.bake_hi("Body", part, 1024, paint, body_sdf, height=lambda q: pr.height(q, 1.0, (0, 1, 0)))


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
    part = C.organic(head_sdf, lo, hi, 0.028, 2600, smooth=3)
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

    return C.bake_hi("Head", part, 1024, paint, head_sdf, height=height, reach=0.06)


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
    return d          # no whiskers: the owner read the old ones as tiny teeth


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
    part = C.organic(mous_sdf, lo, hi, 0.018, 1300, smooth=2)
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
        return dict(col=col, rough=0.78 + 0.1 * pit)

    def height(q):
        front = smoothstep(-1.6, -1.95, q[:, 2])
        return bristle(q) * front + 0.006 * sdf.fbm(q.astype(F32), 0.12, 2, 45)

    return C.bake_hi("Moustache", part, 512, paint, mous_sdf, height=height)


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
    part = C.organic(fn, lo, hi, 0.018, 320, smooth=3)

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

    return C.bake_hi("Tusk" + ("R" if s == 1 else "L"), part, 256, paint, fn,
                  height=lambda q: -0.006 * crack(q) + 0.002 * sdf.fbm(q.astype(F32), 0.15, 2, 54))


# ------------------------------------------------------------------ BROWS
def brow_pts(s):
    m = BROW_MID[s]
    return [m + V(-0.36 * s, -0.04, -0.06), m, m + V(0.32 * s, -0.12, 0.2)], [0.13, 0.15, 0.09]


def build_brow(s):
    pts, rads = brow_pts(s)
    fn = lambda p: smax(chain(p, pts, rads, 0.08), head_sdf(p, False) - 0.17, 0.04) + 0.006 * sdf.fbm(p, 0.2, 2, 60 + s)  # noqa: E731
    m = BROW_MID[s]
    part = C.organic(fn, m - 0.62, m + 0.62, 0.016, 200, smooth=3)
    pr = Prints(part.v, 1, 61 + s, r=(0.12, 0.16))
    paint = clay_paint(fn, HIDE * 0.8, pr, seed=62 + s)
    return C.bake_hi("Brow" + ("R" if s == 1 else "L"), part, 256, paint, fn,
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
    part = C.organic(fn, c - 0.4, c + 0.4, 0.011, 260, smooth=3)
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
    return C.bake_hi("Lid" + ("R" if s == 1 else "L"), part, 256, p2, fn, height=height, reach=0.03)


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
    part = C.organic(hat_sdf, HAT_BASE + V(-1.45, -0.6, -1.45), HAT_BASE + V(1.45, 1.1, 1.45), 0.03, 1000, smooth=3)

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

    return C.bake_hi("Hat", part, 512, paint, hat_sdf, height=knit_height)


BOBBLE_C = HAT_BASE + HAT_TILT @ V(0.0, 0.94, 0.0)


def bobble_sdf(p):
    d = sdf.sph(p, BOBBLE_C.astype(F32), 0.34)
    return d + 0.05 * sdf.fbm(p, 0.12, 3, 90) + 0.02 * sdf.vnoise(p, 0.04, 91)


def build_bobble():
    part = C.organic(bobble_sdf, BOBBLE_C - 0.55, BOBBLE_C + 0.55, 0.014, 300, smooth=2)

    def paint(p, n):
        col = np.tile(KNIT * 1.04, (len(p), 1))
        fl = sdf.cellular(p.astype(F32), 0.09, 93) < 0.22
        col[fl] = NAVY * 1.2
        col *= (1 + 0.12 * sdf.fbm(p.astype(F32), 0.05, 2, 94))[:, None]
        occ = C.ao(bobble_sdf, p, n, (0.02, 0.05, 0.1))
        col *= (0.5 + 0.5 * occ)[:, None]
        return dict(col=col, rough=0.97)

    return C.bake_hi("Bobble", part, 256, paint, bobble_sdf,
                  height=lambda q: 0.012 * sdf.fbm(q.astype(F32), 0.03, 3, 95).astype(np.float64))


# ------------------------------------------------------------------ FLIPPERS (bind: right arm along +X, palm -Y)
# No human shoulder, elbow or wrist: a soft round limb that grows out of the body (Upper), a smooth limb that thins
# like pulled clay toward the wrist (Lower: the game scales it along X, rest ~0.57, full reach 1.0) and a broad webbed
# paddle (Tip). Clean curves only: one gentle crease at the elbow and one at the wrist, no ring folds.
def _tube(q, x0, x1, r_of, ysq=None, zsq=None):
    """A smooth tube along +X (y = 5.7, z = 0) whose radius follows r_of(x); ysq / zsq(x) flatten its section."""
    x = q[:, 0].astype(np.float64)
    xc = np.clip(x, x0, x1)
    r = r_of(xc)
    sy = 1.0 if ysq is None else ysq(xc)
    sz = 1.0 if zsq is None else zsq(xc)
    rad = np.hypot((q[:, 1] - 5.7) / sy, q[:, 2] / sz) * np.minimum(sy, sz)
    side = rad - r
    end = np.maximum(x0 - x, x - x1)
    d = np.where(end > 0, np.hypot(np.maximum(side, 0), end) + np.minimum(np.maximum(side, end), 0), side)
    return (d * 0.92).astype(F32)


def _ease(a, b, t):
    t = np.clip(t, 0, 1)
    return a + (b - a) * t * t * (3 - 2 * t)


def upper_r(x):
    t = (x - 1.6) / UA
    return _ease(1.1, 0.62, t) + 0.05 * np.sin(np.pi * np.clip(t, 0, 1))


def upper_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        d = _tube(q, 1.6, A_EL, upper_r)
        d = smin(d, sdf.sph(q, V(A_EL, 5.7, 0).astype(F32), 0.61), 0.3)
        # a soft, fat underside that hangs (no armpit), blended wide so it stays one clean curve
        d = smin(d, ell(q, (1.6 + 0.42 * UA, 5.38, 0.05), (0.48 * UA, 0.5, 0.66)), 0.55)
        d = d + 0.02 * gauss(q[:, 0] - (A_EL - 0.12), 0.1)            # the gentle elbow crease
        return d + 0.004 * sdf.fbm(p, 0.6, 2, 100 + s)
    return fn


def lower_r(x):
    t = (x - A_EL) / FA
    return _ease(0.6, 0.4, np.clip(t / 0.82, 0, 1)) + 0.05 * smoothstep(0.82, 1.0, t)


def lower_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        # round at the elbow, a little flatter toward the wrist (it becomes the paddle)
        d = _tube(q, A_EL, A_WR + 0.05, lower_r, ysq=lambda x: _ease(1.0, 0.82, (x - A_EL) / FA),
                  zsq=lambda x: _ease(1.0, 1.18, (x - A_EL) / FA))
        d = smin(d, sdf.sph(q, V(A_EL, 5.7, 0).astype(F32), 0.6), 0.2)
        d = d + 0.018 * gauss(q[:, 0] - (A_WR - 0.1), 0.08)           # the gentle wrist crease
        d = smax(d, q[:, 0] - (A_WR + 0.14), 0.06)
        return d + 0.003 * sdf.fbm(p, 0.5, 2, 110 + s)
    return fn


FINGERS = (-38, -19, 0, 19, 38)     # fan angles of the 5 soft nail bumps


def _finger_end(a, L=1.02):
    r = np.radians(a)
    return V(A_WR + L * np.cos(r), 5.66, L * np.sin(r))


def _claw(a):
    e = _finger_end(a)
    return e + V(0.04 * np.cos(np.radians(a)), 0.02, 0.04 * np.sin(np.radians(a)))


def tip_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s
        # the broad paddle: a soft flat fan from the wrist (wider than long)
        d = ell(q, (A_WR + 0.45, 5.66, 0), (0.62, 0.2, 0.82))
        d = smin(d, ell(q, (A_WR + 0.05, 5.68, 0), (0.44, 0.34, 0.6)), 0.25)
        for a in FINGERS:
            e = _finger_end(a)
            d = smin(d, cap(q, (A_WR + 0.15, 5.7, 0), e + V(0, 0.02, 0), 0.1, 0.085), 0.12)     # soft finger ridges
            d = smin(d, ell(q, _claw(a), (0.1, 0.075, 0.09)), 0.05)                              # blunt nail bumps
        return d + 0.002 * sdf.fbm(p, 0.4, 2, 120 + s)
    return fn


def flipper_paint(fn, s, seed, claws=False):
    base = clay_paint(fn, HIDE, None, light=HIDE_L,
                      light_w=lambda p, n: 0.7 * smoothstep(0.1, -0.5, n[:, 1]) * smoothstep(A_WR - 0.2, A_WR + 0.1, p[:, 0] * s),
                      seed=seed, dark_w=lambda p, n: 0.5 * smoothstep(0.0, 0.7, n[:, 1]))

    def paint(p, n):
        r = base(p, n)
        if claws:
            q = p.copy()
            q[:, 0] *= s
            for a in FINGERS:
                m = ell(q.astype(F32), _claw(a), (0.11, 0.085, 0.1)) < 0.004
                r["col"][m] = C.rgb(70, 60, 54)
                r["rough"][m] = 0.4
        return r
    return paint


def soft_hide(seed, amp=0.55):
    """The same hide as the body (leathery wrinkle network, a few thumbprints) but softer: no tool scrapes."""
    def h(q, pr):
        return pr.height(q, amp, (1, 0, 0), scrape=0.0)
    return h


def build_flipper(s):
    tag = "R" if s == 1 else "L"
    out = []
    fu = upper_sdf(s)
    lo = V(min(0.3 * s, (A_EL + 1.0) * s), 4.3, -1.3)
    hi = V(max(0.3 * s, (A_EL + 1.0) * s), 7.0, 1.3)
    part = C.organic(fu, lo, hi, 0.035, 900, smooth=4)
    pr = Prints(part.v, 2, 130 + s)
    out.append(C.bake_hi("Upper" + tag, part, 512, clay_paint(fu, HIDE, pr, seed=131 + s,
                                                              dark_w=lambda p, n: 0.5 * smoothstep(0, 0.7, n[:, 1])),
                         fu, height=lambda q: pr.height(q, 0.55, (1, 0, 0), scrape=0.0)))
    fl = lower_sdf(s)
    lo = V(min((A_EL - 0.8) * s, (A_WR + 0.4) * s), 4.9, -0.85)
    hi = V(max((A_EL - 0.8) * s, (A_WR + 0.4) * s), 6.5, 0.85)
    part = C.organic(fl, lo, hi, 0.028, 700, smooth=4)
    pr2 = Prints(part.v, 2, 140 + s, r=(0.2, 0.32))
    out.append(C.bake_hi("Lower" + tag, part, 512, flipper_paint(fl, s, 141 + s), fl,
                         height=lambda q: pr2.height(q, 0.5, (1, 0, 0), scrape=0.0)))
    ft = tip_sdf(s)
    lo = V(min((A_WR - 0.6) * s, (A_WR + 1.4) * s), 5.2, -1.2)
    hi = V(max((A_WR - 0.6) * s, (A_WR + 1.4) * s), 6.15, 1.2)
    part = C.organic(ft, lo, hi, 0.016, 800, smooth=3)

    def tip_h(q):
        qq = q.copy()
        qq[:, 0] *= s
        ang = np.degrees(np.arctan2(qq[:, 2], qq[:, 0] - A_WR))
        web = 0.006 * np.cos(np.radians((ang + 9.5) * 360 / 19)) * smoothstep(0.35, 0.75, np.hypot(qq[:, 0] - A_WR, qq[:, 2]))
        return web + leather(q, 150 + s, 0.5)
    out.append(C.bake_hi("Tip" + tag, part, 512, flipper_paint(ft, s, 151 + s, claws=True), ft, height=tip_h))
    for nd in out:
        nd["v"] = nd["v"] + ARM_D(s)
    return out


# ------------------------------------------------------------------ LEGS (root frame: they do not lean)
# Short, chubby legs in brown corduroy trousers, bent over the seat's front edge and dangling, in worn felt slippers.
# Thigh: lies on the cushion under the belly (the belly rests on it). Shin: hinged at the knee (rig: KneeR / KneeL).
CORD, CORD_D = C.rgb(118, 78, 48), C.rgb(78, 50, 32)          # REQUEST for art-director: Theme.Cord / CordDark
SLIPPER, SLIPPER_L = C.rgb(124, 44, 46), C.rgb(232, 218, 190)  # burgundy felt, cream fleece collar (Theme.Slipper*)
SOLE = C.rgb(64, 48, 40)
THIGH_A = {s: V(2.02 * s, 3.52, -1.35) for s in (1, -1)}
KNEE = {s: V(2.42 * s, 3.44, -3.08) for s in (1, -1)}
ANKLE = {s: KNEE[s] + V(0.04 * s, -0.98, -0.05) for s in (1, -1)}


def thigh_sdf(p, s=None):
    d = None
    for t in ((1, -1) if s is None else (s,)):
        dd = cap(p, THIGH_A[t], KNEE[t], 0.62, 0.52)
        dd = smin(dd, ell(p, THIGH_A[t] + V(0.05 * t, 0.0, -0.75), (0.62, 0.55, 0.85)), 0.3)   # a plump thigh
        d = dd if d is None else np.minimum(d, dd)
    d = smax(d, -(SEAT_L(p) - 0.02), 0.1)        # the weight flattens them onto the cushion
    return d


def shin_sdf(p, s):
    return smin(shin_sdf_no_slipper(p, s), slipper_sdf(p, s), 0.04)


def slipper_sdf(p, s):
    a = ANKLE[s]
    x, y, z = p[:, 0] - a[0], p[:, 1] - a[1], p[:, 2] - a[2]
    q = np.stack([x, y, z], 1).astype(F32)
    body = ell(q, (0.0, -0.3, -0.24), (0.42, 0.26, 0.66))
    toe = rell(q, (0.0, -0.27, -0.66), (0.37, 0.23, 0.32), C.rot((1, 0, 0), -12))         # a plump, slightly upturned toe
    d = smin(body, toe, 0.2)
    d = smax(d, -0.54 - y, 0.04)                                                         # flat sole
    # the heel is trodden down (a worn slip-on): lower behind the ankle
    d = smax(d, y - (-0.08 - 0.18 * smoothstep(0.0, 0.35, z.astype(np.float64))).astype(F32), 0.06)
    collar = np.hypot(np.hypot(x / 1.0, (z + 0.05) / 1.1) - 0.36, (y + 0.1) / 0.9) - 0.1  # fleece collar round the ankle
    d = smin(d, collar.astype(F32), 0.05)
    d = smin(d, ell(q, (0.0, -0.08, 0.0), (0.34, 0.22, 0.34)), 0.08)                        # the foot inside
    return d


def cord_height(q, axis):
    """Corduroy wales running down the leg, a few knee creases and worn shiny patches."""
    q = np.asarray(q, np.float64)
    ax = np.asarray(axis, np.float64)
    ax = ax / np.linalg.norm(ax)
    u = np.cross(ax, [0.0, 0.0, 1.0]) if abs(ax[2]) < 0.9 else np.cross(ax, [1.0, 0.0, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(ax, u)
    ang = np.arctan2(q @ w, q @ u)
    wale = np.abs(np.sin(ang * 26)) ** 0.7
    h = 0.006 * wale + 0.004 * sdf.fbm(q.astype(F32), 0.25, 2, 180).astype(np.float64)
    return h


def cord_paint(fn, axis, seed, slipper=None):
    def paint(p, n):
        p = np.asarray(p, np.float64)
        h = cord_height(p, axis)
        col = np.tile(CORD, (len(p), 1)) * (0.82 + 0.3 * h / 0.006)[:, None]
        col *= (1 + 0.06 * sdf.fbm(p.astype(F32), 0.4, 3, seed)).astype(np.float64)[:, None]
        occ = C.ao(fn, p, n)
        col = mix(col, col * CORD_D / CORD * 0.8, np.clip((1 - occ) * 1.4, 0, 0.85))
        worn = smoothstep(0.35, 0.75, sdf.fbm(p.astype(F32), 0.6, 2, seed + 3).astype(np.float64))
        col = mix(col, col * 1.18, worn * 0.5)
        rough = 0.92 - 0.15 * worn
        if slipper is not None:
            m, sole, fleece, felt_h = slipper(p)
            felt = np.tile(SLIPPER, (len(p), 1)) * (1 + 0.1 * sdf.fbm(p.astype(F32), 0.12, 3, seed + 5)).astype(np.float64)[:, None]
            felt = mix(felt, felt * 1.3, 0.5 * smoothstep(0.3, 0.8, sdf.fbm(p.astype(F32), 0.3, 2, seed + 6).astype(np.float64)))  # worn felt
            felt = mix(felt, felt * 0.6, np.clip((1 - occ) * 1.5, 0, 0.8))
            felt[sole] = SOLE
            fl = np.tile(SLIPPER_L, (len(p), 1)) * (0.85 + 0.2 * sdf.cellular(p.astype(F32), 0.03, seed + 7).astype(np.float64))[:, None]
            felt[fleece] = fl[fleece]
            col[m] = felt[m]
            rough = np.where(m, np.where(sole, 0.7, 0.97), rough)
        return dict(col=col, rough=rough)
    return paint


def build_legs():
    out = []
    for s, tag in ((1, "R"), (-1, "L")):
        fn = lambda p, s=s: thigh_sdf(p, s)  # noqa: E731
        lo, hi = THIGH_A[s] - V(1.0, 1.0, 1.5), KNEE[s] + V(0.9, 0.9, -0.9)
        lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
        part = C.organic(fn, lo, hi, 0.03, 500, smooth=4)
        ax = KNEE[s] - THIGH_A[s]
        out.append(C.bake_hi("Thigh" + tag, part, 256, cord_paint(fn, ax, 181 + s), fn,
                             height=lambda q, ax=ax: cord_height(q, ax)))
        fn2 = lambda p, s=s: shin_sdf(p, s)  # noqa: E731
        a = ANKLE[s]
        lo, hi = a + V(-0.7, -0.75, -1.2), KNEE[s] + V(0.7, 0.65, 0.7)
        part = C.organic(fn2, np.minimum(lo, hi), np.maximum(lo, hi), 0.022, 900, smooth=3)

        def slip(p, s=s, a=a):
            ps = p.astype(F32)
            m = slipper_sdf(ps, s) < shin_sdf_no_slipper(ps, s) + 0.01
            m &= p[:, 1] < a[1] + 0.02
            sole = m & (p[:, 1] < a[1] - 0.47)
            x, y, z = p[:, 0] - a[0], p[:, 1] - a[1], p[:, 2] - a[2]
            fleece = m & (np.abs(np.hypot(x, (z + 0.05) / 1.1) - 0.36) < 0.16) & (y > -0.24)
            return m, sole, fleece, None

        def shin_h(q, s=s, a=a):
            m = (slipper_sdf(q.astype(F32), s) < shin_sdf_no_slipper(q.astype(F32), s) + 0.01) & (q[:, 1] < a[1] + 0.02)
            felt = 0.004 * sdf.fbm(q.astype(F32), 0.05, 3, 190).astype(np.float64) \
                + 0.008 * sdf.fbm(q.astype(F32), 0.03, 2, 191).astype(np.float64) * (q[:, 1] > a[1] - 0.2)
            return np.where(m, felt, cord_height(q, V(0, 1, 0)))
        out.append(C.bake_hi("Shin" + tag, part, 512, cord_paint(fn2, V(0, 1, 0), 185 + s, slipper=slip), fn2,
                             height=shin_h))
    return out


def shin_sdf_no_slipper(p, s):
    k, a = KNEE[s], ANKLE[s]
    d = sdf.sph(p, k.astype(F32), 0.5)
    d = smin(d, cap(p, k, a, 0.48, 0.38), 0.15)
    d = smin(d, ell(p, k + V(0.02 * s, -0.42, 0.06), (0.47, 0.42, 0.47)), 0.25)
    q = p.astype(np.float64) - (a + V(0, 0.08, 0))
    cuff = np.hypot(np.hypot(q[:, 0], q[:, 2]) - 0.38, q[:, 1] / 1.3) - 0.1
    d = smin(d, cuff.astype(F32), 0.05)
    return smax(d, (a[1] - 0.06) - p[:, 1], 0.03)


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
    d = smax(d, -(thigh_sdf(p) - 0.012), 0.08)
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
    part = C.organic(jumper_sdf, (-3.7, 3.4, -3.2), (3.7, 7.0, 2.6), 0.035, 2800, smooth=3)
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

    return C.bake_hi("Jumper", part, 1024, paint, jumper_sdf, height=height, reach=0.06)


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
    "Legs": build_legs,
}

PIVOTS = {
    "Hip": HIP.tolist(), "Neck": NECK.tolist(), "EyeR": EYE_C[1].tolist(), "EyeL": EYE_C[-1].tolist(),
    "BrowR": BROW_MID[1].tolist(), "BrowL": BROW_MID[-1].tolist(), "Moustache": MOUS_ROOT.tolist(),
    "TuskR": TUSK_ROOT[1].tolist(), "TuskL": TUSK_ROOT[-1].tolist(), "HatBase": HAT_BASE.tolist(),
    "Bobble": BOBBLE_C.tolist(),
    "LeanPivot": LEAN_PIVOT.tolist(), "KneeR": KNEE[1].tolist(), "KneeL": KNEE[-1].tolist(),
    "ShoulderR": SH[1].tolist(), "ElbowR": EL[1].tolist(), "WristR": WR[1].tolist(), "GripR": GRIP[1].tolist(),
    "ShoulderL": SH[-1].tolist(), "ElbowL": EL[-1].tolist(), "WristL": WR[-1].tolist(), "GripL": GRIP[-1].tolist(),
}

PKL = os.path.join(C.OUT, "walrus_nodes.pkl")


def main(which):
    nodes = {}
    if os.path.exists(PKL):
        nodes = pickle.load(open(PKL, "rb"))
    for k in which or BUILDERS:
        if k == "Legs":
            nodes.pop("Hind", None)
        print(k, flush=True)
        for nd in BUILDERS[k]():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(PKL, "wb"))
    print("nodes:", sorted(nodes), "tris:", sum(len(n["f"]) for n in nodes.values()))


if __name__ == "__main__":
    main(sys.argv[1:])
