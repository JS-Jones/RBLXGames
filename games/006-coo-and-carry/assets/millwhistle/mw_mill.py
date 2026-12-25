"""The Windmill (Millwhistle landmark, style.md: a fat tower with a giant turning X of sails). Nodes: Tower, Stage,
Cap, Sails. Origin = tower base centre, front (-Z) faces the plaza: Barnaby's window is a dark 6 x 7 recess whose
sill top sits 40 up in a stone window bay on the front (bay face at z = -15.2; Layout Recipients.Barnaby). The tower
tapers r 17.5 -> 13.75 (r 15 at y 40). The sails turn on the BACK (+Z) so they never sweep across Barnaby's
window: Sails is authored around its hub (origin), in the XY plane, and code places it at (0, 66, 16.8) and spins it
about local Z."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotX, rotY, rotZ
from mw_shapes import FIELD, LAVD, PLANK, slope_tiles

HUB = (0.0, 66.0, 16.8)


def r_at(y):
    return 17.5 - y * 0.0625


def tower(T):
    nd = kit.Node("Tower")
    nd.cyl((0, 0, 0), 18.6, 1.2, "stone", None, 24, 0.2, color=PAL["drystone"], course=0.6, block=1.6)
    # fieldstone lower tower (0 - 22), whitewashed shingled upper tower (22 - 60)
    prof = [(0, 1.2), (r_at(1.2), 1.2), (r_at(22), 22.0), (0, 22.0)]
    nd.lathe(prof, 24, "stone", None, (0, 0, 0), color=FIELD, course=1.0, block=1.6, half=np.array([17, 11, 17]))
    rows = 13
    for k in range(rows):
        y0, y1 = 22.0 + 38.0 * k / rows, 22.0 + 38.0 * (k + 1) / rows
        nd.lathe([(0, y0), (r_at(y0) + 0.35, y0 - 0.2), (r_at(y1) + 0.12, y1), (0, y1)], 24, "tile", None, (0, 0, 0),
                 color=PLANK * (0.98 + 0.03 * (k % 2)), row=k, half=np.array([15, 1.5, 15]), tile=1.3, edges=False)
    nd.cyl((0, 21.6, 0), r_at(21.6) + 0.5, 0.8, "wood", None, 24, 0.1, color=PAL["bark"], grain=0)
    # door, windows up the tower
    A.doorway(nd, (0, 1.2, -r_at(1.2) + 0.25), (0, 0, -1.0), 4.4, 7.4, color=T["doors"][0], surround=PAL["drystone"])
    for y, a in ((12.0, 140), (30.0, 60), (30.0, -150), (48.0, 120), (12.0, -110)):
        rad = np.radians(a)
        n = np.array([np.sin(rad), 0, -np.cos(rad)])
        A.win(nd, n * (r_at(y) - 0.1) + [0, y, 0], n, 2.0, 2.8, mull=(0, 1), shutter=T["shutter"], sill="wood", sill_col=PAL["white"])
    # Barnaby's window bay: a stone box out to z = -15.2 with the 6 x 7 dark recess (sill top y 40)
    nd.box((0, 43.0, -13.9), (4.6, 5.8, 1.3), "stone", None, 0.2, color=FIELD * 1.05, course=0.9, block=1.3)
    nd.box((0, 43.5, -15.22), (3.0, 3.5, 0.05), "flat", None, 0.0, color=kit.C(40, 36, 52), edges=False)
    for sx in (-1, 1):
        nd.box((sx * 3.45, 43.6, -15.35), (0.45, 4.1, 0.2), "wood", None, 0.05, color=PAL["white"], grain=1)
    nd.box((0, 47.9, -15.4), (3.9, 0.4, 0.25), "wood", None, 0.05, color=PAL["white"], grain=0)
    nd.hullp([[-4.8, 48.8, -12.6], [4.8, 48.8, -12.6], [-4.8, 48.8, -16.2], [4.8, 48.8, -16.2], [-5.0, 50.2, -12.6], [5.0, 50.2, -12.6]],
             "tile", color=T["roof"], half=np.array([4.8, 0.6, 1.8]), row=0, side=0)
    nd.cyl((0, 59.4, 0), 14.4, 0.9, "wood", None, 24, 0.1, color=PAL["bark"], grain=0)
    return nd


def stage(T):
    """The reefing stage: a timber balcony ring round the tower at y 22 on brackets, with a railing."""
    nd = kit.Node("Stage")
    ri, ro = r_at(22) + 0.2, r_at(22) + 3.6
    nd.lathe([(ri, 22.0), (ro, 22.0), (ro, 22.5), (ri, 22.5), (ri, 22.0)], 24, "wood", None, (0, 0, 0), color=PAL["wood"], grain=0,
             plank=0.7, half=np.array([ro, 0.25, ro]))
    nd.lathe([(ro - 0.25, 25.3), (ro + 0.05, 25.3), (ro + 0.05, 25.7), (ro - 0.25, 25.7), (ro - 0.25, 25.3)], 24, "wood", None, (0, 0, 0),
             color=PAL["white"], grain=0)
    for k in range(16):
        a = 2 * np.pi * k / 16
        d = np.array([np.sin(a), 0, np.cos(a)])
        nd.seg(d * (ro - 0.1) + [0, 22.5, 0], d * (ro - 0.1) + [0, 25.4, 0], 0.22, "wood", bevel=0.0, color=PAL["white"])
        nd.seg(d * (ri - 0.3) + [0, 19.6, 0], d * (ro - 0.4) + [0, 22.0, 0], 0.3, "wood", bevel=0.0, color=PAL["bark"])
    return nd


def cap(T):
    """A boat-shaped cap (tiled, lavender) on a curb, with a windshaft housing out the back and a brass finial."""
    nd = kit.Node("Cap")
    nd.cyl((0, 60.2, 0), 14.6, 0.8, "wood", None, 24, 0.1, color=LAVD, grain=0, painted=True)
    rows = 8
    for k in range(rows):
        a0, a1 = np.pi / 2 * k / rows, np.pi / 2 * (k + 1) / rows
        r0, r1 = 15.2 * np.cos(a0) ** 0.8, 15.2 * np.cos(a1) ** 0.8 + (0.3 if k < rows - 1 else 0.0)
        y0, y1 = 61.0 + 11.0 * np.sin(a0), 61.0 + 11.0 * np.sin(a1)
        nd.lathe([(0, y0), (r0 + 0.3, y0 - 0.3), (r1, y1), (0, y1)], 24, "tile", None, (0, 0, 0), color=T["roof"] * (1 - 0.03 * (k % 2)),
                 row=k, half=np.array([15, 5, 15]), tile=1.1, edges=False)
    nd.cyl((0, 71.6, 0), 0.6, 2.4, "metal", None, 8, 0.05, color=PAL["brass"])
    nd.ball((0, 74.6, 0), 0.9, "metal", color=PAL["brass"])
    # windshaft housing pointing back to the hub
    nd.box((0, 66.0, 13.0), (2.6, 2.6, 3.4), "wood", None, 0.3, color=PAL["white"], plank=0.6, grain=2, painted=True)
    slope_tiles(nd, 6.6, (68.4, 16.2), (69.8, 10.5), 1, T["roof"], R=rotY(90), seed=4)
    # a little tail of lavender ridge tiles on the front of the cap (the windshaft is at the back)
    nd.box((0, 62.2, -14.2), (2.2, 1.2, 1.4), "wood", None, 0.2, color=PAL["white"], plank=0.5, grain=0, painted=True)
    return nd


def sails(T):
    """Four lattice sails round the hub (origin), in the XY plane facing -Z: stocks, whips, cross bars and cloth
    panels (white with a lavender stripe). Sail tips at radius 32."""
    nd = kit.Node("Sails")
    nd.cyl((0, 0, -2.4), 2.0, 3.0, "metal", rotX(90), 12, 0.3, color=PAL["iron"])
    nd.ball((0, 0, -2.6), 1.4, "metal", color=PAL["brass"])
    for k in range(4):
        R = rotZ(45 + 90 * k)
        nd.box(R @ np.array([0, 16.5, 0]), (0.6, 16.0, 0.6), "wood", R, 0.1, color=PAL["bark"], grain=1)
        for sx in (-1, 1):
            x = sx * 2.6 + (1.0 if sx > 0 else 0)
            nd.box(R @ np.array([x * 0.0 + sx * 2.9, 18.6, 0.3]), (0.22, 13.4, 0.22), "wood", R, 0.0, color=PAL["white"], grain=1)
        for j in range(8):
            y = 6.4 + j * 3.3
            nd.box(R @ np.array([0, y, 0.3]), (3.2, 0.16, 0.18), "wood", R, 0.0, color=PAL["white"], grain=0)
        nd.box(R @ np.array([0, 18.6, 0.55]), (2.8, 13.0, 0.08), "cloth", R, 0.0, color=PAL["cream"], color2=T["roof"], axis=0,
               stripe=1.85)
    return nd


NODES = {"Tower": tower, "Stage": stage, "Cap": cap, "Sails": sails}
