#!/usr/bin/env python3
"""SGT. SNOWCONE, the snowman turret (game 004 hero mesh). One GLB, 6 nodes: Ring (static collar), Dome (yaw: army
helmet over a lumpy snowman face, SteelSlate visor band, coal grin, chin strap, chin brackets), Nose (carrot),
Beret (maroon, tilted, gold star badge), Mount (pitch: gun drum + trunnions under the chin), Barrels (spin: 4-barrel
pellet minigun, muzzle plate, LaserRed muzzle ring).

    python3 games/004-bird-brain-heist/assets/snowcone/build.py [--nodes Dome,Beret] [--render-only]

Roblox frame (+Y up, facing -Z, studs); origin = centre of the collar's base (the tower platform top), y = 0.
Export negates Z (Roblox mirrors Z on glTF import). Pivots and the 2 code-made Neon eye Balls: out/pivots.json.
Opaque colour textures only (not recolourable).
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

OLIVE, OLIVED, STEEL = rgb(104, 124, 72), rgb(74, 90, 52), rgb(62, 74, 96)
SNOW, SNOWSH, COAL = rgb(242, 246, 252), rgb(196, 212, 236), rgb(34, 36, 44)
CARROT, MAROON, GOLD, RED = rgb(255, 132, 36), rgb(120, 40, 64), rgb(255, 198, 40), rgb(255, 44, 56)
CREAM = rgb(236, 222, 196)

(M_OLIVE, M_OLIVED, M_SNOW, M_VISOR, M_COAL, M_CARROT, M_BERET, M_GOLD, M_STEEL, M_STRAP, M_RING, M_BARREL) = range(12)

C = np.array([0.0, 7.0, 0.0])        # dome (head) centre; Dome yaw axis = world Y through x = z = 0
R = 5.8                              # snow head radius
HR = 6.12                            # helmet radius
TILT = 12.0
HAX = np.array([0, np.cos(np.radians(TILT)), np.sin(np.radians(TILT))])   # helmet axis tipped back
HB = 1.0                             # brim plane height along HAX
VIS = (0.55, 1.9)                    # visor band, height above C
EYE_Y = C[1] + 1.22
EYES = {s: None for s in (-1, 1)}
for s in (-1, 1):
    x = 1.95 * s
    z = -np.sqrt((R + 0.32) ** 2 - x * x - (EYE_Y - C[1]) ** 2)
    EYES[s] = np.array([x, EYE_Y, z + 0.18])
NOSE0 = np.array([0, C[1] - 0.35, -np.sqrt(R * R - 0.35 ** 2) + 0.25])
NOSE_LEN = 3.0
NOSE_AX = sdf.nrm((0, -0.06, -1)).astype(np.float64)
MP = np.array([0.0, 2.8, -4.3])      # Mount pitch pivot (axis X)
BAR_Z = (-5.5, -12.4)                # barrels span (spin axis Z through MP.y)
BERET_TILT = 15.0
BDIR = (M.rot((0, 0, 1), -BERET_TILT) @ np.array([0, 1.0, 0.12]))
BDIR /= np.linalg.norm(BDIR)
BERET_BASE = C + BDIR * (HR - 0.35)


def grin_pts():
    out = []
    for x in (-2.1, -1.05, 0.0, 1.05, 2.1):
        y = C[1] - 2.35 + 0.16 * x * x
        z = -np.sqrt(R * R - x * x - (y - C[1]) ** 2)
        out.append(np.array([x, y, z]))
    return out


GRIN = grin_pts()


# ---------------- SDFs ----------------
def head_sdf(p):
    d = sdf.sph(p, C, R) + sdf.fbm(p, 2.2, 3, 5) * 0.16
    q = p - C
    r = sdf.L(q)
    band = np.maximum(np.abs(r - (R + 0.12)) - 0.3, np.abs(q[:, 1] - (VIS[0] + VIS[1]) / 2) - (VIS[1] - VIS[0]) / 2)
    front = (-q[:, 2] / np.maximum(r, 1e-6)) - np.cos(np.radians(64))       # > 0 inside the front cone
    band = np.maximum(band, -front * 3.0)
    d = sdf.smin(d, band, 0.12)
    for g in GRIN:
        d = sdf.smin(d, sdf.ell(p, g, (0.42, 0.36, 0.34)), 0.12)
    return d


def beret_sdf(p):
    q = ((p - BERET_BASE) @ beret_frame()).astype(np.float32)   # beret-local: y along BDIR
    droop = 0.1 * np.clip(-q[:, 0] - 0.5, 0, None) ** 2          # floppy overhang to the wearer's right (+X)
    qq = q.copy()
    qq[:, 1] = q[:, 1] + droop
    d = sdf.ell(qq, (-0.9, 0.95, -0.1), (3.75, 0.72, 3.55))
    band = sdf.L(np.stack([np.hypot(q[:, 0], q[:, 2]) - 2.85, q[:, 1] - 0.25], 1)) - 0.36
    d = sdf.smin(d, band, 0.35)
    d = sdf.smin(d, sdf.sph(q, (-0.8, 1.72, -0.1), 0.34), 0.18)
    return np.maximum(d, -(q[:, 1] + 0.15))


def beret_frame():
    y = BDIR
    x = np.cross(y, [0, 0, -1.0])
    x /= np.linalg.norm(x)
    z = np.cross(x, y)
    return np.stack([x, y, z], 1).astype(np.float32)        # columns: local axes in world


def occ_sdf(p):
    d = sdf.sph(p, C, HR + 0.1)
    d = np.minimum(d, sdf.cyl(p, (0, 0, 0), (0, 1.6, 0), 6.5))
    d = np.minimum(d, sdf.cyl(p, (0, MP[1], -3.0), (0, MP[1], BAR_Z[1]), 1.3))
    d = np.minimum(d, sdf.ell(p, BERET_BASE + BDIR * 0.75, (3.4, 1.0, 3.4)))
    d = np.minimum(d, sdf.cap(p, NOSE0, NOSE0 + NOSE_AX * NOSE_LEN, 0.65, 0.12))
    return d


# ---------------- geometry ----------------
def bev(r, h0, h1, b=0.08):
    return [(0, h0), (r - b, h0), (r, h0 + b), (r, h1 - b), (r - b, h1), (0, h1)]


def ring():
    prof = [(3.0, 0.0), (6.55, 0.0), (6.6, 0.12), (6.6, 0.42), (6.45, 0.55), (6.2, 1.25), (5.95, 1.45), (5.3, 1.6),
            (3.0, 1.6), (3.0, 0.0)]
    parts = [K.lathe(prof, 64, (0, 0, 0), (0, 1, 0), M_RING)]
    for i in range(16):
        a = 2 * np.pi * (i + 0.5) / 16
        d = np.array([np.sin(a), 0, -np.cos(a)])
        c = d * 6.42 + np.array([0, 0.82, 0])
        nrm_ = sdf.nrm(d + np.array([0, 0.55, 0])).astype(np.float64)
        parts.append(K.lathe([(0, -0.2), (0.24, -0.2), (0.24, 0.0), (0.2, 0.1), (0.1, 0.16), (0, 0.18)], 10, c, nrm_, M_STEEL))
    return K.merge(parts)


def helmet():
    a0 = np.degrees(np.arcsin(HB / HR))
    prof = [(0.0, HB - 0.3), (HR - 0.2, HB - 0.3), (HR + 0.42, HB - 0.2), (HR + 0.5, HB - 0.05), (HR + 0.45, HB + 0.12),
            (HR * np.cos(np.radians(a0 + 2.5)), HR * np.sin(np.radians(a0 + 2.5)))]
    prof += [(HR * np.cos(t), HR * np.sin(t)) for t in np.radians(np.linspace(a0 + 6, 90, 16))]
    prof[-1] = (0.0, HR)
    return K.lathe(prof, 64, C, HAX, M_OLIVE)


def strap():
    pts = []
    for t in np.linspace(-1, 1, 13):
        a = t * np.radians(95)
        # a U under the chin: from one helmet side, down past the jaw, under the grin
        x = np.sin(a) * 5.0
        y = C[1] + 0.6 - (1 - abs(t) ** 1.6) * 4.6 - 0.3
        z = -np.cos(a) * 3.1 - 0.3
        v = np.array([x, y, z]) - C
        v = v / np.linalg.norm(v) * (R + 0.08)
        pts.append(C + v)
    return K.sweep(np.array(pts), 0.2, seg=8, samples=60, mat=M_STRAP)


def brackets():
    out = []
    for s in (-1, 1):
        out.append(K.rbox((1.75 * s, MP[1] + 1.05, MP[2] + 0.25), (0.22, 1.35, 0.75), 0.12, 3, M_OLIVED, (0, 1, 0)))
    return K.merge(out)


def dome():
    head = M.organic(head_sdf, (-6.4, 0.6, -6.8), (6.4, 13.4, 6.4), 0.075, 4600, M_SNOW, smooth=5)
    # material split on the organic head: visor band, coal grin, snow
    c = head.v[head.f].mean(1)
    q = c - C
    r = np.linalg.norm(q, axis=1)
    mat = np.full(len(head.f), M_SNOW, np.int32)
    vis = (r > R + 0.02) & (q[:, 1] > VIS[0] - 0.12) & (q[:, 1] < VIS[1] + 0.12) & (-q[:, 2] / r > np.cos(np.radians(68)))
    mat[vis] = M_VISOR
    for g in GRIN:
        mat[np.linalg.norm((c - g) / [0.46, 0.4, 0.4], axis=1) < 1.0] = M_COAL
    head.mat = mat
    return K.merge([head, helmet(), strap(), brackets()])


def nose():
    prof = [(0.0, -0.3), (0.68, -0.3), (0.7, 0.0)]
    for i, h in enumerate(np.linspace(0.2, NOSE_LEN - 0.25, 7)):
        r = 0.68 * (1 - h / NOSE_LEN) + 0.08
        prof.append((r - (0.04 if i % 2 else 0), h))
    prof += [(0.1, NOSE_LEN - 0.05), (0.0, NOSE_LEN)]
    return K.lathe(prof, 20, NOSE0, NOSE_AX, M_CARROT)


def star_prism(c, nrm_, up, r_out, r_in, depth, mat):
    nrm_ = np.asarray(nrm_, float) / np.linalg.norm(nrm_)
    up = np.asarray(up, float) - nrm_ * (np.dot(up, nrm_))
    up /= np.linalg.norm(up)
    rt = np.cross(up, nrm_)
    pts2 = []
    for i in range(10):
        a = np.pi / 2 + i * np.pi / 5
        rr = r_out if i % 2 == 0 else r_in
        pts2.append((np.cos(a) * rr, np.sin(a) * rr))
    pts2 = np.array(pts2)
    front = c + nrm_ * depth
    back = c - nrm_ * 0.05
    v = [front, back]
    for x, y in pts2:
        v.append(front + rt * x + up * y)
    for x, y in pts2:
        v.append(back + rt * x + up * y)
    v = np.array(v)
    f = []
    for i in range(10):
        a, b = 2 + i, 2 + (i + 1) % 10
        f.append((0, a, b))
        f.append((1, 12 + (i + 1) % 10, 12 + i))
        f.append((a, 12 + i, b))
        f.append((b, 12 + i, 12 + (i + 1) % 10))
    p = K.Part(v, np.array(f), mat)
    p = K.weld_split(p, 30)
    fn = np.cross(p.v[p.f[:, 1]] - p.v[p.f[:, 0]], p.v[p.f[:, 2]] - p.v[p.f[:, 0]])
    if (np.einsum("ij,ij->i", fn, p.v[p.f].mean(1) - c) < 0).mean() > 0.5:
        p.f = p.f[:, ::-1]
        p = K.weld_split(K.Part(p.v, p.f, p.mat), 30)
    return p


def beret():
    b = M.organic(beret_sdf, (-6, 9.5, -5), (7, 15.5, 5), 0.06, 1750, M_BERET, smooth=5)
    Fm = beret_frame().astype(np.float64)
    # badge on the front of the crown (wearer's left = camera right), sat on the surface, facing out
    o = BERET_BASE + Fm @ np.array([0.9, 0.95, 0.0])
    dr = Fm @ sdf.nrm((0.3, -0.05, 1)).astype(np.float64)   # local +z = world front (-Z)
    ts = np.linspace(0, 6, 600)
    vals = beret_sdf((o + ts[:, None] * dr).astype(np.float32))
    c = o + dr * ts[np.argmax(vals > 0)]
    g = sdf.grad(beret_sdf, c[None].astype(np.float32))[0].astype(np.float64)
    ln_w = g / np.linalg.norm(g)
    c = c - ln_w * 0.08
    star = star_prism(c, ln_w, Fm @ np.array([0, 1.0, 0]), 0.8, 0.35, 0.24, M_GOLD)
    return K.merge([b, star])


def mount():
    ax = (0, 0, -1)
    o = np.array([0, MP[1], 0])
    drum = K.lathe([(0, 2.9), (1.1, 2.9), (1.3, 3.1), (1.35, 3.4), (1.35, 5.3), (1.25, 5.55), (0.9, 5.65), (0, 5.65)],
                   32, o, ax, M_OLIVED)
    parts = [drum]
    for s in (-1, 1):
        parts.append(K.lathe(bev(0.55, 0.0, 0.42, 0.06), 16, MP + np.array([1.38 * s, 0, 0]), (s, 0, 0), M_STEEL))
    # ammo box on the left of the drum
    parts.append(K.rbox((-1.75, MP[1] - 0.35, -4.35), (0.45, 0.8, 0.95), 0.12, 3, M_OLIVE, (0, 1, 0)))
    parts.append(K.sweep([(-1.45, MP[1] + 0.35, -4.3), (-1.2, MP[1] + 1.05, -4.6), (-0.6, MP[1] + 1.2, -5.0),
                          (-0.15, MP[1] + 0.95, -5.4)], 0.14, seg=6, samples=24, mat=M_STEEL))
    return K.merge(parts)


def barrels():
    ax = (0, 0, -1)
    o = np.array([0, MP[1], 0])
    z0, z1 = -BAR_Z[0], -BAR_Z[1]
    parts = [K.lathe(bev(0.5, z0 - 0.3, z1 - 0.2, 0.05), 16, o, ax, M_STEEL)]        # spindle
    for i in range(4):
        a = np.pi / 4 + i * np.pi / 2
        c = o + np.array([np.cos(a) * 0.72, np.sin(a) * 0.72, 0])
        parts.append(K.lathe([(0.0, z0), (0.36, z0), (0.4, z0 + 0.06), (0.4, z1 + 0.1), (0.36, z1 + 0.18),
                              (0.22, z1 + 0.18), (0.2, z1 - 0.1), (0.0, z1 - 0.1)], 14, c, ax, M_BARREL))
    for zc in (6.9, 9.6):
        parts.append(K.lathe(bev(1.3, zc, zc + 0.55, 0.08)[1:-1] + [(1.05, zc + 0.55), (1.05, zc)], 32, o, ax, M_OLIVED))
    parts.append(K.lathe([(1.05, 11.35), (1.32, 11.35), (1.42, 11.45), (1.42, 11.85), (1.3, 11.95), (1.05, 11.95)],
                         32, o, ax, M_STEEL))
    return K.merge(parts)


# ---------------- paint ----------------
def ao(p, n):
    base = occ_sdf(p.astype(np.float32))
    acc = np.zeros(len(p))
    for i, d in enumerate((0.25, 0.6, 1.2)):
        v = occ_sdf((p + n * d).astype(np.float32)) - base
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.5, 0, 1)


def shade(col, occ, n, k=0.45):
    lit = 0.92 + 0.08 * np.clip(n[:, 1], -1, 1)
    return col * ((1 - k) + k * occ)[:, None] * lit[:, None]


def chevrons(p):
    """Sergeant stripes (3 up-pointing chevrons) on both helmet sides. Returns a 0/1 mask."""
    u = p[:, 2] - 0.4
    v = p[:, 1] - (C[1] + 3.0)
    m = np.zeros(len(p), bool)
    for k in range(3):
        d = np.abs(v - (0.55 * k) + 0.62 * np.abs(u))
        m |= (d < 0.17) & (np.abs(u) < 1.25)
    return m & (np.abs(p[:, 0]) > 3.0)


def paint(p, n, mat):
    p = p.astype(np.float64)
    N = len(p)
    occ = ao(p, n)
    col = np.zeros((N, 3))
    tab = {M_OLIVE: OLIVE, M_OLIVED: OLIVED, M_SNOW: SNOW, M_VISOR: STEEL, M_COAL: COAL, M_CARROT: CARROT,
           M_BERET: MAROON, M_GOLD: GOLD, M_STEEL: STEEL, M_STRAP: OLIVED, M_RING: OLIVED, M_BARREL: OLIVED}
    for k, c in tab.items():
        col[mat == k] = c
    # snow: soft blue in hollows and underneath, sparkle-free (it must not glow)
    s = mat == M_SNOW
    if s.any():
        lump = sdf.fbm(p[s].astype(np.float32), 0.9, 2, 8)
        t = np.clip((1 - occ[s]) * 1.6 + np.clip(-n[s, 1], 0, 1) * 0.35 + 0.08 * lump, 0, 1)
        col[s] = SNOW + (SNOWSH - SNOW) * t[:, None]
    # helmet: panel seam, brim rivets, sergeant chevrons, worn top highlight
    h = mat == M_OLIVE
    if h.any():
        q = p[h] - C
        hh = q @ HAX
        c = col[h] * (1 + 0.05 * sdf.fbm(p[h].astype(np.float32), 0.8, 2, 3))[:, None]
        seam = np.abs(q[:, 0]) < 0.07
        c[seam & (hh > HB + 0.3)] = OLIVED
        brim = hh < HB + 0.15
        c[brim] = OLIVED * 1.06
        e1 = np.cross(HAX, [1.0, 0, 0])
        ang = np.arctan2(q @ np.array([1.0, 0, 0]), q @ e1)
        rv = (~brim) & (hh < HB + 0.75) & (hh > HB + 0.35) & (np.abs(((ang / (2 * np.pi) * 24) % 1) - 0.5) < 0.1)
        c[rv] = OLIVE * 1.35
        ch = chevrons(p[h])
        c[ch] = CREAM
        c[ch & (np.abs(q[:, 0]) > 0)] *= 1.0
        col[h] = c
    # visor: glossy SteelSlate with two painted reflection streaks
    v = mat == M_VISOR
    if v.any():
        q = p[v] - C
        c = col[v].copy()
        y = q[:, 1] - (VIS[0] + VIS[1]) / 2
        diag = q[:, 0] * 0.55 + y
        c[(np.abs(diag - 1.6) < 0.22) | (np.abs(diag - 2.2) < 0.08)] = rgb(150, 166, 196)
        c = c * (0.85 + 0.25 * np.clip(-n[v, 2], 0, 1))[:, None]
        col[v] = c
    # coal grin pebbles: matte with a dull top highlight
    g = mat == M_COAL
    if g.any():
        col[g] = COAL * (1 + 0.9 * np.clip(n[g, 1], 0, 1) ** 4)[:, None]
    # carrot: groove rings + tip
    cm = mat == M_CARROT
    if cm.any():
        h_ = (p[cm] - NOSE0) @ NOSE_AX
        groove = np.abs((h_ / 0.42) % 1 - 0.5) < 0.07
        c = col[cm].copy()
        c[groove] = CARROT * 0.72
        c[h_ > NOSE_LEN - 0.35] = CARROT * 0.85
        col[cm] = c
    # beret: band darker, felt noise
    b = mat == M_BERET
    if b.any():
        q = (p[b] - BERET_BASE) @ beret_frame().astype(np.float64)
        c = col[b] * (1 + 0.06 * sdf.vnoise(p[b].astype(np.float32), 0.15, 4))[:, None]
        c[q[:, 1] < 0.35] *= 0.78
        col[b] = c
    gd = mat == M_GOLD
    if gd.any():
        col[gd] = GOLD * (0.85 + 0.25 * np.clip(n[gd] @ sdf.nrm((-0.3, 0.6, -0.7)), 0, 1))[:, None]
    # ring: armour plate seams
    r = mat == M_RING
    if r.any():
        a = np.arctan2(p[r, 0], -p[r, 2])
        seam = np.abs(((a / (2 * np.pi) * 8) % 1) - 0.5) > 0.485
        c = col[r].copy()
        c[seam] = OLIVED * 0.6
        c[p[r, 1] < 0.45] = OLIVED * 0.85
        col[r] = c
    # barrels: steel muzzles, LaserRed muzzle ring on the plate
    br = mat == M_BARREL
    if br.any():
        z = -p[br, 2]
        c = col[br].copy()
        c[z > -BAR_Z[1] - 0.45] = STEEL
        c[z > -BAR_Z[1] + 0.05] = COAL * 0.6
        col[br] = c
    st = mat == M_STEEL
    if st.any():
        rr = np.hypot(p[st, 0], p[st, 1] - MP[1])
        plate = (-p[st, 2] > 11.3) & (-p[st, 2] < 12.0) & (rr > 1.0)
        c = col[st].copy()
        c[plate & (rr > 1.36)] = RED
        col[st] = c
    keep = (mat == M_GOLD) | (mat == M_VISOR)
    out = np.where(keep[:, None], col, shade(col, occ, n))
    return np.clip(out, 0, 1), np.ones(N)


NODES = {"Ring": (ring, 512), "Dome": (dome, 1024), "Nose": (nose, 256), "Beret": (beret, 512),
         "Mount": (mount, 512), "Barrels": (barrels, 512)}
ORDER = list(NODES)

JOINTS = {
    "Ring": ("Root", None, "static, anchored on the tower"),
    "Dome": ("Ring", [0.0, float(C[1]), 0.0], "yaw about +Y"),
    "Nose": ("Dome", NOSE0.round(3).tolist(), "weld; wiggle (yaw/pitch) about the base"),
    "Beret": ("Dome", BERET_BASE.round(3).tolist(), "weld; wobble +-4 deg about the base"),
    "Mount": ("Dome", MP.round(3).tolist(), "pitch about +X, -10..+70 deg (+ = up)"),
    "Barrels": ("Mount", [0.0, float(MP[1]), float(MP[2])], "spin about the Z axis (720 deg/s firing)"),
}


def build(name):
    t0 = time.time()
    fn, res = NODES[name]
    nd = M.build_node(name, fn(), res, paint)
    print(f"  {name}: {len(nd['f'])} tris, {res}px, {time.time() - t0:.1f}s", flush=True)
    return nd


def pivots(nodes):
    out = {"frame": "Roblox studs, model space: +Y up, facing -Z, origin = collar base centre (tower top), y 0",
           "nodes": {}, "joints": {}, "codeParts": {}}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        out["nodes"][nd["name"]] = {"centre": ((lo + hi) / 2).round(3).tolist(), "size": (hi - lo).round(3).tolist(),
                                    "tris": int(len(nd["f"]))}
    for c, (par, piv, kind) in JOINTS.items():
        out["joints"][c] = {"part0": par, "pivot": piv, "kind": kind}
    for s, nm in ((-1, "EyeL"), (1, "EyeR")):
        out["codeParts"][nm] = {"parent": "Dome", "shape": "Ball", "diameter": 1.2, "pos": EYES[s].round(3).tolist(),
                                "material": "Neon", "color": "Coal 34,36,44 idle; LaserRed 255,44,56 locking"}
    out["codeParts"]["Muzzle"] = {"parent": "Barrels", "pos": [0.0, float(MP[1]), float(BAR_Z[1]) - 0.1],
                                  "note": "pellet spawn / laser origin at Mount pitch 0"}
    return out


def pose(yaw=0.0, pitch=0.0, spin=0.0):
    P = {"Ring": (np.eye(3), np.zeros(3))}
    Ry = M.rot((0, 1, 0), yaw)
    P["Dome"] = (Ry, np.zeros(3))
    P["Nose"] = P["Beret"] = P["Dome"]
    Rp, tp = M.about(M.rot((1, 0, 0), pitch), MP)
    P["Mount"] = (Ry @ Rp, Ry @ tp)
    Rs, ts = M.about(M.rot((0, 0, 1), spin), np.array([0, MP[1], 0]))
    P["Barrels"] = (Ry @ Rp @ Rs, Ry @ (Rp @ ts + tp))
    P["EyeL"] = P["EyeR"] = P["Dome"]
    return P


def previews(nodes, eye_col=COAL):
    def scene(P, ec):
        ns = [M.as_render(nd) for nd in nodes]
        for s, nm in ((-1, "EyeL"), (1, "EyeR")):
            ns.append(M.ball_node(nm, EYES[s], 0.6, ec, 1.3 if ec is RED else 1.0))
        return ns, P
    shots = [("iso", scene(pose(-30, 8), COAL), (-26, 18, -30), (0, 6.5, -2), 36, "SGT. SNOWCONE iso (idle, coal eyes)"),
             ("side", scene(pose(0, 0), COAL), (-36, 7, -2), (0, 6.5, -2.5), 34, "Side"),
             ("front", scene(pose(0, 25, 20), RED), (6, 7.5, -30), (0, 7.3, -2), 36, "Front 3/4, locked (red eyes), aim up 25")]
    for key, (ns, P), eye, tgt, fov, lab in shots:
        t0 = time.time()
        im = M.shot(ns, P, eye, tgt, 900, 700, fov, lab)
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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--nodes", default="")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--no-render", action="store_true")
    a = ap.parse_args()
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
    tris = M.export(nodes, os.path.join(OUT, "snowcone.glb"))
    with open(os.path.join(OUT, "pivots.json"), "w") as fh:
        json.dump(pivots(nodes), fh, indent=1)
    print(f"snowcone.glb: {tris} tris {({nd['name']: len(nd['f']) for nd in nodes})}, "
          f"{os.path.getsize(os.path.join(OUT, 'snowcone.glb')) / 1e3:.0f} kB")
    if not a.no_render:
        previews(nodes)


if __name__ == "__main__":
    main()
