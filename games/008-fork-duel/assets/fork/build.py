#!/usr/bin/env python3
"""The duel fork (game 008), hard-surface: an exaggerated, elegant dinner fork. Owner: world-builder.

Built from exact geometry (assets/hs.py): the head is a thick 2D outline (four evenly tapered tines, an even gap,
round slot roots, shoulders flowing into a slim neck) following a gentle S-curve side profile with a dished palm and
rounded edges; the shaft is three fluted, tapering telescoping sections with crisp gold collar rings; the handle is
flared glossy enamel in the side colour (MeshPart.Color shows through the texture alpha) with gold trim bands and a
sculpted gold end cap.

FRAMES (studs, Roblox axes; must match src/shared/Models/Fork.luau Fork.Spec):
  ROOT frame (Pommel, Grip, Trim, Collar): origin = the pivot (the hand); the fork points along -Z; the handle lies
        behind the hand (+Z).
  SEGMENT frame (Seg1..3): a unit-length tube from z = 0 (back) to z = -1 (front); Fork.pose scales its length.
  JOINT frame (Joint1..2): a collar ring centred on z = 0.
  HEAD frame (Head, Gem): origin = the tine tip; the head runs back to z = FRONT (where the shaft starts).

    python3 games/008-fork-duel/assets/fork/build.py [--cached]
"""
import os
import pickle
import sys

import numpy as np
from scipy.interpolate import PchipInterpolator
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import common as C  # noqa: E402
import hs  # noqa: E402

FRONT, TINE_ROOT, HEAD_W = 4.0, 2.0, 2.4
GRIP_BACK, COLLAR_Z = 2.0, -0.3
SEG_R = (0.36, 0.31, 0.265)
TAPER = 0.93
NECK_R = 0.245

SILVER = C.rgb(236, 240, 248)
GOLD = C.rgb(255, 200, 92)
ENAMEL_DEFAULT = C.T["Side1"]
SIL = dict(metal=1.0, rough=0.16)
GLD = dict(metal=1.0, rough=0.22)


# ---------------------------------------------------------------- head
ROOT_X = (-0.975, -0.325, 0.325, 0.975)
TIP_X = (-0.69, -0.23, 0.23, 0.69)
TIP_W = 0.13
GAP = 0.2
SIL_Z = [0.13, 1.2, 2.0, 2.15, 2.45, 2.8, 3.2, 3.6, 4.0]
SIL_W = [0.82, 1.045, 1.19, 1.2, 1.08, 0.7, 0.36, 0.22, 0.245]


def head_outline():
    """One smooth outer silhouette (outer tine edge -> rounded shoulder -> concave sweep -> slim neck), the tine tips
    rounded, and three slots of exactly even width with round roots."""
    hwf = PchipInterpolator(SIL_Z, SIL_W)
    zs = np.linspace(0.13, FRONT, 160)
    hw = hwf(zs)
    sil = Polygon(list(zip(hw, zs)) + list(zip(-hw[::-1], zs[::-1])))
    tips = [Point(x, 0.13).buffer(TIP_W, 64) for x in TIP_X]
    head = unary_union([sil] + tips)
    for i in range(3):
        mt, mr = (TIP_X[i] + TIP_X[i + 1]) / 2, (ROOT_X[i] + ROOT_X[i + 1]) / 2
        slot = LineString([(mt + (mt - mr) * 0.3, -0.6), (mr, TINE_ROOT - 0.05)]).buffer(GAP / 2, 32)
        head = head.difference(slot)
    head = head.buffer(0.03, join_style=1).buffer(-0.03, join_style=1)
    return head.simplify(0.002)


Y_PROFILE = PchipInterpolator([0, 0.9, 2.0, 2.8, 3.5, 4.0], [-0.33, -0.41, -0.41, -0.3, -0.08, 0.0])
H_PROFILE = PchipInterpolator([0, 2.0, 3.0, 3.6, 4.0], [0.075, 0.1, 0.115, 0.19, 0.24])
B_PROFILE = PchipInterpolator([0, 3.0, 3.6, 4.0], [0.065, 0.08, 0.2, 0.245])


def head_y(x, z):
    dish = 0.07 * np.clip(x / 1.2, -1, 1) ** 2 * np.exp(-((z - 2.3) / 0.75) ** 2)
    return Y_PROFILE(np.clip(z, 0, 4)) + dish


def head_part():
    return hs.plate(head_outline(), head_y, lambda x, z: H_PROFILE(np.clip(z, 0, 4)),
                    lambda x, z: B_PROFILE(np.clip(z, 0, 4)), edge=0.04, grid=0.11,
                    deep_where=lambda x, z: z > 3.05)


# ---------------------------------------------------------------- shaft, collars, handle
def seg_part(r):
    flute = hs.ring_shape("flute", 10, 0.07)
    return hs.loft([(0.0, r, r, flute), (-1.0, r * TAPER, r * TAPER, flute)], 60, crease=None)


def collar_profile(r, w=0.14):
    c = r + 0.07
    return [(r * 0.85, -w), (c - 0.035, -w), (c, -w + 0.035), (c, -0.035), (c - 0.03, -0.01), (c - 0.03, 0.01),
            (c, 0.035), (c, w - 0.035), (c - 0.035, w), (r * 0.85, w)]


def joint_part(r):
    return hs.lathe(collar_profile(r), 56, crease=30)


GRIP_SECS = [(0.05, 0.37, 0.37), (0.45, 0.34, 0.34), (1.0, 0.41, 0.375), (1.5, 0.5, 0.41), (1.97, 0.58, 0.45)]


def grip_dims(z):
    zz = [s[0] for s in GRIP_SECS]
    return np.interp(z, zz, [s[1] for s in GRIP_SECS]), np.interp(z, zz, [s[2] for s in GRIP_SECS])


def grip_part():
    flute = hs.ring_shape("flute", 8, 0.06)
    secs = []
    for z in np.linspace(0.05, 1.97, 17):
        rx, ry = grip_dims(z)
        secs.append((z, rx, ry, flute))
    return hs.loft(secs, 96, crease=None)


def band(z, w=0.07, k=1.1):
    """A crisp gold band: flat outer face, square shoulders, sitting proud of the fluted enamel."""
    rx, ry = grip_dims(z)
    e = 0.012
    return [(z - w, rx * 0.93, ry * 0.93, None), (z - w + e * 0.2, rx * (k - 0.02), ry * (k - 0.02), None),
            (z - w + e, rx * k, ry * k, None), (z + w - e, rx * k, ry * k, None),
            (z + w - e * 0.2, rx * (k - 0.02), ry * (k - 0.02), None), (z + w, rx * 0.93, ry * 0.93, None)]


def trim_part():
    return hs.merge([hs.loft(band(0.5, 0.05), 96, crease=30), hs.loft(band(1.3, 0.065), 96, crease=30)])


def pommel_part():
    """A smooth flared gold cup, a slim waist, then a gem-cut finial: 12 flat facets on a crown, girdle and pavilion."""
    rx, ry = grip_dims(1.97)
    gem = hs.ring_shape("facet", 12, 0.0)
    e = 0.01
    cup = [(1.88, rx * 0.95, ry * 0.95, None), (1.92, rx * 1.1, ry * 1.1, None), (2.05, rx * 1.12, ry * 1.12, None),
           (2.1, rx * 1.04, ry * 1.04, None), (2.2, 0.52, 0.46, None), (2.3, 0.34, 0.32, None), (2.36, 0.3, 0.29, None)]
    stone = [(2.36, 0.3, 0.3, gem), (2.36 + e, 0.32, 0.32, gem), (2.5, 0.48, 0.48, gem), (2.5 + e, 0.5, 0.5, gem),
             (2.62 - e, 0.5, 0.5, gem), (2.62, 0.48, 0.48, gem), (2.84, 0.2, 0.2, gem), (2.95, 0.0, 0.0, gem)]
    return hs.merge([hs.loft(cup, 96, crease=None), hs.loft(stone, 96, cap1=False, crease=25)])


def collar_part():
    prof = [(0.27, -0.36), (0.33, -0.36), (0.36, -0.33), (0.36, -0.27), (0.34, -0.24), (0.42, -0.12), (0.45, -0.06),
            (0.45, 0.02), (0.41, 0.07), (0.34, 0.07)]
    return hs.lathe(prof, 64, crease=30)


def gem_part():
    # the gold neck ring where the head meets the shaft (head frame)
    r = NECK_R + 0.02
    prof = [(r * 0.8, FRONT - 0.22), (r + 0.03, FRONT - 0.22), (r + 0.07, FRONT - 0.17), (r + 0.07, FRONT - 0.05),
            (r + 0.035, FRONT), (r + 0.06, FRONT + 0.05), (r + 0.06, FRONT + 0.14), (r + 0.02, FRONT + 0.18), (r * 0.8, FRONT + 0.18)]
    return hs.lathe(prof, 56, crease=30)


# ---------------------------------------------------------------- paint
def metal_paint(color, streak=0.04):
    color = np.asarray(color, np.float64)

    def paint(p, n, m):
        c = np.tile(color, (len(p), 1))
        c = c * (0.97 + streak * np.sin(p[:, 2] * 40 + p[:, 0] * 3)[:, None] * 0.3)
        return np.clip(c, 0, 1), np.ones(len(p))
    return paint


def enamel_paint(p, n, m):
    # alpha 0 = MeshPart.Color (the side colour); a soft darkening in the flutes and toward the ends
    k = 1.0 - 0.06 * np.clip(-n[:, 1], 0, 1)
    return k


def build():
    nodes = [
        C.part_node("Head", head_part(), 512, metal_paint(SILVER), **SIL),
        C.part_node("Gem", gem_part(), 128, metal_paint(GOLD), **GLD),
        C.part_node("Collar", collar_part(), 128, metal_paint(GOLD), **GLD),
        C.part_node("Joint1", joint_part(SEG_R[0] * TAPER), 128, metal_paint(GOLD), **GLD),
        C.part_node("Joint2", joint_part(SEG_R[1] * TAPER), 128, metal_paint(GOLD), **GLD),
        C.part_node("Seg1", seg_part(SEG_R[0]), 128, metal_paint(SILVER, 0.08), metal=1.0, rough=0.24),
        C.part_node("Seg2", seg_part(SEG_R[1]), 128, metal_paint(SILVER, 0.08), metal=1.0, rough=0.24),
        C.part_node("Seg3", seg_part(SEG_R[2]), 128, metal_paint(SILVER, 0.08), metal=1.0, rough=0.24),
        C.part_node("Grip", grip_part(), 256, C.tinted(enamel_paint), metal=0.0, rough=0.12),
        C.part_node("Trim", trim_part(), 128, metal_paint(GOLD), **GLD),
        C.part_node("Pommel", pommel_part(), 256, metal_paint(GOLD), **GLD),
    ]
    return nodes


# ---------------------------------------------------------------- posing for previews (mirrors Fork.pose)
def pose(nodes, L, accent, R=None, t=(0, 0, 0)):
    """Instances with the fork's tip at root-frame (0, 0, -L)."""
    R = np.eye(3) if R is None else np.asarray(R)
    t = np.asarray(t, np.float64)
    by = {nd["name"]: nd for nd in nodes}
    out = []
    for n in ("Pommel", "Grip", "Trim", "Collar"):
        out.append(C.inst(by[n], R, t, tint=accent if n == "Grip" else None))
    run = max(L - FRONT + COLLAR_Z, 0)
    each = run / 3
    for i in range(3):
        z0 = COLLAR_Z - each * i + (0.12 if i > 0 else 0)
        ln = each + (0.12 if i > 0 else 0) + 0.1
        out.append(C.inst(by[f"Seg{i + 1}"], R, t + R @ np.array([0, 0, z0]), scale=(1, 1, ln)))
        if i < 2 and each > 0.25:
            out.append(C.inst(by[f"Joint{i + 1}"], R, t + R @ np.array([0, 0, COLLAR_Z - each * (i + 1)])))
    for n in ("Head", "Gem"):
        out.append(C.inst(by[n], R, t + R @ np.array([0, 0, -L])))
    return out


def main():
    cache = os.path.join(C.OUT, "fork_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "fork", extra={"Front": FRONT, "CollarZ": COLLAR_Z, "SegR": list(SEG_R), "HeadW": HEAD_W})
    import fork_preview
    fork_preview.fork_sheet(nodes)


if __name__ == "__main__":
    main()
