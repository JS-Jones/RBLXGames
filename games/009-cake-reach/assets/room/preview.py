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
TABLE = V(-5.8, 0.0, 0.2)            # no rug any more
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
        if name in ("CakeSlice", "Plate", "Foreground"):      # Foreground: hidden in the game (Room.luau)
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


# bright, even, happy daylight (Room.ApplyLighting): a light warm sun in by the window, a big soft sky fill, high
# ambient, soft shadows, a small friendly fire
HEMI = ((0.5, 0.53, 0.58), (0.42, 0.35, 0.27))
RENDER = dict(exposure=1.0, bloom=0.08, vignette=0.08, hemi=HEMI)


def lights(nodes, sun_center=V(11, 4, 0)):
    casters_all = [n for n in nodes if n.get("render", True)]
    casters_props = [n for n in nodes if not n.get("shadow_room") and not n.get("emissive")]
    sun_dir = unit(V(-0.3, 0.62, -0.72))   # Room.ApplyLighting: afternoon sun behind the house, in by the back window
    soft_dir = unit(V(-0.2, 0.85, 0.55))
    sun_sm = KT.ShadowMap([n for n in casters_all if not n.get("emissive")], sun_dir, sun_center, 30, 4096, bias=0.04,
                          soft=3)
    soft_sm = KT.ShadowMap(casters_props, soft_dir, V(3, 3, 0), 16, 2048, bias=0.03, soft=8)
    return [
        {"kind": "dir", "toward": sun_dir, "col": V(2.3, 2.05, 1.7), "shadow": sun_sm, "wrap": 0.15},
        {"kind": "dir", "toward": soft_dir, "col": V(1.0, 0.94, 0.84), "shadow": soft_sm, "wrap": 0.5},
        {"kind": "point", "pos": V(16.0, 1.0, -4.9), "col": V(0.8, 0.5, 0.22), "range": 6.0},
        {"kind": "point", "pos": V(-1.6, 6.6, 0.6), "col": V(0.6, 0.55, 0.45), "range": 10.0},
        {"kind": "point", "pos": V(6.5, 7.5, 5.5), "col": V(1.5, 1.4, 1.25), "range": 11.0},      # fill on Mortimer (Room.luau MortFill)
        {"kind": "point", "pos": PLATE + V(0.3, 1.6, 1.6), "col": V(0.4, 0.38, 0.36), "range": 3.5},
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
    # a touch more saturation and contrast (a gentle S-curve), clean whites
    lum = (img * np.array([0.3, 0.59, 0.11])).sum(-1, keepdims=True)
    img = np.clip(lum + (img - lum) * 1.06, 0, None)
    x = np.clip(img, 0, 1)
    return img + 0.35 * (x * x * (3 - 2 * x) - x)


def scene():
    aim = V(-5.2, 4.5, 0.25)
    return room_insts() + mortimer(aim) + cake_insts()


def playcam(W=1600, H=900):
    nodes = scene()
    eye, tgt = frame_cam(W / H)
    im = KT.render(nodes, eye, tgt, W, H, fov=34, lights=lights(nodes), ss=2,
                   dof=(np.linalg.norm(tgt - eye), 3.0, 2), grade=grade, **RENDER)
    im.save(os.path.join(C.REN, "room_playcam.png"))
    im.resize((W // 4, H // 4)).save(os.path.join(C.REN, "room_phone.png"))


def long(W=960, H=540):
    """The long room: the play view and the same camera moved +22 in x (the phone end), stacked."""
    from PIL import Image
    nodes = scene()
    lt = lights(nodes)
    eye, tgt = frame_cam(W / H)
    ims = []
    for dx in (0.0, 22.0):
        d = V(dx, 0, 0)
        ims.append(KT.render(nodes, eye + d, tgt + d, W, H, fov=34, lights=lt, ss=2, dof=None, grade=grade, **RENDER))
    out = Image.new("RGB", (W, 2 * H))
    out.paste(ims[0], (0, 0))
    out.paste(ims[1], (0, H))
    out.save(os.path.join(C.REN, "long_room.png"))


def wide(W=1600, H=900):
    nodes = scene()
    eye, tgt = V(5.0, 8.6, 21.5), V(3.4, 4.2, -2.0)
    im = KT.render(nodes, eye, tgt, W, H, fov=56, lights=lights(nodes), ss=2,
                   dof=None, grade=grade, **RENDER)
    im.save(os.path.join(C.REN, "room_wide.png"))


if __name__ == "__main__":
    for w in sys.argv[1:] or ["playcam", "wide"]:
        print(w, flush=True)
        globals()[w]()
