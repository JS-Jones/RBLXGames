#!/usr/bin/env python3
"""Nature + sky meshes for game 006 ("Nature" and "Sky" packs). Owner: world-builder.

Nature (one GLB): OakA, OakB, Poplar, Blossom, Pine (trees, base centre at the origin, ~20-30 tall at scale 1),
Bush, Hedge (20-stud segment along X), Wheat, Lavender, Turnips, Sunflowers (20 x 6 crop strips along X), Haystack,
HayBale, RockA, RockB, Reeds, WashPole (pole top at y 0: authored hanging down from the rope end), Shirt, Sock,
Towel (laundry, hanging below y 0; untextured so Luau tints them).
Sky (one GLB): Crag (the Hawk Crag rock, 80 x 224, base centre at the origin), CragNest (the nest on top, crates
stolen by hawks inside), Cloud1..3 (flat-bottomed puffy clouds, bottom at y 0, about 110-150 wide).

    python3 games/006-coo-and-carry/assets/nature/build.py [--only Nature|Sky]
"""
import argparse
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "wb"))
import kit  # noqa: E402
from kit import sdf, rgb, Shape  # noqa: E402

OUT = os.path.join(HERE, "out")
REN = os.path.abspath(os.path.join(HERE, "..", "..", "reviews", "renders"))

LEAF, LEAF_D, LEAF_L = rgb(60, 156, 72), rgb(40, 112, 56), rgb(132, 200, 84)
BARK, BARK_D = rgb(108, 76, 52), rgb(78, 54, 38)
STRAW, WHEAT = rgb(220, 180, 110), rgb(236, 196, 92)
LAV, LAV_D = rgb(150, 112, 226), rgb(110, 80, 180)
WHITE, ROSE, CHEESE = rgb(250, 250, 246), rgb(246, 110, 170), rgb(255, 206, 60)
ROCK, ROCK_D, ROCK_L = rgb(116, 118, 132), rgb(80, 82, 98), rgb(160, 162, 174)
CLOUD, CLOUD_S = rgb(255, 255, 255), rgb(222, 232, 248)
PINE, PINE_D = rgb(46, 120, 80), rgb(30, 86, 60)


def V(*a):
    return np.array(a, np.float64)


SUN = np.array([-0.45, 0.78, 0.43]) / np.linalg.norm([-0.45, 0.78, 0.43])


def _sm(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def foliage(base, dark, light, cell=0.5, seed=7, blossom=None):
    """Painterly leaf texture: brush dabs (elongated cells) in 3 greens chosen by how much sky and sun the clump
    faces, darker dab rims (reads as leaf clusters), a cooler deep green in the creases, optional blossom dots."""
    def pat(p, n, cc):
        q = (p * np.array([1.0, 1.7, 1.0])).astype(np.float32)
        cel = sdf.cellular(q, cell, seed).astype(np.float64)
        tone_n = sdf.vnoise(q, cell * 0.9, seed + 1).astype(np.float64)
        big = sdf.fbm(p.astype(np.float32), 2.6, 2, seed + 2).astype(np.float64)
        up = np.clip(n[:, 1] * 0.5 + 0.5, 0, 1)
        sun = np.clip(n @ SUN, 0, 1)
        tone = np.clip(0.18 + up * 0.5 + sun * 0.22 + tone_n * 0.28 + big * 0.12, 0, 1)
        lo = dark[None] * (1 - _sm(0.0, 0.5, tone)[:, None]) + base[None] * _sm(0.0, 0.5, tone)[:, None]
        col = lo * (1 - _sm(0.5, 1.0, tone)[:, None]) + light[None] * _sm(0.5, 1.0, tone)[:, None]
        col = col * (cc / np.maximum(base, 1e-3)[None]) ** 0.5          # per-clump tint (prim colour)
        col *= (1 - 0.2 * _sm(0.45, 0.85, cel))[:, None]                 # dab rims
        if blossom is not None:
            b = sdf.cellular((p * 1.0).astype(np.float32), 0.38, seed + 5).astype(np.float64)
            m = (b < 0.26) & (up > 0.35)
            pick = sdf.vnoise(p.astype(np.float32), 0.9, seed + 6) > 0
            col[m] = np.where(pick[m][:, None], blossom[0][None], blossom[1][None])
        return col
    return pat


def bark(p, n, cc):
    g = sdf.fbm(np.stack([p[:, 0] * 3, p[:, 1] * 0.4, p[:, 2] * 3], 1).astype(np.float32), 0.5, 3, 31)
    ridges = np.abs(np.sin(np.arctan2(p[:, 0], p[:, 2]) * 7 + g * 3)) ** 3
    return cc * (1 + 0.16 * g - 0.18 * ridges)[:, None]


def trunk(s, top, r0, r1, roots=4, seed=0):
    s.add(lambda p: sdf.cap(p, (0, 0.0, 0), (0, top, 0), r0, r1), BARK, pat=bark)
    rng = np.random.default_rng(seed)
    for i in range(roots):
        a = 2 * np.pi * i / roots + rng.uniform(-0.3, 0.3)
        s.add(lambda p, a=a: sdf.cap(p, (0, 1.6, 0), (np.sin(a) * r0 * 2.4, -0.2, np.cos(a) * r0 * 2.4), r0 * 0.55, r0 * 0.2), BARK, k=0.6, pat=bark)


def crown(s, c, rad, n, rr, pat, seed, base, k=0.22, squash=0.85, tint=0.08, bump=0.22):
    """Leaf clumps spread over a crown ellipsoid (centre c, radii rad): n clumps of radius rr (lo, hi)."""
    rng = np.random.default_rng(seed)
    pts = []
    gold = np.pi * (3 - np.sqrt(5))
    for i in range(n):
        y = 1 - (i + 0.5) / n * 1.45            # mostly the upper dome, a few underneath
        r = np.sqrt(max(0.0, 1 - y * y))
        a = gold * i + rng.uniform(-0.3, 0.3)
        d = V(np.cos(a) * r, y, np.sin(a) * r)
        pts.append(V(*c) + d * V(*rad) * rng.uniform(0.74, 0.9))
    pts.append(V(*c))
    for i, q in enumerate(pts):
        r = rng.uniform(*rr)
        col = base * (1 + rng.uniform(-tint, tint))
        # leaf-cluster bumps on every clump's outline (survive decimation as a scalloped silhouette)
        s.add(lambda p, q=q, r=r, i=i: sdf.ell(p, q, (r, r * squash, r)) + bump * sdf.vnoise(p, r * 0.32, seed + i), col, k=k, pat=pat)


def oak(seed, h=14.0, w=1.0):
    s = Shape()
    trunk(s, h * 0.55, 1.1, 0.7, 4, seed)
    for i in range(4):   # branches into the crown
        a = 2 * np.pi * i / 4 + 0.4
        s.add(lambda p, a=a: sdf.cap(p, (0, h * 0.4, 0), (np.sin(a) * 3.4 * w, h * 0.68, np.cos(a) * 3.4 * w), 0.5, 0.25), BARK, k=0.3, pat=bark)
    pat = foliage(LEAF, LEAF_D, LEAF_L, 0.5, seed)
    crown(s, (0, h * 0.76, 0), (5.6 * w, 3.9 * w, 5.6 * w), 20, (2.0 * w, 2.7 * w), pat, seed, LEAF)
    return s


def poplar():
    s = Shape()
    trunk(s, 6, 0.75, 0.5, 3, 3)
    pat = foliage(LEAF * 0.95, LEAF_D, LEAF_L, 0.42, 3)
    rng = np.random.default_rng(5)
    for i in range(13):
        t = i / 12
        y = 6.5 + t * 16.5
        rw = 2.9 * np.sin(np.pi * (0.12 + 0.82 * t)) + 0.4
        a = i * 2.4
        q = V(np.cos(a) * rw * 0.45, y, np.sin(a) * rw * 0.45)
        r = rw * rng.uniform(0.75, 0.95)
        s.add(lambda p, q=q, r=r: sdf.ell(p, q, (r, r * 1.25, r)), LEAF * (1 + rng.uniform(-0.06, 0.06)), k=0.45, pat=pat)
    return s


def blossom():
    s = Shape()
    trunk(s, 6.0, 1.0, 0.65, 4, 11)
    for i in range(4):
        a = 2 * np.pi * i / 4 + 0.2
        s.add(lambda p, a=a: sdf.cap(p, (0, 4.2, 0), (np.sin(a) * 3.0, 7.6, np.cos(a) * 3.0), 0.45, 0.22), BARK, k=0.3, pat=bark)
    pat = foliage(LEAF_L * 0.92, LEAF, LEAF_L * 1.08, 0.45, 11, blossom=(ROSE * 1.05, WHITE))
    crown(s, (0, 8.6, 0), (4.8, 3.2, 4.8), 17, (1.8, 2.4), pat, 11, LEAF_L * 0.92)
    return s


def pine():
    s = Shape()
    trunk(s, 5, 0.8, 0.55, 3, 5)
    pat = foliage(PINE, PINE_D, rgb(84, 164, 100), 0.32, 5)

    def tier(p, y, r, ph):
        q = p - np.array([0, y, 0], np.float32)
        ang = np.arctan2(q[:, 2], q[:, 0])
        rr = r * (1 + 0.13 * np.sin(ang * 9 + ph))                       # scalloped, drooping skirt
        h = r * 1.25
        rad = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2)
        t = np.clip(q[:, 1] / h, 0, 1)
        cone = rad - rr * (1 - t) - 0.15
        droop = -q[:, 1] - 0.55 + 0.35 * (rad / np.maximum(rr, 1e-3)) ** 2
        return np.maximum(np.maximum(cone, droop), q[:, 1] - h)
    for i, (y, r) in enumerate(((4.6, 5.4), (8.6, 4.4), (12.4, 3.4), (15.8, 2.4), (18.8, 1.4))):
        s.add(lambda p, y=y, r=r, i=i: tier(p, y, r, i * 1.3), PINE * (1 + 0.05 * ((i % 2) - 0.5)), k=0.3, pat=pat)
    return s


def bush(seed=4):
    s = Shape()
    pat = foliage(LEAF, LEAF_D, LEAF_L, 0.4, seed)
    crown(s, (0, 1.7, 0), (2.2, 1.2, 2.0), 9, (1.1, 1.5), pat, seed, LEAF, k=0.3)
    return s


def hedge():
    s = Shape()
    pat0 = foliage(rgb(46, 128, 64), LEAF_D, LEAF, 0.4, 9)

    def pat(p, n, cc):
        col = pat0(p, n, cc)
        cel = sdf.cellular(p.astype(np.float32), 0.6, 17)
        col[(cel < 0.12) & (n[:, 1] > -0.2)] = WHITE   # little flower dots
        return col
    rng = np.random.default_rng(9)
    for i in range(16):
        x = -9.4 + i * 1.25
        for y, z in ((1.4, -0.9), (1.6, 0.9), (2.9, 0.0)):
            c = V(x + rng.uniform(-0.3, 0.3), y + rng.uniform(-0.3, 0.5), z + rng.uniform(-0.3, 0.3))
            r = rng.uniform(1.1, 1.5)
            s.add(lambda p, c=c, r=r: sdf.sph(p, c, r), rgb(46, 128, 64) * (1 + rng.uniform(-0.06, 0.06)), k=0.4, pat=pat)
    return s


def crop(kind):
    s = Shape()
    rng = np.random.default_rng({"Wheat": 1, "Lavender": 2, "Turnips": 3, "Sunflowers": 4}[kind])
    soil = rgb(150, 104, 70)
    s.add(lambda p: np.minimum(sdf.rbox(p, (0, -0.35, 0), (10, 0.3, 3.0), 0.3),
                               np.min(np.stack([sdf.cap(p, (-9.6, -0.15, z), (9.6, -0.15, z), 0.45) for z in (-1.8, 0.0, 1.8)], 1), 1)),
          soil, pat=lambda p, n, cc: cc * (1 + 0.12 * sdf.fbm(p.astype(np.float32), 0.4, 2, 3))[:, None])
    if kind == "Wheat":
        def wheat(p, n, cc):
            g = np.clip((p[:, 1] - 0.5) / 2.5, 0, 1)
            return (STRAW * 0.8)[None] * (1 - g[:, None]) + WHEAT[None] * g[:, None]
        for row in (-1.5, 0.0, 1.5):
            s.add(lambda p, row=row: sdf.rbox(p, (0, 1.4, row), (9.7, 1.4, 0.55), 0.5) + sdf.vnoise(p, 0.5, 2) * 0.15, WHEAT, k=0.3, pat=wheat)
            for x in np.arange(-9.2, 9.4, 1.15):
                c = V(x + rng.uniform(-0.2, 0.2), 3.0 + rng.uniform(-0.2, 0.3), row + rng.uniform(-0.2, 0.2))
                s.add(lambda p, c=c: sdf.ell(p, c, (0.3, 0.55, 0.3)), WHEAT, k=0.2, pat=wheat)
    elif kind == "Lavender":
        def lav(p, n, cc):
            g = np.clip((p[:, 1] - 0.6) / 1.4, 0, 1)
            return LEAF_D[None] * (1 - g[:, None]) + LAV[None] * (0.85 + 0.15 * n[:, 1:2]) * g[:, None]
        for row in (-1.6, 1.6):
            for x in np.arange(-8.4, 8.5, 2.8):
                c = V(x + rng.uniform(-0.2, 0.2), 1.0, row)
                s.add(lambda p, c=c: sdf.ell(p, c, (1.35, 1.25, 1.35)), LAV, k=0.5, pat=lav)
    elif kind == "Turnips":
        for row in (-1.8, 0.0, 1.8):
            for x in np.arange(-9, 9.1, 1.8):
                c = V(x + rng.uniform(-0.2, 0.2), 0.35, row)
                s.add(lambda p, c=c: sdf.sph(p, c, 0.55), rgb(236, 230, 240), k=0.15)
                for a in (0, 2.1, 4.2):
                    tip = c + V(np.sin(a) * 0.5, 1.4, np.cos(a) * 0.5)
                    s.add(lambda p, c=c, tip=tip: sdf.cap(p, c + V(0, 0.4, 0), tip, 0.18, 0.28), LEAF, k=0.15)
    elif kind == "Sunflowers":
        for row in (-1.3, 1.3):
            for x in np.arange(-8.5, 8.6, 2.4):
                c = V(x + rng.uniform(-0.2, 0.2), 0, row)
                h = rng.uniform(4.2, 5.4)
                s.add(lambda p, c=c, h=h: sdf.cap(p, c, c + V(0, h, 0), 0.16), LEAF, k=0.1)
                s.add(lambda p, c=c, h=h: sdf.ell(p, c + V(0.0, h * 0.5, -0.4), (0.5, 0.12, 0.7)), LEAF, k=0.1)
                fc = c + V(0, h + 0.2, -0.3)
                s.add(lambda p, fc=fc: sdf.cyl(p, fc - V(0, 0, 0.12), fc + V(0, 0, 0.12), 1.0) - 0.05, CHEESE, k=0.05)
                s.add(lambda p, fc=fc: sdf.ell(p, fc + V(0, 0, -0.15), (0.55, 0.55, 0.2)), BARK, k=0.05)
    return s


def haystack():
    s = Shape()

    def hay(p, n, cc):
        g = sdf.fbm(np.stack([p[:, 0] * 2, p[:, 1] * 6, p[:, 2] * 2], 1).astype(np.float32), 0.4, 3, 41)
        return cc * (1 + 0.14 * g)[:, None]
    s.add(lambda p: sdf.cap(p, (0, 0, 0), (0, 3.2, 0), 3.4, 1.6), STRAW, pat=hay)
    s.add(lambda p: sdf.sph(p, (0, 4.2, 0), 1.6), STRAW, k=1.0, pat=hay)
    return s


def haybale():
    s = Shape()

    def hay(p, n, cc):
        r = np.sqrt(p[:, 1] ** 2 * 0 + (p[:, 1] - 1.6) ** 2 + p[:, 2] ** 2)
        spiral = (np.sin(r * 9 + np.arctan2(p[:, 1] - 1.6, p[:, 2]) * 1.0) > 0.6) & (np.abs(p[:, 0]) > 1.6)
        out = cc * (1 + 0.1 * sdf.fbm(p.astype(np.float32) * 3, 0.5, 2, 43))[:, None]
        out[spiral] = out[spiral] * 0.82
        return out
    s.add(lambda p: sdf.cyl(p, (-1.9, 1.6, 0), (1.9, 1.6, 0), 1.6) - 0.15, STRAW, pat=hay)
    return s


def rock(seed):
    s = Shape()
    rng = np.random.default_rng(seed)

    def stone(p, n, cc):
        up = np.clip(n[:, 1], 0, 1)
        col = ROCK_D[None] * (1 - up[:, None] * 0.6) + ROCK_L[None] * (up[:, None] * 0.6)
        cel = sdf.cellular(p.astype(np.float32), 0.35, seed)
        col[(cel < 0.12) & (up > 0.4)] = rgb(170, 190, 110)   # lichen dots
        return col
    for i in range(3):
        c = V(rng.uniform(-1, 1), rng.uniform(0.6, 1.4), rng.uniform(-1, 1))
        rr = (rng.uniform(1.4, 2.2), rng.uniform(1.0, 1.5), rng.uniform(1.4, 2.0))
        s.add(lambda p, c=c, rr=rr: sdf.ell(p, c, rr) + sdf.vnoise(p, 0.8, seed) * 0.18, ROCK, k=0.6, pat=stone)
    return s


def reeds():
    s = Shape()
    rng = np.random.default_rng(21)
    for i in range(9):
        b = V(rng.uniform(-1.2, 1.2), -0.2, rng.uniform(-1.2, 1.2))
        t = b + V(rng.uniform(-0.6, 0.6), rng.uniform(3.0, 4.2), rng.uniform(-0.6, 0.6))
        s.add(lambda p, b=b, t=t: sdf.cap(p, b, t, 0.12, 0.05), rgb(110, 150, 70), k=0.05)
        if i % 2 == 0:
            s.add(lambda p, t=t, b=b: sdf.cap(p, t - (t - b) * 0.25, t - (t - b) * 0.05, 0.2), BARK, k=0.05)
    return s


def washpole():
    s = Shape()
    s.add(lambda p: sdf.cap(p, (0, -40, 0), (0, 0.6, 0), 0.5, 0.42), rgb(196, 142, 88), pat=bark)
    s.add(lambda p: sdf.cap(p, (-1.4, 0.2, 0), (1.4, 0.2, 0), 0.32), rgb(196, 142, 88), k=0.2, pat=bark)
    s.add(lambda p: sdf.sph(p, (0, 0.9, 0), 0.45), rgb(196, 142, 88), k=0.15)
    return s


def laundry(kind):
    s = Shape()
    if kind == "Shirt":
        s.add(lambda p: sdf.rbox(p, (0, -2.2, 0), (1.7, 1.9, 0.12), 0.1), WHITE)
        for x in (-1, 1):
            s.add(lambda p, x=x: sdf.cap(p, (1.4 * x, -0.9, 0), (2.6 * x, -2.0, 0), 0.55, 0.45), WHITE, k=0.3)
        s.add(lambda p: sdf.ell(p, (0, -0.4, 0), (0.7, 0.3, 0.2)), WHITE, k=0.2)
    elif kind == "Sock":
        s.add(lambda p: sdf.cap(p, (0, -0.2, 0), (0, -2.4, 0), 0.42), WHITE)
        s.add(lambda p: sdf.cap(p, (0, -2.4, 0), (0.9, -2.7, 0), 0.45), WHITE, k=0.2)
    elif kind == "Towel":
        s.add(lambda p: sdf.rbox(p, (0, -2.6, 0), (2.0, 2.4, 0.1), 0.08), WHITE)
    return s


def hexcol(p, base, top, r, tilt_dir, tilt, cap_h):
    """A hexagonal rock column from base (y) to a pointed top: intersection of 3 slabs + 2 tilted roof planes."""
    ax = np.array([np.sin(tilt_dir) * np.sin(tilt), np.cos(tilt), np.cos(tilt_dir) * np.sin(tilt)], np.float32)
    q = p - np.asarray(base, np.float32)
    h = q @ ax
    lat = q - h[:, None] * ax[None]
    e1 = np.cross(ax, np.array([0, 0, 1], np.float32))
    e1 = e1 / np.linalg.norm(e1)
    e2 = np.cross(ax, e1)
    x, z = lat @ e1, lat @ e2
    d = None
    for k in range(3):
        a = np.pi / 3 * k + tilt_dir
        v = np.abs(x * np.cos(a) + z * np.sin(a)) - r
        d = v if d is None else np.maximum(d, v)
    d = np.maximum(d, -h)
    L = top - cap_h
    roof = np.maximum((h - L) * 0.9 + x * 0.55 - cap_h * 0.9 + 0 * z, (h - L) * 0.9 - x * 0.55 - cap_h * 0.9)
    d = np.maximum(d, roof)
    return d


def crag():
    """Hawk Crag: a jagged cluster of leaning hexagonal slate columns, 224 tall, ledges at the hawk perches."""
    s = Shape()
    rng = np.random.default_rng(66)

    def slate(p, n, cc):
        band = np.sin(p[:, 1] * 0.22 + sdf.vnoise(p.astype(np.float32), 12.0, 3) * 2.5) > 0.7
        up = np.clip(n[:, 1], 0, 1)
        col = ROCK_D[None] * (1 - up[:, None] * 0.5) + ROCK[None] * up[:, None] * 0.5
        col = col * np.array([0.92, 0.95, 1.0])[None]
        col[band] = col[band] * 0.78
        cel = sdf.cellular(p.astype(np.float32), 4.0, 7)
        col = col * (0.85 + 0.15 * np.clip(cel, 0, 1))[:, None]
        edge = (1 - up) < 0.2
        col[edge] = col[edge] * 1.12
        moss = (up > 0.7) & (p[:, 1] < 70)
        col[moss] = col[moss] * 0.5 + LEAF_D * 0.5
        streak = (up > 0.8) & (cel < 0.15) & (p[:, 1] > 80)
        col[streak] = WHITE * 0.85      # bird-lime streaks on the high ledges (hawk country)
        return col
    cols = [((0, 0, 0), 120, 30, 0.3, 0.0, 14), ((0, 0, 0), 175, 20, 0.9, 0.02, 12), ((0, 0, 0), 224, 11, 0.1, 0.03, 10)]
    for i in range(9):
        a = 2 * np.pi * i / 9 + rng.uniform(-0.25, 0.25)
        rr = rng.uniform(16, 30)
        top = rng.uniform(85, 200) * (1.0 - (rr - 16) / 40)
        cols.append(((np.sin(a) * rr, 0, np.cos(a) * rr), top, rng.uniform(8, 13), a + np.pi, rng.uniform(0.05, 0.14), rng.uniform(6, 12)))
    for i in range(6):   # low boulders round the foot
        a = rng.uniform(0, 2 * np.pi)
        cols.append(((np.sin(a) * 34, 0, np.cos(a) * 34), rng.uniform(18, 36), rng.uniform(7, 11), a, rng.uniform(0.1, 0.3), 5))

    def rockfield(p):
        d = None
        for base, top, r, tdir, tilt, caph in cols:
            v = hexcol(p, base, top, r, tdir, tilt, caph)
            d = v if d is None else sdf.smin(d, v, 1.5)
        return d + sdf.vnoise(p, 7.0, 4) * 1.2
    s.add(rockfield, ROCK, pat=slate)
    for per in (V(-18, 150, 0), V(18, 120, 12), V(0, 185, -18), V(-10, 205, 10)):
        d = V(per[0], 0, per[2])
        d = d / max(np.linalg.norm(d), 1e-6)
        c = per - d * 4.0 - V(0, 1.8, 0)
        s.add(lambda p, c=c, d=d: sdf.rbox(p, c, (6.0, 1.6, 6.0), 1.2) + sdf.vnoise(p, 2.0, 9) * 0.3, ROCK_D, k=2.5, pat=slate)
    return s


def nest():
    s = Shape()

    def twigs(p, n, cc):
        cel = sdf.cellular((p * np.array([1.0, 3.0, 1.0])).astype(np.float32), 0.6, 5)
        a = np.arctan2(p[:, 0], p[:, 2])
        out = cc * (0.8 + 0.3 * np.clip(cel, 0, 1))[:, None]
        str_ = np.abs(np.sin(a * 23 + p[:, 1] * 5 + np.sin(a * 5) * 3)) < 0.18
        out[str_] = out[str_] * 0.6 + BARK_D * 0.4
        return out
    s.add(lambda p: sdf.cyl(p, (0, 0.3, 0), (0, 1.3, 0), 6.2) - 0.3, STRAW * 0.8, pat=twigs)
    s.add(lambda p: np.sqrt((np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - 6.2) ** 2 + (p[:, 1] - 1.9) ** 2) - 1.6 + sdf.vnoise(p, 0.6, 3) * 0.3,
          STRAW * 0.8, k=0.6, pat=twigs)
    for i in range(12):
        a = i * 0.52
        b = V(np.sin(a) * 6.8, 2.0 + (i % 3) * 0.4, np.cos(a) * 6.8)
        t = V(np.sin(a + 1.2) * 8.4, 2.6, np.cos(a + 1.2) * 8.4)
        s.add(lambda p, b=b, t=t: sdf.cap(p, b, t, 0.3, 0.18), BARK, k=0.15)
    s.add(lambda p: sdf.rbox(p, (-1.9, 2.25, 0.6), (1.0, 0.75, 1.0), 0.15), rgb(110, 168, 220))
    s.add(lambda p: sdf.rbox(p, (1.5, 2.3, -1.1), (1.0, 0.75, 1.0), 0.15), rgb(255, 210, 80))
    s.add(lambda p: sdf.ell(p, (0.9, 2.2, 2.2), (0.7, 0.9, 0.7)), WHITE)
    return s


def cloud(seed):
    s = Shape()
    rng = np.random.default_rng(seed)

    def shade(p, n, cc):
        k = np.clip(p[:, 1] / 14.0, 0, 1)
        col = CLOUD_S[None] * (1 - k[:, None]) + CLOUD[None] * k[:, None]
        rim = np.clip(-n[:, 1], 0, 1)
        return col * (1 - 0.1 * rim)[:, None]
    puffs = [(V(0, 20, 0), 26)]
    for i in range(9):
        a = 2 * np.pi * i / 9 + rng.uniform(-0.3, 0.3)
        rr = rng.uniform(13, 22)
        puffs.append((V(np.sin(a) * rng.uniform(26, 46), rr * 0.6 + rng.uniform(0, 6), np.cos(a) * rng.uniform(16, 30)), rr))
    for i in range(7):   # small top puffs (cauliflower)
        c, r = puffs[rng.integers(0, len(puffs))]
        d = V(rng.uniform(-1, 1), rng.uniform(0.6, 1.0), rng.uniform(-1, 1))
        d = d / np.linalg.norm(d)
        puffs.append((c + d * r * 0.8, r * rng.uniform(0.35, 0.55)))

    def field(p):
        d = None
        for c, r in puffs:
            v = sdf.sph(p, c, r)
            d = v if d is None else sdf.smin(d, v, 3.5)
        return np.maximum(d, -p[:, 1] + 0.5)
    s.add(field, CLOUD, pat=shade)
    return s


def build_nature():
    nodes = []
    for nm, sh, lo, hi, res, tris in (
        ("OakA", oak(1), (-10, -1, -10), (10, 20, 10), 0.18, 1800),
        ("OakB", oak(7, 12.0, 0.85), (-9, -1, -9), (9, 17, 9), 0.16, 1500),
        ("Poplar", poplar(), (-5, -1, -5), (5, 25, 5), 0.16, 1300),
        ("Blossom", blossom(), (-9, -1, -9), (9, 16, 9), 0.16, 1500),
        ("Pine", pine(), (-7, -1, -7), (7, 23, 7), 0.16, 1200),
        ("Bush", bush(), (-4, -0.5, -4), (4, 4.5, 4), 0.1, 500),
        ("Hedge", hedge(), (-11.5, -0.5, -3), (11.5, 5.2, 3), 0.12, 1000),
        ("Wheat", crop("Wheat"), (-10.5, -1, -3.5), (10.5, 4.2, 3.5), 0.08, 1500),
        ("Lavender", crop("Lavender"), (-10.5, -1, -3.5), (10.5, 2.8, 3.5), 0.08, 1200),
        ("Turnips", crop("Turnips"), (-10.5, -1, -3.5), (10.5, 2.4, 3.5), 0.07, 1500),
        ("Sunflowers", crop("Sunflowers"), (-10.5, -1, -3.5), (10.5, 6.8, 3.5), 0.07, 1500),
        ("Haystack", haystack(), (-4, -0.5, -4), (4, 6.2, 4), 0.1, 600),
        ("HayBale", haybale(), (-2.3, -0.2, -2), (2.3, 3.5, 2), 0.07, 400),
        ("RockA", rock(3), (-4.5, -0.5, -4.5), (4.5, 4, 4.5), 0.1, 400),
        ("RockB", rock(8), (-4.5, -0.5, -4.5), (4.5, 4, 4.5), 0.1, 400),
        ("Reeds", reeds(), (-2.2, -0.4, -2.2), (2.2, 5, 2.2), 0.04, 400),
        ("WashPole", washpole(), (-2, -40.5, -1), (2, 1.6, 1), 0.08, 300),
    ):
        nodes.append(kit.node(nm, sh, lo, hi, res, tris, 512 if tris > 1000 else 256, smooth=4))
    for nm in ("Shirt", "Sock", "Towel"):
        nodes.append(kit.plain(nm, laundry(nm), (-3.4, -5.5, -0.5), (3.4, 0.5, 0.5), 0.05, 200))
    return nodes


def build_sky():
    nodes = [kit.node("Crag", crag(), (-58, -2, -58), (58, 228, 58), 0.8, 10000, 1024, smooth=1, ao_strength=0.6),
             kit.node("CragNest", nest(), (-9, 0, -9), (9, 5, 9), 0.1, 1500, 512, smooth=3)]
    for i in (1, 2, 3):
        nodes.append(kit.node(f"Cloud{i}", cloud(i * 5), (-75, -1, -55), (75, 60, 55), 0.9, 1200, 256, smooth=3, ao_strength=0.3, noise=0.0))
    return nodes


def previews(nature, sky):
    os.makedirs(REN, exist_ok=True)
    if nature:
        by = {n["name"]: n for n in nature}
        lay = [("OakA", (-28, 0, 10)), ("OakB", (-14, 0, 14)), ("Poplar", (-4, 0, 18)), ("Blossom", (8, 0, 14)), ("Pine", (22, 0, 12)),
               ("Wheat", (-18, 0, -4)), ("Lavender", (4, 0, -4)), ("Turnips", (-18, 0, -12)), ("Sunflowers", (4, 0, -12)),
               ("Hedge", (24, 0, -6)), ("Bush", (16, 0, 2)), ("Haystack", (26, 0, 2)), ("HayBale", (31, 0, -1)),
               ("RockA", (-30, 0, -2)), ("RockB", (-31, 0, -9)), ("Reeds", (32, 0, -12))]
        scene = [kit.moved(by[n], t, name=n + str(i)) for i, (n, t) in enumerate(lay)]
        sc = 0.35
        im = kit.shot(scene, (-10, 34, -52), (0, 3, 2), 1600, 900, 50, "nature: oak x2, poplar, blossom, pine; crops; hedge, bush, hay, rocks, reeds", scale=sc)
        im2 = kit.shot(scene, (-34, 7, -20), (-12, 5, 6), 1600, 900, 50, "nature: close", scale=sc)
        kit.sheet([im, im2], 1, os.path.join(REN, "nature_v2.png"))
        print("preview -> reviews/renders/nature_v2.png")
    if sky:
        by = {n["name"]: n for n in sky}
        crag_scene = [by["Crag"], kit.moved(by["CragNest"], (0, 222, 0))]
        a = kit.shot(crag_scene, (-170, 150, -230), (0, 105, 0), 900, 900, 45, "Hawk Crag", scale=0.08)
        b = kit.shot(crag_scene, (-20, 238, -22), (0, 223, 0), 900, 900, 45, "the nest (stolen crates)", scale=0.08)
        clouds = [kit.moved(by[f"Cloud{i}"], ((i - 2) * 170, 0, 0), name=f"C{i}") for i in (1, 2, 3)]
        c = kit.shot(clouds, (-60, 140, -380), (0, 20, 0), 900, 900, 45, "clouds from above", scale=0.06)
        d = kit.shot(clouds, (-60, -90, -330), (0, 15, 0), 900, 900, 45, "clouds from below (flat soft bottoms)", scale=0.06)
        kit.sheet([a, b, c, d], 2, os.path.join(REN, "sky_v2.png"))
        print("preview -> reviews/renders/sky_v2.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    nature = sky = None
    if a.only in ("", "Nature"):
        nature = build_nature()
        t = kit.export(nature, os.path.join(OUT, "nature.glb"))
        kit.save_json(kit.bbox(nature), os.path.join(OUT, "nature_bbox.json"))
        print(f"nature.glb: {t} tris")
    if a.only in ("", "Sky"):
        sky = build_sky()
        t = kit.export(sky, os.path.join(OUT, "sky.glb"))
        kit.save_json(kit.bbox(sky), os.path.join(OUT, "sky_bbox.json"))
        print(f"sky.glb: {t} tris")
    previews(nature, sky)


if __name__ == "__main__":
    main()
