"""Fork previews (game 008): the full fork, a head close-up, a side view and the duel camera with a Roblox-sized
avatar holding it at the table. Writes reviews/renders/fork.png and fork_duel.png."""
import os

import numpy as np

import common as C
import build as B

BLUE, RED = C.T["Side1"], C.T["Side2"]


def table_scene(top_col=None):
    """The duel table in the table frame (top surface y = 0), as flat boxes (preview stand-in for World/Table)."""
    T = C.T
    s = [C.box("_top", (0, -0.3, 0), (10, 0.6, 20), T["Cream"], rough=0.9),
         C.box("_floor", (0, -3.05, 0), (80, 0.1, 80), T["Floor"], rough=0.9)]
    for side, col in ((1, T["Side1Light"]), (2, T["Side2Light"])):
        sg = -1 if side == 1 else 1
        s.append(C.box("_zone", (0, 0.01, sg * 8.75), (10, 0.02, 2.5), col, rough=0.9))
        s.append(C.box("_plate", (0, 0.05, sg * 8.75), (2.6, 0.1, 2.6), T["Plate"], rough=0.4))
    for sx in (-1, 1):
        s.append(C.box("_rim", (sx * 5.15, -0.3, 0), (0.3, 0.66, 20.6), T["Danger"], rough=0.7))
        s.append(C.box("_rim", (0, -0.3, sx * 10.15), (10, 0.66, 0.3), T["Danger"], rough=0.7))
    return s


def avatar(z=-12.0, face=1, shirt=None):
    """A seated blocky avatar (about R15 size) at the seat (table frame), facing +z (face = 1) or -z."""
    skin = C.rgb(255, 204, 160)
    shirt = C.rgb(80, 170, 120) if shirt is None else shirt
    pants = C.rgb(60, 70, 110)
    f = face
    out = [C.box("_hips", (0, -0.2, z), (2, 0.8, 1.1), pants),
           C.box("_thighL", (-0.5, -0.25, z + f * 1.0), (0.95, 0.8, 1.9), pants),
           C.box("_thighR", (0.5, -0.25, z + f * 1.0), (0.95, 0.8, 1.9), pants),
           C.box("_torso", (0, 1.15, z - f * 0.05), (2, 2.0, 1.05), shirt),
           C.box("_head", (0, 2.85, z), (1.25, 1.25, 1.25), skin),
           C.box("_armL", (-1.25, 1.35, z + f * 0.55), (0.9, 0.9, 2.1), shirt),
           C.box("_armR", (1.25, 1.35, z + f * 0.55), (0.9, 0.9, 2.1), shirt)]
    return out


def fork_at(nodes, pivot, tip, accent, down=0.0):
    pivot, tip = np.asarray(pivot, float), np.asarray(tip, float)
    d = tip - pivot
    L = np.linalg.norm(d)
    fwd = d / L
    z = -fwd
    x = np.cross([0, 1, 0], z)
    x /= np.linalg.norm(x)
    y = np.cross(z, x)
    R = np.stack([x, y, z], 1)
    return B.pose(nodes, L, accent, R, pivot)


def fork_sheet(nodes):
    tiles = []
    full = B.pose(nodes, 9.0, BLUE)
    tiles.append(C.label(C.render(full, (6.5, 4.6, 1.5), (0, -0.2, -4.4), 900, 560, 52, shadow_ext=9, ss=2), "Fork (blueberry), length 9"))
    head = B.pose(nodes, 9.0, BLUE)
    tiles.append(C.label(C.render(head, (2.4, 3.6, -4.6), (0, -0.25, -7.4), 900, 560, 40, shadow_ext=5, ss=2), "Head close-up"))
    red = B.pose(nodes, 9.0, RED)
    tiles.append(C.label(C.render(red, (7.5, 0.4, -3.6), (0, -0.1, -3.6), 900, 560, 70, shadow_ext=9, ss=2), "Side view (strawberry)"))
    hand = B.pose(nodes, 6.0, RED)
    tiles.append(C.label(C.render(hand, (2.6, 1.6, 3.4), (0, 0, 0.4), 900, 560, 42, shadow_ext=5, ss=2), "Handle, collar and end cap"))
    C.sheet(tiles, 2, os.path.join(C.REN, "fork.png"))
    print("-> reviews/renders/fork.png")
    duel(nodes)


def duel(nodes, pivot_x=1.3, path="fork_duel.png"):
    scene = table_scene()
    scene += avatar(-12, 1)
    scene += avatar(12, -1, shirt=C.rgb(240, 200, 80))
    scene += fork_at(nodes, (pivot_x, 1.7, -11), (1.5, 0.25, 1.2), BLUE)
    scene += fork_at(nodes, (-pivot_x, 1.7, 11), (-0.6, 0.25, 2.5), RED)
    cake = C.box("_cake", (0.3, 0.6, 0.4), (2.4, 1.2, 2.4), C.T["CakePink"], rough=0.6)
    scene.append(cake)
    a = C.label(C.render(scene, (0, 10.5, -21.5), (0, 0, 0.5), 1200, 760, 55, shadow_ext=16, shadow_center=(0, 0, 0), ss=2),
                "Duel camera (behind and above side 1)")
    b = C.label(C.render(scene, (14, 7, -2), (0, 0.5, 0), 1200, 760, 55, shadow_ext=16, shadow_center=(0, 0, 0), ss=2),
                "Spectator view")
    C.sheet([a, b], 1, os.path.join(C.REN, path))
    print("-> reviews/renders/" + path)
