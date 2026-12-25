#!/usr/bin/env python3
"""Assemble Millwhistle (kit nodes + out/plan.json + the Layout spots World uses) on the ground tiles and render
review shots, plus the in-view triangle count from the plaza (same method as crumbsby/town_preview.py).

    python3 games/006-coo-and-carry/assets/millwhistle/mw_preview.py [--shots fly,lane,perch,top] [--out DIR]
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
sys.path.insert(0, os.path.join(HERE, "..", "crumbsby"))
import preview  # noqa: E402
import town_preview as TP  # noqa: E402   (nature pack loader, view_tris)
from kit import rotY  # noqa: E402
from mw_plan import C, FACE_AT, LANES, W, mill_cap_yaw, yaw_facing  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
_cache = {}


def node(name):
    if name not in _cache:
        with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
            _cache[name] = pickle.load(fh)
    return _cache[name]


def town_nodes(ground=True):
    insts = []
    k = [0]

    def add(nd, pos, R, scale=1.0, nm="x"):
        k[0] += 1
        insts.append(preview.inst(nd, R, pos, scale, name=f"{nm}#{k[0]}"))
    nat = TP.nature_nodes()
    with open(os.path.join(OUT, "plan.json")) as fh:
        plan = json.load(fh)
    for it in plan:
        if it["k"] == "nature":
            if it["n"] in nat:
                add(nat[it["n"]], (it["x"], it["y"], it["z"]), rotY(it["r"]), it["s"], it["n"])
        else:
            add(node(it["n"]), (it["x"], it["y"], it["z"]), rotY(it["r"]), it["s"], it["n"])
    fyaw = yaw_facing(C + [0, 0, 0], C - (W(0, -1) - C))     # frame yaw: model -Z along the town LookVector
    for name, (x, z), pad in (("Stall", (-28, -6), (0, -5)), ("Chute", (28, -6), (0, 0)), ("Board", (0, 24), (0, 0))):
        padw = W(x + pad[0], z + pad[1])
        yaw = yaw_facing(padw, FACE_AT)
        R = rotY(yaw)
        add(node(name), padw - R @ np.array([pad[0], 0, pad[1]]), R, 1.0, name)
    for name, (x, z) in (("BellFrame", (0, -36)), ("Pile", (-50, 4))):
        add(node(name), W(x, z), rotY(fyaw), 1.0, name)
    add(node("BellSwing"), W(0, -36) + [0, 11, 0], rotY(fyaw), 1.0, "Bell")
    bp = W(55, 35)
    add(node("MillBakery"), bp, rotY(yaw_facing(bp, C)), 1.0, "Bakery")
    mp = W(-62, 62)
    my = yaw_facing(mp, C)
    for n in ("Tower", "Stage"):
        add(node("Mill" + n), mp, rotY(my), 1.0, n)
    R = rotY(mill_cap_yaw(mp, my))
    add(node("MillCap"), mp, R, 1.0, "Cap")
    hub = mp + R @ np.array([0, 66.0, 16.8])
    a = math.radians(20)
    Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    add(node("MillSails"), hub, R @ rotY(180) @ Rz, 1.0, "Sails")
    if ground:
        gdir = os.path.join(HERE, "..", "ground", "out", "nodes")
        tiles = [f[:-4] for f in os.listdir(gdir) if f.startswith("S_")] if os.path.isdir(gdir) else []
        for tn in tiles:
            with open(os.path.join(gdir, tn + ".pkl"), "rb") as fh:
                nd = pickle.load(fh)
            c = nd["v"].mean(0)
            if abs(c[0] - C[0]) < 900 and abs(c[2] - C[2]) < 900:
                insts.append(preview.inst(nd, name=tn))
        insts.append(preview.ground_disc(1600, color=(0.49, 0.77, 0.33), y=-0.05 if tiles else 0.24, center=C, n=60))
        gp = os.path.join(HERE, "..", "ground", "out", "plan_south.json")
        if os.path.exists(gp):
            with open(gp) as fh:
                for it in json.load(fh)["items"]:
                    if it["n"] in nat and abs(it["x"] - C[0]) < 900 and abs(it["z"] - C[2]) < 900:
                        add(nat[it["n"]], (it["x"], it["y"], it["z"]), rotY(it["r"]), it["s"], it["n"])
    return insts


def shot(eye_local, tgt_local, W_=1600, H_=900, fov=58):
    e = W(eye_local[0], eye_local[2]) + [0, eye_local[1], 0]
    t = W(tgt_local[0], tgt_local[2]) + [0, tgt_local[1], 0]
    return e, t, W_, H_, fov


SHOTS = {
    "fly": shot((150, 170, 260), (-10, 20, 0)),          # from the Crumbsby side, high
    "lane": None,                                         # computed: down the Crumbsby lane
    "perch": shot((20, 20, -40), (-30, 8, 40), fov=62),
    "top": (C + [0, 700, 1], C, 1200, 1200, 40),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="fly,lane,perch")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="millwhistle_v1_")
    a = ap.parse_args()
    nodes = town_nodes()
    print("scene triangles:", sum(len(n["f"]) for n in nodes if not n["name"].startswith("_")))
    print("in view from the plaza (worst of 8 headings):", TP.view_tris(nodes, C + [0, 30, 0]))
    d = LANES["Crumbsby"]
    SHOTS["lane"] = (C + d * 150 + [0, 7, 0] + np.cross(d, [0, 1, 0]) * 2, C + d * 40 + [0, 12, 0], 1600, 900, 62)
    os.makedirs(a.out, exist_ok=True)
    for s in a.shots.split(","):
        eye, tgt, w, h, fov = SHOTS[s]
        im = preview.render(nodes, eye, tgt, w, h, fov, shadow_center=C + [0, 10, 0], shadow_ext=260, haze=0.0003)
        p = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(p)
        print("wrote", p)


if __name__ == "__main__":
    main()
