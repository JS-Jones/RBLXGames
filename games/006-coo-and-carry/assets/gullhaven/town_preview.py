#!/usr/bin/env python3
"""Assemble Gullhaven from the baked nodes + out/plan.json + the Layout positions World uses (market pieces on the
town frame, the lighthouse on its cliff, the cliff dressing, Captain Flounder's boat), with its ground tiles and
shallow water, and render review shots with assets/preview.py. Prints the triangles in view from the plaza.

    python3 games/006-coo-and-carry/assets/gullhaven/town_preview.py [--shots fly,lane,perch,harbour] [--prefix gullhaven_v1_]
"""
import argparse
import importlib.util
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import preview  # noqa: E402
import townplan as TPL  # noqa: E402
from kit import rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
F = TPL.Frame("Gullhaven")
LH_POS = np.array([1262.0, 24.0, 175.0])
LH_YAW = TPL.yaw_facing(LH_POS, np.array([1000.0, 24.0, 250.0]))
BOAT_POS = np.array([1126.0, 1.0, 340.0])
BOAT_YAW = TPL.yaw_facing(BOAT_POS, np.array([1000.0, 1.0, 250.0]))
CLIFF_C = np.array([1262.0, 24.0, 175.0])
QUAY_O = np.array([1117.5, 0.0, 320.0])
_cache = {}
_nat = []


def node(name, d=OUT):
    key = (d, name)
    if key not in _cache:
        with open(os.path.join(d, "nodes", name + ".pkl"), "rb") as fh:
            _cache[key] = pickle.load(fh)
    return _cache[key]


def nature():
    if not _nat:
        spec = importlib.util.spec_from_file_location("crumbsby_town_preview", os.path.join(HERE, "..", "crumbsby", "town_preview.py"))
        CT = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(CT)
        _nat.append(CT.nature_nodes())
    return _nat[0]


def town_nodes():
    insts = []
    k = [0]

    def add(name, pos, yaw=0.0, scale=1.0):
        k[0] += 1
        insts.append(preview.inst(node(name), rotY(yaw), pos, scale, name=f"{name}#{k[0]}"))
    nat = nature()
    with open(os.path.join(OUT, "plan.json")) as fh:
        for it in json.load(fh):
            pos = (it["x"], it["y"], it["z"])
            if it["k"] == "nature":
                if it["n"] in nat:
                    k[0] += 1
                    insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), pos, it["s"], name=f"{it['n']}#{k[0]}"))
                continue
            if it["n"] == "Quay":
                add("Quay", QUAY_O)
                continue
            add(it["n"], pos, it["r"], it["s"])
    for name, (x, z) in (("Stall", (-28, -6)), ("Chute", (28, -6)), ("Board", (0, 24)), ("BellFrame", (0, -36)), ("Pile", (-50, 4))):
        add(name, F.loc(x, z), F.yaw)
    add("BellSwing", F.loc(0, -36, 11.0), F.yaw)
    for n in ("LightBase", "LightTower", "LightRoom", "LightLamp", "LightLens", "LightRoof"):
        add(n, LH_POS, LH_YAW)
    for n in ("LightCliff", "LightCap", "LightStairs"):
        add(n, CLIFF_C, 0.0)
    add("Boat_Flounder", BOAT_POS, BOAT_YAW)
    return insts


def world_nodes():
    insts = []
    for fn in sorted(os.listdir(os.path.join(OUT, "nodes"))):
        if fn.startswith("S_") or fn.startswith("ShoreWater_"):
            insts.append(preview.inst(node(fn[:-4]), name=fn[:-4]))
    # the plain sea beyond the overlay and the meadow beyond the tiles (stand-ins for the part sea / other tiles)
    insts.append(preview.ground_disc(500, color=(0.2, 0.63, 0.89), y=-2.05, center=(1750, 0, 250), n=40))
    insts.append(preview.ground_disc(700, color=(0.45, 0.72, 0.31), y=0.0, center=(1000 - 950, 0, 250), n=40))
    return insts


def shots():
    L = F.loc
    return {
        "fly": (L(60, -340, 160), L(0, 70, 10), 1600, 900, 55),
        "lane": (L(-14, -150, 6), L(0, -50, 9), 1600, 900, 62),
        "perch": (L(-28, -12, 16), L(30, 90, 10), 1600, 900, 62),
        "harbour": (np.array([1128.0, 9.0, 448.0]), np.array([1150.0, 22.0, 290.0]), 1600, 900, 62),
        "top": (L(0, 40, 760), L(0, 41, 0), 1200, 1200, 40),
    }


def in_view(nodes, eye, vfov=70.0, aspect=16 / 9, far=1024.0):
    """Max over 8 headings of the triangles whose node bbox is inside the camera frustum (streaming radius 1024)."""
    tv = math.tan(math.radians(vfov) / 2)
    th = tv * aspect
    best = (0, 0)
    for h in range(8):
        a = math.radians(h * 45)
        f = np.array([math.sin(a), -0.12, math.cos(a)])
        f /= np.linalg.norm(f)
        r = np.cross(f, [0, 1.0, 0])
        r /= np.linalg.norm(r)
        u = np.cross(r, f)
        tot = 0
        for nd in nodes:
            if nd["name"].startswith("_"):
                continue
            lo, hi = nd["v"].min(0), nd["v"].max(0)
            pts = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])] + [(lo + hi) / 2]) - eye
            zc = pts @ f
            ok = (zc > 0.5) & (zc < far) & (np.abs(pts @ r) < zc * th + 1) & (np.abs(pts @ u) < zc * tv + 1)
            if ok.any():
                tot += len(nd["f"])
        best = max(best, (tot, h * 45))
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="fly,lane,perch,harbour")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="gullhaven_v1_")
    a = ap.parse_args()
    nodes = town_nodes()
    town_tris = sum(len(n["f"]) for n in nodes)
    nodes += world_nodes()
    tris = sum(len(n["f"]) for n in nodes if not n["name"].startswith("_"))
    print(f"triangles: town {town_tris}, with ground + water: {tris}")
    print("in view from the plaza (perched, 8 headings, 16:9 at vertical FOV 70):", in_view(nodes, F.loc(0, 0, 16)))
    os.makedirs(a.out, exist_ok=True)
    S = shots()
    for s in a.shots.split(","):
        eye, tgt, W, H, fov = S[s]
        im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=F.c + [60, 10, 0], shadow_ext=300, haze=0.0003)
        path = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(path)
        print("wrote", path, flush=True)


if __name__ == "__main__":
    main()
