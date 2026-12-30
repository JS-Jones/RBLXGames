#!/usr/bin/env python3
"""The cakes (game 007): the prologue's four, the mouldy one, and tonight's cake. Owner: world-builder.

The simulation treats every cake as a flat pill (src/shared/Fork/Tuning.luau: two circles r 0.5 at x +-0.55), so
every cake is about 2.1 wide and 1.0 tall in the side view (frosting, cherry and candle may rise above it).
FRAME (the CAKE frame): origin = the base centre on the surface, +Y up, the camera at -Z. The sim's cake centre is
(0, 0.5, 0) here.

Nodes (one per kind; each carries its own frosting and cherry): Sponge, Choc, Roll, Cupcake, Mouldy, Tonight,
plus Flame (tonight's candle flame; the code makes it Neon) and Glow (a halo ring behind every cake; the code makes
it CakePink Neon, semi-transparent).

    python3 games/007-spud-gets-up/assets/cakes/build.py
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
PINK = T["CakePink"]
SPONGE = C.rgb(255, 228, 170)
CHOC = C.rgb(110, 66, 50)
ROLL = C.rgb(255, 236, 214)
CREAM = C.rgb(255, 250, 240)
JAM = C.rgb(214, 60, 96)
FUZZ = T["RotGrey"]
GREY_CHERRY = C.rgb(130, 136, 124)
LINER = C.rgb(206, 196, 240)
H = 0.78                      # sponge top
TIP = V(1.0, 0, 0)
SLICE_R, SLICE_HALF = 2.05, np.radians(21)
CHERRY = V(-0.42, H + 0.32, 0.05)


def slice2(x, z):
    """2D sector (top view) with its tip at +X pointing toward -X."""
    dx, dz = x - TIP[0], z - TIP[2]
    r = np.hypot(dx, dz)
    ang = np.abs(np.arctan2(dz, -dx))
    side = r * np.sin(np.maximum(ang - SLICE_HALF, 0)) * np.sign(ang - SLICE_HALF)
    side = np.where(ang > SLICE_HALF, r * np.sin(np.minimum(ang - SLICE_HALF, np.pi / 2)), -(r * np.sin(SLICE_HALF - ang)))
    return np.maximum(side, r - SLICE_R)


def slice_sdf(p, top=H, round_=0.06):
    x, y, z = p[:, 0].astype(np.float64), p[:, 1].astype(np.float64), p[:, 2].astype(np.float64)
    d2 = slice2(x, z) + round_
    dy = np.abs(y - top / 2) - top / 2 + round_
    out = np.hypot(np.maximum(d2, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(d2, dy), 0) - round_
    return out.astype(F32)


def frosting_sdf(p, top=H, th=0.16):
    """A puffy frosting cap on the slice: slightly larger than the slice, from top - 0.04 to top + th, with a few
    rounded drips down the back crust."""
    x, y, z = p[:, 0].astype(np.float64), p[:, 1].astype(np.float64), p[:, 2].astype(np.float64)
    d2 = slice2(x, z) - 0.03
    puff = 0.03 * np.sin(x * 9) * np.sin(z * 9)
    dy = np.abs(y - (top + th / 2 - 0.02)) - th / 2 - puff
    cap = np.hypot(np.maximum(d2 + 0.07, 0), np.maximum(dy + 0.07, 0)) + np.minimum(np.maximum(d2 + 0.07, dy + 0.07), 0) - 0.07
    out = cap.astype(F32)
    for a, ln in ((-14, 0.32), (-4, 0.22), (8, 0.4), (17, 0.18)):
        ang = np.radians(180 + a)
        q = TIP + V(np.cos(ang) * SLICE_R, 0, np.sin(ang) * SLICE_R) * 1.0
        top_pt = q + V(0, top, 0)
        drip = sdf.cap(p, top_pt, top_pt - V(0, ln, 0), 0.06, 0.075)
        out = sdf.smin(out, drip, 0.05)
    return out


def cherry_sdf(p, c=CHERRY):
    d = sdf.sph(p, c, 0.17)
    stem = sdf.cap(p, c + V(0, 0.12, 0), c + V(0.08, 0.36, 0.0), 0.022)
    return sdf.smin(d, stem, 0.02)


# ------------------------------------------------------------------ painters
def layered(base, cream=CREAM, jam=JAM, frost=PINK, cherry=PINK, top=H, extra=None):
    def paint(p, n, m):
        y = p[:, 1]
        col = np.tile(base, (len(p), 1))
        crumb = sdf.cellular(p.astype(F32), 0.05, 61).astype(np.float64)
        col = col * (0.9 + 0.12 * np.clip(crumb, 0, 1))[:, None]
        band1 = np.abs(y - top * 0.38) < 0.05
        col[band1] = cream
        jamb = np.abs(y - top * 0.38 + 0.015) < 0.02
        col[jamb] = jam
        band2 = np.abs(y - top * 0.9) < 0.04
        col[band2] = cream
        fr = frosting_sdf(p.astype(F32), top) < 0.02
        col[fr] = frost * (0.92 + 0.12 * np.clip(n[fr, 1], 0, 1))[:, None]
        ch = cherry_sdf(p.astype(F32)) < 0.02
        col[ch] = cherry
        stem = ch & (p[:, 1] > CHERRY[1] + 0.13)
        col[stem] = T["LeafGreen"] * 0.7
        hl = ch & (n[:, 1] > 0.5) & (n[:, 0] > 0.2)
        col[hl] = col[hl] * 0.4 + 0.6
        if extra is not None:
            col = extra(p, n, col)
        occ = C.ao_sdf(lambda q: np.minimum(np.minimum(slice_sdf(q, top), frosting_sdf(q, top)), cherry_sdf(q)), p, n,
                       (0.03, 0.08, 0.16))
        col = col * (1 - (1 - occ) * 0.4)[:, None] * (0.9 + 0.12 * np.clip(n[:, 1], -1, 1))[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))
    return paint


def cake_fn(top=H):
    return lambda p: np.minimum(np.minimum(slice_sdf(p, top), frosting_sdf(p, top)), cherry_sdf(p))


def drizzle(p, n, col):
    # pink zigzag drizzle over the chocolate top and down the crust
    z = p[:, 2]
    x = p[:, 0]
    zig = np.abs(z - 0.25 * np.sin(x * 7)) < 0.06
    on = zig & (p[:, 1] > H + 0.02) & (cherry_sdf(p.astype(F32)) > 0.02)
    col[on] = PINK
    return col


def roll_parts():
    ax = V(np.cos(np.radians(-32)), 0, np.sin(np.radians(-32)))   # turned so the spiral end faces the camera
    c = V(0, 0.5, 0)
    a, b = c - ax * 0.95, c + ax * 0.95
    return ax, c, a, b


def roll_sdf(p):
    ax, c, a, b = roll_parts()
    body = sdf.cyl(p, a + ax * 0.06, b - ax * 0.06, 0.44) - 0.06
    rosette = sdf.sph(p, c + V(0, 0.55, 0), 0.2) - 0.03 * np.sin(np.arctan2(p[:, 2] - c[2], p[:, 0] - c[0]) * 8)
    cher = cherry_sdf(p, c + V(0.0, 0.83, 0.0))
    return np.minimum(np.minimum(body, rosette.astype(F32)), cher)


def roll_paint(p, n, m):
    ax, c, a, b = roll_parts()
    q = p - c
    t = q @ ax
    rr = np.linalg.norm(q - np.outer(t, ax), axis=1)
    col = np.tile(C.rgb(240, 196, 130), (len(p), 1))
    end = np.abs(t) > 0.9
    # spiral of pink cream on both end faces
    ref = np.cross(ax, V(0, 1, 0))
    ang = np.arctan2(q @ V(0, 1, 0), q @ ref)
    spiral = ((rr - 0.07 * (ang / np.pi + 1)) % 0.14) < 0.05
    col[end] = ROLL
    col[end & spiral & (rr < 0.44)] = PINK
    sugar = (sdf.cellular(p.astype(F32), 0.08, 71).astype(np.float64) < 0.12) & ~end
    col[sugar] = CREAM
    ros = np.linalg.norm(p - (c + V(0, 0.55, 0)), axis=1) < 0.26
    col[ros] = CREAM
    ch = cherry_sdf(p.astype(F32), c + V(0.0, 0.83, 0.0)) < 0.02
    col[ch] = PINK
    col = col * (0.88 + 0.14 * np.clip(n[:, 1], -1, 1))[:, None]
    occ = C.ao_sdf(roll_sdf, p, n, (0.03, 0.08, 0.16))
    col = col * (1 - (1 - occ) * 0.4)[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


def cupcake_sdf(p):
    y = p[:, 1].astype(np.float64)
    r = np.hypot(p[:, 0], p[:, 2]).astype(np.float64)
    ang = np.arctan2(p[:, 2], p[:, 0])
    rl = 0.62 + 0.25 * np.clip(y / 0.55, 0, 1) + 0.025 * np.cos(ang * 16)
    liner = np.maximum(r - rl, np.abs(y - 0.275) - 0.275).astype(F32)
    dome = sdf.ell(p, (0, 0.55, 0), (0.95, 0.42, 0.95))
    swirl1 = sdf.ell(p, (0, 0.85, 0), (0.68, 0.3, 0.68))
    swirl2 = sdf.ell(p, (0, 1.1, 0), (0.4, 0.24, 0.4))
    fr = sdf.smin(sdf.smin(dome, swirl1, 0.08), swirl2, 0.08)
    fr = np.maximum(fr, (0.5 - p[:, 1]).astype(F32))
    cher = cherry_sdf(p, V(0.05, 1.42, 0))
    return np.minimum(np.minimum(sdf.smin(liner, fr, 0.04), cher), sdf.sph(p, V(0, 0.4, 0), 0.6))


def cupcake_paint(p, n, m):
    y = p[:, 1]
    col = np.tile(PINK, (len(p), 1))
    ang = np.arctan2(p[:, 2], p[:, 0])
    liner = y < 0.56
    col[liner] = LINER * (0.88 + 0.12 * (np.cos(ang[liner] * 16) * 0.5 + 0.5))[:, None]
    groove = ~liner & (np.abs(((y - 0.55) * 7 + ang / np.pi) % 1 - 0.5) < 0.06)
    col[groove] = PINK * 0.82
    sprinkles = ~liner & (sdf.cellular(p.astype(F32), 0.12, 81).astype(np.float64) < 0.14)
    pick = sdf._hash(np.floor(p[:, 0] / 0.12).astype(np.int64), np.floor(p[:, 1] / 0.12).astype(np.int64),
                     np.floor(p[:, 2] / 0.12).astype(np.int64), 82).astype(np.float64)
    pal = np.array([CREAM, T["FlowerYolk"], T["MumLilac"]])
    col[sprinkles] = pal[np.minimum((pick[sprinkles] * 3).astype(int), 2)]
    ch = cherry_sdf(p.astype(F32), V(0.05, 1.42, 0)) < 0.02
    col[ch] = PINK * 0.95
    col[ch & (p[:, 1] > 1.55)] = T["LeafGreen"] * 0.7
    col = col * (0.88 + 0.14 * np.clip(n[:, 1], -1, 1))[:, None]
    occ = C.ao_sdf(cupcake_sdf, p, n, (0.03, 0.08, 0.16))
    col = col * (1 - (1 - occ) * 0.4)[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


def _puffs():
    rng = np.random.default_rng(11)
    pts = []
    for i in range(38):
        x = rng.uniform(-0.95, 0.85)
        half = max((1.0 - x) * np.tan(SLICE_HALF) - 0.08, 0.06)
        z = rng.uniform(-half, half)
        pts.append((x, H + 0.03 + rng.uniform(-0.02, 0.05), z, rng.uniform(0.11, 0.17)))
    for k in range(5):           # a few tufts hanging over the back crust
        ang = np.radians(180 + rng.uniform(-18, 18))
        q = TIP + V(np.cos(ang), 0, np.sin(ang)) * (SLICE_R - 0.02)
        pts.append((q[0], H - rng.uniform(0.1, 0.3), q[2], rng.uniform(0.12, 0.17)))
    pts.append((CHERRY[0], CHERRY[1] + 0.1, CHERRY[2], 0.13))     # a little fuzz hat on the cherry
    return pts


PUFFS = _puffs()


def fuzz_sdf(p):
    """Soft rounded felt puffs over the slice top and crust: a dust bunny, never wet or gross."""
    d = None
    for x, y, z, r in PUFFS:
        e = sdf.sph(p, (x, y, z), r)
        d = e if d is None else sdf.smin(d, e, 0.09)
    return (d - 0.012 * sdf.vnoise(p, 0.06, 92)).astype(F32)


def mouldy_sdf(p):
    return np.minimum(np.minimum(slice_sdf(p), cherry_sdf(p)), fuzz_sdf(p))


def mouldy_paint(p, n, m):
    col = np.tile(SPONGE * 0.6 + FUZZ * 0.4, (len(p), 1))
    y = p[:, 1]
    col[np.abs(y - H * 0.38) < 0.05] = CREAM * 0.7 + FUZZ * 0.3
    f = fuzz_sdf(p.astype(F32)) < 0.02
    fib = sdf.fbm(p.astype(F32), 0.05, 3, 95).astype(np.float64)
    col[f] = FUZZ[None] * (1.0 + 0.12 * fib[f])[:, None]
    tips = f & (n[:, 1] > 0.55)
    col[tips] = col[tips] * 0.6 + C.rgb(216, 220, 208) * 0.4
    spots = f & (sdf.cellular(p.astype(F32), 0.25, 96).astype(np.float64) < 0.16)
    col[spots] = T["RotGrey"] * 0.85
    ch = (cherry_sdf(p.astype(F32)) < 0.02) & ~f
    col[ch] = GREY_CHERRY
    col = col * (0.9 + 0.12 * np.clip(n[:, 1], -1, 1))[:, None]
    occ = C.ao_sdf(mouldy_sdf, p, n, (0.03, 0.08, 0.16))
    col = col * (1 - (1 - occ) * 0.35)[:, None]
    return np.clip(col, 0, 1), np.ones(len(p))


CANDLE = V(0.12, H + 0.12, 0.0)


def tonight_sdf(p):
    base = cake_fn()(p)
    candle = sdf.cyl(p, CANDLE, CANDLE + V(0, 0.62, 0), 0.075) - 0.01
    wick = sdf.cap(p, CANDLE + V(0, 0.6, 0), CANDLE + V(0, 0.7, 0), 0.015)
    return np.minimum(np.minimum(base, candle), wick)


def tonight_paint(p, n, m):
    col, a = layered(SPONGE)(p, n, m)
    q = p - CANDLE
    cand = (np.hypot(q[:, 0], q[:, 2]) < 0.1) & (q[:, 1] > 0.05)
    stripe = ((q[:, 1] * 5 + np.arctan2(q[:, 2], q[:, 0]) / np.pi) % 1) < 0.5
    col[cand] = np.where(stripe[cand][:, None], T["NoteCream"][None], (PINK * 0.6 + T["NoteCream"] * 0.4)[None])
    col[cand & (q[:, 1] > 0.6)] = T["Ink"]
    return col, a


def flame_sdf(p):
    c = CANDLE + V(0, 0.82, 0)
    return sdf.smin(sdf.sph(p, c, 0.09), sdf.cap(p, c, c + V(0, 0.2, 0), 0.01), 0.1)


def glow_sdf(p):
    c = V(0, 0.55, 0.9)
    q = p - c.astype(F32)
    a = np.sqrt(q[:, 0] ** 2 + (q[:, 1] * 1.6) ** 2) - 1.25
    return np.sqrt(a * a + q[:, 2] ** 2) - 0.06


def build():
    lo, hi = (-1.2, -0.1, -0.95), (1.2, 1.55, 0.95)
    nodes = [
        C.node("Sponge", cake_fn(), lo, hi, 0.016, 1600, 512, layered(SPONGE)),
        C.node("Choc", cake_fn(), lo, hi, 0.016, 1600, 512, layered(CHOC, frost=CHOC * 0.75, extra=drizzle)),
        C.node("Roll", roll_sdf, (-1.3, -0.1, -1.0), (1.3, 1.5, 1.0), 0.016, 1500, 512, roll_paint),
        C.node("Cupcake", cupcake_sdf, (-1.1, -0.1, -1.1), (1.1, 1.8, 1.1), 0.016, 1800, 512, cupcake_paint),
        C.node("Mouldy", mouldy_sdf, (-1.3, -0.1, -1.0), (1.3, 1.6, 1.0), 0.014, 2400, 512, mouldy_paint),
        C.node("Tonight", tonight_sdf, (-1.2, -0.1, -0.95), (1.2, 1.7, 0.95), 0.016, 1800, 512, tonight_paint),
        C.node("Flame", flame_sdf, CANDLE + V(-0.2, 0.6, -0.2), CANDLE + V(0.2, 1.15, 0.2), 0.01, 120, 32,
               C.flat_paint(T["FlowerYolk"], top=0)),
        C.node("Glow", glow_sdf, (-1.5, -0.4, 0.75), (1.5, 1.5, 1.05), 0.02, 400, 32, C.flat_paint(PINK, top=0)),
    ]
    return nodes


def main():
    cache = os.path.join(C.OUT, "cakes_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "cakes")
    by = {nd["name"]: nd for nd in nodes}
    tiles = []
    for k in ("Sponge", "Choc", "Roll", "Cupcake", "Mouldy", "Tonight"):
        inst = [C.inst(by[k])]
        if k == "Tonight":
            inst.append(C.inst(by["Flame"]))
        tiles.append(C.view(inst, (0, 0.7, 0), 2.6, 420, 360, label=k, wall=T["BlushPink"], floor_y=0.0))
    C.sheet(tiles, 3, os.path.join(C.REN, "cakes.png"))
    print("-> reviews/renders/cakes.png")


if __name__ == "__main__":
    main()
