#!/usr/bin/env python3
"""The giant fork (game 007): a telescoping dinner fork that extends from 2.5 to 9 studs. Owner: world-builder.

Matches the simulation's shape (design/advice.md, src/shared/Fork/Tuning.luau): tine tip circle r 0.3 at the tip,
neck circle r 0.35 one stud back, shaft capsule r 0.25. To fit the tines inside those circles in the side-on view,
the head is turned 68 degrees about the fork's axis (a three-quarter view of a 1.5-wide head): its in-plane half
width is 0.34 at the palm and 0.3 at the tines, while the four tines still read as a fork.

FRAMES (studs):
  Handle, Shaft: the FORK frame: origin = the pivot (the chair's centre of mass), +X = along the fork. Fixed.
  Rod:  authored from x = 0 to x = 1 (unit length, r 0.22) in the fork frame; the code places it from ROD_START to
        (length - HEAD_BACK) and sets Size.X to that length (it telescopes out of the Shaft's collar).
  Head: the HEAD frame: origin = the fork tip (the sim's tine-tip circle centre), +X = along the fork.
Shown at world z = Spud's FORK_Z (-1.45) in front of the belly; the code rotates everything about +Z by the aim.

    python3 games/007-spud-gets-up/assets/fork/build.py
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T  # noqa: E402

V = lambda *a: np.array(a, np.float64)  # noqa: E731
F32 = np.float32
STEEL = T["ForkSteel"]
TILT = 68.0
HANDLE = (-0.7, 0.42)
SHAFT = (0.42, 1.12)
ROD_START = 1.06
ROD_R = 0.22
HEAD_BACK = 1.4          # the head reaches this far back from the tip (where the rod meets its neck)
REACH = (2.5, 9.0)


def handle_sdf(p):
    d = sdf.cap(p, (HANDLE[0], 0, 0), (HANDLE[1], 0, 0), 0.24, 0.23)
    d = sdf.smin(d, sdf.ell(p, (HANDLE[0] - 0.02, 0, 0), (0.2, 0.3, 0.3)), 0.1)
    d = np.minimum(d, sdf.cyl(p, (HANDLE[1] - 0.06, 0, 0), (HANDLE[1] + 0.05, 0, 0), 0.3) - 0.01)
    return d


def shaft_sdf(p):
    tube = sdf.cyl(p, (SHAFT[0], 0, 0), (SHAFT[1], 0, 0), 0.25)
    collar = sdf.cyl(p, (SHAFT[1] - 0.12, 0, 0), (SHAFT[1] + 0.02, 0, 0), 0.29) - 0.015
    return np.minimum(tube, collar)


def rod_sdf(p):
    return sdf.cyl(p, (0, 0, 0), (1, 0, 0), ROD_R - 0.02) - 0.02


def head_sdf(p):
    """Head frame, tip at x = 0. Built flat (tines spread along y), then turned TILT degrees about x."""
    R = sdf.rot((1, 0, 0), TILT)
    q = p @ R             # world -> flat head frame
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    bend = 0.09 * np.clip((x + 0.75) / 1.0, 0, 1) ** 2      # tines curl gently toward +z
    zc = z - bend
    # neck flaring smoothly (concave) into the head: half width hw(x), thickness tapering
    t = np.clip((x + HEAD_BACK) / (HEAD_BACK - 0.62), 0, 1)
    hw = (ROD_R - 0.03) + (0.76 - (ROD_R - 0.03)) * t ** 2.2
    th = 0.16 - 0.09 * t
    inside = (x > -HEAD_BACK) & (x < -0.62)
    dx_out = np.maximum(np.maximum(-HEAD_BACK - x, x + 0.62), 0)
    dyy = np.abs(y) - hw
    dzz = np.abs(zc) - th
    blade = sdf.smax(dyy, dzz, 0.07)
    blade = np.where(inside, blade, np.hypot(dx_out, np.maximum(blade, 0)))
    d = blade - 0.02
    d = sdf.smin(d, sdf.cap(q, (-HEAD_BACK - 0.05, 0, 0), (-HEAD_BACK + 0.25, 0, 0), ROD_R, ROD_R - 0.02), 0.08)
    qs = np.stack([x, y, zc / 0.6], 1).astype(F32)
    for yc in (-0.57, -0.19, 0.19, 0.57):
        tine = sdf.cap(qs, (-0.8, yc, 0), (0.205, yc * 0.96, 0), 0.1, 0.085) * 0.6
        d = sdf.smin(d, tine, 0.03)
    # rounded slots between the tines
    for yc in (-0.38, 0.0, 0.38):
        slot = sdf.cap(q, (-0.66, yc, 0), (0.5, yc, 0), 0.09)
        d = sdf.smax(d, -slot, 0.03)
    return d


def steel_paint(fn):
    def paint(p, n, m):
        occ = C.ao_sdf(fn, p, n, (0.03, 0.08, 0.16))
        lowc = C.rgb(118, 128, 150)
        w = np.clip(n[:, 1] * 0.5 + 0.5, 0, 1)[:, None]
        col = (STEEL[None] * 0.88 * w + lowc[None] * (1 - w)) * (1 - (1 - occ) * 0.4)[:, None]
        # a bright glossy streak and a darker lower edge (reads as polished steel without SurfaceAppearance)
        hl = np.clip((n @ np.array([0, 0.62, -0.78]) - 0.72) / 0.2, 0, 1)
        col = col * (1 - 0.8 * hl[:, None]) + 0.8 * hl[:, None]
        low = np.clip((-n[:, 1] - 0.6) / 0.4, 0, 1) * 0.3
        col = col * (1 - low)[:, None] + T["Ink"] * low[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))
    return paint


def handle_paint(p, n, m):
    occ = C.ao_sdf(handle_sdf, p, n, (0.03, 0.08, 0.16))
    k = (1 - (1 - occ) * 0.4) * (0.88 + 0.16 * np.clip(n[:, 1], -1, 1))
    x = p[:, 0]
    # stitched grip: cross stitches on the grip section, a seam line along the top
    grip = (x > -0.5) & (x < 0.3)
    a = np.arctan2(p[:, 2], p[:, 1])
    u = (x + 0.5) / 0.2
    fu = u - np.floor(u)
    cross = grip & (np.abs(np.abs(a) - 0.0) < 0.9) & ((np.abs(fu - 0.5 - a * 0.25) < 0.07) | (np.abs(fu - 0.5 + a * 0.25) < 0.07))
    seam = grip & (np.abs(np.abs(a) - 1.15) < 0.04)
    over = np.tile(T["NoteCream"], (len(p), 1))
    oa = (cross | seam).astype(np.float64) * 0.95
    ferrule = x > HANDLE[1] - 0.07
    over[ferrule] = STEEL * (0.85 + 0.2 * np.clip(n[ferrule, 1], -1, 1))[:, None]
    oa[ferrule] = 1.0
    return k, over, oa


def build():
    nodes = [
        C.node("Handle", handle_sdf, (-1.15, -0.45, -0.45), (0.65, 0.45, 0.45), 0.014, 500, 256, C.tinted(handle_paint)),
        C.node("Shaft", shaft_sdf, (0.3, -0.4, -0.4), (1.3, 0.4, 0.4), 0.012, 300, 64, steel_paint(shaft_sdf)),
        C.node("Rod", rod_sdf, (-0.1, -0.3, -0.3), (1.1, 0.3, 0.3), 0.012, 120, 32, steel_paint(rod_sdf)),
        C.node("Head", head_sdf, (-1.5, -0.6, -0.9), (0.45, 0.6, 0.9), 0.009, 1300, 256, steel_paint(head_sdf), smooth=2),
    ]
    return nodes


def pose(nodes, angle, L, z, tint=None):
    """Instances for the renderer (mirrors Models/Fork.luau setPose): angle deg about +Z, tip length L."""
    by = {nd["name"]: nd for nd in nodes}
    R = C.rz(angle)
    o = V(0, 0, z)
    out = [C.inst(by["Handle"], tint, R, o), C.inst(by["Shaft"], None, R, o)]
    rl = L - HEAD_BACK - ROD_START
    if rl > 0.02:
        rod = C.scaled_about(by["Rod"], (rl, 1, 1), (0, 0, 0))
        out.append(C.inst(rod, None, R, o + R @ V(ROD_START, 0, 0)))
    out.append(C.inst(by["Head"], None, R, o + R @ V(L, 0, 0)))
    return out


def main():
    cache = os.path.join(C.OUT, "fork_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "fork")
        C.W.save_json({"Tilt": TILT, "RodStart": ROD_START, "RodRadius": ROD_R, "HeadBack": HEAD_BACK,
                       "Handle": list(HANDLE), "Shaft": list(SHAFT)}, os.path.join(C.OUT, "fork_pivots.json"))
    tiles = []
    for L in (2.5, 5.0, 9.0):
        inst = pose(nodes, 0, L, 0, T["Plum"])
        tiles.append(C.view(inst, (3.5, 0, 0), 4.0, 900, 420, label=f"Fork length {L} (play camera)", wall=T["BlushPink"]))
    # physics overlay check: draw the sim circles on the 9-stud render
    C.sheet(tiles, 1, os.path.join(C.REN, "fork.png"))
    print("-> reviews/renders/fork.png")


if __name__ == "__main__":
    main()
