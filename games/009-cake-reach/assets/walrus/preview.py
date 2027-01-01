#!/usr/bin/env python3
"""Mortimer review renders (game 009). Owner: world-builder. Reads out/{walrus,chair,table,fork}_nodes.pkl.

  reviews/renders/mortimer_playcam.png     the play camera (contract: camera looks -Z, Mortimer on the right facing
                                           -X) in the captain's chair, reaching for the cake on the table
  reviews/renders/mortimer_poses.png       resting, full lean, full stretch, bent to the floor + measured clearances
  reviews/renders/mortimer_faces.png       Bored, Strain, NearMiss, Floor (Theme.Walrus.Expressions)
  reviews/renders/mortimer_hook.png        the fork's tines hooked behind the table's low rail
  reviews/renders/mortimer_fork.png        fork close-up: the polished head and neck, the rope grip and cork
  reviews/renders/mortimer_hero.png        three-quarter portrait, warm low side light
  reviews/renders/mortimer_bare.png        no hat, no chair: still a walrus
  reviews/renders/mortimer_silhouette.png  solid black
Every shot stands on a plain warm neutral backdrop (the room is built separately in assets/room).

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
# A plain warm neutral studio backdrop: the character is judged on his own, the room is another artist's job.
BACK = C.rgb(170, 152, 132)
FLOORC = C.rgb(150, 128, 106)


def studio_env(d):
    """Reflections: a warm studio with a big bright soft box overhead on the key side, a dim horizon band and a warm
    floor, so polished silver shows clean bright streaks instead of reading flat grey."""
    y = d[:, 1]
    sky = 0.35 + 1.6 * smoothstep(0.15, 0.75, y)
    c = np.where(y[:, None] > 0, np.array([1.0, 0.92, 0.82]) * sky[:, None] * 0.55, np.array([0.34, 0.27, 0.2]))
    c = c * (1 - 0.6 * np.exp(-(y / 0.08) ** 2))[:, None]                     # a dark horizon line
    box = np.exp(-((y - 0.4) / 0.22) ** 2) * np.clip(-d[:, 0] * 0.9 + 0.1, 0, 1) ** 2
    return c + box[:, None] * np.array([2.6, 2.3, 1.9])


C.env = studio_env
_render = C.render


def _warm_render(*a, **k):
    k.setdefault("bg", (0.62, 0.55, 0.48))
    return _render(*a, **k)


C.render = _warm_render


def _grad_tex(c, n=256, top=1.08, bot=0.86):
    t = np.linspace(0, 1, n)[:, None, None]
    img = np.asarray(c, np.float32)[None, None] * (top * (1 - t) + bot * t)
    return np.repeat(img, 4, 1).astype(np.float32)


def floor_node(cx=0.0, cz=0.0, size=48.0):
    nd = C.quad_grid("_floor", (cx - size / 2, 0, cz - size / 2), (size, 0, 0), (0, 0, size), 16, (1, 1, 1),
                     rough=0.8)
    nd["uv"] = np.stack([np.full(len(nd["v"]), 0.5), np.clip((nd["v"][:, 2] - cz + size / 2) / size, 0, 1)], 1)
    nd["col"] = _grad_tex(FLOORC, top=0.85, bot=1.05)
    return nd


def wall_node(z, cx=0.0, w=48.0, h=24.0, facing=-1):
    nd = C.quad_grid("_wall", (cx - w / 2, 0, z), (w, 0, 0), (0, h, 0), 16, (1, 1, 1), rough=0.8)
    nd["uv"] = np.stack([np.full(len(nd["v"]), 0.5), 1 - nd["v"][:, 1] / h], 1)
    nd["col"] = _grad_tex(BACK, top=1.0, bot=0.8)[::-1]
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


REST_STRETCH = (round(0.84 * 2.5 / B.UA, 3), round(0.61 * 2.7 / B.FA, 3))   # the same rest lengths for any Config
REST_ARMS = {   # found by a clip search (walrus/cliptest.py): flippers folded on the belly above the thighs
    1: dict(up=(0.863, -0.165, -0.478), lo=(-0.451, -0.487, -0.748), palm=(-0.006, -0.833, -0.553),
            palm_up=(-0.006, -0.833, -0.553), curl=13, stretch=REST_STRETCH),
    -1: dict(up=(-0.863, -0.165, -0.478), lo=(0.451, -0.487, -0.748), palm=(0.006, -0.833, -0.553),
             palm_up=(0.006, -0.833, -0.553), curl=13, stretch=REST_STRETCH),
}
# the off flipper while he leans: tucked a little higher and further in, so it rides over his lifted knee
OFF_ARM = dict(up=(0.914, -0.268, -0.303), lo=(-0.008, -0.632, -0.775), palm=(-0.075, -0.904, -0.421),
               palm_up=(-0.075, -0.904, -0.421), curl=15, stretch=REST_STRETCH)
IDLE_LEGS = {1: dict(swing=5), -1: dict(swing=12)}              # a little idle swing, out of phase
STRAIN_LEGS = {1: dict(swing=38, splay=20), -1: dict(swing=32, splay=24)}   # lifted and splayed when he strains


def reach_pose(deg, wdir, curl, lids=0.9, brow=-12, roll=(0.3, -0.9, 0.2)):
    lean = C.rot((1, 0, 0), -deg)
    L = lean.T
    arms = {-1: dict(up=L @ u(wdir), lo=L @ u(wdir), palm=L @ V(*roll), curl=curl, stretch=(1, 1)),
            1: dict(OFF_ARM)}
    return dict(lids=lids, brow=brow, moustache=0.6, lean=lean, arms=arms, tusks=6, hat=-8, bobble=-15,
                legs=STRAIN_LEGS)


POSES = {
    "Resting": dict(lids=0.35, brow=-10, moustache=-0.15, arms=REST_ARMS, legs=IDLE_LEGS),
    "Full lean (78)": reach_pose(78, (0, -0.35, -1), 25),
    "Full stretch": reach_pose(25, (-0.05, 0.3, -1), 15),
    "Bent to the floor": reach_pose(78, (0, -0.72, -0.69), -35),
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
    """The hook (Config / Proofs): the fork comes in over the near low rail with its head flat (not on its side), the
    tips go down onto the floor inside the rail, then he draws it back until the upturned tips catch the rail's
    inside face. The shaft rises toward his flipper. Placement is solved (tips as close to the rail as clears), then
    measured against the table and the floor."""
    tbl = (np.eye(3), np.zeros(3))
    inner = TBL.RAIL_X - TBL.RAIL_T / 2
    best = None
    for a in np.linspace(30.0, 62.0, 17):                   # pitch: tips down, handle up toward the hand (Proofs: ~50)
        R = C.rot((0, 0, 1), a) @ C.rot((0, 1, 0), 180)
        f0 = fork_at(R, V(0, 0, 0))
        tv = f0[[nd["name"] for nd in f0].index("Tines")]["v"]
        for shift in np.linspace(0.02, 1.0, 50):            # tips this far inside the rail's inner face
            f = fork_at(R, V(inner - shift - tv[:, 0].min(), 0.004 - tv[:, 1].min(), 0.0))
            dmin = min(min(float(TBL.table_sdf(nd["v"].astype(F32)).min()), float(nd["v"][:, 1].min())) for nd in f)
            if dmin >= 0.003:
                if best is None or shift < best[0] - 1e-6:
                    best = (shift, f, dmin, a)
                break
    if best is None:
        raise SystemExit("hook: no clear placement")
    shift, f, dmin, a = best
    print("hook: tips %.2f inside the rail, pitch %.1f deg, min clearance %+.3f" % (shift, a, dmin))
    scene = table_insts(tbl) + f + [set_piece(floor_node(cx=4, size=30)), set_piece(wall_node(-4.0, cx=4, w=40))]
    scene.append(C.inst(cake_node(), (C.rot((0, 1, 0), 160), V(0.2, TBL.TOP_Y, 0))))
    tiles = []
    for eye, tgt, txt, fov in ((V(4.5, 3.0, 7.0), V(0.6, 0.9, 0.0), "Hook: head flat, tips down inside the low rail", 40),
                               (V(-0.4, 1.3, 2.6), V(0.9, 0.25, 0.0), "Close: the upturned tips catch the rail", 36)):
        im = C.render(scene, eye, tgt, 900, 700, fov=fov, ss=2, shadow_center=V(1, 1, 0), shadow_ext=7, exposure=0.9)
        tiles.append(C.label(im, txt + f" (clearance {dmin:+.3f})", size=22))
    C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_hook.png"))


def fork():
    """Close-ups of the fork alone: the polished head and its flowing neck, the rope grip and cork ball."""
    Rf = C.rot((0, 1, 0), 0)
    f = fork_at(Rf, V(0, 1.2, 0))
    scene = f + [set_piece(floor_node(cx=6, size=30)), set_piece(wall_node(-4.0, cx=6, w=40))]
    tiles = []
    for eye, tgt, txt, fov in ((V(8.4, 3.6, 3.4), V(10.0, 1.3, 0.0), "Fork head: polished silver, even tines", 30),
                               (V(-0.4, 2.6, 2.6), V(1.0, 1.35, 0.0), "Rope grip and cork ball", 30)):
        im = C.render(scene, eye, tgt, 900, 700, fov=fov, ss=2, shadow_center=V(6, 1, 0), shadow_ext=8, exposure=0.95)
        tiles.append(C.label(im, txt, size=24))
    im = C.render(scene, V(5.6, 4.2, 9.5), V(5.6, 1.2, 0), 1800, 600, fov=40, ss=2, shadow_center=V(6, 1, 0),
                  shadow_ext=8, exposure=0.95)
    tiles2 = [C.label(im, "The whole fork (11.2 studs)", size=24)]
    top = C.sheet(tiles, 2, os.path.join(C.REN, "mortimer_fork.png"))
    out = Image.new("RGB", (top.size[0], top.size[1] + tiles2[0].size[1]))
    out.paste(top, (0, 0))
    out.paste(tiles2[0], (0, top.size[1]))
    out.save(os.path.join(C.REN, "mortimer_fork.png"))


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
        P.update(arms=REST_ARMS, legs=IDLE_LEGS)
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
    which = sys.argv[1:] or ["playcam", "poses", "faces", "fork", "hook", "hero", "bare", "silhouette"]
    for w in which:
        print(w, flush=True)
        globals()[w]()
