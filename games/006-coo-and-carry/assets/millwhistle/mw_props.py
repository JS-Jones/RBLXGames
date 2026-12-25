"""Millwhistle market set and farm clutter (style.md: hay bales, seed sacks, carts, beehives, pumpkins, little
scarecrows, water pump). Market heights follow Layout.Template (stall rail top (0, 14, -5), chute rim (0, 14, 0),
board ridge (0, 13, 0), bell (0, 11, 0))."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "crumbsby"))
import arch as A  # noqa: E402
import kit  # noqa: E402
from kit import PAL, rotX, rotY, rotZ  # noqa: E402
from market import crate  # noqa: E402
from mw_shapes import BARNPLANK, FIELD, PLANK, slope_tiles  # noqa: E402

SACK = kit.C(216, 196, 150)


def sack(nd, c, s=1.0, seed=0, R=None, color=None):
    nd.hullp(kit.lumpy((0, 0, 0), (1.0 * s, 0.85 * s, 0.85 * s), 26, seed=seed), "flat", R, c, color=SACK if color is None else color)
    nd.cyl(np.asarray(c) + [0, 0.75 * s, 0], 0.45 * s, 0.3 * s, "flat", None, 6, 0.05, color=SACK * 0.82)
    nd.hullp(kit.lumpy((0, 0, 0), (0.3 * s, 0.2 * s, 0.3 * s), 12, seed=seed + 5), "leaf", None, np.asarray(c) + [0, 1.1 * s, 0],
             color=kit.C(110, 190, 70), cell=0.2)


def stall(T):
    """The seed stall: plank counter under a lavender tiled roof (not a striped awning: farm look), sacks and seed
    trays on show, a big seed-sack sign. Perch rail top at (0, 14, -5)."""
    nd = kit.Node("Stall")
    nd.box((0, 2.3, -3.0), (11.2, 2.3, 1.9), "wood", None, 0.18, color=BARNPLANK, plank=0.9, grain=0)
    nd.box((0, 4.75, -3.0), (11.6, 0.25, 2.3), "wood", None, 0.1, color=T["trim"], grain=0, painted=True)
    nd.box((0, 7.0, 4.5), (11.8, 7.0, 0.5), "wood", None, 0.15, color=BARNPLANK * 0.92, plank=1.0, grain=1)
    for sx in (-1, 1):
        nd.box((sx * 11.5, 5.8, 0.0), (0.5, 5.8, 4.0), "wood", None, 0.12, color=BARNPLANK * 0.95, plank=1.0, grain=1)
        nd.cyl((sx * 11.6, 0, -5.0), 0.6, 13.0, "wood", None, 10, 0.1, color=PAL["bark"], grain=1)
    nd.cyl((-12.6, 13.4, -5.0), 0.62, 25.2, "wood", rotZ(-90), 12, 0.1, color=PAL["bark"], grain=1)
    slope_tiles(nd, 26.4, (13.6, -6.0), (16.8, 5.0), -1, T["roof"], seed=2)
    nd.cyl((-13.3, 16.95, 5.0), 0.55, 26.6, "ridge", rotZ(-90), 10, 0.05, color=T["ridge"])
    for i, x in enumerate((-8.0, -3.0, 2.5, 7.5)):
        nd.box((x, 5.4, -3.0), (2.0, 0.4, 1.4), "wood", None, 0.08, color=PAL["wood"], grain=0)
        nd.hullp(kit.lumpy((0, 0, 0), (1.7, 0.45, 1.1), 20, seed=i), "flat", None, (x, 5.8, -3.0),
                 color=[kit.C(200, 170, 100), kit.C(120, 90, 60), kit.C(230, 210, 140), kit.C(160, 120, 70)][i], cell=0.3)
    for i, x in enumerate((-9.6, -8.0, 8.4, 9.9)):
        sack(nd, (x, 0.85, -6.3), 1.0, seed=20 + i)
    nd.box((0, 17.9, 4.3), (4.6, 1.6, 0.3), "wood", None, 0.15, color=T["trim"], grain=0, painted=True)
    sack(nd, (0, 18.6, 3.6), 2.0, seed=7)
    return nd


def pile(T):
    """A pyramid of seed sacks on a pallet (the price flag stays a code part)."""
    nd = kit.Node("Pile")
    nd.box((0, 0.3, 0), (6.4, 0.3, 6.4), "wood", None, 0.05, color=PAL["wood"], plank=1.1, grain=0)
    rng = np.random.default_rng(6)
    for lvl, n in enumerate((3, 2, 1)):
        for i in range(n):
            for j in range(n):
                x = (i - (n - 1) / 2) * 3.6 + rng.uniform(-0.2, 0.2)
                z = (j - (n - 1) / 2) * 3.6 + rng.uniform(-0.2, 0.2)
                sack(nd, (x, 1.5 + lvl * 2.4, z), 1.6, seed=int(rng.integers(999)), color=SACK * rng.uniform(0.94, 1.04))
    return nd


def hay_bale(T):
    nd = kit.Node("HayBale")
    nd.cyl((0, 0, -1.6), 1.9, 3.2, "thatch", rotX(90), 14, 0.35, color=PAL["straw"], axis=2, course=0.6)
    nd.box((1.0, 0.75, 3.2), (1.6, 0.75, 1.0), "thatch", None, 0.15, color=PAL["straw"] * 0.96, axis=0, course=0.5)
    nd.box((1.0, 2.25, 3.2), (1.6, 0.75, 1.0), "thatch", rotY(8), 0.15, color=PAL["straw"] * 1.02, axis=0, course=0.5)
    return nd


def hay_cart(T):
    nd = kit.Node("HayCart")
    nd.box((0, 2.4, 0), (2.4, 0.2, 4.0), "wood", None, 0.06, color=PAL["wood"], plank=0.6, grain=2)
    for sx in (-1, 1):
        nd.box((sx * 2.4, 3.2, 0), (0.15, 0.8, 4.0), "wood", None, 0.04, color=PAL["wood"], grain=2)
        nd.cyl((sx * 2.65, 1.8, 0.0), 1.8, 0.35, "wood", rotZ(90 * sx), 12, 0.05, color=PAL["bark"])
        nd.seg((sx * 1.2, 2.5, -4.0), (sx * 0.8, 2.0, -8.0), 0.25, "wood", bevel=0.0, color=PAL["bark"])
    nd.hullp(kit.lumpy((0, 0, 0), (2.5, 1.6, 4.0), 40, seed=3), "thatch", None, (0, 3.6, 0), color=PAL["straw"], axis=2, course=0.6)
    return nd


def beehives(T):
    nd = kit.Node("Beehives")
    nd.box((0, 1.1, 0), (3.4, 0.2, 0.9), "wood", None, 0.05, color=PAL["wood"], grain=0)
    for sx in (-1, 1):
        nd.box((sx * 2.8, 0.5, 0), (0.25, 0.5, 0.7), "wood", None, 0.04, color=PAL["bark"])
    for k, x in enumerate((-2.0, 0.0, 2.0)):
        prof = [(0, 0), (0.95, 0), (1.0, 0.5), (0.92, 1.1), (0.7, 1.6), (0.35, 1.9), (0, 2.0)]
        nd.lathe(prof, 10, "thatch", None, (x, 1.3, 0), color=PAL["straw"] * (0.95 + 0.04 * k), axis=0, course=0.35)
        nd.box((x, 1.5, -0.93), (0.3, 0.18, 0.1), "flat", None, 0.0, color=kit.C(50, 34, 30), edges=False)
    return nd


def pumpkins(T):
    nd = kit.Node("Pumpkins")
    rng = np.random.default_rng(9)
    for k, (x, z, s) in enumerate(((0, 0, 1.2), (1.9, 0.6, 0.9), (-1.6, 0.9, 1.0), (0.5, 2.0, 0.8), (-0.4, -1.6, 0.75))):
        p = kit.lathe_vf([(0, 0), (0.9, 0.1), (1.15, 0.7), (0.95, 1.25), (0.2, 1.4), (0, 1.4)], 10)
        v = p[0] * s
        nd.add(v, p[1], "flat", None, (x, 0, z), 50.0, color=kit.C(240, 140, 40) * rng.uniform(0.92, 1.05))
        nd.cyl((x, 1.35 * s, z), 0.15 * s, 0.5 * s, "wood", None, 5, 0.0, color=kit.C(90, 110, 50))
    A.flower_mound(nd, (0, 0.2, 0), (2.8, 0.35, 2.4), [kit.C(250, 220, 90)], seed=4, leaf=kit.C(80, 150, 60))
    return nd


def scarecrow(T):
    """A little field scarecrow: post, cross bar, sack head, straw hat, patched shirt."""
    nd = kit.Node("LittleScarecrow")
    nd.cyl((0, 0, 0), 0.2, 6.0, "wood", None, 6, 0.0, color=PAL["bark"], grain=1)
    nd.cyl((-2.4, 4.2, 0), 0.15, 4.8, "wood", rotZ(-90), 6, 0.0, color=PAL["bark"], grain=1)
    nd.hullp(kit.lumpy((0, 0, 0), (1.1, 1.4, 0.6), 22, seed=2), "cloth", None, (0, 3.6, 0), color=T["roof"], color2=PAL["cream"],
             axis=1, stripe=0.6)
    for sx in (-1, 1):
        nd.hullp(kit.lumpy((0, 0, 0), (1.1, 0.4, 0.4), 14, seed=3 + sx), "cloth", None, (sx * 1.6, 4.2, 0), color=T["roof"],
                 color2=PAL["cream"], axis=0, stripe=0.6)
        nd.hullp(kit.lumpy((0, 0, 0), (0.35, 0.5, 0.35), 10, seed=7 + sx), "thatch", None, (sx * 2.7, 4.0, 0), color=PAL["straw"])
    nd.ball((0, 5.6, 0), 0.75, "flat", color=SACK)
    nd.cyl((0, 6.1, 0), 1.3, 0.15, "thatch", None, 12, 0.0, color=PAL["straw"])
    nd.cyl((0, 6.2, 0), 0.6, 0.7, "thatch", None, 10, 0.1, color=PAL["straw"])
    for sx in (-1, 1):
        nd.ball((sx * 0.28, 5.75, -0.66), 0.1, "flat", seg=6, rings=3, color=PAL["ink"])
    return nd


def pump(T):
    """A cast-iron water pump on a stone trough."""
    nd = kit.Node("Pump")
    nd.box((0, 0.9, -1.6), (2.4, 0.9, 1.1), "stone", None, 0.2, color=FIELD, course=0.6, block=1.0)
    nd.box((0, 1.75, -1.6), (2.0, 0.08, 0.75), "flat", None, 0.0, color=kit.C(60, 100, 140), edges=False)
    nd.lathe([(0, 0), (0.6, 0), (0.45, 0.4), (0.4, 4.4), (0.55, 4.7), (0.3, 5.1), (0, 5.2)], 10, "metal", None, (0, 0, 0.6),
             color=PAL["iron"])
    nd.seg((0, 3.4, 0.4), (0, 3.0, -0.8), 0.3, "metal", color=PAL["iron"], bevel=0.0)
    nd.seg((0, 4.6, 0.8), (0.0, 5.4, 2.6), 0.22, "metal", color=PAL["iron"], bevel=0.0)
    nd.ball((0, 5.4, 2.6), 0.28, "metal", color=PAL["iron"])
    return nd


def rail_fence(T):
    """Post-and-rail farm fence, 8 studs along x."""
    nd = kit.Node("RailFence")
    for sx in (-1, 1):
        nd.box((sx * 3.9, 1.5, 0), (0.28, 1.5, 0.28), "wood", None, 0.08, color=PAL["wood"] * 0.85, grain=1)
    for y in (1.1, 2.3):
        nd.seg((-4.0, y, 0.0), (4.0, y + 0.08, 0.0), (0.32, 0.22), "wood", bevel=0.04, color=PAL["wood"] * 0.95)
    return nd


def plaza(T, r=66.0):
    """The farmyard square: big rounded flagstones in warm fieldstone, a packed-earth ring, a fieldstone kerb."""
    nd = kit.Node("Plaza")
    seg = 48
    rings = [0.0, 10, 22, 36, 50, r - 1.2]
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        prof = [(r0, 0.0), (r0, 0.5), (r1, 0.5), (r1, 0.0), (r0, 0.0)] if r0 > 0 else [(0, 0.5), (r1, 0.5), (r1, 0.0), (0, 0.0)]
        nd.lathe(prof, seg, "cobble", None, (0, 0, 0), color=kit.C(196, 174, 136) * (1.0 if k % 2 == 0 else 0.95), cell=2.1, angle=60,
                 edges=False)
    nd.lathe([(r - 1.2, 0.0), (r - 1.2, 0.8), (r - 0.9, 1.0), (r - 0.1, 1.0), (r, 0.8), (r, 0.0), (r - 1.2, 0.0)], seg, "stone", None,
             (0, 0, 0), color=FIELD, course=1.0, block=1.6, angle=50)
    return nd
