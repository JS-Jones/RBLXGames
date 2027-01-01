"""Poses Mortimer's bind-pose nodes for previews (the same joints the game drives with Motor6Ds). Owner: world-builder.

pose dict keys (all optional):
  yaw (deg about Y), pos (3), lean (3x3 about the hip), head (3x3 about the neck),
  lids (closure 0..1, Theme.Walrus.Expressions; the left lid sits 0.08 lower), lidL / lidR override,
  brow (deg, < 0 = furrowed inner ends down), moustache (puff -1..1), tusks (deg forward), hat (slip deg), bobble (deg)
  arms: {1 or -1: dict(up=dir, lo=dir, palm=dir, curl=deg, stretch=(upper, lower))} directions in the hip frame
        (+X = his right); stretch scales a segment along its length like clay (shorter = fatter), rest ~(0.78, 0.57)
  legs: {1 or -1: dict(swing=deg, splay=deg)} the shin about the knee (root frame): swing > 0 = foot forward and up
        (about +X), splay > 0 = foot outward (about Z); the thighs never move
Returns render instances (common.inst) plus world points of interest (grip, wrist).
"""
import numpy as np

import common as C
from walrus import build as B

V = C.V


def unit(v):
    v = np.asarray(v, np.float64)
    return v / np.linalg.norm(v)


def about(R, piv):
    R = np.asarray(R, np.float64)
    piv = np.asarray(piv, np.float64)
    return R, piv - R @ piv


def comp(a, b):
    """a after b."""
    return a[0] @ b[0], a[0] @ b[1] + a[1]


def app(Mx, v):
    return Mx[0] @ np.asarray(v, np.float64) + Mx[1]


I = (np.eye(3), np.zeros(3))


def basis_rot(along0, palm0, along, palm):
    a0, p0 = unit(along0), unit(palm0)
    a = unit(along)
    p = unit(np.asarray(palm, float) - a * (np.dot(palm, a)))
    B0 = np.stack([a0, p0, np.cross(a0, p0)], 1)
    B1 = np.stack([a, p, np.cross(a, p)], 1)
    return B1 @ B0.T


def compose(nodes, P, extra=()):
    yaw = P.get("yaw", 0.0)
    # pos = where the CHAIR stands (world); the walrus model sits at B.OFFSET in the chair's frame
    chair = (C.rot((0, 1, 0), yaw), np.asarray(P.get("pos", (0, 0, 0)), float))
    root = comp(chair, (np.eye(3), B.OFFSET))
    hip = comp(root, about(P.get("lean", np.eye(3)), B.LEAN_PIVOT))
    neck = comp(hip, about(P.get("head", np.eye(3)), B.NECK))
    out = []
    pts = {}

    def put(name, Mx, **kw):
        if name in nodes:
            out.append(C.inst(nodes[name], Mx, **kw))

    put("Body", hip)
    put("Jumper", hip)
    legs = P.get("legs", {})
    for s, tag in ((1, "R"), (-1, "L")):
        put("Thigh" + tag, root)
        lg = legs.get(s, {})
        Rk = C.rot((0, 0, 1), lg.get("splay", 0.0) * s) @ C.rot((1, 0, 0), lg.get("swing", 0.0))
        Mk = comp(root, about(Rk, B.KNEE[s]))
        put("Shin" + tag, Mk)
        pts["shin" + tag] = Mk
    hs = P.get("headscale")
    put("Head", comp(neck, about(np.diag(hs), B.NECK)) if hs is not None else neck)
    m = P.get("moustache", 0.0)
    A = C.rot((1, 0, 0), 12 * max(m, 0.0)) @ np.diag([1 + 0.04 * m, 1 + 0.1 * m, 1 + 0.14 * m])   # a flat (negative) moustache shrinks up, never droops into the chest
    put("Moustache", comp(neck, about(A, B.MOUS_ROOT)))
    for s, tag in ((1, "R"), (-1, "L")):
        put("Tusk" + tag, comp(neck, about(C.rot((1, 0, 0), P.get("tusks", 0.0)), B.TUSK_ROOT[s])))
        b = P.get("brow" + tag, P.get("brow", 0.0))
        Rb = C.rot((0, 0, 1), -1.8 * b * s)     # Theme brow degrees read small on short brows: x1.8
        Mb = about(Rb, B.BROW_MID[s])
        Mb = (Mb[0], Mb[1] + V(0, 0.008 * b, -0.006 * abs(b) - 0.008 * max(-b, 0)))
        put("Brow" + tag, comp(neck, Mb))
        c = P.get("lid" + tag, P.get("lids", 0.6) + (0.08 if s == -1 else 0.0))
        e = 55 - 110 * float(np.clip(c, 0, 1)) ** 2   # heavy lids still show the bead's lower half up to ~0.7
        put("Lid" + tag, comp(neck, about(C.rot((1, 0, 0), e), B.EYE_C[s])))
    hat = comp(neck, about(C.rot((0, 0, 1), P.get("hat", 0.0)) @ C.rot((1, 0, 0), P.get("hatx", 0.0)),
                           B.HAT_BASE + V(-0.9, 0, 0)))
    put("Hat", hat, sheen=0.6)
    put("Bobble", comp(hat, about(C.rot((0, 0, 1), P.get("bobble", 0.0)), B.BOBBLE_C - V(0, 0.3, 0))), sheen=0.8)
    arms = P.get("arms", {})
    for s, tag in ((1, "R"), (-1, "L")):
        a = arms.get(s, dict(up=(0.35 * s, -0.8, -0.5), lo=(0.2 * s, -0.3, -1), palm=(0, -1, 0.2), curl=10))
        palm = a.get("palm", (0, -1, 0))
        su, sl = a.get("stretch", (1.0, 1.0))
        Su = np.diag([su, 1 + (1 - su) * 0.3, 1 + (1 - su) * 0.3])      # clay: shorter = fatter
        Sl = np.diag([sl, 1 + (1 - sl) * 0.3, 1 + (1 - sl) * 0.3])
        Ru = basis_rot((s, 0, 0), (0, -1, 0), a["up"], a.get("palm_up", palm))
        Mu = comp(hip, about(Ru @ Su, B.SH[s]))
        put("Upper" + tag, Mu)
        Ew = app(Mu, B.EL[s])
        Rl = basis_rot((s, 0, 0), (0, -1, 0), a["lo"], palm)
        Ml = comp(hip, (Rl @ Sl, app(hip_inv(hip), Ew) - Rl @ Sl @ B.EL[s]))
        put("Lower" + tag, Ml)
        Ww = app(Ml, B.WR[s])
        Rc = C.rot((0, 0, 1), -a.get("curl", 0.0) * s)
        Mt = comp(hip, (Rl @ Rc, app(hip_inv(hip), Ww) - Rl @ Rc @ B.WR[s]))
        put("Tip" + tag, Mt)
        pts["wrist" + tag] = app(Ml, B.WR[s])
        pts["grip" + tag] = app(Mt, B.GRIP[s])
        pts["Ml" + tag] = Ml
        pts["Mt" + tag] = Mt
    pts["root"] = root
    pts["chair"] = chair
    pts["hip"] = hip
    pts["neck"] = neck
    return out, pts


TURN_AXIS = None


def head_turn(yaw=0.0, pitch=0.0, roll=0.0):
    """Head rotation for a neckless walrus: the turn is about an axis tilted forward from the neck through his tusk
    tips, so turning swings the dome and keeps the tusks off his chest (a plain yaw would sweep them into it).
    pitch > 0 = nose up, roll > 0 = tilt toward his left."""
    tips = (B.TUSK_ROOT[1] + B.TUSK_ROOT[-1]) / 2 + V(0, -1.75, -0.9)
    ax = unit(B.NECK - tips)
    pitch = pitch + 0.2 * abs(yaw) + 0.6 * abs(roll)     # lift the snout a little as he turns: tusks stay clear
    return C.rot(ax, yaw) @ C.rot((1, 0, 0), pitch) @ C.rot((0, 0, 1), roll)


def hip_inv(Mx):
    R, t = Mx
    return R.T, -R.T @ t


def expression(name):
    """Theme.Walrus.Expressions -> pose keys (plus the per-expression extras the style guide lists)."""
    import re
    src = open(C.os.path.join(C.GAME, "src", "shared", "Theme.luau")).read()
    m = re.search(r"\n\t" + name + r" = \{ Lids = ([-\d.]+), Brow = ([-\d.]+), Moustache = ([-\d.]+)", src)
    lids, brow, mous = (float(x) for x in m.groups())
    return dict(lids=lids, brow=brow, moustache=mous)
