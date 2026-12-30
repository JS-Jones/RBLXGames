#!/usr/bin/env python3
"""The cake (game 008): a gorgeous small whole cake and its splat. Owner: world-builder.

Hard-surface, exact geometry (assets/hs.py): a smooth frosted round cake with a rounded top edge, a glossy glaze
whose drips run down the side to rounded tips, eight piped star-tip rosettes twisting up to a point, a piped bead
border at the base, a big strawberry on top with four smaller ones, and the splat: a blobby frosting puddle with
sponge crumbs, fallen rosettes and a toppled strawberry.

Flavour colours come from MeshPart.Color (texture alpha): Body + Glaze + SplatBody take Theme.Cake.Kinds[k].Frosting
/ Drip, SplatCrumbs takes .Sponge; Cream and Fruit are fixed.
FRAME (CAKE frame): origin = the centre of the base on the table, +Y up, studs.
Nodes: Body, Glaze, Cream, Fruit, Glow (whole) and SplatBody, SplatCrumbs, SplatCream, SplatFruit (splat).

    python3 games/008-fork-duel/assets/cake/build.py [--cached]
"""
import os
import pickle
import sys

import numpy as np
from shapely.geometry import Polygon

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import common as C  # noqa: E402
import hs  # noqa: E402

R, H = 1.2, 1.0          # body radius and height
TOPR = 0.16              # rounded top edge radius
GLAZE = 0.03
CREAM = C.rgb(255, 250, 242)
BERRY = C.rgb(222, 30, 62)
LEAF = C.rgb(70, 168, 70)
SEED = C.rgb(255, 226, 120)
FROST_DEFAULT = C.T["Frosting"]


# ---------------------------------------------------------------- body
def body_profile(n_edge=10):
    prof = [(0.0, 0.0), (R - 0.03, 0.0), (R, 0.03)]
    prof.append((R, H - TOPR))
    for a in np.linspace(0, np.pi / 2, n_edge)[1:]:
        prof.append((R - TOPR + TOPR * np.cos(a), H - TOPR + TOPR * np.sin(a)))
    prof += [(R * 0.5, H), (0.0, H)]
    return prof


def body_part():
    return hs.yup(hs.lathe([(r, z) for r, z in body_profile()], 96, crease=None))


def outer_path():
    """The body's outer profile from the top centre down to the base: arrays r(s), y(s), s (arclength)."""
    pts = [(0.0, H)] + [(R * t, H) for t in np.linspace(0.05, (R - TOPR) / R, 14)]
    for a in np.linspace(np.pi / 2, 0, 14)[1:]:
        pts.append((R - TOPR + TOPR * np.cos(a), H - TOPR + TOPR * np.sin(a)))
    pts += [(R, y) for y in np.linspace(H - TOPR - 0.02, 0.05, 20)]
    pts = np.array(pts)
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
    return pts[:, 0], pts[:, 1], d


def drips(u):
    rng = np.random.default_rng(8)
    n = 16
    centres = (np.arange(n) + rng.uniform(-0.25, 0.25, n)) / n
    lens = rng.uniform(0.1, 0.5, n)
    w = 0.026
    out = np.full_like(u, 0.06)
    for c, ln in zip(centres, lens):
        du = np.abs(((u - c + 0.5) % 1) - 0.5)
        bump = np.sqrt(np.clip(1 - (du / w) ** 2, 0, 1))
        # soften the drip's shoulders into the glaze edge
        out = np.maximum(out, 0.06 + ln * bump ** 0.6)
    return out


def glaze_part():
    rr, yy, ss = outer_path()
    s_edge = ss[np.argmin(np.abs(yy - (H - TOPR)) + (rr < R - 0.01) * 9)]

    def fn(U, Vv):
        s_end = s_edge + drips(U)
        s = s_end * np.minimum(Vv / 0.9, 1) + 0.035 * np.clip((Vv - 0.9) / 0.1, 0, 1)
        lip = np.clip((Vv - 0.9) / 0.1, 0, 1)
        off = GLAZE * (1 + 0.5 * lip) * np.sqrt(np.clip(1 - lip ** 2, 0, 1)) + 0.002
        r = np.interp(s, ss, rr)
        y = np.interp(s, ss, yy)
        # outward normal of the profile at s
        dr = np.interp(s + 0.01, ss, rr) - np.interp(s - 0.01, ss, rr)
        dy = np.interp(s + 0.01, ss, yy) - np.interp(s - 0.01, ss, yy)
        ln = np.maximum(np.hypot(dr, dy), 1e-9)
        nr, ny = -dy / ln, dr / ln
        r2 = r + nr * off
        y2 = y + ny * off
        a = U * 2 * np.pi
        return np.stack([r2 * np.cos(a), y2, r2 * np.sin(a)], -1)
    return hs.grid_surface(fn, 160, 26, wrap_u=True)


# ---------------------------------------------------------------- cream: rosettes and bead border
def rosette(h=0.34, r=0.17, k=8, twist=2.6):
    secs = []
    for t in np.linspace(0, 1, 11):
        rad = r * (np.sqrt(np.clip(1 - t ** 1.7, 0, 1)) * (0.75 + 0.25 * (1 - t))) + 0.004
        ph = twist * t
        flute = (lambda ph_: (lambda th: 1 - 0.28 * (0.5 - 0.5 * np.cos(k * (th + ph_)))))(ph)
        secs.append((h * t, rad, rad, flute))
    return hs.yup(hs.loft(secs, 32, cap0=True, cap1=False, crease=None))


def bead_border(radius, y, n_beads=30, rt=0.075):
    def fn(U, Vv):
        a = U * 2 * np.pi
        bead = rt * (0.55 + 0.45 * np.abs(np.sin(n_beads * np.pi * U)) ** 0.7)
        b = Vv * 2 * np.pi
        r = radius + bead * np.cos(b)
        yy = y + bead * 0.85 * np.sin(b)
        return np.stack([r * np.cos(a), yy, r * np.sin(a)], -1)
    return hs.grid_surface(fn, 180, 9, wrap_u=True)


def cream_part():
    parts = [bead_border(R + 0.02, 0.07)]
    for i in range(8):
        a = i * np.pi / 4 + np.pi / 8
        p = rosette()
        parts.append(hs.transform(p, C.rot((0, 1, 0), np.degrees(-a)), (np.cos(a) * 0.86, H + GLAZE - 0.01, np.sin(a) * 0.86)))
    return hs.merge(parts)


# ---------------------------------------------------------------- strawberries
def berry(scale=1.0):
    prof = []
    for t in np.linspace(0, 1, 12):
        z = 0.46 * t
        r = 0.2 * np.sin(np.pi * (0.12 + 0.88 * (1 - t) ** 0.9)) ** 0.75 * (1 - 0.15 * t)
        prof.append((max(r, 0.0), z))
    prof[0] = (0.13, 0.0)
    prof.append((0.0, 0.47))
    b = hs.lathe(prof, 28, crease=None, mat=1)
    leaf = hs.loft([(0.0, 0.26, 0.26, hs.ring_shape("flute", 6, 0.7)), (-0.035, 0.24, 0.24, hs.ring_shape("flute", 6, 0.75))],
                   30, crease=None, mat=2)
    stem = hs.lathe([(0.03, -0.03), (0.03, -0.12), (0.0, -0.13)], 12, crease=None, mat=2)
    # tip up: berry along +z from 0 to 0.47, leaves below (z < 0); stand it along +Y with the leaves at the bottom
    return hs.transform(hs.yup(hs.merge([b, leaf, stem])), None, (0, 0, 0), scale)


def fruit_part():
    parts = [hs.transform(berry(1.2), None, (0, H + GLAZE - 0.1, 0))]
    for i in range(4):
        a = i * np.pi / 2
        tilt = C.rot((np.sin(a), 0, -np.cos(a)), -35)
        parts.append(hs.transform(berry(0.62), tilt, (np.cos(a) * 0.5, H + GLAZE - 0.06, np.sin(a) * 0.5)))
    return hs.merge(parts)


# ---------------------------------------------------------------- splat
def splat_outline(scale=2.3):
    a = np.linspace(0, 2 * np.pi, 240, endpoint=False)
    r = scale * (1 + 0.12 * np.sin(3 * a + 0.4) + 0.08 * np.sin(5 * a + 1.1) + 0.05 * np.sin(9 * a + 2.0))
    r *= np.where(np.abs(((a - 0.6 + np.pi) % (2 * np.pi)) - np.pi) < 0.25, 1.22, 1)
    return Polygon(np.stack([r * np.cos(a), r * np.sin(a)], 1)).buffer(0.08).buffer(-0.08)


def splat_body():
    p = hs.plate(splat_outline(), lambda x, z: 0.075 + 0.02 * np.sin(x * 2.1) * np.cos(z * 1.7),
                 lambda x, z: np.full_like(x, 0.07), lambda x, z: np.full_like(x, 0.2), edge=0.08, grid=0.22,
                 rings=(0, 0.01, 0.03, 0.06, 0.1, 0.15))
    # plate() authors (x, y, z) with the outline in x / z: already Y up
    return p


def crumb(size, seed):
    rng = np.random.default_rng(seed)
    sq = hs.ring_shape("facet", 4, 0.35)
    h = size * rng.uniform(0.7, 1.1)
    secs = [(0.0, size * 0.9, size * 0.75, sq), (0.02, size, size * 0.85, sq), (h - 0.03, size * 0.95, size * 0.8, sq),
            (h, size * 0.8, size * 0.66, sq)]
    return hs.yup(hs.loft(secs, 32, crease=None))


def splat_parts():
    rng = np.random.default_rng(4)
    crumbs = []
    for i in range(9):
        a = rng.uniform(0, 2 * np.pi)
        d = rng.uniform(0.3, 1.9)
        c = crumb(rng.uniform(0.12, 0.26), i)
        crumbs.append(hs.transform(c, C.rot((0, 1, 0), rng.uniform(0, 360)) @ C.rot((1, 0, 0), rng.uniform(-25, 25)),
                                   (np.cos(a) * d, 0.1, np.sin(a) * d)))
    creams = []
    for i, (x, z, s) in enumerate([(0.7, -0.5, 1.0), (-0.9, 0.3, 0.85), (0.2, 1.1, 0.75), (-0.3, -1.2, 0.9)]):
        creams.append(hs.transform(rosette(), C.rot((0, 0, 1), 12 * (i - 1.5)), (x, 0.1, z), s))
    fr = hs.transform(berry(1.3), C.rot((0, 0, 1), 78) @ C.rot((0, 1, 0), 30), (-0.4, 0.33, -0.3))
    return hs.merge(crumbs), hs.merge(creams), fr


def glow_part():
    return hs.yup(hs.lathe([(1.45, 0.0), (1.75, 0.0), (1.75, 0.02), (1.45, 0.02)], 96, crease=30))


# ---------------------------------------------------------------- paint
def frost_paint(p, n, m):
    side = np.clip(1 - np.abs(n[:, 1]), 0, 1)
    k = 1.0 - 0.015 * side * (0.5 + 0.5 * np.sin(p[:, 1] * 38)) + 0.03 * np.clip(n[:, 1], 0, 1)
    return k


def glaze_paint(p, n, m):
    return 1.0 + 0.04 * np.clip(n[:, 1], 0, 1)


def cream_paint(p, n, m):
    c = np.tile(CREAM, (len(p), 1)) * (0.93 + 0.07 * np.clip(n[:, 1] * 0.5 + 0.5, 0, 1))[:, None]
    return np.clip(c, 0, 1), np.ones(len(p))


def fruit_paint(p, n, m):
    c = np.where((m == 2)[:, None], LEAF, BERRY) * np.ones((len(p), 3))
    # seeds: a jittered lattice on the berry skin
    q = p * 26
    fr = q - np.round(q)
    seed = (np.linalg.norm(fr, axis=1) < 0.16) & (m == 1)
    c[seed] = SEED
    c = c * (0.85 + 0.15 * np.clip(n[:, 1] * 0.5 + 0.5, 0, 1))[:, None]
    return np.clip(c, 0, 1), np.ones(len(p))


def crumb_paint(p, n, m):
    # tinted by Sponge: darker crust on the top faces
    return 1.0 - 0.18 * np.clip(n[:, 1], 0, 1) ** 2


def glow_paint(p, n, m):
    return np.ones((len(p), 3)), np.ones(len(p))


GLOSS = dict(metal=0.0001, rough=0.16)


def build():
    sc, scr, sf = splat_parts()
    return [
        C.part_node("Body", body_part(), 256, C.tinted(frost_paint)),
        C.part_node("Glaze", glaze_part(), 512, C.tinted(glaze_paint), **GLOSS),
        C.part_node("Cream", cream_part(), 512, cream_paint),
        C.part_node("Fruit", fruit_part(), 512, fruit_paint, **GLOSS),
        C.part_node("Glow", glow_part(), 32, glow_paint),
        C.part_node("SplatBody", splat_body(), 256, C.tinted(glaze_paint), **GLOSS),
        C.part_node("SplatCrumbs", sc, 256, C.tinted(crumb_paint)),
        C.part_node("SplatCream", scr, 256, cream_paint),
        C.part_node("SplatFruit", sf, 256, fruit_paint, **GLOSS),
    ]


def main():
    cache = os.path.join(C.OUT, "cake_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "cake", extra={"Radius": R, "Height": H})
    preview(nodes)


def preview(nodes):
    by = {nd["name"]: nd for nd in nodes}
    kinds = {"Strawberry": (C.T["Frosting"], C.rgb(214, 40, 90), C.T["Sponge"]),
             "Choc": (C.rgb(150, 92, 66), C.rgb(86, 48, 36), C.T["Choc"]),
             "Lemon": (C.T["Lemon"], C.rgb(255, 210, 60), C.T["Sponge"])}
    tiles = []
    plate = C.box("_table", (0, -0.3, 0), (14, 0.6, 14), C.T["Cream"], rough=0.9)
    for i, (k, (fro, drip, sponge)) in enumerate(kinds.items()):
        sc = [C.inst(by["Body"], tint=fro), C.inst(by["Glaze"], tint=drip), C.inst(by["Cream"]), C.inst(by["Fruit"]), plate]
        eye = (3.2, 2.7, -3.6) if i == 0 else (2.6, 3.4, -3.0)
        im = C.render(sc, eye, (0, 0.75, 0), 700, 520, 40, shadow_ext=4, ss=2)
        tiles.append(C.label(im, f"Cake: {k}"))
    fro, drip, sponge = kinds["Strawberry"]
    sp = [C.inst(by["SplatBody"], tint=drip), C.inst(by["SplatCrumbs"], tint=sponge), C.inst(by["SplatCream"]),
          C.inst(by["SplatFruit"]), plate]
    tiles.append(C.label(C.render(sp, (3.5, 4.5, -4.2), (0, 0.1, 0), 700, 520, 45, shadow_ext=5, ss=2), "Splat"))
    C.sheet(tiles, 2, os.path.join(C.REN, "cake.png"))
    print("-> reviews/renders/cake.png")


if __name__ == "__main__":
    main()
