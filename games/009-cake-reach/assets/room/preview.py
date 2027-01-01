#!/usr/bin/env python3
"""Room review renders (game 009). Owner: world-builder. Reads out/room_nodes.pkl and Mortimer's pickles.

  reviews/renders/room_playcam.png   the play camera (CamMath.frame at 16:9, FOV 34) with Mortimer in his captain's
                                     chair, the table on the knitted rug, the fork reaching, the cake on its plate
  reviews/renders/room_wide.png      a wide view of the whole room from inside, near the camera side
  reviews/renders/room_phone.png     the play camera at phone size (to check the cake and Mortimer stand out)

    python3 games/009-cake-reach/assets/room/preview.py [playcam wide]
"""
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import kit as KT  # noqa: E402
from kit import C, V  # noqa: E402
from walrus import preview as WP  # noqa: E402

ROOM = pickle.load(open(os.path.join(C.OUT, "room_nodes.pkl"), "rb"))
SHELL = {"WallBack", "WallLeft", "WallRight", "WainBack", "WainLeft", "WainRight", "Ceiling", "FrontWall", "Trim",
         "WindowView", "Floor", "FloorGaps"}

CHAIR = V(9.4, 0, 0.3)               # Sim/Layout.luau
TABLE = V(-5.8, 0.22, 0.2)           # on the rug
PLATE = TABLE + V(0.3, WP.TBL.TOP_Y + 0.02, 0.05)
CAKE_YAW = -18.0


def place(nd, Mx=None, **kw):
    out = dict(nd) if "w" in nd else C.inst(nd, Mx, **kw)
    for k in ("wrap", "emissive", "sheen"):
        if k in nd and k not in kw:
            out[k] = nd[k]
    out["shadow_room"] = nd["name"] in SHELL
    return out


def room_insts(skip=()):
    out = []
    for name, nd in ROOM.items():
        if name in skip:
            continue
        if name in ("CakeSlice", "Plate"):
            continue
        p = place(nd)
        if name == "FrontWall":
            p["render"] = False
        out.append(p)
    return out


def cake_insts():
    R = C.rot((0, 1, 0), CAKE_YAW)
    return [place(ROOM["Plate"], (np.eye(3), PLATE)), place(ROOM["CakeSlice"], (R, PLATE + V(0, 0.11, 0)))]


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


FORK_LEN = 8.5          # decision 10 (was 11.2): the head and grip stay, the plain shaft gets shorter


def short_fork(nodes, L0=11.2, L=FORK_LEN):
    out = {}
    cut = L0 - L
    for k, nd in nodes.items():
        nd = dict(nd)
        v = nd["v"].copy()
        if k in ("Tines", "Neck"):
            v[:, 0] -= cut
        elif k == "Shaft":
            a, b0 = 2.4, L0 - 3.45
            m = v[:, 0] > a
            v[m, 0] = a + (v[m, 0] - a) * (b0 - cut - a) / (b0 - a)
        nd["v"] = v
        out[k] = nd
    return out


WP.FORK = short_fork(WP.FORK)


def mortimer(aim_at):
    """Mortimer reaching with the fork toward aim_at (the play pose from walrus/preview.py, re-aimed)."""
    Ry = C.rot((0, 1, 0), WP.PLAY_YAW)
    P = WP.reach_pose(22, (0, 0, 0), 10)
    lean = P["lean"]
    L = (Ry @ lean).T
    # aim: from roughly his hand toward the target
    hand_guess = CHAIR + V(-4.2, 4.3, 0.9)
    fdir = unit(aim_at - hand_guess)
    P["arms"][-1] = dict(up=L @ unit(fdir * 0.5 + V(0, -0.3, 0.65)), lo=L @ fdir, palm=L @ V(0.1, -0.45, 0.9),
                         palm_up=L @ V(0, -1, 0.2), curl=80, stretch=(1.0, 1.0))
    P.update(yaw=WP.PLAY_YAW, pos=CHAIR, head=WP.PZ.head_turn(24, 2, 0), lids=1.0, brow=-15, moustache=0.8,
             headscale=(1.04, 0.99, 1.0))
    insts, pts = WP.PZ.compose(WP.W, P)
    fork = WP.fork_insts(pts["MtL"], -1, aim=fdir)
    chair = WP.chair_insts(pts["chair"])
    table = WP.table_insts((np.eye(3), TABLE))
    return insts + chair + fork + table


def lights(nodes, sun_center=V(3, 3, 2)):
    casters_all = [n for n in nodes if n.get("render", True)]
    casters_props = [n for n in nodes if not n.get("shadow_room") and not n.get("emissive")]
    sun_dir = unit(V(-0.85, 0.47, -0.3))   # Room.ApplyLighting: low in the north-west
    soft_dir = unit(V(-0.45, 0.8, 0.55))
    sun_sm = KT.ShadowMap([n for n in casters_all if not n.get("emissive")], sun_dir, sun_center, 24, 3072, bias=0.04,
                          soft=2)
    soft_sm = KT.ShadowMap(casters_props, soft_dir, V(3, 3, 0), 16, 2048, bias=0.03, soft=5)
    return [
        {"kind": "dir", "toward": sun_dir, "col": V(3.0, 1.9, 0.95), "shadow": sun_sm, "wrap": 0.1},
        {"kind": "dir", "toward": soft_dir, "col": V(0.62, 0.5, 0.38), "shadow": soft_sm, "wrap": 0.5},
        {"kind": "point", "pos": V(16.0, 1.1, -3.7), "col": V(1.9, 0.75, 0.22), "range": 10.0},
        {"kind": "point", "pos": V(-8.1, 6.7, 5.4), "col": V(1.4, 1.0, 0.55), "range": 10.0},
        # the engineer's hanging lamp over the gap (Layout: hook at (-1.6, 11, 0.2), shade ~4 below)
        {"kind": "point", "pos": V(-1.6, 6.6, 0.6), "col": V(1.5, 1.1, 0.62), "range": 12.0},
        # a warm fill on Mortimer from camera-left, and the fire's rim on his back
        {"kind": "point", "pos": V(5.8, 8.6, 4.2), "col": V(1.6, 1.15, 0.8), "range": 8.0},
        {"kind": "dir", "toward": unit(V(0.7, 0.35, -0.6)), "col": V(0.9, 0.5, 0.22), "shadow": None, "wrap": 0.0},
        {"kind": "point", "pos": PLATE + V(0.3, 1.6, 1.6), "col": V(0.7, 0.55, 0.45), "range": 3.5},
    ]


def frame_cam(aspect=16 / 9, fov=34.0):
    """CamMath.frame (src/shared/CamMath.luau), mirrored for the preview."""
    bmin, bmax = V(-8.5, 0, -1.5), V(11.6, 8.6, 2.5)
    c = (bmin + bmax) / 2
    halfW, halfH = (bmax[0] - bmin[0]) / 2, (bmax[1] - bmin[1]) / 2
    need = max(halfH, halfW / aspect) * 1.06
    dist = need / np.tan(np.radians(fov) / 2) + (bmax[2] - c[2])
    eye = V(c[0], c[1] + 1.4, bmax[2] + dist)
    return eye, c


def grade(img):
    # warm the shadows a little, lift the blacks (film stock), keep the cake pink
    img = img * np.array([1.0, 0.97, 0.9]) + np.array([0.025, 0.018, 0.01]) * (1 - img)
    return img


def scene():
    aim = V(-5.2, 4.5, 0.25)
    return room_insts() + mortimer(aim) + cake_insts()


def playcam(W=1600, H=900):
    nodes = scene()
    eye, tgt = frame_cam(W / H)
    im = KT.render(nodes, eye, tgt, W, H, fov=34, lights=lights(nodes), ss=2, exposure=1.0,
                   dof=(np.linalg.norm(tgt - eye), 14.0, 10), bloom=0.2, vignette=0.38, grade=grade)
    im.save(os.path.join(C.REN, "room_playcam.png"))
    im.resize((W // 4, H // 4)).save(os.path.join(C.REN, "room_phone.png"))


def wide(W=1600, H=900):
    nodes = scene()
    eye, tgt = V(5.0, 8.6, 21.5), V(3.4, 4.2, -2.0)
    im = KT.render(nodes, eye, tgt, W, H, fov=56, lights=lights(nodes), ss=2, exposure=1.0,
                   dof=None, bloom=0.2, vignette=0.32, grade=grade)
    im.save(os.path.join(C.REN, "room_wide.png"))


if __name__ == "__main__":
    for w in sys.argv[1:] or ["playcam", "wide"]:
        print(w, flush=True)
        globals()[w]()
