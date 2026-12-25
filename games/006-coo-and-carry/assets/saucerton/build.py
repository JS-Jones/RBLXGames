#!/usr/bin/env python3
"""Saucerton kit (style.md v2 "The other four towns": the porcelain town): 5 reused house shapes + Bess's teashop,
the Grand Teapot (nodes Teapot*), the market set, signature clutter, the saucer plaza and flagstone lanes.

    python3 games/006-coo-and-carry/assets/saucerton/build.py [--only Teacup,Cake] [--no-render] [--export]

Frame: Roblox (+Y up, front = -Z, studs), every node's origin = its base centre (y 0). Writes out/nodes/<Name>.pkl,
previews/<Name>.png, and with --export out/saucerton.glb + out/teapot.glb (+ .json) and their KitInfo rows.
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import kitio  # noqa: E402
from kit import PAL  # noqa: E402

OUT = os.path.join(HERE, "out")
TOWN = dict(roof=PAL["rose"], ridge=PAL["rosed"], trim=PAL["white"], shutter=PAL["seateal"],
            doors=[PAL["seateal"], PAL["postblue"], PAL["rosed"]], flowers=[PAL["white"], PAL["cheese"], PAL["lavender"]])

import houses as H  # noqa: E402
import market as MK  # noqa: E402
import props as P  # noqa: E402
import teapot as TP  # noqa: E402

HOUSE = dict(res=1024)
PROP = dict(res=512, maxd=2.5)
SMALL = dict(res=256, maxd=2)
BUILDERS = {
    "Teacup": (lambda: H.teacup(TOWN), HOUSE),
    "SugarBowl": (lambda: H.sugar_bowl(TOWN), HOUSE),
    "Cake": (lambda: H.cake(TOWN), HOUSE),
    "Potter": (lambda: H.potter(TOWN), HOUSE),
    "Gables": (lambda: H.gables(TOWN), HOUSE),
    "Teashop": (lambda: H.teashop(TOWN), HOUSE),
}
for _n, (_fn, _o) in TP.NODES.items():
    BUILDERS["Teapot" + _n] = ((lambda f=_fn: f(TOWN)), _o)
if hasattr(MK, "stall"):
    BUILDERS.update({
        "Stall": (lambda: MK.stall(TOWN), dict(res=1024, maxd=3)),
        "Pile": (lambda: MK.pile(TOWN), dict(res=1024, maxd=3)),
        "Chute": (lambda: MK.chute(TOWN), dict(res=1024, maxd=3)),
        "Board": (lambda: MK.board(TOWN), PROP),
        "BellFrame": (lambda: MK.bell_frame(TOWN), PROP),
        "BellSwing": (lambda: MK.bell_swing(TOWN), dict(res=256, ground=None, maxd=1.5)),
    })
if hasattr(P, "builders"):
    BUILDERS.update(P.builders(TOWN, PROP, SMALL))
SETS = {
    "saucerton": lambda: [n for n in BUILDERS if not n.startswith("Teapot")],
    "teapot": lambda: [n for n in BUILDERS if n.startswith("Teapot")],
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
