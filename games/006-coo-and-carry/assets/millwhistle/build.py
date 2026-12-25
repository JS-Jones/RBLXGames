#!/usr/bin/env python3
"""Millwhistle kit (style.md town table: farm village, Lavender gambrel and rounded thatch roofs, plank walls,
fieldstone). Two GLBs: out/millwhistle.glb (houses, market set, farm clutter, plaza, lanes, garden pieces) and
out/windmill.glb (Tower, Stage, Cap, Sails). Shared street pieces come from assets/crumbsby with this palette.

    python3 games/006-coo-and-carry/assets/millwhistle/build.py [--only Barn,Silo] [--render] [--export]
"""
import argparse
import json
import os
import pickle
import re
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, os.path.join(HERE, "..", "crumbsby"))
sys.path.insert(0, HERE)
import kit  # noqa: E402
import market as CM  # noqa: E402  (crumbsby market: chute, board, bell frame)
import props as CP  # noqa: E402   (crumbsby props: lamp, bench, barrel, ... with this palette)
import mw_houses as H  # noqa: E402
import mw_mill as MILL  # noqa: E402
import mw_props as P  # noqa: E402
from kit import PAL  # noqa: E402
from mw_shapes import LAVD  # noqa: E402

OUT = os.path.join(HERE, "out")
TOWN = dict(roof=PAL["lavender"], ridge=LAVD, trim=LAVD, shutter=PAL["lavender"],
            doors=[PAL["leaf"], PAL["postblue"], PAL["bark"]], flowers=[PAL["white"], PAL["cheese"], PAL["rose"]])


def lean(deg_x=0.4, deg_z=0.3):
    kx, kz = np.tan(np.radians(deg_x)), np.tan(np.radians(deg_z))

    def f(v):
        v = v.copy()
        v[:, 0] += kx * v[:, 1]
        v[:, 2] += kz * v[:, 1]
        return v
    return f


HOUSE = dict(res=1024)
PROP = dict(res=512, maxd=2.5)
SMALL = dict(res=256, maxd=2)
T = TOWN
BUILDERS = {
    "Barn": (lambda: H.barn(T), HOUSE),
    "Silo": (lambda: H.silo(T), HOUSE),
    "Longhouse": (lambda: H.longhouse(T), HOUSE),
    "Granary": (lambda: H.granary(T), HOUSE),
    "ThatchCottage": (lambda: H.cottage(T), HOUSE),
    "MillBakery": (lambda: H.bakery(T), HOUSE),
    "Stall": (lambda: P.stall(T), dict(res=1024, maxd=3)),
    "Pile": (lambda: P.pile(T), dict(res=1024, maxd=3)),
    "Chute": (lambda: CM.chute(T), dict(res=1024, maxd=3)),
    "Board": (lambda: CM.board(T), PROP),
    "BellFrame": (lambda: CM.bell_frame(T), PROP),
    "BellSwing": (lambda: CP.bell_swing2(T), dict(res=256, ground=None, maxd=1.5)),
    "HayBale": (lambda: P.hay_bale(T), SMALL),
    "HayCart": (lambda: P.hay_cart(T), PROP),
    "Beehives": (lambda: P.beehives(T), SMALL),
    "Pumpkins": (lambda: P.pumpkins(T), SMALL),
    "LittleScarecrow": (lambda: P.scarecrow(T), SMALL),
    "Pump": (lambda: P.pump(T), SMALL),
    "RailFence": (lambda: P.rail_fence(T), dict(res=128, maxd=2)),
    "Sacks": (lambda: CP.sacks(T), SMALL),
    "Barrel": (lambda: CP.barrel(T), SMALL),
    "Lamp": (lambda: CP.lamp(T), PROP),
    "Bench": (lambda: CP.bench(T), PROP),
    "Firewood": (lambda: CP.firewood(T), SMALL),
    "Hedge": (lambda: CP.hedge(T), dict(res=512, maxd=2)),
    "VegPlot": (lambda: CP.veg_plot(T), dict(res=512, maxd=2)),
    "FlowerBed": (lambda: CP.flower_bed(T), SMALL),
    "Tufts": (lambda: CP.tufts(T), dict(res=128, maxd=1.5, ao=0.15)),
    "SafePole": (lambda: CP.safe_pole(T), SMALL),
    "Bunting": (lambda: CP.bunting(T), dict(res=512, ground=None, ao=0.0)),
    "Plaza": (lambda: P.plaza(T), dict(res=2048, maxd=3, rays=4, ao=0.2, lean=False)),
    "Lane": (lambda: CP.lane(T), dict(res=1024, maxd=2, rays=4, ao=0.2, lean=False)),
}
for _n, _fn in MILL.NODES.items():
    BUILDERS["Mill" + _n] = ((lambda f=_fn: f(T)), dict(res=2048 if _n in ("Tower", "Cap") else 1024, maxd=6, lean=False, wobble=0.03,
                                                     ground=None if _n == "Sails" else 0.0))
SETS = {"millwhistle": [n for n in BUILDERS if not n.startswith("Mill") or n == "MillBakery"],
        "windmill": [n for n in BUILDERS if n.startswith("Mill") and n != "MillBakery"]}


def save(nd):
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
        pickle.dump(nd, fh)


def load(name):
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
        return pickle.load(fh)


def merge_kitinfo(set_name, info):
    """Replace (or append) only `set_name`'s block in src/shared/Models/KitInfo.luau."""
    path = os.path.join(HERE, "..", "..", "src", "shared", "Models", "KitInfo.luau")
    with open(path) as fh:
        src = fh.read()
    rows = [f"\t{set_name} = {{"]
    for n, i in info.items():
        c, sz = i["centre"], i["size"]
        rows.append(f"\t\t{n} = {{ c = Vector3.new({c[0]}, {c[1]}, {c[2]}), s = Vector3.new({sz[0]}, {sz[1]}, {sz[2]}), t = {i['tris']} }},")
    rows.append("\t},")
    block = "\n".join(rows) + "\n"
    pat = re.compile(r"^\t" + re.escape(set_name) + r" = \{\n.*?^\t\},\n", re.S | re.M)
    if pat.search(src):
        src = pat.sub(lambda _m: block, src, count=1)
    else:
        k = src.rstrip().rfind("}")
        src = src[:k] + block + "}\n"
    with open(path, "w") as fh:
        fh.write(src)


def export_sets():
    for set_name, names in SETS.items():
        nodes = [load(n) for n in names]
        tris = kit.export(nodes, os.path.join(OUT, set_name + ".glb"))
        info = {}
        for nd in nodes:
            assert len(nd["f"]) <= 20000, nd["name"]
            lo, hi = nd["v"].min(0), nd["v"].max(0)
            info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                    size=[round(float(x), 3) for x in hi - lo])
        with open(os.path.join(OUT, set_name + ".json"), "w") as fh:
            json.dump(info, fh, indent=1)
        merge_kitinfo(set_name, info)
        print(f"{set_name}.glb: {len(nodes)} nodes, {tris} tris, {os.path.getsize(os.path.join(OUT, set_name + '.glb')) / 1e6:.1f} MB")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--export", action="store_true")
    a = ap.parse_args()
    names = [n for n in a.only.split(",") if n] or list(BUILDERS)
    if a.only == "none":
        names = []
    for n in names:
        t0 = time.time()
        fn, o = BUILDERS[n]
        node = fn()
        node.name = n
        tris = node.tris()
        nd = kit.bake(node, o.get("res", 1024), ground=o.get("ground", 0.0), ao_strength=o.get("ao", 0.36), rays=o.get("rays", 10),
                      maxd=o.get("maxd", 5.0), wobble=o.get("wobble", 0.05), deform=lean() if o.get("lean", True) else None)
        save(nd)
        print(f"{n}: {tris} tris, bbox {np.round(nd['v'].max(0) - nd['v'].min(0), 1)}, {time.time() - t0:.1f}s", flush=True)
    if a.export:
        export_sets()


if __name__ == "__main__":
    main()
