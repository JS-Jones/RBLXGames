#!/usr/bin/env python3
"""Assemble Saucerton from the baked nodes + out/plan.json + the Layout positions World uses (market pieces on the
town frame, the teapot, Bess's teashop), with the north ground tiles and countryside when built, and render review
shots (flying height, street level, the perch pads) with assets/preview.py. Prints the triangles in view.

    python3 games/006-coo-and-carry/assets/saucerton/town_preview.py [--shots fly,street,market,pads,top]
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
sys.path.insert(0, HERE)
import preview  # noqa: E402
import townplan as TPL  # noqa: E402
from kit import rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
F = TPL.Frame("Saucerton")
_cache = {}
_nat = []


def node(name, d=OUT):
    key = (d, name)
    if key not in _cache:
        with open(os.path.join(d, "nodes", name + ".pkl"), "rb") as fh:
            _cache[key] = pickle.load(fh)
    return _cache[key]


def nature():
    if _nat:
        return _nat[0]
    import importlib.util
    spec = importlib.util.spec_from_file_location("crumbsby_town_preview", os.path.join(HERE, "..", "crumbsby", "town_preview.py"))
    CT = importlib.util.module_from_spec(spec)       # Crumbsby's loader for the second builder's Nature pack
    spec.loader.exec_module(CT)
    _nat.append(CT.nature_nodes())
    return _nat[0]


def frame_cf(x, z, y=0.0, yaw=0.0):
    return F.loc(x, z, y), F.yaw + yaw


def town_nodes():
    insts = []
    k = [0]

    def add(name, pos, yaw=0.0, scale=1.0, d=OUT):
        k[0] += 1
        insts.append(preview.inst(node(name, d), rotY(yaw), pos, scale, name=f"{name}#{k[0]}"))
    nat = nature()
    with open(os.path.join(OUT, "plan.json")) as fh:
        for it in json.load(fh):
            if it["k"] == "nature":
                if it["n"] in nat:
                    k[0] += 1
                    insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), (it["x"], it["y"], it["z"]), it["s"], name=f"{it['n']}#{k[0]}"))
                continue
            add(it["n"], (it["x"], it["y"], it["z"]), it["r"], it["s"])
    for name, (x, z) in (("Stall", (-28, -6)), ("Chute", (28, -6)), ("Board", (0, 24)), ("BellFrame", (0, -36)), ("Pile", (-50, 4))):
        p, yaw = frame_cf(x, z)
        add(name, p, yaw)
    p, yaw = frame_cf(0, -36, 11.0)
    add("BellSwing", p, yaw)
    # Bess's teashop (Layout.Buildings.SaucertonTeashop: local (50, 32) facing the centre)
    tp = F.loc(50, 32)
    add("Teashop", tp, TPL.yaw_facing(tp, F.c))
    # the teapot (landmark: local (-44, 48) facing the centre)
    lp = F.loc(-44, 48)
    for n in ("Body", "Lid", "Spout", "Handle", "Balcony"):
        add("Teapot" + n, lp, TPL.yaw_facing(lp, F.c))
    return insts


def world_nodes(cx, cz, radius):
    """Ground tiles and countryside (assets/ground_north) near (cx, cz), when built."""
    insts = []
    gd = os.path.join(HERE, "..", "ground_north", "out")
    if os.path.isdir(os.path.join(gd, "nodes")):
        for fn in sorted(os.listdir(os.path.join(gd, "nodes"))):
            nd = node(fn[:-4], gd)
            c = (nd["v"].min(0) + nd["v"].max(0)) / 2
            if math.hypot(c[0] - cx, c[2] - cz) < radius:
                insts.append(preview.inst(nd, name=fn[:-4]))
        nat = nature()
        pj = os.path.join(gd, "plan.json")
        if os.path.exists(pj):
            with open(pj) as fh:
                for i, it in enumerate(json.load(fh)["items"]):
                    if it["n"] in nat and math.hypot(it["x"] - cx, it["z"] - cz) < radius:
                        insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), (it["x"], it["y"], it["z"]), it["s"], name=f"{it['n']}#n{i}"))
    else:
        insts.append(preview.ground_disc(700, color=(0.49, 0.77, 0.33), y=-0.05, center=F.c, n=60))
    return insts


def shots():
    c = F.c
    fwd = F.f
    right = F.right
    up = np.array([0, 1.0, 0])

    def L(x, z, y):
        return F.loc(x, z, y)
    return {
        # arriving from the Scarecrow side at flying height, the plaza and the teapot ahead
        "fly": (L(60, -330, 150), L(-10, 10, 10), 1600, 900, 55),
        "street": (L(-6, -150, 6), L(0, -60, 10), 1600, 900, 62),
        "market": (L(10, -60, 26), L(-14, 10, 6), 1600, 900, 58),
        "pads": (L(-28, -26, 16), L(20, 10, 12), 1600, 900, 60),
        "teapot": (L(-120, -20, 40), L(-44, 48, 26), 1600, 900, 55),
        "top": (L(0, 0, 700), L(0, 1, 0), 1200, 1200, 40),
        "far": (L(-300, -700, 260), L(0, 0, 20), 1600, 900, 50),
    }


def in_view(nodes, eye, vfov=70.0, aspect=16 / 9, far=2500.0):
    """Max over 8 headings of the triangles whose node bbox (any corner or centre) is inside the camera frustum."""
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
    ap.add_argument("--shots", default="fly,street,market,pads,teapot")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="saucerton_")
    ap.add_argument("--radius", type=float, default=1100.0)
    a = ap.parse_args()
    nodes = town_nodes()
    town_tris = sum(len(n["f"]) for n in nodes)
    nodes += world_nodes(F.c[0], F.c[2], a.radius)
    tris = sum(len(n["f"]) for n in nodes if not n["name"].startswith("_"))
    print(f"triangles: town {town_tris}, with ground + countryside within {a.radius:.0f}: {tris}")
    print("in view from the plaza (perched, 8 headings, 16:9 at vertical FOV 70):", in_view(nodes, F.loc(0, 0, 16)))
    os.makedirs(a.out, exist_ok=True)
    S = shots()
    for s in a.shots.split(","):
        eye, tgt, W, H, fov = S[s]
        im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=F.c + [0, 10, 0], shadow_ext=260, haze=0.0003)
        path = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(path)
        print("wrote", path)


if __name__ == "__main__":
    main()
