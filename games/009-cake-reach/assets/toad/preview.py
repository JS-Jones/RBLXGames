#!/usr/bin/env python3
"""Bartleby previews and clip test (game 009). Owner: world-builder. Mortimer's poses (walrus/preview) drive him; the
Muzzle and Tufts ride the head, the Scarf rides the body.

    python3 games/009-cake-reach/assets/toad/preview.py [seated] [side] [clip]   # -> reviews/renders/pip.png, pip_side.png
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import V  # noqa: E402
from walrus import pose as PZ  # noqa: E402
from walrus import preview as WP  # noqa: E402
from walrus import cliptest as CT  # noqa: E402
from walrus import build as W  # noqa: E402
from toad import build as PP  # noqa: E402

NODES = pickle.load(open(PP.PKL, "rb"))
W.jumper_sdf = PP.PB.cardigan_sdf
CT.SELF = CT.SELF + ("Muzzle", "Cravat", "Lap")
_COMPOSE = PZ.compose


def compose(P):
    insts, pts = _COMPOSE(NODES, P)
    neck, hip = pts["neck"], pts["hip"]
    m = P.get("moustache", 0.0)
    A = C.rot((1, 0, 0), 12 * max(m, 0.0)) @ np.diag([1 + 0.04 * m, 1 + 0.1 * m, 1 + 0.14 * m])
    insts.append(C.inst(NODES["Muzzle"], PZ.comp(neck, PZ.about(A, PP.JAW_ROOT))))
    insts.append(C.inst(NODES["Cravat"], hip, sheen=0.3))
    if "Lap" in NODES:
        insts.append(C.inst(NODES["Lap"], pts["root"], sheen=0.4))
    return insts, pts


def shot(path, eye, tgt, note):
    P = dict(WP.POSES["Resting"])
    P.update(head=PZ.head_turn(-10, 0, 3), lids=0.7071, brow=0, hat=0, bobble=0)   # lids / brows as authored
    insts, pts = compose(P)
    scene = insts + WP.chair_insts(pts["chair"]) + [WP.set_piece(WP.floor_node()), WP.set_piece(WP.wall_node(7.0))]
    im = C.render(scene, eye, tgt, 1200, 900, fov=36, ss=2, shadow_center=V(0, 3, 0), shadow_ext=12, exposure=0.85)
    C.label(im, note, size=26).save(os.path.join(C.REN, path))


def seated():
    shot("bartleby.png", V(-8.0, 6.6, -14.0), V(-0.1, 4.9, 0), "Bartleby: seated, front three-quarter")


def side():
    shot("bartleby_side.png", V(-15.5, 6.8, -5.5), V(0, 5.0, -0.6), "Bartleby: side, from his front left (play camera side)")


def hands():
    P = dict(WP.reach_pose(25, (-0.05, 0.3, -1), 80), lids=0.7071, brow=0, hat=0, bobble=0)
    insts, pts = compose(P)
    g = pts["gripL"]
    scene = insts + WP.chair_insts(pts["chair"]) + WP.fork_insts(pts["MtL"], -1) + [WP.set_piece(WP.wall_node(7.0))]
    im = C.render(scene, g + V(-1.5, 1.6, -3.6), g, 900, 900, fov=30, ss=2, shadow_center=g, shadow_ext=5, exposure=0.9)
    C.label(im, "Bartleby: hand on the fork (curl 80)", size=24).save(os.path.join(C.REN, "bartleby_hands.png"))


def clip():
    PZ.compose = lambda nodes, P, extra=(): compose(P)
    worst = 0.0
    try:
        for name, P in WP.POSES.items():
            print(name)
            out, bad = CT.report(NODES, P)
            worst = min(worst, min(out.values()))
    finally:
        PZ.compose = _COMPOSE
    print("worst", round(worst, 3))


if __name__ == "__main__":
    for w in sys.argv[1:] or ["seated", "side"]:
        print(w, flush=True)
        globals()[w]()
