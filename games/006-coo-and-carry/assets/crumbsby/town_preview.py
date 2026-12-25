#!/usr/bin/env python3
"""Assemble Crumbsby from the baked kit nodes + out/plan.json + the functional/landmark positions World uses, and
render review shots with assets/preview.py (textures as a TextureID MeshPart shows them).

    python3 games/006-coo-and-carry/assets/crumbsby/town_preview.py [--shots fly,street,market,top] [--out DIR]
"""
import argparse
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import preview  # noqa: E402
from kit import rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
C = np.array([0.0, 0.0, 850.0])
_cache = {}


def node(name):
    if name not in _cache:
        p = os.path.join(OUT, "nodes", name + ".pkl")
        if not os.path.exists(p):
            for d in ("nature", "ground", "scarecrow"):
                q = os.path.join(HERE, "..", d, "out", "nodes", name + ".pkl")
                if os.path.exists(q):
                    p = q
                    break
        with open(p, "rb") as fh:
            _cache[name] = pickle.load(fh)
    return _cache[name]


def town_nodes(with_ground=True):
    insts = []
    k = 0

    def add(name, pos, yaw=0.0, scale=1.0):
        nonlocal k
        k += 1
        insts.append(preview.inst(node(name), rotY(yaw), pos, scale, name=f"{name}#{k}"))
    with open(os.path.join(OUT, "plan.json")) as fh:
        plan = json.load(fh)
    for it in plan:
        add(it["n"], (it["x"], it["y"], it["z"]), it["r"], it["s"])
    # functional pieces (Layout.Template; Crumbsby's frame = world axes)
    for name, (x, z) in (("Stall", (-28, -6)), ("Chute", (28, -6)), ("Board", (0, 24)), ("BellFrame", (0, -36)), ("Pile", (-50, 4))):
        add(name, C + [x, 0, z], 0.0)
    add("BellSwing", C + [0, 11, -36], 0.0)
    # bakery (Layout.Buildings.CrumbsbyBakery: local (40, 42) facing the centre)
    p = C + [40, 0, 42]
    d = C - p
    add("Bakery", p, math.degrees(math.atan2(-d[0], -d[2])))
    # clock tower at (-85, 0, 835), front (Pip's window) facing south
    tp = np.array([-85.0, 0, 835])
    for n in ("Base", "Shaft", "Belfry", "Faces", "Spire"):
        add("Tower" + n, tp, 180.0)
    for i, (nx, nz) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
        yaw = 180.0 + 90 * i
        R = rotY(yaw)
        fc = tp + R @ np.array([0, 78.0, -14.6])
        for hn, ang in (("TowerHandHour", -60.0), ("TowerHandMinute", 10.0)):
            k += 1
            nd = node(hn)
            a = math.radians(ang)
            Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
            insts.append(preview.inst(nd, R @ Rz, fc + R @ np.array([0, 0, -0.1 if hn.endswith("Hour") else -0.5]), name=f"{hn}#{k}"))
    if with_ground:
        insts.append(preview.ground_disc(700, color=(0.49, 0.77, 0.33), y=-0.02, center=C, n=70))
    return insts


SHOTS = {
    "fly": ((-170, 210, 1130), (-10, 10, 830), 1600, 900, 55),
    "street": ((30, 7, 958), (-20, 9, 880), 1600, 900, 62),
    "market": ((-6, 26, 806), (-22, 4, 852), 1600, 900, 60),
    "top": ((0, 700, 851), (0, 0, 850), 1200, 1200, 40),
    "far": ((420, 330, 1450), (0, 30, 850), 1600, 900, 50),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="fly,street,market")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="crumbsby_v2_")
    a = ap.parse_args()
    nodes = town_nodes()
    tris = sum(len(n["f"]) for n in nodes if not n["name"].startswith("_"))
    print("town triangles (all placed meshes):", tris)
    os.makedirs(a.out, exist_ok=True)
    for s in a.shots.split(","):
        eye, tgt, W, H, fov = SHOTS[s]
        im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=C + [0, 10, 0], shadow_ext=260, haze=0.0003)
        path = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(path)
        print("wrote", path)


if __name__ == "__main__":
    main()
