#!/usr/bin/env python3
"""The Giant Scarecrow (style.md v2: visible from everywhere, ~206 tall, 12-18k tris). Nodes: Post (pole, crossbar,
straw bale), Body (patchwork coat + sleeves + straw tufts, one smooth SDF mesh), Head (burlap sack, stitched smile,
button eyes, nose, tie), Hat (floppy wide brim, crown, band), Pocket (the M2 pocket + brass button).
Origin = base centre, front -Z (faces Crumbsby when World pivots it to Layout.Scarecrow).

    python3 games/006-coo-and-carry/assets/scarecrow/build.py [--no-render]
"""
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import kit  # noqa: E402
import preview  # noqa: E402
from kit import PAL, smooth, sdf  # noqa: E402
import meshlib as M  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
PATCH_COLS = [PAL["toast"], PAL["lavender"], PAL["seateal"], PAL["rose"], PAL["cheese"]]
# patches on the coat front (x, y, w, h, rot) and back
PATCHES = [(-14, 124, 11, 10, 12), (12, 117, 12, 11, -8), (-9, 96, 10, 9, -15), (15, 91, 11, 10, 10), (2, 105, 8, 8, 25),
           (-44, 130, 9, 9, 10), (46, 128, 9, 9, -12)]


def p_coat(s, P, N, L, Ln):
    base = PAL["postblue"]
    weave = 0.5 + 0.5 * np.sin(P[:, 0] * 6.0) * np.sin(P[:, 1] * 6.0)
    out = base[None] * (0.9 + 0.08 * weave + 0.06 * kit.fbm(P, 5.0, 2, 3))[:, None]
    for k, (x, y, w, h, rot) in enumerate(PATCHES):
        a = math.radians(rot)
        dx, dy = P[:, 0] - x, P[:, 1] - y
        u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
        inside = (np.abs(u) < w / 2) & (np.abs(v) < h / 2) & ((N[:, 2] < -0.2) | (abs(x) > 30))
        col = PATCH_COLS[k % len(PATCH_COLS)]
        out[inside] = col * (0.92 + 0.08 * weave[inside])[:, None]
        e = np.minimum(w / 2 - np.abs(u), h / 2 - np.abs(v))
        dash = (np.sin((u + v) * 3.2) > 0.1)
        st = inside & (e < 0.9) & (e > 0.35) & dash
        out[st] = PAL["cream"]
    # cuffs and hem darker, a few stitched seams down the front
    seam = (np.abs(P[:, 0]) < 0.6) & (N[:, 2] < -0.3) & (np.sin(P[:, 1] * 2.2) > 0.0)
    out[seam] = PAL["cream"] * 0.9
    return out


def p_straw(s, P, N, L, Ln):
    c = PAL["straw"]
    streak = kit.fbm(np.stack([P[:, 0] * 4, P[:, 1] * 0.4, P[:, 2] * 4], 1), 1.0, 3, 11)
    return c[None] * (0.85 + 0.25 * streak + 0.05 * np.clip(N[:, 1], 0, 1))[:, None]


def p_sack(s, P, N, L, Ln):
    c = PAL["sand"] * 0.92
    w = 0.5 + 0.5 * np.sin(P[:, 0] * 5.5 + P[:, 2] * 5.5) * np.sin(P[:, 1] * 5.5)
    out = c[None] * (0.86 + 0.1 * w + 0.06 * kit.fbm(P, 4.0, 2, 21))[:, None]
    cy = s["cy"]
    # stitched smile on the front: a smile arc x in [-12, 12], y = cy - 7 + 0.03 x^2, with cross stitches
    front = N[:, 2] < -0.3
    x, y = P[:, 0], P[:, 1]
    yc = cy - 7.5 + 0.03 * x * x
    line = front & (np.abs(x) < 12.5) & (np.abs(y - yc) < 0.55)
    cross = front & (np.abs(x) < 12.5) & (np.abs((x + 12.5) % 3.6 - 1.8) < 0.35) & (np.abs(y - yc) < 1.6)
    out[line | cross] = PAL["ink"]
    # cheek blush
    for sx in (-1, 1):
        d = np.hypot(x - sx * 12, y - (cy - 2))
        b = front & (d < 4.0)
        out[b] = out[b] * 0.7 + PAL["rose"] * 0.3
    return out


def p_felt(s, P, N, L, Ln):
    c = PAL["bark"]
    out = c[None] * (0.88 + 0.1 * kit.fbm(P, 3.0, 3, 31))[:, None]
    yb = s.get("band")
    if yb is not None:
        band = (P[:, 1] > yb[0]) & (P[:, 1] < yb[1])
        out[band] = PAL["rose"] * (0.92 + 0.08 * kit.fbm(P[band], 1.5, 2, 32))[:, None]
    return out


kit.PAINTERS.update(coat=p_coat, straw=p_straw, sack=p_sack, felt=p_felt)


def organic(nd, fn, lo, hi, res, budget, kind, **params):
    v, f = kit.K.from_sdf(fn, lo, hi, res, 0)
    v, f = kit.K.clean_organic(v, f, budget, smooth=4)
    return nd.add(v, f, kind, None, (0, 0, 0), angle=75.0, **params)


def post():
    nd = kit.Node("Post")
    nd.lathe([(0, 0), (4.6, 0), (4.4, 40), (4.1, 100), (3.8, 150), (0, 151)], 12, "wood", None, (0, 0, 0), color=PAL["bark"], grain=1,
             half=np.array([4, 75, 4]))
    nd.cyl((-75, 130, 0), 2.8, 150, "wood", kit.rotZ(-90), 10, 0.4, color=PAL["bark"] * 1.05, grain=1)
    nd.lathe([(0, 0), (16.5, 0), (17.5, 1.5), (17.8, 4.0), (17.0, 6.6), (15.0, 7.4), (0, 7.4)], 20, "straw", None, (0, 0, 0))
    for k in range(3):
        nd.cyl((0, 1.6 + k * 2.2, 0), 17.9, 0.5, "wood", None, 20, 0.0, color=PAL["leather"])
    return nd


def body():
    nd = kit.Node("Body")

    def coat(p):
        torso = sdf.rbox(p, (0, 112, 0), (24, 28, 11), 7.0)
        hem = sdf.cap(p, (0, 90, 0), (0, 72, 0), 14.0, 21.0)
        hem = sdf.smax(hem, -(p[:, 1] - 70.0), 2.0)
        d = sdf.smin(torso, hem, 8.0)
        for sx in (-1, 1):
            sl = sdf.cap(p, (sx * 18, 132, 0), (sx * 64, 129, 1.5), 9.0, 7.5)
            d = sdf.smin(d, sl, 6.0)
        # split skirt: a soft notch at the front hem
        notch = sdf.cap(p, (0, 70, -14), (0, 86, -12), 2.4)
        return sdf.smax(d, -notch, 1.5)
    organic(nd, coat, (-76, 60, -18), (76, 146, 18), 1.0, 6500, "coat")
    rng = np.random.default_rng(5)
    for sx in (-1, 1):
        for k in range(6):
            a = 2 * math.pi * k / 6
            c = (sx * 70 + sx * rng.uniform(0, 3), 129 + math.sin(a) * 5, 1.5 + math.cos(a) * 5)
            nd.hullp(kit.lumpy((0, 0, 0), (5.5, 1.6, 1.6), 20, seed=k + (10 if sx > 0 else 0)), "straw", kit.rotZ(sx * rng.uniform(-25, 25)), c)
    for k in range(9):
        a = 2 * math.pi * k / 9
        c = (math.sin(a) * 9, 141.5 + rng.uniform(-1, 1), math.cos(a) * 9)
        nd.hullp(kit.lumpy((0, 0, 0), (2.0, 4.5, 2.0), 20, seed=30 + k), "straw", kit.rotX(math.degrees(math.cos(a)) * 0.4) @ kit.rotZ(-math.degrees(math.sin(a)) * 0.4), c)
    for k in range(7):
        x = -18 + k * 6
        nd.hullp(kit.lumpy((0, 0, 0), (2.2, 4.0, 2.0), 20, seed=50 + k), "straw", None, (x, 69.5, rng.uniform(-6, 6)))
    for k in range(4):
        nd.lathe([(0, 0), (1.6, 0), (1.6, 0.6), (0, 0.9)], 10, "metal", kit.rotX(-90), (0, 128 - k * 12, -11.6), color=PAL["brass"])
    return nd


def head():
    nd = kit.Node("Head")
    cy = 164.0
    prof = [(0, cy - 21.5)] + [(21.5 * math.sin(t) * (1 + 0.05 * math.sin(3 * t)), cy - 21.5 * math.cos(t)) for t in np.linspace(0.12, math.pi - 0.15, 14)] + [(0, cy + 21.0)]
    nd.lathe(prof, 24, "sack", None, (0, 0, 0), cy=cy, angle=70)
    nd.lathe([(0, 141), (9, 141), (12.5, 143.0), (11.0, 145.0), (13.0, 147.0), (9.5, 148.5), (0, 148.5)], 16, "straw", None, (0, 0, 0))
    nd.cyl((0, 144.6, 0), 13.2, 1.6, "wood", None, 18, 0.2, color=PAL["leather"])
    for sx in (-1, 1):
        R = kit.rotX(-90) @ kit.rotY(0)
        c = (sx * 8.0, cy + 5.5, -19.3 + abs(sx) * 0.0)
        nd.lathe([(0, 0), (3.6, 0), (4.0, 0.6), (3.8, 1.4), (0, 1.5)], 16, "metal", R, c, color=PAL["ink"] * 1.2)
    nd.ball((0, cy - 1.0, -21.3), 2.8, "flat", seg=10, rings=6, color=PAL["toast"])
    return nd


def hat():
    nd = kit.Node("Hat")
    R = kit.rotX(-7)
    t = np.array([0, 182.0, 0.5])
    brim = []
    for a in np.linspace(0, 2 * math.pi, 1, endpoint=False):
        pass
    prof = [(0, 0), (16, 0.2), (30, -0.6), (36, -2.2), (36.4, -1.2), (30, 0.6), (17, 1.8), (0, 1.8)]
    nd.lathe(prof, 32, "felt", R, t)
    nd.lathe([(0, 1.0), (16.5, 1.0), (16.0, 8.0), (14.5, 16.5), (10.0, 20.0), (4.0, 19.0), (0, 18.0)], 24, "felt", R, t, band=(184.5, 189.0))
    nd.lathe([(16.4, 1.2), (17.1, 1.2), (17.0, 6.0), (16.3, 6.0), (16.4, 1.2)], 24, "felt", R, t, band=(0, 1e9))
    nd.hullp(kit.lumpy((0, 0, 0), (4, 2.2, 3), 18, seed=7), "flat", R, t + np.array([12, 5, -12]), color=PAL["cheese"])
    return nd


def pocket():
    nd = kit.Node("Pocket")
    nd.box((-12, 104, -12.2), (7.2, 6.2, 0.6), "wood", None, 0.4, color=PAL["leather"], grain=1)
    nd.box((-12, 109.5, -12.9), (7.6, 1.2, 0.5), "wood", None, 0.3, color=PAL["leather"] * 0.9, grain=0)
    nd.lathe([(0, 0), (2.2, 0), (2.4, 0.6), (2.0, 1.1), (0, 1.2)], 16, "metal", kit.rotX(-90), (-12, 109.2, -13.3), color=PAL["brass"])
    return nd


BUILD = {"Post": (post, 1024), "Body": (body, 2048), "Head": (head, 1024), "Hat": (hat, 1024), "Pocket": (pocket, 256)}


def main():
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    nodes = []
    for n, (fn, res) in BUILD.items():
        node = fn()
        nd = kit.bake(node, res, ground=0.0, maxd=12.0, rays=8, wobble=0.0)
        with open(os.path.join(OUT, "nodes", n + ".pkl"), "wb") as fh:
            pickle.dump(nd, fh)
        nodes.append(nd)
        print(n, node.tris(), "tris", flush=True)
    tris = kit.export(nodes, os.path.join(OUT, "scarecrow.glb"))
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(OUT, "scarecrow.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print(f"scarecrow.glb: {tris} tris, {os.path.getsize(os.path.join(OUT, 'scarecrow.glb')) / 1e6:.1f} MB")
    if "--no-render" not in sys.argv:
        ns = [preview.inst(nd) for nd in nodes] + [preview.ground_disc(160, n=40)]
        from PIL import Image
        a = preview.render(ns, (-150, 140, -260), (0, 110, 0), 800, 900, 50, shadow_center=(0, 100, 0), shadow_ext=150)
        b = preview.render(ns, (-30, 175, -70), (0, 160, 0), 800, 900, 50, shadow_center=(0, 100, 0), shadow_ext=150)
        im = Image.new("RGB", (1600, 900))
        im.paste(a, (0, 0))
        im.paste(b, (800, 0))
        im.save(os.path.join(HERE, "preview.png"))


if __name__ == "__main__":
    main()
