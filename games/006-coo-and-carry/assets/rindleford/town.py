"""Rindleford's market set, clutter and street pieces, plus builders() for build.py.
Market (fronts -Z, the side birds arrive at; Layout.Template heights: stall perch rail top (0, 14, -5), chute rim top
(0, 14, 0), board ridge top (0, 13, 0), bell centre (0, 11, 0)):
  Stall      a log market stall under a mono-pitch shingle roof, wheels and wedges on the counter, cowbells hanging
  Pile       cheese crates under a giant wheel with a wedge cut out
  Chute      a brass milk-churn hopper on a log stand, a pipe into a coin cart with cheese-wheel wheels
  Board      the Post Board: log posts, a carved board, the PostBlue header, a shingle roof
  BellFrame  a log frame under a shingle roof; BellSwing = a giant brass cowbell on a leather strap (axle 2.9 up)
Clutter: CheeseRack (ageing shelves), Churns, WheelStack, Plinth (the empty Big Wheel plinth: chalk outline, rope,
crumbs, hoof prints leading away), Sheep, AlpHorn, Fence, Lamp, Woodpile, Trough (log fountain), Basket (cable car),
CablePost, Bench (Crumbsby's), SafePole + Bunting (Rindleford's ring is r 300), Plaza (flagstone rings, r 66).
"""
import importlib.util
import os
import sys

import numpy as np

import arch as A
import kit
import houses as H
from kit import PAL, C, rotX, rotY, rotZ

_d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "crumbsby")
_spec = importlib.util.spec_from_file_location("crumbsby_market", os.path.join(_d, "market.py"))
CM = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(CM)
_mine = sys.modules.get("market")
sys.modules["market"] = CM                          # crumbsby/props.py does `from market import crate, loaf`
_spec = importlib.util.spec_from_file_location("crumbsby_props", os.path.join(_d, "props.py"))
CP = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(CP)
if _mine is not None:
    sys.modules["market"] = _mine
else:
    del sys.modules["market"]

LOG, LOG_D, STONE = H.LOG, H.LOG_D, H.STONE
CRATE = C(255, 210, 80)
CHURN = C(206, 212, 222)


def wheel(nd, c, r=1.2, h=0.9, R=None, seed=0):
    """A small cheese wheel (axis local y) at base centre c."""
    nd.cyl(c, r, h, "wheel", R, 14 if r < 2 else 20, min(0.2 * r, 0.5), y0=h / 2, rad=r, axis="y", band=max(0.25, r * 0.22))


def wedge_small(nd, c, r=1.4, h=1.0, yaw=0.0):
    a = np.radians(50)
    pts = []
    for y in (0.0, h):
        pts += [[0, y, 0]] + [[r * np.cos(t), y, r * np.sin(t)] for t in np.linspace(0, a, 5)]
    pts = np.array(pts) @ rotY(yaw).T + np.asarray(c)
    nd.hullp(pts, "wheel", y0=0.0, rad=r, axis="y", band=0.25)


def cowbell(nd, c, s=1.0, color=None):
    color = PAL["brass"] if color is None else color
    c = np.asarray(c, float)
    pts = [[x * s, y * s, z * s] for y, hw, hd in ((0.0, 0.55, 0.38), (-1.3, 0.8, 0.55)) for x in (-hw, hw) for z in (-hd, hd)]
    nd.hullp(np.array(pts) + c, "metal", color=color)
    nd.box(c + [0, 0.25 * s, 0], (0.15 * s, 0.25 * s, 0.32 * s), "wood", None, 0.03, color=PAL["leather"], grain=1)


# ------------------------------------------------------------------ market
def stall(T):
    nd = kit.Node("Stall")
    nd.box((0, 2.3, -3.0), (11.2, 2.3, 1.9), "wood", None, 0.18, color=LOG, plank=0.7, grain=0)
    nd.box((0, 4.75, -3.0), (11.6, 0.25, 2.3), "wood", None, 0.1, color=LOG_D, grain=0)
    nd.box((0, 7.6, 4.5), (11.8, 7.6, 0.5), "wood", None, 0.15, color=LOG * 0.92, plank=0.7, grain=0)
    for sx in (-1, 1):
        nd.box((sx * 11.5, 5.8, 0.0), (0.5, 5.8, 4.0), "wood", None, 0.12, color=LOG * 0.95, plank=0.7, grain=0)
        nd.cyl((sx * 11.6, 0, -5.0), 0.6, 13.0, "log", None, 10, 0.1, color=LOG_D, lr=0.6)
        nd.hullp([[sx * 11.6, 12.4, -5.0], [sx * 11.6, 12.4, -3.0], [sx * 11.6, 10.0, -5.0], [sx * 11.0, 12.4, -5.0], [sx * 11.0, 12.4, -3.0],
                  [sx * 11.0, 10.0, -5.0]], "wood", color=LOG_D, grain=1)
    # mono-pitch shingle roof rising to the back; the perch rail log along the front edge (top y 14.0)
    a = np.arctan2(3.0, 9.8)
    S = np.hypot(9.8, 3.0)
    N = 8
    Rr = rotX(-np.degrees(a))
    for k in range(N):
        t = (k + 0.5) / N
        c = np.array([0, 13.25 + 3.0 * t, -5.0 + 9.8 * t])
        nd.box(c, (12.8, 0.18, S / N * 0.62), "shingle", Rr, 0.0, color=T["roof"], row=k, side=-1, offset=0.5 * (k % 2), tile=1.15)
    nd.cyl((-12.9, 13.4, -5.0), 0.6, 25.8, "log", rotZ(-90), 12, 0.1, color=LOG_D, lr=0.6)
    A.scallop_row(nd, (-12.4, 0, -5.55), (12.4, 0, -5.55), 12.75, 9, depth=0.65, color=LOG, thick=0.22, out=(0, 0, -1.0))
    # goods: wheels and wedges on the counter, cowbells on the front beam, a big wheel sign on top
    for i, x in enumerate((-8.6, -5.0, 4.6, 8.4)):
        wheel(nd, (x, 5.0, -3.2), 1.45, 1.0, seed=i)
        if i % 2 == 0:
            wheel(nd, (x + 0.2, 6.0, -3.1), 1.3, 0.9)
    for x in (-1.6, 1.4):
        wedge_small(nd, (x, 5.0, -3.6), 1.8, 1.2, 20 + x * 40)
    for k, x in enumerate(np.linspace(-9.0, 9.0, 6)):
        nd.seg((x, 13.0, -5.0), (x, 11.4 - 0.3 * (k % 2), -5.0), 0.12, "flat", bevel=0.0, color=PAL["leather"])
        cowbell(nd, (x, 11.2 - 0.3 * (k % 2), -5.0), 0.55)
    nd.cyl((0, 16.6, 4.4), 2.6, 0.7, "wheel", rotX(90), 20, 0.2, y0=0.0, rad=2.6, axis="y", band=0.6)
    for i, x in enumerate((-9.6, 9.4)):
        wheel(nd, (x, 0, -6.6), 1.5, 1.1)
    return nd


def pile(T):
    nd = kit.Node("Pile")
    rng = np.random.default_rng(8)
    s = 3.6
    for n, lvl in ((3, 0), (2, 1)):
        for i in range(n):
            for j in range(n):
                x = (i - (n - 1) / 2) * (s + 0.15)
                z = (j - (n - 1) / 2) * (s + 0.15)
                CM.crate(nd, (x, lvl * s * 0.76 + s * 0.38, z), s, CRATE * (0.95 + 0.08 * rng.random()), rotY(rng.uniform(-6, 6)),
                         seed=int(rng.integers(99)))
    yt = 2 * s * 0.76
    nd.cyl((0, yt, 0), 3.6, 2.6, "wheel", None, 24, 0.5, y0=yt + 1.3, rad=3.6, axis="y", band=0.8)
    wedge_small(nd, (4.6, 0.0, -6.2), 3.0, 2.2, 200)
    return nd


def chute(T):
    nd = kit.Node("Chute")
    brass = PAL["brass"]
    nd.cyl((0, 0, 1.6), 0.95, 9.6, "log", None, 9, 0.1, color=LOG_D, lr=0.95)
    for sx in (-1, 1):
        nd.seg((sx * 2.6, 0, 1.6), (sx * 0.6, 6.0, 1.6), 0.45, "wood", color=LOG_D, grain=0)
    # a milk-churn hopper: neck, shoulder, a wide rolled rim (top exactly y 14.0, r 4.1), two side handles
    nd.lathe([(0.9, 8.6), (1.3, 9.0), (1.6, 9.8), (2.8, 10.3), (3.4, 11.2), (3.6, 12.6), (4.0, 13.4), (4.15, 13.8), (4.1, 14.0),
              (3.6, 14.0), (3.2, 13.2), (1.0, 9.8), (0.9, 9.8)], 20, "metal", None, (0, 0, 0), color=CHURN, angle=35)
    nd.lathe([(3.55, 12.0), (3.7, 12.0), (3.7, 12.5), (3.55, 12.5)], 20, "metal", None, (0, 0, 0), color=brass)
    for sx in (-1, 1):
        nd.seg((sx * 3.6, 12.9, 0), (sx * 4.5, 12.4, 0), 0.32, "metal", bevel=0.0, color=CHURN * 0.9)
        nd.seg((sx * 3.5, 11.2, 0), (sx * 4.5, 11.7, 0), 0.32, "metal", bevel=0.0, color=CHURN * 0.9)
        nd.seg((sx * 4.5, 12.4, 0), (sx * 4.5, 11.7, 0), 0.32, "metal", bevel=0.0, color=CHURN * 0.9)
    a, b = np.array([0, 9.4, -0.6]), np.array([0, 4.4, -7.6])
    d = (b - a) / np.linalg.norm(b - a)
    R = np.stack([np.cross(d, [1.0, 0, 0]), d, [1.0, 0, 0]], 1)
    R[:, 0] = np.cross(R[:, 1], R[:, 2])
    nd.cyl(a, 1.1, np.linalg.norm(b - a), "metal", R, 12, 0.1, color=brass * 0.95)
    for t in (0.25, 0.75):
        nd.cyl(a + (b - a) * t - d * 0.2, 1.3, 0.4, "metal", R, 12, 0.05, color=brass * 0.8)
    nd.box((0, 2.9, -9.4), (3.2, 1.5, 2.6), "wood", None, 0.15, color=LOG, plank=0.7, grain=0)
    nd.box((0, 4.45, -9.4), (3.4, 0.18, 2.8), "metal", None, 0.05, color=brass)
    nd.hullp(kit.lumpy((0, 0, 0), (2.8, 1.0, 2.2), 40, seed=9), "flat", None, (0, 4.4, -9.4), color=PAL["coingold"], cell=0.4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.cyl((sx * 3.3, 1.25, -9.4 + sz * 1.6), 1.25, 0.6, "wheel", rotZ(90), 14, 0.15, y0=0.3, rad=1.25, axis="y", band=0.3)
    return nd


def board(T):
    nd = kit.Node("Board")
    for sx in (-1, 1):
        nd.cyl((sx * 5.2, 0, 0.4), 0.6, 11.3, "log", None, 9, 0.1, color=LOG_D, lr=0.6)
        nd.hullp([[sx * 4.4, 10.4, 0.0], [sx * 4.4, 10.4, 0.8], [sx * 4.6, 8.6, 0.4], [sx * 5.0, 10.4, 0.0], [sx * 5.0, 10.4, 0.8]],
                 "wood", color=LOG_D, grain=1)
    nd.box((0, 6.2, 0), (5.0, 3.3, 0.35), "wood", None, 0.15, color=C(232, 206, 160), plank=0.8, grain=0)
    nd.box((0, 6.2, 0.05), (5.4, 3.7, 0.25), "wood", None, 0.12, color=LOG_D, grain=0)
    nd.box((0, 10.2, -0.1), (5.5, 0.9, 0.45), "wood", None, 0.12, color=PAL["postblue"], painted=True, grain=0)
    H.shingle_roof(nd, 11.0, 1.4, 11.29, 30, o=0.7, og=0.6, t=(0, 0, 0.2), color=T["roof"], ridge=T["ridge"], seed=2, stones=False)
    A.scallop_row(nd, (-5.6, 0, -1.05), (5.6, 0, -1.05), 10.95, 5, depth=0.45, color=LOG, thick=0.18, out=(0, 0, -1.0))
    for k in range(4):
        nd.ball((-4.2 + k * 2.8, 4.1, -0.45), 0.22, "metal", seg=6, rings=4, color=PAL["brass"])
    nd.box((0, 2.2, -0.7), (3.2, 0.35, 0.4), "wood", None, 0.05, color=LOG_D, grain=0)
    nd.hullp(kit.lumpy((0, 0, 0), (3.2, 0.5, 0.45), 20, seed=5), "leaf", None, (0, 2.7, -0.75), color=PAL["leaf"], flowers=T["flowers"],
             dot=0.5, cell=0.3)
    return nd


def bell_frame(T):
    nd = kit.Node("BellFrame")
    for sx in (-1, 1):
        nd.cyl((sx * 3.8, 0, 0), 0.7, 14.2, "log", None, 9, 0.1, color=LOG_D, lr=0.7)
        nd.hullp([[sx * 3.1, 13.6, -0.6], [sx * 3.1, 13.6, 0.6], [sx * 1.9, 13.6, -0.6], [sx * 1.9, 13.6, 0.6], [sx * 3.1, 12.0, -0.6],
                  [sx * 3.1, 12.0, 0.6]], "wood", color=LOG_D, grain=1)
        nd.box((sx * 3.8, 0.4, 0), (1.4, 0.4, 1.4), "stone", None, 0.12, color=STONE, course=0.8, block=1.3)
    nd.cyl((-5.0, 14.2, 0), 0.75, 10.0, "log", rotZ(-90), 10, 0.1, color=LOG_D, lr=0.75)
    H.shingle_roof(nd, 9.6, 1.4, 15.0, 30, o=0.6, og=0.5, color=T["roof"], ridge=T["ridge"], seed=4, stones=False)
    return nd


def bell_swing(T):
    """A giant brass cowbell on a leather strap; node origin = the bell centre (0, 11, 0), axle 2.9 above it."""
    nd = kit.Node("BellSwing")
    pts = [[x, y, z] for y, hw, hd in ((1.7, 1.1, 0.75), (-2.1, 1.9, 1.3)) for x in (-hw, hw) for z in (-hd, hd)]
    pts += [[x * 0.85, 1.95, z * 0.85] for x in (-1.1, 1.1) for z in (-0.75, 0.75)]
    nd.hullp(np.array(pts), "metal", color=PAL["brass"])
    nd.box((0, -1.7, 0), (2.0, 0.2, 1.4), "metal", None, 0.06, color=PAL["brass"] * 0.8)
    nd.box((0, 2.5, 0), (0.45, 0.65, 0.35), "wood", None, 0.08, color=PAL["leather"], grain=1)
    nd.cyl((-1.6, 2.9, 0), 0.3, 3.2, "log", rotZ(-90), 8, 0.03, color=LOG_D, lr=0.3)
    nd.cyl((0, -2.4, 0), 0.12, 1.4, "metal", None, 6, 0.0, color=PAL["iron"])
    nd.ball((0, -2.5, 0), 0.6, "metal", color=PAL["iron"])
    return nd


# ------------------------------------------------------------------ clutter
def cheese_rack(T):
    nd = kit.Node("CheeseRack")
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * 3.4, 2.6, sz * 0.8), (0.18, 2.6, 0.18), "wood", None, 0.04, color=LOG_D, grain=1)
    for k, y in enumerate((0.5, 2.1, 3.7)):
        nd.box((0, y, 0), (3.6, 0.12, 0.95), "wood", None, 0.03, color=LOG, plank=0.4, grain=0)
        for j in range(4 - (k == 2)):
            wheel(nd, (-2.55 + j * 1.7 + (0.4 if k == 2 else 0), y + 0.12, 0), 0.78, 0.6)
    nd.hullp([[-3.9, 5.2, -1.3], [3.9, 5.2, -1.3], [-3.9, 5.9, 0], [3.9, 5.9, 0], [-3.9, 5.2, 1.3], [3.9, 5.2, 1.3], [-3.9, 5.45, -1.3],
              [3.9, 5.45, -1.3], [-3.9, 6.15, 0], [3.9, 6.15, 0], [-3.9, 5.45, 1.3], [3.9, 5.45, 1.3]], "shingle", color=T["roof"], row=0,
             side=1, half=np.array([3.9, 0.3, 1.3]))
    return nd


def churn(nd, c, s=1.0):
    nd.lathe([(0, 0), (0.8 * s, 0), (0.85 * s, 0.2 * s), (0.85 * s, 1.8 * s), (0.55 * s, 2.3 * s), (0.4 * s, 2.5 * s), (0.5 * s, 2.7 * s),
              (0, 2.75 * s)], 12, "metal", None, c, color=CHURN)
    nd.lathe([(0.84 * s, 1.0 * s), (0.92 * s, 1.0 * s), (0.92 * s, 1.2 * s), (0.84 * s, 1.2 * s)], 12, "metal", None, c, color=PAL["brass"])


def churns(T):
    nd = kit.Node("Churns")
    for (x, z, s) in ((0, 0, 1.0), (1.6, 0.6, 0.9), (0.6, -1.5, 1.05), (-1.5, -0.8, 0.85)):
        churn(nd, (x, 0, z), s)
    nd.box((3.2, 0.5, 0.0), (0.9, 0.5, 1.6), "wood", None, 0.08, color=LOG, plank=0.5, grain=0)
    return nd


def wheel_stack(T):
    nd = kit.Node("WheelStack")
    for (x, z, n, r) in ((0, 0, 4, 1.6), (3.2, 0.8, 3, 1.5), (1.3, 3.0, 2, 1.7), (-2.6, 2.2, 1, 1.5)):
        for k in range(n):
            wheel(nd, (x + 0.12 * (k % 2), k * 1.15, z), r, 1.1)
    wedge_small(nd, (-2.6, 1.1, 2.2), 1.5, 1.0, 40)
    return nd


def plinth(T):
    """The empty Big Wheel plinth: stone drum (r 11, top y 4), a chalk outline where the wheel stood, a rope round
    four posts, crumbs, and hoof prints wandering off (did the sheep eat it?)."""
    nd = kit.Node("Plinth")
    nd.cyl((0, 0, 0), 11.0, 3.6, "stone", None, 28, 0.3, color=STONE * 1.04, course=0.9, block=1.8)
    nd.cyl((0, 3.6, 0), 11.6, 0.4, "stone", None, 28, 0.15, color=STONE * 0.92, course=0.4, block=1.6)
    nd.lathe([(7.6, 4.0), (8.6, 4.0), (8.6, 4.06), (7.6, 4.06), (7.6, 4.0)], 32, "flat", None, (0, 0, 0), color=PAL["white"])
    for k in range(4):
        a = np.radians(45 + 90 * k)
        p = np.array([np.sin(a) * 10.0, 4.0, np.cos(a) * 10.0])
        nd.cyl(p, 0.3, 3.0, "metal", None, 8, 0.05, color=PAL["brass"])
        nd.ball(p + [0, 3.1, 0], 0.4, "metal", color=PAL["brass"])
        a2 = np.radians(45 + 90 * (k + 1))
        q = np.array([np.sin(a2) * 10.0, 4.0, np.cos(a2) * 10.0])
        m = (p + q) / 2 * 0.97
        nd.seg(p + [0, 2.6, 0], m + [0, 1.6, 0], 0.22, "flat", bevel=0.0, color=C(196, 40, 52))
        nd.seg(m + [0, 1.6, 0], q + [0, 2.6, 0], 0.22, "flat", bevel=0.0, color=C(196, 40, 52))
    rng = np.random.default_rng(81)
    for k in range(14):
        a, rr = rng.uniform(0, 2 * np.pi), rng.uniform(1, 7)
        nd.hullp(kit.lumpy((0, 0, 0), (0.3, 0.2, 0.3), 8, seed=k), "wheel", None, (np.sin(a) * rr, 4.05, np.cos(a) * rr), y0=0, rad=9,
                 axis="y", band=0.0)
    for k in range(8):
        x, z = -3.0 + k * 1.6, -9.0 - k * 1.9 + (0.6 if k % 2 else 0)
        for sx in (-0.25, 0.25):
            nd.cyl((x + sx, 4.0 if k < 3 else 0.02, z if k < 3 else z - 4), 0.22, 0.06, "flat", None, 8, 0.0, color=C(90, 70, 54))
    nd.hullp(kit.lumpy((0, 0, 0), (0.5, 0.4, 0.5), 14, seed=7), "leaf", None, (np.sin(np.radians(135)) * 10.0, 6.0, np.cos(np.radians(135)) * 10.0),
             color=C(246, 242, 228), cell=0.2)
    return nd


def sheep(T):
    nd = kit.Node("Sheep")
    nd.hullp(kit.lumpy((0, 0, 0), (1.6, 1.25, 1.1), 40, seed=91, flat_bottom=False), "leaf", None, (0, 2.0, 0), color=C(248, 244, 232),
             cell=0.22, dot=0.0)
    nd.hullp(kit.lumpy((0, 0, 0), (0.55, 0.62, 0.45), 18, seed=92, flat_bottom=False), "flat", None, (-1.9, 2.6, 0), color=C(52, 44, 50))
    nd.hullp(kit.lumpy((0, 0, 0), (0.7, 0.45, 0.6), 14, seed=93, flat_bottom=False), "leaf", None, (-1.7, 3.25, 0), color=C(248, 244, 232),
             cell=0.2)
    for sz in (-1, 1):
        nd.box((-1.95, 2.95, sz * 0.55), (0.12, 0.12, 0.35), "flat", rotX(sz * 20), 0.05, color=C(52, 44, 50))
        nd.ball((-2.32, 2.75, sz * 0.22), 0.11, "flat", seg=6, rings=4, color=PAL["white"])
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.cyl((sx * 0.9, 0, sz * 0.5), 0.17, 1.4, "flat", None, 6, 0.04, color=C(52, 44, 50))
    cowbell(nd, (-1.5, 2.0, 0), 0.32)
    return nd


def alp_horn(T):
    nd = kit.Node("AlpHorn")
    pts = [np.array([-5.5 + t * 10.0, 2.4 - 1.7 * t, 0]) for t in np.linspace(0, 1, 6)]
    for k, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
        r0 = 0.22 + 0.06 * k
        nd.seg(a, b, (r0 * 2, r0 * 2), "wood", color=LOG, grain=0, bevel=0.06)
    nd.lathe([(0.5, 0), (1.25, 1.6), (1.35, 1.8), (0, 1.8)], 14, "wood", rotZ(90) @ rotY(0), (4.6, 0.95, 0), color=LOG * 1.05, grain=1)
    nd.cyl((4.6, 0, 0), 0.25, 0.9, "wood", None, 6, 0.0, color=LOG_D)
    nd.box((-5.3, 1.2, 0), (0.25, 1.2, 0.6), "wood", None, 0.04, color=LOG_D, grain=1)
    for x in (-3.0, 0.5):
        nd.box((x, 1.3 - 0.3 * (x > 0), 0.0), (0.4, 0.12, 0.4), "metal", None, 0.03, color=PAL["brass"])
    return nd


def fence(T):
    nd = kit.Node("Fence")
    for x in (-4.6, 0.0, 4.6):
        nd.cyl((x, 0, 0), 0.32, 3.4, "log", None, 7, 0.05, color=LOG_D, lr=0.32)
    for k, y in enumerate((1.2, 2.5)):
        nd.seg((-4.9, y, 0.3 * (k % 2)), (4.9, y + 0.15, 0.3 * ((k + 1) % 2)), (0.4, 0.3), "wood", color=LOG, grain=0, bevel=0.06)
    return nd


def lamp(T):
    nd = kit.Node("Lamp")
    nd.cyl((0, 0, 0), 0.45, 8.6, "log", None, 8, 0.08, color=LOG_D, lr=0.45)
    nd.box((0, 0.6, 0), (0.75, 0.6, 0.75), "stone", None, 0.1, color=STONE, course=0.6, block=1.0)
    nd.seg((0, 8.0, 0), (0, 8.0, -1.9), 0.3, "wood", color=LOG_D, grain=2, bevel=0.04)
    nd.hullp([[0, 7.0, 0], [0, 7.0, -0.3], [0, 8.0, -1.3], [0.25, 7.6, -0.4], [-0.25, 7.6, -0.4]], "wood", color=LOG_D, grain=1)
    c = np.array([0, 6.3, -1.9])
    nd.lathe([(0, 0.0), (0.5, 0.0), (0.6, 0.2), (0.6, 1.2), (0.95, 1.35), (0.25, 1.9), (0, 2.0)], 8, "metal", None, c - [0, 0.5, 0], color=PAL["iron"])
    nd.cyl(c - [0, 0.35, 0], 0.5, 1.0, "glass", None, 8, 0.0, color=C(255, 222, 150), half=np.array([0.5, 0.5, 0.5]), edges=False)
    return nd


def woodpile(T):
    nd = kit.Node("Woodpile")
    for k in range(4):
        for j in range(7 - k % 2):
            nd.cyl((-3.3 + j * 1.05 + 0.5 * (k % 2), 0.48 + k * 0.88, -1.0), 0.45, 2.2, "log", rotX(90), 7, 0.0,
                   color=LOG * (0.88 + 0.06 * ((j + k) % 3)), lr=0.45)
    for sx in (-1, 1):
        nd.box((sx * 4.0, 2.1, 0.0), (0.2, 2.1, 0.2), "wood", None, 0.04, color=LOG_D, grain=1)
    nd.hullp([[-4.6, 4.2, -2.0], [4.6, 4.2, -2.0], [-4.6, 4.8, 0.6], [4.6, 4.8, 0.6], [-4.6, 4.45, -2.0], [4.6, 4.45, -2.0], [-4.6, 5.05, 0.6],
              [4.6, 5.05, 0.6]], "shingle", color=T["roof"], row=0, side=1, half=np.array([4.6, 0.3, 1.3]))
    return nd


def trough(T):
    """A log fountain: a hollowed log trough on stones, a carved post with a brass spout, water painted inside."""
    nd = kit.Node("Trough")
    nd.lathe([(0, 0), (1.2, 0), (1.25, 7.0), (0, 7.0)], 12, "log", rotZ(-90), (-3.5, 1.6, 0), color=LOG, lr=1.2)
    nd.box((0, 2.55, 0), (3.3, 0.12, 0.85), "flat", None, 0.0, color=PAL["sea"], edges=False)
    for sx in (-1, 1):
        nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.6, 1.0), 16, seed=30 + sx), "stone", None, (sx * 2.6, 0.3, 0), color=STONE, course=2, block=2)
    nd.cyl((-3.9, 0, 0), 0.5, 5.2, "log", None, 8, 0.08, color=LOG_D, lr=0.5)
    nd.seg((-3.9, 4.2, 0), (-2.9, 4.0, 0), 0.25, "metal", bevel=0.0, color=PAL["brass"])
    nd.cyl((-2.9, 2.6, 0), 0.12, 1.4, "flat", None, 6, 0.0, color=C(190, 226, 250))
    nd.hullp(kit.lumpy((0, 0, 0), (1.0, 0.5, 1.0), 18, seed=33), "leaf", None, (-3.9, 5.4, 0), color=PAL["leaf"], flowers=T["flowers"],
             dot=0.5, cell=0.3)
    return nd


def basket(T):
    """The cable-car basket: a wicker gondola on a hanger arm with a pulley trolley (the cable stays a Beam)."""
    nd = kit.Node("Basket")
    nd.lathe([(0, 0), (1.9, 0), (2.3, 0.4), (2.5, 2.6), (2.65, 2.8), (2.35, 2.8), (2.2, 0.6), (0, 0.6)], 14, "wood", None, (0, 0, 0),
             color=C(196, 152, 96), plank=0.35, grain=1)
    nd.lathe([(2.4, 2.6), (2.75, 2.6), (2.75, 3.0), (2.4, 3.0)], 14, "wood", None, (0, 0, 0), color=LOG_D, grain=0)
    for sx in (-1, 1):
        nd.seg((sx * 2.4, 2.9, 0), (sx * 0.3, 8.4, 0), 0.24, "metal", bevel=0.0, color=PAL["iron"])
    nd.cyl((0, 8.4, -0.9), 0.75, 1.8, "metal", rotX(90), 12, 0.08, color=PAL["iron"])
    nd.box((0, 9.4, 0), (1.4, 0.3, 0.35), "metal", None, 0.05, color=PAL["iron"])
    for k in range(3):
        wheel(nd, (-0.9 + k * 0.9, 0.6, 0.3 * (k % 2)), 0.65, 0.5)
    churn(nd, (1.2, 0.6, -0.9), 0.55)
    return nd


def cable_post(T):
    nd = kit.Node("CablePost")
    for sx in (-1, 1):
        nd.seg((sx * 2.4, 0, 0), (sx * 0.5, 14.0, 0), 0.7, "wood", color=LOG_D, grain=0)
    for y in (4.0, 8.5):
        nd.seg((-2.4 + 1.9 * y / 14, y, 0), (2.4 - 1.9 * y / 14, y, 0), 0.45, "wood", color=LOG, grain=0)
    nd.box((0, 14.2, 0), (1.6, 0.4, 0.7), "wood", None, 0.08, color=LOG_D, grain=0)
    nd.cyl((0, 14.6, -0.6), 0.6, 1.2, "metal", rotX(90), 12, 0.05, color=PAL["iron"])
    nd.box((0, 0.4, 0), (3.2, 0.4, 1.2), "stone", None, 0.1, color=STONE, course=0.8, block=1.4)
    return nd


def plaza(T, lr=66.0):
    """Flagstone plaza rings (top y 0.5 at the rim): warm grey stone, a ring of cheese-yellow stones round the centre
    and the outer band, a darker stone kerb."""
    nd = kit.Node("Plaza")
    seg = 64
    rings = [(9.0, C(206, 196, 180)), (12.0, C(240, 196, 80)), (26.0, C(196, 186, 172)), (28.5, C(170, 160, 150)),
             (46.0, C(204, 194, 178)), (49.0, C(240, 196, 80)), (64.8, C(192, 182, 168))]
    edges = [0.0, 9, 12, 26, 28.5, 46, 49, r - 1.2]
    for k in range(len(edges) - 1):
        r0, r1 = edges[k], edges[k + 1]
        prof = [(r0, 0.0), (r0, 0.5), (r1, 0.5), (r1, 0.0), (r0, 0.0)] if r0 > 0 else [(0, 0.5), (r1, 0.5), (r1, 0.0), (0, 0.0)]
        nd.lathe(prof, seg, "saucer", None, (0, 0, 0), rings=rings, tile=2.6, row=2.3, angle=60, edges=False)
    nd.lathe([(r - 1.2, 0.0), (r - 1.2, 0.75), (r - 0.9, 0.95), (r - 0.1, 0.95), (r, 0.75), (r, 0.0), (r - 1.2, 0.0)], seg, "stone", None,
             (0, 0, 0), color=STONE * 0.92, course=0.95, block=1.8, angle=50)
    return nd


def builders(T):
    PROP = dict(res=512, maxd=2.5)
    SMALL = dict(res=256, maxd=2)
    HOUSE = dict(res=1024)
    return {
        "Chalet": (lambda: H.chalet(T), HOUSE),
        "Grand": (lambda: H.grand(T), HOUSE),
        "Barn": (lambda: H.barn(T), HOUSE),
        "Cellar": (lambda: H.cellar(T), dict(res=1024, maxd=4)),
        "Hall": (lambda: H.hall(T), dict(res=2048)),
        "Fennel": (lambda: H.fennel(T), HOUSE),
        "CableHut": (lambda: H.cable_hut(T), dict(res=512, maxd=3)),
        "Stall": (lambda: stall(T), dict(res=1024, maxd=3)),
        "Pile": (lambda: pile(T), dict(res=512, maxd=3)),
        "Chute": (lambda: chute(T), dict(res=512, maxd=3)),
        "Board": (lambda: board(T), PROP),
        "BellFrame": (lambda: bell_frame(T), PROP),
        "BellSwing": (lambda: bell_swing(T), dict(res=256, ground=None, maxd=1.5)),
        "CheeseRack": (lambda: cheese_rack(T), PROP),
        "Churns": (lambda: churns(T), SMALL),
        "WheelStack": (lambda: wheel_stack(T), PROP),
        "Plinth": (lambda: plinth(T), dict(res=1024, maxd=3)),
        "Sheep": (lambda: sheep(T), SMALL),
        "AlpHorn": (lambda: alp_horn(T), SMALL),
        "Fence": (lambda: fence(T), SMALL),
        "Lamp": (lambda: lamp(T), SMALL),
        "Woodpile": (lambda: woodpile(T), PROP),
        "Trough": (lambda: trough(T), PROP),
        "Basket": (lambda: basket(T), PROP),
        "CablePost": (lambda: cable_post(T), SMALL),
        "Bench": (lambda: CP.bench(T), SMALL),
        "SafePole": (lambda: CP.safe_pole(T), SMALL),
        "Bunting": (lambda: CP.bunting(T, span=155.3, sag=9.0, flags=28), dict(res=512, ground=None, ao=0.0)),
        "Plaza": (lambda: plaza(T), dict(res=2048, maxd=3, rays=4, ao=0.2, wobble=0.0, lean=False)),
    }
