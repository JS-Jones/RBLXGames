#!/usr/bin/env python3
"""Contact sheet of the lazy day's props (src/shared/Models/DayProps.luau). Owner: world-builder.

Input: a part dump, one line per visible part: P|tag|name|class|shape|cf(12)|size(3)|colour(3)|transparency|material
(Ball = a ball or a sphere mesh, Wedge = a WedgePart). `assets/room/dayprops.sh dump` makes one offline, running
DayProps under a small Roblox mock (roblox_mock.luau) with the standalone luau CLI; a dump from a real server works too. Each tag becomes one tile, drawn from
the game camera's side (+Z), a little above.

    python3 games/009-cake-reach/assets/room/dayprops.py <dump.txt> [out.png] [tag,tag,...]
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import common as C  # noqa: E402
from common import K  # noqa: E402

TILE = (300, 250)


def parse(path):
    tags = {}
    for line in open(path, errors="replace"):
        if not line.startswith("P|"):
            continue
        f = line.strip().split("|")
        _, tag, name, cls, shape, cf, size, col, tr, mat = f[:10]
        cf = np.array(list(map(float, cf.split(","))))
        tags.setdefault(tag, []).append(dict(
            name=name, shape=shape, pos=cf[:3], R=cf[3:].reshape(3, 3), size=np.array(list(map(float, size.split(",")))),
            col=np.array(list(map(float, col.split(",")))), tr=float(tr), mat=mat))
    return tags


def node(p):
    s = p["size"] / 2
    if p["shape"] == "Ball":
        part = C.M.sphere((0, 0, 0), 1.0, 20, 12)
        v, f = part.v * s, part.f
    elif p["shape"] == "Cylinder":
        part = K.lathe([(0.0, -1), (1, -1), (1, 1), (0.0, 1)], 24, origin=(0, 0, 0), axis=(1, 0, 0))
        v, f = part.v * s, part.f
    elif p["shape"] == "Wedge":
        # the full faces are the bottom (-Y) and the back (+Z); the slope faces front and up
        q = np.array([(-1, -1, -1), (1, -1, -1), (-1, -1, 1), (1, -1, 1), (-1, 1, 1), (1, 1, 1)], float)
        v = q * s
        f = np.array([(0, 2, 1), (1, 2, 3), (2, 4, 3), (3, 4, 5), (0, 1, 4), (1, 5, 4), (0, 4, 2), (1, 3, 5)])
    else:
        part = K.rbox((0, 0, 0), (1, 1, 1), 0.001, 1)
        v, f = part.v * s, part.f
    v = v @ p["R"].T + p["pos"]
    col = np.clip(p["col"], 0, 1)
    if p["tr"] > 0.01:     # no alpha in the rasteriser: wash see-through parts toward the backdrop instead
        col = col * (1 - p["tr"] * 0.5) + np.array([0.86, 0.9, 0.86]) * p["tr"] * 0.5
    nd = C.flat(p["name"], v, f, col, rough=0.35 if p["mat"] in ("Metal", "Glass") else 0.75)
    if p["mat"] == "Neon":
        nd["emissive"] = 1.6
    return nd


def tile(tag, parts):
    nodes = [node(p) for p in parts]
    allv = np.concatenate([n["v"] for n in nodes])
    lo, hi = allv.min(0), allv.max(0)
    c = (lo + hi) / 2
    ext = max(hi[0] - lo[0], (hi[1] - lo[1]) * TILE[0] / TILE[1], 0.3)
    fov = 28
    dist = ext * 0.62 / np.tan(np.radians(fov) / 2) + (hi[2] - lo[2]) / 2
    eye = c + np.array([0.0, dist * 0.22, dist])
    im = C.render(nodes, eye, c, TILE[0], TILE[1], fov=fov, ss=2, bg=(0.64, 0.74, 0.66), shadow_center=c,
                  shadow_ext=float(max(hi - lo)) * 1.4 + 0.5, vignette=0.0)
    d = hi - lo
    return C.label(im, f"{tag}  {d[0]:.2f} x {d[1]:.2f}", size=15)


def main(path, out=None, only=None):
    tags = parse(path)
    names = [t for t in tags if not only or t in only]
    tiles = [tile(t, tags[t]) for t in names]
    dst = out or os.path.join(C.REN, "day_props.png")
    C.sheet(tiles, min(6, len(tiles)), dst)
    print("wrote", dst, len(tiles), "tiles")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None, sys.argv[3].split(",") if len(sys.argv) > 3 else None)
