#!/usr/bin/env python3
"""An offline stand-in for tools/export_scene.py: builds the room the way Sim/Layout.luau and Sim/Props.luau do
(same sizes, CFrames, densities and frictions, from the numbers in src/shared/Config.luau), for when no Roblox
server can be used (the export needs an uploaded build). Writes tools/scene.json in the export's format.
Only the bodies that matter to the physics questions are built (no chair: the hand passes through it, and every
other body is on the play plane, clear of its legs).

Usage: python3 games/009-cake-reach/tools/scene_offline.py
"""
from __future__ import annotations

import json
import math
import re
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
SRC = HERE.parent / "src/shared/Config.luau"


def config():
    c = {}
    for k, v in re.findall(r"\b([A-Z]\w*) = (-?[\d.]+)\b", SRC.read_text()):
        c[k] = float(v)
    c["PlaneLock"] = 1.0 if re.search(r"PlaneLock = true", SRC.read_text()) else 0.0
    return c


def rot_y(deg):
    a = math.radians(deg)
    return np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


def rot_z(deg):
    a = math.radians(deg)
    return np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])


CYL_UP = rot_z(90)


class Body:
    def __init__(self, name, pivot, yaw=0.0, grab=None, breakable=False):
        self.name, self.grab, self.breakable = name, grab, breakable
        self.P, self.R = np.array(pivot, float), rot_y(yaw)
        self.parts = []
        self.rope = None

    def part(self, name, size, at, shape="Block", rot=None, density=0.7, friction=0.5, anchored=False):
        R = self.R @ (rot if rot is not None else np.eye(3))
        pos = self.P + self.R @ np.array(at, float)
        self.parts.append({"name": name, "shape": shape, "size": list(map(float, size)), "cf": list(pos) + list(R.flatten()),
                           "density": density, "friction": friction, "anchored": anchored})

    def out(self):
        return {"name": self.name, "kind": self.name, "grab": self.grab, "breakable": self.breakable, "parts": self.parts, "rope": self.rope}


def build(c, level=1):
    GAP = 0.02
    Z = c["PlaneZ"]
    RUG_TOP = 0.2 + GAP
    TX = c["TableX"]
    on_floor = level in (4, 6, 9, 10)  # the castor table stands on bare boards
    rug_on = level not in (4, 5, 6, 8, 9, 10)
    if on_floor:
        RUG_TOP = GAP
    TOP = RUG_TOP + c["TableTopY"] + GAP
    PX = TX + (c.get("StandOnTable", -0.4) if level in (3, 6, 10) else c["CakeOnTable"])
    bodies = []
    room = Body("Room", (0, 0, 0))
    room.part("Floor", (44, 2, 16), (1, -1, -1), friction=0.22, anchored=True)
    room.part("BackWall", (44, 16, 1), (1, 8, -5.5), anchored=True)
    room.part("LeftWall", (1, 16, 16), (-10.5, 8, -1), anchored=True)
    bodies.append(room)
    rl = 5.3 if level == 3 else c["RugLen"]
    rx = (-10 + 0.2 + rl / 2) if level == 3 else c["RugNearX"] - rl / 2
    rug = Body("Rug", (rx, GAP, Z), grab="Drag")
    rug.part("Rug", (rl, 0.2, 3.0), (0, 0.1, 0), density=0.6, friction=0.75)
    if rug_on:
        bodies.append(rug)
    t = Body("Table", (TX, RUG_TOP, Z), grab="Drag")
    w, d, top, th, dens, ls = c["TableW"], c["TableD"], c["TableTopY"], c["TableTopThick"], c["TableDensity"], c["LegSize"]
    t.part("Top", (w, th, d), (0, top - th / 2, 0), density=dens, friction=0.6)
    inW, inD = w - 2 * c["LipInset"], d - 2 * c["LipInset"]
    lipY = top - th - c["LipDepth"] / 2
    t.part("LipNear", (0.12, c["LipDepth"], inD), (inW / 2 - 0.06, lipY, 0), density=dens)
    t.part("LipFar", (0.12, c["LipDepth"], inD), (-inW / 2 + 0.06, lipY, 0), density=dens)
    t.part("LipBack", (inW, c["LipDepth"], 0.12), (0, lipY, -inD / 2 + 0.06), density=dens)
    t.part("LipFront", (inW, c["LipDepth"], 0.12), (0, lipY, inD / 2 - 0.06), density=dens)
    legH = top - th
    lx, lz = inW / 2 - ls / 2, inD / 2 - ls / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            t.part("Leg", (ls, legH - 0.1, ls), (sx * lx, 0.1 + (legH - 0.1) / 2, sz * lz), density=dens)
            t.part("Castor" if on_floor else "Foot", (ls + 0.04, 0.1, ls + 0.04), (sx * lx, 0.05, sz * lz), density=1.2, friction=c["TableFootFriction"])
    rt = c["RailThick"]
    ry = c["RailGap"] + rt / 2
    t.part("RailNear", (rt, rt, 2 * lz - ls), (lx + ls / 2 - rt / 2, ry, 0), density=dens)
    t.part("RailFar", (rt, rt, 2 * lz - ls), (-lx - ls / 2 + rt / 2, ry, 0), density=dens)
    t.part("RailBack", (2 * lx - ls, rt, rt), (0, ry, -lz - ls / 2 + rt / 2), density=dens)
    t.part("RailFront", (2 * lx - ls, rt, rt), (0, ry, lz + ls / 2 - rt / 2), density=dens)
    if level not in (5, 8):
        bodies.append(t)
    if level in (7, 10):  # Biscuit: asleep in front of the low rail
        cat = Body("Cat", (TX + c["TableW"] / 2 + c.get("CatGap", 0.9) + 1.2, RUG_TOP, Z), grab="Drag")
        cat.part("Loaf", (2.0, 0.8, 1.5), (0, 0.4, 0), density=0.5, friction=0.4)
        cat.part("Rump", (0.8, 1.0, 1.0), (-0.6, 0.5, 0), "Ball", density=0.5, friction=0.4)
        cat.part("Head", (0.9, 0.9, 0.9), (0.95, 0.5, 0), "Ball", density=0.5, friction=0.4)
        bodies.append(cat)
    if level == 8:  # The Birthday Express: the cake rides a wagon on a floor track
        tr = Body("Train", (c.get("TrainFar", -7.5), GAP, Z))
        tr.part("Wagon", (2.2, 0.3, 1.6), (0, 0.55, 0), density=1.5, friction=0.9)
        for sx in (-1, 1):
            tr.part("Lip", (0.12, 0.3, 1.6), (sx * 1.04, 0.8, 0), density=0.8)
        tr.part("Boiler", (1.4, 1.0, 1.0), (-2.1, 0.9, 0), density=0.8)
        tr.part("Wheels", (3.6, 0.35, 1.2), (-0.9, 0.2, 0), density=2.0, friction=0.05)
        bodies.append(tr)
        ck = Body("Cake", (c.get("TrainFar", -7.5), GAP + 0.7 + GAP, Z), 0, grab="Rigid")
        ck.part("Cake", (0.9, 1.0, 1.3), (0, 0.5, 0), rot=rot_y(90), density=0.5, friction=1.0)
        ck.part("Icing", (0.92, 0.18, 1.32), (0, 1.05, 0), rot=rot_y(90), density=0.3)
        bodies.append(ck)
    if level in (3, 6, 10):
        st = Body("Plate", (PX, TOP, Z), grab="Rigid", breakable=True)  # the glass stand, named Plate for the mirror
        h = c["StandH"]
        st.part("Foot", (0.15, 1.2, 1.2), (0, 0.075, 0), "Cylinder", CYL_UP, 1.6, 0.6)
        st.part("Stem", (0.2, h - 0.27, 0.2), (0, 0.15 + (h - 0.27) / 2, 0), density=1.2)
        st.part("Dish", (0.12, 2.0, 2.0), (0, h - 0.06, 0), "Cylinder", CYL_UP, 1.0, 0.9)
        bodies.append(st)
        ck = Body("Cake", (PX, TOP + h + GAP, Z), 20, grab="Rigid")
        ck.part("Cake", (0.9, 1.0, 1.3), (0, 0.5, 0), rot=rot_y(90), density=0.5, friction=1.0)
        ck.part("Icing", (0.92, 0.18, 1.32), (0, 1.05, 0), rot=rot_y(90), density=0.3)
        bodies.append(ck)
    if level == 5:  # Hanging Basket: no rug, the cake in a tray on a rope
        bx, by = c.get("BasketX", -2.0), c.get("BasketY", 3.6)
        bk = Body("Basket", (bx, by, Z), grab="Drag")
        bk.part("Base", (2.4, 0.2, 1.6), (0, 0.1, 0), density=0.8, friction=0.9)
        for sx in (-1, 1):
            bk.part("Side", (0.15, 0.5, 1.6), (sx * 1.13, 0.45, 0), density=0.8)
            bk.part("Post", (0.12, 2.2, 0.12), (sx * 1.13, 1.7, -0.9), density=0.5)
        bk.part("Bar", (2.4, 0.15, 0.15), (0, 2.8, -0.9), density=0.5)
        bk.rope = {"length": 11.0 - (by + 2.9), "a": [bx, 11.0, Z], "b": [bx, by + 2.9, Z], "bPart": "Base"}
        bodies.append(bk)
        ck = Body("Cake", (bx, by + 0.2 + GAP, Z), 0, grab="Rigid")
        ck.part("Cake", (0.9, 1.0, 1.3), (0, 0.5, 0), rot=rot_y(90), density=0.5, friction=1.0)
        ck.part("Icing", (0.92, 0.18, 1.32), (0, 1.05, 0), rot=rot_y(90), density=0.3)
        bodies.append(ck)
    if level == 6:
        for i in range(3):
            y = GAP + i * (0.14 + GAP + 0.62 + GAP)
            sa = Body("Saucer", (1.3, y, Z), grab="Rigid", breakable=True)
            sa.part("Saucer", (0.14, 1.0, 1.0), (0, 0.07, 0), "Cylinder", CYL_UP, 0.9)
            cu = Body("Teacup", (1.3, y + 0.14 + GAP, Z), 30, grab="Rigid", breakable=True)
            cu.part("Cup", (0.6, 0.62, 0.62), (0, 0.3, 0), "Cylinder", CYL_UP, 0.9)
            cu.part("Handle", (0.12, 0.3, 0.2), (0.38, 0.32, 0), density=0.9)
            bodies += [sa, cu]
    if level not in (3, 5, 6, 8, 10):
        pl = Body("Plate", (PX, TOP, Z), grab="Rigid", breakable=True)
        pl.part("Plate", (0.2, 1.9, 1.9), (0, 0.1, 0), "Cylinder", CYL_UP, 1.0, 0.9)
        for i in range(8):
            a = i * math.pi / 4
            pl.part("Rim", (0.12, 0.14, 0.78), (math.cos(a) * 0.9, 0.27, math.sin(a) * 0.9), rot=rot_y(-math.degrees(a)), density=1.0, friction=0.9)
        bodies.append(pl)
        ck = Body("Cake", (PX, TOP + 0.2 + GAP, Z), 20, grab="Rigid")
        ck.part("Cake", (0.9, 1.0, 1.3), (0, 0.5, 0), rot=rot_y(90), density=0.5, friction=1.0)
        ck.part("Icing", (0.92, 0.18, 1.32), (0, 1.05, 0), rot=rot_y(90), density=0.3)
        bodies.append(ck)
        cups = [(TX + c["TableW"] / 2 - 0.65, TOP)]
        if level == 2:
            for tx in (0.2, 1.5):
                y = RUG_TOP
                for _ in range(3):
                    cups.append((tx, y))
                    y += 0.14 + GAP + 0.62 + GAP
        for sx, sy in cups:
            sa = Body("Saucer", (sx, sy, Z), grab="Rigid", breakable=True)
            sa.part("Saucer", (0.14, 1.0, 1.0), (0, 0.07, 0), "Cylinder", CYL_UP, 0.9)
            bodies.append(sa)
            cu = Body("Teacup", (sx, sy + 0.14 + GAP, Z), 30, grab="Rigid", breakable=True)
            cu.part("Cup", (0.6, 0.62, 0.62), (0, 0.3, 0), "Cylinder", CYL_UP, 0.9)
            cu.part("Handle", (0.12, 0.3, 0.2), (0.38, 0.32, 0), density=0.9)
            bodies.append(cu)
    lp = Body("Lamp", (-1.6, 11.0, Z), grab="Drag")
    lp.part("Shade", (1.0, 1.4, 1.4), (0, -4.1, 0), "Cylinder", CYL_UP, 0.5)
    lp.part("Bulb", (0.5, 0.5, 0.5), (0, -4.7, 0), "Ball", density=0.5)
    lp.rope = {"length": 3.6, "a": [-1.6, 11.0, Z], "b": [-1.6, 11.0 - 4.1 + 0.5, Z], "bPart": "Shade"}
    if level not in (5, 8):
        bodies.append(lp)
    f = Body("Fork", (c["ForkStandX"], c["ForkStandY"] + c["ForkLen"], Z), 0, grab="Long")
    f.R = rot_z(-90)  # upright in its stand, handle up
    L, hw, hl, tt, hd = c["ForkLen"], c["ForkHeadW"], c["ForkHeadL"], c["ForkTineThick"], c["ForkHeadDensity"]
    y = 0.17
    se = L - hl
    f.part("Grip", (2.2, 0.34, 0.34), (1.1, y, 0), density=0.6, friction=0.8)
    f.part("Shaft", (se - 2.2, 0.2, 0.2), ((2.2 + se) / 2, y, 0), density=1.5)
    nL, pL = 0.4, 0.8
    tL = hl - nL - pL
    f.part("Neck", (nL, 0.14, 0.45), (se + nL / 2, y, 0), density=hd)
    px = se + nL + pL / 2
    f.part("Palm", (pL, 0.1, hw), (px, y, 0), density=hd)
    for sz in (-1, 1):
        f.part("PalmRim", (pL, 0.12, 0.08), (px, y + 0.08, sz * (hw / 2 - 0.04)), density=hd)
    gap = (hw - 4 * tt) / 3
    st = tL * 0.62
    bl = tL - st
    a = math.radians(c["ForkTineCurve"])
    for i in range(4):
        z = -hw / 2 + tt / 2 + i * (tt + gap)
        x0 = se + nL + pL
        f.part("Tines", (st, tt, tt), (x0 + st / 2, y, z), density=hd, friction=0.4)
        f.part("Tines", (bl, tt, tt), (x0 + st + math.cos(a) * bl / 2, y + math.sin(a) * bl / 2, z), rot=rot_z(c["ForkTineCurve"]), density=hd, friction=0.4)
    bodies.append(f)
    hand = Body("Hand", (c["HipX"] - 2.2, c["HipY"] + 0.6, Z))
    r = c["HandRadius"]
    vol = 4 / 3 * math.pi * r ** 3
    hand.part("Hand", (2 * r,) * 3, (0, 0, 0), "Ball", density=c["HandMass"] / vol, friction=0.9)
    bodies.append(hand)
    return [b.out() for b in bodies]


def main():
    c = config()
    scene = {"bodies": build(c), "config": c, "offline": True}
    (HERE / "scene.json").write_text(json.dumps(scene, indent=1))
    print(f"wrote scene.json (offline): {len(scene['bodies'])} bodies, fork {c['ForkLen']}, plane z {c['PlaneZ']}")


if __name__ == "__main__":
    main()
