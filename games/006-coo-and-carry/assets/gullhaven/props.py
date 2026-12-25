"""Gullhaven harbour clutter and town ground pieces (origin = base centre on the ground, front -Z):
LobsterPots, NetRack, Barrels, Buoys, RopeCoil, FishRack, Crane, GullPost, Bollard, HarbourLamp, Anchor, Dinghy,
FishCrates, Bench, ShoreRocks, Marram (sea grass), Jetty (runs out along -Z from its landward end, deck top y 1.2),
SeaWall (40 long along x, sea face at z 0 facing -Z, coping top y 0.7), Steps (stone flight down the wall face to
below the sea), SafePole + Bunting (teal), Plaza (granite setts with a compass rose, r 66) and Lane (setts, 151)."""
import numpy as np

import common as G
import kit
from kit import PAL, rotX, rotY, rotZ

GULL_GREY = kit.C(170, 176, 190)
BEAK = kit.C(250, 190, 60)
SETT = kit.C(152, 148, 150)


def barrel(nd, c, R=None, s=1.0, color=None):
    R = np.eye(3) if R is None else R
    prof = [(0, 0), (1.15 * s, 0), (1.35 * s, 0.8 * s), (1.45 * s, 1.6 * s), (1.35 * s, 2.4 * s), (1.15 * s, 3.2 * s), (0, 3.2 * s)]
    nd.lathe(prof, 12, "wood", R, c, color=(PAL["wood"] * 0.9) if color is None else color, grain=1, half=np.array([1, 2, 1]))
    for y, r in ((0.45, 1.27), (1.6, 1.48), (2.75, 1.27)):
        nd.cyl(np.asarray(c) + R @ np.array([0, (y - 0.12) * s, 0]), r * s, 0.24 * s, "metal", R, 12, 0.03, color=PAL["iron"])


def pot(nd, c, R=None, s=1.0):
    """A lobster creel: wooden base, a half-round net hood on 3 hoops, rope handle."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    c = np.asarray(c, float)
    nd.box(c + R @ np.array([0, 0.12 * s, 0]), (1.3 * s, 0.12 * s, 0.9 * s), "wood", R, 0.04, color=PAL["wood"] * 0.85, grain=0, plank=0.3)
    Rh = R @ rotZ(90)
    nd.lathe([(0.85 * s, -1.25 * s), (0.85 * s, 1.25 * s)], 10, "net", Rh, c + R @ np.array([0, 0.24 * s, 0]), a0=0.0, a1=np.pi,
             color=PAL["net"] * 1.3, gap=PAL["wood"] * 0.6, mesh=0.32)
    for x in (-1.2, 0.0, 1.2):
        nd.lathe([(0.84 * s, -0.06 * s), (0.95 * s, -0.06 * s), (0.95 * s, 0.06 * s), (0.84 * s, 0.06 * s)], 10, "wood", Rh,
                 c + R @ np.array([x * s, 0.24 * s, 0]), a0=0.0, a1=np.pi, color=PAL["bark"])


def gull(nd, c, yaw=0.0, s=1.0):
    R = rotY(yaw)
    c = np.asarray(c, float)
    body = kit.lumpy((0, 0, 0), (0.55 * s, 0.5 * s, 1.0 * s), 24, seed=11, flat_bottom=False)
    nd.hullp(body @ R.T + c + [0, 0.55 * s, 0], "flat", color=PAL["white"])
    nd.ball(c + R @ np.array([0, 1.25 * s, -0.75 * s]), 0.42 * s, "flat", seg=8, rings=5, color=PAL["white"])
    for sx in (-1, 1):
        w = np.array([[sx * 0.45, 0.85, -0.5], [sx * 0.62, 0.7, 0.3], [sx * 0.4, 0.95, 1.4], [sx * 0.55, 0.45, 0.6], [sx * 0.3, 0.9, 0.0]]) * s
        nd.hullp(w @ R.T + c, "flat", color=GULL_GREY)
        nd.ball(c + R @ np.array([sx * 0.2 * s, 1.36 * s, -1.0 * s]), 0.07 * s + 0.02, "flat", seg=5, rings=3, color=PAL["ink"])
        nd.seg(c + R @ np.array([sx * 0.18 * s, 0.25 * s, 0]), c + R @ np.array([sx * 0.18 * s, 0.0, -0.1 * s]), 0.12 * s, "flat",
               color=BEAK, bevel=0.0)
    bk = np.array([[-0.12, 1.2, -1.05], [0.12, 1.2, -1.05], [0, 1.32, -1.05], [0, 1.15, -1.6], [0, 1.08, -1.2]]) * s
    nd.hullp(bk @ R.T + c, "flat", color=BEAK)


def lobster_pots(T):
    nd = kit.Node("LobsterPots")
    pot(nd, (-1.4, 0, 0), rotY(8))
    pot(nd, (1.5, 0, 0.2), rotY(-6))
    pot(nd, (0.0, 1.35, 0.1), rotY(3))
    pot(nd, (0.4, 0, -2.4), rotY(80), 0.9)
    G.buoy(nd, (2.9, 0.62, -1.8), 0.6, PAL["cheese"], band=PAL["white"])
    G.rope_curve(nd, (2.9, 0.4, -1.8), (1.2, 0.3, -2.5), 0.0, 3, 0.1)
    return nd


def net_rack(T):
    nd = kit.Node("NetRack")
    for sx in (-1, 1):
        nd.cyl((sx * 4.0, 0, 0), 0.35, 6.2, "wood", None, 8, 0.06, color=PAL["wood"] * 0.8, grain=1)
    nd.cyl((-4.4, 5.9, 0), 0.22, 8.8, "wood", rotZ(-90), 8, 0.04, color=PAL["wood"] * 0.75, grain=1)
    pts = []
    for z in (-0.12, 0.12):
        pts += [[-3.8, 5.8, z], [3.8, 5.8, z], [3.2, 0.9, z + 0.2], [-3.4, 1.4, z + 0.2], [0.0, 0.6, z + 0.25]]
    nd.hullp(np.array(pts), "net", color=PAL["net"] * 1.2, gap=kit.C(120, 140, 120), mesh=0.45)
    for k in range(7):
        x = -3.4 + k * 1.13
        nd.ball((x, 5.55, -0.3), 0.3, "flat", seg=6, rings=4, scale=(1.2, 0.8, 0.8), color=PAL["cheese"] * 0.95)
    pts = []
    for z in (0.3, 0.5):
        pts += [[-3.6, 5.7, z], [-0.6, 5.7, z], [-1.0, 2.5, z + 0.2], [-3.2, 3.0, z + 0.2]]
    nd.hullp(np.array(pts), "net", color=kit.C(176, 130, 90), gap=kit.C(110, 90, 70), mesh=0.4)
    return nd


def barrels(T):
    nd = kit.Node("Barrels")
    barrel(nd, (0, 0, 0))
    barrel(nd, (2.9, 0, 0.6), s=0.9)
    barrel(nd, (1.6, 1.25, -2.5), rotZ(90), s=0.8)
    return nd


def buoys(T):
    nd = kit.Node("Buoys")
    for (x, z, r, col, band) in ((0, 0, 0.9, PAL["white"], PAL["seateal"]), (1.6, 0.6, 0.75, PAL["cheese"], None),
                                 (0.6, -1.5, 0.7, PAL["seateal"], PAL["white"]), (-1.5, 0.9, 0.65, PAL["cheese"], PAL["white"])):
        G.buoy(nd, (x, r * 1.1, z), r, col, band)
    rope_coil(nd, (-1.0, 0, -1.6), 1.0)
    return nd


def rope_coil(nd, c, s=1.0):
    c = np.asarray(c, float)
    for k in range(3):
        r0 = (0.5 + 0.28 * k) * s
        nd.lathe([(r0, 0), (r0 + 0.26 * s, 0), (r0 + 0.26 * s, 0.26 * s), (r0, 0.26 * s), (r0, 0)], 14, "rope", None,
                 c + [0, 0.26 * s * (2 - k) * 0.5, 0], color=PAL["rope"], axis=1, lay=0.25, half=np.array([1, 0.13, 1]))


def rope_coil_node(T):
    nd = kit.Node("RopeCoil")
    rope_coil(nd, (0, 0, 0), 1.3)
    rope_coil(nd, (0, 0.4, 0), 1.0)
    G.rope_curve(nd, (1.6, 0.15, 0), (3.4, 0.15, -1.2), 0.0, 3, 0.16)
    return nd


def fish_rack(T):
    """An A-frame drying rack with two rows of fish hanging by the tail."""
    nd = kit.Node("FishRack")
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.seg((sx * 3.6, 0, sz * 1.4), (sx * 3.6, 5.2, 0), (0.32, 0.32), "wood", color=PAL["wood"] * 0.8, bevel=0.05)
    nd.cyl((-3.9, 5.0, 0), 0.18, 7.8, "wood", rotZ(-90), 8, 0.03, color=PAL["wood"] * 0.75, grain=1)
    for sz in (-0.7, 0.7):
        nd.cyl((-3.7, 3.4, sz), 0.13, 7.4, "wood", rotZ(-90), 6, 0.03, color=PAL["wood"] * 0.75, grain=1)
    rng = np.random.default_rng(5)
    for row, (y, z) in enumerate(((5.0, 0.0), (3.4, -0.7), (3.4, 0.7))):
        for k in range(4 if row == 0 else 3):
            x = -2.7 + k * (5.4 / (3 if row == 0 else 2))
            G.fish(nd, (x, y - 1.15, z), 0.6, rotZ(-90) @ rotX(rng.uniform(-10, 10)), seed=row * 7 + k,
                   color=kit.C(196, 170, 128) if k % 2 else None)
    return nd


def crane(T):
    """A wooden quay crane: granite plinth, mast, jib out to the front, winch drum, rope, hook and a net of fish."""
    nd = kit.Node("Crane")
    nd.box((0, 0.6, 0), (1.8, 0.6, 1.8), "stone", None, 0.12, color=PAL["granite"], course=0.6, block=1.2)
    nd.box((0, 7.6, 0), (0.6, 6.4, 0.6), "wood", None, 0.1, color=PAL["wood"] * 0.85, grain=1)
    nd.seg((0, 13.5, 0.4), (0, 9.4, -9.5), (0.55, 0.55), "wood", color=PAL["wood"] * 0.85, bevel=0.08)
    nd.seg((0, 4.2, -0.5), (0, 8.6, -7.4), (0.4, 0.4), "wood", color=PAL["wood"] * 0.8, bevel=0.06)
    for sx in (-1, 1):
        nd.seg((sx * 0.5, 1.2, 1.4), (sx * 0.4, 6.0, 0.5), (0.35, 0.35), "wood", color=PAL["wood"] * 0.8, bevel=0.05)
    nd.cyl((-1.0, 3.4, 0.9), 0.7, 2.0, "wood", rotZ(-90), 10, 0.08, color=PAL["bark"], grain=0)
    nd.cyl((0, 9.2, -9.4), 0.5, 0.4, "metal", rotZ(90), 8, 0.04, color=PAL["iron"])
    G.rope_seg(nd, (0, 9.2, -9.4), (0, 4.2, -9.4), 0.1)
    G.rope_seg(nd, (0, 9.4, -9.2), (0, 3.6, 0.9), 0.08)
    nd.box((0, 4.0, -9.4), (0.2, 0.3, 0.06), "metal", None, 0.03, color=PAL["iron"])
    bag = kit.lumpy((0, 0, 0), (1.3, 1.4, 1.3), 28, seed=4, flat_bottom=False)
    nd.hullp(bag + [0, 2.4, -9.4], "net", color=PAL["net"] * 1.2, gap=G.FISH * 0.8, mesh=0.4)
    return nd


def gull_post(T):
    nd = kit.Node("GullPost")
    nd.cyl((0, 0, 0), 0.75, 6.0, "wood", None, 10, 0.15, color=PAL["wood"] * 0.75, grain=1)
    G.rope_seg(nd, (0, 3.6, 0), (0, 4.4, 0), 0.9)
    nd.cyl((0, 6.0, 0), 0.82, 0.25, "metal", None, 10, 0.05, color=PAL["iron"])
    gull(nd, (0, 6.25, 0), 30, 1.0)
    return nd


def bollard(T):
    nd = kit.Node("Bollard")
    nd.lathe([(0, 0), (0.8, 0), (0.8, 0.25), (0.55, 0.4), (0.5, 1.5), (0.75, 1.8), (0.75, 2.0), (0, 2.0)], 12, "metal", None, (0, 0, 0),
             color=PAL["iron"])
    return nd


def harbour_lamp(T):
    nd = kit.Node("HarbourLamp")
    nd.lathe([(0, 0), (0.95, 0), (0.95, 0.5), (0.5, 0.8), (0.38, 1.2), (0.3, 9.2), (0.45, 9.5), (0, 9.5)], 10, "metal", None,
             (0, 0, 0), color=PAL["seateald"] * 0.7)
    c = np.array([0, 9.5, 0])
    nd.lathe([(0, 0.0), (0.55, 0.0), (0.7, 0.15), (0.7, 1.4), (0.95, 1.55), (0.35, 2.1), (0, 2.25)], 8, "metal", None, c,
             color=PAL["seateald"] * 0.7)
    nd.cyl(c + [0, 0.15, 0], 0.6, 1.2, "glass", None, 8, 0.0, color=kit.C(255, 226, 150), half=np.array([0.6, 0.6, 0.6]), edges=False)
    nd.lathe([(1.0, 0.0), (1.4, 0.0), (1.4, 0.3), (1.0, 0.3)], 12, "flat", rotX(90), (0, 5.0, -0.42), color=PAL["white"])
    return nd


def anchor(T):
    nd = kit.Node("Anchor")
    R = rotX(-18)
    nd.box(R @ np.array([0, 3.2, 0]), (0.35, 3.0, 0.35), "metal", R, 0.1, color=PAL["iron"])
    nd.box(R @ np.array([0, 5.6, 0]), (1.9, 0.3, 0.3), "metal", R, 0.1, color=PAL["iron"])
    nd.lathe([(0.8, 0.0), (1.1, 0.0), (1.1, 0.4), (0.8, 0.4)], 10, "metal", R @ rotX(90), R @ np.array([0, 6.9, -0.2]), color=PAL["iron"])
    for sx in (-1, 1):
        nd.seg(R @ np.array([0, 0.5, 0]), R @ np.array([sx * 2.2, 1.6, 0]), (0.55, 0.5), "metal", color=PAL["iron"], bevel=0.1)
        nd.hullp(np.array([[sx * 2.0, 1.4, -0.3], [sx * 2.0, 1.4, 0.3], [sx * 2.8, 2.6, 0], [sx * 1.6, 2.0, 0]]) @ R.T, "metal",
                 color=PAL["iron"])
    G.rope_curve(nd, R @ np.array([0, 6.9, -0.2]), (1.4, 0.2, -1.5), 0.6, 4, 0.14)
    return nd


def dinghy(T):
    """A little clinker rowing boat pulled up on the shingle, oars across the thwarts."""
    nd = kit.Node("Dinghy")
    hull = []
    for z, w, y0, y1 in ((-4.6, 0.15, 1.2, 2.4), (-3.6, 1.6, 0.4, 2.0), (-1.0, 2.4, 0.05, 1.8), (2.0, 2.4, 0.05, 1.8),
                         (3.8, 1.9, 0.3, 1.9), (4.4, 1.4, 0.6, 1.9)):
        for sx in (-1, 1):
            hull += [[sx * w, y1, z], [sx * w * 0.55, y0, z]]
    nd.hullp(np.array(hull), "wood", color=PAL["white"], painted=True, grain=2, plank=0.38)
    for z0, z1 in ((-3.4, -0.6), (-0.6, 2.3), (2.3, 4.2)):
        nd.box((0, 1.25, (z0 + z1) / 2), (1.9, 0.5, (z1 - z0) / 2), "wood", None, 0.05, color=PAL["wood"] * 0.8, grain=2, plank=0.5)
    nd.box((0, 1.9, -0.5), (2.2, 0.12, 0.45), "wood", None, 0.03, color=PAL["wood"], grain=0)
    nd.box((0, 1.9, 2.3), (2.2, 0.12, 0.45), "wood", None, 0.03, color=PAL["wood"], grain=0)
    for sx in (-1, 1):
        nd.seg((sx * 0.6, 2.1, -3.5), (sx * 1.4, 2.1, 4.0), (0.2, 0.2), "wood", color=PAL["wood"] * 0.9, bevel=0.03)
        nd.box((sx * 1.45, 2.12, 4.4), (0.12, 0.08, 0.6), "wood", None, 0.02, color=PAL["seateal"], painted=True)
    nd.lathe([(2.0, 1.75), (2.45, 1.75), (2.45, 2.0), (2.0, 2.0)], 16, "wood", np.diag([1.0, 1, 1.9]), (0, 0, -0.2), color=PAL["seateal"],
             painted=True)
    return nd


def fish_crates(T):
    import market as MK
    nd = kit.Node("FishCrates")
    for i, (x, y, z, a) in enumerate(((0, 0, 0, 4), (2.3, 0, 0.3, -6), (1.1, 1.55, 0.1, 10), (-0.2, 0, 2.4, 40))):
        MK.crate(nd, (x, y + 0.76, z), 2.0, None, rotY(a), seed=i)
        G.fish(nd, (x, y + 1.6, z), 0.55, rotY(70 + 30 * i), seed=60 + i)
    return nd


def bench(T):
    nd = kit.Node("Bench")
    for sx in (-1, 1):
        nd.box((sx * 2.4, 0.9, 0), (0.2, 0.9, 0.7), "metal", None, 0.05, color=PAL["seateald"] * 0.7)
        nd.box((sx * 2.4, 2.1, 0.55), (0.18, 1.2, 0.18), "metal", None, 0.04, color=PAL["seateald"] * 0.7)
    for k in range(3):
        nd.box((0, 1.75, -0.45 + k * 0.42), (2.8, 0.1, 0.18), "wood", None, 0.03, color=PAL["wood"], grain=0)
    for k in range(2):
        nd.box((0, 2.5 + k * 0.6, 0.62), (2.8, 0.18, 0.08), "wood", None, 0.03, color=PAL["wood"], grain=0)
    return nd


def shore_rocks(T):
    nd = kit.Node("ShoreRocks")
    rng = np.random.default_rng(12)
    for k, (x, z, s) in enumerate(((0, 0, 2.6), (3.4, 1.2, 1.7), (-2.8, 1.6, 1.4), (1.2, -2.6, 1.2), (-1.0, -2.2, 0.8))):
        pts = kit.lumpy((0, 0, 0), (s, s * 0.7, s * 0.9), 18, seed=k + 3)
        nd.hullp(pts + [x, s * 0.35, z], "slate", color=PAL["rock"], strata=1.1, moss=True, angle=25)
    return nd


def marram(T, seed=0):
    nd = kit.Node("Marram")
    rng = np.random.default_rng(seed + 21)
    for k in range(5):
        cx, cz = rng.uniform(-1.6, 1.6), rng.uniform(-1.6, 1.6)
        for b in range(6):
            a = 2 * np.pi * b / 6 + rng.uniform(-0.3, 0.3)
            h = rng.uniform(1.4, 2.4)
            lean = 0.5 + rng.uniform(0, 0.4)
            dx, dz = np.cos(a), np.sin(a)
            px, pz = -dz * 0.1, dx * 0.1
            base = np.array([cx + dx * 0.1, 0, cz + dz * 0.1])
            tip = base + np.array([dx * lean, h, dz * lean])
            nd.hullp(np.array([base + [px, 0, pz], base - [px, 0, pz], base + [dx * 0.05, 0, dz * 0.05], tip]), "leaf", None, (0, 0, 0),
                     color=kit.C(160, 176, 96) * rng.uniform(0.85, 1.1), cell=0.3)
    return nd


def jetty(T, length=44.0, w=7.0):
    nd = kit.Node("Jetty")
    top = 1.2
    nd.box((0, top - 0.25, -length / 2), (w / 2, 0.25, length / 2), "wood", None, 0.05, color=kit.C(160, 140, 116), grain=2, plank=0.7)
    for sx in (-1, 1):
        nd.box((sx * (w / 2 - 0.2), top - 0.75, -length / 2), (0.25, 0.3, length / 2), "wood", None, 0.04, color=PAL["wood"] * 0.7, grain=2)
    zs = np.arange(-3.0, -length, -7.0)
    for i, z in enumerate(zs):
        for sx in (-1, 1):
            nd.cyl((sx * (w / 2 + 0.2), -9.0, z), 0.5, 9.0 + top + (2.6 if sx > 0 else 0.4), "wood", None, 8, 0.1,
                   color=PAL["wood"] * 0.6, grain=1)
        if i % 2 == 0:
            nd.seg((-(w / 2 + 0.2), -5.5, z), ((w / 2 + 0.2), top - 1.0, z), (0.32, 0.32), "wood", color=PAL["wood"] * 0.55, bevel=0.04)
    for a, b in zip(zs[:-1], zs[1:]):
        G.rope_curve(nd, (w / 2 + 0.2, top + 2.2, a), (w / 2 + 0.2, top + 2.2, b), 0.6, 3, 0.12)
    ze = -length + 1.0
    nd.box((-(w / 2 + 2.5), top - 0.25, ze + 2.0), (2.5, 0.25, 3.0), "wood", None, 0.05, color=kit.C(160, 140, 116), grain=0, plank=0.7)
    for k in range(6):
        nd.box((-(w / 2 + 4.8), top - 1.0 - k * 0.9, ze - 1.1), (0.7, 0.1, 0.1), "wood", None, 0.02, color=PAL["wood"] * 0.6)
    for sx in (-1, 1):
        nd.cyl((-(w / 2 + 4.8) + sx * 0.7, -4.5, ze - 1.1), 0.12, 5.7, "wood", None, 6, 0.02, color=PAL["wood"] * 0.6)
    for z in (-10.0, -31.0):
        nd.lathe([(0, 0), (0.6, 0), (0.45, 0.3), (0.4, 1.2), (0.6, 1.45), (0, 1.5)], 10, "metal", None, (-(w / 2 - 0.9), top, z),
                 color=PAL["iron"])
    pot(nd, (1.2, top, ze + 1.5), rotY(20), 0.9)
    pot(nd, (1.4, top + 1.25, ze + 1.6), rotY(-10), 0.85)
    rope_coil(nd, (-1.3, top, -18.0), 0.9)
    gull(nd, (w / 2 + 0.2, top + 3.0 + 0.25, -24.0), -60, 0.9)
    return nd


def sea_wall(T, length=40.0):
    nd = kit.Node("SeaWall")
    nd.box((0, -4.2, 1.6), (length / 2, 4.6, 1.6), "quay", None, 0.15, color=PAL["granite"] * 0.95, wet=-1.6, course=1.3, block=2.4)
    nd.box((0, 0.45, 1.3), (length / 2 + 0.02, 0.3, 1.65), "quay", None, 0.12, color=PAL["granite"] * 1.05, course=3.3, block=2.8)
    for x in (-12.0, 12.0):
        nd.lathe([(0.55, 0), (0.75, 0), (0.75, 0.2), (0.55, 0.2)], 10, "metal", rotX(90), (x, -0.9, -0.05), color=PAL["iron"])
    for x in (-length / 2 + 4, length / 2 - 4):
        nd.lathe([(0, 0), (0.7, 0), (0.7, 0.2), (0.48, 0.35), (0.42, 1.2), (0.65, 1.45), (0, 1.55)], 10, "metal", None, (x, 0.75, 1.3),
                 color=PAL["iron"])
    return nd


def steps(T):
    """Granite steps down the sea-wall face (front -Z) from the coping (y 0.7) to below the sea (y -3.5), 4 wide."""
    nd = kit.Node("Steps")
    for k in range(7):
        y = 0.6 - k * 0.62
        z = -0.5 - k * 0.75
        nd.box((0, y - 2.5, z + (k * 0.75) / 2 - 0.0), (2.0, 2.5, (k * 0.75) / 2 + 0.45), "quay", None, 0.08, color=PAL["granite"],
               wet=-1.6, course=0.62, block=1.4)
    for sx in (-1, 1):
        nd.box((sx * 2.25, -1.8, -2.6), (0.25, 2.6, 2.8), "quay", None, 0.08, color=PAL["granite"] * 0.92, wet=-1.6, course=1.0, block=2.0)
    nd.lathe([(0, 0), (0.12, 0), (0.12, 3.8), (0, 3.8)], 6, "metal", None, (2.2, -2.9, -4.9), color=PAL["iron"])
    return nd


def safe_pole(T):
    nd = kit.Node("SafePole")
    nd.lathe([(0, 0), (1.1, 0), (1.1, 0.6), (0.75, 0.9), (0.62, 1.2), (0.55, 29.0), (0.7, 29.3), (0, 29.4)], 10, "wood", None,
             (0, 0, 0), color=PAL["wood"] * 0.75, grain=1, half=np.array([0.6, 15, 0.6]))
    G.rope_seg(nd, (0, 1.5, 0), (0, 2.6, 0), 0.75)
    G.buoy(nd, (0, 30.2, 0), 1.1, T["roof"], band=PAL["white"])
    nd.box((0, 27.3, -1.4), (0.08, 1.2, 1.3), "cloth", None, 0.0, color=T["roof"], color2=PAL["white"], axis=2, stripe=0.9)
    return nd


def bunting(T, span=113.9, sag=7.0, flags=22):
    nd = kit.Node("Bunting")
    xs = np.linspace(-span / 2, span / 2, 13)
    ys = -sag * (1 - (2 * xs / span) ** 2)
    for i in range(len(xs) - 1):
        nd.seg((xs[i], ys[i], 0), (xs[i + 1], ys[i + 1], 0), 0.2, "rope", bevel=0.0, color=PAL["rope"])
    for k in range(flags):
        x = -span / 2 + span * (k + 0.5) / flags
        y = -sag * (1 - (2 * x / span) ** 2)
        col = T["roof"] if k % 2 == 0 else PAL["white"]
        nd.hullp([[x - 1.3, y, -0.06], [x + 1.3, y, -0.06], [x, y - 3.0, -0.06], [x - 1.3, y, 0.06], [x + 1.3, y, 0.06], [x, y - 3.0, 0.06]],
                 "flat", color=col)
    return nd


def plaza(T, r=66.0):
    """Granite-sett quay square (top y 0.5): rings of setts, a teal-and-cream compass rose in the middle, a kerb."""
    nd = kit.Node("Plaza")
    seg = 40
    rings = [9.0, 16, 26, 38, 50, 59, r - 1.2]
    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        nd.lathe([(r0, 0.0), (r0, 0.5), (r1, 0.5), (r1, 0.0), (r0, 0.0)], seg, "cobble", None, (0, 0, 0),
                 color=SETT * (1.0 if k % 2 == 0 else 0.94), cell=1.4, angle=60, edges=False)
    nd.lathe([(r - 1.2, 0.0), (r - 1.2, 0.75), (r - 0.9, 0.95), (r - 0.1, 0.95), (r, 0.75), (r, 0.0), (r - 1.2, 0.0)], seg, "stone", None,
             (0, 0, 0), color=PAL["granite"], course=0.95, block=2.2, angle=50)
    for k in range(1, 6):
        rr = rings[k]
        nd.lathe([(rr - 0.35, 0.3), (rr - 0.35, 0.53), (rr + 0.35, 0.53), (rr + 0.35, 0.3), (rr - 0.35, 0.3)], seg, "stone", None, (0, 0, 0),
                 color=PAL["granite"] * 1.08, course=0.7, block=1.2, angle=60, edges=False)
    # compass rose: a cream disc, a teal ring, 8 points (long N/E/S/W teal, short cream), a brass boss
    nd.lathe([(0, 0.5), (9.0, 0.5), (9.0, 0.0), (0, 0.0)], 32, "flat", None, (0, 0, 0), color=PAL["cream"] * 0.96)
    nd.lathe([(7.6, 0.4), (8.6, 0.4), (8.6, 0.56), (7.6, 0.56), (7.6, 0.4)], 32, "flat", None, (0, 0, 0), color=PAL["seateald"])
    for i in range(8):
        a = np.radians(i * 45)
        L = 7.4 if i % 2 == 0 else 4.6
        wd = 1.5 if i % 2 == 0 else 1.0
        d = np.array([np.sin(a), 0, -np.cos(a)])
        sd = np.array([np.cos(a), 0, np.sin(a)])
        col = PAL["seateal"] if i % 2 == 0 else PAL["white"]
        for half in (-1, 1):
            pts = [d * L + [0, 0.62, 0], sd * half * wd + [0, 0.62, 0], [0, 0.62, 0], d * L + [0, 0.45, 0], sd * half * wd + [0, 0.45, 0],
                   [0, 0.45, 0]]
            nd.hullp(np.array(pts), "flat", color=col * (0.85 if half > 0 else 1.0))
    nd.cyl((0, 0.45, 0), 1.0, 0.3, "metal", None, 12, 0.08, color=PAL["brass"])
    return nd


def lane(T, length=151.0, w=14.0):
    nd = kit.Node("Lane")
    nd.box((0, 0.2, -length / 2), (w / 2 + 2.5, 0.2, length / 2), "flag", None, 0.0, color=kit.C(176, 170, 164), cell=1.5, edges=False)
    return nd


QUAY_O = np.array([1117.5, 0.0, 320.0])


def quay(T):
    """The granite quay apron round the cove (WORLD axes round QUAY_O; top y 0.45): x 1085..1150 north (z 200..300)
    and south (z 380..440) of the cove, the strip x 1085..1100 along its west side."""
    nd = kit.Node("Quay")
    for (x0, x1, z0, z1) in ((1085.0, 1150.0, 200.0, 300.0), (1085.0, 1150.0, 380.0, 440.0), (1085.0, 1100.0, 298.0, 382.0)):
        c = np.array([(x0 + x1) / 2, -0.03, (z0 + z1) / 2]) - QUAY_O
        nd.box(c, ((x1 - x0) / 2, 0.48, (z1 - z0) / 2), "quay", None, 0.2, color=SETT * 1.02, course=1.4, block=2.2)
    return nd


def builders(T, PROP, SMALL):
    return {
        "LobsterPots": (lambda: lobster_pots(T), PROP),
        "NetRack": (lambda: net_rack(T), PROP),
        "Barrels": (lambda: barrels(T), SMALL),
        "Buoys": (lambda: buoys(T), SMALL),
        "RopeCoil": (lambda: rope_coil_node(T), SMALL),
        "FishRack": (lambda: fish_rack(T), PROP),
        "Crane": (lambda: crane(T), PROP),
        "GullPost": (lambda: gull_post(T), SMALL),
        "Bollard": (lambda: bollard(T), dict(res=128, maxd=1.5)),
        "HarbourLamp": (lambda: harbour_lamp(T), SMALL),
        "Anchor": (lambda: anchor(T), SMALL),
        "Dinghy": (lambda: dinghy(T), PROP),
        "FishCrates": (lambda: fish_crates(T), SMALL),
        "Bench": (lambda: bench(T), SMALL),
        "ShoreRocks": (lambda: shore_rocks(T), SMALL),
        "Marram": (lambda: marram(T), dict(res=128, maxd=1.5, ao=0.15)),
        "Jetty": (lambda: jetty(T), dict(res=1024, maxd=3, ground=None)),
        "SeaWall": (lambda: sea_wall(T), dict(res=512, maxd=2, ground=None, lean=False, wobble=0.0)),
        "Steps": (lambda: steps(T), dict(res=256, maxd=2, ground=None, lean=False, wobble=0.0)),
        "SafePole": (lambda: safe_pole(T), SMALL),
        "Bunting": (lambda: bunting(T), dict(res=512, ground=None, ao=0.0)),
        "Plaza": (lambda: plaza(T), dict(res=2048, maxd=3, rays=4, ao=0.2, wobble=0.0, lean=False)),
        "Quay": (lambda: quay(T), dict(res=2048, maxd=2, rays=4, ao=0.15, wobble=0.0, lean=False, ground=None)),
        "Lane": (lambda: lane(T), dict(res=1024, maxd=2, rays=4, ao=0.2, wobble=0.0, lean=False)),
    }
