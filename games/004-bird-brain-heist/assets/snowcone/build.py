#!/usr/bin/env python3
"""The Snowball Turret, default skin "Snowman" (game 004 hero mesh, player-manned; no NPC). One GLB, 6 nodes:
Ring (static armoured collar), Dome (yaw: army helmet over a lumpy snowman face with a coal grin, chin strap, two
trunnion "ear" hubs and a snowball hopper on the back with feed hoses), Nose (carrot), Beret (maroon, tilted, gold
star badge), Mount (pitch: axle stubs + breech blocks), Barrels (twin chunky snowball cannons, one either side of
the face, banded, LaserRed muzzle lips, a snowball loaded in each bore; recoil along +Z).
The 2 coal eyes are code Neon Balls (Coal idle, LaserRed when the shot is charged = "ready to fire" tell).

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

(M_OLIVE, M_OLIVED, M_SNOW, M_VISOR, M_COAL, M_CARROT, M_BERET, M_GOLD, M_STEEL, M_STRAP, M_RING, M_BARREL,
 M_SNOWBALL) = range(13)

C = np.array([0.0, 7.0, 0.0])        # dome (head) centre; Dome yaw axis = world Y through x = z = 0
R = 5.8                              # snow head radius
HR = 6.12                            # helmet radius
TILT = 12.0
HAX = np.array([0, np.cos(np.radians(TILT)), np.sin(np.radians(TILT))])   # helmet axis tipped back
HB = 1.0                             # brim plane height along HAX
EYE_Y = C[1] + 1.05
EYE_D = 1.6
EYES = {s: None for s in (-1, 1)}
for s in (-1, 1):
    x = 2.0 * s
    z = -np.sqrt((R - 0.2) ** 2 - x * x - (EYE_Y - C[1]) ** 2)
    EYES[s] = np.array([x, EYE_Y, z])
NOSE0 = np.array([0, C[1] - 0.35, -np.sqrt(R * R - 0.35 ** 2) + 0.25])
NOSE_LEN = 3.0
NOSE_AX = sdf.nrm((0, -0.06, -1)).astype(np.float64)
MP = np.array([0.0, C[1] - 1.35, 0.0])   # Mount pitch pivot (axle along X through both ear hubs)
CX = 7.35                                 # cannon axis offset from the centre line
BAR_H = (-2.3, 7.5)                       # cannon span along -Z (breech .. muzzle) at pitch 0
HOP = np.array([0.0, C[1] - 2.5, 8.1])   # snowball hopper centre (back of the dome)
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
    for s in (-1, 1):                                    # soft brow bumps over the coal eyes (expression)
        d = sdf.smin(d, sdf.ell(p, EYES[s] + np.array([0.15 * s, 0.95, 0.15]), (1.15, 0.38, 0.5)), 0.35)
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
    for s in (-1, 1):
        d = np.minimum(d, sdf.cyl(p, (CX * s, MP[1], -BAR_H[0]), (CX * s, MP[1], -BAR_H[1]), 1.3))
        d = np.minimum(d, sdf.cyl(p, (5.3 * s, MP[1], 0), (6.9 * s, MP[1], 0), 1.8))
    d = np.minimum(d, sdf.rbox(p, HOP, (2.4, 1.5, 1.25), 0.3))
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
    return K.lathe(prof, 48, C, HAX, M_OLIVE)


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


def hubs():
    """Trunnion 'ear' hubs on both sides of the head: the cannons pivot here."""
    out = []
    for s in (-1, 1):
        o = np.array([4.9 * s, MP[1], 0.0])
        out.append(K.lathe([(0, 0), (1.85, 0), (1.95, 0.12), (1.95, 1.05), (1.8, 1.2), (0.85, 1.2), (0.85, 1.35), (0, 1.35)],
                           32, o, (s, 0, 0), M_OLIVED))
        for i in range(6):
            a = 2 * np.pi * i / 6
            c = o + np.array([1.2 * s, np.cos(a) * 1.4, np.sin(a) * 1.4])
            out.append(K.lathe([(0, 0), (0.2, 0), (0.18, 0.1), (0.1, 0.16), (0, 0.18)], 8, c, (s, 0, 0), M_STEEL))
    return K.merge(out)


def hopper():
    """Snowball hopper on the back: an open olive bin heaped with snowballs, a bracket to the dome, 2 feed hoses."""
    parts = [K.rbox(HOP, (2.4, 1.5, 1.25), 0.3, 4, M_OLIVE, (1, 0, 0)),
             K.rbox(HOP + np.array([0, 1.45, 0]), (2.55, 0.18, 1.4), 0.1, 3, M_OLIVED, (1, 0, 0)),
             K.rbox(HOP + np.array([0, 0.2, -1.6]), (1.2, 0.9, 0.9), 0.2, 3, M_OLIVED, (1, 0, 0))]
    rng = np.random.default_rng(4)
    for x, z in ((-1.5, -0.55), (0.0, -0.6), (1.5, -0.5), (-0.8, 0.55), (0.8, 0.6), (-1.8, 0.6), (1.85, 0.55), (0.0, 0.0)):
        r = 0.72 + rng.uniform(-0.06, 0.06)
        y = HOP[1] + 1.35 + (0.35 if (x, z) == (0.0, 0.0) else 0.0)
        parts.append(M.sphere(HOP + np.array([x, y - HOP[1], z]), r, 10, 6, mat=M_SNOWBALL))
    for s in (-1, 1):
        path = [HOP + np.array([2.2 * s, -0.4, -0.2]), HOP + np.array([3.6 * s, -0.6, -1.6]),
                np.array([5.6 * s, MP[1] - 0.6, 2.6]), np.array([6.1 * s, MP[1] - 0.2, 1.2])]
        parts.append(K.sweep(K.catmull(np.array(path), 24), 0.3, seg=6, samples=26, mat=M_STEEL))
    return K.merge(parts)


def dome():
    head = M.organic(head_sdf, (-6.4, 0.6, -6.8), (6.4, 13.4, 6.4), 0.075, 3800, M_SNOW, smooth=5)
    # material split on the organic head: coal grin, snow
    c = head.v[head.f].mean(1)
    mat = np.full(len(head.f), M_SNOW, np.int32)
    for g in GRIN:
        mat[np.linalg.norm((c - g) / [0.46, 0.4, 0.4], axis=1) < 1.0] = M_COAL
    head.mat = mat
    return K.merge([head, helmet(), strap(), hubs(), hopper()])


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
    parts = []
    for s in (-1, 1):
        parts.append(K.lathe(bev(0.75, 0.0, 1.6, 0.1), 20, np.array([5.9 * s, MP[1], 0]), (s, 0, 0), M_STEEL))  # axle stub
        parts.append(K.rbox((CX * s, MP[1], 0.6), (1.45, 1.5, 1.7), 0.35, 4, M_OLIVED, (0, 0, 1)))           # breech block
    return K.merge(parts)


def barrels():
    parts = []
    prof = [(0, BAR_H[0]), (0.8, BAR_H[0]), (1.15, BAR_H[0] + 0.3), (1.25, BAR_H[0] + 0.7), (1.25, 5.6), (1.45, 5.8),
            (1.62, 6.3), (1.62, 7.25), (1.5, BAR_H[1]), (1.0, BAR_H[1]), (0.95, 7.3), (0.95, 6.3), (0, 6.3)]
    for s in (-1, 1):
        o = np.array([CX * s, MP[1], 0.0])
        parts.append(K.lathe(prof, 32, o, (0, 0, -1), M_BARREL))
        for h in (2.3, 4.4):                                                     # reinforcing bands
            parts.append(K.lathe(bev(1.42, h, h + 0.55, 0.1)[1:-1] + [(1.2, h + 0.55), (1.2, h)], 32, o, (0, 0, -1), M_OLIVED))
        parts.append(M.sphere(o + np.array([0, 0, -7.05]), 0.9, 16, 10, mat=M_SNOWBALL))   # loaded snowball
        # sight post on the left cannon only (asymmetry = toy charm)
        if s < 0:
            parts.append(K.rbox(o + np.array([0, 1.45, -5.2]), (0.18, 0.35, 0.3), 0.08, 2, M_STEEL, (0, 1, 0)))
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
    # snowballs: bright packed snow, a soft blue underside
    sb = mat == M_SNOWBALL
    if sb.any():
        t = np.clip(-n[sb, 1] * 0.6 + 0.12 * sdf.fbm(p[sb].astype(np.float32), 0.3, 2, 2), 0, 1)
        col[sb] = rgb(250, 252, 255) + (SNOWSH - rgb(250, 252, 255)) * t[:, None]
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
    # cannons: olive tube, worn top highlight, steel breech cap, LaserRed muzzle lip, coal bore
    br = mat == M_BARREL
    if br.any():
        h = -p[br, 2]
        rr = np.hypot(np.abs(p[br, 0]) - CX, p[br, 1] - MP[1])
        c = col[br] * (1 + 0.05 * sdf.fbm(p[br].astype(np.float32), 0.6, 2, 7))[:, None]
        c[h < BAR_H[0] + 0.75] = STEEL * 1.15
        c[(h > 7.0) & (rr > 0.99)] = RED
        c[(h > 6.25) & (rr < 0.99)] = COAL * 0.7
        c[(h > 5.55) & (h < 6.95) & (rr > 1.3)] = OLIVED
        col[br] = c
    keep = (mat == M_GOLD) | (mat == M_VISOR) | (mat == M_SNOWBALL)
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
    "Barrels": ("Mount", [0.0, float(MP[1]), float(MP[2])], "weld to Mount; recoil: slide 0.8 stud along local +Z and "
                "spring back in 0.25 s on each shot"),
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
        out["codeParts"][nm] = {"parent": "Dome", "shape": "Ball", "diameter": EYE_D, "pos": EYES[s].round(3).tolist(),
                                "material": "Neon", "color": "Coal 34,36,44 while reloading; LaserRed 255,44,56 when the "
                                "shot is charged (pigeons read 'ready to fire')"}
    for s, nm in ((-1, "MuzzleL"), (1, "MuzzleR")):
        out["codeParts"][nm] = {"parent": "Barrels", "pos": [CX * s, float(MP[1]), -BAR_H[1] - 0.2],
                                "note": "snowball spawn at Mount pitch 0 (alternate L/R; Double Shot fires both)"}
    out["skins"] = "default = Snowman (this texture). Other turret skins (M2) = new Dome/Nose/Beret textures, same nodes"
    return out


def pose(yaw=0.0, pitch=0.0, recoil=0.0):
    P = {"Ring": (np.eye(3), np.zeros(3))}
    Ry = M.rot((0, 1, 0), yaw)
    P["Dome"] = (Ry, np.zeros(3))
    P["Nose"] = P["Beret"] = P["Dome"]
    Rp, tp = M.about(M.rot((1, 0, 0), pitch), MP)
    P["Mount"] = (Ry @ Rp, Ry @ tp)
    P["Barrels"] = (Ry @ Rp, Ry @ (Rp @ np.array([0, 0, recoil]) + tp))
    P["EyeL"] = P["EyeR"] = P["Dome"]
    return P


# ---------------- preview-only tower (the world-builder part-builds the real one: Models.Tower) ----------------
TOWER_H = 48.0
BULBS = [rgb(70, 224, 255), rgb(255, 198, 40), rgb(90, 220, 130)]


def flat_node(name, part, color, emissive=0.0):
    part = K.weld_split(part, 35)
    n = part.n if part.n is not None else K.vertex_normals(part.v, part.f)
    return dict(name=name, v=part.v, f=part.f, n=n, tan=np.tile([1.0, 0, 0, 1], (len(part.v), 1)),
                uv=np.zeros((len(part.v), 2)) + 0.5, col=np.tile(np.asarray(color, np.float32), (4, 4, 1)),
                nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                mr=np.tile([1.0, 0.6, 0.0], (4, 4, 1)).astype(np.float32), emissive=emissive)


def tower_nodes(ground=True):
    """SteelSlate octagon shaft, ArmyOlive splayed foot, OliveDark platform with a snow lip, ladder, holiday bulbs."""
    T = -TOWER_H
    out = [flat_node("T_shaft", K.lathe([(0, T), (5.0, T), (5.0, -2.2), (0, -2.2)], 8, phase=np.pi / 8), STEEL),
           flat_node("T_foot", K.lathe([(0, T), (9.0, T), (8.6, T + 1.0), (5.2, T + 9.0), (0, T + 9.0)], 4, phase=np.pi / 4), OLIVE),
           flat_node("T_collar", K.lathe([(0, -9.0), (5.6, -9.0), (5.6, -7.6), (0, -7.6)], 8, phase=np.pi / 8), OLIVED),
           flat_node("T_band", K.lathe([(0, -27.0), (5.5, -27.0), (5.5, -25.8), (0, -25.8)], 8, phase=np.pi / 8), OLIVED),
           flat_node("T_plat", K.lathe([(0, -2.6), (6.0, -2.6), (8.0, -1.4), (8.0, 0.0), (0, 0.0)], 32), OLIVED),
           flat_node("T_snow", K.lathe([(6.6, 0.0), (8.1, 0.0), (8.3, 0.25), (8.0, 0.55), (7.0, 0.5), (6.6, 0.0)], 32), SNOW * 0.96)]
    rails = [K.rbox((x, T / 2 - 1, -5.25), (0.22, -T / 2 - 1.5, 0.22), 0.08, 2, 0) for x in (-1.3, 1.3)]
    rungs = [K.rbox((0, y, -5.25), (1.3, 0.12, 0.14), 0.05, 2, 0) for y in np.arange(T + 2, -3, 2.2)]
    out.append(flat_node("T_ladder", K.merge(rails + rungs), OLIVED * 0.8))
    for i in range(12):
        a = 2 * np.pi * (i + 0.5) / 12
        out.append(flat_node(f"T_bulb{i}", M.sphere((np.sin(a) * 8.05, -0.9, -np.cos(a) * 8.05), 0.42, 10, 6),
                             BULBS[i % 3], 1.4))
    if ground:
        radii = np.concatenate([np.geomspace(700, 9, 40), [0.0]])          # small tris: near-clip safe
        out.append(flat_node("T_ground", K.lathe([(r, T) for r in radii], 72), SNOW))
    return out


def previews(nodes):
    def scene(P, ec, tower=True, ground=False):
        ns = [M.as_render(nd) for nd in nodes]
        for s, nm in ((-1, "EyeL"), (1, "EyeR")):
            ns.append(M.ball_node(nm, EYES[s], EYE_D / 2, ec, 1.3 if ec is RED else 0.0))
        if tower:
            for t in tower_nodes(ground):
                ns.append(t)
                P[t["name"]] = (np.eye(3), np.zeros(3))
        return ns, P
    shots = [("iso", scene(pose(18, 10), COAL), (-30, 9, -38), (0, 3.0, -2), 38,
              "Snowball Turret (Snowman skin) on its tower, iso hero", 1.0),
             ("front", scene(pose(0, 18), RED), (5, 5.5, -33), (0, 5.5, -2), 36, "Front, shot charged (red eyes), aim up 18", 1.0),
             ("side", scene(pose(0, 8), COAL, True, True), (-92, -16, -26), (0, -20, -1), 42,
              "Side: the field-centre tower (48 studs), lollipop silhouette", 0.42)]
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
