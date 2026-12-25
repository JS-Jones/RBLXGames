#!/usr/bin/env python3
"""Postie gear + goods crates (game 006, "Gear" pack). Owner: world-builder.

Nodes (one GLB, one upload; Luau data in src/shared/Models/Scenery.luau, block GEAR):
  Cap        PostBlue peaked postie cap with a CoinGold envelope badge. Authored in the pigeon's HAT frame
             (004 HatAttach: CFrame.new(0, 4.38, -1.47) * Angles(23 deg, 0, 0)); origin = HAT.
  Satchel    Leather satchel (flap, brass buckle, stitching) + strap across the chest. Pigeon model space.
  Tube       brass leg tube with two rings, axis along +X, centred at the origin (replaces the Cylinder part).
  TubeCap    the round tube cap, centred at the origin (untextured: Color = Brass / SealRed set in code).
  Crate<Good>  1.6 x 1.2 x 1.6 crates, one per good: framed planks in the good's tint, its glyph on all 4 sides.

    python3 games/006-coo-and-carry/assets/gear/build.py          # build, export out/gear.glb, previews
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "wb"))
import kit  # noqa: E402
from kit import sdf, rgb, Shape  # noqa: E402

OUT = os.path.join(HERE, "out")
REN = os.path.abspath(os.path.join(HERE, "..", "..", "reviews", "renders"))

POSTBLUE, POSTDARK = rgb(52, 96, 200), rgb(34, 62, 140)
GOLD, CREAM, INK = rgb(255, 196, 40), rgb(250, 240, 218), rgb(44, 36, 60)
LEATHER, BARK, BRASS = rgb(150, 96, 58), rgb(108, 76, 52), rgb(210, 162, 60)
SEAL = rgb(220, 38, 56)
WOOD = rgb(196, 142, 88)

GOODS = {  # crate tint, icon, icon light (Theme.Goods)
    "Crusts": (rgb(232, 168, 92), rgb(200, 122, 52), rgb(244, 210, 150)),
    "Seeds": (rgb(200, 176, 124), rgb(216, 192, 140), rgb(110, 190, 70)),
    "Fish": (rgb(110, 168, 220), rgb(140, 184, 224), rgb(230, 240, 250)),
    "Teacups": (rgb(244, 160, 196), rgb(255, 255, 255), rgb(246, 110, 170)),
    "Cheese": (rgb(255, 210, 80), rgb(255, 210, 80), rgb(224, 168, 44)),
}


# ---------------------------------------------------------------- cap (HAT-local frame)
def cap_shape():
    s = Shape()
    s.add(lambda p: sdf.ell(p, (0, 0.28, 0.05), (1.02, 0.55, 1.05)), POSTBLUE)                    # crown dome
    s.add(lambda p: sdf.cyl(p, (0, -0.02, 0.05), (0, 0.2, 0.05), 1.02) - 0.03, POSTDARK, k=0.04)  # band
    s.add(lambda p: sdf.ell(p, (0, 0.0, -1.0), (0.82, 0.09, 0.55)), POSTDARK, k=0.05)            # visor
    s.add(lambda p: sdf.ell(p, (0, 0.38, -0.92), (0.26, 0.2, 0.08)), GOLD, k=0.03)               # badge
    s.add(lambda p: sdf.sph(p, (0, 0.82, 0.05), 0.13), POSTDARK, k=0.05)                          # button
    return s


def cap_paint(s):
    def fn(p, n, m):
        col, a = s.paint(p, n, m, 0.45, 0.03)
        x, y = p[:, 0], p[:, 1] - 0.38
        env = (np.abs(p[:, 2] + 0.98) < 0.12) & (np.abs(x) < 0.15) & (np.abs(y) < 0.1)
        edge = env & ((np.abs(np.abs(x) - 0.15) < 0.025) | (np.abs(np.abs(y) - 0.1) < 0.025) | (np.abs(y - (0.1 - np.abs(x) * 0.7)) < 0.025))
        col[edge] = INK
        ang = np.arctan2(p[:, 0], p[:, 2] - 0.05)
        seam = (p[:, 1] > 0.25) & (np.abs(((ang / (2 * np.pi) * 6) % 1) - 0.5) > 0.47)
        col[seam] = col[seam] * 0.8
        return col, a
    return fn


# ---------------------------------------------------------------- satchel (pigeon model space)
def pigeon_body():
    """004's pigeon body SDF (read-only import of games/004 .../pigeon/build.py) so the strap hugs the real body."""
    import importlib.util
    src = os.path.join(HERE, "..", "..", "..", "004-bird-brain-heist", "assets", "pigeon", "build.py")
    spec = importlib.util.spec_from_file_location("pigeon004", src)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return lambda p: np.minimum(mod.body_sdf(p), mod.head_sdf(p))


def satchel_shape():
    s = Shape()
    s.add(lambda p: sdf.rbox(p, (0, 3.42, 0.55), (0.92, 0.48, 0.82), 0.22), LEATHER)
    s.add(lambda p: sdf.rbox(p, (0, 3.74, 0.47), (0.96, 0.14, 0.86), 0.1), LEATHER * 0.82, k=0.04)
    s.add(lambda p: sdf.rbox(p, (0, 3.55, -0.22), (0.7, 0.3, 0.08), 0.06), LEATHER * 0.82, k=0.04)
    s.add(lambda p: sdf.rbox(p, (0, 3.4, -0.32), (0.16, 0.13, 0.05), 0.03), BRASS, k=0.01)
    # strap: a band that hugs the pigeon's body (shell of 004's body SDF) along a sash plane, shoulder to hip
    body = pigeon_body()
    p1, p2, p3 = np.array([0.95, 3.4, 0.5]), np.array([-0.25, 1.85, -1.9]), np.array([-1.25, 2.3, 0.4])
    nn = np.cross(p2 - p1, p3 - p1)
    nn = (nn / np.linalg.norm(nn)).astype(np.float32)

    def strap(p):
        plane = np.abs((p - p1.astype(np.float32)) @ nn) - 0.2
        shell = np.abs(body(p) - 0.09) - 0.07
        keep = 1.35 - p[:, 1]
        return np.maximum(np.maximum(plane, shell), keep)
    s.add(strap, BARK, k=0.05)
    return s


def satchel_paint(s):
    def fn(p, n, m):
        col, a = s.paint(p, n, m, 0.5, 0.06)
        fl = (np.abs(p[:, 1] - 3.62) < 0.03) & (np.abs(p[:, 0]) < 0.85) & ((np.floor(p[:, 0] * 14) % 2) == 0)
        col[fl] = CREAM * 0.9
        return col, a
    return fn


# ---------------------------------------------------------------- tube (axis +X) and cap
def tube_shape():
    s = Shape()
    s.add(lambda p: sdf.cyl(p, (-0.34, 0, 0), (0.34, 0, 0), 0.17) - 0.025, BRASS)
    for x in (-0.2, 0.2):
        s.add(lambda p, x=x: sdf.cyl(p, (x - 0.035, 0, 0), (x + 0.035, 0, 0), 0.205) - 0.012, BRASS * 0.78, k=0.015)
    return s


def tube_paint(s):
    def fn(p, n, m):
        col, a = s.paint(p, n, m, 0.4, 0.0)
        hi = np.clip((n[:, 1] - 0.55) * 4, 0, 1)
        col = col + (1 - col) * hi[:, None] * 0.55
        col = col * (0.8 + 0.2 * np.clip(n[:, 1] + 0.5, 0, 1))[:, None]
        return np.clip(col, 0, 1), a
    return fn


def tubecap_shape():
    s = Shape()
    s.add(lambda p: sdf.ell(p, (0, 0, 0), (0.2, 0.16, 0.2)), CREAM)
    s.add(lambda p: sdf.sph(p, (0, 0.16, 0), 0.07), CREAM, k=0.04)
    return s


# ---------------------------------------------------------------- crates
def glyph_img(good, size=160):
    _, ic, il = GOODS[good]
    c = lambda v: tuple(int(x * 255) for x in v)  # noqa: E731
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = size / 160

    def S(*v):
        return [x * s for x in v]
    ink = c(INK)
    d.ellipse(S(14, 14, 146, 146), fill=c(CREAM), outline=ink, width=int(7 * s))
    w = int(7 * s)
    if good == "Crusts":
        d.rounded_rectangle(S(36, 58, 124, 110), radius=int(26 * s), fill=c(ic), outline=ink, width=w)
        d.ellipse(S(34, 44, 126, 92), fill=c(ic), outline=ink, width=w)
        for x in (58, 80, 102):
            d.line(S(x - 7, 58, x + 7, 76), fill=c(il), width=int(7 * s))
    elif good == "Seeds":
        d.polygon(S(46, 64, 114, 64, 126, 128, 34, 128), fill=c(ic))
        d.line(S(46, 64, 114, 64, 126, 128, 34, 128, 46, 64), fill=ink, width=w)
        d.ellipse(S(58, 40, 102, 70), fill=c(ic), outline=ink, width=w)
        d.line(S(60, 66, 100, 66), fill=ink, width=w)
        for x, y in ((62, 98), (80, 108), (98, 96), (72, 86), (90, 84)):
            d.ellipse(S(x - 6, y - 4, x + 6, y + 4), fill=c(il))
    elif good == "Fish":
        d.polygon(S(104, 80, 138, 54, 138, 106), fill=c(ic))
        d.line(S(104, 80, 138, 54, 138, 106, 104, 80), fill=ink, width=w)
        d.ellipse(S(24, 52, 116, 108), fill=c(ic), outline=ink, width=w)
        d.ellipse(S(40, 68, 54, 82), fill=ink)
        d.arc(S(60, 58, 96, 102), 300, 60, fill=c(il), width=int(5 * s))
    elif good == "Teacups":
        d.ellipse(S(26, 108, 134, 130), fill=c(il), outline=ink, width=w)
        d.ellipse(S(102, 64, 132, 98), outline=ink, width=int(11 * s))
        d.ellipse(S(102, 64, 132, 98), outline=c(il), width=int(5 * s))
        d.chord(S(36, 30, 114, 118), 0, 180, fill=c(ic), outline=ink, width=w)
        d.line(S(38, 74, 112, 74), fill=ink, width=w)
        d.line(S(50, 90, 98, 90), fill=c(il), width=int(6 * s))
    elif good == "Cheese":
        d.polygon(S(26, 116, 134, 116, 134, 66, 26, 96), fill=c(ic))
        d.polygon(S(26, 96, 134, 66, 108, 40), fill=c(il))
        d.line(S(26, 116, 134, 116, 134, 66, 26, 96, 26, 116), fill=ink, width=w)
        d.line(S(26, 96, 108, 40, 134, 66), fill=ink, width=w)
        for x, y, r in ((60, 104, 8), (96, 96, 10), (118, 106, 6)):
            d.ellipse(S(x - r, y - r, x + r, y + r), fill=c(il))
    return np.asarray(im).astype(np.float64) / 255


def crate_shape(tint):
    frame_c = tint * 0.62 + BARK * 0.38
    s = Shape()
    s.add(lambda p: sdf.rbox(p, (0, 0, 0), (0.8, 0.6, 0.8), 0.07), frame_c)
    for ax, sg in ((0, 1), (0, -1), (2, 1), (2, -1)):
        c = [0, 0, 0]
        c[ax] = sg * 0.8
        b = [0.62, 0.44, 0.62]
        b[ax] = 0.05
        s.add(lambda p, c=tuple(c), b=tuple(b): sdf.rbox(p, c, b, 0.02), tint, cut=True)
    s.add(lambda p: sdf.rbox(p, (0, 0.6, 0), (0.62, 0.05, 0.62), 0.02), tint, cut=True)
    return s


def crate_paint(s, good):
    tint = GOODS[good][0]
    frame_c = WOOD * 0.72 + tint * 0.12
    g = glyph_img(good)
    gh = g.shape[0]

    def fn(p, n, m):
        p = p.astype(np.float64)
        col = np.tile(tint, (len(p), 1))
        side = np.argmax(np.abs(n), 1)
        u = np.where(side == 0, p[:, 2], p[:, 0])
        v = np.where(side == 1, p[:, 2], p[:, 1])
        hu = 0.8
        hv = np.where(side == 1, 0.8, 0.6)
        inner = (np.abs(u) < hu - 0.17) & (np.abs(v) < hv - 0.17)
        col[~inner] = frame_c
        # frame planks: long grain along each edge, darker end grain at the corners
        fg = sdf.fbm(np.stack([p[:, 0] * 4, p[:, 1] * 4, p[:, 2] * 4], 1).astype(np.float32), 0.35, 3, 11)
        col[~inner] = col[~inner] * (1 + 0.1 * fg[~inner])[:, None]
        coord = np.where(side == 1, p[:, 0], p[:, 1])
        groove = inner & (np.abs(((coord + 0.6) / 0.29) % 1 - 0.5) > 0.44)
        col[groove] = col[groove] * 0.62
        grain = sdf.fbm(np.stack([p[:, 0] * 0.3, p[:, 1] * 6, p[:, 2] * 0.3], 1).astype(np.float32), 0.5, 3, 3)
        col = col * (1 + 0.07 * grain)[:, None]
        nail = (~inner) & (np.abs(np.abs(u) - (hu - 0.08)) < 0.035) & (np.abs(np.abs(v) - (hv - 0.08)) < 0.035)
        col[nail] = INK * 1.5
        sidef = side != 1
        if sidef.any():
            sgn = np.where(side == 0, np.sign(p[:, 0]), -np.sign(p[:, 2]))
            gu = np.where(side == 0, -p[:, 2] * sgn, p[:, 0] * -sgn)
            gx = ((gu / 0.5) * 0.5 + 0.5) * gh
            gy = ((-p[:, 1] / 0.5) * 0.5 + 0.5) * gh
            ok = sidef & (gx >= 0) & (gx < gh) & (gy >= 0) & (gy < gh)
            xi, yi = gx[ok].astype(int), gy[ok].astype(int)
            gc = g[yi, xi]
            col[ok] = col[ok] * (1 - gc[:, 3:4]) + gc[:, :3] * gc[:, 3:4]
        occ = kit.M_ao(s.sdf, p, n)
        col = col * (1 - (1 - occ) * 0.5)[:, None]
        col = col * (0.9 + 0.12 * np.clip(n[:, 1], -1, 1))[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))
    return fn


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(REN, exist_ok=True)
    nodes = []
    cs = cap_shape()
    nodes.append(kit.node("Cap", cs, (-1.1, -0.2, -1.6), (1.1, 1.0, 1.15), 0.025, 1400, 256, smooth=3, paint=cap_paint(cs)))
    ss = satchel_shape()
    nodes.append(kit.node("Satchel", ss, (-1.6, 1.2, -2.3), (1.6, 4.0, 1.6), 0.03, 1400, 256, smooth=3, paint=satchel_paint(ss)))
    ts = tube_shape()
    nodes.append(kit.node("Tube", ts, (-0.45, -0.3, -0.3), (0.45, 0.3, 0.3), 0.012, 300, 64, smooth=2, paint=tube_paint(ts)))
    nodes.append(kit.plain("TubeCap", tubecap_shape(), (-0.3, -0.25, -0.3), (0.3, 0.3, 0.3), 0.012, 160, color=BRASS))
    for good in GOODS:
        s = crate_shape(GOODS[good][0])
        nodes.append(kit.node("Crate" + good, s, (-0.9, -0.7, -0.9), (0.9, 0.7, 0.9), 0.02, 300, 512, smooth=1, paint=crate_paint(s, good), padding=12))
    tris = kit.export(nodes, os.path.join(OUT, "gear.glb"))
    info = kit.bbox(nodes)
    kit.save_json(info, os.path.join(OUT, "bbox.json"))
    print(f"gear.glb: {tris} tris", {k: v['tris'] for k, v in info.items()})
    print(kit.luau(info))
    previews(nodes)


def previews(nodes):
    """postie_v2.png: the 004 pigeon (game 004's cached nodes, read only) wearing the gear + a crate stack."""
    import pickle
    by = {nd["name"]: nd for nd in nodes}
    pig = []
    pdir = os.path.join(HERE, "..", "wb", "cache", "pigeon")   # assets/wb/pigeon_cache.py
    for n in ("Body", "Head", "WingL", "WingR", "Tail"):
        fp = os.path.join(pdir, n + ".pkl")
        if os.path.exists(fp):
            with open(fp, "rb") as fh:
                pig.append(pickle.load(fh))
    if not pig:
        print("  (004 pigeon node cache missing: the preview shows the gear alone)")
    R = kit.sdf.rot((1, 0, 0), 23).astype(np.float64)
    scene = list(pig)
    scene.append(kit.moved(by["Cap"], (0, 4.38, -1.47), R))
    scene.append(by["Satchel"])
    for i, pos in enumerate(((0.95, 0.95, 0.05), (-0.95, 0.95, 0.05))):
        Rz = kit.sdf.rot((0, 0, 1), 90).astype(np.float64)
        scene.append(kit.moved(by["Tube"], pos, Rz, name=f"Tube{i}"))
        scene.append(kit.moved(by["TubeCap"], (pos[0], 1.36, pos[2]), None, name=f"TubeCap{i}"))
    colors = {"TubeCap0": SEAL, "TubeCap1": BRASS}
    y = 3.95 + 0.6
    for i, g in enumerate(("Fish", "Crusts", "Teacups", "Cheese")):
        Ry = kit.sdf.rot((0, 1, 0), (i * 17) % 40 - 15).astype(np.float64)
        scene.append(kit.moved(by["Crate" + g], (0.05 * (i % 2), y + i * 1.2, 0.55), Ry, name=f"C{i}"))
    tiles = []
    for eye, tgt, lab in (((-9, 7.5, -10), (0, 4.0, 0.2), "postie: iso"), ((3, 5.0, -10.5), (0, 4.2, 0), "front 3/4"),
                          ((-11, 4.2, 1.5), (0, 4.4, 0.3), "side")):
        im = kit.shot(scene, eye, tgt, 700, 600, 40, lab, colors=colors)
        tiles.append(kit.M.with_inset(im, 64, 3))
    crates = [kit.moved(by["Crate" + g], ((i - 2) * 2.0, 0.6, 0), name="K" + g) for i, g in enumerate(GOODS)]
    tiles.append(kit.shot(crates, (-3.5, 4.0, -7.5), (0, 0.5, 0), 700, 600, 50, "crates (about 300 tris each)"))
    kit.sheet(tiles, 2, os.path.join(REN, "postie_v2.png"))
    print("preview -> reviews/renders/postie_v2.png")


if __name__ == "__main__":
    main()
