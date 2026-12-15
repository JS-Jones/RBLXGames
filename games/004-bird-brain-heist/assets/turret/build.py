#!/usr/bin/env python3
"""The Turret (game 004 hero mesh, player-manned; sunny cartoon military base, no snow): a chunky toy-army sentry gun emplacement.
One GLB, 6 nodes:
  Base    static: steel deck, hazard-striped ring, a 2-layer sandbag wall
  Ring    yaw about +Y: armoured turntable with a hazard-striped skirt and bolts
  Head    weld to Ring: angular armoured housing (camo olive, panel lines, rivets, white army stars), paint-shell ammo box
          with a feed chute, commander hatch, beacon housing, radar mast, whip antenna
  Radar   spin about +Y on its mast (weld chain Ring -> Head -> Radar)
  Mount   pitch about +X: round gun mantlet + sight box
  Barrel  weld to Mount, recoil along local +Z: heavy barrel, fume-extractor bulge, clamp, muzzle brake with vents,
          LaserRed muzzle ring, a chunky orange toy paint-shell round loaded in the bore (non-gory: hits = paint splat + feather poof)
Code parts (out/pivots.json): StatusLight (Neon Ball in the beacon housing on Head) and SightLens (Neon disc on Mount):
Coal/dim while reloading, LaserRed when the shot is ready.

    python3 games/004-bird-brain-heist/assets/turret/build.py [--nodes Head,Barrel] [--render-only]
    python3 .../turret/build.py --skin DesertCamo     # a shop skin (cosmetics.md) -> out/skins/<Key>/turret_<Key>.glb
    python3 .../turret/build.py --skin all            # every skin in SKINS

Skins keep the geometry, the LaserRed muzzle ring, the white stars, hazard stripes, the orange round and the Base deck;
they repaint the armour (camo / flat / panels / disco tiles) and the trim.

Roblox frame (+Y up, facing -Z, studs); origin = deck base centre = the tower platform top, y = 0. Export negates Z
(Roblox mirrors Z on glTF import). Opaque colour textures only.
"""
import argparse
import json
import os
import pickle
import sys
import time

import numpy as np
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import meshlib as M  # noqa: E402
from meshlib import K, sdf, rgb  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")

OLIVE, OLIVED, STEEL = rgb(104, 124, 72), rgb(74, 90, 52), rgb(62, 74, 96)
CAMO3 = rgb(140, 138, 92)
SHELL, COAL = rgb(255, 128, 30), rgb(34, 36, 44)
GOLD, RED, WHITE = rgb(255, 198, 40), rgb(255, 44, 56), rgb(240, 242, 236)
SAND, SANDD = rgb(196, 170, 118), rgb(150, 126, 84)
GUN = rgb(88, 100, 118)

(M_OLIVE, M_OLIVED, M_STEEL, M_DARK, M_SAND, M_HAZ, M_SHELL, M_BARREL, M_BRAKE, M_DECK, M_GUN) = range(11)

DECK_R = 7.7
RING_R, RING_Y = 5.7, (1.8, 3.0)
HULL_SECTIONS = [  # (y, half-width, z front, z back, corner chamfer)
    (3.0, 4.3, -3.8, 3.8, 0.8),
    (5.0, 4.9, -4.9, 4.6, 0.9),
    (8.4, 3.8, -2.6, 4.9, 0.8),
    (9.2, 3.1, -1.9, 4.2, 0.7),
]
TOP_Y = 9.2
BELT_Y = 5.0
MP = np.array([0.0, 6.2, -4.3])          # Mount pitch pivot (trunnion axis X)
MANT_R, MANT_W = 2.2, 2.7
BAR_H = (4.4, 17.0)                       # barrel span along -Z (h = -z): breech .. muzzle front
BRAKE = (14.6, 16.8)
BALL_R = 1.05
BALL_H = 16.65
BOX = np.array([-5.75, 5.9, 0.8])        # ammo box centre (left side of the head, above the sandbags)
BOX_H = np.array([0.95, 1.4, 2.0])
BEACON = np.array([0.0, TOP_Y, 3.0])     # status light housing base
HATCH = np.array([1.95, TOP_Y, 2.3])
RADAR = np.array([-2.0, TOP_Y, 2.9])     # radar mast base
RADAR_TOP = RADAR + np.array([0, 1.5, 0])
ANT = np.array([3.25, 7.3, 4.55])        # whip antenna base (rear right)
STAR_TOP = np.array([0.0, TOP_Y, 0.5])
SIGHT = np.array([1.95, MP[1] + 2.2, -4.6])


# ---------------- helpers ----------------
def hull_part(pts, mat):
    pts = np.asarray(pts, np.float64)
    h = ConvexHull(pts)
    f = h.simplices.copy()
    c = pts.mean(0)
    fn = np.cross(pts[f[:, 1]] - pts[f[:, 0]], pts[f[:, 2]] - pts[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, pts[f].mean(1) - c) < 0
    f[flip] = f[flip][:, ::-1]
    return K.weld_split(K.Part(pts, f, mat), 25)


def octo(y, hw, zf, zb, ch):
    return [(-hw + ch, y, zf), (hw - ch, y, zf), (hw, y, zf + ch), (hw, y, zb - ch), (hw - ch, y, zb), (-hw + ch, y, zb),
            (-hw, y, zb - ch), (-hw, y, zf + ch)]


def bev(r, h0, h1, b=0.08):
    return [(0, h0), (r - b, h0), (r, h0 + b), (r, h1 - b), (r - b, h1), (0, h1)]


def ss(e0, e1, x):
    return np.clip((x - e0) / (e1 - e0), 0, 1)


def star_mask(u, v, r_out, r_in=None):
    """Inside a 5-point star (point up) in 2D coords u (right), v (up)."""
    r_in = r_out * 0.42 if r_in is None else r_in
    a = np.arctan2(u, v)                                   # 0 = up
    t = np.abs(((a + np.pi / 5) % (2 * np.pi / 5)) - np.pi / 5)
    p0 = np.array([r_out, 0.0])
    p1 = r_in * np.array([np.cos(np.pi / 5), np.sin(np.pi / 5)])
    e = p1 - p0
    dx, dy = np.cos(t), np.sin(t)
    s = (p0[0] * e[1] - p0[1] * e[0]) / (dx * e[1] - dy * e[0])
    return np.hypot(u, v) < s


# ---------------- geometry ----------------
def base():
    parts = [K.lathe([(0, 0), (DECK_R - 0.1, 0), (DECK_R, 0.1), (DECK_R, 0.45), (DECK_R - 0.15, 0.55), (0, 0.55)], 64,
                     mat=M_DECK)]
    rng = np.random.default_rng(11)
    n = 15
    for layer in range(2):
        y = 0.55 + 0.46 + layer * 0.86
        for i in range(n):
            a = 2 * np.pi * (i + 0.5 * layer) / n + rng.uniform(-0.03, 0.03)
            rr = 6.85 - layer * 0.12
            c = np.array([np.sin(a) * rr, y, -np.cos(a) * rr])
            R = M.rot((0, 1, 0), -np.degrees(a) + rng.uniform(-4, 4)) @ M.rot((0, 0, 1), rng.uniform(-3, 3))
            parts.append(K.rbox(c, (1.42, 0.46, 0.72), 0.4, 3, M_SAND, (1, 0, 0), rotm=R))
    return K.merge(parts)


def ring():
    y0, y1 = RING_Y
    prof = [(0, y0), (RING_R - 0.15, y0), (RING_R, y0 + 0.15), (RING_R, y1 - 0.25), (RING_R - 0.25, y1), (0, y1)]
    parts = [K.lathe(prof, 64, mat=M_HAZ)]
    parts.append(K.lathe([(0, 0.55), (RING_R - 0.6, 0.55), (RING_R - 0.6, y0 + 0.05), (0, y0 + 0.05)], 32, mat=M_STEEL))
    for i in range(16):
        a = 2 * np.pi * (i + 0.5) / 16
        c = np.array([np.sin(a) * (RING_R - 0.35), y1, -np.cos(a) * (RING_R - 0.35)])
        parts.append(K.lathe([(0, -0.05), (0.2, -0.05), (0.2, 0.08), (0.12, 0.16), (0, 0.18)], 8, c, (0, 1, 0), M_STEEL))
    return K.merge(parts)


def head():
    pts = []
    for y, hw, zf, zb, ch in HULL_SECTIONS:
        pts += octo(y, hw, zf, zb, ch)
    parts = [hull_part(pts, M_OLIVE)]
    # side skirt plates (a second armour layer, slightly proud)
    for s in (-1, 1):
        sp = []
        for y, hw in ((4.5, 5.15), (6.4, 4.8)):
            for z in (-2.8, 3.2):
                sp += [(s * hw, y, z), (s * (hw - 0.35), y, z)]
        parts.append(hull_part(sp, M_OLIVED))
    # ammo box + lid + latch + feed chute into the left cheek
    parts.append(K.rbox(BOX, BOX_H, 0.22, 3, M_OLIVED, (0, 1, 0)))
    parts.append(K.rbox(BOX + np.array([0, BOX_H[1] + 0.12, 0]), BOX_H * [1.08, 0.0, 1.05] + [0, 0.16, 0], 0.1, 2, M_HAZ,
                        (1, 0, 0)))
    parts.append(K.rbox(BOX + np.array([-BOX_H[0] - 0.08, 0.3, 0]), (0.14, 0.35, 0.5), 0.06, 2, M_STEEL, (0, 1, 0)))
    for z in (-1.2, 1.2):                                   # brackets to the hull
        parts.append(K.rbox(BOX + np.array([BOX_H[0] + 0.25, -0.6, z]), (0.45, 0.25, 0.3), 0.08, 2, M_STEEL, (0, 1, 0)))
    chute = np.array([BOX + np.array([0.35, BOX_H[1] + 0.05, -1.2]), BOX + np.array([0.9, BOX_H[1] + 0.55, -2.4]),
                      np.array([-3.1, MP[1] + 0.9, -3.3]), np.array([-2.55, MP[1] + 0.35, -3.6])])
    parts.append(K.sweep(K.catmull(chute, 20), 0.42, seg=8, samples=24, mat=M_STEEL))
    # commander hatch + handle
    parts.append(K.lathe(bev(0.95, -0.05, 0.32, 0.08), 20, HATCH, (0, 1, 0), M_OLIVED))
    parts.append(K.sweep([HATCH + (-0.4, 0.3, 0), HATCH + (-0.3, 0.6, 0), HATCH + (0.3, 0.6, 0), HATCH + (0.4, 0.3, 0)],
                         0.09, seg=6, samples=12, mat=M_STEEL))
    # beacon (the StatusLight ball sits in the cage): base, post, 4 cage bars + cap
    parts.append(K.lathe([(0, -0.05), (0.85, -0.05), (0.85, 0.3), (0.35, 0.45), (0.35, 0.75), (0.8, 0.8), (0.8, 0.95),
                          (0, 0.95)], 16, BEACON, (0, 1, 0), M_STEEL))
    for i in range(4):
        a = np.pi / 4 + i * np.pi / 2
        o = BEACON + np.array([np.cos(a) * 0.7, 0.9, np.sin(a) * 0.7])
        parts.append(K.lathe([(0, 0), (0.08, 0), (0.08, 1.3), (0, 1.3)], 6, o, (0, 1, 0), M_STEEL))
    parts.append(K.lathe([(0, 2.15), (0.85, 2.15), (0.85, 2.3), (0.35, 2.5), (0, 2.5)], 16, BEACON, (0, 1, 0), M_STEEL))
    # radar mast
    parts.append(K.lathe([(0, -0.05), (0.42, -0.05), (0.42, 0.25), (0.18, 0.35), (0.18, 1.5), (0, 1.5)], 12, RADAR,
                         (0, 1, 0), M_STEEL))
    # whip antenna with a base mount and a ball tip
    parts.append(K.rbox(ANT + np.array([0, 0.0, 0]), (0.3, 0.45, 0.3), 0.1, 2, M_STEEL, (0, 1, 0)))
    parts.append(K.lathe([(0, 0.3), (0.14, 0.3), (0.09, 6.2), (0, 6.25)], 8, ANT, (0, 1, 0.08), M_DARK))
    parts.append(M.sphere(ANT + sdf.nrm((0, 1, 0.08)).astype(np.float64) * 6.3, 0.22, 10, 6, mat=M_DARK))
    # tow hooks / lifting eyes on the front corners
    for s in (-1, 1):
        parts.append(K.rbox((2.6 * s, TOP_Y - 0.05, -1.4), (0.25, 0.35, 0.3), 0.1, 2, M_STEEL, (0, 1, 0)))
    return K.merge(parts)


def radar():
    o = RADAR_TOP
    ax = sdf.nrm((0, 0.45, -1)).astype(np.float64)
    prof = [(0, 0.0), (0.5, 0.06), (1.0, 0.22), (1.45, 0.45), (1.5, 0.56), (1.38, 0.5), (0.95, 0.32), (0.45, 0.16), (0, 0.1)]
    parts = [K.lathe(prof, 24, o + ax * -0.25, ax, M_OLIVED),
             K.lathe([(0, 0), (0.08, 0), (0.08, 0.9), (0, 0.9)], 6, o, ax, M_STEEL),
             M.sphere(o + ax * 0.95, 0.2, 8, 6, mat=M_HAZ),
             K.rbox(o + np.array([0, -0.1, 0.25]), (0.3, 0.3, 0.35), 0.1, 2, M_STEEL, (0, 1, 0))]
    return K.merge(parts)


def mount():
    parts = [K.lathe([(0, -MANT_W), (MANT_R - 0.25, -MANT_W), (MANT_R, -MANT_W + 0.25), (MANT_R, MANT_W - 0.25),
                      (MANT_R - 0.25, MANT_W), (0, MANT_W)], 32, MP, (1, 0, 0), M_GUN)]
    # gun shield collar on the front of the mantlet
    parts.append(K.lathe(bev(1.75, 0.0, 0.75, 0.15), 24, MP + np.array([0, 0, -1.55]), (0, 0, -1), M_GUN))
    # trunnion caps
    for s in (-1, 1):
        parts.append(K.lathe(bev(0.85, 0.0, 0.3, 0.08), 16, MP + np.array([MANT_W * s, 0, 0]), (s, 0, 0), M_STEEL))
    # sight box with a hood; the SightLens disc is a code part on its front
    parts.append(K.rbox(SIGHT, (0.5, 0.45, 0.85), 0.14, 3, M_OLIVED, (0, 0, 1)))
    parts.append(K.rbox(SIGHT + np.array([0, 0.43, -0.55]), (0.55, 0.08, 0.45), 0.05, 2, M_STEEL, (0, 0, 1)))
    parts.append(K.rbox(SIGHT + np.array([0, -0.6, 0.3]), (0.22, 0.3, 0.22), 0.06, 2, M_STEEL, (0, 1, 0)))
    return K.merge(parts)


def barrel():
    o = np.array([0.0, MP[1], 0.0])
    ax = (0, 0, -1)
    b0, b1 = BAR_H
    prof = [(0, b0), (1.6, b0), (1.68, b0 + 0.1), (1.68, 8.6), (1.38, 9.1), (1.25, 9.3), (1.25, 10.3), (1.55, 10.7),
            (1.6, 11.2), (1.6, 12.0), (1.55, 12.4), (1.25, 12.8), (1.25, BRAKE[0]), (0, BRAKE[0])]
    parts = [K.lathe(prof, 32, o, ax, M_BARREL)]
    parts.append(K.lathe(bev(1.45, 13.4, 13.9, 0.08)[1:-1] + [(1.2, 13.9), (1.2, 13.4)], 32, o, ax, M_STEEL))  # clamp
    bc = o + np.array([0, 0, -(BRAKE[0] + BRAKE[1]) / 2])
    parts.append(K.rbox(bc, (1.8, 1.48, (BRAKE[1] - BRAKE[0]) / 2), 0.32, 4, M_BRAKE, (0, 0, 1)))
    # muzzle ring (LaserRed paint) + the loaded paint shell
    parts.append(K.lathe([(1.05, BRAKE[1] - 0.05), (1.35, BRAKE[1] - 0.05), (1.4, BRAKE[1] + 0.25), (1.3, BRAKE[1] + 0.35),
                          (1.08, BRAKE[1] + 0.35), (1.05, BRAKE[1] + 0.1)], 32, o, ax, M_BRAKE))
    parts.append(M.sphere(o + np.array([0, 0, -BALL_H]), BALL_R, 18, 12, mat=M_SHELL))
    return K.merge(parts)


# ---------------- paint ----------------
def occ_sdf(p):
    d = sdf.cyl(p, (0, 0, 0), (0, 0.55, 0), DECK_R)
    d = np.minimum(d, sdf.cyl(p, (0, 0.5, 0), (0, 2.35, 0), 7.5) + np.maximum(6.1 - sdf.L(p[:, [0, 2]]), 0))
    d = np.minimum(d, sdf.cyl(p, (0, RING_Y[0], 0), (0, RING_Y[1], 0), RING_R))
    d = np.minimum(d, sdf.rbox(p, (0, 6.1, 0.0), (4.4, 3.1, 4.3), 0.9))
    d = np.minimum(d, sdf.rbox(p, BOX, BOX_H, 0.2))
    d = np.minimum(d, sdf.cyl(p, (-MANT_W, MP[1], MP[2]), (MANT_W, MP[1], MP[2]), MANT_R))
    d = np.minimum(d, sdf.cyl(p, (0, MP[1], -BAR_H[0]), (0, MP[1], -BAR_H[1]), 1.5))
    return d


def ao(p, n):
    base = occ_sdf(p.astype(np.float32))
    acc = np.zeros(len(p))
    for i, dd in enumerate((0.25, 0.6, 1.2)):
        v = occ_sdf((p + n * dd).astype(np.float32)) - base
        acc += np.clip((dd - v) / dd, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.5, 0, 1)


CAMO_DARK = rgb(62, 78, 44)
SKIN = None   # the active SKINS entry (--skin)

# shop skins (cosmetics.md "Turret skins"): armour base, trim, camo blotches (None = flat), extra pattern
SKINS = {
    "DesertCamo": dict(base=rgb(226, 204, 150), trim=rgb(66, 80, 40), dark=rgb(150, 110, 70), light=rgb(196, 160, 110)),
    "JungleCamo": dict(base=rgb(52, 104, 56), trim=rgb(30, 62, 36), dark=rgb(30, 62, 36), light=rgb(96, 140, 60), stripes=rgb(34, 36, 44)),
    "ToySoldier": dict(base=rgb(84, 172, 70), trim=rgb(64, 140, 54), dark=None, light=None, seam=rgb(236, 230, 200)),
    "RoboSentry": dict(base=rgb(236, 240, 246), trim=rgb(190, 198, 212), dark=None, light=None, stripes=rgb(120, 255, 170)),
    "DiscoDome": dict(base=rgb(220, 222, 236), trim=rgb(168, 174, 200), dark=None, light=None, disco=True),
    "GoldSentry": dict(base=rgb(255, 198, 40), trim=rgb(180, 130, 30), dark=None, light=None),
    "ChromeSentry": dict(base=rgb(214, 222, 232), trim=rgb(70, 80, 96), dark=None, light=None),
}


def camo(p, base_col):
    """Big crisp 3-tone toy camo (olive / dark olive / khaki); skins: their own blotches, flat or patterned."""
    c = np.tile(base_col, (len(p), 1))
    if SKIN is not None and SKIN["dark"] is None:
        q = p.astype(np.float64)
        if SKIN.get("disco"):
            cell = np.floor(q / 0.5).astype(np.int64)
            chk = (cell.sum(1) % 2) == 0
            c[~chk] = SKIN["trim"]
            h = (cell[:, 0] * 73856093 ^ cell[:, 1] * 19349663 ^ cell[:, 2] * 83492791) % 7
            for i, pc in enumerate((rgb(255, 140, 200), rgb(140, 220, 255), rgb(190, 150, 255))):
                c[h == i] = pc
        if SKIN.get("stripes") is not None:
            c[np.abs(q[:, 1] - 7.0) < 0.22] = SKIN["stripes"]
            c[np.abs(q[:, 1] - 3.9) < 0.15] = SKIN["stripes"]
        if SKIN.get("seam") is not None:
            c[np.abs(q[:, 0]) < 0.06] = SKIN["seam"]
        return c
    a = sdf.fbm(p.astype(np.float32), 2.6, 2, 21)
    b = sdf.fbm(p.astype(np.float32), 2.2, 2, 37)
    c[a > 0.08] = CAMO_DARK
    c[(b > 0.14) & (a <= 0.08)] = CAMO3
    if SKIN is not None and SKIN.get("stripes") is not None:
        st = (np.abs(((p[:, 0] + p[:, 2] * 0.6 + p[:, 1] * 0.3) / 2.2) % 1 - 0.5) < 0.05)
        c[st] = SKIN["stripes"]
    return c


def rivet_rows(p, n, col, rows, axis_coord, pitch=0.75, rad=0.12):
    """rows: list of (coord-fn value, target) lines; a rivet = bright dot with a dark lower lip."""
    for val, target in rows:
        along = axis_coord
        d = np.hypot(val - target, (((along / pitch) % 1) - 0.5) * pitch)
        dot = d < rad
        lip = (d < rad + 0.06) & ~dot
        col[lip] = col[lip] * 0.55
        col[dot] = col[dot] * 1.35 + 0.05
    return col


def paint(p, n, mat):
    p = p.astype(np.float64)
    N = len(p)
    occ = ao(p, n)
    col = np.zeros((N, 3))
    tab = {M_OLIVE: OLIVE, M_OLIVED: OLIVED, M_STEEL: STEEL, M_DARK: COAL, M_SAND: SAND, M_HAZ: GOLD,
           M_SHELL: SHELL, M_BARREL: OLIVE, M_BRAKE: GUN, M_DECK: STEEL, M_GUN: GUN}
    for k, c in tab.items():
        col[mat == k] = c
    # hull: camo, panel lines, rivets, white stars (both sides + a big one on the roof for the air view)
    h = mat == M_OLIVE
    if h.any():
        q, nn = p[h], n[h]
        c = camo(q, OLIVE)
        side = np.abs(nn[:, 0]) > 0.6
        top = nn[:, 1] > 0.8
        seam = (side & (np.abs(((q[:, 2] + 0.3) / 2.6 % 1) - 0.5) > 0.47)) | \
               (top & (np.abs(((q[:, 2] - 0.2) / 1.9 % 1) - 0.5) > 0.465)) | (np.abs(q[:, 1] - BELT_Y) < 0.05)
        c[seam] = OLIVED * 0.55
        c[side] = rivet_rows(q[side], nn[side], c[side], [(q[side, 1], BELT_Y + 0.35), (q[side, 1], 8.05)], q[side, 2])
        st = side & star_mask(-np.sign(q[:, 0]) * (q[:, 2] - 1.1), q[:, 1] - 6.9, 1.2)
        stt = top & star_mask(q[:, 0] - STAR_TOP[0], -(q[:, 2] - STAR_TOP[2]), 1.5)
        ring_t = top & (np.abs(np.hypot(q[:, 0] - STAR_TOP[0], q[:, 2] - STAR_TOP[2]) - 1.8) < 0.13)
        c[st | stt | ring_t] = WHITE
        # front glacis: hazard chevron band across the lower front edge
        front = nn[:, 2] < -0.6
        hz = front & (q[:, 1] < 4.75) & (q[:, 1] > 3.7)
        stripe = ((q[:, 0] + q[:, 1]) / 0.8 % 1) < 0.5
        c[hz & stripe] = GOLD
        c[hz & ~stripe] = COAL * 1.2
        col[h] = c
    # dark olive pieces (skirts, box, hatch, dish): light camo-free with a top highlight + box stencil
    od = mat == M_OLIVED
    if od.any():
        q = p[od]
        c = col[od] * (1 + 0.15 * np.clip(n[od, 1], 0, 1))[:, None]
        boxside = (np.abs(q[:, 0] - (BOX[0] - BOX_H[0])) < 0.05) & (np.abs(q[:, 1] - BOX[1]) < BOX_H[1])
        band = boxside & (np.abs(q[:, 1] - (BOX[1] - 0.55)) < 0.16)
        c[band] = GOLD
        sb = boxside & (np.hypot(q[:, 2] - BOX[2], q[:, 1] - (BOX[1] + 0.35)) < 0.42)
        c[sb] = SHELL                                       # a paint-shell stencil dot on the ammo box
        col[od] = c
    # hazard: yellow / black diagonal stripes (ring skirt, box lid, radar tip)
    hz = mat == M_HAZ
    if hz.any():
        q = p[hz]
        a = np.arctan2(q[:, 0], -q[:, 2]) * RING_R
        u = np.where(np.hypot(q[:, 0], q[:, 2]) > RING_R - 0.7, a + q[:, 1], q[:, 0] + q[:, 2] + q[:, 1])
        c = np.where(((u / 0.9) % 1 < 0.5)[:, None], GOLD, COAL * 1.15)
        topf = (n[hz, 1] > 0.7) & (np.hypot(q[:, 0], q[:, 2]) < RING_R - 0.4)
        c[topf] = STEEL * 1.1
        col[hz] = c
    # deck: steel with a hazard ring band between the turntable and the sandbags + plate seams
    dk = mat == M_DECK
    if dk.any():
        q = p[dk]
        r = np.hypot(q[:, 0], q[:, 2])
        c = col[dk].copy()
        band = (r > 5.9) & (r < 6.5) & (n[dk, 1] > 0.7)
        stripe = ((np.arctan2(q[:, 0], -q[:, 2]) * 6.2 + r) / 0.9 % 1) < 0.5
        c[band & stripe] = GOLD
        c[band & ~stripe] = COAL * 1.2
        seam = (n[dk, 1] > 0.7) & (r < 5.9) & ((np.abs(q[:, 0]) < 0.05) | (np.abs(q[:, 2]) < 0.05))
        c[seam] = STEEL * 0.6
        col[dk] = c
    # sandbags: canvas with a tie seam, lighter tops
    sd = mat == M_SAND
    if sd.any():
        q = p[sd]
        t = sdf.fbm(q.astype(np.float32), 0.5, 2, 5) * 0.08
        c = SAND * (0.9 + 0.12 * np.clip(n[sd, 1], 0, 1) + t)[:, None]
        col[sd] = c
    # barrel: olive with a steel breech band and a worn top highlight
    br = mat == M_BARREL
    if br.any():
        hh = -p[br, 2]
        c = col[br] * (1 + 0.1 * np.clip(n[br, 1], 0, 1))[:, None]
        c[(hh > 10.65) & (hh < 12.45)] = OLIVED                  # fume extractor
        c[hh < 5.0] = STEEL
        col[br] = c
    # muzzle brake: gun steel, dark vents on the sides, LaserRed muzzle ring
    bk = mat == M_BRAKE
    if bk.any():
        q = p[bk]
        hh = -q[:, 2]
        c = col[bk].copy()
        sidev = np.abs(n[bk, 0]) > 0.7
        for vc in (15.05, 15.65, 16.25):
            c[sidev & (np.abs(hh - vc) < 0.18) & (np.abs(q[:, 1] - MP[1]) < 0.85)] = COAL * 0.6
        rr = np.hypot(q[:, 0], q[:, 1] - MP[1])
        c[(hh > BRAKE[1] - 0.1) & (rr < 1.45) & (rr > 0.9)] = RED
        c[(hh > BRAKE[1] - 0.2) & (rr <= 1.06) & (n[bk, 2] > -0.3)] = COAL * 0.5
        front = (n[bk, 2] < -0.8) & (hh > BRAKE[1] - 0.1) & (rr >= 1.45)
        c[front] = GUN * 0.8
        col[bk] = c
    gn = mat == M_GUN
    if gn.any():
        col[gn] = col[gn] * (1 + 0.12 * np.clip(n[gn, 1], 0, 1))[:, None]
    sb = mat == M_SHELL
    if sb.any():
        t = np.clip(-n[sb, 1] * 0.6 + 0.12 * sdf.fbm(p[sb].astype(np.float32), 0.3, 2, 2), 0, 1)
        col[sb] = SHELL * (1 - 0.35 * t)[:, None]
        hl = n[sb] @ sdf.nrm((-0.4, 0.7, -0.6)).astype(np.float64) > 0.88
        col[sb][hl] = 1.0
        tmp = col[sb]
        tmp[hl] = rgb(255, 236, 200)
        col[sb] = tmp
    keep = mat == M_SHELL
    lit = 0.92 + 0.08 * np.clip(n[:, 1], -1, 1)
    shaded = col * (0.55 + 0.45 * occ)[:, None] * lit[:, None]
    out = np.where(keep[:, None], col, shaded)
    return np.clip(out, 0, 1), np.ones(N)


NODES = {"Base": (base, 1024), "Ring": (ring, 512), "Head": (head, 1024), "Radar": (radar, 256),
         "Mount": (mount, 512), "Barrel": (barrel, 512)}
ORDER = list(NODES)

JOINTS = {
    "Base": ("Root", None, "static, anchored on the tower platform (origin = platform top centre)"),
    "Ring": ("Base", [0.0, RING_Y[0], 0.0], "yaw about +Y (the whole turret turns)"),
    "Head": ("Ring", [0.0, RING_Y[1], 0.0], "weld to Ring (or a second yaw for skins that want it)"),
    "Radar": ("Head", RADAR_TOP.round(3).tolist(), "spin about +Y, 90 deg/s idle"),
    "Mount": ("Head", MP.round(3).tolist(), "pitch about +X, -10..+70 deg (+ = up)"),
    "Barrel": ("Mount", MP.round(3).tolist(), "weld to Mount; recoil: slide 1.0 stud along local +Z, spring back 0.3 s"),
}


def build(name):
    t0 = time.time()
    fn, res = NODES[name]
    nd = M.build_node(name, fn(), res, paint)
    print(f"  {name}: {len(nd['f'])} tris, {res}px, {time.time() - t0:.1f}s", flush=True)
    return nd


LENS = SIGHT + np.array([0, 0.0, -0.9])


def pivots(nodes):
    out = {"frame": "Roblox studs, model space: +Y up, facing -Z, origin = deck base centre (tower platform top), y 0",
           "nodes": {}, "joints": {}, "codeParts": {}}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        out["nodes"][nd["name"]] = {"centre": ((lo + hi) / 2).round(3).tolist(), "size": (hi - lo).round(3).tolist(),
                                    "tris": int(len(nd["f"]))}
    for c, (par, piv, kind) in JOINTS.items():
        out["joints"][c] = {"part0": par, "pivot": piv, "kind": kind}
    ready = "dim Coal 34,36,44 while reloading; LaserRed 255,44,56 Neon (+ PointLight) when the shot is ready"
    out["codeParts"]["StatusLight"] = {"parent": "Head", "shape": "Ball", "diameter": 1.2,
                                       "pos": (BEACON + np.array([0, 1.5, 0])).round(3).tolist(), "material": "Neon",
                                       "color": ready}
    out["codeParts"]["SightLens"] = {"parent": "Mount", "shape": "Cylinder (axis Z)", "size": [0.7, 0.7, 0.08],
                                     "pos": LENS.round(3).tolist(), "material": "Neon", "color": ready}
    out["codeParts"]["Muzzle"] = {"parent": "Barrel", "pos": [0.0, float(MP[1]), -BRAKE[1] - 0.5],
                                  "note": "paint-shell spawn at Mount pitch 0, rest recoil; fire along Barrel -Z"}
    out["skins"] = "default = Olive Drab camo (this texture). M2 turret skins = new textures on the same nodes"
    return out


def pose(yaw=0.0, pitch=0.0, recoil=0.0, radar=0.0):
    Ry = M.rot((0, 1, 0), yaw)
    P = {"Base": (np.eye(3), np.zeros(3)), "Ring": (Ry, np.zeros(3)), "Head": (Ry, np.zeros(3))}
    Rr, tr = M.about(M.rot((0, 1, 0), radar), RADAR_TOP)
    P["Radar"] = (Ry @ Rr, Ry @ tr)
    Rp, tp = M.about(M.rot((1, 0, 0), pitch), MP)
    P["Mount"] = (Ry @ Rp, Ry @ tp)
    P["Barrel"] = (Ry @ Rp, Ry @ (Rp @ np.array([0, 0, recoil]) + tp))
    P["StatusLight"] = P["Head"]
    P["SightLens"] = P["Mount"]
    return P


def light_nodes(ready):
    col, em = (RED, 1.5) if ready else (COAL * 1.6, 0.0)
    return [M.ball_node("StatusLight", BEACON + np.array([0, 1.5, 0]), 0.6, col, em),
            M.ball_node("SightLens", LENS, 0.34, col, em)]


# ---------------- preview-only tower (the world-builder part-builds the real one: Models.Tower) ----------------
TOWER_H = 48.0
BULBS = [rgb(255, 170, 30)]     # amber warning lights


def flat_node(name, part, color, emissive=0.0):
    part = K.weld_split(part, 35)
    n = part.n if part.n is not None else K.vertex_normals(part.v, part.f)
    return dict(name=name, v=part.v, f=part.f, n=n, tan=np.tile([1.0, 0, 0, 1], (len(part.v), 1)),
                uv=np.zeros((len(part.v), 2)) + 0.5, col=np.tile(np.asarray(color, np.float32), (4, 4, 1)),
                nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                mr=np.tile([1.0, 0.6, 0.0], (4, 4, 1)).astype(np.float32), emissive=emissive)


def tower_nodes(ground=True):
    """SteelSlate octagon shaft, ArmyOlive splayed foot, OliveDark platform with a concrete lip, ladder, amber warning lights."""
    T = -TOWER_H
    out = [flat_node("T_shaft", K.lathe([(0, T), (5.0, T), (5.0, -2.2), (0, -2.2)], 8, phase=np.pi / 8), STEEL),
           flat_node("T_foot", K.lathe([(0, T), (9.0, T), (8.6, T + 1.0), (5.2, T + 9.0), (0, T + 9.0)], 4, phase=np.pi / 4), OLIVE),
           flat_node("T_collar", K.lathe([(0, -9.0), (5.6, -9.0), (5.6, -7.6), (0, -7.6)], 8, phase=np.pi / 8), OLIVED),
           flat_node("T_band", K.lathe([(0, -27.0), (5.5, -27.0), (5.5, -25.8), (0, -25.8)], 8, phase=np.pi / 8), OLIVED),
           flat_node("T_plat", K.lathe([(0, -2.6), (6.0, -2.6), (8.0, -1.4), (8.0, 0.0), (0, 0.0)], 32), OLIVED),
           flat_node("T_lip", K.lathe([(7.75, 0.0), (8.15, 0.0), (8.3, 0.25), (8.05, 0.45), (7.75, 0.4)], 32), rgb(178, 172, 158))]
    rails = [K.rbox((x, T / 2 - 1, -5.25), (0.22, -T / 2 - 1.5, 0.22), 0.08, 2, 0) for x in (-1.3, 1.3)]
    rungs = [K.rbox((0, y, -5.25), (1.3, 0.12, 0.14), 0.05, 2, 0) for y in np.arange(T + 2, -3, 2.2)]
    out.append(flat_node("T_ladder", K.merge(rails + rungs), OLIVED * 0.8))
    for i in range(4):
        a = 2 * np.pi * (i + 0.5) / 4
        out.append(flat_node(f"T_bulb{i}", M.sphere((np.sin(a) * 8.05, -0.9, -np.cos(a) * 8.05), 0.5, 10, 6),
                             BULBS[0], 1.2))
    if ground:
        radii = np.concatenate([np.geomspace(700, 9, 40), [0.0]])          # small tris: near-clip safe
        out.append(flat_node("T_ground", K.lathe([(r, T - 0.02) for r in radii], 72), rgb(118, 178, 84)))   # grass
        out.append(flat_node("T_pad", K.lathe([(0, T), (16, T), (16.4, T + 0.3), (0, T + 0.3)], 8, phase=np.pi / 8),
                             rgb(206, 196, 170)))                                                       # concrete pad
    return out


def previews(nodes):
    def scene(P, ready, tower=True, ground=False):
        ns = [M.as_render(nd) for nd in nodes] + light_nodes(ready)
        if tower:
            for t in tower_nodes(ground):
                ns.append(t)
                P[t["name"]] = (np.eye(3), np.zeros(3))
        return ns, P
    shots = [("iso", scene(pose(28, 8, radar=30), False), (-32, 14, -38), (0, 4.5, -3), 40,
              "Turret, iso hero (reloading: lights dim)", 1.0),
             ("front", scene(pose(-18, 4, radar=60), True), (9, 12, -36), (0, 5.5, -3), 38,
              "Front 3/4: shot READY (red status light + sight lens)", 1.0),
             ("side", scene(pose(0, 20, radar=0), False, True, True), (-100, -10, -30), (0, -17, -4), 44,
              "Side: the field-centre tower (48 studs)", 0.42)]
    for key, (ns, P), eye, tgt, fov, lab, k in shots:
        t0 = time.time()
        im = M.shot(ns, P, eye, tgt, 900, 700, fov, lab, scale=k)
        M.with_inset(im, 64, 3).save(os.path.join(HERE, f"preview_{key}.png"))
        print(f"  preview_{key}: {time.time() - t0:.1f}s", flush=True)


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


def build_skin(key):
    global OUT, SKIN, OLIVE, OLIVED, CAMO3, CAMO_DARK
    sk = SKINS[key]
    SKIN = sk
    OLIVE, OLIVED = sk["base"], sk["trim"]
    if sk["dark"] is not None:
        CAMO_DARK, CAMO3 = sk["dark"], sk["light"]
    OUT = os.path.join(HERE, "out", "skins", key)
    os.makedirs(OUT, exist_ok=True)
    t0 = time.time()
    nodes = [build(n) for n in ORDER]
    path = os.path.join(OUT, f"turret_{key}.glb")
    tris = M.export(nodes, path)
    print(f"skin {key}: {tris} tris, {os.path.getsize(path) / 1e3:.0f} kB, {time.time() - t0:.0f}s", flush=True)
    for nd in nodes:
        save(nd)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--nodes", default="")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--skin", default="", help="a SKINS key (or 'all'): writes out/skins/<Key>/turret_<Key>.glb")
    a = ap.parse_args()
    if a.skin:
        keys = list(SKINS) if a.skin == "all" else [a.skin]
        for k in keys:
            build_skin(k)
        return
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
    tris = M.export(nodes, os.path.join(OUT, "turret.glb"))
    assert tris <= 20000, tris
    with open(os.path.join(OUT, "pivots.json"), "w") as fh:
        json.dump(pivots(nodes), fh, indent=1)
    print(f"turret.glb: {tris} tris {({nd['name']: len(nd['f']) for nd in nodes})}, "
          f"{os.path.getsize(os.path.join(OUT, 'turret.glb')) / 1e3:.0f} kB")
    if not a.no_render:
        previews(nodes)


if __name__ == "__main__":
    main()
