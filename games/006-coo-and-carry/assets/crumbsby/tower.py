"""The Clock Tower (Crumbsby landmark, style.md v2): nodes Base, Shaft, Belfry, Faces, HandHour, HandMinute, Spire.
Origin = base centre, front (-Z) = south = Granny Pip's window (sill top 54 up on the shaft face z = -13, opening
6 x 7 left as a dark recess: the recipient spot model sits there). Clock faces centred 78 up on the 4 faces of the
28-wide clock stage (face planes |x| or |z| = 14). Hands are authored around their pivot (origin), pointing +Y,
lying in the XY plane facing -Z; code places 4 copies per hand."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotX, rotY, rotZ

FACES4 = [(0, 0, -1.0), (1.0, 0, 0), (0, 0, 1.0), (-1.0, 0, 0)]


def base(T):
    nd = kit.Node("Base")
    nd.box((0, 1.0, 0), (15.6, 1.0, 15.6), "stone", None, 0.25, color=PAL["drystone"], course=1.0, block=2.2)
    nd.box((0, 16.0, 0), (14.0, 14.0, 14.0), "stone", None, 0.3, color=PAL["honey"], course=1.4, block=2.4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = np.array([sx * 13.6, 0, sz * 13.6])
            for k, (h, w) in enumerate(((12.0, 2.6), (8.0, 2.0), (6.0, 1.4))):
                y0 = [0, 12.0, 20.0][k]
                nd.hullp([[c[0] - w, y0, c[2] - w], [c[0] + w, y0, c[2] - w], [c[0] - w, y0, c[2] + w], [c[0] + w, y0, c[2] + w],
                          [c[0] - w * 0.8, y0 + h, c[2] - w * 0.8], [c[0] + w * 0.8, y0 + h, c[2] - w * 0.8],
                          [c[0] - w * 0.8, y0 + h, c[2] + w * 0.8], [c[0] + w * 0.8, y0 + h, c[2] + w * 0.8]], "stone",
                         color=PAL["honey"] * 1.03, course=1.0, block=2.0)
    nd.box((0, 30.2, 0), (14.6, 0.7, 14.6), "stone", None, 0.25, color=PAL["drystone"], course=1.4, block=2.6)
    A.doorway(nd, (0, 2.0, -14.0), (0, 0, -1.0), 7.0, 12.0, color=T["doors"][2], surround=PAL["drystone"])
    for n in FACES4[1:]:
        o = np.array([0, 18.0, 0]) + np.array(n) * 14.0
        A.win(nd, o, n, 3.0, 6.0, mull=(1, 2), sill_col=PAL["drystone"])
    A.win(nd, (0, 18.0, -14.0), (0, 0, -1.0), 3.0, 6.0, mull=(1, 2), sill_col=PAL["drystone"])
    A.flush(nd)
    return nd


def shaft(T):
    nd = kit.Node("Shaft")
    nd.box((0, 47.5, 0), (13.0, 16.6, 13.0), "plaster", None, 0.25, ground=30.9)
    for n in FACES4:
        R = kit.wall(n)
        o = np.array([0, 30.9, 0]) + np.array(n) * 13.0
        posts = 5 if n != FACES4[0] else 4
        braces = [(0, "x"), (3, "x")] if posts == 5 else [(0, "x"), (2, "x")]
        A.beams(nd, o, n, 26.0, 33.2, posts=posts, braces=braces, t=0.85)
        for y in (41.5, 52.0):
            nd.seg(o + R @ np.array([-13, y - 30.9, 0.12]), o + R @ np.array([13, y - 30.9, 0.12]), (0.8, 0.35), "wood",
                   up=R[:, 2], color=PAL["bark"], bevel=0.0)
        if n != FACES4[0]:
            A.win(nd, o + R @ np.array([0, 12.0, 0]), n, 3.6, 5.2, shutter=T["shutter"], mull=(1, 2), sill="wood",
                     sill_col=PAL["white"])
            A.win(nd, o + R @ np.array([0, 23.6, 0]), n, 3.2, 4.4, mull=(1, 1), sill="wood", sill_col=PAL["white"])
    # Pip's window: a dark recess 6 x 7 above y 54 with a heavy timber surround (the spot adds sill + shutters)
    z = -13.0
    A.opening(nd, (0, 54.0, z), FACES4[0], 5.2, -1.5, 9.2)
    nd.box((0, 57.5, z - 0.02), (3.0, 3.5, 0.06), "flat", None, 0.0, color=kit.C(40, 36, 52), edges=False)
    for sx in (-1, 1):
        nd.box((sx * 3.5, 57.7, z - 0.25), (0.5, 4.1, 0.3), "wood", None, 0.08, color=PAL["bark"], grain=1)
    nd.box((0, 61.6, z - 0.3), (4.1, 0.5, 0.35), "wood", None, 0.08, color=PAL["bark"], grain=0)
    nd.hullp([[-4.6, 62.1, z], [4.6, 62.1, z], [-4.6, 62.1, z - 1.6], [4.6, 62.1, z - 1.6], [-4.8, 63.0, z], [4.8, 63.0, z]],
             "tile", color=T["roof"], half=np.array([4.6, 0.5, 0.8]), row=0, side=0)
    nd.box((0, 64.4, 0), (14.3, 0.9, 14.3), "wood", None, 0.2, color=PAL["bark"], grain=0)
    for x in np.linspace(-11, 11, 6):
        for n in FACES4:
            R = kit.wall(n)
            p = np.array([0, 63.0, 0]) + np.array(n) * 13.0 + R @ np.array([x, 0, 0])
            nd.hullp([p + R @ np.array([-0.3, 0.6, 0]), p + R @ np.array([0.3, 0.6, 0]), p + R @ np.array([-0.3, 0.6, 1.2]),
                      p + R @ np.array([0.3, 0.6, 1.2]), p + R @ np.array([-0.3, -0.8, 0]), p + R @ np.array([0.3, -0.8, 0])],
                     "wood", color=PAL["bark"], grain=1)
    A.flush(nd)
    return nd


def belfry(T):
    nd = kit.Node("Belfry")
    nd.box((0, 78.0, 0), (14.0, 13.0, 14.0), "plaster", None, 0.3, color=kit.C(250, 236, 210), ground=64.0)
    A.quoins(nd, [(14, -14, 1, -1), (-14, -14, -1, -1), (14, 14, 1, 1), (-14, 14, -1, 1)], 65.3, 90.5, color=PAL["honey"], size=1.4)
    nd.box((0, 91.6, 0), (15.0, 0.6, 15.0), "stone", None, 0.2, color=PAL["drystone"], course=1.2, block=2.6)
    # the open belfry: 4 corner piers, arched louvred openings, a bell inside
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * 10.8, 96.2, sz * 10.8), (1.6, 4.0, 1.6), "stone", None, 0.2, color=PAL["honey"], course=1.0, block=1.8)
    for n in FACES4:
        R = kit.wall(n)
        o = np.array([0, 92.2, 0]) + np.array(n) * 11.0
        for k in range(6):
            nd.box(o + R @ np.array([0, 0.8 + k * 1.05, -0.4]), (9.2, 0.12, 0.6), "wood", R @ rotX(-35), 0.0, color=PAL["bark"],
                   grain=0)
        nd.lathe([(8.5, 0), (9.4, 0), (9.4, 0.9), (8.5, 0.9), (8.5, 0)], 12, "wood", R @ rotX(90), o + R @ np.array([0, 6.4, -0.6]),
                 a0=-np.pi / 2, a1=np.pi / 2, color=PAL["bark"], grain=1)
    nd.lathe([(0, 2.4), (0.6, 2.4), (1.1, 2.0), (1.5, 0.6), (1.9, -1.0), (2.6, -1.9), (2.6, -2.2), (0, -2.2)], 14, "metal", None,
             (0, 96.5, 0), color=PAL["brass"])
    nd.box((0, 100.4, 0), (11.4, 0.4, 11.4), "wood", None, 0.15, color=PAL["bark"], grain=0)
    A.flush(nd)
    return nd


def faces(T):
    nd = kit.Node("Faces")
    for n in FACES4:
        R = kit.wall(n) @ rotX(90)
        c = np.array([0, 78.0, 0]) + np.array(n) * 14.0
        nd.lathe([(0, 0), (8.8, 0), (8.8, 0.35), (0, 0.35)], 32, "flat", R, c, color=kit.C(252, 250, 242), angle=50)
        nd.lathe([(8.6, 0), (9.9, 0), (9.9, 0.7), (9.5, 1.0), (8.6, 0.8), (8.6, 0)], 32, "metal", R, c, color=PAL["brass"], angle=50)
        Rw = kit.wall(n)
        for k in range(12):
            a = 2 * np.pi * k / 12
            big = k % 3 == 0
            p = c + Rw @ np.array([np.sin(a) * 7.2, np.cos(a) * 7.2, 0.45])
            nd.ball(p, 0.75 if big else 0.42, "flat", seg=8, rings=4, scale=(1, 1, 0.5), color=PAL["ink"])
        nd.ball(c + Rw @ np.array([0, 0, 0.5]), 0.8, "metal", seg=8, rings=4, color=PAL["brass"])
    A.flush(nd)
    return nd


def hand(name, length, width):
    nd = kit.Node(name)
    w = width
    nd.hullp([[-w / 2, -1.2, 0], [w / 2, -1.2, 0], [-w * 0.35, length * 0.8, 0], [w * 0.35, length * 0.8, 0], [0, length, 0],
              [-w / 2, -1.2, -0.3], [w / 2, -1.2, -0.3], [-w * 0.35, length * 0.8, -0.3], [w * 0.35, length * 0.8, -0.3],
              [0, length, -0.3]], "metal", color=PAL["ink"] * 1.3)
    nd.hullp([[-w * 0.9, length * 0.55, -0.32], [w * 0.9, length * 0.55, -0.32], [0, length * 0.72, -0.32], [0, length * 0.4, -0.32],
              [-w * 0.9, length * 0.55, -0.05], [w * 0.9, length * 0.55, -0.05], [0, length * 0.72, -0.05], [0, length * 0.4, -0.05]],
             "metal", color=PAL["brass"])
    A.flush(nd)
    return nd


def spire(T):
    """A steep fish-scale tiled pyramid (eaves 29 wide at y 100.8, apex 121) + brass finial and a loaf weathervane."""
    nd = kit.Node("Spire")
    y0, y1, w0 = 100.8, 121.0, 15.2
    rows = 14
    for f in range(4):
        R = rotY(90 * f)
        for k in range(rows):
            t0, t1 = k / rows, (k + 1) / rows
            a0, a1 = w0 * (1 - t0) + 0.3, w0 * (1 - t1) + 0.3
            ya, yb = y0 + (y1 - y0) * t0, y0 + (y1 - y0) * t1
            lift = 0.35
            pts = []
            for d in (0.0, 0.4):
                pts += [[-a0 - d * 0.3, ya - lift * 0.4, -a0 - d], [a0 + d * 0.3, ya - lift * 0.4, -a0 - d],
                        [-a1, yb, -a1 + 0.05 - d * 0.6], [a1, yb, -a1 + 0.05 - d * 0.6]]
            nd.hullp(np.array(pts), "tile", R, (0, 0, 0), color=T["roof"] * (1.0 - 0.025 * (k % 2)), half=np.array([a0, 0.3, 0.8]),
                     row=k, side=f, tile=1.1, offset=0.5 * (k % 2), fish=True, ya=ya - 0.15, yb=yb, edges=False, angle=25)
    nd.box((0, y0 - 0.2, 0), (15.0, 0.4, 15.0), "wood", None, 0.15, color=PAL["bark"], grain=0)
    nd.cyl((0, y1 - 1.0, 0), 0.5, 6.5, "metal", None, 8, 0.05, color=PAL["brass"])
    nd.ball((0, y1 + 3.2, 0), 1.0, "metal", color=PAL["brass"])
    nd.cyl((0, y1 + 5.0, 0), 0.25, 2.0, "metal", rotX(90), 6, 0.0, color=PAL["brass"])
    nd.hullp(kit.lumpy((0, 0, 0), (2.4, 0.9, 0.35), 30, seed=12, flat_bottom=False), "metal", None, (0, y1 + 7.4, 0), color=PAL["brass"])
    A.flush(nd)
    return nd


NODES = {
    "Base": base, "Shaft": shaft, "Belfry": belfry, "Faces": faces, "Spire": spire,
    "HandHour": lambda T: hand("HandHour", 5.0, 1.1), "HandMinute": lambda T: hand("HandMinute", 7.0, 0.8),
}
