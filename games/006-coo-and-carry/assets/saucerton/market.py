"""Saucerton's market set: Stall (a tea stall: scalloped Rose/cream canopy, cups and teapots on the counter), Pile
(teacup crates under a giant cup and saucer), Chute (a teacup hopper on a fluted stand, gold pipe into a saucer
coin cart), Board (Post Board under a curved scale-tiled canopy), BellFrame (a white wrought arch under a little onion
dome) + BellSwing (the brass bell). Every front is -Z (the side birds arrive at); Layout.Template heights:
stall perch rail top (0, 14, -5), chute rim top (0, 14, 0), board ridge top (0, 13, 0), bell centre (0, 11, 0)."""
import importlib.util
import os

import numpy as np

import arch as A
import kit
from kit import PAL, rotX, rotY, rotZ

_spec = importlib.util.spec_from_file_location(
    "crumbsby_market", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "crumbsby", "market.py"))
CM = importlib.util.module_from_spec(_spec)          # Crumbsby's crate() and bell_swing() (shared pieces, unchanged)
_spec.loader.exec_module(CM)

WHITE = kit.C(252, 248, 242)
CRATE = kit.C(244, 160, 196)


def teacup(nd, c, s=1.0, color=None, R=None, saucer=True, handle=True):
    """A small teacup (+ saucer) at c (base centre), size s (cup rim radius ~0.75 s)."""
    color = WHITE if color is None else color
    R = np.eye(3) if R is None else R
    c = np.asarray(c, float)
    sg = 8 if s < 2.0 else 12
    if saucer:
        nd.lathe([(0, 0), (1.05 * s, 0), (1.2 * s, 0.14 * s), (0.9 * s, 0.16 * s), (0, 0.12 * s)], sg, "porcelain", R, c, color=color,
                 round=True)
    y0 = 0.12 * s if saucer else 0.0
    nd.lathe([(0, y0), (0.42 * s, y0), (0.5 * s, y0 + 0.12 * s), (0.72 * s, y0 + 0.55 * s), (0.8 * s, y0 + 0.82 * s), (0.7 * s, y0 + 0.82 * s),
              (0, y0 + 0.68 * s)], sg, "porcelain", R, c, color=color, round=True, band=(y0 + 0.45 * s, y0 + 0.66 * s, PAL["rose"]))
    if s >= 0.8:
        nd.cyl(c + R @ np.array([0, y0 + 0.72 * s, 0]), 0.68 * s, 0.04 * s, "flat", R, sg, 0.0, color=kit.C(170, 96, 52))
    if handle:
        hc = c + R @ np.array([0.78 * s, y0 + 0.45 * s, 0])
        nd.box(hc, (0.16 * s, 0.24 * s, 0.07 * s), "porcelain", R, 0.03 * s, color=color)


def teapot_small(nd, c, s=1.0, color=None, R=None):
    color = PAL["rose"] if color is None else color
    R = np.eye(3) if R is None else R
    c = np.asarray(c, float)
    nd.lathe([(0, 0), (0.6 * s, 0), (0.95 * s, 0.35 * s), (1.0 * s, 0.7 * s), (0.75 * s, 1.1 * s), (0.45 * s, 1.2 * s), (0.2 * s, 1.45 * s),
              (0, 1.5 * s)], 10, "porcelain", R, c, color=color, round=True, dots=(0.5 * s, 0.1 * s, WHITE))
    nd.seg(c + R @ np.array([0.8 * s, 0.5 * s, 0]), c + R @ np.array([1.55 * s, 1.15 * s, 0]), 0.22 * s, "porcelain", bevel=0.05 * s,
           color=color)
    nd.box(c + R @ np.array([-1.0 * s, 0.7 * s, 0]), (0.14 * s, 0.32 * s, 0.07 * s), "porcelain", R, 0.03 * s, color=color)


def stall(T):
    nd = kit.Node("Stall")
    wood = WHITE
    # counter (white glazed panelling with a rose band), back wall, side panels, fluted posts
    nd.box((0, 2.3, -3.0), (11.2, 2.3, 1.9), "porcelain", None, 0.2, color=wood, band=(-1.2, 0.4, PAL["rose"]))
    nd.box((0, 4.75, -3.0), (11.6, 0.25, 2.3), "wood", None, 0.1, color=PAL["gold"], grain=0)
    nd.box((0, 7.6, 4.5), (11.8, 7.6, 0.5), "wood", None, 0.15, color=kit.C(232, 214, 200), plank=1.0, grain=1)
    for sx in (-1, 1):
        nd.box((sx * 11.5, 5.8, 0.0), (0.5, 5.8, 4.0), "wood", None, 0.12, color=kit.C(236, 220, 206), plank=1.0, grain=1)
        nd.lathe([(0, 0), (0.85, 0), (0.85, 0.5), (0.55, 0.8), (0.5, 12.2), (0.75, 12.6), (0.75, 13.0), (0, 13.0)], 10, "porcelain", None,
                 (sx * 11.6, 0, -5.0), color=WHITE, round=True)
    # shelves of cups on the back wall
    for k, y in enumerate((6.6, 9.4)):
        nd.box((0, y, 3.7), (10.6, 0.15, 0.5), "wood", None, 0.04, color=PAL["wood"], grain=0)
        for j in range(5):
            teacup(nd, (-8.4 + j * 4.2, y + 0.15, 3.6), 0.9, [WHITE, PAL["rose"], PAL["mint"]][(j + k) % 3], saucer=(j % 2 == 0), handle=False)
    # scalloped striped canopy (rising to the back), perch rail along its front edge (top at y 14.0)
    for k in range(8):
        x0 = -12.4 + k * 3.1
        col = T["roof"] if k % 2 == 0 else PAL["cream"]
        nd.hullp([[x0, 12.9, -5.2], [x0 + 3.1, 12.9, -5.2], [x0, 15.8, 4.6], [x0 + 3.1, 15.8, 4.6],
                  [x0, 13.25, -5.2], [x0 + 3.1, 13.25, -5.2], [x0, 16.15, 4.6], [x0 + 3.1, 16.15, 4.6]], "flat", color=col)
        pts = []
        for x in np.linspace(0.05, 3.05, 7):
            yy = 12.95 - 1.5 * np.sqrt(max(0.0, 1 - ((x - 1.55) / 1.5) ** 2))
            pts += [[x0 + x, yy, -5.3], [x0 + x, 12.95, -5.3], [x0 + x, yy, -5.45], [x0 + x, 12.95, -5.45]]
        nd.hullp(np.array(pts), "flat", color=col)
    nd.cyl((-12.6, 13.4, -5.0), 0.62, 25.2, "wood", rotZ(-90), 12, 0.1, color=T["roof"], painted=True, grain=1)
    for sx in (-1, 1):
        nd.ball((sx * 12.8, 13.4, -5.0), 0.85, "metal", color=PAL["gold"])
    # goods on the counter: cups on saucers, two teapots, a cake stand; a big teacup sign on top
    for i, x in enumerate((-9.0, -6.6, -4.2, 4.4, 6.8, 9.2)):
        teacup(nd, (x, 5.0, -3.4), 1.1, [WHITE, PAL["rose"]][i % 2])
    teapot_small(nd, (-1.6, 5.0, -3.0), 1.2, PAL["rose"])
    teapot_small(nd, (1.6, 5.0, -2.6), 1.0, PAL["seateal"], rotY(180))
    nd.box((0, 17.5, 4.3), (4.6, 1.6, 0.3), "wood", None, 0.15, color=PAL["gold"], grain=0)
    teacup(nd, (0, 16.8, 3.6), 3.0, WHITE, rotX(-12))
    for k in range(2):
        nd.hullp(kit.lumpy((0, 0, 0), (1.0, 0.9, 1.0), 20, seed=20 + k), "porcelain", None, (-9.6 + k * 19.2, 0.9, -6.4), color=PAL["sack"])
    return nd


def pile(T):
    """Crate pyramid (3 + 2 + 1 rows, Teacups pink) with a giant cup and saucer on top; the price flag stays a part."""
    nd = kit.Node("Pile")
    rng = np.random.default_rng(6)
    s = 3.6
    for n, lvl in ((3, 0), (2, 1), (1, 2)):
        for i in range(n):
            for j in range(n):
                x = (i - (n - 1) / 2) * (s + 0.15)
                z = (j - (n - 1) / 2) * (s + 0.15)
                y = lvl * s * 0.76 + s * 0.38
                CM.crate(nd, (x, y, z), s, CRATE * (0.95 + 0.08 * rng.random()), rotY(rng.uniform(-6, 6)), seed=int(rng.integers(99)))
    teacup(nd, (0, 3 * s * 0.76, 0), 3.2, WHITE, rotY(30))
    return nd


def chute(T):
    nd = kit.Node("Chute")
    gold = PAL["gold"]
    # fluted white stand
    nd.lathe([(0, 0), (2.4, 0), (2.4, 0.6), (1.6, 1.2), (1.0, 2.0), (0.9, 8.6), (1.6, 9.2), (0, 9.4)], 12, "porcelain", None, (0, 0, 1.6),
             color=WHITE, round=True, band=(1.4, 2.0, PAL["rose"]))
    # the teacup hopper: rim top exactly y 14.0, r 4.1
    nd.lathe([(0.9, 8.6), (1.6, 9.2), (2.6, 10.0), (3.5, 11.6), (4.0, 13.2), (4.15, 13.8), (4.1, 14.0), (3.7, 14.0), (3.4, 13.0),
              (1.0, 9.8), (0.9, 9.8)], 20, "porcelain", None, (0, 0, 0), color=WHITE, round=True, band=(11.7, 13.1, PAL["rose"]),
             rim=(13.85, gold), rim_w=0.18, angle=35)
    nd.box((4.4, 11.8, 0), (0.45, 1.1, 0.22), "porcelain", None, 0.12, color=WHITE)
    nd.seg((4.1, 12.9, 0), (4.85, 12.4, 0), 0.4, "porcelain", bevel=0.1, color=WHITE)
    nd.seg((4.1, 10.7, 0), (4.85, 11.2, 0), 0.4, "porcelain", bevel=0.1, color=WHITE)
    a, b = np.array([0, 9.4, -0.6]), np.array([0, 4.4, -7.6])
    d = (b - a) / np.linalg.norm(b - a)
    R = np.stack([np.cross(d, [1.0, 0, 0]), d, [1.0, 0, 0]], 1)
    R[:, 0] = np.cross(R[:, 1], R[:, 2])
    nd.cyl(a, 1.1, np.linalg.norm(b - a), "metal", R, 12, 0.1, color=gold)
    for t in (0.25, 0.75):
        nd.cyl(a + (b - a) * t - d * 0.2, 1.3, 0.4, "metal", R, 12, 0.05, color=gold * 0.85)
    # saucer coin cart
    nd.box((0, 2.6, -9.4), (3.0, 1.2, 2.4), "wood", None, 0.15, color=PAL["wood"], plank=0.7, grain=0)
    nd.lathe([(0, 0), (3.6, 0), (4.4, 0.6), (4.5, 1.0), (3.4, 0.7), (0, 0.6)], 18, "porcelain", None, (0, 3.8, -9.4), color=WHITE,
             round=True, band=(0.55, 0.9, PAL["rose"]))
    nd.hullp(kit.lumpy((0, 0, 0), (2.9, 0.9, 2.2), 40, seed=9), "flat", None, (0, 4.5, -9.4), color=PAL["coingold"], cell=0.4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.cyl((sx * 3.2, 1.2, -9.4 + sz * 1.6), 1.2, 0.4, "wood", rotZ(90), 12, 0.08, color=PAL["rose"])
    return nd


def board(T):
    """Post Board: white posts, a cream board, a PostBlue header, a curved Rose scale canopy, ridge cap top y 13.0."""
    nd = kit.Node("Board")
    for sx in (-1, 1):
        nd.lathe([(0, 0), (0.85, 0), (0.85, 0.5), (0.6, 0.8), (0.55, 10.8), (0.75, 11.1), (0, 11.2)], 10, "porcelain", None,
                 (sx * 5.2, 0, 0.4), color=WHITE, round=True)
    nd.box((0, 6.2, 0), (5.0, 3.3, 0.35), "wood", None, 0.15, color=kit.C(240, 226, 204), plank=0.8, grain=0)
    nd.box((0, 6.2, 0.05), (5.4, 3.7, 0.25), "wood", None, 0.12, color=PAL["rosed"], painted=True, grain=0)
    nd.box((0, 10.2, -0.1), (5.5, 0.9, 0.45), "wood", None, 0.12, color=PAL["postblue"], painted=True, grain=0)
    # curved canopy: a barrel of scale-tile strips (ridge along x), top of the ridge cap at y 13.0
    rng_r, yc = 2.6, 10.25
    for k in range(6):
        a0, a1 = np.radians(-80 + k * 160 / 6), np.radians(-80 + (k + 1) * 160 / 6)
        pts = []
        for a in (a0, a1):
            for rr in (rng_r, rng_r + 0.32):
                for x in (-6.2, 6.2):
                    pts.append([x, yc + rr * np.cos(a), 0.2 + rr * np.sin(a)])
        nd.hullp(np.array(pts), "tile", color=T["roof"], row=k, side=1, half=np.array([6.2, 0.2, 0.6]), tile=1.0, offset=0.5 * (k % 2))
    nd.cyl((-6.4, 12.6, 0.2), 0.42, 12.8, "porcelain", rotZ(-90), 10, 0.05, color=PAL["gold"])
    A.scallop_row(nd, (-6.2, 0, -2.42), (6.2, 0, -2.42), 9.85, 6, depth=0.55, out=(0, 0, -1.0))
    for k in range(4):
        nd.ball((-4.2 + k * 2.8, 4.1, -0.45), 0.22, "metal", seg=6, rings=4, color=PAL["gold"])
    return nd


def bell_frame(T):
    """A white wrought arch on two fluted posts under a little Rose onion dome; the bell hangs at (0, 11, 0)."""
    nd = kit.Node("BellFrame")
    for sx in (-1, 1):
        nd.lathe([(0, 0), (1.2, 0), (1.2, 0.7), (0.75, 1.1), (0.6, 13.0), (0.9, 13.4), (0, 13.6)], 10, "porcelain", None, (sx * 3.6, 0, 0),
                 color=WHITE, round=True, band=(11.6, 12.4, PAL["rose"]))
        for k in range(4):
            a = np.radians(10 + k * 20)
            nd.ball((sx * (3.6 - 1.6 * np.sin(a)), 12.6 + 1.0 * np.cos(a), 0), 0.25, "metal", seg=6, rings=4, color=PAL["iron"])
    pts = [np.array([3.6 * np.cos(t), 13.4 + 1.2 * np.sin(t), 0]) for t in np.linspace(0, np.pi, 9)]
    for a, b in zip(pts[:-1], pts[1:]):
        nd.seg(a, b, (0.8, 1.2), "porcelain", up=(0, 0, 1.0), bevel=0.2, color=WHITE)
    nd.box((0, 14.2, 0), (0.6, 0.6, 0.6), "porcelain", None, 0.15, color=PAL["gold"])
    top = A.tile_rings(nd, (0, 14.7, 0), A.onion_prof(1.8, 3.6, rows=5), color=T["roof"], seg=12, tile=0.6)
    A.finial(nd, (0, 14.7 + top[1] - 0.1, 0), 1.6)
    return nd


def bell_swing(T):
    return CM.bell_swing(T)
