#!/usr/bin/env python3
"""Spud, the player (game 007): a plump cartoon potato with a 13-expression face made of separate pieces.
Owner: world-builder.

FRAME = the RIG frame shared with the fork simulation (src/shared/Fork/Tuning.luau): origin = the chair's centre of
mass = the fork pivot, +Y up, Spud faces -Z (the camera), studs. The floor under the casters is y = -2.05.
Spud's colliders there: seat+body circle (0, -0.2) r 1.25 and head circle (0.15, 1.45) r 0.85; the body below
fills them (top 2.33, widest 1.28, bottom -0.65 sunk into the seat cushion at -0.45).
Sides: "L" = Spud's own left = -X (the right of a screen whose camera sits at -Z).

Nodes (one MeshPart each; names are the Luau API):
  Body (tinted: shading-only alpha texture, MeshPart.Color = the skin), Sprout
  ArmL/ArmR (unit capsule along +X from the shoulder, length ARM_LEN, tinted), HandL/HandR (mitten, tinted)
  EyeL/EyeR (whites), PupilL/PupilR, GlintL/GlintR (sparkle), LidL/LidR (tinted, authored HALF closed: dome axis +Y,
  rotate about X through the eye centre by (0.5 - lids) * 180 deg), LashL/LashR (closed-eye line), HappyL/HappyR
  (happy-closed arcs), BrowL/BrowR, Cheeks, Sweat, Tear, Mouth_<Smile|Grin|O|Strain|Wail|Flat|Chomp|Pout>
Pivots for the code go to out/spud.json and src/shared/Models/MeshData.luau (assets/meshdata.py).

    python3 games/007-spud-gets-up/assets/spud/build.py            # build, preview, export out/spud.glb
"""
import os
import pickle
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import sdf, T  # noqa: E402

V = lambda *a: np.array(a, np.float64)  # noqa: E731
F32 = np.float32

INK = T["Ink"]
MOUTH_IN = C.rgb(96, 40, 72)
TONGUE = C.rgb(255, 120, 150)
CHEEK = C.rgb(255, 150, 170)
SWEAT = T["SoapBlue"]
EYE_W = C.rgb(255, 255, 255)

MOUTH = V(0.0, 0.80)          # mouth centre (x, y) on the face
EYE_X, EYE_Y, EYE_R = 0.45, 1.43, 0.37
LID_R, LID_TH = 0.405, 0.022
BROW_Y = 1.98
ARM_LEN, ARM_R = 1.0, 0.2
SHOULDER = {-1: V(-1.12, 0.42, -0.42), 1: V(1.12, 0.42, -0.42)}
FORK_Z = -1.45                # the fork's plane (in front of the belly)
GRIP = (-0.3, 0.36)           # (back, front) hand positions along the fork from the pivot; the hand on the fork's
                              # side takes the front grip, blended by smoothstep(-0.35, 0.35, u.x) (no crossing, no pop)


def body_sdf(p):
    d = sdf.ell(p, (0, 0.80, 0), (1.27, 1.45, 1.08))
    d = sdf.smin(d, sdf.ell(p, (0.16, 1.56, 0.02), (0.98, 0.77, 0.92)), 0.35)
    d = sdf.smin(d, sdf.ell(p, (-0.28, 0.14, 0.05), (1.0, 0.72, 0.95)), 0.35)
    lumps = 0.035 * sdf.vnoise(p, 0.85, 3) + 0.012 * sdf.vnoise(p, 0.33, 4)
    return d + lumps


def surf_pt(x, y):
    return C.project(body_sdf, (x, y, -3.0), (0, 0, 1))


# ------------------------------------------------------------------ face anchors
EYEC = {}
for s in (-1, 1):
    sp = surf_pt(s * EYE_X, EYE_Y)
    n = C.normal(body_sdf, sp)
    EYEC[s] = sp - n * 0.215


def mouth_shapes():
    mx, my = MOUTH
    sm = C.arc_pts(mx, my + 0.44, 0.56, -132, -48, 14)
    out = {}
    # Smile: a soft U, fatter in the middle
    out["Smile"] = (C.stroke(sm, [0.045] + [0.068] * 12 + [0.045]), None)
    # Grin: open D with a smiling top edge and a tongue
    def grin(x, y):
        e = C.ellipse2(mx, my + 0.1, 0.44, 0.4)(x, y)
        top = (y - (my + 0.1 + 0.1 * ((x - mx) / 0.44) ** 2))
        return np.maximum(e, top)
    out["Grin"] = (grin, C.ellipse2(mx, my - 0.2, 0.22, 0.12))
    out["O"] = (C.ellipse2(mx, my - 0.02, 0.15, 0.19), None)
    # Strain: gritted squiggle + a tongue poking out of one corner
    zz = [(mx - 0.42 + i * 0.14, my + (0.05 if i % 2 else -0.04)) for i in range(7)]
    tongue = C.ellipse2(mx + 0.37, my - 0.08, 0.1, 0.085)
    out["Strain"] = (C.union2(C.stroke(zz, 0.05), tongue), tongue)
    # Wail: tall wobbly open mouth with a tongue
    def wail(x, y):
        a = np.arctan2(y - (my - 0.1), x - mx)
        rx, ry = 0.3 * (1 + 0.05 * np.sin(6 * a)), 0.42 * (1 + 0.05 * np.sin(6 * a))
        q = np.hypot((x - mx) / rx, (y - (my - 0.1)) / ry)
        return (q - 1) * 0.3
    out["Wail"] = (wail, C.ellipse2(mx, my - 0.38, 0.19, 0.11))
    out["Flat"] = (C.stroke([(mx - 0.27, my + 0.01), (mx + 0.27, my - 0.01)], 0.052), None)
    out["Chomp"] = (C.ellipse2(mx, my - 0.06, 0.38, 0.27), C.ellipse2(mx, my - 0.22, 0.22, 0.1))
    pt = C.arc_pts(mx, my - 0.36, 0.34, 52, 128, 10)
    out["Pout"] = (C.stroke(pt, [0.045] + [0.062] * 8 + [0.045]), None)
    return out


# ------------------------------------------------------------------ painters
def body_paint(p, n, m):
    occ = C.ao_sdf(body_sdf, p, n)
    k = 1 - (1 - occ) * 0.5
    k = k * (0.94 + 0.1 * np.clip(n[:, 1], -1, 1))
    # russet netting: faint cellular lines
    cl = sdf.cellular(p.astype(F32), 0.3, 21).astype(np.float64)
    cl2 = sdf.cellular(p.astype(F32) + 7.3, 0.3, 21).astype(np.float64)
    net = np.clip(1 - np.abs(cl - cl2) / 0.06, 0, 1) * 0.07
    k = k * (1 - net)
    # freckles: soft small dots, mostly on the cheeks and the top
    fr = sdf.cellular(p.astype(F32), 0.16, 33).astype(np.float64)
    pick = sdf._hash(np.floor(p[:, 0] / 0.16).astype(np.int64), np.floor(p[:, 1] / 0.16).astype(np.int64),
                     np.floor(p[:, 2] / 0.16).astype(np.int64), 34).astype(np.float64)
    fmask = (fr < 0.2) & (pick > 0.72)
    face = (p[:, 2] < -0.45) & (np.abs(p[:, 0]) < 0.72) & (p[:, 1] > 0.3) & (p[:, 1] < 2.15)
    cheeks = (np.abs(np.abs(p[:, 0]) - 0.86) < 0.3) & (np.abs(p[:, 1] - 1.0) < 0.25)
    fmask = fmask & (~face | cheeks)
    k = np.where(fmask, k * 0.84, k)
    # potato "eyes": 6 little dimple crescents away from the face
    for c in [(-1.05, 0.2, 0.3), (0.9, 1.9, 0.35), (1.15, 0.5, 0.2), (-0.6, 2.1, 0.45), (0.3, -0.35, 0.6),
              (-0.2, 1.2, 1.0)]:
        c = np.asarray(c)
        d = np.linalg.norm(p - c, axis=1)
        ring = np.clip(1 - np.abs(d - 0.07) / 0.03, 0, 1) * (p[:, 1] < c[1] + 0.02)
        k = k * (1 - 0.28 * ring) * (1 - 0.12 * np.clip(1 - d / 0.07, 0, 1))
    return k


def eye_paint(s):
    c = EYEC[s]

    def paint(p, n, m):
        q = p - c
        col = np.tile(EYE_W, (len(p), 1))
        # soft blue-lilac shade toward the rim and the top (the lid's shadow)
        rim = np.clip((np.einsum("ij,j->i", n, [0, 0, -1.0]) - 0.2) / 0.8, 0, 1)
        shade = 0.8 + 0.2 * rim - 0.08 * np.clip(q[:, 1] / EYE_R, 0, 1)
        col = col * shade[:, None] + C.rgb(200, 205, 240) * (1 - shade)[:, None] * 0.6
        return np.clip(col, 0, 1), np.ones(len(p))
    return paint


def pupil_paint(s):
    c = EYEC[s]

    def paint(p, n, m):
        q = p - c
        col = np.tile(INK, (len(p), 1))
        # catchlight: upper, toward the screen's left (+X)
        d = np.hypot(q[:, 0] - 0.055, q[:, 1] - 0.075)
        col[d < 0.05] = (1, 1, 1)
        d2 = np.hypot(q[:, 0] + 0.06, q[:, 1] + 0.07)
        col[d2 < 0.022] = C.rgb(200, 190, 230)
        return col, np.ones(len(p))
    return paint


def lid_paint(s):
    c = EYEC[s]

    def paint(p, n, m):
        q = p - c
        k = 0.96 + 0.08 * np.clip(q[:, 1] / LID_R, 0, 1)
        rim = np.abs(q[:, 1]) < 0.055
        over = np.tile(INK, (len(p), 1))
        return k, over, rim.astype(np.float64)
    return C.tinted(paint)


def mouth_paint(shape, tongue):
    def paint(p, n, m):
        x, y = p[:, 0].astype(np.float64), p[:, 1].astype(np.float64)
        d = shape(x, y)
        col = np.tile(INK, (len(p), 1))
        if tongue is not None:
            inner = d < -0.045
            col[inner] = MOUTH_IN
            tg = tongue(x, y) < 0
            col[tg & inner] = TONGUE
            hl = tg & inner & (tongue(x, y + 0.03) < -0.05) & (tongue(x, y - 0.03) >= -0.02)
            col[hl] = C.rgb(255, 165, 188)
        return col, np.ones(len(p))
    return paint


def drop_paint(base):
    def paint(p, n, m):
        col = np.tile(base, (len(p), 1)) * (0.85 + 0.2 * np.clip(-n[:, 2], 0, 1))[:, None]
        hl = (n[:, 1] > 0.35) & (n[:, 0] > 0.1) & (n[:, 2] < -0.2)
        col[hl] = 1.0
        return np.clip(col, 0, 1), np.ones(len(p))
    return paint


# ------------------------------------------------------------------ nodes
def build():
    nodes = []
    lo, hi = (-1.45, -0.85, -1.3), (1.5, 2.5, 1.3)
    nodes.append(C.node("Body", body_sdf, lo, hi, 0.028, 4000, 1024, C.tinted(body_paint), smooth=3))

    # sprout: a curly stem and two leaves
    top = C.project(body_sdf, (0.12, 3.0, 0.0), (0, -1, 0))
    base = top - V(0, 0.08, 0)

    def sprout(p):
        st = sdf.cap(p, base, base + V(0.03, 0.3, 0), 0.07, 0.05)
        st = sdf.smin(st, sdf.cap(p, base + V(0.03, 0.3, 0), base + V(0.12, 0.42, 0), 0.05, 0.04), 0.03)
        lf1 = sdf.mus(p, base + V(0.1, 0.4, 0), base + V(0.55, 0.62, -0.05), 0.04, 0.17, up=(0, 1, 0.3))
        lf2 = sdf.mus(p, base + V(0.06, 0.38, 0), base + V(-0.36, 0.66, 0.05), 0.04, 0.15, up=(0, 1, -0.3))
        return sdf.smin(st, np.minimum(lf1, lf2), 0.05)

    def sprout_paint(p, n, m):
        q = p - base
        col = np.tile(T["LeafGreen"], (len(p), 1))
        stem = q[:, 1] < 0.36
        col[stem] = T["LeafGreen"] * 0.85
        vein = (np.abs(q[:, 1] - 0.4 - 0.45 * q[:, 0] * np.sign(q[:, 0]) * 0.5) < 0.018) & ~stem
        col[vein] = T["LeafGreen"] * 1.25
        col = col * (0.85 + 0.2 * np.clip(n[:, 1], 0, 1))[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))
    nodes.append(C.node("Sprout", sprout, base - V(0.6, 0.2, 0.4), base + V(0.8, 0.9, 0.4), 0.014, 500, 128, sprout_paint))

    # arms (unit length along +X from the shoulder) and mitten hands
    def arm(p):
        return sdf.cap(p, (0, 0, 0), (ARM_LEN, 0, 0), ARM_R, ARM_R * 0.92)

    def skin_k(p, n, m):
        return 0.9 + 0.12 * np.clip(n[:, 1], -1, 1)
    for s, nm in ((-1, "ArmL"), (1, "ArmR")):
        nodes.append(C.node(nm, arm, (-0.3, -0.3, -0.3), (ARM_LEN + 0.3, 0.3, 0.3), 0.025, 220, 64, C.tinted(skin_k)))

    def hand(p):
        d = sdf.ell(p, (0, 0, 0), (0.3, 0.27, 0.27))
        th = sdf.ell(p, (0.06, 0.1, -0.17), (0.12, 0.1, 0.1))     # a soft thumb pad, inside the silhouette
        return sdf.smin(d, th, 0.08)

    def hand_k(p, n, m):
        occ = C.ao_sdf(hand, p, n, (0.03, 0.08, 0.15))
        return (1 - (1 - occ) * 0.45) * (0.92 + 0.1 * np.clip(n[:, 1], -1, 1))
    for nm in ("HandL", "HandR"):
        nodes.append(C.node(nm, hand, (-0.4, -0.4, -0.45), (0.4, 0.45, 0.4), 0.018, 300, 64, C.tinted(hand_k)))

    shapes = mouth_shapes()
    for s, side in ((-1, "L"), (1, "R")):
        c = EYEC[s]
        nodes.append(C.node("Eye" + side, lambda p, c=c: sdf.sph(p, c, EYE_R), c - 0.45, c + 0.45, 0.02, 360, 128,
                            eye_paint(s)))
        pc = c + V(0, 0, -(EYE_R - 0.035))
        nodes.append(C.node("Pupil" + side, lambda p, pc=pc: sdf.ell(p, pc, (0.17, 0.195, 0.07)), pc - 0.3, pc + 0.3,
                            0.012, 160, 64, pupil_paint(s)))
        # glint: a 4-point sparkle above the pupil, on a sphere just outside it
        gc = (c[0] + 0.07, c[1] + 0.08)

        def star(x, y, gc=gc):
            dx, dy = x - gc[0], y - gc[1]
            r = np.hypot(dx, dy)
            a = np.arctan2(dy, dx)
            return r - (0.045 + 0.075 * np.abs(np.cos(2 * a)) ** 6)
        gfn = C.shell(lambda p, c=c: sdf.sph(p, c, EYE_R), star, off=0.06, th=0.014)
        gfn2 = (lambda p, g=gfn, c=c: np.maximum(g(p), p[:, 2] - (c[2] - 0.1)))
        nodes.append(C.node("Glint" + side, gfn2, (gc[0] - 0.2, gc[1] - 0.2, c[2] - 0.6), (gc[0] + 0.2, gc[1] + 0.2, c[2]),
                            0.008, 120, 32, C.flat_paint((1, 1, 1), top=0)))

        def lid(p, c=c):
            sh = np.abs(sdf.sph(p, c, LID_R + LID_TH)) - LID_TH
            return np.maximum(sh, -(p[:, 1] - c[1]))
        nodes.append(C.node("Lid" + side, lid, c - 0.5, c + 0.5, 0.014, 420, 128, lid_paint(s), smooth=2))

        # closed-eye lines on the closed lid's front (sphere r LID_R + 2 TH)
        lsph = (lambda p, c=c: sdf.sph(p, c, LID_R + 2 * LID_TH))
        lash = C.stroke(C.arc_pts(c[0], c[1] + 0.24, 0.32, -145, -35, 10), [0.03] + [0.045] * 8 + [0.03])
        happy = C.stroke(C.arc_pts(c[0], c[1] - 0.3, 0.33, 35, 145, 10), [0.03] + [0.05] * 8 + [0.03])
        for nm, shp in (("Lash", lash), ("Happy", happy)):
            fn = C.shell(lsph, shp, off=0.012, th=0.014)
            fn2 = (lambda p, g=fn, c=c: np.maximum(g(p), p[:, 2] - (c[2] - 0.15)))
            nodes.append(C.node(nm + side, fn2, (c[0] - 0.5, c[1] - 0.45, c[2] - 0.6), (c[0] + 0.5, c[1] + 0.45, c[2]),
                                0.01, 200, 32, C.flat_paint(INK, top=0)))

        # brow: a soft arched stroke (mirrored per side), hugging the forehead
        bx = s * EYE_X
        brow = C.stroke([(bx - 0.22, BROW_Y - 0.03), (bx, BROW_Y + 0.03), (bx + 0.22, BROW_Y - 0.03)], [0.045, 0.07, 0.045])
        fn = C.shell(body_sdf, brow, off=0.02, th=0.035)
        lo_, hi_ = C.region(brow, -1.4, -0.2)
        nodes.append(C.node("Brow" + side, fn, lo_, hi_, 0.012, 240, 32, C.flat_paint(INK, top=0)))

    # cheeks (both in one node) and the drops
    ck = C.union2(C.ellipse2(-0.86, 0.98, 0.21, 0.13), C.ellipse2(0.86, 0.98, 0.21, 0.13))
    fn = C.shell(body_sdf, ck, off=0.008, th=0.02)
    lo_, hi_ = C.region(ck, -1.4, -0.2)

    def cheek_paint(p, n, m):
        col = np.tile(CHEEK, (len(p), 1))
        sp = (np.hypot(np.abs(p[:, 0]) - 0.8, p[:, 1] - 1.02) < 0.025) | (np.hypot(np.abs(p[:, 0]) - 0.93, p[:, 1] - 0.95) < 0.02)
        col[sp] = C.rgb(255, 210, 220)
        return col, np.ones(len(p))
    nodes.append(C.node("Cheeks", fn, lo_, hi_, 0.012, 300, 64, cheek_paint))

    sw_s = C.project(body_sdf, (-3.0, 1.9, -0.45), (1, 0, 0))
    sw_n = C.normal(body_sdf, sw_s)
    sc = sw_s + sw_n * 0.1

    def sweat(p, sc=sc):
        return sdf.smin(sdf.sph(p, sc, 0.12), sdf.cap(p, sc, sc + V(0, 0.2, 0), 0.02), 0.09)
    nodes.append(C.node("Sweat", sweat, sc - 0.3, sc + 0.4, 0.01, 260, 64, drop_paint(SWEAT)))
    te_s = surf_pt(EYEC[1][0] - 0.05, EYEC[1][1] - 0.44)
    tc = te_s + C.normal(body_sdf, te_s) * 0.06

    def tear(p, tc=tc):
        return sdf.smin(sdf.sph(p, tc, 0.075), sdf.cap(p, tc, tc + V(0, 0.13, 0), 0.015), 0.06)
    nodes.append(C.node("Tear", tear, tc - 0.2, tc + 0.3, 0.008, 200, 64, drop_paint(SWEAT)))

    for nm, (shape, tongue) in shapes.items():
        fn = C.shell(body_sdf, shape, off=0.014, th=0.03)
        lo_, hi_ = C.region(shape, -1.5, -0.3)
        nodes.append(C.node("Mouth_" + nm, fn, lo_, hi_, 0.011, 320, 128, mouth_paint(shape, tongue)))
    return nodes


def pivots():
    out = {
        "EyeL": EYEC[-1].round(4).tolist(), "EyeR": EYEC[1].round(4).tolist(),
        "BrowL": [-EYE_X, BROW_Y], "BrowR": [EYE_X, BROW_Y],
        "ShoulderL": SHOULDER[-1].tolist(), "ShoulderR": SHOULDER[1].tolist(),
        "Mouth": MOUTH.tolist(), "EyeRadius": EYE_R, "ArmLength": ARM_LEN, "ForkZ": FORK_Z, "Grip": list(GRIP),
        "Bottom": -0.65, "Top": 2.33,
    }
    return out


# ------------------------------------------------------------------ posing (mirrors Models/Spud.luau setFace)
def pose(nodes, expr, skin, look=(0.0, 0.0, -1.0), fork=(0.0, 4.0), faces=None):
    """Instances for the renderer: expression `expr` from Theme.Spud.Faces, skin colour, pupil look direction and the
    fork (angle deg, length) for the arms."""
    by = {nd["name"]: nd for nd in nodes}
    f = (faces or C.faces_table())[expr]
    lids = f.get("Lids", 0.0)
    happy = f.get("HappyLids", False)
    out = []
    tint_nodes = ("Body", "ArmL", "ArmR", "HandL", "HandR", "LidL", "LidR")
    show = {"Body", "Sprout", "EyeL", "EyeR", "PupilL", "PupilR", "LidL", "LidR", "BrowL", "BrowR", "ArmL", "ArmR",
            "HandL", "HandR", "Mouth_" + f.get("Mouth", "Smile")}
    if f.get("Cheeks"):
        show.add("Cheeks")
    if f.get("Sweat"):
        show.add("Sweat")
    if f.get("Tear"):
        show.add("Tear")
    if f.get("Glint"):
        show |= {"GlintL", "GlintR"}
    if lids >= 0.95:
        show |= {"HappyL", "HappyR"} if happy else {"LashL", "LashR"}
        show -= {"PupilL", "PupilR", "GlintL", "GlintR"}
    look = np.asarray(look, np.float64)
    if f.get("LookAtCamera"):
        look = V(0, 0, -1)
    look = look / np.linalg.norm(look)
    Rlook = rot_between(V(0, 0, -1), look)
    ps = f.get("Pupil", 1.0)
    brow = f.get("Brows", 0.0)
    ang, L = np.radians(fork[0]), fork[1]
    u = V(np.cos(ang), np.sin(ang), 0)
    for name in show:
        nd = by[name]
        tint = skin if name in tint_nodes else None
        side = -1 if name.endswith("L") else 1
        if name.startswith("Lid"):
            nd = C.about(nd, C.rx((0.5 - lids) * 180), EYEC[side])
        elif name.startswith("Pupil") or name.startswith("Glint"):
            c = EYEC[side]
            ctr = c + V(0, 0, -(EYE_R - 0.035))
            nd = C.scaled_about(nd, (ps, ps, 1), ctr) if name.startswith("Pupil") else nd
            nd = C.about(nd, Rlook, c)
        elif name.startswith("Brow"):
            bc = V(side * EYE_X, BROW_Y, 0)
            a = -side * brow
            nd = C.about(nd, C.rz(a), bc)
            nd = C.transformed(nd, None, (0, max(brow, 0) * 0.004 - max(-brow, 0) * 0.002, 0))
        elif name.startswith("Hand") or name.startswith("Arm"):
            hs = 1 if name.endswith("R") else -1
            t = np.clip((u[0] * hs + 0.35) / 0.7, 0, 1)
            w = t * t * (3 - 2 * t)
            g = GRIP[0] * (1 - w) + GRIP[1] * w
            hp = u * g + V(0, 0, FORK_Z)
            if name.startswith("Hand"):
                nd = C.transformed(nd, C.rz(fork[0]), hp)
            else:
                sh = SHOULDER[hs]
                d = hp - sh
                ln = np.linalg.norm(d)
                nd = C.scaled_about(nd, (ln / ARM_LEN, 1, 1), (0, 0, 0))
                nd = C.transformed(nd, rot_between(V(1, 0, 0), d / ln), sh)
        out.append(C.inst(nd, tint))
    return out


def rot_between(a, b):
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    v = np.cross(a, b)
    c = float(a @ b)
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3) if c > 0 else -np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))


def main():
    cache = os.path.join(C.OUT, "spud_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
    if "--export" in sys.argv or "--cached" not in sys.argv:
        C.export(nodes, "spud")
        C.W.save_json(pivots(), os.path.join(C.OUT, "spud_pivots.json"))
    faces = C.faces_table()
    skin = T["Russet"]
    tiles = []
    for ex in faces:
        look = (0.35, -0.2, -1) if ex in ("Bored",) else (0, 0, -1)
        inst = pose(nodes, ex, skin, look=look, fork=(20, 4), faces=faces)
        tiles.append(C.view(inst, (0, 0.95, 0), 4.2, 420, 420, label=ex, wall=T["BlushPink"]))
    C.sheet(tiles, 5, os.path.join(C.REN, "spud_faces_russet.png"))
    print("-> reviews/renders/spud_faces_russet.png")


if __name__ == "__main__":
    main()
