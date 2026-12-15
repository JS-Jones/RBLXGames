#!/usr/bin/env python3
"""Pigeon (game 004 hero mesh, "Don't Shoot the Pigeons!"): a plain cute cartoon pigeon. SDF + marching cubes organic
nodes, xatlas UVs, one baked RGBA colour PNG per node, one GLB with 5 nodes (Body, Head, WingL, WingR, Tail).
The old mind-control helmet is an OPTIONAL M2 hat: `--helmet` also writes out/helmet.glb (one node `Helmet`, same
model frame as Head, weld it to Head); it is never part of the default pigeon.glb or the default previews.

    python3 games/004-bird-brain-heist/assets/pigeon/build.py              # build, export, previews
    python3 .../pigeon/build.py --render-only                              # previews from the cache
    python3 .../pigeon/build.py --plain                                    # "Plain" recolour texture set -> out/plain/pigeon_plain.glb

--plain (cosmetics.md): the same geometry, no neck sheen, wing bars / tail band / hood painted at alpha <= 0.35 in a
darker shade (they darken any MeshPart.Color); eyes, beak, cere and feet unchanged. One upload shared by 12 bird looks.

Authored in the Roblox frame (+Y up, facing -Z, studs; origin = ground under the body, feet at y = 0). Export negates
Z and flips the winding (Roblox mirrors Z on glTF import) so it lands exactly as authored. WingL is the bird's left
(-X). Every node's joint pivot (Roblox model space) is in out/pivots.json.
Feather areas are painted with low alpha so MeshPart.Color recolours them (default PigeonSlate); eyes, beak, neck
sheen, feet, wing bars and tail band are opaque or strong.
"""
import argparse
import json
import os
import pickle
import sys
import time

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import meshlib as M  # noqa: E402
from meshlib import K, sdf, rgb  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")

SLATE = rgb(124, 138, 170)
INK = rgb(22, 26, 48)
TEAL, PURPLE = rgb(40, 170, 150), rgb(130, 80, 190)
EYEOR, CREAM, PINK = rgb(255, 150, 40), rgb(236, 222, 196), rgb(236, 140, 150)
CHROME, COAL, MAGENTA = rgb(214, 222, 232), rgb(34, 36, 44), rgb(236, 64, 196)
WHITE = rgb(250, 250, 246)

FEATH, EYE, HELM, WIRE, ANT = range(5)
PLAIN = False   # --plain texture set

# ---------------- skeleton (Roblox model space) ----------------
H = np.array([0.0, 3.5, -1.55])            # head centre
NECK = np.array([0.0, 2.75, -1.1])         # Head joint pivot
SH = {-1: np.array([-1.0, 2.3, -0.5]), 1: np.array([1.0, 2.3, -0.5])}   # shoulders (WingL = -1)
TAILP = np.array([0.0, 2.1, 1.75])         # Tail joint pivot
HAX = sdf.nrm((0, 1, 0.42)).astype(np.float64)   # helmet axis: tipped back so the brim clears the eyes
HELM_C = H + np.array([0, 0.06, 0.08])
HELM_R = 1.06
ANT_BASE = HELM_C + HAX * HELM_R
ANT_LEN = 1.2
BULB = ANT_BASE + HAX * (ANT_LEN + 0.12)
BULB_D = 0.5
GAZE = {s: sdf.nrm((0.32 * s, 0.06, -1)).astype(np.float64) for s in (-1, 1)}
EYEC = {s: H + np.array([0.5 * s, 0.12, -0.66]) for s in (-1, 1)}
EYE_R = 0.42
BEAK_A = H + np.array([0, -0.2, -0.78])
BEAK_B = H + np.array([0, -0.42, -1.5])
TUFT = [(H + np.array([0.0, 0.8, -0.2]), H + np.array([0.0, 1.42, 0.12]), 0.2),
        (H + np.array([-0.16, 0.78, -0.05]), H + np.array([-0.42, 1.22, 0.32]), 0.16),
        (H + np.array([0.16, 0.78, -0.05]), H + np.array([0.42, 1.22, 0.32]), 0.16)]
FOOT = []
for s in (-1, 1):
    hip = (0.42 * s, 0.62, -0.25)
    ank = (0.48 * s, 0.2, -0.45)
    FOOT.append((hip, ank, 0.16))
    for dx, dz in ((-0.2, -0.45), (0.0, -0.55), (0.2, -0.45)):
        FOOT.append((ank, (0.48 * s + dx, 0.11, -0.45 + dz), 0.11))
    FOOT.append((ank, (0.48 * s, 0.13, -0.1), 0.09))


# ---------------- SDFs ----------------
def body_sdf(p):
    d = sdf.ell(p, (0, 1.78, -0.5), (1.3, 1.28, 1.55))
    d = sdf.smin(d, sdf.ell(p, (0, 1.95, 0.85), (0.98, 0.86, 1.35)), 0.6)
    d = sdf.smin(d, sdf.ell(p, (0, 2.6, -1.05), (0.78, 0.72, 0.72)), 0.45)
    feet = None
    for a, b, r in FOOT:
        f = sdf.cap(p, a, b, r)
        feet = f if feet is None else sdf.smin(feet, f, 0.06)
    return sdf.smin(d, feet, 0.1)


def head_sdf(p):
    d = sdf.ell(p, H, (0.98, 0.96, 1.0))
    d = sdf.smin(d, sdf.cap(p, NECK + np.array([0, -0.25, 0.1]), H + np.array([0, -0.2, 0.15]), 0.74), 0.35)
    d = sdf.smin(d, sdf.cap(p, BEAK_A, BEAK_B, 0.3, 0.08), 0.12)
    d = sdf.smin(d, sdf.ell(p, H + np.array([0, -0.04, -0.86]), (0.24, 0.15, 0.22)), 0.06)   # cere
    for a, b, r in TUFT:                                                                       # cowlick tuft
        d = sdf.smin(d, sdf.cap(p, a, b, r, 0.05), 0.1)
    return d


def wing_sdf(s):
    def fn(p):
        q = p.copy()
        q[:, 0] *= s * -1      # author the left wing (-X); mirror for the right
        d = sdf.ell(q, (-1.85, 2.32, -0.35), (1.05, 0.25, 0.9))
        d = sdf.smin(d, sdf.ell(q, (-2.95, 2.34, -0.1), (0.8, 0.18, 0.85)), 0.35)
        for x0 in (-1.35, -1.75, -2.15, -2.5):                       # secondaries (scalloped trailing edge)
            d = sdf.smin(d, sdf.cap(q, (x0, 2.32, 0.0), (x0 - 0.05, 2.3, 0.82), 0.2, 0.16), 0.12)
        for tip in ((-3.75, 2.32, 0.45), (-3.6, 2.32, 0.85), (-3.25, 2.31, 1.12), (-2.85, 2.3, 1.2)):   # primaries
            d = sdf.smin(d, sdf.cap(q, (-2.9, 2.34, 0.0), tip, 0.2, 0.13), 0.12)
        return d
    return fn


def tail_sdf(p):
    d = sdf.ell(p, (0, 2.05, 2.25), (0.6, 0.22, 0.75))
    for tx, tz in ((-0.8, 3.35), (-0.42, 3.55), (0.0, 3.62), (0.42, 3.55), (0.8, 3.35)):
        d = sdf.smin(d, sdf.cap(p, (tx * 0.2, 2.05, 2.0), (tx, 1.9, tz), 0.2, 0.22), 0.15)
    return d


def all_sdf(p):
    d = sdf.smin(body_sdf(p), head_sdf(p), 0.2)
    d = np.minimum(d, wing_sdf(-1)(p))
    d = np.minimum(d, wing_sdf(1)(p))
    d = np.minimum(d, tail_sdf(p))
    return d


# ---------------- helmet hardware ----------------
def helmet():
    R = HELM_R
    t0 = np.radians(12)
    yb = R * np.sin(t0) - 0.25
    prof = [(0.0, yb), (R - 0.25, yb), (R + 0.1, yb + 0.05), (R + 0.12, R * np.sin(t0))]
    prof += [(R * np.cos(t), R * np.sin(t)) for t in np.radians(np.linspace(14, 90, 7))]
    prof[-1] = (0.0, R)
    dome = K.lathe(prof, 24, origin=HELM_C, axis=HAX, mat=HELM)
    collar = K.lathe([(0, 0), (0.17, 0), (0.17, 0.16), (0.1, 0.24), (0, 0.24)], 10, origin=ANT_BASE - HAX * 0.05, axis=HAX, mat=HELM)
    stalk = K.lathe([(0, 0), (0.075, 0), (0.075, ANT_LEN), (0.0, ANT_LEN + 0.02)], 8, origin=ANT_BASE, axis=HAX, mat=ANT)
    parts = [dome, collar, stalk]
    # two coiled wires from the brim to the back of the neck
    for s in (-1, 1):
        a = HELM_C + np.array([0.88 * s, -0.05, 0.45])
        b = H + np.array([0.42 * s, -0.75, 0.55])
        axis = b - a
        L = np.linalg.norm(axis)
        e1, e2, ax = sdf.frame(axis, (0, 0, 1))
        ts = np.linspace(0, 1, 40)
        bow = np.sin(ts * np.pi)[:, None] * np.array([0.25 * s, 0, 0.35])
        coil = 0.11 * (np.cos(ts * 2 * np.pi * 5)[:, None] * e1 + np.sin(ts * 2 * np.pi * 5)[:, None] * e2)
        path = a + ts[:, None] * axis + bow + coil
        del L
        parts.append(K.sweep(path, 0.065, seg=5, samples=36, mat=WIRE))
    return K.merge(parts)


def eyes():
    out = []
    for s in (-1, 1):
        out.append(M.sphere(EYEC[s], EYE_R, 14, 10, mat=EYE, axis=GAZE[s]))
    return K.merge(out)


# ---------------- paint ----------------
def core_sdf(p):
    return np.minimum(sdf.smin(body_sdf(p), head_sdf(p), 0.2), tail_sdf(p))


def ao(p, n, occ=None):
    occ = occ or all_sdf
    acc = np.zeros(len(p))
    base = occ(p.astype(np.float32))          # cancels marching-cubes surface error (no contour banding)
    for i, d in enumerate((0.15, 0.35, 0.7)):
        v = occ((p + n * d).astype(np.float32)) - base
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.5, 0, 1)


def feather(p, n, dark=None, occ_fn=None):
    """Recolourable feathers: RGB = shaded default slate, alpha = how much of that shading/marking must show."""
    occ = ao(p, n, occ_fn)
    k = (1 - occ) * 0.55 + np.clip(-n[:, 1], 0, 1) * 0.08
    k = k + 0.04 * sdf.fbm(p, 0.35, 2, 3)
    col = SLATE * (1 - np.clip(k, 0, 1))[:, None]
    alpha = np.clip(k * 1.3, 0, 1)
    if dark is not None:
        if PLAIN:
            col = col + (INK - col) * (dark * 0.6)[:, None]
            alpha = np.maximum(alpha, np.clip(dark, 0, 1) * 0.35 / 0.85)
        else:
            col = col + (INK - col) * dark[:, None]
            alpha = np.maximum(alpha, np.clip(dark * 1.7, 0, 1))
    return col, alpha, occ


def sheen(p, col, alpha, w):
    if PLAIN:
        return col, alpha
    ang = np.arctan2(p[:, 0], -(p[:, 2] - NECK[2]))
    t = np.clip(0.5 + 0.5 * np.sin(ang * 1.5 + p[:, 1] * 2.5), 0, 1)
    c = TEAL * (1 - t)[:, None] + PURPLE * t[:, None]
    c = c * (0.82 + 0.18 * np.clip(alpha, 0, 1))[:, None]
    col = col + (c - col) * w[:, None]
    alpha = alpha + (1 - alpha) * w
    return col, alpha


def paint_body(p, n, mat):
    col, alpha, occ = feather(p, n, None, core_sdf)     # wings move: don't bake their shadow on the body
    # neck sheen band where the head sits
    w = np.clip(1 - np.abs(p[:, 1] - 2.55) / 0.45, 0, 1) * np.clip((-0.45 - p[:, 2]) / 0.4, 0, 1)
    w = np.clip(w * 2.2, 0, 1)
    col, alpha = sheen(p, col, alpha, w)
    # feet
    fd = np.min([sdf.cap(p, a, b, r) for a, b, r in FOOT], axis=0)
    foot = (fd < 0.035) & (p[:, 1] < 0.75)
    fc = PINK * (0.7 + 0.3 * occ[foot])[:, None]
    nail = p[foot, 2] < -0.88
    fc[nail] = CREAM * 0.9
    col[foot] = fc
    alpha[foot] = 1
    return col, alpha


def paint_head(p, n, mat):
    hood = np.clip((p[:, 1] - (H[1] - 0.55)) / 0.5, 0, 1) * 0.3      # rock-pigeon darker hood: eyes pop
    col, alpha, occ = feather(p, n, hood, core_sdf)
    col = col.copy()
    alpha = alpha.copy()
    # neck sheen on the lower neck
    w = np.clip((H[1] - 0.45 - p[:, 1]) / 0.35, 0, 1)
    col, alpha = sheen(p, col, alpha, w)
    # beak + cere
    bt = sdf.seg_t(p, BEAK_A, BEAK_B)
    bd = sdf.cap(p, BEAK_A, BEAK_B, 0.3, 0.08)
    beak = (bd < 0.03) & (bt > 0.08) & (mat == FEATH)
    bc = np.tile(CREAM * 0.92, (int(beak.sum()), 1))
    tip = bt[beak] > 0.78
    bc[tip] = COAL * 1.6
    col[beak] = bc * (0.75 + 0.25 * occ[beak])[:, None]
    alpha[beak] = 1
    cere = (sdf.ell(p, H + np.array([0, -0.04, -0.86]), (0.27, 0.18, 0.25)) < 0.02) & (mat == FEATH) & (p[:, 1] > BEAK_A[1] - 0.02)
    col[cere] = WHITE * 0.97
    alpha[cere] = 1
    # googly eyes: white, orange iris ring, big black pupil, catch-light
    e = mat == EYE
    if e.any():
        q = p[e].astype(np.float64)
        s = np.sign(q[:, 0])
        g = np.where(s[:, None] < 0, GAZE[-1], GAZE[1])
        c0 = np.where(s[:, None] < 0, EYEC[-1], EYEC[1])
        v = q - c0
        v /= np.linalg.norm(v, axis=1, keepdims=True)
        cang = np.einsum("ij,ij->i", v, g)
        ec = np.tile(WHITE, (len(q), 1))
        ec[cang > np.cos(np.radians(40))] = EYEOR
        ec[cang > np.cos(np.radians(27))] = rgb(14, 14, 22)
        up = np.array([0.0, 1, 0])
        catch = (np.einsum("ij,j->i", v, up) > 0.36) & (cang > np.cos(np.radians(30))) & (np.abs(v[:, 0] - g[:, 0] + 0.12 * s) < 0.12)
        ec[catch] = WHITE
        rim = cang < np.cos(np.radians(78))
        ec[rim] = ec[rim] * 0.82
        col[e] = ec
        alpha[e] = 1
    # helmet: toon chrome (sky band, dark horizon, light floor) + tinfoil crinkle + rivets on the brim
    h = (mat == HELM) | (mat == ANT)
    if h.any():
        q = p[h].astype(np.float64)
        nn = n[h]
        y = nn[:, 1]
        crink = sdf.vnoise(q.astype(np.float32), 0.16, 7) * 0.6 + sdf.vnoise(q.astype(np.float32), 0.06, 9) * 0.4
        t = y + 0.16 * crink                       # wobbly env bands = crinkled tinfoil
        ss = lambda e0, e1, x: np.clip((x - e0) / (e1 - e0), 0, 1)  # noqa: E731
        lo_, dk, st, hi_ = rgb(168, 178, 196), rgb(84, 96, 122), rgb(196, 206, 222), rgb(242, 246, 252)
        base = lo_[None] + (dk - lo_)[None] * ss(-0.15, -0.02, t)[:, None]
        base = base + (st - base) * ss(0.1, 0.18, t)[:, None]
        base = base + (hi_ - base) * ss(0.8, 0.86, t)[:, None]
        glint = np.einsum("ij,j->i", nn, sdf.nrm((-0.5, 0.75, -0.45)).astype(np.float64))
        base = base + (1 - base) * ss(0.9, 0.95, glint + 0.05 * crink)[:, None]
        rel = q - HELM_C
        hgt = rel @ HAX
        brim = (hgt < HELM_R * np.sin(np.radians(13))) & (mat[h] == HELM)
        e1 = np.cross(HAX, [1.0, 0, 0])
        ang = np.arctan2(rel @ np.array([1.0, 0, 0]), rel @ e1)
        rv = brim & (np.abs(((ang / (2 * np.pi) * 10) % 1) - 0.5) < 0.07) & (np.abs(hgt - (HELM_R * np.sin(np.radians(12)) - 0.12)) < 0.06)
        base[brim] = rgb(140, 150, 170) * (0.9 + 0.1 * np.clip(y[brim] + 0.5, 0, 1))[:, None]
        base[rv] = rgb(236, 240, 248)
        a = mat[h] == ANT
        base[a] = CHROME * 0.85
        col[h] = np.clip(base, 0, 1)
        alpha[h] = 1
    w2 = mat == WIRE
    if w2.any():
        col[w2] = MAGENTA * 0.55 + COAL * 0.45
        alpha[w2] = 1
    return col, alpha


def paint_wing(s):
    def fn(p, n, mat):
        x = s * p[:, 0]                        # outward distance, positive (WingL s = -1 lives at -X)
        z = p[:, 2]
        bars = np.zeros(len(p))
        inner = np.clip((2.75 - x) / 0.25, 0, 1) * np.clip((x - 1.2) / 0.2, 0, 1)
        for zc in (0.05, 0.42):
            bars = np.maximum(bars, np.clip((1 - np.abs(z - zc - 0.05 * (x - 1.8)) / 0.15) * 2.5, 0, 1) * inner)
        prim = np.clip((x - 2.85) / 0.35, 0, 1) * np.clip((z + 0.2) / 0.3, 0, 1)
        top = n[:, 1] > -0.2
        dark = np.maximum(bars * 0.85 * top, prim * 0.72)
        col, alpha, _ = feather(p, n, dark)
        under = n[:, 1] < -0.4
        col[under] = col[under] * 0.85 + WHITE * 0.15
        return col, alpha
    return fn


def paint_tail(p, n, mat):
    r = np.linalg.norm((p - TAILP)[:, [0, 2]], axis=1)
    band = np.clip((r - 1.3) / 0.12, 0, 1) * 0.85
    col, alpha, _ = feather(p, n, band)
    return col, alpha


# ---------------- nodes ----------------
NODES = {  # name: (builder, tri budget, texture px, painter)
    "Body": (lambda: M.organic(body_sdf, (-1.5, -0.05, -2.3), (1.5, 3.4, 2.6), 0.04, 1800, FEATH), 512, paint_body),
    "Head": (None, 512, paint_head),
    "WingL": (lambda: M.organic(wing_sdf(-1), (-4.1, 1.85, -1.4), (-0.7, 2.8, 1.6), 0.028, 700, FEATH, smooth=4), 256, paint_wing(-1)),
    "WingR": (lambda: M.organic(wing_sdf(1), (0.7, 1.85, -1.4), (4.1, 2.8, 1.6), 0.028, 700, FEATH, smooth=4), 256, paint_wing(1)),
    "Tail": (lambda: M.organic(tail_sdf, (-1.2, 1.5, 1.4), (1.2, 2.5, 4.0), 0.03, 350, FEATH, smooth=4), 256, paint_tail),
}
ORDER = ["Body", "Head", "WingL", "WingR", "Tail"]


def build_head():
    hw = eyes()
    org = M.organic(head_sdf, (-1.2, 2.2, -3.1), (1.2, 5.3, -0.3), 0.035, 2600 - hw.tris(), FEATH)
    return K.merge([org, hw])


def build_helmet():
    """Optional M2 hat (old mind-control helmet): chrome cap, coiled wires, antenna. Bulb = a code Neon Ball."""
    return M.build_node("Helmet", helmet(), 256, paint_head)


def build(name):
    t0 = time.time()
    fn, res, paint = NODES[name]
    part = build_head() if name == "Head" else fn()
    nd = M.build_node(name, part, res, paint)
    print(f"  {name}: {len(nd['f'])} tris, {res}px, {time.time() - t0:.1f}s", flush=True)
    return nd


JOINTS = {"Head": ("Body", NECK), "WingL": ("Body", SH[-1]), "WingR": ("Body", SH[1]), "Tail": ("Body", TAILP)}


def pivots(nodes):
    out = {"frame": "Roblox studs, model space: +Y up, facing -Z, origin = ground under the body (feet at y 0)",
           "nodes": {}, "joints": {}, "codeParts": {}}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        out["nodes"][nd["name"]] = {"centre": ((lo + hi) / 2).round(3).tolist(), "size": (hi - lo).round(3).tolist(),
                                    "tris": int(len(nd["f"]))}
    for c, (par, piv) in JOINTS.items():
        out["joints"][c] = {"part0": par, "pivot": np.round(piv, 3).tolist()}
    out["optionalHat"] = {"file": "helmet.glb (M2, not uploaded)", "node": "Helmet", "weldTo": "Head",
                          "bulb": {"shape": "Ball", "diameter": BULB_D, "pos": BULB.round(3).tolist(),
                                   "color": [236, 64, 196], "material": "Neon"}}
    out["codeParts"]["CarryAttach"] = {"parent": "Body", "pos": [0, -0.25, -0.35], "note": "card centre, under the feet"}
    out["defaultColor"] = [124, 138, 170]
    out["poseNotes"] = ("wing R = Yaw(-yaw*s) * Roll(roll*s) about the shoulder (s = -1 WingL, +1 WingR; roll + = tip up). "
                        "Glide roll 8; flap roll +55..-35; dive roll 20 yaw 55; folded idle roll -30 yaw 80 "
                        "dash (wings tucked) roll -10 yaw 82, body pitch -12, head pitch +8, tail pitch +6 "
                        "(previewed in preview_poses.png). Head/Tail pitch about +X at their pivots.")
    return out


# ---------------- preview poses ----------------
def pose(wing_roll=0.0, wing_yaw=0.0, head_pitch=0.0, tail_pitch=0.0, body=(np.eye(3), np.zeros(3))):
    Rb, tb = body
    P = {"Body": (Rb, tb)}

    def chain(R, t):
        return Rb @ R, Rb @ t + tb
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        R = M.rot((0, 1, 0), -wing_yaw * s) @ M.rot((0, 0, 1), wing_roll * s)   # roll, then sweep back
        P[nm] = chain(*M.about(R, SH[s]))
    P["Head"] = chain(*M.about(M.rot((1, 0, 0), head_pitch), NECK))
    P["Tail"] = chain(*M.about(M.rot((1, 0, 0), tail_pitch), TAILP))
    return P


def previews(nodes):
    def scene(tint, P):
        ns = [M.as_render(nd, tint) for nd in nodes]
        return ns, P
    glide = pose(wing_roll=8, tail_pitch=0)
    flap = pose(wing_roll=55, tail_pitch=-10)
    fold = pose(wing_roll=-30, wing_yaw=80)
    dive = pose(wing_roll=20, wing_yaw=55, body=M.about(M.rot((1, 0, 0), -35), (0, 2, 0)))
    dash = pose(wing_roll=-10, wing_yaw=82, head_pitch=8, tail_pitch=6, body=M.about(M.rot((1, 0, 0), -12), (0, 2, 0)))
    shots = {
        "iso": (scene(SLATE, glide), (-9.5, 8.5, -10.5), (0, 2.1, 0.2), 38, "Pigeon glide, iso (default slate)"),
        "side": (scene(SLATE, glide), (-13, 2.6, -0.6), (0, 2.2, 0.2), 32, "Side (glide)"),
        "front": (scene(SLATE, flap), (2.5, 4.2, -11.5), (0, 2.6, 0), 36, "Front 3/4, flap-up"),
        "poses": None,
    }
    for key in ("iso", "side", "front"):
        (ns, P), eye, tgt, fov, lab = shots[key]
        t0 = time.time()
        im = M.shot(ns, P, eye, tgt, 900, 700, fov, lab)
        M.with_inset(im, 64, 3).save(os.path.join(HERE, f"preview_{key}.png"))
        print(f"  preview_{key}: {time.time() - t0:.1f}s", flush=True)
    # poses sheet (3 x 2): glide, flap, DASH, dive, idle, gold skin; each tile has a game-size inset
    tiles = []
    for (tint, P), lab, eye in (((SLATE, glide), "glide", (-9.5, 8.0, -10.5)), ((SLATE, flap), "flap (up)", (-9.5, 8.0, -10.5)),
                                ((SLATE, dash), "DASH (wings tucked)", (-11, 5.5, -7.5)), ((SLATE, dive), "dive", (-9.5, 8.0, -10.5)),
                                ((SLATE, fold), "idle (folded)", (-9.5, 8.0, -10.5)), ((rgb(255, 198, 40), glide), "skin: Color = gold", (-9.5, 8.0, -10.5))):
        ns, PP = scene(tint, P)
        tiles.append(M.with_inset(M.shot(ns, PP, eye, (0, 2.3, 0.2), 600, 450, 42, lab), 32, 3))
    strip = Image.new("RGB", (1800, 900))
    for i, t in enumerate(tiles):
        strip.paste(t, ((i % 3) * 600, (i // 3) * 450))
    strip.save(os.path.join(HERE, "preview_poses.png"))


def save(nd):
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
        pickle.dump(nd, fh)


def load():
    out = []
    for n in ORDER:
        with open(os.path.join(OUT, "nodes", n + ".pkl"), "rb") as fh:
            out.append(pickle.load(fh))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--nodes", default="")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--helmet", action="store_true", help="also write the optional M2 hat out/helmet.glb")
    ap.add_argument("--plain", action="store_true", help="the Plain recolour texture set -> out/plain/pigeon_plain.glb")
    a = ap.parse_args()
    global OUT, PLAIN
    if a.plain:
        PLAIN = True
        OUT = os.path.join(HERE, "out", "plain")
        a.no_render = True
    os.makedirs(OUT, exist_ok=True)
    if not a.render_only:
        want = [n for n in a.nodes.split(",") if n] or ORDER
        have = {n for n in ORDER if os.path.exists(os.path.join(OUT, "nodes", n + ".pkl"))}
        for n in ORDER:
            if n in want or n not in have:
                save(build(n))
    nodes = load()
    for nd in nodes:
        assert len(nd["f"]) <= 10000, nd["name"]
    glb = "pigeon_plain.glb" if PLAIN else "pigeon.glb"
    tris = M.export(nodes, os.path.join(OUT, glb))
    with open(os.path.join(OUT, "pivots.json"), "w") as fh:
        json.dump(pivots(nodes), fh, indent=1)
    print(f"{glb}: {tris} tris {({nd['name']: len(nd['f']) for nd in nodes})}, "
          f"{os.path.getsize(os.path.join(OUT, glb)) / 1e3:.0f} kB")
    if a.helmet:
        hn = build_helmet()
        print(f"helmet.glb (optional hat): {M.export([hn], os.path.join(OUT, 'helmet.glb'))} tris")
    if not a.no_render:
        previews(nodes)


if __name__ == "__main__":
    main()
