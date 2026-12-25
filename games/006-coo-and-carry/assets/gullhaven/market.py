"""Gullhaven market set: the fish stall (tin canopy, ice trays of fish, carved fish sign, perch pole), the fish pile,
the Post Chute with a coin dinghy, the Post Board on mooring piles, the ship's bell gallows + bell. Functional heights
match Layout.Template: stall perch top (0, 14, -5), chute rim top (0, 14, 0), board ridge top (0, 13, 0), bell centre
(0, 11, 0) (BellSwing is authored round the bell centre; its axle is 2.9 above, as Dress.ringBell expects)."""
import numpy as np

import common as G
import kit
from kit import PAL, rotX, rotY, rotZ

ICE = kit.C(214, 234, 242)


def crate(nd, c, s=1.0, color=None, R=None, seed=0):
    color = G.FISH if color is None else color
    R = np.eye(3) if R is None else R
    nd.box(c, (s / 2, s * 0.38, s / 2), "wood", R, 0.08 * s, color=color, plank=0.25 * s, grain=0, seed=seed)
    nd.box(np.asarray(c), (s / 2 + 0.02 * s, s * 0.06, s / 2 + 0.02 * s), "wood", R, 0.02 * s, color=PAL["bark"], grain=0)


def fish_sign(nd, c, s, R=None):
    """The carved wooden fish sign: a flat chunky fish (painted teal-blue) with a cream belly stripe."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    c = np.asarray(c, float)
    out = [(1.0, 0.0), (0.7, 0.42), (0.1, 0.55), (-0.6, 0.3), (-0.85, 0.0), (-0.6, -0.3), (0.1, -0.55), (0.7, -0.42)]
    pts = [[x * s, y * s, z] for (x, y) in out for z in (-0.3, 0.3)]
    nd.hullp(np.array(pts) @ R.T + c, "wood", color=G.FISH, painted=True, grain=0)
    tail = [[-0.8, 0, 0], [-1.35, 0.5, 0], [-1.35, -0.5, 0]]
    nd.hullp(np.array([[x * s, y * s, z] for (x, y, _) in tail for z in (-0.25, 0.25)]) @ R.T + c, "wood", color=G.FISH * 0.85, painted=True)
    nd.ball(c + R @ np.array([0.62 * s, 0.12 * s, -0.32]), 0.16 * s, "flat", seg=8, rings=4, scale=(1, 1, 0.4), color=PAL["white"])
    nd.ball(c + R @ np.array([0.64 * s, 0.12 * s, -0.4]), 0.08 * s, "flat", seg=6, rings=3, scale=(1, 1, 0.5), color=PAL["ink"])
    nd.box(c + R @ np.array([0.0, -0.18 * s, -0.31]), (0.55 * s, 0.07 * s, 0.03), "flat", R, 0.0, color=PAL["cream"])


def stall(T):
    nd = kit.Node("Stall")
    wood = PAL["wood"]
    # counter: white-painted plank front, slate top, ice trays heaped with fish
    nd.box((0, 2.2, -3.0), (11.0, 2.2, 1.9), "wood", None, 0.18, color=PAL["white"], painted=True, plank=0.7, grain=0)
    nd.box((0, 0.35, -3.0), (11.2, 0.35, 2.0), "stone", None, 0.08, color=PAL["granite"], course=0.7, block=1.8)
    nd.box((0, 4.6, -3.0), (11.4, 0.22, 2.2), "stone", None, 0.08, color=PAL["granite"] * 0.75, course=4.4, block=2.6)
    for k, x in enumerate((-7.2, 0.0, 7.2)):
        nd.box((x, 5.05, -3.0), (3.3, 0.28, 1.7), "wood", None, 0.06, color=PAL["white"], painted=True, grain=0)
        nd.hullp(kit.lumpy((0, 0, 0), (3.0, 0.4, 1.45), 30, seed=40 + k), "flat", None, (x, 5.3, -3.0), color=ICE, cell=0.25)
        for j in range(3):
            G.fish(nd, (x - 1.6 + j * 1.6, 5.75 + 0.12 * (j % 2), -3.0 + 0.5 * ((j + k) % 2) - 0.25), 0.75,
                   rotY(90 + (j - 1) * 14) @ rotZ(8 * (j - 1)), seed=k * 5 + j)
    # back wall, side posts with knee braces, tin canopy rising to the back
    nd.box((0, 7.0, 4.5), (11.6, 7.0, 0.45), "wood", None, 0.15, color=wood * 0.9, plank=1.0, grain=1)
    for sx in (-1, 1):
        nd.box((sx * 11.3, 5.6, 0.2), (0.45, 5.6, 4.0), "wood", None, 0.12, color=wood * 0.95, plank=1.0, grain=1)
        nd.cyl((sx * 11.6, 0, -5.0), 0.6, 13.0, "wood", None, 10, 0.1, color=PAL["seateald"], painted=True, grain=1)
        G.rope_seg(nd, (sx * 11.6, 1.2, -5.0), (sx * 11.6, 2.6, -5.0), 0.78)
        nd.seg((sx * 11.6, 10.2, -5.0), (sx * 11.6, 12.9, -2.2), (0.45, 0.45), "wood", color=PAL["bark"], bevel=0.05)
    G.tin_roof(nd, 24.4, 0.01, 13.15, 16, o=10.0, og=0.6, t=(0, 0, 4.9), sides=(-1,), barge=False, cap=False, seed=6, color=T["roof"])
    # the perch pole (top at y 14.02 above (0, -5)), buoys on the ends, a net swag under it
    nd.cyl((-12.6, 13.4, -5.0), 0.62, 25.2, "wood", rotZ(-90), 12, 0.1, color=T["roof"], painted=True, grain=1)
    for sx in (-1, 1):
        G.buoy(nd, (sx * 13.2, 12.6, -5.0), 0.7, PAL["white"], band=T["roof"])
    for k in range(4):
        x0, x1 = -10.5 + k * 5.25, -10.5 + (k + 1) * 5.25
        pts = []
        for z in (-5.35, -5.2):
            pts += [[x0, 12.75, z], [x1, 12.75, z], [(x0 + x1) / 2, 11.5, z], [x0 + 0.9, 12.1, z], [x1 - 0.9, 12.1, z]]
        nd.hullp(np.array(pts), "net", color=PAL["net"] * 1.25, gap=PAL["seateald"] * 0.7, mesh=0.45)
    # hanging brass scale, the carved fish sign on the roof, a barrel of ice and a stack of fish crates at the side
    G.rope_seg(nd, (-5.0, 12.9, -2.6), (-5.0, 10.6, -2.6), 0.06)
    nd.cyl((-5.0, 9.6, -2.6), 0.75, 1.0, "metal", None, 12, 0.08, color=PAL["brass"])
    nd.lathe([(0, 0), (1.3, 0), (1.4, 0.25), (0, 0.25)], 12, "metal", None, (-5.0, 8.4, -2.6), color=PAL["brass"] * 0.9)
    fish_sign(nd, (0, 17.4, 4.2), 3.0)
    for sx in (-1, 1):
        nd.box((sx * 2.4, 15.6, 4.6), (0.22, 1.3, 0.22), "metal", None, 0.03, color=PAL["iron"])
    nd.lathe([(0, 0), (1.25, 0), (1.45, 1.2), (1.25, 2.4), (0, 2.4)], 12, "wood", None, (9.0, 0, -7.0), color=PAL["wood"], grain=1)
    nd.hullp(kit.lumpy((0, 0, 0), (1.2, 0.4, 1.2), 20, seed=9), "flat", None, (9.0, 2.45, -7.0), color=ICE)
    G.fish(nd, (9.0, 2.9, -7.0), 0.6, rotY(30) @ rotZ(40), seed=31)
    for i, (x, y) in enumerate(((-9.4, 0.0), (-7.4, 0.0), (-8.4, 1.55))):
        crate(nd, (x, y + 0.76, -7.0), 2.0, seed=i)
        if y == 0:
            G.fish(nd, (x, 1.5, -7.0), 0.55, rotY(80), seed=50 + i)
    return nd


def pile(T):
    """Fish-crate pyramid (3 + 2 + 1) topped by a giant fish on a bed of ice; the price flag stays a code part."""
    nd = kit.Node("Pile")
    rng = np.random.default_rng(4)
    s = 3.6
    for n, lvl in ((3, 0), (2, 1), (1, 2)):
        for i in range(n):
            for j in range(n):
                x = (i - (n - 1) / 2) * (s + 0.15)
                z = (j - (n - 1) / 2) * (s + 0.15)
                crate(nd, (x, lvl * s * 0.76 + s * 0.38, z), s, G.FISH * (0.95 + 0.08 * rng.random()), rotY(rng.uniform(-6, 6)),
                      seed=int(rng.integers(99)))
    top = 3 * s * 0.76
    nd.hullp(kit.lumpy((0, 0, 0), (1.9, 0.35, 1.9), 24, seed=3), "flat", None, (0, top + 0.1, 0), color=ICE)
    G.fish(nd, (0, top + 1.3, 0), 2.3, rotY(30) @ rotZ(12), seed=8)
    return nd


def chute(T):
    nd = kit.Node("Chute")
    brass = PAL["brass"]
    nd.cyl((0, 0, 1.6), 0.9, 9.6, "wood", None, 8, 0.1, color=PAL["seateald"], painted=True, grain=1)
    for y in (1.0, 6.5):
        G.rope_seg(nd, (0, y, 1.6), (0, y + 1.1, 1.6), 1.05)
    nd.lathe([(1.4, 0.0), (1.7, 0.0), (1.7, 0.5), (1.4, 0.5)], 16, "flat", rotX(90), (0, 4.4, 2.6), color=PAL["white"])
    nd.lathe([(0.9, 8.6), (1.4, 9.2), (3.6, 12.2), (4.1, 13.4), (4.1, 14.0), (3.6, 14.0), (3.1, 13.0), (1.0, 9.8), (0.9, 9.8)],
             20, "metal", None, (0, 0, 0), color=brass, angle=35)
    for k in range(10):
        a = 2 * np.pi * k / 10
        nd.ball((np.cos(a) * 4.15, 13.0, np.sin(a) * 4.15), 0.18, "metal", seg=6, rings=4, color=brass * 0.85)
    a, b = np.array([0, 9.4, -0.6]), np.array([0, 4.4, -7.6])
    d = (b - a) / np.linalg.norm(b - a)
    R = np.stack([np.cross(d, [1.0, 0, 0]), d, [1.0, 0, 0]], 1)
    R[:, 0] = np.cross(R[:, 1], R[:, 2])
    nd.cyl(a, 1.1, np.linalg.norm(b - a), "metal", R, 12, 0.1, color=brass * 0.95)
    for t in (0.25, 0.75):
        nd.cyl(a + (b - a) * t - d * 0.2, 1.3, 0.4, "metal", R, 12, 0.05, color=brass * 0.8)
    # the coin dinghy on chocks: a little teal-and-white rowing boat heaped with coins
    hull = []
    for x, w, y0 in ((-4.0, 0.3, 2.6), (-3.0, 1.9, 1.4), (0.0, 2.6, 1.0), (3.0, 2.0, 1.3), (3.8, 1.2, 1.9)):
        for sz in (-1, 1):
            hull += [[sz * w, 4.2, -9.4 + x], [sz * w * 0.55, y0, -9.4 + x]]
    nd.hullp(np.array(hull), "wood", color=PAL["seateal"], painted=True, grain=2, plank=0.45)
    nd.lathe([(2.5, 4.05), (2.75, 4.05), (2.75, 4.4), (2.5, 4.4)], 20, "wood", np.diag([1.0, 1, 1.6]), (0, 0, -9.4), color=PAL["white"],
             painted=True)
    nd.hullp(kit.lumpy((0, 0, 0), (2.2, 0.9, 3.0), 40, seed=9), "flat", None, (0, 4.2, -9.4), color=PAL["coingold"], cell=0.4)
    for z in (-12.0, -6.8):
        nd.box((0, 0.6, z), (2.0, 0.6, 0.5), "wood", None, 0.1, color=PAL["bark"], grain=0)
    return nd


def board(T):
    nd = kit.Node("Board")
    for sx in (-1, 1):
        nd.cyl((sx * 5.3, 0, 0.4), 0.7, 11.7, "wood", None, 10, 0.12, color=PAL["wood"] * 0.85, grain=1)
        G.rope_seg(nd, (sx * 5.3, 1.0, 0.4), (sx * 5.3, 2.3, 0.4), 0.85)
    nd.box((0, 6.2, 0), (5.0, 3.3, 0.35), "wood", None, 0.15, color=PAL["wood"], plank=0.8, grain=0)
    nd.box((0, 6.2, 0.05), (5.3, 3.6, 0.25), "wood", None, 0.12, color=PAL["seateald"], painted=True, grain=0)
    for y0, y1, x0, x1 in ((2.4, 2.4, -5.3, 5.3), (9.85, 9.85, -5.3, 5.3)):
        G.rope_seg(nd, (x0, y0, -0.42), (x1, y1, -0.42), 0.16)
    for sx in (-1, 1):
        G.rope_seg(nd, (sx * 5.3, 2.4, -0.42), (sx * 5.3, 9.85, -0.42), 0.16)
    nd.box((0, 10.4, -0.1), (5.5, 0.85, 0.45), "wood", None, 0.12, color=PAL["postblue"], painted=True, grain=0)
    G.tin_roof(nd, 11.0, 1.3, 11.7, 32, o=0.6, og=0.5, t=(0, 0, 0.2), color=T["roof"], seed=2, barge=False)
    for k in range(4):
        nd.ball((-4.2 + k * 2.8, 4.1, -0.45), 0.22, "metal", seg=6, rings=4, color=PAL["brass"])
    # a ship's lantern on a bracket at the right post
    nd.seg((5.3, 10.6, 0.4), (7.0, 10.6, 0.4), (0.25, 0.25), "metal", color=PAL["iron"], bevel=0.03)
    nd.box((7.0, 9.4, 0.4), (0.5, 0.75, 0.5), "glass", None, 0.0, color=kit.C(255, 228, 150), edges=False)
    nd.lathe([(0, 0), (0.7, 0), (0.75, 0.2), (0.4, 0.7), (0.15, 0.9), (0, 0.9)], 8, "metal", None, (7.0, 10.15, 0.4), color=PAL["iron"])
    nd.box((7.0, 8.55, 0.4), (0.65, 0.12, 0.65), "metal", None, 0.03, color=PAL["iron"])
    return nd


def bell_frame(T):
    nd = kit.Node("BellFrame")
    for sx in (-1, 1):
        nd.box((sx * 3.6, 7.0, 0), (0.7, 7.0, 0.7), "wood", None, 0.15, color=PAL["wood"] * 0.8, grain=1)
        nd.hullp([[sx * 2.9, 13.4, -0.6], [sx * 2.9, 13.4, 0.6], [sx * 1.8, 13.4, -0.6], [sx * 1.8, 13.4, 0.6], [sx * 2.9, 12.0, -0.6],
                  [sx * 2.9, 12.0, 0.6]], "wood", color=PAL["bark"], grain=1)
        nd.box((sx * 3.6, 0.4, 0), (1.3, 0.4, 1.3), "stone", None, 0.12, color=PAL["granite"], course=0.8, block=1.3)
        G.rope_seg(nd, (sx * 3.6, 2.0, 0), (sx * 3.6, 3.0, 0), 0.82)
    nd.box((0, 14.2, 0), (4.8, 0.75, 0.95), "wood", None, 0.15, color=PAL["bark"], grain=0)
    G.tin_roof(nd, 9.0, 1.1, 14.9, 35, o=0.5, og=0.4, color=T["roof"], seed=4)
    nd.box((0, 1.2, -1.6), (1.6, 0.5, 0.5), "metal", None, 0.1, color=PAL["iron"])
    return nd


def bell_swing(T):
    """A ship's bell round its centre (0, 0, 0) = Template (0, 11, 0); crown + iron headstock up to the axle 2.9."""
    nd = kit.Node("BellSwing")
    nd.lathe([(0, 2.2), (0.9, 2.2), (1.4, 1.9), (1.55, 0.8), (1.65, -0.8), (2.1, -1.7), (2.2, -2.0), (1.8, -2.0), (1.3, -1.5), (0, -1.5)],
             18, "metal", None, (0, 0, 0), color=PAL["brass"], angle=35)
    for y in (1.6, -1.2):
        nd.lathe([(1.5 + 0.1 * (y < 0), y - 0.12), (1.68 + 0.25 * (y < 0), y - 0.12), (1.68 + 0.25 * (y < 0), y + 0.12),
                  (1.5 + 0.1 * (y < 0), y + 0.12)], 18, "metal", None, (0, 0, 0), color=PAL["brass"] * 0.85)
    nd.box((0, 2.55, 0), (0.45, 0.4, 0.3), "metal", None, 0.06, color=PAL["iron"])
    nd.cyl((-1.2, 2.9, 0), 0.28, 2.4, "metal", rotZ(-90), 8, 0.05, color=PAL["iron"])
    nd.ball((0, -2.1, 0), 0.45, "metal", color=PAL["iron"])
    G.rope_seg(nd, (0, -2.4, 0), (0, -4.6, 0), 0.14)
    nd.ball((0, -4.8, 0), 0.32, "flat", seg=8, rings=5, color=PAL["rope"])
    return nd


def builders(T, PROP, SMALL):
    return {
        "Stall": (lambda: stall(T), dict(res=1024, maxd=3)),
        "Pile": (lambda: pile(T), dict(res=1024, maxd=3)),
        "Chute": (lambda: chute(T), dict(res=1024, maxd=3)),
        "Board": (lambda: board(T), PROP),
        "BellFrame": (lambda: bell_frame(T), PROP),
        "BellSwing": (lambda: bell_swing(T), dict(res=256, ground=None, maxd=1.5)),
    }
