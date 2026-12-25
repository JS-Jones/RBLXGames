"""Crumbsby clutter and street pieces (style.md v2): lamp post, barrel, bench, well, planter, handcart, bread rack,
flour sacks, milk churn, firewood, crate stack, picket fence (8 studs), hedge (10 studs), Safe Roof pole, bunting
(one 113.9-stud span between two poles of a r 220 ring, pole tops at y 30), the cobble plaza (r 66) and a lane."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotX, rotY, rotZ
from market import crate, loaf


def lamp(T):
    nd = kit.Node("Lamp")
    nd.lathe([(0, 0), (0.9, 0), (0.9, 0.5), (0.5, 0.8), (0.35, 1.2), (0.3, 9.0), (0.45, 9.3), (0, 9.3)], 10, "metal", None,
             (0, 0, 0), color=PAL["iron"])
    nd.seg((0, 9.0, 0), (0, 9.0, -1.6), 0.22, "metal", color=PAL["iron"], bevel=0.0)
    c = np.array([0, 8.2, -1.6])
    nd.lathe([(0, 0.0), (0.5, 0.0), (0.62, 0.15), (0.62, 1.2), (0.85, 1.35), (0.3, 1.9), (0, 2.0)], 8, "metal", None, c - [0, 0.6, 0],
             color=PAL["iron"])
    nd.cyl(c - [0, 0.45, 0], 0.5, 1.05, "glass", None, 8, 0.0, color=kit.C(255, 226, 150), half=np.array([0.5, 0.5, 0.5]), edges=False)
    return nd


def barrel(T):
    nd = kit.Node("Barrel")
    prof = [(0, 0), (1.15, 0), (1.35, 0.8), (1.45, 1.6), (1.35, 2.4), (1.15, 3.2), (0, 3.2)]
    nd.lathe(prof, 14, "wood", None, (0, 0, 0), color=PAL["wood"] * 0.9, plank=0.0, grain=1, half=np.array([1, 2, 1]))
    for y, r in ((0.45, 1.27), (1.6, 1.48), (2.75, 1.27)):
        nd.cyl((0, y - 0.12, 0), r, 0.24, "metal", None, 14, 0.03, color=PAL["iron"])
    return nd


def bench(T):
    nd = kit.Node("Bench")
    for k in range(3):
        nd.box((0, 1.65, -0.5 + k * 0.5), (2.9, 0.12, 0.22), "wood", None, 0.05, color=PAL["wood"], grain=0)
    for k in range(2):
        nd.box((0, 2.4 + k * 0.55, 0.62), (2.9, 0.2, 0.08), "wood", rotX(-12), 0.04, color=PAL["wood"], grain=0)
    for sx in (-1, 1):
        nd.box((sx * 2.4, 0.8, 0), (0.15, 0.8, 0.7), "metal", None, 0.04, color=PAL["iron"])
        nd.box((sx * 2.4, 2.3, 0.6), (0.12, 0.9, 0.1), "metal", rotX(-12), 0.03, color=PAL["iron"])
    return nd


def well(T):
    nd = kit.Node("Well")
    nd.lathe([(0, 0), (4.0, 0), (4.0, 3.0), (4.2, 3.2), (4.2, 3.6), (3.2, 3.6), (3.2, 0.5), (0, 0.5)], 20, "stone", None, (0, 0, 0),
             color=PAL["honey"], course=0.9, block=1.4, angle=50)
    nd.cyl((0, 0.55, 0), 3.15, 0.3, "flat", None, 16, 0.0, color=kit.C(40, 70, 110))
    for sx in (-1, 1):
        nd.box((sx * 3.7, 6.0, 0), (0.4, 3.0, 0.4), "wood", None, 0.1, color=PAL["bark"], grain=1)
    nd.cyl((-3.9, 7.8, 0), 0.45, 7.8, "wood", rotZ(-90), 8, 0.05, color=PAL["wood"], grain=1)
    nd.lathe([(0, 0), (0.7, 0), (0.85, 1.2), (0, 1.2)], 8, "wood", None, (0.6, 5.0, 0), color=PAL["wood"], grain=1)
    A.gable_roof(nd, 7.6, 2.6, 9.0, 38, o=0.6, og=0.4, R=rotY(90), color=T["roof"], ridge=T["ridge"], seed=8)
    return nd


def planter(T):
    nd = kit.Node("Planter")
    nd.box((0, 0.9, 0), (2.4, 0.9, 1.0), "wood", None, 0.15, color=PAL["bark"], plank=0.45, grain=0)
    A.flower_mound(nd, (0, 1.8, 0), (2.2, 0.9, 0.9), T["flowers"], seed=4)
    return nd


def handcart(T):
    nd = kit.Node("Handcart")
    nd.box((0, 2.6, 0), (2.0, 0.18, 3.0), "wood", None, 0.06, color=PAL["wood"], plank=0.5, grain=2)
    for sx in (-1, 1):
        nd.box((sx * 2.0, 3.3, 0), (0.12, 0.7, 3.0), "wood", None, 0.04, color=PAL["wood"], grain=2)
        nd.seg((sx * 1.4, 2.7, -3.0), (sx * 1.1, 3.4, -6.2), 0.22, "wood", color=PAL["bark"], bevel=0.0)
        nd.cyl((sx * 2.25, 1.6, 0.8), 1.6, 0.3, "wood", rotZ(90 * sx), 14, 0.05, color=PAL["bark"])
        nd.cyl((sx * 2.4, 1.6, 0.8), 0.4, 0.3, "metal", rotZ(90 * sx), 8, 0.03, color=PAL["iron"])
    for sz in (-1, 1):
        nd.box((0, 3.3, sz * 3.0), (2.0, 0.7, 0.12), "wood", None, 0.04, color=PAL["wood"], grain=0)
    nd.box((0, 1.3, -2.6), (0.15, 1.3, 0.15), "wood", None, 0.0, color=PAL["bark"])
    for k in range(5):
        loaf(nd, (-1.0 + (k % 3) * 1.0, 3.25 + 0.4 * (k // 3), -1.6 + k * 0.7), 0.8, rotY(60 + k * 25), seed=k + 30)
    for k in range(2):
        nd.hullp(kit.lumpy((0, 0, 0), (0.8, 1.0, 0.7), 26, seed=40 + k), "flat", None, (-0.8 + k * 1.6, 3.6, 1.8), color=PAL["sack"])
    return nd


def bread_rack(T):
    nd = kit.Node("BreadRack")
    for sx in (-1, 1):
        nd.box((sx * 2.2, 2.0, 0), (0.15, 2.0, 0.9), "wood", None, 0.04, color=PAL["bark"], grain=1)
    for k, y in enumerate((0.9, 2.1, 3.3)):
        nd.box((0, y, 0), (2.2, 0.1, 0.9), "wood", rotX(-10), 0.03, color=PAL["wood"], grain=0)
        for j in range(3):
            loaf(nd, (-1.3 + j * 1.3, y + 0.35, 0), 0.62, rotY(90 + j * 8), seed=k * 3 + j)
    nd.lathe([(0, 0), (1.0, 0), (1.3, 0.9), (0, 0.9)], 12, "wood", None, (3.6, 0, -0.4), color=PAL["straw"], grain=1)
    for j in range(2):
        loaf(nd, (3.4 + j * 0.5, 1.0, -0.4), 0.55, rotY(20 + j * 70), seed=50 + j)
    return nd


def sacks(T):
    nd = kit.Node("Sacks")
    for k, (x, z, s) in enumerate(((0, 0, 1.0), (1.6, 0.3, 0.9), (0.7, 1.3, 0.95), (0.8, 0.5, 0.85))):
        y = 1.0 * s if k < 3 else 2.4
        nd.hullp(kit.lumpy((0, 0, 0), (0.95 * s, 1.1 * s, 0.75 * s), 30, seed=60 + k), "flat", None, (x, y, z), color=PAL["sack"])
        nd.cyl((x, y + 1.0 * s, z), 0.3 * s, 0.45 * s, "flat", None, 6, 0.05, color=PAL["sack"] * 0.85)
    return nd


def churn(T):
    nd = kit.Node("Churn")
    nd.lathe([(0, 0), (0.9, 0), (0.95, 0.2), (0.95, 2.0), (0.55, 2.6), (0.5, 3.0), (0.62, 3.1), (0.62, 3.35), (0, 3.4)], 12,
             "metal", None, (0, 0, 0), color=kit.C(190, 196, 206))
    return nd


def firewood(T):
    nd = kit.Node("Firewood")
    rng = np.random.default_rng(3)
    for row in range(3):
        for i in range(5 - row):
            x = (i - (4 - row) / 2) * 0.9
            nd.cyl((x, 0.45 + row * 0.78, -1.5), 0.42 + rng.uniform(-0.05, 0.05), 3.0, "wood", rotX(90), 7, 0.04,
                   color=PAL["wood"] * rng.uniform(0.85, 1.05), grain=1)
    return nd


def crate_stack(T):
    nd = kit.Node("CrateStack")
    crate(nd, (0, 1.0, 0), 2.6, seed=1)
    crate(nd, (2.8, 1.0, 0.3), 2.6, PAL["crate"] * 0.92, rotY(8), seed=2)
    crate(nd, (1.3, 3.0, 0.1), 2.6, PAL["crate"] * 1.03, rotY(-10), seed=3)
    for k in range(3):
        loaf(nd, (0.6 + k * 0.7, 4.3, 0.1), 0.55, rotY(80 + k * 15), seed=70 + k)
    return nd


def fence(T):
    """Picket fence segment: 8 studs along x, centred."""
    nd = kit.Node("Fence")
    for sx in (-1, 1):
        nd.box((sx * 3.9, 1.6, 0), (0.25, 1.6, 0.25), "wood", None, 0.06, color=PAL["white"] * 0.97, painted=True, grain=1)
    for y in (1.0, 2.3):
        nd.box((0, y, 0.25), (4.0, 0.12, 0.07), "wood", None, 0.0, color=PAL["white"] * 0.95, grain=0)
    for k in range(10):
        x = -3.4 + k * 0.76
        h = 2.9 + 0.12 * np.sin(k * 1.7)
        nd.hullp([[x - 0.25, 0.1, 0.33], [x + 0.25, 0.1, 0.33], [x - 0.25, h, 0.33], [x + 0.25, h, 0.33], [x, h + 0.35, 0.33],
                  [x - 0.25, 0.1, 0.45], [x + 0.25, 0.1, 0.45], [x - 0.25, h, 0.45], [x + 0.25, h, 0.45], [x, h + 0.35, 0.45]],
                 "wood", color=PAL["white"], grain=1)
    return nd


def hedge(T):
    """Lumpy hedge segment: 10 studs along x, 3.6 tall."""
    nd = kit.Node("Hedge")
    for k in range(4):
        x = -3.8 + k * 2.55
        nd.hullp(kit.lumpy((0, 0, 0), (1.9, 1.9, 1.5), 60, seed=80 + k), "leaf", None, (x, 1.75 + 0.15 * (k % 2), 0),
                 color=PAL["hedge"], flowers=[PAL["white"], PAL["cheese"]] if k % 2 == 0 else None, dot=0.6, cell=0.45)
    return nd


def safe_pole(T):
    nd = kit.Node("SafePole")
    nd.lathe([(0, 0), (1.1, 0), (1.1, 0.6), (0.75, 0.9), (0.62, 1.2), (0.55, 29.0), (0.7, 29.3), (0, 29.4)], 10, "wood", None,
             (0, 0, 0), color=PAL["bark"], grain=1, half=np.array([0.6, 15, 0.6]))
    nd.ball((0, 30.4, 0), 1.3, "flat", color=T["roof"])
    nd.box((0, 27.5, -1.4), (0.08, 1.2, 1.3), "cloth", None, 0.0, color=T["roof"], color2=PAL["cream"], axis=2, stripe=0.9)
    return nd


def bunting(T, span=113.9, sag=7.0, flags=22):
    """One sagging rope of pennants from (-span/2, 0, 0) to (span/2, 0, 0) (local; ends at the pole tops)."""
    nd = kit.Node("Bunting")
    xs = np.linspace(-span / 2, span / 2, 13)
    ys = -sag * (1 - (2 * xs / span) ** 2)
    for i in range(len(xs) - 1):
        nd.seg((xs[i], ys[i], 0), (xs[i + 1], ys[i + 1], 0), 0.18, "flat", bevel=0.0, color=PAL["cream"] * 0.9)
    for k in range(flags):
        t = (k + 0.5) / flags
        x = -span / 2 + span * t
        y = -sag * (1 - (2 * x / span) ** 2)
        col = T["roof"] if k % 2 == 0 else PAL["cream"]
        nd.hullp([[x - 1.3, y, -0.06], [x + 1.3, y, -0.06], [x, y - 3.0, -0.06], [x - 1.3, y, 0.06], [x + 1.3, y, 0.06], [x, y - 3.0, 0.06]],
                 "flat", color=col)
    return nd


COBBLE = kit.C(188, 160, 126)      # v3: darker, warmer than PAL["cobble"] (decision 35)


def plaza(T, r=66.0, well_r=0.0):
    """Cobble plaza disc (top y 0.5 at the rim): a ring pattern, a worn path, a honey-stone kerb."""
    nd = kit.Node("Plaza")
    seg = 48
    rings = [0.0, 6, 14, 24, 36, 48, 58, r - 1.2]
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        nd.lathe([(r0, 0.0), (r0, 0.5), (r1, 0.5), (r1, 0.0), (r0, 0.0)] if r0 > 0 else [(0, 0.5), (r1, 0.5), (r1, 0.0), (0, 0.0)], seg, "cobble",
                 None, (0, 0, 0), color=COBBLE * (1.0 if k % 2 == 0 else 0.95), cell=1.25, angle=60, edges=False)
    nd.lathe([(r - 1.2, 0.0), (r - 1.2, 0.75), (r - 0.9, 0.95), (r - 0.1, 0.95), (r, 0.75), (r, 0.0), (r - 1.2, 0.0)], seg, "stone", None, (0, 0, 0),
             color=PAL["honey"], course=0.95, block=2.2, angle=50)
    for k in range(1, 6):
        rr = rings[k]
        nd.lathe([(rr - 0.35, 0.3), (rr - 0.35, 0.52), (rr + 0.35, 0.52), (rr + 0.35, 0.3), (rr - 0.35, 0.3)], seg, "stone", None, (0, 0, 0),
                 color=PAL["honey"] * 0.95, course=0.7, block=1.2, angle=60, edges=False)
    return nd


def lane(T, length=151.0, w=14.0):
    """A packed-earth lane with grass verges and low kerbs, along -z from 0 (local), top y 0.4."""
    nd = kit.Node("Lane")
    nd.box((0, 0.2, -length / 2), (w / 2 + 2.5, 0.2, length / 2), "earth", None, 0.0, color=kit.C(178, 138, 92), edges=False)
    return nd


def veg_plot(T, w=9.0, d=5.0, seed=0):
    """A raised vegetable bed: plank edging, dark tilled soil, rows of cabbages and carrot tops, a stick label."""
    nd = kit.Node("VegPlot")
    for sx in (-1, 1):
        nd.box((sx * (w / 2), 0.45, 0), (0.22, 0.45, d / 2 + 0.22), "wood", None, 0.05, color=PAL["wood"] * 0.85, grain=2)
    for sz in (-1, 1):
        nd.box((0, 0.45, sz * (d / 2)), (w / 2, 0.45, 0.22), "wood", None, 0.05, color=PAL["wood"] * 0.85, grain=0)
    nd.box((0, 0.55, 0), (w / 2 - 0.1, 0.32, d / 2 - 0.1), "flat", None, 0.12, color=kit.C(96, 66, 44), cell=0.6)
    rng = np.random.default_rng(seed + 90)
    rows = 3
    for r in range(rows):
        z = (r - (rows - 1) / 2) * (d / rows)
        kind = (r + seed) % 3
        n = int(w // 1.6)
        for i in range(n):
            x = (i - (n - 1) / 2) * 1.6 + rng.uniform(-0.15, 0.15)
            if kind == 0:     # cabbage
                nd.hullp(kit.lumpy((0, 0, 0), (0.62, 0.5, 0.62), 18, seed=int(rng.integers(999))), "leaf", None, (x, 1.1, z),
                         color=kit.C(110, 170, 80), cell=0.3)
            elif kind == 1:   # carrot tops
                nd.hullp(kit.lumpy((0, 0, 0), (0.35, 0.6, 0.35), 14, seed=int(rng.integers(999))), "leaf", None, (x, 1.3, z),
                         color=kit.C(70, 150, 60), cell=0.25)
            else:             # lettuce, lower and lighter
                nd.hullp(kit.lumpy((0, 0, 0), (0.55, 0.35, 0.55), 16, seed=int(rng.integers(999))), "leaf", None, (x, 1.0, z),
                         color=kit.C(150, 200, 90), cell=0.3)
    nd.box((w / 2 - 0.6, 1.4, -d / 2 + 0.4), (0.06, 0.8, 0.06), "wood", None, 0.0, color=PAL["wood"])
    nd.box((w / 2 - 0.6, 2.1, -d / 2 + 0.36), (0.45, 0.3, 0.05), "wood", None, 0.0, color=PAL["white"], painted=True)
    return nd


def flower_bed(T, w=8.0, seed=0):
    """A border of flowers in a low stone edge (fronts of houses, along paths)."""
    nd = kit.Node("FlowerBed")
    n = 7
    for i in range(n):
        x = (i - (n - 1) / 2) * (w / n)
        nd.hullp(kit.lumpy((0, 0, 0), (0.55, 0.3, 0.4), 22, seed=i), "stone", None, (x, 0.18, -0.95),
                 color=PAL["drystone"], course=0.5, block=0.9)
    for k in range(3):
        x = (k - 1) * (w / 3)
        A.flower_mound(nd, (x, 0.35, 0), (w / 6 + 0.3, 0.75 + 0.15 * (k % 2), 0.85), T["flowers"][k:] + T["flowers"][:k],
                       seed=seed + k)
    return nd


def tufts(T, seed=0):
    """A clump of grass tufts and two daisies (close-up ground detail, scattered by the plan)."""
    nd = kit.Node("Tufts")
    rng = np.random.default_rng(seed + 7)
    for k in range(4):
        cx, cz = rng.uniform(-1.4, 1.4), rng.uniform(-1.4, 1.4)
        for b in range(5):
            a = 2 * np.pi * b / 5 + rng.uniform(-0.3, 0.3)
            h = rng.uniform(0.6, 1.1)
            lean = 0.35 + rng.uniform(0, 0.25)
            dx, dz = np.cos(a), np.sin(a)
            px, pz = -dz * 0.12, dx * 0.12
            base = np.array([cx + dx * 0.1, 0, cz + dz * 0.1])
            tip = base + np.array([dx * lean, h, dz * lean])
            pts = [base + [px, 0, pz], base - [px, 0, pz], base + [dx * 0.06, 0, dz * 0.06], tip]
            nd.hullp(np.array(pts), "leaf", None, (0, 0, 0), color=kit.C(96, 168, 66) * rng.uniform(0.85, 1.1), cell=0.3)
    for k in range(2):
        x, z = rng.uniform(-1.2, 1.2), rng.uniform(-1.2, 1.2)
        nd.ball((x, 0.32, z), 0.22, "flat", seg=6, rings=3, scale=(1, 0.5, 1), color=PAL["white"])
        nd.ball((x, 0.42, z), 0.09, "flat", seg=4, rings=2, color=PAL["cheese"])
    return nd


def bell_swing2(T):
    """The brass bell on its timber headstock (pivot = the headstock axle at (0, 2.9, 0) above the bell centre; the
    node origin stays at the bell centre so it places where the old BellSwing did). Code swings it about the axle."""
    nd = kit.Node("BellSwing")
    nd.lathe([(0, 2.4), (0.6, 2.4), (1.1, 2.0), (1.5, 0.6), (1.9, -1.0), (2.6, -1.9), (2.6, -2.25), (2.2, -2.25), (1.6, -1.6),
              (0, -1.6)], 20, "metal", None, (0, 0, 0), color=PAL["brass"], angle=35)
    nd.lathe([(2.0, -1.2), (2.25, -1.2), (2.25, -0.9), (2.0, -0.9)], 20, "metal", None, (0, 0, 0), color=PAL["brass"] * 0.8)
    nd.box((0, 2.9, 0), (1.1, 0.5, 0.75), "wood", None, 0.12, color=PAL["bark"], grain=0)
    for sx in (-1, 1):
        nd.box((sx * 0.75, 2.2, 0), (0.12, 0.6, 0.55), "metal", None, 0.03, color=PAL["iron"])
    nd.cyl((-1.9, 2.9, 0), 0.22, 3.8, "metal", rotZ(-90), 8, 0.03, color=PAL["iron"])
    nd.cyl((0, -2.0, 0), 0.12, 2.6, "metal", None, 6, 0.0, color=PAL["iron"])
    nd.ball((0, -2.15, 0), 0.5, "metal", color=PAL["iron"])
    return nd
