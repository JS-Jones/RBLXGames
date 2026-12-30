#!/usr/bin/env python3
"""Play-camera previews of the whole rig (Spud + chair + fork + a cake), using the cached nodes from the four build
scripts (run them first). Writes reviews/renders/rig_*.png.

    python3 games/007-spud-gets-up/assets/rig_preview.py
"""
import importlib.util
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import common as C  # noqa: E402
from common import T  # noqa: E402


def load(name):
    spec = importlib.util.spec_from_file_location(name + "_build", os.path.join(HERE, name, "build.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod, pickle.load(open(os.path.join(C.OUT, f"{name}_nodes.pkl"), "rb"))


spud, sn = load("spud")
chair, cn = load("chair")
fork, fn = load("fork")
cakes, kn = load("cakes")
KN = {nd["name"]: nd for nd in kn}


def rig(expr, angle, L, at=(0, 0), tilt=0.0, skin=None, look=(0, 0, -1), chair_tint=None):
    skin = T["Russet"] if skin is None else skin
    inst = spud.pose(sn, expr, skin, look=look, fork=(angle, L))
    inst += [C.inst(nd, (chair_tint if chair_tint is not None else T["Plum"]) if nd["name"] in ("Seat", "Back") else None)
             for nd in cn if nd["name"] not in ("GoldRim", "Flower")]
    inst += fork.pose(fn, angle, L, spud.FORK_Z, T["Plum"])
    R = C.rz(tilt)
    t = np.array([at[0], at[1], 0.0])
    for d in inst:
        d["v"] = d["v"] @ R.T + t
        d["n"] = d["n"] @ R.T
    return inst


def cake(kind, x, y):
    out = [C.inst(KN[kind], None, None, (x, y, 0))]
    if kind == "Tonight":
        out.append(C.inst(KN["Flame"], None, None, (x, y, 0)))
    return out


def main():
    tiles = []
    floor = -2.05
    # close: reaching for the sponge (fork tip at the cake)
    a = rig("Cake", 180 + 12, 6.0, look=(-0.5, -0.25, -1))
    a += cake("Sponge", -6.6, floor)
    tiles.append(C.view(a, (-2.5, 0.4, 0), 9, 900, 600, label="Seeing cake: fork 6 studs at the sponge", wall=T["BlushPink"], floor_y=floor))
    b = rig("Straining", 60, 3.2)
    tiles.append(C.view(b, (0.5, 1.2, 0), 9, 900, 600, label="Straining: fork 3.2 up-left (screen right is -X)", wall=T["BlushPink"], floor_y=floor))
    c = rig("Falling", 100, 9.0, tilt=-25)
    tiles.append(C.view(c, (-0.5, 3.0, 0), 13, 900, 600, label="Falling: fork at full 9 studs", wall=T["BlushPink"]))
    d = rig("Bored", 200, 2.5, look=(-0.5, -0.3, -1))
    d += cake("Mouldy", -5.0, floor)
    tiles.append(C.view(d, (-2.0, 0.4, 0), 9, 900, 600, label="Bored + the mouldy cake, fork 2.5", wall=T["BlushPink"], floor_y=floor))
    C.sheet(tiles, 2, os.path.join(C.REN, "rig_close.png"))
    # the real play framing: 50 studs tall, chair at 40 % from the bottom
    e = rig("Determined", 35, 7.0)
    e += cake("Choc", 12, floor)
    e += cake("Cupcake", -14, floor)
    img = C.view(e, (0, 0.4 + 50 * 0.1, 0), 50, 1920, 1080, label="Play camera: 50 studs visible (FOV 30)",
                 wall=T["BlushPink"], floor_y=floor)
    img.save(os.path.join(C.REN, "rig_playcam.png"))
    crop = img.crop((960 - 160, 560, 960 + 160, 760)).resize((640, 400))
    crop.save(os.path.join(C.REN, "rig_playcam_zoom.png"))
    print("-> reviews/renders/rig_close.png, rig_playcam.png, rig_playcam_zoom.png")


if __name__ == "__main__":
    main()
