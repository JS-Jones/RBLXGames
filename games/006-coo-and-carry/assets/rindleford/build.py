#!/usr/bin/env python3
"""Rindleford + Cheese Mountain kits (style.md v2 town table: alpine chalets on the cheese plateau; the Producer's
brief for game 006). Sets:
  cheesemtn   Cheese Mountain: MtnRock0..3, MtnCheese0..3, MtnTop, MtnWheel, MtnWedge (assets/rindleford/mountain.py)
  rindleford  the town: house shapes, Mayor Brie's town hall, Shepherd Fennel's chalet, market set, clutter, plaza, lanes

    python3 games/006-coo-and-carry/assets/rindleford/build.py [--only A,B] [--no-render] [--export]

Frame: Roblox (+Y up, front = -Z, studs). Writes out/nodes/<Name>.pkl, previews/<Name>.png, and with --export
out/<set>.glb (+ .json) and the set's KitInfo rows (Saucerton's kitio: only this set's block is touched).
"""
import argparse
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
_spec = importlib.util.spec_from_file_location("north_kitio", os.path.join(HERE, "..", "saucerton", "kitio.py"))
kitio = importlib.util.module_from_spec(_spec)      # the north towns' shared plumbing (unchanged)
_spec.loader.exec_module(kitio)
from kit import PAL  # noqa: E402
import paint  # noqa: E402,F401
import mountain as MT  # noqa: E402

OUT = os.path.join(HERE, "out")
TOWN = dict(roof=PAL["cheese"], ridge=PAL["cheesed"], trim=PAL["white"], shutter=PAL["postblue"],
            doors=[PAL["postblue"], PAL["leaf"], PAL["bark"]], flowers=[PAL["rose"], PAL["white"], PAL["cheese"]])

TERRAIN = dict(res=2048, ground=None, maxd=18.0, rays=6, ao=0.3, wobble=0.0, lean=False)
BUILDERS = {}
for _q in range(4):
    BUILDERS[f"MtnRock{_q}"] = ((lambda q=_q: MT.rock_node(q)), TERRAIN)
    BUILDERS[f"MtnCheese{_q}"] = ((lambda q=_q: MT.cheese_node(q)), dict(TERRAIN, maxd=10.0))


def _top():
    import json
    pj = os.path.join(OUT, "paths.json")
    paths, shade = [], []
    if os.path.exists(pj):
        with open(pj) as fh:
            d = json.load(fh)
        paths, shade = d.get("paths", []), d.get("shade", [])
    return MT.top_node(paths, shade)


BUILDERS["MtnTop"] = (_top, dict(res=2048, ground=None, maxd=2.0, rays=2, ao=0.0, wobble=0.0, lean=False))
BUILDERS["MtnWheel"] = (MT.wheel_node, dict(res=2048, ground=0.0, maxd=14.0, rays=8, ao=0.4, wobble=0.0, lean=False))
BUILDERS["MtnWedge"] = (MT.wedge_node, dict(res=1024, ground=0.0, maxd=10.0, rays=8, ao=0.4, wobble=0.0, lean=False))
MTN = [n for n in BUILDERS]

try:
    import town as TW            # houses, market, props (added as they land)
    BUILDERS.update(TW.builders(TOWN))
except ImportError:
    TW = None

SETS = {
    "cheesemtn": lambda: MTN,
    "rindleford": lambda: [n for n in BUILDERS if n not in MTN],
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--export", default="", help="comma list of sets, or 'all'")
    a = ap.parse_args()
    names = [n for n in a.only.split(",") if n] or list(BUILDERS)
    if a.only == "none":
        names = []
    kitio.bake_all(BUILDERS, names, OUT, None if a.no_render else os.path.join(HERE, "previews"))
    if a.export:
        for s in (SETS if a.export == "all" else a.export.split(",")):
            kitio.export_set(OUT, s, SETS[s]())


if __name__ == "__main__":
    main()
