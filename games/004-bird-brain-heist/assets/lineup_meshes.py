#!/usr/bin/env python3
"""Offline sheet of the cosmetic MESH variants (game 004): the 14 bird looks on the Classic / Plain texture sets with
their per-node Colors (Models/Looks.Birds; code feature parts and hats are NOT drawn here: see cosmetics_lineup.png),
and the 8 turret skins (assets/turret/build.py --skin). Writes assets/cosmetics_meshes.png.

    python3 games/004-bird-brain-heist/assets/lineup_meshes.py
"""
import os
import pickle
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshlib as M  # noqa: E402

rgb = M.rgb
BIRDS = [  # key, tex, body, head, wings, tail (Models/Looks.luau)
    ("CityPigeon", "Classic", (104, 116, 150),) * 1,
]
B = {
    "CityPigeon": ("Classic", (104, 116, 150), None, None, None),
    "Dove": ("Plain", (246, 246, 240), None, None, None),
    "Sparrow": ("Plain", (158, 110, 70), (116, 82, 56), (132, 92, 60), (116, 82, 56)),
    "Seagull": ("Plain", (244, 246, 248), None, (172, 182, 196), None),
    "Duck": ("Plain", (176, 160, 144), (40, 128, 76), (140, 120, 100), (50, 52, 60)),
    "Crow": ("Plain", (44, 46, 64), None, (64, 62, 96), None),
    "Parrot": ("Plain", (34, 168, 96), (255, 220, 70), (50, 110, 230), (50, 110, 230)),
    "Owl": ("Plain", (150, 110, 70), (176, 132, 86), (128, 92, 58), (128, 92, 58)),
    "Flamingo": ("Plain", (255, 140, 180), None, None, None),
    "Toucan": ("Plain", (40, 42, 52), None, None, None),
    "GoldenPigeon": ("Classic", (255, 198, 40), None, None, None),
    "Phoenix": ("Plain", (255, 128, 30), (255, 196, 60), (255, 150, 40), (230, 80, 40)),
    "RoboPigeon": ("Plain", (214, 222, 232), (150, 160, 176), (214, 222, 232), (150, 160, 176)),
    "Peacock": ("Plain", (30, 96, 210), None, (40, 140, 120), (60, 150, 90)),
}


def load(d, names):
    out = []
    for n in names:
        with open(os.path.join(d, "nodes", n + ".pkl"), "rb") as fh:
            out.append(pickle.load(fh))
    return out


def main():
    P = os.path.join(HERE, "pigeon", "out")
    tex = {"Classic": load(P, ["Body", "Head", "WingL", "WingR", "Tail"]),
           "Plain": load(os.path.join(P, "plain"), ["Body", "Head", "WingL", "WingR", "Tail"])}
    ident = (np.eye(3), np.zeros(3))
    tiles = []
    for key, (t, body, head, wings, tail) in B.items():
        col = {"Body": body, "Head": head or body, "WingL": wings or body, "WingR": wings or body, "Tail": tail or body}
        ns = [M.as_render(nd, rgb(*col[nd["name"]])) for nd in tex[t]]
        poses = {nd["name"]: ident for nd in ns}
        tiles.append(M.shot(ns, poses, (-8.5, 6.5, -9.5), (0, 2.3, 0.2), 360, 300, 40, key))
    T = os.path.join(HERE, "turret", "out")
    tn = ["Base", "Ring", "Head", "Radar", "Mount", "Barrel"]
    for key in ["Sentry", "DesertCamo", "JungleCamo", "ToySoldier", "RoboSentry", "DiscoDome", "GoldSentry", "ChromeSentry"]:
        d = T if key == "Sentry" else os.path.join(T, "skins", key)
        ns = [M.as_render(nd) for nd in load(d, tn)]
        poses = {nd["name"]: ident for nd in ns}
        tiles.append(M.shot(ns, poses, (-26, 18, -28), (0, 5.5, 0), 360, 300, 40, key, scale=0.5))
    cols = 6
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 360, rows * 300), (30, 36, 60))
    for i, im in enumerate(tiles):
        sheet.paste(im, ((i % cols) * 360, (i // cols) * 300))
    out = os.path.join(HERE, "cosmetics_meshes.png")
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main()
