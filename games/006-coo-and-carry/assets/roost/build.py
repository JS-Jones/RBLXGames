#!/usr/bin/env python3
"""Roost Row kit (game 006, "Roost" pack; style.md "Roost Row", decision 24 budgets). Owner: world-builder.

Nodes (one GLB, one upload; Luau: src/shared/Models/Roost.luau + Townsfolk.dressSpot):
  PostOffice   Gus's Post Office: PostBlue shopfront, the serving hatch with Gus's counter (counter top local y 8,
               front lip at z -14.5: Layout.Roost.counter = postOffice * (0, 8, -12)), a CoinGold sign board (text is a
               SurfaceGui in Luau), cream upper storey, slate-blue tiled roof, chimney, red pillar box, 3 upgrade plaques
  Plot         a 24 x 24 roost plot: stone kerb, lawn, flagstone path, the perch post (bar top y 3.5 at z -9)
  NamePost     the plot's name post (blank cream board; RoostView draws the name)
  Twig, Nest, Loft, Dovecote   the four roost tiers (base centre = plot centre, front -Z toward the lane)
  Lane         a 60 x 14 flagstone lane segment with kerbs and grass verges (reused along the row)
  Lantern      a lane lantern post
  SpotSill     a recipient window's sill + flower box + flowers (spot frame: origin = sill top centre)
  ShutterL/R   plank shutters, light grey (MeshPart.Color tints them the town colour), 3 x 7 x 0.4, centred

Frame: Roblox (+Y up, front = -Z, studs); origin = base centre unless noted. Uses the architecture kit
(assets/kit.py + arch.py; read-only reuse) and the shared preview renderer (assets/preview.py).

    python3 games/006-coo-and-carry/assets/roost/build.py [--only PostOffice,Dovecote] [--no-render]
"""
import argparse
import json
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import arch as A  # noqa: E402
import kit  # noqa: E402
import preview  # noqa: E402
from kit import PAL, rotX, rotY, rotZ  # noqa: E402

OUT = os.path.join(HERE, "out")
REN = os.path.abspath(os.path.join(HERE, "..", "..", "reviews", "renders"))
FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
C = kit.C
SLATE = C(70, 96, 156)          # Post Office roof: a deep post-blue slate
SLATED = C(46, 64, 112)
SEAL = C(220, 38, 56)
INTERIOR = C(92, 66, 52)
GREY = C(214, 214, 214)         # tintable pieces (shutters): light grey, MeshPart.Color carries the town colour
MEADOW = PAL["meadow"]


def p_lawn(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    m = kit.fbm(P, 2.2, 3, 5) * 0.07 + kit.fbm(P, 0.5, 2, 6) * 0.05
    out = c[None] * (1 + m)[:, None]
    tuft = kit.noise(P * 3.0, 1.0, 7) > 0.55
    out[tuft] *= 0.88
    dots = (kit.noise(P * 2.2, 1.0, 9) > 0.78) & (N[:, 1] > 0.5)
    out[dots] = np.array([0.98, 0.96, 0.9])          # daisies
    return out


kit.PAINTERS["lawn"] = p_lawn


def barges(nd, L, D, ye, pitch, o, og, t, color):
    """Barge boards on both gables in our colour (arch.gable_roof's are Crumbsby toast)."""
    a = np.radians(pitch)
    yr = ye + D * np.tan(a)
    t = np.asarray(t, float)
    Lx = L + 2 * og
    for gx in (-1, 1):
        for s in (-1, 1):
            nn = np.array([0, np.cos(a), s * np.sin(a)])
            e = np.array([gx * (Lx / 2 + 0.05), ye - o * np.tan(a), s * (D + o)]) + nn * 0.6
            top = np.array([gx * (Lx / 2 + 0.05), yr, 0]) + nn * 0.6
            nd.seg(t + e, t + top, (0.55, 0.9), "wood", up=(0, 0, 1.0), color=color, painted=True)


# ------------------------------------------------------------------ the Post Office
def post_office():
    nd = kit.Node("PostOffice")
    W, zf, zb = 17.0, -9.0, 13.0          # half width, facade plane, back wall
    h1, h2 = 16.0, 25.0                   # ground storey top (shopfront), eave
    zc = (zf + zb) / 2
    # plinth + walls
    nd.box((0, 0.5, zc), (W + 0.4, 0.5, (zb - zf) / 2 + 0.4), "stone", None, 0.15, color=PAL["drystone"], course=1.0, block=1.8)
    nd.box((0, h1 / 2 + 0.5, (-5 + zb) / 2), (W, h1 / 2, (zb + 5) / 2), "plaster", None, 0.2, color=PAL["cream"])
    for sx in (-1, 1):                    # shopfront blocks either side of the hatch, PostBlue boards
        x0, x1 = sx * 6.0, sx * W
        nd.box(((x0 + x1) / 2, h1 / 2 + 0.5, (zf - 5) / 2), (abs(x1 - x0) / 2, h1 / 2, 2.0), "wood", None, 0.2,
               color=PAL["postblue"], painted=True, plank=0.9, grain=1)
    nd.box((0, 4.25, (zf - 5) / 2), (6.0, 3.75, 2.0), "wood", None, 0.15, color=PAL["postblue"], painted=True, plank=0.9, grain=1)
    nd.box((0, h1 - 0.25, (zf - 5) / 2), (6.0, 1.25, 2.0), "wood", None, 0.15, color=PAL["postblue"] * 0.9, painted=True, grain=0)
    # hatch recess: warm interior back wall, side cheeks, pigeon-hole shelves behind Gus
    nd.box((0, 11.5, -5.2), (6.0, 3.5, 0.2), "wood", None, 0.0, color=INTERIOR, plank=0.7, grain=1)
    for i in range(5):
        for j in range(2):
            nd.box((-4.8 + i * 2.4, 12.6 + j * 1.8, -5.45), (1.0, 0.7, 0.12), "flat", None, 0.0, color=C(60, 42, 36))
            nd.box((-4.8 + i * 2.4 + 0.25, 12.4 + j * 1.8, -5.6), (0.55, 0.35, 0.1), "flat", None, 0.03,
                   color=PAL["cream"] if (i + j) % 3 else SEAL)                   # letters waiting in the pigeon holes
    # the counter: thick oak top (y 8), carved brackets, a front lip, three upgrade plaques
    nd.box((0, 7.7, -11.6), (6.6, 0.3, 3.0), "wood", None, 0.12, color=PAL["wood"] * 1.05, grain=0, plank=0.6)
    nd.box((0, 8.45, -14.45), (6.6, 0.45, 0.2), "wood", None, 0.08, color=PAL["bark"], grain=0)
    for x in (-5.4, 0.0, 5.4):
        nd.hullp([[x - 0.3, 7.4, zf], [x + 0.3, 7.4, zf], [x - 0.3, 7.4, -14.0], [x + 0.3, 7.4, -14.0],
                  [x - 0.3, 4.6, zf], [x + 0.3, 4.6, zf]], "wood", color=PAL["bark"], grain=1)
    for k, x in enumerate((-3.6, 0.0, 3.6)):
        z = zf - 0.15
        nd.box((x, 5.6, z), (1.45, 1.2, 0.12), "wood", None, 0.08, color=PAL["coingold"], painted=True, grain=0)
        nd.box((x, 5.6, z - 0.14), (1.2, 0.95, 0.04), "flat", None, 0.0, color=PAL["cream"])
        if k == 0:     # Satchel: a leather bag with a flap and buckle
            nd.box((x, 5.35, z - 0.3), (0.75, 0.5, 0.15), "flat", None, 0.08, color=PAL["leather"])
            nd.box((x, 5.85, z - 0.42), (0.78, 0.22, 0.08), "flat", None, 0.05, color=PAL["leather"] * 0.8)
            nd.box((x, 5.75, z - 0.5), (0.12, 0.12, 0.05), "metal", None, 0.02, color=PAL["brass"])
        elif k == 1:   # Wings: two white feathers in a V
            for sx in (-1, 1):
                nd.hullp(kit.lumpy((0, 0, 0), (0.75, 0.24, 0.08), 16, seed=3 + sx), "flat", rotZ(sx * 35),
                         (x + sx * 0.4, 5.6, z - 0.3), color=PAL["white"])
        else:          # Roost: a little dovecote
            nd.box((x, 5.3, z - 0.3), (0.5, 0.55, 0.12), "flat", None, 0.04, color=PAL["cream"] * 0.95)
            nd.hullp([[x - 0.75, 5.85, z - 0.25], [x + 0.75, 5.85, z - 0.25], [x, 6.55, z - 0.25],
                      [x - 0.75, 5.85, z - 0.45], [x + 0.75, 5.85, z - 0.45], [x, 6.55, z - 0.45]], "flat", color=SLATE)
            nd.box((x, 5.35, z - 0.44), (0.16, 0.2, 0.04), "flat", None, 0.0, color=PAL["ink"])
    # striped awning over the hatch
    ay = 1.6                               # raised so Gus's cap clears the valance
    nd.hullp([[-7.2, h1 - 1.2 + ay, zf - 0.1], [7.2, h1 - 1.2 + ay, zf - 0.1], [-7.2, h1 - 2.6 + ay, zf - 3.6], [7.2, h1 - 2.6 + ay, zf - 3.6],
              [-7.2, h1 - 1.0 + ay, zf - 0.1], [7.2, h1 - 1.0 + ay, zf - 0.1], [-7.2, h1 - 2.4 + ay, zf - 3.6], [7.2, h1 - 2.4 + ay, zf - 3.6]],
             "cloth", color=PAL["postblue"], color2=PAL["cream"], stripe=1.2, axis=0)
    for i in range(12):                    # scalloped valance
        x = -6.6 + i * 1.2
        nd.ball((x, h1 - 2.7 + ay, zf - 3.65), 0.6, "cloth", 8, 4, scale=(1, 0.8, 0.3), color=PAL["postblue"] if i % 2 == 0 else PAL["cream"],
                color2=PAL["postblue"] if i % 2 == 0 else PAL["cream"], stripe=9.0)
    # door (left) with a fanlight, shuttered window (right), the red pillar box
    A.door(nd, (-11.8, 1.0, zf), FRONT, 3.4, 6.4, color=SEAL * 0.85, surround=PAL["honey"])
    A.window(nd, (11.5, 4.0, zf), FRONT, 3.6, 4.4, shutter=PAL["cream"], mull=(1, 2), sill_col=PAL["white"], sill="wood",
             flowers=[PAL["rose"], PAL["cheese"], PAL["white"]])
    px, pz = 15.2, zf - 2.6
    nd.cyl((px, 1.0, pz), 1.25, 0.5, "metal", None, 14, 0.1, color=PAL["ink"])
    nd.cyl((px, 1.5, pz), 1.05, 4.2, "metal", None, 14, 0.1, color=SEAL)
    nd.lathe([(0, 0), (1.3, 0), (1.3, 0.3), (1.0, 0.9), (0.5, 1.2), (0, 1.25)], 14, "metal", None, (px, 5.7, pz), color=SEAL)
    nd.box((px, 4.6, pz - 1.0), (0.6, 0.12, 0.12), "flat", None, 0.03, color=PAL["ink"])
    nd.box((px, 3.4, pz - 1.04), (0.45, 0.32, 0.04), "metal", None, 0.02, color=PAL["coingold"])
    # upper storey: cream plaster over a jetty, PostBlue timbers, 3 shuttered windows
    nd.box((0, (h1 + h2) / 2 + 0.5, zc - 0.4), (W + 0.2, (h2 - h1) / 2, (zb - zf) / 2 + 0.4), "plaster", None, 0.18)
    for x in (-13.0, -6.5, 0.0, 6.5, 13.0):
        nd.hullp([[x - 0.3, h1 + 0.5, zf], [x + 0.3, h1 + 0.5, zf], [x - 0.3, h1 + 0.5, zf - 0.8], [x + 0.3, h1 + 0.5, zf - 0.8],
                  [x - 0.3, h1 - 0.7, zf], [x + 0.3, h1 - 0.7, zf]], "wood", color=SLATED, grain=1)
    A.beams_rect(nd, (0, h1 + 0.5, zf - 0.8), FRONT, 2 * W + 0.4, h2 - h1, posts=5, color=SLATED)
    A.beams_rect(nd, (0, h1 + 0.5, zb + 0.4), BACK, 2 * W + 0.4, h2 - h1, posts=4, braces=[(1, "x")], color=SLATED)
    for x in (-10.5, 10.5):
        A.window(nd, (x, h1 + 4.6, zf - 0.8), FRONT, 2.6, 3.0, shutter=PAL["postblue"], mull=(1, 1), sill="wood",
                 sill_col=PAL["white"], flowers=[PAL["rose"], PAL["white"]])
    # sign board between the upper windows (text: Luau SurfaceGui on the anchor at (0, 21.1, -10.45))
    sz = zf - 0.8
    nd.box((0, 21.1, sz - 0.2), (7.4, 2.2, 0.25), "wood", None, 0.12, color=SLATED, painted=True, grain=0)
    nd.box((0, 21.1, sz - 0.4), (6.9, 1.8, 0.1), "wood", None, 0.06, color=PAL["coingold"], painted=True, grain=0)
    for sx in (-1, 1):
        nd.box((sx * 7.0, 21.1, sz - 0.55), (0.45, 0.45, 0.06), "metal", rotZ(45), 0.04, color=PAL["brass"])
    nd.box((0, 24.0, sz - 0.6), (1.5, 1.0, 0.12), "flat", None, 0.08, color=PAL["cream"])                # envelope crest
    nd.hullp([[-1.5, 25.0, sz - 0.7], [1.5, 25.0, sz - 0.7], [0, 23.9, sz - 0.7],
              [-1.5, 25.0, sz - 0.78], [1.5, 25.0, sz - 0.78], [0, 23.9, sz - 0.78]], "flat", color=PAL["cream"] * 0.9)
    nd.ball((0, 24.0, sz - 0.8), 0.38, "flat", 8, 4, scale=(1, 1, 0.5), color=SEAL)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.window(nd, (sx * W, 5.0, 4.0), n, 2.8, 3.2, mull=(1, 1), shutter=PAL["postblue"])
        A.window(nd, (sx * (W + 0.2), h1 + 4.6, 2.0), n, 2.6, 3.0, mull=(1, 1), sill="wood", sill_col=PAL["white"])
        A.quoins(nd, [(sx * W, zb, sx, 1)], 1.0, h1)
    # roof: slate-blue tiles, ridge along x; gable ends plaster; chimney; a brass envelope weathervane
    D = (zb - zf) / 2 + 0.8
    ry = h2 + 0.5 + D * np.tan(np.radians(42))
    for sx in (-1, 1):
        x = sx * (W + 0.2)
        nd.hullp([[x, h2 + 0.5, zf - 1.2], [x, h2 + 0.5, zb + 0.4], [x, ry - 0.4, zc - 0.4],
                  [x - sx * 0.6, h2 + 0.5, zf - 1.2], [x - sx * 0.6, h2 + 0.5, zb + 0.4], [x - sx * 0.6, ry - 0.4, zc - 0.4]], "plaster")
    yr = A.gable_roof(nd, 2 * W + 0.4, D, h2 + 0.5, 42, o=1.1, og=1.0, t=(0, 0, zc - 0.4), color=SLATE, ridge=SLATED,
                      moss_side=1, soot=(-12.0, 0, 8.0), seed=21, slipped=2, barge=False)
    barges(nd, 2 * W + 0.4, D, h2 + 0.5, 42, 1.1, 1.0, (0, 0, zc - 0.4), SLATED)
    A.chimney(nd, -12.0, 8.0, 2.6, 2.6, h2 - 2, yr + 2.4, pots=2)
    nd.cyl((9.0, yr + 0.4, zc - 0.4), 0.18, 4.2, "metal", None, 8, 0.03, color=PAL["brass"])
    nd.box((9.0, yr + 3.7, zc - 0.4), (1.2, 0.8, 0.1), "metal", None, 0.05, color=PAL["brass"])          # envelope vane
    nd.hullp([[7.8, yr + 4.5, zc - 0.48], [10.2, yr + 4.5, zc - 0.48], [9.0, yr + 3.6, zc - 0.48],
              [7.8, yr + 4.5, zc - 0.32], [10.2, yr + 4.5, zc - 0.32], [9.0, yr + 3.6, zc - 0.32]], "metal", color=PAL["brass"] * 0.85)
    nd.ball((9.0, yr + 3.75, zc - 0.55), 0.3, "flat", 8, 4, color=SEAL)
    # step up to the door and a bench for waiting pigeons
    nd.box((-11.8, 0.35, zf - 1.4), (2.4, 0.35, 1.2), "stone", None, 0.1, color=PAL["drystone"], course=0.35, block=1.3)
    return nd


class ScaledNode(kit.Node):
    """A Node whose pieces are authored small and scaled up uniformly about the origin."""

    def __init__(self, name, k):
        super().__init__(name)
        self.k = k

    def add(self, v, f, kind, R=None, t=(0, 0, 0), angle=32.0, **params):
        R = np.eye(3) if R is None else np.asarray(R, np.float64)
        v = (np.asarray(v, np.float64) @ R.T + np.asarray(t, np.float64)) * self.k
        if "half" in params:
            params["half"] = np.asarray(params["half"]) * self.k
        return super().add(v, f, kind, None, (0, 0, 0), angle, **params)


# ------------------------------------------------------------------ plots
def plot():
    nd = kit.Node("Plot")
    nd.box((0, 0.15, 0), (11.4, 0.15, 11.4), "lawn", None, 0.1, color=MEADOW * 0.95)
    for sx, sz, hx, hz in ((0, -1, 12.0, 0.6), (0, 1, 12.0, 0.6), (-1, 0, 0.6, 11.4), (1, 0, 0.6, 11.4)):
        nd.box((sx * 11.4, 0.4, sz * 11.4), (hx, 0.4, hz), "stone", None, 0.15, color=PAL["drystone"], course=0.8, block=1.5)
    for k in range(4):                        # stepping stones from the lane to the perch
        z = -11.0 + k * 1.6
        nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.12, 0.65), 14, seed=40 + k), "stone", None, (0.3 * (-1) ** k, 0.32, z),
                 color=PAL["honey"], course=0.5, block=1.0)
    # the perch post: HOME lands on the bar (top y 3.5, z -9)
    nd.cyl((0, 0.3, -9.0), 0.32, 3.0, "wood", None, 8, 0.08, color=PAL["bark"], grain=1)
    nd.cyl((-1.7, 3.15, -9.0), 0.2, 3.4, "wood", rotZ(-90), 8, 0.05, color=PAL["wood"], grain=1)
    nd.box((0, 2.2, -9.0), (0.5, 0.08, 0.5), "metal", None, 0.02, color=PAL["brass"])
    return nd


def name_post():
    nd = kit.Node("NamePost")
    nd.box((0, 2.6, 0), (0.35, 2.6, 0.35), "wood", None, 0.08, color=PAL["bark"], grain=1)
    nd.box((0, 4.9, -0.45), (2.6, 0.85, 0.12), "wood", None, 0.1, color=PAL["cream"], painted=True, grain=0, plank=0.6)
    nd.box((0, 4.9, -0.32), (2.75, 1.0, 0.06), "wood", None, 0.05, color=PAL["postblue"], painted=True, grain=0)
    nd.lathe([(0, 0), (0.5, 0), (0, 0.5)], 4, "wood", None, (0, 5.2, 0), color=PAL["bark"])
    return nd


# ------------------------------------------------------------------ the four tiers
def twig():
    """Tier 1: a squashed cardboard box on its side, a sock for a bed, three sad twigs. 0.3k."""
    nd = ScaledNode("Twig", 1.6)
    box = C(196, 156, 104)
    nd.box((0, 1.1, 0.4), (1.6, 1.1, 1.4), "flat", rotY(8), 0.1, color=box)
    nd.box((0, 1.1, 0.4), (1.62, 0.18, 1.42), "flat", rotY(8), 0.02, color=C(216, 196, 150))     # tape
    nd.box((0.2, 0.45, -1.3), (1.5, 0.08, 0.8), "flat", rotY(-10) @ rotX(-12), 0.04, color=box * 0.92)  # floppy flap
    nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.3, 0.5), 14, seed=2), "cloth", None, (0.1, 0.32, 0.2), color=C(240, 110, 110),
             color2=PAL["white"], stripe=0.35, axis=0)
    for k, (a, b) in enumerate((((-1.6, 0.1, -1.5), (1.2, 0.25, -2.6)), ((-1.0, 0.1, -2.4), (1.6, 0.3, -1.4)),
                                ((2.0, 0.1, -0.4), (2.4, 2.4, 0.2)))):
        nd.seg(a, b, 0.22, "wood", color=PAL["bark"] * (0.95 + 0.05 * k), bevel=0.0, grain=0)
    nd.hullp(kit.lumpy((0, 0, 0), (0.45, 0.06, 0.25), 10, seed=5), "leaf", rotZ(20), (2.45, 2.5, 0.2), color=PAL["leaf"])
    return nd


def nest():
    """Tier 2: a proper straw nest on a tree stump, a cushion and a teacup. 1k."""
    nd = kit.Node("Nest")
    nd.cyl((0, 0, 0), 2.6, 2.8, "wood", None, 14, 0.2, color=PAL["bark"], grain=1)
    nd.cyl((0, 2.75, 0), 2.45, 0.12, "flat", None, 14, 0.04, color=C(214, 170, 110))
    for i in range(4):
        a = i * 1.6 + 0.3
        nd.seg((np.cos(a) * 2.2, 0.9, np.sin(a) * 2.2), (np.cos(a) * 3.4, 0.0, np.sin(a) * 3.4), 0.7, "wood", color=PAL["bark"], bevel=0.1)
    prof = [(1.2, 0.0), (2.4, 0.1), (3.2, 0.7), (3.4, 1.4), (3.0, 1.9), (2.3, 1.7), (1.6, 0.9), (0.0, 0.8)]
    nd.lathe(prof, 16, "wood", None, (0, 2.8, 0), color=PAL["straw"], grain=1, plank=0.0, angle=60)
    rng = np.random.default_rng(3)
    for i in range(10):                        # stray straws poking out
        a = rng.uniform(0, 2 * np.pi)
        b = np.array([np.cos(a) * 3.0, 4.3, np.sin(a) * 3.0])
        e = b + [np.cos(a + 0.6) * 1.4, rng.uniform(-0.3, 0.5), np.sin(a + 0.6) * 1.4]
        nd.seg(b, e, 0.14, "flat", color=PAL["wheat"], bevel=0.0)
    nd.hullp(kit.lumpy((0, 0, 0), (1.5, 0.45, 1.2), 18, seed=8), "flat", None, (0, 3.9, 0.2), color=PAL["rose"])
    nd.lathe([(0, 0), (0.45, 0), (0.6, 0.55), (0.55, 0.6), (0, 0.15)], 10, "flat", None, (1.6, 4.1, -1.2), color=PAL["white"])
    return nd


def loft():
    """Tier 3: a wooden pigeon loft on stilts: PostBlue roof, landing board, two round doors, a ramp. 2.5k."""
    nd = kit.Node("Loft")
    hw, hd, y0, y1 = 5.0, 3.6, 4.0, 10.5
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * (hw - 0.6), y0 / 2, sz * (hd - 0.6)), (0.35, y0 / 2, 0.35), "wood", None, 0.08, color=PAL["bark"], grain=1)
    nd.seg((-(hw - 0.6), 0.5, -(hd - 0.6)), (hw - 0.6, y0 - 0.5, -(hd - 0.6)), 0.3, "wood", color=PAL["bark"], bevel=0.0)
    nd.box((0, y0 + 0.2, 0), (hw + 0.3, 0.2, hd + 0.3), "wood", None, 0.08, color=PAL["wood"], grain=0, plank=0.6)
    nd.box((0, (y0 + y1) / 2 + 0.2, 0), (hw, (y1 - y0) / 2, hd), "wood", None, 0.12, color=PAL["wood"] * 1.05, painted=True,
           plank=0.7, grain=1)
    for sx in (-1, 1):                         # corner boards
        for sz in (-1, 1):
            nd.box((sx * hw, (y0 + y1) / 2 + 0.2, sz * hd), (0.25, (y1 - y0) / 2, 0.25), "wood", None, 0.05, color=PAL["cream"],
                   painted=True, grain=1)
    for x in (-2.4, 2.4):                      # round pigeon doors with a perch peg each
        nd.cyl((x, 7.6, -hd - 0.02), 1.1, 0.12, "flat", rotX(90), 14, 0.0, color=PAL["ink"])
        nd.cyl((x, 7.6, -hd + 0.05), 1.35, 0.2, "wood", rotX(90), 14, 0.06, color=PAL["cream"], painted=True)
        nd.cyl((x, 6.2, -hd - 0.1), 0.12, 0.9, "wood", rotX(90), 6, 0.02, color=PAL["bark"])
    nd.box((0, y0 + 1.8, -hd - 0.9), (hw - 0.3, 0.14, 0.9), "wood", None, 0.05, color=PAL["wood"], grain=0, plank=0.45)
    nd.seg((0, y0 + 1.7, -hd - 1.8), (0, 0.15, -hd - 5.6), (1.6, 0.16), "wood", up=(1, 0, 0), color=PAL["wood"] * 0.95, bevel=0.03)
    for k in range(5):
        t = (k + 0.5) / 5
        p = np.array([0, y0 + 1.7, -hd - 1.8]) * (1 - t) + np.array([0, 0.15, -hd - 5.6]) * t
        nd.box(p + [0, 0.12, 0], (0.8, 0.05, 0.08), "wood", None, 0.0, color=PAL["bark"])
    A.window(nd, (hw, 6.4, 0.0), RIGHT, 1.8, 1.8, mull=(1, 1), sill="wood", sill_col=PAL["white"], flowers=[PAL["rose"], PAL["cheese"]])
    nd.box((-hw - 0.4, 6.8, -1.0), (0.4, 0.55, 0.65), "metal", None, 0.08, color=SEAL)                   # tiny letterbox
    yr = A.gable_roof(nd, 2 * hw + 0.2, hd, y1 + 0.4, 38, o=0.8, og=0.6, color=PAL["postblue"], ridge=SLATED, seed=4, rowh=0.9,
                      barge=False)
    barges(nd, 2 * hw + 0.2, hd, y1 + 0.4, 38, 0.8, 0.6, (0, 0, 0), PAL["cream"])
    nd.cyl((hw - 1.2, yr + 0.3, 0), 0.35, 1.6, "metal", None, 8, 0.05, color=PAL["brass"])
    return nd


def dovecote():
    """Tier 4: the envy of the row. A cream round tower on a stone ring, two tiled PostBlue cones, six pigeon holes
    with ledges, flower boxes, a brass weathervane and a CoinGold pennant. 4k."""
    nd = kit.Node("Dovecote")
    nd.lathe([(0, 0), (5.4, 0), (5.4, 1.6), (5.0, 1.8), (0, 1.8)], 20, "stone", None, (0, 0, 0), color=PAL["honey"], course=0.8,
             block=1.6, angle=50)
    nd.lathe([(0, 0), (4.4, 0), (4.2, 10.0), (4.3, 10.4), (0, 10.4)], 22, "plaster", None, (0, 1.8, 0), color=PAL["cream"], angle=50)
    for k in range(2):                         # PostBlue string courses
        nd.cyl((0, 5.2 + k * 6.0, 0), 4.45 - k * 0.1, 0.4, "wood", None, 22, 0.08, color=PAL["postblue"], painted=True, grain=0)
    A.door(nd, (0, 1.8, -4.35), FRONT, 2.0, 3.6, color=PAL["postblue"], step=False)
    A.window(nd, (0, 7.3, -4.25), FRONT, 1.5, 1.8, mull=(1, 0), sill="wood", sill_col=PAL["white"],
             flowers=[PAL["rose"], PAL["cheese"], PAL["white"]])
    A.hip_cone(nd, (0, 12.0, 0), 6.0, 3.0, color=PAL["postblue"], seg=20, rows=3)        # skirt roof over the lower drum
    nd.lathe([(0, 0), (3.2, 0), (3.1, 5.2), (0, 5.2)], 18, "plaster", None, (0, 13.6, 0), color=PAL["cream"] * 0.98, angle=50)
    for i in range(6):                         # pigeon holes with arched tops and landing ledges
        a = 2 * np.pi * i / 6 + np.pi / 6
        n = np.array([np.sin(a), 0, -np.cos(a)])
        c = n * 3.12 + [0, 15.4, 0]
        R = kit.wall(n)
        nd.box(c, (0.55, 0.75, 0.08), "flat", R, 0.0, color=PAL["ink"])
        nd.cyl(c + [0, 0.75, 0] - n * 0.0, 0.55, 0.16, "flat", R @ rotX(90), 10, 0.0, color=PAL["ink"])
        nd.box(c + n * 0.5 + [0, -0.85, 0], (0.85, 0.1, 0.5), "wood", R, 0.04, color=PAL["wood"], grain=0)
    A.hip_cone(nd, (0, 18.6, 0), 4.2, 6.2, color=PAL["postblue"], seg=18, rows=5)
    # weathervane: a brass pigeon-and-letter arrow, plus a CoinGold pennant on its own staff
    nd.cyl((0, 25.8, 0), 0.12, 3.0, "metal", None, 6, 0.02, color=PAL["brass"])
    nd.box((0, 28.0, 0), (1.6, 0.1, 0.1), "metal", None, 0.02, color=PAL["brass"])
    nd.hullp([[1.6, 27.7, -0.1], [1.6, 28.3, -0.1], [2.4, 28.0, -0.1], [1.6, 27.7, 0.1], [1.6, 28.3, 0.1], [2.4, 28.0, 0.1]], "metal",
             color=PAL["brass"])
    nd.hullp(kit.lumpy((0, 0, 0), (0.7, 0.45, 0.12), 14, seed=9), "metal", None, (-1.4, 28.3, 0), color=PAL["brass"])
    nd.cyl((0, 26.6, 0), 0.45, 0.25, "metal", None, 8, 0.05, color=PAL["brass"])
    nd.hullp([[0.12, 25.6, 0], [0.12, 27.0, 0], [2.6, 26.3, 0.0], [0.12, 25.6, 0.12], [0.12, 27.0, 0.12], [2.6, 26.3, 0.12]],
             "cloth", rotY(70), (0, 0, 0), color=PAL["coingold"], color2=PAL["coingold"], stripe=9.0)
    # a little picket fence arc and two flower mounds out front
    for i in range(9):
        a = np.pi + (i - 4) * 0.2
        p = np.array([np.sin(a) * 7.6, 0, np.cos(a) * 7.6])
        if abs(i - 4) <= 1:
            continue                           # the gap to the door
        nd.box(p + [0, 0.9, 0], (0.22, 0.9, 0.1), "wood", rotY(np.degrees(a)), 0.05, color=PAL["white"], painted=True, grain=1)
    for sx in (-1, 1):
        A.flower_mound(nd, (sx * 4.8, 0.5, -5.2), (1.4, 0.7, 1.1), [PAL["rose"], PAL["cheese"], PAL["white"]], seed=12 + sx)
    return nd


# ------------------------------------------------------------------ lane, lantern, recipient window pieces
def lane():
    nd = kit.Node("Lane")
    nd.box((0, 0.12, 0), (30.0, 0.12, 5.0), "cobble", None, 0.1, color=C(222, 206, 178), cell=1.4)
    for sz in (-1, 1):
        nd.box((0, 0.3, sz * 5.4), (30.0, 0.3, 0.45), "stone", None, 0.1, color=PAL["honey"], course=0.6, block=2.2)
        nd.box((0, 0.1, sz * 7.0), (30.0, 0.1, 1.2), "lawn", None, 0.05, color=MEADOW)
    return nd


def lantern():
    nd = kit.Node("Lantern")
    nd.lathe([(0, 0), (0.8, 0), (0.8, 0.5), (0.45, 0.8), (0.3, 1.2), (0.25, 8.0), (0.4, 8.3), (0, 8.3)], 10, "metal", None, (0, 0, 0),
             color=PAL["postblue"] * 0.7)
    c = np.array([0, 8.3, 0])
    nd.lathe([(0, 0.0), (0.55, 0.0), (0.7, 0.15), (0.7, 1.3), (0.95, 1.45), (0.35, 2.0), (0, 2.1)], 8, "metal", None, c,
             color=PAL["postblue"] * 0.7)
    nd.cyl(c + [0, 0.2, 0], 0.58, 1.1, "glass", None, 8, 0.0, color=C(255, 226, 150), half=np.array([0.5, 0.5, 0.5]), edges=False)
    nd.box((0, 6.2, -0.4), (0.9, 0.6, 0.06), "wood", None, 0.03, color=PAL["coingold"], painted=True, grain=0)   # little sign
    return nd


def spot_sill():
    """Recipient window sill + flower box (Townsfolk.spot parts: Sill 7.4 x 0.8 x 1.8 at (0, -0.4, -0.6), box 6.4 x 1.4 x 1.4
    at (0, -1.5, -1.4)); origin = sill top centre."""
    nd = kit.Node("SpotSill")
    nd.box((0, -0.4, -0.6), (3.7, 0.4, 0.9), "stone", None, 0.15, color=PAL["cream"], course=0.8, block=1.8)
    for sx in (-1, 1):
        nd.hullp([[sx * 2.6 - 0.25, -0.8, 0.2], [sx * 2.6 + 0.25, -0.8, 0.2], [sx * 2.6 - 0.25, -0.8, -1.3],
                  [sx * 2.6 + 0.25, -0.8, -1.3], [sx * 2.6 - 0.25, -2.0, 0.2], [sx * 2.6 + 0.25, -2.0, 0.2]], "wood", color=PAL["bark"], grain=1)
    nd.box((0, -1.5, -1.4), (3.2, 0.7, 0.7), "wood", None, 0.12, color=PAL["bark"], plank=0.45, grain=0)
    pts = kit.lumpy((0, 0, 0), (3.1, 0.75, 0.62), 40, seed=17)
    nd.hullp(pts, "leaf", None, (0, -0.65, -1.4), color=PAL["leaf"], flowers=[PAL["rose"], PAL["cheese"], PAL["white"]], dot=0.42, cell=0.3)
    for k in range(5):                         # a few taller blooms poking up
        x = -2.4 + k * 1.2
        nd.ball((x, -0.05 + 0.15 * (k % 2), -1.45 + 0.2 * ((k + 1) % 2)), 0.32, "flat", 8, 4,
                color=[PAL["rose"], PAL["cheese"], PAL["white"]][k % 3])
    return nd


def shutter(side):
    """A plank shutter 3 x 7 x 0.4 centred at the origin; Z-brace on the back; hinge straps on the outer edge (ShutterL:
    hinge at -X, ShutterR: +X); a heart cut-out. Light grey: MeshPart.Color tints it the town colour."""
    nd = kit.Node("Shutter" + side)
    s = -1 if side == "L" else 1
    nd.box((0, 0, 0), (1.5, 3.5, 0.16), "wood", None, 0.1, color=GREY, painted=True, plank=0.5, grain=1)
    for y in (-2.6, 2.6):
        nd.box((0, y, -0.2), (1.35, 0.28, 0.06), "wood", None, 0.04, color=GREY * 0.92, painted=True, grain=0)
        nd.box((s * 0.55, y, -0.28), (0.95, 0.14, 0.03), "metal", None, 0.02, color=C(60, 56, 70))
        nd.ball((s * 1.4, y, -0.28), 0.14, "metal", 6, 4, color=C(60, 56, 70))
    nd.seg((-1.2, -2.4, -0.2), (1.2, 2.4, -0.2), (0.45, 0.1), "wood", up=(0, 0, 1), color=GREY * 0.92, bevel=0.02)
    for sx in (-1, 1):                         # the heart: two dark balls and a dark wedge, inset
        nd.ball((sx * 0.22, 1.2, -0.12), 0.27, "flat", 8, 4, scale=(1, 1, 0.3), color=C(40, 34, 50))
    nd.hullp([[-0.47, 1.15, -0.13], [0.47, 1.15, -0.13], [0, 0.55, -0.13], [-0.47, 1.15, -0.2], [0.47, 1.15, -0.2], [0, 0.55, -0.2]],
             "flat", color=C(40, 34, 50))
    return nd


BUILDERS = {
    "PostOffice": (post_office, dict(res=1024, maxd=4)),
    "Plot": (plot, dict(res=512, maxd=2)),
    "NamePost": (name_post, dict(res=128, maxd=1.5)),
    "Twig": (twig, dict(res=256, maxd=1.5)),
    "Nest": (nest, dict(res=512, maxd=2)),
    "Loft": (loft, dict(res=512, maxd=2.5)),
    "Dovecote": (dovecote, dict(res=1024, maxd=3)),
    "Lane": (lane, dict(res=512, maxd=1.0, ao=0.15, rays=4)),
    "Lantern": (lantern, dict(res=256, maxd=1.5)),
    "SpotSill": (spot_sill, dict(res=256, maxd=1.5, ground=None)),
    "ShutterL": (lambda: shutter("L"), dict(res=256, maxd=0.8, ground=None)),
    "ShutterR": (lambda: shutter("R"), dict(res=256, maxd=0.8, ground=None)),
}


def bake(name):
    fn, o = BUILDERS[name]
    node = fn()
    nd = kit.bake(node, o.get("res", 512), ground=o.get("ground", 0.0), ao_strength=o.get("ao", 0.36), rays=o.get("rays", 10),
                  maxd=o.get("maxd", 3.0))
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "wb") as fh:
        pickle.dump(nd, fh)
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    assert len(nd["f"]) <= 20000
    return nd


def load(name):
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
        return pickle.load(fh)


def export():
    nodes = [load(n) for n in BUILDERS]
    tris = kit.export(nodes, os.path.join(OUT, "roost.glb"))
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(OUT, "roost.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print(f"roost.glb: {len(nodes)} nodes, {tris} tris, {os.path.getsize(os.path.join(OUT, 'roost.glb')) / 1e6:.1f} MB")


def render():
    """reviews/renders/roost_v3.png: the Post Office close, the 4 tiers side by side (close), the row from flying height."""
    from PIL import Image
    os.makedirs(REN, exist_ok=True)
    N = {n: load(n) for n in BUILDERS}
    g = preview.ground_disc(70, center=(0, 0, 0))
    po = [preview.inst(N["PostOffice"]), g]
    a = preview.render(po, (-26, 16, -40), (0, 12, -4), 960, 640, 50, shadow_center=(0, 10, 0), shadow_ext=40)
    tiers = []
    for i, n in enumerate(("Twig", "Nest", "Loft", "Dovecote")):
        x = (i - 1.5) * 26
        tiers += [preview.inst(N["Plot"], None, (x, 0, 0)), preview.inst(N["NamePost"], None, (x + 10, 0, -11)), preview.inst(N[n], None, (x, 0, 0))]
    b = preview.render(tiers + [preview.ground_disc(70)], (-8, 26, -62), (0, 6, 0), 960, 640, 50, shadow_center=(0, 5, 0), shadow_ext=60)
    # the row: Post Office at x -132 facing -X (west), plots in 2 rows of 6, the lane between (world-ish frame: x east, z south)
    row = [preview.inst(N["PostOffice"], rotY(90), (-132, 0, 0))]
    tierof = ["Dovecote", "Twig", "Nest", "Loft", "Twig", "Nest", "Loft", "Twig", "Dovecote", "Nest", "Twig", "Loft"]
    k = 0
    for r, z in ((1, -32), (2, 32)):
        for i in range(6):
            x = -80 + i * 44
            R = rotY(0 if r == 1 else 180)
            row.append(preview.inst(N["Plot"], R, (x, 0, z)))
            row.append(preview.inst(N["NamePost"], R, np.array([x, 0, z]) + R @ np.array([10, 0, -11])))
            row.append(preview.inst(N[tierof[k]], R, (x, 0, z)))
            k += 1
    for i in range(5):
        row.append(preview.inst(N["Lane"], None, (-100 + i * 60, 0, 0)))
    for i in range(6):
        row.append(preview.inst(N["Lantern"], None, (-58 + i * 44, 0, 8.5)))
    row.append(preview.ground_disc(200, center=(20, 0, 0)))
    c = preview.render(row, (-230, 150, 160), (0, 0, 0), 960, 640, 50, shadow_center=(0, 0, 0), shadow_ext=200)
    d = preview.render(tiers + [preview.ground_disc(70)], (30, 9, -22), (14, 6, 0), 960, 640, 50, shadow_center=(0, 5, 0), shadow_ext=60)
    out = Image.new("RGB", (1920, 1280))
    for i, im in enumerate((a, b, c, d)):
        out.paste(im, ((i % 2) * 960, (i // 2) * 640))
    out.save(os.path.join(REN, "roost_v3.png"))
    print("preview -> reviews/renders/roost_v3.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--render-only", action="store_true")
    a = ap.parse_args()
    if not a.render_only:
        for n in [x for x in a.only.split(",") if x] or list(BUILDERS):
            bake(n)
        if all(os.path.exists(os.path.join(OUT, "nodes", n + ".pkl")) for n in BUILDERS):
            export()
    if not a.no_render:
        render()


if __name__ == "__main__":
    main()
