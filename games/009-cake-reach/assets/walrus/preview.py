#!/usr/bin/env python3
"""Mortimer review renders (game 009). Owner: world-builder. Reads out/{walrus,chair,table,fork}_nodes.pkl.

  reviews/renders/mortimer_playcam.png     the play camera (contract: camera looks -Z, Mortimer on the right facing
                                           -X) in the captain's chair, reaching for the cake on the table
  reviews/renders/mortimer_poses.png       resting, full lean, full stretch, bent to the floor + measured clearances
  reviews/renders/mortimer_faces.png       Bored, Strain, NearMiss, Floor (Theme.Walrus.Expressions)
  reviews/renders/mortimer_hook.png        the fork's tines hooked behind the table's low rail
  reviews/renders/mortimer_hero.png        three-quarter portrait, warm low side light
  reviews/renders/mortimer_bare.png        no hat, no chair: still a walrus
  reviews/renders/mortimer_silhouette.png  solid black

    python3 games/009-cake-reach/assets/walrus/preview.py [names]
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
from walrus import cliptest as CT  # noqa: E402
from table import build as TBL  # noqa: E402

W = pickle.load(open(os.path.join(C.OUT, "walrus_nodes.pkl"), "rb"))
CHAIR = pickle.load(open(os.path.join(C.OUT, "chair_nodes.pkl"), "rb"))
TABLE = pickle.load(open(os.path.join(C.OUT, "table_nodes.pkl"), "rb"))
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
def chair_insts(Mx):
    return [C.inst(nd, Mx, sheen=0.5 if nd["name"] == "Cushion" else 0.0) for nd in CHAIR.values()]


def table_insts(Mx):
    return [C.inst(nd, Mx) for nd in TABLE.values()]


def fork_insts(Mt, s, aim=None, roll=0.0):
    """Fork in the curled paddle: the rope grip under the palm, the cork ball just behind it."""
    along = Mt[0] @ V(s, 0, 0)
    df = unit(along if aim is None else aim)
    upv = unit(np.cross(np.cross(df, [0, 1, 0]), df)) if abs(df[1]) < 0.95 else V(1, 0, 0)
    Rf = C.rot(df, roll) @ np.stack([df, upv, np.cross(df, upv)], 1)
    gp = PZ.app(Mt, B.WR[s] + V(0.5 * s, -0.3, 0))
    return fork_at(Rf, gp - Rf @ V(0.95, 0.18, 0))


def fork_at(R, t):
    return [C.inst(nd, (R, t)) for nd in FORK.values()]


def set_piece(nd):
    nd["shadow"] = False
    return nd


def u(v):
    return unit(v)


REST_ARMS = {   # found by a clip search (walrus/cliptest.py): flippers folded on the belly, resting lightly
    1: dict(up=(0.824, -0.202, -0.53), lo=(-0.595, -0.542, -0.593), palm=(0.075, -0.884, -0.461),
            palm_up=(0.075, -0.884, -0.461), curl=12, stretch=(0.84, 0.61)),
    -1: dict(up=(-0.824, -0.202, -0.53), lo=(0.595, -0.542, -0.593), palm=(0.075, -0.884, -0.461),
             palm_up=(0.075, -0.884, -0.461), curl=12, stretch=(0.84, 0.61)),
}


def reach_pose(deg, wdir, curl, lids=0.9, brow=-12, roll=(0.3, -0.9, 0.2)):
    lean = C.rot((1, 0, 0), -deg)
    L = lean.T
    arms = {-1: dict(up=L @ u(wdir), lo=L @ u(wdir), palm=L @ V(*roll), curl=curl, stretch=(1, 1)),
            1: dict(REST_ARMS[1])}
    return dict(lids=lids, brow=brow, moustache=0.6, lean=lean, arms=arms, tusks=6, hat=-8, bobble=-15)


POSES = {
    "Resting": dict(lids=0.35, brow=-10, moustache=-0.15, arms=REST_ARMS),
    "Full lean (78)": reach_pose(78, (0, -0.35, -1), 25),
    "Full stretch": reach_pose(25, (-0.05, 0.3, -1), 15),
    "Bent to the floor": reach_pose(78, (0, -0.85, -0.55), -35),
}


def poses():
    tiles = []
    chair = (np.eye(3), np.zeros(3))
    for name, P in POSES.items():
        out, bad = CT.report(W, P)
        worst = min(out.items(), key=lambda kv: kv[1] if not kv[0].endswith("/floor") else kv[1] + 0.0)
        insts, pts = PZ.compose(W, P)
        scene = insts + chair_insts(chair) + [set_piece(floor_node()), set_piece(wall_node(7.0))]
        eye, tgt = V(-11.5, 6.0, -13.5), V(0, 3.6, -1.8)
        im = C.render(scene, eye, tgt, 800, 800, fov=40, ss=2, shadow_center=V(0, 3, -1), shadow_ext=13, exposure=0.85)
        mn = min(v for k, v in out.items())
        txt = f"{name}: min clearance {mn:+.3f}" + ("" if not bad else "  CLIPS")
        tiles.append(C.label(im, txt, size=24))
        print(name, "min", round(mn, 3), "worst", worst, "bad", bad)
    C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_poses.png"))


PLAY_YAW = 110.0
CHAIR_POS = V(7.0, 0, 0.2)
TABLE_POS = V(-6.8, 0, 0.2)


def play_pose():
    Ry = C.rot((0, 1, 0), PLAY_YAW)
    P = reach_pose(22, (0, 0, 0), 10)
    lean = P["lean"]
    L = (Ry @ lean).T
    fdir = unit(V(-1.0, 0.12, -0.02))
    P["arms"][-1] = dict(up=L @ unit(fdir * 0.5 + V(0, -0.3, 0.65)), lo=L @ fdir, palm=L @ V(0.1, -0.45, 0.9),
                         palm_up=L @ V(0, -1, 0.2), curl=80, stretch=(1.0, 1.0))
    P.update(yaw=PLAY_YAW, pos=CHAIR_POS, head=PZ.head_turn(24, 2, 0), lids=1.0, brow=-15,
             moustache=0.8, headscale=(1.04, 0.99, 1.0))
    return P, fdir


def playcam():
    P, fdir = play_pose()
    insts, pts = PZ.compose(W, P)
    chair = pts["chair"]
    fork = fork_insts(pts["MtL"], -1, aim=fdir)
    tbl = (np.eye(3), TABLE_POS)
    cake = cake_node()
    cpos = TABLE_POS + V(0.3, TBL.TOP_Y, 0.0)
    scene = insts + chair_insts(chair) + fork + table_insts(tbl) + [C.inst(cake, (C.rot((0, 1, 0), 160), cpos))]
    scene += [set_piece(floor_node(cx=0, cz=-2, size=64)), set_piece(wall_node(-6.0, cx=0, w=64))]
    out, bad = CT.report(W, P, table=tbl, fork=fork, verbose=True)
    tgt = V(0.2, 3.6, 0)
    eye = tgt + V(0, 2.0, 30)
    im = C.render(scene, eye, tgt, 1600, 900, fov=34, ss=2, shadow_center=V(0, 3, 0), shadow_ext=17, exposure=0.85)
    im = C.label(im, "Play camera: captain's chair, the hookable table, the fork (cake is a stand-in)", size=26)
    im.save(os.path.join(C.REN, "mortimer_playcam.png"))


def hook():
    """The rail sits in a slot between two tines: the fork comes in on its side (head plane vertical) and straddles
    the low rail, so pulling drags the table. Placement is solved, then measured against the table and the floor."""
    tbl = (np.eye(3), np.zeros(3))
    R = C.rot((1, 0, 0), 90) @ C.rot((0, 1, 0), 180)     # fork +X -> world -X, its tine spread -> world Y
    rail_y = TBL.RAIL_GAP + TBL.RAIL_T / 2
    best = None
    for depth in np.linspace(0.9, 0.3, 13):               # how far past the rail the tips reach (deepest first)
        for dy in np.linspace(-0.06, 0.06, 7):
            for tz in (0.0, -0.06, 0.06, -0.12, 0.12):
                tipx = TBL.LX - depth
                t = V(tipx + 11.2, rail_y + 0.4 + dy, tz)
                f = fork_at(R, t)
                dmin = min(min(float(TBL.table_sdf(nd["v"].astype(F32)).min()), float(nd["v"][:, 1].min())) for nd in f)
                if dmin >= 0.01:
                    best = (depth, f, dmin)
                    break
            if best:
                break
        if best:
            break
    if best is None:
        raise SystemExit("hook: no clear placement: the tine slots do not fit the rail")
    depth, f, dmin = best
    print("hook: tips %.2f past the rail, min clearance to table and floor %+.3f" % (depth, dmin))
    scene = table_insts(tbl) + f + [set_piece(floor_node(cx=4, size=30)), set_piece(wall_node(-3.0, cx=4, w=40))]
    scene.append(C.inst(cake_node(), (C.rot((0, 1, 0), 160), V(0.2, TBL.TOP_Y, 0))))
    tiles = []
    for eye, tgt, txt, fov in ((V(6.0, 2.6, 6.5), V(1.2, 0.7, 0.0), "The low rail caught between two tines", 36),
                               (V(2.6, 0.55, 2.6), V(1.3, 0.35, 0.0), "Close", 30)):
        im = C.render(scene, eye, tgt, 900, 700, fov=fov, ss=2, shadow_center=V(1, 1, 0), shadow_ext=6, exposure=0.9)
        tiles.append(C.label(im, txt + f" (clearance {dmin:+.3f})", size=24))
    C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_hook.png"))


FACES = [
    ("Bored", dict(head=PZ.head_turn(16, 2, 5), lidL=0.66, lidR=0.58, hat=-3, bobble=-5)),
    ("Strain", dict(tusks=8, hat=-16, hatx=-8, bobble=-25, headscale=(1.05, 0.98, 1.0), head=PZ.head_turn(0, 8, -5))),
    ("NearMiss", dict(head=PZ.head_turn(8, 2, 0), hat=5, bobble=15, lidL=0.0, lidR=0.0)),
    ("Floor", dict(head=PZ.head_turn(-30, 15, 0), hat=4, bobble=10)),
]


def faces():
    tiles = []
    chair = (np.eye(3), np.zeros(3))
    for name, extra in FACES:
        P = PZ.expression(name)
        P.update(arms=REST_ARMS)
        P.update(extra)
        insts, _ = PZ.compose(W, P)
        out, bad = CT.report(W, P, verbose=False)
        eye, tgt = V(-4.2, 7.8, -11.5), V(0, 6.35, -0.8)
        im = C.render(insts + chair_insts(chair) + [set_piece(wall_node(7.0))], eye, tgt, 800, 800, fov=24, ss=2,
                      shadow_center=V(0, 5, 0), shadow_ext=6, exposure=0.95, vignette=0.25)
        note = {"Bored": "Bored: sigh, lids heavy, looks at you", "Strain": "Strain: lids shut, brows down, puffed",
                "NearMiss": "NearMiss: eyes wide, brows up", "Floor": "Floor: nose up, turns away"}[name]
        tiles.append(C.label(im, note, size=30))
        print(name, "clips:", bad)
    C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_faces.png"))


def hero():
    P = dict(POSES["Resting"])
    P.update(head=PZ.head_turn(-12, 0, 4), hat=-4, bobble=8)
    insts, pts = PZ.compose(W, P)
    scene = insts + chair_insts(pts["chair"]) + [set_piece(floor_node()), set_piece(wall_node(7.0))]
    im = C.render(scene, V(-9.5, 6.0, -15.5), V(-0.2, 4.2, 0), 1500, 1500, fov=33, ss=2, shadow_center=V(0, 3, 0),
                  shadow_ext=12, exposure=0.85)
    C.label(im, "Mortimer: hero portrait, three-quarter, warm low side light", size=30).save(
        os.path.join(C.REN, "mortimer_hero.png"))


def bare():
    P = dict(POSES["Resting"])
    P.update(head=PZ.head_turn(-12, 0, 4))
    nodes = {k: v for k, v in W.items() if k not in ("Hat", "Bobble")}
    insts, _ = PZ.compose(nodes, P)
    scene = insts + [set_piece(floor_node()), set_piece(wall_node(7.0))]
    im = C.render(scene, V(-9.5, 5.4, -15.5), V(-0.2, 3.9, 0), 1200, 1200, fov=33, ss=2, shadow_center=V(0, 3, 0),
                  shadow_ext=12, exposure=0.85)
    C.label(im, "No hat, no chair: still a walrus", size=28).save(os.path.join(C.REN, "mortimer_bare.png"))


def silhouette():
    tiles = []
    for nm, eye, tgt in (("front", V(0, 4.5, -20), V(0, 4.0, 0)), ("side", V(-20, 4.5, 0), V(0, 4.0, 0)),
                         ("three-quarter", V(-11, 5.5, -14), V(0, 4.0, 0))):
        insts, pts = PZ.compose(W, POSES["Resting"])
        im = C.render(insts + chair_insts(pts["chair"]), eye, tgt, 700, 700, fov=36, ss=2, silhouette=True).convert("RGB")
        tiles.append(C.label(im, nm, size=26))
    C.sheet(tiles, 3, os.path.join(C.REN, "mortimer_silhouette.png"))


if __name__ == "__main__":
    which = sys.argv[1:] or ["playcam", "poses", "faces", "hook", "hero", "bare", "silhouette"]
    for w in which:
        print(w, flush=True)
        globals()[w]()
