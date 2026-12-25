"""The market set (style.md v2 model list): Stall, Pile, Chute, Board, BellFrame + BellSwing. Functional heights
match Layout.Template (stall perch rail top = (0, 14, -5), chute rim top = (0, 14, 0), board ridge top = (0, 13, 0),
bell centre = (0, 11, 0)); the code keeps invisible anchor parts at those points."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotX, rotY, rotZ


def crate(nd, c, s=1.0, color=None, R=None, seed=0):
    """A bevelled plank crate with dark corner irons (s = edge length)."""
    color = PAL["crate"] if color is None else color
    R = np.eye(3) if R is None else R
    nd.box(c, (s / 2, s * 0.38, s / 2), "wood", R, 0.08 * s, color=color, plank=0.25 * s, grain=0, seed=seed)
    nd.box(np.asarray(c), (s / 2 + 0.02 * s, s * 0.06, s / 2 + 0.02 * s), "wood", R, 0.02 * s, color=PAL["bark"], grain=0)


def loaf(nd, c, s=1.0, R=None, seed=0):
    nd.hullp(kit.lumpy((0, 0, 0), (1.0 * s, 0.55 * s, 0.62 * s), 30, seed=seed), "bread", R, c, color=PAL["crust"], slash=s)


def stall(T):
    nd = kit.Node("Stall")
    wood = PAL["wood"]
    # counter + back wall + sides
    nd.box((0, 2.3, -3.0), (11.2, 2.3, 1.9), "wood", None, 0.18, color=wood, plank=0.9, grain=0)
    nd.box((0, 4.75, -3.0), (11.6, 0.25, 2.3), "wood", None, 0.1, color=T["trim"], grain=0)
    nd.box((0, 7.6, 4.5), (11.8, 7.6, 0.5), "wood", None, 0.15, color=wood * 0.92, plank=1.0, grain=1)
    for sx in (-1, 1):
        nd.box((sx * 11.5, 5.8, 0.0), (0.5, 5.8, 4.0), "wood", None, 0.12, color=wood * 0.95, plank=1.0, grain=1)
        nd.cyl((sx * 11.6, 0, -5.0), 0.55, 13.0, "wood", None, 10, 0.1, color=PAL["bark"], grain=1)
    # striped awning (rising to the back), scalloped valance under the perch rail
    for k in range(8):
        x0 = -12.4 + k * 3.1
        col = T["roof"] if k % 2 == 0 else PAL["cream"]
        nd.hullp([[x0, 12.9, -5.2], [x0 + 3.1, 12.9, -5.2], [x0, 15.8, 4.6], [x0 + 3.1, 15.8, 4.6],
                  [x0, 13.25, -5.2], [x0 + 3.1, 13.25, -5.2], [x0, 16.15, 4.6], [x0 + 3.1, 16.15, 4.6]], "flat", color=col)
        nd.hullp([[x0 + 0.05, 12.95, -5.3], [x0 + 3.05, 12.95, -5.3], [x0 + 1.55, 11.3, -5.35], [x0 + 0.6, 11.8, -5.35],
                  [x0 + 2.5, 11.8, -5.35], [x0 + 0.05, 12.95, -5.45], [x0 + 3.05, 12.95, -5.45]], "flat", color=col)
    nd.cyl((-12.6, 13.4, -5.0), 0.62, 25.2, "wood", rotZ(-90), 12, 0.1, color=T["roof"], painted=True, grain=1)
    for sx in (-1, 1):
        nd.ball((sx * 12.8, 13.4, -5.0), 0.85, "metal", color=PAL["brass"])
    # goods on show: crates of loaves on the counter, sacks and a basket in front, a big loaf sign on top
    for i, x in enumerate((-8.0, -3.0, 2.5, 7.5)):
        crate(nd, (x, 5.6, -3.0), 2.2, seed=i)
        for k in range(3):
            loaf(nd, (x - 0.6 + k * 0.6, 6.5 + 0.15 * (k % 2), -3.0), 0.55, rotY(70 + k * 20), seed=i * 3 + k)
    for i, x in enumerate((-9.6, 9.4)):
        nd.hullp(kit.lumpy((0, 0, 0), (1.1, 1.4, 1.0), 30, seed=20 + i), "flat", None, (x, 1.3, -6.4), color=PAL["sack"])
    nd.box((0, 17.5, 4.3), (4.6, 1.6, 0.3), "wood", None, 0.15, color=T["trim"], grain=0)
    loaf(nd, (0, 17.7, 3.8), 3.2, rotX(90) @ rotZ(0), seed=7)
    return nd


def pile(T, good_color=None):
    """Crate pyramid (3 + 2 + 1 rows) with a giant loaf on top; the price flag stays a code part."""
    nd = kit.Node("Pile")
    col = PAL["crate"] if good_color is None else good_color
    rng = np.random.default_rng(4)
    s = 3.6
    rows = [(3, 0.0), (2, 1), (1, 2)]
    for n, lvl in rows:
        for i in range(n):
            for j in range(n):
                x = (i - (n - 1) / 2) * (s + 0.15)
                z = (j - (n - 1) / 2) * (s + 0.15)
                y = lvl * s * 0.76 + s * 0.38
                crate(nd, (x, y, z), s, col * (0.95 + 0.08 * rng.random()), rotY(rng.uniform(-6, 6)), seed=int(rng.integers(99)))
    loaf(nd, (0, 3 * s * 0.76 + 0.9, 0), 2.4, rotY(30), seed=5)
    return nd


def chute(T):
    nd = kit.Node("Chute")
    brass = PAL["brass"]
    nd.cyl((0, 0, 1.6), 0.9, 9.6, "wood", None, 8, 0.1, color=PAL["bark"], grain=1)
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
    # coin cart
    nd.box((0, 2.9, -9.4), (3.2, 1.5, 2.6), "wood", None, 0.15, color=PAL["wood"], plank=0.7, grain=0)
    nd.box((0, 4.45, -9.4), (3.4, 0.18, 2.8), "metal", None, 0.05, color=brass)
    nd.hullp(kit.lumpy((0, 0, 0), (2.8, 1.0, 2.2), 40, seed=9), "flat", None, (0, 4.4, -9.4), color=PAL["coingold"], cell=0.4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.cyl((sx * 3.4, 1.2, -9.4 + sz * 1.6), 1.2, 0.4, "wood", rotZ(90), 12, 0.08, color=PAL["bark"])
    return nd


def board(T):
    nd = kit.Node("Board")
    wood = PAL["wood"]
    for sx in (-1, 1):
        nd.box((sx * 5.2, 5.6, 0.4), (0.6, 5.6, 0.6), "wood", None, 0.15, color=PAL["bark"], grain=1)
    nd.box((0, 6.2, 0), (5.0, 3.3, 0.35), "wood", None, 0.15, color=wood, plank=0.8, grain=0)
    nd.box((0, 6.2, 0.05), (5.4, 3.7, 0.25), "wood", None, 0.12, color=PAL["bark"], grain=0)
    nd.box((0, 10.2, -0.1), (5.5, 0.9, 0.45), "wood", None, 0.12, color=PAL["postblue"], painted=True, grain=0)
    A.gable_roof(nd, 11.0, 1.3, 11.0, 32, o=0.6, og=0.5, t=(0, 0, 0.2), color=T["roof"], ridge=T["ridge"], seed=2)
    for k in range(4):
        nd.ball((-4.2 + k * 2.8, 4.1, -0.45), 0.22, "metal", seg=6, rings=4, color=PAL["brass"])
    return nd


def bell_frame(T):
    nd = kit.Node("BellFrame")
    for sx in (-1, 1):
        nd.box((sx * 3.6, 7.0, 0), (0.7, 7.0, 0.7), "wood", None, 0.15, color=PAL["bark"], grain=1)
        nd.hullp([[sx * 2.9, 13.4, -0.6], [sx * 2.9, 13.4, 0.6], [sx * 1.8, 13.4, -0.6], [sx * 1.8, 13.4, 0.6], [sx * 2.9, 12.0, -0.6],
                  [sx * 2.9, 12.0, 0.6]], "wood", color=PAL["bark"], grain=1)
        nd.box((sx * 3.6, 0.4, 0), (1.3, 0.4, 1.3), "stone", None, 0.12, color=PAL["drystone"], course=0.8, block=1.3)
    nd.box((0, 14.2, 0), (4.8, 0.75, 0.95), "wood", None, 0.15, color=PAL["bark"], grain=0)
    A.gable_roof(nd, 9.0, 1.1, 14.9, 35, o=0.5, og=0.4, t=(0, 0, 0), color=T["roof"], ridge=T["ridge"], seed=4)
    return nd


def bell_swing(T):
    """The brass bell, pivot at its hanger (code swings it): authored around (0, 0, 0) = the bell centre (0, 11, 0)."""
    nd = kit.Node("BellSwing")
    nd.lathe([(0, 2.4), (0.6, 2.4), (1.1, 2.0), (1.5, 0.6), (1.9, -1.0), (2.6, -1.9), (2.6, -2.2), (2.2, -2.2), (1.6, -1.6),
              (0, -1.6)], 18, "metal", None, (0, 0, 0), color=PAL["brass"], angle=35)
    nd.cyl((0, 2.3, 0), 0.4, 0.9, "metal", None, 8, 0.05, color=PAL["iron"])
    nd.ball((0, -2.2, 0), 0.5, "metal", color=PAL["iron"])
    return nd
