#!/usr/bin/env python3
"""Mortimer review renders (game 009). Owner: world-builder. Reads out/{walrus,tub,fork}_nodes.pkl.

  reviews/renders/mortimer_hero.png        three-quarter portrait in the style guide's warm low side light
  reviews/renders/mortimer_playcam.png     the play camera (contract: camera looks -Z, Mortimer on the right facing
                                           -X), seated, reaching out with the toasting fork
  reviews/renders/mortimer_faces.png       Bored, Strain, NearMiss, Floor (Theme.Walrus.Expressions)
  reviews/renders/mortimer_silhouette.png  solid black: hero angle, play camera, front, side

    python3 games/009-cake-reach/assets/walrus/preview.py [hero playcam faces silhouette]
"""
import os
import pickle
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T, V, F32, smoothstep  # noqa: E402
from walrus import pose as PZ  # noqa: E402
from walrus import build as B  # noqa: E402
from tub import build as TB  # noqa: E402

W = pickle.load(open(os.path.join(C.OUT, "walrus_nodes.pkl"), "rb"))
TUB = pickle.load(open(os.path.join(C.OUT, "tub_nodes.pkl"), "rb"))
FORK = pickle.load(open(os.path.join(C.OUT, "fork_nodes.pkl"), "rb"))


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


# ------------------------------------------------------------------ set dressing (preview only)
def tex_floor(n=2048, size=48.0):
    """Hexagonal terracotta tiles, hand-laid (each a little off in tone and angle), dark grout."""
    ys, xs = np.mgrid[0:n, 0:n] / n * size
    s = 0.95
    qx = (xs * np.sqrt(3) / 3 - ys / 3) / s
    qy = ys * 2 / 3 / s
    # axial -> cube rounding
    cx, cz = qx, qy
    cy = -cx - cz
    rx, ry, rz = np.round(cx), np.round(cy), np.round(cz)
    dx, dy, dz = np.abs(rx - cx), np.abs(ry - cy), np.abs(rz - cz)
    m1 = (dx > dy) & (dx > dz)
    m2 = ~m1 & (dy > dz)
    m3 = ~m1 & ~m2
    rx = np.where(m1, -ry - rz, rx)
    ry = np.where(m2, -rx - rz, ry)
    rz = np.where(m3, -rx - ry, rz)
    ex, ey, ez = cx - rx, cy - ry, cz - rz
    edge = np.maximum(np.maximum(np.abs(ex - ey), np.abs(ey - ez)), np.abs(ez - ex))
    h = (np.sin(rx * 12.9898 + rz * 78.233) * 43758.5453) % 1.0
    base = T["Terracotta"] * (0.8 + 0.3 * h)[..., None]
    base = base * (1 - 0.45 * smoothstep(0.88, 0.97, edge))[..., None]
    grain = (np.sin(xs * 37 + np.sin(ys * 11) * 2) * 0.5 + 0.5) * 0.05
    img = np.clip(base * (1 - grain[..., None]), 0, 1)
    return img.astype(np.float32)


def tex_wall(n=1024, w=48.0, h=24.0):
    ys, xs = np.mgrid[0:n, 0:n * 2] / n
    X, Y = xs * w / 2, (1 - ys) * h
    tile = Y < 4.6
    tx, ty = X / 0.9, Y / 0.9
    ix, iy = np.floor(tx), np.floor(ty)
    hh = (np.sin(ix * 12.9898 + iy * 78.233) * 43758.5453) % 1.0
    fx, fy = tx - ix, ty - iy
    grout = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) < 0.05
    teal = T["TileTeal"] * (0.8 + 0.4 * hh)[..., None]
    teal[grout] = T["Plaster"] * 0.45
    plaster = T["Plaster"] * C.rgb(150, 175, 190) * 0.5 * (0.92 + 0.08 * np.sin(X * 0.7 + np.sin(Y * 1.3) * 2))[..., None]
    img = np.where(tile[..., None], teal, plaster)
    img[(Y > 4.6) & (Y < 4.8)] = T["TileTealLight"] * 0.7
    return np.clip(img, 0, 1).astype(np.float32)


_FT = None
_WT = None


def floor_node(cx=0.0, cz=0.0, size=48.0):
    global _FT
    _FT = tex_floor() if _FT is None else _FT
    nd = C.quad_grid("_floor", (cx - size / 2, 0, cz - size / 2), (size, 0, 0), (0, 0, size), 16, (1, 1, 1),
                     rough=0.7)
    nd["uv"] = np.stack([(nd["v"][:, 0] - cx + size / 2) / size, (nd["v"][:, 2] - cz + size / 2) / size], 1)
    nd["col"] = _FT
    return nd


def wall_node(z, cx=0.0, w=48.0, h=24.0, facing=-1):
    global _WT
    _WT = tex_wall() if _WT is None else _WT
    nd = C.quad_grid("_wall", (cx - w / 2, 0, z), (w, 0, 0), (0, h, 0), 16, (1, 1, 1), rough=0.6)
    nd["uv"] = np.stack([(nd["v"][:, 0] - cx + w / 2) / w, 1 - nd["v"][:, 1] / h], 1)
    nd["col"] = _WT
    return nd


def cake_node():
    """A stand-in cake wedge for the play camera (the real Cake model comes in step 2)."""
    def fn(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        wedge = np.maximum(np.maximum(np.abs(y - 0.4) - 0.4, -x), np.maximum(z - x * 0.6, -z - x * 0.6))
        wedge = np.maximum(wedge, np.hypot(x, z) - 1.4)
        top = sdf.sph(p, V(1.2, 0.95, 0).astype(F32), 0.14)
        return np.minimum(wedge - 0.03, top)

    part = C.organic(fn, (-0.2, -0.1, -1.0), (1.6, 1.2, 1.0), 0.02, 3000, smooth=2)

    def paint(p, n):
        y = p[:, 1]
        col = np.tile(T["Sponge"], (len(p), 1))
        for yy in (0.27, 0.55):
            col[np.abs(y - yy) < 0.045] = T["CakeCream"]
        col[y > 0.74] = T["CakePink"]
        col[np.linalg.norm(p - V(1.2, 0.95, 0), axis=1) < 0.16] = T["Cherry"]
        return dict(col=col, rough=np.where(y > 0.74, 0.35, 0.8))
    return C.bake("Cake", part, 256, paint)


# ------------------------------------------------------------------ the seated scene
def tub_insts(root):
    out = []
    for nm in ("Tub", "Water", "Taps", "Towel"):
        out.append(C.inst(TUB[nm], root, sheen=0.5 if nm == "Towel" else 0.0))
    for nm, f in TB.FEET.items():
        Mf = PZ.comp(root, (C.rot((0, 1, 0), f["yaw"]), np.asarray(f["pos"], float)))
        out.append(C.inst(TUB["Foot"], Mf, name=nm))
    return out


def fork_insts(Mt, s, aim=None, roll=0.0):
    """Fork in the curled tip: the rope grip under the paddle, the cork just behind it."""
    R_arm = Mt[0]
    along = R_arm @ V(s, 0, 0)
    df = unit(along if aim is None else aim)
    upv = unit(np.cross(np.cross(df, [0, 1, 0]), df)) if abs(df[1]) < 0.95 else V(1, 0, 0)
    Rf = np.stack([df, upv, np.cross(df, upv)], 1)
    Rf = C.rot(df, roll) @ Rf
    gp = PZ.app(Mt, B.WR[s] + V(0.5 * s, -0.3, 0))
    t = gp - Rf @ V(0.95, 0, 0)
    return [C.inst(nd, (Rf, t)) for nd in FORK.values()]


REST_ARMS = {
    1: dict(up=(0.8, -0.35, -0.5), lo=(0.25, -0.75, -0.6), palm=(0.2, -0.3, -1), palm_up=(0.3, -1, 0), curl=45,
            stretch=(0.72, 0.5)),
    -1: dict(up=(-0.8, -0.3, -0.52), lo=(0.6, -0.3, -0.75), palm=(0.1, -0.4, 1.0), palm_up=(-0.3, -1, 0), curl=20,
             stretch=(0.72, 0.5)),
}


def hero():
    P = dict(lids=0.32, brow=-10, moustache=-0.15, head=C.rot((0, 1, 0), -12) @ C.rot((0, 0, 1), 4), arms=REST_ARMS,
             hat=-4, bobble=8)
    insts, _ = PZ.compose(W, P)
    root = (np.eye(3), np.zeros(3))
    scene = insts + tub_insts(root) + [set_piece(floor_node()), set_piece(wall_node(7.0))]
    eye, tgt = V(-9.5, 6.6, -15.5), V(-0.2, 5.0, 0)
    im = C.render(scene, eye, tgt, 1500, 1500, fov=33, ss=2, shadow_center=V(0, 3, 0), shadow_ext=12,
                  exposure=0.78)
    im = C.label(im, "Mortimer (starter): hero portrait, three-quarter, warm low side light", size=30)
    im.save(os.path.join(C.REN, "mortimer_hero.png"))
    return im


PLAY_YAW = 105.0


FORK_DIR = unit(V(-1.0, 0.15, 0.1))


def play_pose():
    s = -1   # the camera-side (reaching) arm: his left
    Ry = C.rot((0, 1, 0), PLAY_YAW)
    lean = C.rot((0, 0, 1), -6) @ C.rot((1, 0, 0), -10)
    L = (Ry @ lean).T            # world -> hip frame
    arms = {
        -1: dict(up=L @ unit(FORK_DIR * 0.45 + V(0, -1.3, 0.75)), lo=L @ unit(FORK_DIR + V(0, 0.1, 0.18)),
                 palm=L @ V(0.1, -0.45, 0.9),
                 palm_up=L @ V(0, -1, 0.2), curl=80, stretch=(1.0, 1.0)),
        1: dict(up=(0.8, -0.35, -0.5), lo=(0.1, -0.7, -0.7), palm=(0, -1, 0.3), curl=20, stretch=(0.72, 0.5)),
    }
    return s, dict(yaw=PLAY_YAW, pos=(0, 0, 0), lids=1.0, brow=-15, moustache=0.8, tusks=10, hat=-14, hatx=-6,
                   bobble=-22, lean=lean, head=C.rot((0, 1, 0), 30) @ C.rot((1, 0, 0), -4), arms=arms,
                   headscale=(1.04, 0.99, 1.0))


def set_piece(nd):
    nd["shadow"] = False
    return nd


def playcam():
    s, P = play_pose()
    insts, pts = PZ.compose(W, P)
    root = pts["root"]
    fork = fork_insts(pts["MtL"], s, aim=FORK_DIR, roll=0)
    tine_end = pts["gripL"] + FORK_DIR * 9.1
    cake = cake_node()
    cpos = tine_end + V(-1.55, -0.62, 0)          # a near miss: the tines stop just short of the sponge
    Rc = C.rot((0, 1, 0), 180)
    stand_top = cpos[1]
    stand = C.quad_grid("_stand", (cpos[0] - 1.0, stand_top - 0.01, cpos[2] - 1.2), (3.2, 0, 0), (0, 0, 2.4), 2,
                        T["Navy"], rough=0.4)
    legs = []
    for dx in (-0.85, 2.05):
        for dz in (-1.0, 1.0):
            x0, z0 = cpos[0] + dx, cpos[2] + dz
            v = [(x0 - 0.09, 0, z0), (x0 + 0.09, 0, z0), (x0 + 0.09, stand_top, z0), (x0 - 0.09, stand_top, z0)]
            legs.append(C.flat("_leg", v, [(0, 1, 2), (0, 2, 3)], T["Navy"]))
    scene = insts + tub_insts(root) + fork + [C.inst(cake, (Rc, cpos))] + [stand] + legs
    scene += [set_piece(floor_node(cx=-6, cz=-2, size=60)), set_piece(wall_node(-6.0, cx=-6, w=60))]
    # contract camera: looks toward -Z, Mortimer on the right facing -X
    tgt = V(-6.6, 4.6, 0)
    eye = tgt + V(0, 1.6, 27)
    im = C.render(scene, eye, tgt, 1600, 900, fov=31, ss=2, shadow_center=V(-6, 3, 0), shadow_ext=16,
                  exposure=0.85)
    im = C.label(im, "Play camera: seated, straining, fork out (cake and stand are stand-ins)", size=26)
    im.save(os.path.join(C.REN, "mortimer_playcam.png"))
    return im


FACES = [
    ("Bored", dict(head=C.rot((0, 1, 0), 16) @ C.rot((1, 0, 0), -3) @ C.rot((0, 0, 1), 6), lidL=0.66, lidR=0.58,
                   hat=-3, bobble=-5)),
    ("Strain", dict(tusks=12, hat=-16, hatx=-8, bobble=-25, headscale=(1.05, 0.98, 1.0),
                    head=C.rot((1, 0, 0), 8) @ C.rot((0, 0, 1), -5))),
    ("NearMiss", dict(head=C.rot((1, 0, 0), -4) @ C.rot((0, 1, 0), 8), hat=5, bobble=15, lidL=0.0, lidR=0.0)),
    ("Floor", dict(head=C.rot((0, 1, 0), -30) @ C.rot((1, 0, 0), 15), hat=4, bobble=10)),
]


def faces():
    tiles = []
    root = (np.eye(3), np.zeros(3))
    tub = tub_insts(root)
    wall = wall_node(7.0)
    for name, extra in FACES:
        P = PZ.expression(name)
        P.update(arms=REST_ARMS)
        P.update(extra)
        insts, _ = PZ.compose(W, P)
        eye, tgt = V(-4.2, 8.6, -11.5), V(0, 7.25, -0.8)
        im = C.render(insts + tub + [wall], eye, tgt, 800, 800, fov=24, ss=2, shadow_center=V(0, 6, 0),
                      shadow_ext=6, exposure=0.95, vignette=0.25)
        note = {"Bored": "Bored: sigh, lids heavy, looks at you", "Strain": "Strain: lids shut, brows down, puffed",
                "NearMiss": "NearMiss: eyes wide, brows up", "Floor": "Floor: nose up, turns away"}[name]
        tiles.append(C.label(im, note, size=30))
    C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_faces.png"))


def silhouette():
    tiles = []
    s, P = play_pose()
    hero_P = dict(lids=0.6, arms=REST_ARMS, head=C.rot((0, 1, 0), -12))
    shots = []
    for nm, PP, eye, tgt, yaw in [
        ("hero", hero_P, V(-9.5, 6.6, -15.5), V(-0.2, 5.0, 0), 0),
        ("front", hero_P, V(0, 5.5, -20), V(0, 5.0, 0), 0),
        ("side", hero_P, V(-20, 5.5, 0), V(0, 5.0, 0), 0),
    ]:
        insts, pts = PZ.compose(W, PP)
        scene = insts + tub_insts(pts["root"])
        im = C.render(scene, eye, tgt, 700, 700, fov=34, ss=2, silhouette=True).convert("RGB")
        tiles.append(C.label(im, nm, size=26))
    insts, pts = PZ.compose(W, P)
    scene = insts + tub_insts(pts["root"]) + fork_insts(pts["MtL"], s, aim=FORK_DIR)
    tgt = V(-6.6, 4.6, 0)
    im = C.render(scene, tgt + V(0, 1.6, 27), tgt, 1244, 700, fov=34, ss=2, silhouette=True).convert("RGB")
    im = C.label(im, "play camera", size=26)
    row = Image.new("RGB", (700 * 3, 700), (255, 255, 255))
    for i, t in enumerate(tiles):
        row.paste(t, (i * 700, 0))
    out = Image.new("RGB", (2100, 1400), (255, 255, 255))
    out.paste(row, (0, 0))
    out.paste(im, ((2100 - 1244) // 2, 700))
    ImageDraw.Draw(out).line([(0, 700), (2100, 700)], fill=(180, 180, 180), width=2)
    out.save(os.path.join(C.REN, "mortimer_silhouette.png"))


def bare():
    """No hat, no tub: he must still read as a walrus."""
    P = dict(lids=0.35, brow=-10, moustache=-0.15, head=C.rot((0, 1, 0), -12) @ C.rot((0, 0, 1), 4), arms=REST_ARMS,
             pos=(0, -0.95, 0))
    nodes = {k: v for k, v in W.items() if k not in ("Hat", "Bobble")}
    insts, _ = PZ.compose(nodes, P)
    scene = insts + [set_piece(floor_node()), set_piece(wall_node(7.0))]
    eye, tgt = V(-9.5, 5.8, -15.5), V(-0.2, 4.2, 0)
    im = C.render(scene, eye, tgt, 1200, 1200, fov=33, ss=2, shadow_center=V(0, 3, 0), shadow_ext=12, exposure=0.8)
    im = C.label(im, "No hat, no tub: still a walrus", size=28)
    im.save(os.path.join(C.REN, "mortimer_bare.png"))


if __name__ == "__main__":
    which = sys.argv[1:] or ["hero", "playcam", "faces", "silhouette", "bare"]
    for w in which:
        print(w, flush=True)
        globals()[w]()
