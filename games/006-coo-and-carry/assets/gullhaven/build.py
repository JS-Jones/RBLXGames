#!/usr/bin/env python3
"""Gullhaven kit (style.md v2 town table: the harbour town): 5 reused house shapes, the market set (fish stall,
fish pile, chute, Post Board, ship's bell), harbour clutter (pots, nets, barrels, buoys, cranes, jetties, sea wall,
steps, gull posts), the cobbled quay plaza and lanes; the banded lighthouse (nodes Light*) and Captain Flounder's
boat in their own set.

    python3 games/006-coo-and-carry/assets/gullhaven/build.py [--only Cottage,NetShed] [--no-render] [--export]

Frame: Roblox (+Y up, front = -Z, studs), every node's origin = its base centre (y 0). Writes out/nodes/<Name>.pkl,
previews/<Name>.png, and with --export out/gullhaven.glb + out/lighthouse.glb (+ .json) and their KitInfo rows.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import kitio  # noqa: E402
from common import TOWN  # noqa: E402

OUT = os.path.join(HERE, "out")

import houses as H  # noqa: E402

HOUSE = dict(res=1024)
PROP = dict(res=512, maxd=2.5)
SMALL = dict(res=256, maxd=2)
BUILDERS = {
    "NetShed": (lambda: H.net_shed(TOWN), HOUSE),
    "Cottage": (lambda: H.cottage(TOWN), HOUSE),
    "HarbourHouse": (lambda: H.harbour_house(TOWN), HOUSE),
    "BoatShed": (lambda: H.boat_shed(TOWN), HOUSE),
    "Lookout": (lambda: H.lookout(TOWN), HOUSE),
}
try:
    import market as MK  # noqa: E402
    BUILDERS.update(MK.builders(TOWN, PROP, SMALL))
except ImportError:
    pass
try:
    import props as P  # noqa: E402
    BUILDERS.update(P.builders(TOWN, PROP, SMALL))
except ImportError:
    pass
try:
    import lighthouse as LH  # noqa: E402
    BUILDERS.update(LH.builders(TOWN))
except ImportError:
    pass
SETS = {
    "gullhaven": lambda: [n for n in BUILDERS if not n.startswith("Light") and not n.startswith("Boat_")],
    "lighthouse": lambda: [n for n in BUILDERS if n.startswith("Light") or n.startswith("Boat_")],
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--export", action="store_true")
    a = ap.parse_args()
    names = [n for n in a.only.split(",") if n] or list(BUILDERS)
    if a.only == "none":
        names = []
    kitio.bake_all(BUILDERS, names, OUT, None if a.no_render else os.path.join(HERE, "previews"))
    if a.export:
        for s, fn in SETS.items():
            kitio.export_set(OUT, s, fn())


if __name__ == "__main__":
    main()
