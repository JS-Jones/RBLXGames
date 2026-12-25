#!/usr/bin/env python3
"""Edge review shots + in-view triangle counts (worst of 8 headings, no distance limit for the edge).

    python3 games/006-coo-and-carry/assets/edge/preview_edge.py [--shots high,mid,sea,low] [--prefix edge_v1_]
"""
import argparse
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..")
GAME = os.path.abspath(os.path.join(ASSETS, ".."))
sys.path.insert(0, ASSETS)
import preview  # noqa: E402

SHOTS = {
    "high": ((-1300, 600, 1300), (-4200, 200, 4200)),       # SW corner at the ceiling, looking out over the hills
    "high2": ((1300, 600, -1300), (-2000, 150, -4600)),     # NE corner at the ceiling, looking north-west along the edge
    "mid": ((-1200, 300, -300), (-5000, 260, -900)),         # west, y 300, looking out
    "sea": ((1000, 300, 600), (4500, 60, 400)),              # over Gullhaven, looking east over the bay
    "low": ((-900, 60, 900), (-3000, 80, 2600)),             # low over the south-west fields
    "top": ((0, 9000, 1), (0, 0, 0)),
}


def load_dir(d, pref):
    out = []
    if not os.path.isdir(d):
        return out
    for fn in sorted(os.listdir(d)):
        if any(fn.startswith(p) for p in pref) and fn.endswith(".pkl"):
            with open(os.path.join(d, fn), "rb") as fh:
                out.append(pickle.load(fh))
    return out


def scene():
    edge = load_dir(os.path.join(HERE, "out", "nodes"), ["E_"])
    tiles = load_dir(os.path.join(ASSETS, "ground", "out", "nodes"), ["S_", "Tile_"])
    tiles += load_dir(os.path.join(ASSETS, "gullhaven", "out", "nodes"), ["S_", "ShoreWater"])
    nodes = [preview.inst(n) for n in edge + tiles]
    nodes.append(preview.ground_disc(1500, color=(0.47, 0.75, 0.32), y=0.0, name="_fill", center=(0, 0, 0), n=40))
    # the sea parts (Ground.sea + Edge.sea): one plane at SeaY
    g = preview.ground_disc(2800, color=(0.16, 0.55, 0.82), y=-2.0, name="_sea", center=(3900, 0, 0), n=60)
    g["v"][:, 0] = np.maximum(g["v"][:, 0], 1150)
    nodes.append(g)
    return nodes, edge


def view_tris(nodes, eye, fov_h=80.0, fov_v=50.0):
    best = 0
    for h in range(8):
        a = math.radians(h * 45)
        f = np.array([math.sin(a), -0.2, math.cos(a)])
        f /= np.linalg.norm(f)
        r = np.cross(f, [0, 1.0, 0])
        r /= np.linalg.norm(r)
        u = np.cross(r, f)
        n = 0
        for nd in nodes:
            lo, hi = nd["v"].min(0), nd["v"].max(0)
            c, rad = (lo + hi) / 2, float(np.linalg.norm(hi - lo)) / 2
            d = c - eye
            z = d @ f
            if z < -rad:
                continue
            if abs(d @ r) - rad > max(z, 0) * math.tan(math.radians(fov_h / 2)) or abs(d @ u) - rad > max(z, 0) * math.tan(math.radians(fov_v / 2)):
                continue
            n += len(nd["f"])
        best = max(best, n)
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="high,mid,sea,low")
    ap.add_argument("--prefix", default="edge_v1_")
    ap.add_argument("--haze", type=float, default=0.0001)
    a = ap.parse_args()
    nodes, edge = scene()
    print("edge triangles:", sum(len(n["f"]) for n in edge))
    for p in ((0, 600, 0), (-1400, 600, 1400), (1400, 600, -1400), (-1400, 300, 0), (-500, 300, 500), (-1400, 60, 0)):
        print("edge tris in view from", p, view_tris(edge, np.array(p, float)))
    out = os.path.join(GAME, "reviews", "renders")
    for s in a.shots.split(","):
        eye, tgt = SHOTS[s]
        w, h = (1200, 1200) if s == "top" else (1600, 900)
        im = preview.render(nodes, eye, tgt, w, h, 40 if s == "top" else 70, shadow_center=(0, 0, 0), shadow_ext=9000,
                            haze=0 if s == "top" else a.haze)
        p = os.path.join(out, f"{a.prefix}{s}.png")
        im.save(p)
        print("wrote", p)


if __name__ == "__main__":
    main()
