#!/usr/bin/env python3
"""Three fork design sketches (quick bakes), rendered from the duel camera's angle and side-on.
    python3 games/008-fork-duel/assets/fork/sketch.py   -> reviews/renders/fork_sketches.png
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import shapes as S  # noqa: E402

STEEL = C.T["Steel"]
ACC = C.T["Side1"]


def tube(name, z0, z1, r, col, metal=0.9, rough=0.25):
    fn = lambda p: (np.maximum(np.hypot(p[:, 0], p[:, 1]) - r, np.maximum(p[:, 2] - z0, z1 - p[:, 2]))).astype(np.float32)  # noqa: E731
    return C.node(name, fn, (-r - 0.1, -r - 0.1, z1 - 0.1), (r + 0.1, r + 0.1, z0 + 0.1), 0.03, 400, 64,
                  C.solid(col), metal, rough)


def build(key):
    title, head, grip = S.DESIGNS[key]
    L = 8.0
    nodes = []
    h = C.node("Head", head, (-1.3, -0.6, -0.4), (1.3, 0.6, 3.0), 0.02, 4000, 128, C.solid(STEEL, head), 0.9, 0.22)
    nodes.append(C.inst(h, t=(0, 0, -L)))
    g = C.node("Grip", grip, (-1.0, -1.0, -0.2), (1.0, 1.0, 3.3), 0.025, 3000, 128, C.solid(ACC, grip), 0.0, 0.45)
    nodes.append(C.inst(g))
    seg = L - S.FRONT + S.COLLAR_Z
    for i, r in enumerate(S.SEG_R):
        z0 = S.COLLAR_Z - seg / 3 * i
        t = tube(f"Seg{i}", z0, z0 - seg / 3 - 0.1, r, STEEL)
        nodes.append(C.inst(t))
    return title, nodes


def main():
    tiles = []
    for key in S.DESIGNS:
        title, nodes = build(key)
        # duel camera: behind and above the holder, looking down the table
        tiles.append(C.label(C.render(nodes, (6.5, 4.5, 3.5), (0, 0, -4.2), 620, 420, 50, ss=2), f"{key}: {title}"))
        tiles.append(C.label(C.render(nodes, (2.4, 3.2, -3.4), (0, -0.2, -6.9), 620, 420, 40, ss=2), f"{key}: head"))
        tiles.append(C.label(C.render(nodes, (3.0, 1.4, 3.2), (0, 0, 0.6), 620, 420, 40, ss=2), f"{key}: grip"))
    C.sheet(tiles, 3, os.path.join(C.REN, "fork_sketches.png"))
    print("-> reviews/renders/fork_sketches.png")


if __name__ == "__main__":
    main()
