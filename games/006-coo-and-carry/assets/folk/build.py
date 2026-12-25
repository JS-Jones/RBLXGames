#!/usr/bin/env python3
"""The 12 recipients as textured meshes (game 006, "Folk" pack). Owner: world-builder.

Storybook toy people (style.md v2 "The 12 recipients"): head = 1/3 of the height, stubby body, mitten hands with a
thumb, big round eyes. Per person the nodes are <Id>_Body, <Id>_Head, <Id>_ArmL, <Id>_ArmR (+ <Id>_Legs for full
body); one shared "Pupils" node (both pupils) for everyone. Expressions are the transparent face card (SurfaceGui):
the face data here is THE source for both Luau (generated block FOLKDATA in src/shared/Models/Townsfolk.luau) and the
PIL previews, so what you see in people_v2_*.png is what the game draws.

Frame: figure model space, +Y up, facing -Z, studs. Window figures: y 0 = the sill top (waist). Full body: y 0 = feet.
Joint pivots (head, shoulders) per person go to the Luau block.

    python3 games/006-coo-and-carry/assets/folk/build.py                       # all 12, export, previews, Luau block
    python3 .../folk/build.py --only GrannyPip,BakerCrumble,Barnaby            # a subset (previews only, no export)
"""
import argparse
import os
import pickle
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "wb"))
import kit  # noqa: E402
from kit import sdf, rgb, Shape  # noqa: E402

OUT = os.path.join(HERE, "out")
REN = os.path.abspath(os.path.join(HERE, "..", "..", "reviews", "renders"))
LUAU = os.path.abspath(os.path.join(HERE, "..", "..", "src", "shared", "Models", "Townsfolk.luau"))

C = dict(
    Cream=rgb(250, 240, 218), Ink=rgb(44, 36, 60), White=rgb(250, 250, 246), PostBlue=rgb(52, 96, 200),
    Lavender=rgb(150, 112, 226), Toast=rgb(245, 140, 44), SeaTeal=rgb(24, 184, 178), Rose=rgb(246, 110, 170),
    Cheese=rgb(255, 206, 60), Navy=rgb(40, 52, 96), Leaf=rgb(60, 156, 72), Straw=rgb(220, 180, 110),
    Brass=rgb(210, 162, 60), Bark=rgb(108, 76, 52), Smoke=rgb(232, 234, 238), CoinGold=rgb(255, 196, 40),
    Wood=rgb(214, 160, 100), Pink=rgb(255, 150, 160), Silver=rgb(205, 214, 228), Leather=rgb(150, 96, 58),
)
SKIN = [rgb(255, 220, 192), rgb(240, 190, 150), rgb(210, 154, 110), rgb(160, 110, 74), rgb(110, 74, 50)]

HEAD_R = (1.3, 1.25, 1.2)
EYE = (0.45, 0.12, -1.06)      # eye white centre offset from the head centre (x mirrored)
EYE_R = (0.34, 0.42, 0.3)
CARD_Z = -1.39                 # face card plane offset from the head centre (z)
CARD_W = 2.6
VER = "v3"


def V(*a):
    return np.array(a, np.float64)


def torus_z(p, c, R, r):
    """Torus facing -Z (ring in the XY plane) centred at c."""
    q = p - np.asarray(c, np.float32)
    a = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) - R
    return np.sqrt(a * a + q[:, 2] ** 2) - r


def torus_y(p, c, R, r):
    """Torus lying flat (ring in the XZ plane) centred at c."""
    q = p - np.asarray(c, np.float32)
    a = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - R
    return np.sqrt(a * a + q[:, 1] ** 2) - r


def unit(v):
    v = np.asarray(v, np.float64)
    return v / np.linalg.norm(v)


# ---------------------------------------------------------------- person rig description
class Person:
    def __init__(self, pid, skin, outfit, full=False, H=(0, 3.65, 0), torso=(1.2, 1.35, 0.95), arm_len=1.0,
                 shoulder=1.25, hunch=0.0):
        self.id = pid
        self.skin = SKIN[skin - 1]
        self.outfit = outfit
        self.full = full
        self.leg = 1.8 if full else 0.0
        self.H = V(*H) + V(0, self.leg, 0)
        self.torso = torso
        self.arm_len = arm_len
        self.S = {s: V(s * shoulder, 2.0 * (torso[1] / 1.35) + self.leg, 0.0 + hunch * 0.2) for s in (-1, 1)}
        self.neck = V(0, self.H[1] - 1.1, self.H[2] * 0.6)
        self.head_extra = []      # (fn, colour, k)
        self.body_extra = []
        self.arm_extra = {-1: [], 1: []}
        self.legs_extra = []
        self.skin_pat = None
        self.body_pat = None
        self.arm_pat = None
        self.sleeve = outfit
        self.hair = None          # hair colour for brows on the card (unused: card brows are Ink)

    def rest_dir(self, s):
        return unit((0.3 * s, -1.0, -0.16))

    def hand(self, s):
        return self.S[s] + self.rest_dir(s) * (1.75 * self.arm_len)

    # ---- shapes
    def head_shape(self):
        H = self.H
        s = Shape()
        s.add(lambda p: sdf.ell(p, H, HEAD_R), self.skin, pat=self.skin_pat)
        s.add(lambda p: sdf.ell(p, H + V(0, -0.12, -0.5), (1.05, 1.0, 0.82)), self.skin, k=0.25, pat=self.skin_pat)  # face plate
        s.add(lambda p: sdf.sph(p, H + V(0, -0.14, -1.3), 0.3), self.skin * V(1.0, 0.9, 0.88), k=0.08)   # nose
        for x in (-1, 1):
            s.add(lambda p, x=x: sdf.ell(p, H + V(1.24 * x, 0.0, 0.08), (0.2, 0.32, 0.26)), self.skin * 0.95, k=0.08)
            s.add(lambda p, x=x: sdf.ell(p, H + V(EYE[0] * x, EYE[1], EYE[2]), EYE_R), C["White"], k=0.04)
        s.add(lambda p: sdf.cyl(p, self.neck - V(0, 0.4, 0), self.neck + V(0, 0.5, 0), 0.55), self.skin, k=0.15)
        for fn, col, k in self.head_extra:
            s.add(fn, col, k=k)
        return s

    def body_shape(self):
        tx, ty, tz = self.torso
        L = self.leg
        s = Shape()
        bp = self.body_pat or fabric()
        s.add(lambda p: sdf.ell(p, V(0, ty * 0.88 + L, 0), (tx, ty, tz)), self.outfit, pat=bp)
        s.add(lambda p: sdf.ell(p, V(0, ty * 1.5 + L, 0.05), (tx * 1.06, 0.5, tz * 0.85)), self.outfit, k=0.35, pat=bp)
        # collar ring at the neck and two soft fold creases at the waist front
        s.add(lambda p: torus_y(p, V(0, ty * 1.95 + L, self.H[2] * 0.4), 0.62, 0.16), self.outfit * 0.9, k=0.08, pat=bp)

        if not self.full:
            s.add(lambda p: sdf.cyl(p, V(0, -0.4, 0), V(0, 0.25, 0), tx * 0.86), self.outfit, k=0.55, pat=self.body_pat or fabric())
        for fn, col, k in self.body_extra:
            s.add(fn, col, k=k)
        return s

    def arm_shape(self, s_):
        S = self.S[s_]
        d = self.rest_dir(s_)
        el = S + d * (1.3 * self.arm_len)
        hc = self.hand(s_)
        sh = Shape()
        sh.add(lambda p: sdf.cap(p, S + d * 0.1, el, 0.36, 0.32), self.sleeve, pat=self.arm_pat or fabric())
        sh.add(lambda p: sdf.cyl(p, el - d * 0.05, el + d * 0.12, 0.36) - 0.03, self.sleeve * 0.85, k=0.04)
        sh.add(lambda p: sdf.ell(p, hc, (0.42, 0.46, 0.36)), self.skin, k=0.1)
        side = unit(np.cross(d, V(0, 0, 1))) * -s_
        th = hc + side * 0.0 + V(0, 0, -0.32) + d * -0.05
        sh.add(lambda p: sdf.cap(p, hc + V(0, 0.05, -0.15), th + V(0, 0.18, -0.08), 0.14), self.skin, k=0.08)  # thumb
        for fn, col, k in self.arm_extra[s_]:
            sh.add(fn, col, k=k)
        return sh

    def legs_shape(self):
        s = Shape()
        for x in (-1, 1):
            s.add(lambda p, x=x: sdf.cap(p, V(0.5 * x, 0.5, 0), V(0.48 * x, 1.9, 0), 0.5, 0.55), self.outfit)
            s.add(lambda p, x=x: sdf.ell(p, V(0.52 * x, 0.32, -0.2), (0.52, 0.34, 0.75)), C["Ink"], k=0.1)     # boots
        for fn, col, k in self.legs_extra:
            s.add(fn, col, k=k)
        return s


# ---------------------------------------------------------------- shared helpers for costumes
def hair_cap(P, col, front=0.42, back=0.1, scale=(1.36, 1.05, 1.28), dy=0.3):
    H = P.H

    def fn(p):
        e = sdf.ell(p, H + V(0, dy, 0.08), scale)
        keep = np.minimum((H[1] + front) - p[:, 1], (H[2] + back) - p[:, 2])
        return np.maximum(e, keep)
    return (fn, col, 0.05)


def blush(P, amount=0.35):
    H = P.H

    def pat(p, n, cc):
        out = cc.copy()
        for x in (-1, 1):
            d = np.linalg.norm((p - (H + V(0.78 * x, -0.32, -0.9))) / V(0.32, 0.22, 0.3), axis=1)
            w = np.clip(1 - d, 0, 1) * amount
            out = out * (1 - w[:, None]) + C["Pink"] * w[:, None]
        return out
    return pat


def freckles(P):
    H = P.H
    base = blush(P, 0.18)

    def pat(p, n, cc):
        out = base(p, n, cc)
        for x in (-1, 1):
            for dx, dy in ((0.0, 0.0), (0.17, 0.08), (-0.15, 0.1), (0.1, -0.13), (-0.05, -0.16), (0.24, -0.08)):
                c = H + V((0.72 + dx) * x, -0.18 + dy, -0.95)
                d = np.linalg.norm(p - c, axis=1)
                out[d < 0.055] = C["Bark"] * 1.1
        return out
    return pat


def stripes(base, other, period, width, axis=1):
    def pat(p, n, cc):
        out = cc.copy()
        m = ((p[:, axis] / period) % 1) < width
        out[m] = other
        return out
    return pat


def fabric(scale=1.0):
    """Painted cloth: a fine weave, soft vertical drape shading and a few fold creases (no geometric noise)."""
    def pat(p, n, cc):
        q = p.astype(np.float32)
        weave = np.sin(p[:, 0] * 55 * scale) * np.sin(p[:, 1] * 55 * scale) * 0.025
        drape = sdf.fbm(np.stack([q[:, 0] * 2.5, q[:, 1] * 0.35, q[:, 2] * 2.5], 1), 0.6, 2, 21) * 0.09
        crease = np.clip(1 - np.abs(sdf.vnoise(np.stack([q[:, 0] * 3, q[:, 1] * 0.6, q[:, 2] * 3], 1), 0.5, 23)) * 9, 0, 1) * 0.08
        return cc * (1 + weave + drape - crease)[:, None]
    return pat


def knit(cc_dark=0.85):
    """Stockinette: columns of little V stitches (rows 0.12, columns 0.14 studs), soft and low contrast."""
    def pat(p, n, cc):
        a = np.arctan2(p[:, 0], p[:, 2]) * 1.0
        col = (a * 7.5) % 1
        row = (p[:, 1] / 0.12 + np.abs(col - 0.5) * 1.2) % 1
        k = (np.abs(col - 0.5) > 0.42) * 0.6 + (row < 0.22) * 1.0
        return cc * (1 - np.clip(k, 0, 1) * (1 - cc_dark))[:, None]
    return pat


def buttons(cols, ys, x=0.0, r=0.11, z=None):
    out = []
    for y in ys:
        for xx in (cols if isinstance(cols, (list, tuple)) else [cols]):
            out.append((xx, y))
    return out


# ---------------------------------------------------------------- the 12 people
def granny_pip():
    P = Person("GrannyPip", 1, C["Cream"], H=(0, 3.42, -0.3), torso=(1.1, 1.2, 0.95), arm_len=0.92, shoulder=1.15, hunch=1)
    H = P.H
    P.skin_pat = blush(P, 0.4)
    hair = C["White"] * 0.96

    def strands(p, n, cc):
        # combed strands: fine darker lines running up the head into a swirl round the bun
        q = p - (H + V(0, 1.38, 0.32))
        ang = np.arctan2(q[:, 0], q[:, 2]) + q[:, 1] * 2.2
        line = np.abs(((ang / (2 * np.pi) * 26) % 1) - 0.5) < 0.12
        out = cc.copy()
        out[line] = out[line] * 0.86
        return out
    P.head_extra.append((hair_cap(P, hair, front=0.5, back=0.05)[0], hair, 0.05))
    P.head_extra.append((lambda p: sdf.sph(p, H + V(0, 1.38, 0.32), 0.68), hair, 0.06))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.92, 0.3), H + V(0, 1.02, 0.3), 0.5), C["Lavender"], 0.02))
    for a, b in ((V(-0.62, 1.72, 0.12), V(0.2, 1.3, 0.4)), (V(0.6, 1.75, 0.1), V(-0.2, 1.3, 0.45))):   # hair pins
        P.head_extra.append((lambda p, a=a, b=b: sdf.cap(p, H + a, H + b, 0.045), C["Brass"], 0.0))
        P.head_extra.append((lambda p, a=a: sdf.sph(p, H + a, 0.1), C["Brass"] * 1.1, 0.0))
    P.hair_pat = strands
    for x in (-1, 1):   # round brass glasses
        P.head_extra.append((lambda p, x=x: torus_z(p, H + V(EYE[0] * x, EYE[1], -1.34), 0.37, 0.055), C["Brass"], 0.0))
    P.head_extra.append((lambda p: sdf.cap(p, H + V(-0.1, 0.16, -1.42), H + V(0.1, 0.16, -1.42), 0.05), C["Brass"], 0.0))
    # blouse: lace collar + pearl buttons; a white apron with rose sprigs
    P.body_extra.append((lambda p: sdf.ell(p, V(0, 2.3, -0.35), (0.75, 0.2, 0.62)), C["White"], 0.05))
    for y in (0.55, 0.95):
        P.body_extra.append((lambda p, y=y: sdf.sph(p, V(0.0, y, -0.98), 0.09), C["White"], 0.02))

    def sprigs(p, n, cc):
        out = cc.copy()
        cell = np.floor(p[:, [0, 1]] / 0.32)
        f = p[:, [0, 1]] / 0.32 - cell - 0.5
        dot = (f ** 2).sum(1) < 0.05
        out[dot] = C["Rose"]
        out[(f[:, 0] - 0.18) ** 2 + (f[:, 1] + 0.1) ** 2 < 0.012] = C["Leaf"]
        return out
    P.body_extra.append((lambda p: np.maximum(sdf.ell(p, V(0, 0.55, -0.15), (1.0, 0.9, 0.9)), -0.35 - (-p[:, 2])), C["White"] * 0.97, 0.03))
    P.apron_pat = sprigs
    P.apron_index = -1
    # Lavender knitted shawl with a fringe
    sh = C["Lavender"]
    P.shawl = len(P.body_extra)
    P.body_extra.append((lambda p: sdf.ell(p, V(0, 1.95, 0.05), (1.32, 0.62, 1.08)), sh, 0.12))
    P.body_extra.append((lambda p: sdf.cap(p, V(0, 1.9, -0.75), V(0, 0.95, -0.98), 0.4, 0.12), sh, 0.25))
    fringe = []
    for i in range(23):   # short thin tassels round the shawl's lower edge
        a = np.radians(-150 + i * 13.6)
        if abs(np.degrees(a)) < 16:
            continue
        c = V(np.sin(a) * 1.3, 1.4, -np.cos(a) * 1.05 + 0.05)
        fringe.append(c)
    for c in (V(-0.12, 0.92, -1.06), V(0.0, 0.86, -1.08), V(0.12, 0.92, -1.06)):
        fringe.append(c)

    def tassels(p):
        d = None
        for c in fringe:
            v = sdf.cap(p, c, c - V(0, 0.28, 0), 0.04, 0.025)
            d = v if d is None else np.minimum(d, v)
        return d
    P.body_extra.append((tassels, C["Toast"] * 0.95, 0.0))
    P.knit_ids = (P.shawl, P.shawl + 1)
    P.sleeve = C["Lavender"]
    P.arm_pat = knit()
    # knitting needles + a Toast scarf hanging off them (right hand)
    hc = P.hand(1)
    P.arm_extra[1] += [
        (lambda p: sdf.cap(p, hc + V(-0.5, -0.1, -0.35), hc + V(0.45, 1.05, -0.45), 0.06), C["Brass"], 0.0),
        (lambda p: sdf.cap(p, hc + V(0.4, -0.1, -0.35), hc + V(-0.45, 1.0, -0.5), 0.06), C["Brass"], 0.0),
        (lambda p: sdf.rbox(p, hc + V(0.0, -0.75, -0.52), V(0.34, 0.6, 0.07), 0.06), C["Toast"], 0.0),
        (lambda p: sdf.sph(p, hc + V(0.0, 1.12, -0.48), 0.1), C["Rose"], 0.0),
    ]
    return P


def baker_crumble():
    P = Person("BakerCrumble", 2, C["White"], H=(0, 3.95, 0), torso=(1.48, 1.45, 1.15), shoulder=1.45)
    H = P.H
    P.skin_pat = blush(P, 0.25)
    P.head_extra.append(hair_cap(P, C["Bark"], front=0.0, back=0.3, scale=(1.36, 0.9, 1.26), dy=0.0))
    # very tall puffy chef hat
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.74, 0.05), H + V(0, 1.4, 0.05), 1.12) - 0.06, C["White"], 0.06))
    puffs = [V(0, 2.2, 0.05), V(-0.62, 1.95, 0.1), V(0.62, 1.95, 0.1), V(0, 1.95, -0.6), V(0, 1.95, 0.7), V(0, 2.75, 0.05)]
    for c in puffs:
        P.head_extra.append((lambda p, c=c: sdf.sph(p, H + c, 0.82), C["White"], 0.35))
    # curled moustache (two swirls under the nose)
    for x in (-1, 1):
        P.head_extra.append((lambda p, x=x: sdf.cap(p, H + V(0.05 * x, -0.5, -1.36), H + V(0.7 * x, -0.4, -1.12), 0.2, 0.11), C["Bark"], 0.06))
        P.head_extra.append((lambda p, x=x: sdf.sph(p, H + V(0.8 * x, -0.2, -1.02), 0.14), C["Bark"], 0.08))
    # double-breasted chef jacket: 2 columns of buttons + PostBlue neckerchief
    for x, y in buttons([-0.45, 0.45], [0.7, 1.3, 1.9]):
        P.body_extra.append((lambda p, x=x, y=y: sdf.sph(p, V(x, y, -1.08 - 0.05 * (y > 1.5)), 0.12), C["Cream"] * 0.8, 0.02))
    P.body_extra.append((lambda p: sdf.ell(p, V(0, 2.45, -0.1), (0.95, 0.3, 0.85)), C["PostBlue"], 0.12))
    P.body_extra.append((lambda p: sdf.cap(p, V(0, 2.35, -0.85), V(0.15, 1.85, -1.05), 0.22, 0.1), C["PostBlue"], 0.1))

    def flour(p, n, cc):
        out = cc.copy()
        m = sdf.vnoise(p.astype(np.float32), 0.12, 4) > 0.55
        out[m] = out[m] * 0.92
        return out
    P.arm_pat = flour
    hc = P.hand(1)
    # rolling pin held up like a trophy (along x through the fist)
    P.arm_extra[1] += [
        (lambda p: sdf.cyl(p, hc + V(-0.95, 0.05, -0.1), hc + V(0.95, 0.05, -0.1), 0.3) - 0.04, C["Wood"], 0.0),
        (lambda p: sdf.cap(p, hc + V(-1.5, 0.05, -0.1), hc + V(-0.95, 0.05, -0.1), 0.12), C["Wood"] * 0.85, 0.03),
        (lambda p: sdf.cap(p, hc + V(0.95, 0.05, -0.1), hc + V(1.5, 0.05, -0.1), 0.12), C["Wood"] * 0.85, 0.03),
    ]
    return P


def barnaby():
    P = Person("Barnaby", 2, C["SeaTeal"], H=(0, 3.3, 0), torso=(1.0, 1.1, 0.85), arm_len=0.85, shoulder=1.05)
    H = P.H
    P.skin_pat = freckles(P)
    P.head_extra.append(hair_cap(P, C["Toast"], front=0.45, back=0.0, scale=(1.36, 1.05, 1.28), dy=0.25))
    # spiky Toast hair poking out under the cap's front edge and sides
    for a in (-60, -30, 0, 30, 60):
        r = np.radians(a)
        b = H + V(np.sin(r) * 1.05, 0.62, -np.cos(r) * 1.0)
        tip = H + V(np.sin(r) * 1.55, 0.55, -np.cos(r) * 1.42)
        P.head_extra.append((lambda p, b=b, tip=tip: sdf.cap(p, b, tip, 0.2, 0.04), C["Toast"] * 0.92, 0.08))
    # cap worn backwards: Toast dome + brim at the back
    cap = C["Toast"] * V(1.0, 0.82, 0.75)
    P.head_extra.append((lambda p: np.maximum(sdf.ell(p, H + V(0, 0.72, 0.05), (1.38, 0.95, 1.32)), (H[1] + 0.7) - p[:, 1]), cap, 0.04))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 0.78, 1.45), (0.85, 0.1, 0.62)), cap * 0.85, 0.06))
    P.head_extra.append((lambda p: sdf.sph(p, H + V(0, 1.66, 0.05), 0.13), cap * 0.85, 0.05))
    P.body_pat = stripes(C["SeaTeal"], C["Cream"], 0.42, 0.38)
    P.arm_pat = P.body_pat
    hc = P.hand(1)
    def holes(p, n, cc):
        out = cc.copy()
        for k in range(4):
            c = hc + V(0, 0.1 + k * 0.28, -0.64)
            out[np.linalg.norm((p - c) * V(1, 1, 0.35), axis=1) < 0.075] = C["Ink"]
        return out
    P.whistle_pat = holes
    P.arm_extra[1] += [
        (lambda p: sdf.cyl(p, hc + V(0, -0.35, -0.42), hc + V(0, 1.25, -0.52), 0.19) - 0.03, C["Cheese"], 0.0),
        (lambda p: sdf.cap(p, hc + V(0, -0.35, -0.42), hc + V(0, -0.62, -0.42), 0.2, 0.3), C["Cheese"], 0.04),
        (lambda p: sdf.rbox(p, hc + V(0, 1.42, -0.53), V(0.15, 0.2, 0.1), 0.07), C["PostBlue"], 0.02),
    ]
    return P


def postmaster_gus():
    P = Person("PostmasterGus", 3, C["PostBlue"], H=(0, 3.95, -0.2), torso=(1.05, 1.55, 0.9), shoulder=1.15, hunch=1)
    H = P.H
    P.skin_pat = blush(P, 0.2)
    P.head_extra.append(hair_cap(P, C["Smoke"], front=-0.1, back=0.35, scale=(1.36, 0.95, 1.26), dy=0.0))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.72, 0.05), H + V(0, 1.25, 0.05), 1.3) - 0.05, C["PostBlue"], 0.05))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.28, 0.05), (1.45, 0.32, 1.42)), C["PostBlue"], 0.1))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 0.74, -1.3), (1.0, 0.1, 0.55)), C["Navy"], 0.06))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.02, -1.3), (0.3, 0.22, 0.08)), C["CoinGold"], 0.03))
    for x in (-1, 1):   # walrus moustache
        P.head_extra.append((lambda p, x=x: sdf.cap(p, H + V(0.08 * x, -0.4, -1.18), H + V(0.68 * x, -0.72, -0.96), 0.24, 0.12), C["Cream"], 0.1))
        P.head_extra.append((lambda p, x=x: torus_z(p, H + V(EYE[0] * x, EYE[1], -1.24), 0.3, 0.04), C["Brass"], 0.0))
    for y in (0.6, 1.2, 1.8):
        P.body_extra.append((lambda p, y=y: sdf.sph(p, V(0, y, -0.98), 0.1), C["Brass"], 0.02))
    P.body_extra.append((lambda p: sdf.ell(p, V(0.55, 2.2, -0.88), (0.22, 0.26, 0.06)), C["CoinGold"], 0.03))
    # mailbag strap across the chest
    P.body_extra.append((lambda p: np.maximum(np.abs((p - V(0, 1.5, 0).astype(np.float32)) @ unit((0.7, -0.7, 0)).astype(np.float32)) - 0.2,
                                              np.abs(sdf.ell(p, V(0, 1.4, 0), (1.12, 1.7, 0.98))) - 0.07), C["Leather"], 0.05))
    hc = P.hand(1)
    P.arm_extra[1].append((lambda p: sdf.rbox(p, hc + V(0.15, -0.5, -0.2), V(0.5, 0.42, 0.25), 0.12), C["Leather"], 0.03))
    return P


def farmer_oats():
    P = Person("FarmerOats", 4, C["Leaf"], full=True, H=(0, 3.65, 0), torso=(1.4, 1.25, 1.05), shoulder=1.4)
    H = P.H
    P.skin_pat = blush(P, 0.2)
    P.head_extra.append(hair_cap(P, C["Bark"], front=0.1, back=0.3, dy=0.0))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.8, 0), H + V(0, 1.0, 0), 2.3) - 0.05, C["Straw"], 0.05))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.2, 0.05), (1.25, 0.6, 1.2)), C["Straw"], 0.15))
    P.head_extra.append((lambda p: sdf.cap(p, H + V(0.1, -0.55, -1.15), H + V(0.85, -0.75, -1.6), 0.04), C["Straw"] * 1.1, 0.0))

    def check(p, n, cc):
        m = ((np.floor(p[:, 0] / 0.3) + np.floor(p[:, 1] / 0.3)) % 2) == 0
        out = cc.copy()
        out[m] = out[m] * 0.8
        return out
    P.body_pat = check
    P.arm_pat = check
    L = P.leg
    # PostBlue dungarees: bib + straps over the shirt, legs node is PostBlue too
    P.body_extra.append((lambda p: np.maximum(sdf.ell(p, V(0, 1.0 + L, 0), (1.45, 1.1, 1.1)), p[:, 1] - (1.55 + L)), C["PostBlue"], 0.04))
    P.body_extra.append((lambda p: sdf.rbox(p, V(0, 1.7 + L, -0.95), V(0.6, 0.5, 0.12), 0.08), C["PostBlue"], 0.06))
    for x in (-1, 1):
        P.body_extra.append((lambda p, x=x: sdf.cap(p, V(0.5 * x, 2.1 + L, -0.98), V(0.75 * x, 2.6 + L, 0.4), 0.12), C["PostBlue"], 0.05))
        P.body_extra.append((lambda p, x=x: sdf.sph(p, V(0.48 * x, 2.05 + L, -1.06), 0.09), C["Brass"], 0.02))
    P.outfit_legs = C["PostBlue"]
    hc = P.hand(1)
    tc = hc + V(0.1, -0.2, -1.05)
    P.arm_extra[1] += [
        (lambda p: sdf.ell(p, tc, (0.9, 0.85, 0.9)), C["White"], 0.0),
        (lambda p: sdf.cap(p, tc + V(0, -0.8, 0), tc + V(0, -1.35, 0), 0.12, 0.02), C["White"] * 0.9, 0.1),
        (lambda p: sdf.cap(p, tc + V(0, 0.7, 0), tc + V(-0.35, 1.6, 0.1), 0.15, 0.05), C["Leaf"], 0.1),
        (lambda p: sdf.cap(p, tc + V(0, 0.7, 0), tc + V(0.4, 1.55, -0.1), 0.15, 0.05), C["Leaf"], 0.1),
    ]

    def turnip(p, n, cc):
        out = cc.copy()
        t = np.clip((p[:, 1] - (tc[1] + 0.05)) / 0.6, 0, 1)
        purple = rgb(170, 80, 170)
        out = out * (1 - t[:, None]) + purple * t[:, None]
        return out
    P.arm_extra_pat = turnip
    return P


def baker_dough():
    P = Person("BakerDough", 5, C["Rose"], H=(0, 3.55, 0), torso=(1.45, 1.2, 1.15), shoulder=1.4)
    H = P.H
    P.head_extra.append(hair_cap(P, C["Ink"], front=0.0, back=0.3, scale=(1.36, 0.9, 1.26), dy=0.0))
    # short floppy Toast chef hat (leans to one side)
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.74, 0.05), H + V(0, 1.15, 0.05), 1.15) - 0.05, C["Toast"], 0.06))
    for c in (V(0.3, 1.45, 0.05), V(0.85, 1.25, 0.1), V(-0.4, 1.35, 0.1)):
        P.head_extra.append((lambda p, c=c: sdf.sph(p, H + c, 0.75), C["Toast"], 0.35))
    # flour-dusted white apron
    L = P.leg

    def apron(p, n, cc):
        out = cc.copy()
        m = sdf.vnoise(p.astype(np.float32), 0.18, 9) > 0.35
        out[m] = C["White"] * 0.97
        return out
    P.body_extra.append((lambda p: np.maximum(sdf.ell(p, V(0, 1.05, -0.12), (1.38, 1.25, 1.12)), (-0.2) - (-p[:, 2])), C["White"] * 0.94, 0.03))
    P.body_pat = None
    P.apron_pat = apron
    hc = P.hand(1)
    P.arm_extra[1] += [
        (lambda p: sdf.cap(p, hc + V(0, -0.3, -0.3), hc + V(0, 1.4, -0.45), 0.09), C["Wood"], 0.0),
        (lambda p: sdf.ell(p, hc + V(0, 1.65, -0.45), (0.3, 0.4, 0.14)), C["Wood"], 0.06),
    ]
    del L
    return P


def captain_flounder():
    P = Person("CaptainFlounder", 2, C["Toast"], full=True, H=(0, 3.75, 0), torso=(1.55, 1.35, 1.25), shoulder=1.55)
    H = P.H
    P.skin_pat = blush(P, 0.3)
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.74, 0.05), H + V(0, 1.25, 0.05), 1.25) - 0.05, C["Navy"], 0.05))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.15, 0.1), (1.5, 0.4, 1.45)), C["White"], 0.12))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 0.76, -1.3), (1.0, 0.1, 0.5)), C["Ink"], 0.06))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 0.95, -1.28), (0.25, 0.25, 0.08)), C["Brass"], 0.03))
    # huge Cream beard covering the jaw and chest
    P.head_extra.append((lambda p: np.maximum(sdf.ell(p, H + V(0, -0.85, -0.55), (1.35, 1.2, 0.95)), (p[:, 1] - (H[1] - 0.3))), C["Cream"], 0.2))
    for x in (-1, 1):
        P.head_extra.append((lambda p, x=x: sdf.cap(p, H + V(0.05 * x, -0.38, -1.22), H + V(0.6 * x, -0.42, -1.05), 0.2, 0.1), C["Cream"], 0.1))
    L = P.leg
    ty = P.torso[1]
    P.body_extra.append((lambda p: np.maximum(np.abs(sdf.ell(p, V(0, ty * 0.88 + L, 0), (1.57, 1.37, 1.27))) - 0.07,
                                              np.abs(p[:, 1] - (0.75 + L)) - 0.13), C["Straw"] * 0.9, 0.04))   # rope belt
    for y in (1.5, 2.0):
        P.body_extra.append((lambda p, y=y: sdf.sph(p, V(0.35, y + L, -1.22), 0.1), C["Brass"], 0.02))
    P.outfit_legs = C["Navy"]
    hc = P.hand(1)
    P.arm_extra[1] += [
        (lambda p: sdf.cyl(p, hc + V(0, -0.1, -0.2), hc + V(0, 0.1, -1.9), 0.2) - 0.02, C["Brass"], 0.0),
        (lambda p: sdf.cyl(p, hc + V(0, 0.1, -1.6), hc + V(0, 0.12, -2.3), 0.27) - 0.02, C["Brass"] * 0.85, 0.0),
    ]
    return P


def keeper_wick():
    P = Person("KeeperWick", 4, C["Cheese"], H=(0, 4.1, 0), torso=(1.05, 1.6, 0.9), shoulder=1.15, arm_len=1.1)
    H = P.H
    P.head_extra.append(hair_cap(P, C["Bark"], front=0.1, back=0.3, dy=0.0))
    # wide sou'wester: dome + broad brim longer at the back
    P.head_extra.append((lambda p: np.maximum(sdf.ell(p, H + V(0, 0.74, 0.1), (1.42, 1.1, 1.38)), (H[1] + 0.7) - p[:, 1]), C["Cheese"], 0.04))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 0.74, 0.35), (2.0, 0.14, 2.1)), C["Cheese"] * 0.92, 0.12))
    P.body_extra.append((lambda p: sdf.ell(p, V(0, 2.7, -0.05), (0.85, 0.35, 0.75)), C["Navy"], 0.1))   # jumper collar
    for y in (0.7, 1.3, 1.9):
        P.body_extra.append((lambda p, y=y: sdf.cap(p, V(-0.12, y, -0.95), V(0.12, y, -0.95), 0.07), C["Ink"], 0.02))
    hc = P.hand(1)
    lc = hc + V(0, -0.95, -0.3)
    P.arm_extra[1] += [
        (lambda p: sdf.cap(p, hc + V(0, 0, -0.2), lc + V(0, 0.55, 0), 0.05), C["Ink"], 0.0),
        (lambda p: sdf.cyl(p, lc + V(0, -0.45, 0), lc + V(0, 0.45, 0), 0.38) - 0.03, rgb(255, 236, 180), 0.0),
        (lambda p: sdf.cyl(p, lc + V(0, 0.4, 0), lc + V(0, 0.6, 0), 0.45) - 0.03, C["Ink"], 0.02),
        (lambda p: sdf.cyl(p, lc + V(0, -0.6, 0), lc + V(0, -0.4, 0), 0.45) - 0.03, C["Ink"], 0.02),
    ]
    return P


def bess():
    P = Person("Bess", 1, C["SeaTeal"], H=(0, 3.5, 0), torso=(1.1, 1.2, 0.9), shoulder=1.1, arm_len=0.95)
    H = P.H
    P.skin_pat = blush(P, 0.35)
    P.head_extra.append(hair_cap(P, C["Toast"], front=0.55, back=0.0, dy=0.25))
    for x in (-1, 1):   # two big bunches
        P.head_extra.append((lambda p, x=x: sdf.sph(p, H + V(1.55 * x, 0.35, 0.25), 0.72), C["Toast"], 0.2))
        P.head_extra.append((lambda p, x=x: sdf.ell(p, H + V(1.12 * x, 0.45, 0.2), (0.2, 0.28, 0.28)), C["Rose"], 0.03))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.1, 0.1), (0.95, 0.22, 0.6)), C["White"], 0.12))   # frilly cap
    P.body_extra.append((lambda p: np.maximum(sdf.ell(p, V(0, 0.95, -0.12), (1.0, 1.1, 0.92)), 0.2 + p[:, 2]), C["Cream"], 0.03))
    hc = P.hand(1)
    tc = hc + V(0.05, 0.45, -0.75)
    P.arm_extra[1] += [
        (lambda p: sdf.ell(p, tc, (0.62, 0.52, 0.62)), C["Rose"], 0.0),
        (lambda p: sdf.cap(p, tc + V(0.45, 0.0, 0), tc + V(1.0, 0.4, 0), 0.12, 0.08), C["Rose"], 0.08),
        (lambda p: torus_z(p, tc + V(-0.62, 0.05, 0), 0.28, 0.08), C["Rose"], 0.05),
        (lambda p: sdf.sph(p, tc + V(0, 0.6, 0), 0.14), C["White"], 0.05),
    ]
    return P


def madame_brew():
    P = Person("MadameBrew", 5, C["SeaTeal"], H=(0, 4.0, 0), torso=(1.05, 1.55, 0.88), shoulder=1.12)
    H = P.H
    P.head_extra.append(hair_cap(P, C["Ink"], front=0.3, back=0.1, dy=0.15))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.82, 0.05), H + V(0, 0.98, 0.05), 2.55) - 0.05, C["SeaTeal"], 0.05))
    P.head_extra.append((lambda p: sdf.ell(p, H + V(0, 1.22, 0.05), (1.2, 0.55, 1.15)), C["SeaTeal"] * 0.9, 0.15))
    for c, col in ((V(0.95, 1.27, -0.65), C["Rose"]), (V(1.25, 1.17, -0.1), C["Rose"] * 0.9), (V(0.75, 1.12, -0.95), C["White"])):
        P.head_extra.append((lambda p, c=c: sdf.sph(p, H + c, 0.32), col, 0.05))
    for i in range(9):   # pearls
        a = np.radians(-70 + i * 17.5)
        c = V(np.sin(a) * 0.85, 2.85 - np.cos(a) * 0.1 - abs(np.sin(a)) * -0.1, -np.cos(a) * 0.62)
        P.body_extra.append((lambda p, c=c: sdf.sph(p, c, 0.12), C["White"], 0.0))
    P.arm_pat = None
    hc = P.hand(1)
    cc = hc + V(0, 0.45, -0.5)
    P.arm_extra[1] += [
        (lambda p: np.maximum(sdf.cyl(p, cc + V(0, -0.2, 0), cc + V(0, 0.25, 0), 0.32), -sdf.cyl(p, cc + V(0, 0.0, 0), cc + V(0, 0.4, 0), 0.25)), C["White"], 0.0),
        (lambda p: sdf.cyl(p, cc + V(0, -0.3, 0), cc + V(0, -0.22, 0), 0.48), C["White"], 0.03),
        (lambda p: torus_z(p, cc + V(0.38, 0.03, 0), 0.13, 0.05), C["White"], 0.02),
    ]
    P.sleeve = C["SeaTeal"]
    P.glove = True
    return P


def mayor_brie():
    P = Person("MayorBrie", 3, C["Ink"], H=(0, 3.75, 0), torso=(1.45, 1.35, 1.15), shoulder=1.4)
    H = P.H
    P.skin_pat = blush(P, 0.25)
    P.head_extra.append(hair_cap(P, C["Smoke"], front=0.05, back=0.3, dy=0.0))
    for x in (-1, 1):   # mutton-chop whiskers
        P.head_extra.append((lambda p, x=x: sdf.ell(p, H + V(1.08 * x, -0.35, -0.35), (0.35, 0.65, 0.55)), C["Smoke"], 0.15))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.86, 0.05), H + V(0, 1.01, 0.05), 1.85) - 0.04, C["Ink"], 0.04))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.9, 0.05), H + V(0, 3.1, 0.05), 1.1) - 0.06, C["Ink"], 0.05))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 1.1, 0.05), H + V(0, 1.45, 0.05), 1.13), C["CoinGold"], 0.0))
    # CoinGold sash shoulder to hip + chain
    P.body_extra.append((lambda p: np.maximum(np.abs((p - V(0, 1.3, 0).astype(np.float32)) @ unit((0.75, 0.66, 0)).astype(np.float32)) - 0.28,
                                              np.abs(sdf.ell(p, V(0, 1.19, 0), (1.47, 1.37, 1.17))) - 0.06), C["CoinGold"], 0.05))
    P.body_extra.append((lambda p: torus_z(p, V(0, 2.05, -0.98), 0.55, 0.06), C["Brass"], 0.0))
    P.body_extra.append((lambda p: sdf.sph(p, V(0, 1.45, -1.12), 0.2), C["CoinGold"], 0.02))
    hc = P.hand(1)
    mc = hc + V(0, 0.95, -0.35)
    P.arm_extra[1] += [
        (lambda p: sdf.cap(p, hc + V(0, -0.1, -0.25), mc + V(0, -0.5, 0), 0.1), C["Bark"], 0.0),
        (lambda p: torus_z(p, mc, 0.45, 0.09), C["Brass"], 0.0),
        (lambda p: sdf.cyl(p, mc + V(0, 0, -0.03), mc + V(0, 0, 0.03), 0.42), C["Silver"], 0.0),
    ]
    return P


def shepherd_fennel():
    P = Person("ShepherdFennel", 2, C["Straw"], H=(0, 3.6, -0.2), torso=(1.0, 1.3, 0.85), shoulder=1.05, hunch=1)
    H = P.H
    P.skin_pat = blush(P, 0.3)
    P.head_extra.append(hair_cap(P, C["Bark"], front=0.1, back=0.3, dy=0.0))
    P.head_extra.append((lambda p: np.maximum(sdf.ell(p, H + V(0, 0.75, 0.05), (1.4, 1.2, 1.35)), (H[1] + 0.68) - p[:, 1]), C["Lavender"], 0.04))
    P.head_extra.append((lambda p: sdf.cyl(p, H + V(0, 0.68, 0.05), H + V(0, 0.98, 0.05), 1.42) - 0.06, C["Lavender"] * 0.85, 0.05))
    P.head_extra.append((lambda p: sdf.sph(p, H + V(0, 2.1, 0.05), 0.45), C["Cream"], 0.1))
    P.body_extra.append((lambda p: sdf.ell(p, V(0, 2.55, 0), (1.05, 0.38, 0.95)), C["Leaf"], 0.1))
    P.body_extra.append((lambda p: sdf.cap(p, V(0.4, 2.45, -0.85), V(0.55, 1.4, -0.95), 0.24, 0.18), C["Leaf"], 0.1))
    P.body_pat = knit(0.88)
    P.arm_pat = knit(0.88)
    hc = P.hand(1)
    P.arm_extra[1] += [
        (lambda p: sdf.cap(p, hc + V(0, -1.6, -0.2), hc + V(0, 2.6, -0.3), 0.11), C["Bark"], 0.0),
        (lambda p: torus_z(p, hc + V(-0.45, 2.6, -0.3), 0.45, 0.11) + np.maximum(0, (hc[1] + 2.6) - p[:, 1]) * 2, C["Bark"], 0.0),
    ]
    return P


PEOPLE = {f.__name__: f for f in (granny_pip, baker_crumble, postmaster_gus, barnaby, farmer_oats, baker_dough,
                                  captain_flounder, keeper_wick, bess, madame_brew, mayor_brie, shepherd_fennel)}
ORDER = ["GrannyPip", "BakerCrumble", "PostmasterGus", "Barnaby", "FarmerOats", "BakerDough", "CaptainFlounder",
         "KeeperWick", "Bess", "MadameBrew", "MayorBrie", "ShepherdFennel"]
MAKERS = dict(zip(ORDER, [granny_pip, baker_crumble, postmaster_gus, barnaby, farmer_oats, baker_dough, captain_flounder,
                          keeper_wick, bess, madame_brew, mayor_brie, shepherd_fennel]))


# ---------------------------------------------------------------- build
def bounds(shape, lo, hi):
    return lo, hi


def build_person(P):
    t = []
    H = P.H
    hs = P.head_shape()
    if getattr(P, "hair_pat", None):
        base = len(hs.prims) - len(P.head_extra)
        for j in (0, 1):
            fn, col, k, _, mat, cut = hs.prims[base + j]
            hs.prims[base + j] = (fn, col, k, P.hair_pat, mat, cut)
    t.append(kit.node(P.id + "_Head", hs, H + V(-2.7, -2.2, -2.6), H + V(2.7, 3.4, 2.4), 0.035, 2300, 512, smooth=6))
    bs = P.body_shape()
    base = len(bs.prims) - len(P.body_extra)
    if getattr(P, "apron_pat", None):
        j = getattr(P, "apron_index", None)
        j = (len(bs.prims) - 1) if j is None else base + next(i for i, e in enumerate(P.body_extra) if e[1] is not None and np.allclose(e[1], C["White"] * 0.97))
        fn, col, k, _, mat, cut = bs.prims[j]
        bs.prims[j] = (fn, col, k, P.apron_pat, mat, cut)
    for j in getattr(P, "knit_ids", ()):
        fn, col, k, _, mat, cut = bs.prims[base + j]
        bs.prims[base + j] = (fn, col, k, knit(), mat, cut)
    top = 2.0 * P.torso[1] + P.leg + 0.6
    t.append(kit.node(P.id + "_Body", bs, V(-2.2, (P.leg - 0.1) if P.full else -0.5, -2.0), V(2.2, top, 1.8), 0.04, 1500, 512, smooth=6))
    for s_, nm in ((-1, "ArmL"), (1, "ArmR")):
        sh = P.arm_shape(s_)
        if s_ == 1 and getattr(P, "whistle_pat", None):
            i0 = len(sh.prims) - len(P.arm_extra[1])
            fn, col, k, _, mat, cut = sh.prims[i0]
            sh.prims[i0] = (fn, col, k, P.whistle_pat, mat, cut)
        if s_ == 1 and getattr(P, "arm_extra_pat", None):
            fn, col, k, _, mat, cut = sh.prims[len(sh.prims) - len(P.arm_extra[1])]
            sh.prims[len(sh.prims) - len(P.arm_extra[1])] = (fn, col, k, P.arm_extra_pat, mat, cut)
        hc = P.hand(s_)
        lo = np.minimum(P.S[s_], hc) - V(2.0, 2.2, 2.6)
        hi = np.maximum(P.S[s_], hc) + V(2.0, 3.0, 1.6)
        t.append(kit.node(P.id + "_" + nm, sh, lo, hi, 0.035, 700 if s_ == 1 else 420, 256, smooth=5))
    if P.full:
        P.outfit_legs = getattr(P, "outfit_legs", P.outfit)
        ls = P.legs_shape()
        ls.prims = [(fn, P.outfit_legs if (np.allclose(col, P.outfit)) else col, k, pat, m, cut) for fn, col, k, pat, m, cut in ls.prims]
        t.append(kit.node(P.id + "_Legs", ls, V(-1.4, -0.1, -1.2), V(1.4, 2.6, 1.0), 0.04, 600, 256, smooth=3))
    return t


def pupils_node():
    s = Shape()
    for x in (-1, 1):
        c = V(EYE[0] * x, EYE[1] - 0.02, EYE[2] - EYE_R[2] + 0.02)
        s.add(lambda p, c=c: sdf.ell(p, c, (0.18, 0.21, 0.07)), C["Ink"])

    def paint(p, n, m):
        col = np.tile(C["Ink"], (len(p), 1))
        for x in (-1, 1):
            g = V(EYE[0] * x + 0.06, EYE[1] + 0.08, 0)
            d = np.linalg.norm((p[:, :2] - g[:2]) / V(0.06, 0.06), axis=1)
            col[(d < 1) & (n[:, 2] < -0.3)] = C["White"]
        return col, np.ones(len(p))
    # authored relative to the head centre (Luau places it in the head frame)
    return kit.node("Pupils", s, V(-0.9, -0.4, -1.5), V(0.9, 0.6, -1.0), 0.012, 240, 64, smooth=2, paint=paint)


def lid_nodes():
    """One-eye lids authored at the eye centre (origin): LidHalf covers the upper half, LidClosed the whole eye.
    Untextured: Luau tints them skin x 0.95."""
    out = []
    rx, ry, rz = EYE_R[0] + 0.04, EYE_R[1] + 0.04, EYE_R[2] + 0.045

    def half(p):
        e = sdf.ell(p, (0, 0, 0), (rx, ry, rz))
        return np.maximum(e, -0.03 - p[:, 1] + 0.0 * p[:, 0])
    s = Shape().add(half, C["White"])
    out.append(kit.plain("LidHalf", s, (-0.5, -0.2, -0.5), (0.5, 0.6, 0.5), 0.012, 300, smooth=3))
    s2 = Shape().add(lambda p: sdf.ell(p, (0, 0, 0), (rx, ry, rz)), C["White"])
    out.append(kit.plain("LidClosed", s2, (-0.5, -0.6, -0.5), (0.5, 0.6, 0.5), 0.012, 300, smooth=3))
    return out


# ---------------------------------------------------------------- faces (THE source; mirrored into Luau)
# element: [kind, u, v, w, h, rot, colour token, thickness]; u/v/w/h in card fractions (u from the viewer's left)
# kinds: rect, ell, halfU (upper half filled), halfD (lower half filled), arcU / arcD (half-ellipse stroke)
EU = (0.5 - EYE[0] / CARD_W, 0.5 + EYE[0] / CARD_W)
EV = 0.5 - EYE[1] / CARD_W
EW, EH = 2 * EYE_R[0] / CARD_W * 1.05, 2 * EYE_R[1] / CARD_W * 1.05


def both(fn):
    return [fn(u, i) for i, u in enumerate(EU)]


def brows(dv=0.0, tilt=0.0, w=0.17, h=0.042):
    return both(lambda u, i: ["rect", u, EV - 0.185 + dv, w, h, tilt * (1 if i == 0 else -1), "Ink", 0])


FACES = {
    "Neutral": brows() + [["arcD", 0.5, 0.665, 0.26, 0.12, 0, "Ink", 0.034]],
    "BigSmile": brows(-0.035, -12) + [["halfD", 0.5, 0.66, 0.38, 0.3, 0, "Ink", 0], ["rect", 0.5, 0.688, 0.29, 0.052, 0, "White", 0],
                                       ["ell", 0.5, 0.77, 0.16, 0.07, 0, "Tongue", 0],
                                       ["ell", 0.2, 0.64, 0.13, 0.075, 0, "Pink", 0], ["ell", 0.8, 0.64, 0.13, 0.075, 0, "Pink", 0]],
    "O": both(lambda u, i: ["arcU", u, EV - 0.215, 0.19, 0.08, 0, "Ink", 0.036]) + [["ell", 0.5, 0.735, 0.15, 0.2, 0, "Ink", 0]],
    "Frown": brows(0.02, 22, 0.19, 0.05) + [["arcU", 0.5, 0.745, 0.26, 0.12, 0, "Ink", 0.038],
                                            ["ell", 0.2, 0.64, 0.14, 0.08, 0, "Pink", 0], ["ell", 0.8, 0.64, 0.14, 0.08, 0, "Pink", 0]],
    "XEyes": both(lambda u, i: ["rect", u, EV, 0.2, 0.045, 45, "Ink", 0]) + both(lambda u, i: ["rect", u, EV, 0.2, 0.045, -45, "Ink", 0])
    + [["arcU", 0.42, 0.7, 0.09, 0.06, 0, "Ink", 0.03], ["arcD", 0.5, 0.7, 0.09, 0.06, 0, "Ink", 0.03], ["arcU", 0.58, 0.7, 0.09, 0.06, 0, "Ink", 0.03]],
    "Squint": both(lambda u, i: ["arcU", u, EV + 0.03, 0.2, 0.12, 0, "Ink", 0.045])
    + [["halfD", 0.5, 0.65, 0.4, 0.32, 0, "Ink", 0], ["rect", 0.5, 0.679, 0.31, 0.054, 0, "White", 0],
       ["ell", 0.5, 0.77, 0.17, 0.075, 0, "Tongue", 0]],
    "Wobbly": brows(-0.02, -18) + [["arcD", 0.44, 0.67, 0.13, 0.08, 0, "Ink", 0.032], ["arcD", 0.56, 0.67, 0.13, 0.08, 0, "Ink", 0.032]]
    + both(lambda u, i: ["rect", u + (0.035 if i == 0 else -0.035), EV + 0.17, 0.05, 0.2, 0, "Tear", 0]),
    "Flat": both(lambda u, i: ["rect", u, EV + 0.012, EW * 1.0, 0.032, 0, "Ink", 0])
    + brows(0.035, 0, 0.18, 0.045) + [["rect", 0.5, 0.69, 0.22, 0.034, 0, "Ink", 0]],
    "Suspicious": [["rect", EU[0], EV - 0.25, 0.17, 0.042, -10, "Ink", 0], ["rect", EU[1], EV - 0.16, 0.17, 0.042, 8, "Ink", 0],
                   ["rect", EU[1], EV + 0.012, EW * 1.0, 0.03, 0, "Ink", 0],
                   ["rect", 0.53, 0.69, 0.16, 0.032, -8, "Ink", 0]],
}
# per face: pupils shown? and the pupil offset in head space (studs, figure frame)
FACE_FLAGS = {"Neutral": (True, (0, 0)), "BigSmile": (True, (0, 0.02)), "O": (True, (0, 0.03)), "Frown": (True, (0, -0.02)),
              "XEyes": (False, (0, 0)), "Squint": (False, (0, 0)), "Wobbly": (True, (0, 0.04)), "Flat": (True, (0, -0.06)),
              "Suspicious": (True, (0.13, -0.02))}
# eyelid meshes per face: (right eye +X, left eye -X): None | "LidHalf" | "LidClosed"   (skin-tinted, curved over the eye)
FACE_LIDS = {"Squint": ("LidClosed", "LidClosed"), "Flat": ("LidHalf", "LidHalf"), "Suspicious": (None, "LidHalf")}
TOKENS = {"Ink": C["Ink"], "Pink": C["Pink"], "Tongue": rgb(236, 110, 120), "Tear": rgb(120, 190, 255), "White": C["White"],
          "Outline": rgb(255, 238, 214)}
# dark skin (luminance below OUTLINE_LUMA): every Ink mark gets a warm light rim OUTLINE wide (card fraction), so brows,
# mouths and lid lines read from a bird's distance. Mirrored in Townsfolk.luau drawFace (attribute "Outline" on the card).
OUTLINE_LUMA, OUTLINE = 0.5, 0.017


def luma(c):
    return float(0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])


def outlined(els, t=OUTLINE):
    """Elements with a light underlay (same shape, grown by t) under every Ink mark."""
    out = []
    for kind, u, v, w, h, rot, tok, th in els:
        if tok == "Ink":
            if kind in ("arcU", "arcD"):
                out.append([kind, u, v, w, h, rot, "Outline", th + 2 * t])
            elif kind == "halfD":
                out.append([kind, u, v - t, w + 2 * t, h + 2 * t, rot, "Outline", 0])
            else:
                out.append([kind, u, v, w + 2 * t, h + 2 * t, rot, "Outline", 0])
        out.append([kind, u, v, w, h, rot, tok, th])
    return out


def face_img(name, skin, size=520):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    els = outlined(FACES[name]) if luma(skin) < OUTLINE_LUMA else FACES[name]
    for kind, u, v, w, h, rot, tok, th in els:
        col = tuple(int(x * 255) for x in (skin * 0.93 if tok == "Skin" else TOKENS[tok])) + (255,)
        cx, cy, W, Hh = u * size, v * size, w * size, h * size
        box = [cx - W / 2, cy - Hh / 2, cx + W / 2, cy + Hh / 2]
        if kind == "rect":
            a = np.radians(rot)
            pts = [(-W / 2, -Hh / 2), (W / 2, -Hh / 2), (W / 2, Hh / 2), (-W / 2, Hh / 2)]
            d.polygon([(cx + x * np.cos(a) - y * np.sin(a), cy + x * np.sin(a) + y * np.cos(a)) for x, y in pts], fill=col)
        elif kind == "ell":
            d.ellipse(box, fill=col)
        elif kind == "halfD":
            d.chord([box[0], cy - Hh, box[2], cy + Hh], 0, 180, fill=col)
        elif kind == "halfU":
            d.chord([box[0], cy - Hh / 2, box[2], cy + Hh / 2], 180, 360, fill=col)
        elif kind in ("arcU", "arcD"):
            t = max(2, int(th * size))
            g = OUTLINE * size if tok == "Outline" else 0.0     # the rim straddles the ink line
            bb = [cx - W / 2 - g, cy - Hh - g, cx + W / 2 + g, cy + Hh + g]
            d.arc(bb, 180 if kind == "arcU" else 0, 360 if kind == "arcU" else 180, fill=col, width=t)
    return im


def luau_block(people_info):
    """FOLKDATA: rig per person + faces. Rewritten into Townsfolk.luau between the markers."""
    L = ["-- BEGIN FOLKDATA (generated by assets/folk/build.py; do not edit by hand)", "local RIG = {"]
    for pid in ORDER:
        if pid not in people_info:
            continue
        P = people_info[pid]
        f = lambda v: f"Vector3.new({v[0]:.3f}, {v[1]:.3f}, {v[2]:.3f})"  # noqa: E731
        L.append(f"\t{pid} = {{ head = {f(P.H)}, neck = {f(P.neck)}, shoulderL = {f(P.S[-1])}, shoulderR = {f(P.S[1])}, "
                 f"restL = {f(P.rest_dir(-1))}, restR = {f(P.rest_dir(1))}, full = {'true' if P.full else 'false'}, top = {P.H[1] + 2.4:.2f} }},")
    L.append("}")
    L.append("local FACES = {")
    for name, els in FACES.items():
        rows = []
        for kind, u, v, w, h, rot, tok, th in els:
            rows.append(f'{{ "{kind}", {u:.4f}, {v:.4f}, {w:.4f}, {h:.4f}, {rot}, "{tok}", {th:.4f} }}')
        L.append(f"\t{name} = {{ " + ", ".join(rows) + " },")
    L.append("}")
    L.append("local FACE_FLAGS = {")
    for name, (show, off) in FACE_FLAGS.items():
        L.append(f"\t{name} = {{ pupils = {'true' if show else 'false'}, look = Vector2.new({off[0]}, {off[1]}) }},")
    L.append("}")
    L.append("local FACE_LIDS = {")
    for name, (r, l) in FACE_LIDS.items():
        q = lambda v: f'"{v}"' if v else "false"  # noqa: E731
        L.append(f"\t{name} = {{ {q(r)}, {q(l)} }},")
    L.append("}")
    L.append(f"local EYE = Vector3.new({EYE[0]}, {EYE[1]}, {EYE[2]})")
    L.append(f"local CARD = {{ z = {CARD_Z}, w = {CARD_W} }}")
    L.append(f"local OUTLINE = {{ luma = {OUTLINE_LUMA}, w = {OUTLINE} }}")
    L.append("-- END FOLKDATA")
    return "\n".join(L)


def write_luau(people_info):
    if not os.path.exists(LUAU):
        print("  (Townsfolk.luau missing: block not written)")
        return
    src = open(LUAU).read()
    blk = luau_block(people_info)
    new, n = re.subn(r"-- BEGIN FOLKDATA.*?-- END FOLKDATA", lambda m: blk, src, flags=re.S)
    if n == 1:
        open(LUAU, "w").write(new)
        print("  FOLKDATA block written to Townsfolk.luau")
    else:
        print("  (no FOLKDATA markers in Townsfolk.luau)")


# ---------------------------------------------------------------- previews (with the face card composited)
def _homography(src, dst):
    A, b = [], []
    for (x, y), (u, v) in zip(src, dst):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); b.append(u)
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y]); b.append(v)
    return np.linalg.solve(np.array(A, float), np.array(b, float))


POSES = {  # key pose per reaction for previews (degrees; arm dirs in figure space)
    "Neutral": dict(lean=0, head=(0, 0, 0), armL=None, armR=None, face="Neutral"),
    "Cheer": dict(lean=-4, head=(-8, 0, 0), armL=(-0.45, 1, -0.15), armR=(0.45, 1, -0.15), face="BigSmile", hop=0.5),
    "Gasp": dict(lean=15, head=(-6, 0, 0), armL=(0.15, 0.95, -0.75), armR=(-0.15, 0.95, -0.75), face="O"),
    "Stomp": dict(lean=-8, head=(10, 0, 0), armL=(-0.2, -1, 0.15), armR=(0.2, -1, 0.15), face="Frown"),
    "Faint": dict(lean=55, head=(-20, 0, 10), armL=(-1, 0.35, 0), armR=(1, 0.35, 0), face="XEyes"),
    "Laugh": dict(lean=4, roll=8, head=(-12, 0, 6), armL=(0.6, -0.35, -1), armR=(-0.6, -0.35, -1), face="Squint"),
    "HappyCry": dict(lean=0, roll=-5, head=(5, 0, -8), armL=(0.6, -0.25, -1), armR=(-0.6, -0.25, -1), face="Wobbly"),
    "Deadpan": dict(lean=0, head=(0, 18, 0), armL=None, armR=None, face="Flat"),
    "Sniff": dict(lean=-12, head=(-15, 0, 14), armL=(0.3, 0.55, -1), armR=None, face="Suspicious"),
}


def rot_between(a, b):
    a, b = unit(a), unit(b)
    v = np.cross(a, b)
    c = float(a @ b)
    if np.linalg.norm(v) < 1e-8:
        return np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))


def pose_of(P, key, base_t):
    """name -> (R, t) per node, plus the head transform (for the card)."""
    k = POSES[key]
    base_R = kit.M.rot((1, 0, 0), -k.get("lean", 0)) @ kit.M.rot((0, 0, 1), k.get("roll", 0))
    bt = np.asarray(base_t, float) + V(0, k.get("hop", 0), 0)
    out = {}

    def comp(R, t):
        return base_R @ R, base_R @ t + bt
    out[P.id + "_Body"] = comp(np.eye(3), np.zeros(3))
    if P.full:
        out[P.id + "_Legs"] = (np.eye(3), np.asarray(base_t, float))
        out[P.id + "_Body"] = comp(np.eye(3), np.zeros(3))
    hp, hy, hr = k["head"]
    Rh = kit.M.rot((0, 1, 0), hy) @ kit.M.rot((1, 0, 0), -hp) @ kit.M.rot((0, 0, 1), hr)
    head = comp(*kit.M.about(Rh, P.neck))
    out[P.id + "_Head"] = head
    for s_, nm in ((-1, "ArmL"), (1, "ArmR")):
        tgt = k["armL" if s_ < 0 else "armR"]
        R = np.eye(3) if tgt is None else rot_between(P.rest_dir(s_), tgt)
        out[P.id + "_" + nm] = comp(*kit.M.about(R, P.S[s_]))
    return out, head, k["face"]


LIDS = {}


def person_tile(P, nodes, pupils, key, eye, tgt, W=640, H=640, label=None, fov=34):
    base = V(0, 0, 0)
    poses, head, face = pose_of(P, key, base)
    show, off = FACE_FLAGS[face]
    scene = list(nodes)
    if show:
        pn = kit.moved(pupils, P.H + V(off[0], off[1], 0))
        pn["name"] = "Pupils"
        scene.append(pn)
        poses["Pupils"] = head
    colors = {}
    for i, lid in enumerate(FACE_LIDS.get(face, (None, None))):
        if lid:
            x = 1 if i == 0 else -1
            ln = kit.moved(LIDS[lid], P.H + V(EYE[0] * x, EYE[1], EYE[2]), name=f"Lid{i}")
            scene.append(ln)
            poses[ln["name"]] = head
            colors[ln["name"]] = P.skin * 0.95
    im = kit.shot(scene, eye, tgt, W, H, fov, label or f"{P.id}: {key}", poses, colors=colors)
    # composite the face card (a plane at the head centre + CARD_Z, facing -Z, in the head frame)
    Rh, th = head
    hw = CARD_W / 2
    corners = [P.H + V(-hw, hw, CARD_Z), P.H + V(hw, hw, CARD_Z), P.H + V(hw, -hw, CARD_Z), P.H + V(-hw, -hw, CARD_Z)]
    wc = [Rh @ c + th for c in corners]
    normal = Rh @ V(0, 0, -1)
    e, f, r, u = kit.M.__dict__.get("look", None) or (None, None, None, None)
    from render import look
    e, f, r, u = look(eye, tgt)
    if normal @ (np.mean(wc, 0) - e) >= 0:
        return im
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    scr = []
    for c in wc:
        d = c - e
        scr.append((W / 2 + fl * (d @ r) / (d @ f), H / 2 - fl * (d @ u) / (d @ f)))
    fimg = face_img(face, P.skin)
    S = fimg.size[0]
    # PIL PERSPECTIVE maps output -> input; card corners in viewer order: viewer-left is the figure's +X (u = 0)
    src = [(0, 0), (S, 0), (S, S), (0, S)]
    order = [scr[1], scr[0], scr[3], scr[2]]   # +X top, -X top, -X bottom, +X bottom
    coeffs = _homography(order, src)
    warped = fimg.transform((W, H), Image.PERSPECTIVE, tuple(coeffs), Image.BILINEAR)
    base_im = im.convert("RGBA")
    base_im.alpha_composite(warped)
    return base_im.convert("RGB")


def previews(people, built, pupils, tag):
    os.makedirs(REN, exist_ok=True)
    tiles = []
    keys = ["Neutral", "Cheer", "Gasp", "Stomp", "Faint", "Laugh", "HappyCry", "Deadpan", "Sniff"]
    for P in people:
        nodes = built[P.id]
        top = P.H[1] + 1.0
        cy = (top + 0.5) / 2 + 0.6
        dist = 11.5 if not P.full else 13
        tiles.append(person_tile(P, nodes, pupils, "Neutral", (-4.5, cy + 1.6, -dist), (0, cy, 0), label=f"{P.id}: 3/4"))
        tiles.append(person_tile(P, nodes, pupils, "Neutral", (dist, cy + 0.5, 0.5), (0, cy, 0), label=f"{P.id}: side"))
        for key in ("Cheer", "Faint", "Deadpan"):
            tiles.append(person_tile(P, nodes, pupils, key, (2.0, cy + 1.2, -dist), (0, cy, 0)))
    kit.sheet(tiles, 5, os.path.join(REN, f"people_{VER}_{tag}.png"))
    # every person through all 8 reactions (face + pose read check)
    for P in people:
        t2 = [person_tile(P, built[P.id], pupils, k, (1.5, P.H[1] + 0.8, -10.5), (0, P.H[1] - 0.7, 0), 400, 400) for k in keys]
        kit.sheet(t2, 3, os.path.join(REN, f"people_{VER}_{P.id}_reactions.png"))
    print(f"previews -> reviews/renders/people_{VER}_{tag}.png + people_{VER}_<Id>_reactions.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--tag", default="")
    ap.add_argument("--render-only", action="store_true")
    a = ap.parse_args()
    ids = [x for x in a.only.split(",") if x] or ORDER
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    people = [MAKERS[i]() for i in ids]
    built = {}
    for P in people:
        fp = os.path.join(OUT, "nodes", P.id + ".pkl")
        if a.render_only and os.path.exists(fp):
            built[P.id] = pickle.load(open(fp, "rb"))
        else:
            print(P.id)
            built[P.id] = build_person(P)
            pickle.dump(built[P.id], open(fp, "wb"))
    fp = os.path.join(OUT, "nodes", "Pupils.pkl")
    if a.render_only and os.path.exists(fp):
        pupils = pickle.load(open(fp, "rb"))
    else:
        pupils = pupils_node()
        pickle.dump(pupils, open(fp, "wb"))
    for ln in lid_nodes():
        LIDS[ln["name"]] = ln
    for P in people:
        print(f"  {P.id}: {sum(len(n['f']) for n in built[P.id])} tris")
    if not a.only:
        allp = [MAKERS[i]() for i in ORDER]
        nodes = [n for i in ORDER for n in built[i]] + [pupils] + list(LIDS.values())
        tris = kit.export(nodes, os.path.join(OUT, "folk.glb"))
        kit.save_json(kit.bbox(nodes), os.path.join(OUT, "bbox.json"))
        print(f"folk.glb: {tris} tris, {len(nodes)} nodes, {os.path.getsize(os.path.join(OUT, 'folk.glb')) / 1e6:.1f} MB")
        write_luau({P.id: P for P in allp})
    tag = a.tag or ("all" if not a.only else "_".join(i[:4] for i in ids))
    for i in range(0, len(people), 3):
        previews(people[i:i + 3], built, pupils, tag + (str(i // 3 + 1) if len(people) > 3 else ""))


if __name__ == "__main__":
    main()
