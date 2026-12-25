#!/usr/bin/env python3
"""Assemble Rindleford + Cheese Mountain from the baked nodes + out/plan.json + the Layout positions World uses (market
pieces on the town frame, Fennel's chalet), with the north ground tiles and countryside when built, and render review
shots with assets/preview.py. Prints the triangles in view from the plaza (worst of 8 headings).

    python3 games/006-coo-and-carry/assets/rindleford/town_preview.py [--shots fly,street,perch,mountain]
"""
import argparse
import importlib.util
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
_spec = importlib.util.spec_from_file_location("sauc_preview", os.path.join(HERE, "..", "saucerton", "town_preview.py"))
SP = importlib.util.module_from_spec(_spec)          # Saucerton's loaders (nature pack, ground_north tiles, in_view)
_spec.loader.exec_module(SP)
import preview  # noqa: E402
from kit import rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
F = SP.TPL.Frame("Rindleford")


def town_nodes():
    insts = []
    k = [0]

    def add(name, pos, yaw=0.0, scale=1.0):
        k[0] += 1
        insts.append(preview.inst(SP.node(name, OUT), rotY(yaw), pos, scale, name=f"{name}#{k[0]}"))
    nat = SP.nature()
    with open(os.path.join(OUT, "plan.json")) as fh:
        for it in json.load(fh):
            pos = (it["x"], it["y"], it["z"])
            if it["k"] == "nature":
                if it["n"] in nat:
                    k[0] += 1
                    insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), pos, it["s"], name=f"{it['n']}#{k[0]}"))
                continue
            add(it["n"], pos, it["r"], it["s"])
    for name, (x, z) in (("Stall", (-28, -6)), ("Chute", (28, -6)), ("Board", (0, 24)), ("BellFrame", (0, -36)), ("Pile", (-50, 4)),
                         ("Plaza", (0, 0))):
        add(name, F.loc(x, z, 0.4 if name != "Plaza" else 0.0), F.yaw)
    add("BellSwing", F.loc(0, -36, 11.4), F.yaw)
    fp = F.loc(0, -252)
    add("Fennel", np.array([fp[0], 50.3, fp[2]]), F.yaw)
    return insts


def shots():
    L = F.loc
    return {
        "fly": (L(90, -330, 120), L(-10, 30, 10), 1600, 900, 55),
        "street": (L(-8, -150, 7), L(10, -40, 12), 1600, 900, 62),
        "perch": (L(-28, -11, 16), L(30, 45, 14), 1600, 900, 60),
        "mountain": (L(-260, -760, -120), L(0, 40, -50), 1600, 900, 50),
        "top": (L(0, 0, 700), L(0, 1, 0), 1200, 1200, 40),
        "wheel": (L(-60, 40, 60), L(0, 150, 70), 1600, 900, 60),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="fly,street,perch,mountain")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="rindleford_v1_")
    ap.add_argument("--radius", type=float, default=1100.0)
    a = ap.parse_args()
    nodes = town_nodes()
    town_tris = sum(len(n["f"]) for n in nodes)
    nodes += SP.world_nodes(F.c[0], F.c[2], a.radius)
    print(f"triangles: town + mountain {town_tris}, with ground + countryside: {sum(len(n['f']) for n in nodes if not n['name'].startswith('_'))}")
    print("in view from the plaza (perched, 8 headings):", SP.in_view(nodes, F.loc(0, 0, 16)))
    os.makedirs(a.out, exist_ok=True)
    S = shots()
    for s in a.shots.split(","):
        eye, tgt, W, H, fov = S[s]
        im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=F.c + [0, 10, 0], shadow_ext=330, haze=0.00025)
        path = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(path)
        print("wrote", path)


if __name__ == "__main__":
    main()
