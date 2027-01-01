#!/usr/bin/env python3
"""Prudence previews and clip test (game 009). Owner: world-builder. Reuses walrus/pose, preview and cliptest:
her rig is Mortimer's, so the same poses drive her; only Muzzle, Quills and Glasses are placed here (head frame).

    python3 games/009-cake-reach/assets/prudence/preview.py [seated] [clip]   # -> reviews/renders/prudence.png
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
from prudence import build as PB  # noqa: E402

P_NODES = pickle.load(open(PB.PKL, "rb"))
W.jumper_sdf = PB.cardigan_sdf          # the clip test checks her own cardigan
CT.SELF = CT.SELF + ("Muzzle", "Quills", "Glasses", "Lap")
_COMPOSE = PZ.compose


def compose(P):
    insts, pts = _COMPOSE(P_NODES, P)
    neck = pts["neck"]
    m = P.get("moustache", 0.0)
    A = C.rot((1, 0, 0), 12 * max(m, 0.0) + P.get("flap", 0.0)) @ np.diag([1 + 0.04 * m, 1 + 0.1 * m, 1 + 0.14 * m])
    insts.append(C.inst(P_NODES["Muzzle"], PZ.comp(neck, PZ.about(A, PB.MOUS_ROOT))))
    insts.append(C.inst(P_NODES["Quills"], neck))
    if "Lap" in P_NODES:
        insts.append(C.inst(P_NODES["Lap"], pts["root"], sheen=0.4))
    g = P.get("glasses", 0.0)
    insts.append(C.inst(P_NODES["Glasses"], PZ.comp(neck, (np.eye(3), V(0, -0.012 * g, -0.01 * g)))))
    return insts, pts


def seated():
    P = dict(WP.POSES["Resting"])
    P.update(head=PZ.head_turn(-12, 0, 4), lids=0.55, brow=-8)
    insts, pts = compose(P)
    scene = insts + WP.chair_insts(pts["chair"]) + [WP.set_piece(WP.floor_node()), WP.set_piece(WP.wall_node(7.0))]
    im = C.render(scene, V(-8.0, 6.6, -14.0), V(-0.1, 4.9, 0), 1200, 900, fov=36, ss=2, shadow_center=V(0, 3, 0),
                  shadow_ext=12, exposure=0.85)
    C.label(im, "Prudence: seated, front three-quarter", size=26).save(os.path.join(C.REN, "prudence.png"))


def face():
    P = dict(WP.POSES["Resting"])
    P.update(lids=0.55, brow=-8)
    insts, pts = compose(P)
    im = C.render(insts + [WP.set_piece(WP.wall_node(7.0))], V(-3.2, 8.0, -10.5), V(0, 7.5, -0.8), 900, 900, fov=22,
                  ss=2, shadow_center=V(0, 6, 0), shadow_ext=6, exposure=0.95)
    im.save(os.path.join(C.REN, "prudence_face.png"))


def hands():
    """Close-up of her hand holding the fork (curl 80, as in play) and of her lap with the shins lifted."""
    tiles = []
    P = WP.reach_pose(25, (-0.05, 0.3, -1), 80)
    insts, pts = compose(P)
    g = pts["gripL"]
    scene = insts + WP.chair_insts(pts["chair"]) + WP.fork_insts(pts["MtL"], -1) + [WP.set_piece(WP.wall_node(7.0))]
    im = C.render(scene, g + V(-1.5, 1.6, -3.6), g, 700, 700, fov=30, ss=2, shadow_center=g, shadow_ext=5, exposure=0.9)
    tiles.append(C.label(im, "hand on the fork (curl 80)", size=24))
    for nm, legs in (("lap, resting", WP.IDLE_LEGS), ("lap, shins lifted and splayed", WP.STRAIN_LEGS)):
        P = dict(WP.POSES["Resting"], legs=legs)
        insts, pts = compose(P)
        scene = insts + WP.chair_insts(pts["chair"]) + [WP.set_piece(WP.floor_node()), WP.set_piece(WP.wall_node(7.0))]
        im = C.render(scene, V(-5.5, 4.6, -9.0), V(0, 3.2, -2.2), 700, 700, fov=36, ss=2, shadow_center=V(0, 3, -1),
                      shadow_ext=8, exposure=0.9)
        tiles.append(C.label(im, nm, size=24))
    C.sheet(tiles, 3, os.path.join(C.REN, "prudence_hands.png"))


def clip():
    # her own wrappers: the walrus compose + the three head-frame nodes
    PZ_compose = PZ.compose
    PZ.compose = lambda nodes, P, extra=(): compose(P)
    worst = 0.0
    try:
        for name, P in WP.POSES.items():
            P = dict(P, glasses=6 if name != "Resting" else 0)
            print(name)
            out, bad = CT.report(P_NODES, P)
            worst = min(worst, min(out.values()))
    finally:
        PZ.compose = PZ_compose
    print("worst", round(worst, 3))


if __name__ == "__main__":
    for w in sys.argv[1:] or ["seated"]:
        print(w, flush=True)
        globals()[w]()
