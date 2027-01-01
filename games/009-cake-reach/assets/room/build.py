#!/usr/bin/env python3
"""Mortimer's cottage living room (game 009). Owner: world-builder. Our own room (design/decisions.md 7).

FRAME = WORLD: Roblox studs, +Y up, floor top y = 0, the play camera looks toward -Z. Matches the engineer's Room
shell (Sim/Props.luau): back wall face z = -5, left wall face x = -10. The play space (chair at x 9.4, table at -4.2,
the rug, the crate, the books, the hanging lamp on the beam at z 0.2, the fork along the back wall) is left free.

Layout, left to right as the camera sees it:
  left wall   a duck-egg bookshelf crammed with books in the back corner, a thirsty trailing plant on top of it;
              a deep cottage window with navy ticking curtains and the golden evening (his old lighthouse on the
              headland), a brass telescope on the sill
  back wall   dusty sage wallpaper hand-printed with little sailboats, scallop shells and starfish over cream
              beadboard wainscoting; three crooked sea pictures over the table; a pendulum wall clock in the middle
  right       a brass floor lamp behind the chair; a fieldstone fireplace with a fire, a chunky oak mantel with
              keepsakes (lighthouse model, ship in a bottle, conch, bell, candle, a photo) and a ship's wheel above
  ceiling     low, cream boards, dark oak beams (one is the lamp's beam at z 0.2, y 11.0 .. 11.8)
  floor       wide worn walnut boards running toward the camera, with real gaps
  foreground  his little side table with a teacup and his knitting, by the camera on the left (out of focus)
Also here: the knitted rug skin (the Rug prop's size), and the hero cake slice with its plate.

Writes out/room_nodes.pkl (render nodes) and out/room.glb + room.json (Roblox).
    python3 games/009-cake-reach/assets/room/build.py
"""
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit as KT  # noqa: E402
import textures as TX  # noqa: E402
from kit import C, K, sdf, V, F32, smoothstep, box, merge, rotm, cyl_y, organic  # noqa: E402

RNG = np.random.default_rng(9)
X0, X1, Z0, Z1 = -10.0, 19.5, -5.0, 27.0
CEIL, WAIN = 11.8, 3.6
FX = 16.0                      # fireplace centre x
WIN_Z = (-0.4, 3.6)            # window opening on the left wall
WIN_Y = (3.9, 9.3)
LAMP = V(-8.1, 0, 5.4)

# material ids (mat = id * 1000 + piece * 4 + grain axis)
CREAM, OAK, STONE, BRASS, IRON, SOOT, DUCK, BOOK, CANVAS, CLOCKF, GLASS, CERAMIC, LEAF, POT, SOIL, LOG, LINEN, ROPE, \
    WICKER, YARN, WAX, SHELL, FELT, PAPER, HEARTH = range(1, 26)


def M(mid, axis=0, piece=0):
    return mid * 1000 + piece * 4 + axis


def crook(a=1.0):
    return rotm(RNG.normal(0, 0.6 * a), RNG.normal(0, 0.6 * a), RNG.normal(0, 0.8 * a))


# ------------------------------------------------------------------ floor
def floor_nodes():
    col, h, rough = TX.floor_atlas()
    bw, gap, L = 1.6, 0.04, 12.8
    v, f, uv = [], [], []
    gv, gf = [], []
    x = X0 - 0.3
    bi = 0
    while x < X1:
        z = Z0 - 0.2 - RNG.uniform(0, 6)
        yb = RNG.normal(0, 0.008)
        while z < Z1:
            ln = RNG.uniform(5.0, 12.4)
            za, zb = max(z, Z0 - 0.3), min(z + ln, Z1)
            if zb - za > 0.3:
                xa, xb = x + gap / 2, x + bw - gap / 2
                tilt = RNG.normal(0, 0.006)
                ys = [yb - tilt, yb + tilt]
                k = len(v)
                v += [(xa, ys[0], za), (xb, ys[1], za), (xa, ys[0], zb), (xb, ys[1], zb)]
                c = RNG.integers(0, 8)
                v0 = RNG.uniform(0, max(1e-3, 1 - (zb - za) / L))
                fl = RNG.random() < 0.5
                u0, u1 = (c + (1 if fl else 0)) / 8, (c + (0 if fl else 1)) / 8
                uv += [(u0, v0), (u1, v0), (u0, v0 + (zb - za) / L), (u1, v0 + (zb - za) / L)]
                f += [(k, k + 2, k + 1), (k + 1, k + 2, k + 3)]
                # side walls of the board (visible in the gaps), drawn dark
                for sx, yy in ((xa, ys[0]), (xb, ys[1])):
                    g = len(gv)
                    gv += [(sx, yy, za), (sx, -0.12, za), (sx, yy, zb), (sx, -0.12, zb)]
                    gf += [(g, g + 1, g + 2), (g + 1, g + 3, g + 2)]
            z += ln + gap
        x += bw
        bi += 1
    nd = KT.planar("Floor", v, f, np.array(uv), col, h, rough, su=12.8, sv=12.8, hscale=1.0)
    g = len(gv)
    gv += [(X0 - 1, -0.12, Z0 - 1), (X1 + 1, -0.12, Z0 - 1), (X0 - 1, -0.12, Z1 + 1), (X1 + 1, -0.12, Z1 + 1)]
    gf += [(g, g + 2, g + 1), (g + 1, g + 2, g + 3)]
    gaps = C.flat("FloorGaps", gv, gf, C.rgb(26, 16, 10), rough=0.9)
    return [nd, gaps]


# ------------------------------------------------------------------ walls, wainscot, ceiling
def quad(corner, du, dv):
    c, a, b = (np.asarray(t, float) for t in (corner, du, dv))
    return [c, c + a, c + b, c + a + b]


def wall_planar(name, quads, tex, su, sv, uvfn, hscale=1.0):
    col, h, rough = tex
    v, f, uv = [], [], []
    for q in quads:
        c, a, bb = q[0], q[1] - q[0], q[2] - q[0]
        na = max(1, int(np.ceil(np.linalg.norm(a) / 4.0)))
        nb = max(1, int(np.ceil(np.linalg.norm(bb) / 4.0)))
        k = len(v)
        for i in range(na + 1):
            for j in range(nb + 1):
                p = c + a * i / na + bb * j / nb
                v.append(p)
                uv.append(uvfn(p))
        for i in range(na):
            for j in range(nb):
                s = k + i * (nb + 1) + j
                f += [(s, s + nb + 1, s + 1), (s + nb + 1, s + nb + 2, s + 1)]
    v = np.array(v)
    f = np.array(f)
    # face the room: flip any face whose normal points away from the room centre
    cen = V((X0 + X1) / 2, CEIL / 2, (Z0 + 8) / 2)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    away = np.einsum("ij,ij->i", fn, cen - v[f].mean(1)) < 0
    f[away] = f[away][:, ::-1]
    nd = KT.planar(name, v, f, np.array(uv), col, h, rough, su=su, sv=sv, hscale=hscale)
    nd["wrap"] = True
    return nd


def wall_nodes():
    wp = TX.wallpaper()
    bb = TX.beadboard()
    S = 3.0
    nodes = []
    nodes.append(wall_planar("WallBack", [quad((X0, WAIN, Z0), (X1 - X0, 0, 0), (0, CEIL - WAIN, 0))], wp, S, S,
                             lambda p: (p[0] / S, -p[1] / S)))
    zl, zr = WIN_Z
    yb, yt = WIN_Y
    left = [quad((X0, WAIN, Z0), (0, 0, zl - Z0), (0, CEIL - WAIN, 0)),
            quad((X0, WAIN, zr), (0, 0, Z1 - zr), (0, CEIL - WAIN, 0)),
            quad((X0, WAIN, zl), (0, 0, zr - zl), (0, yb - WAIN, 0)),
            quad((X0, yt, zl), (0, 0, zr - zl), (0, CEIL - yt, 0))]
    nodes.append(wall_planar("WallLeft", left, wp, S, S, lambda p: (-p[2] / S, -p[1] / S)))
    nodes.append(wall_planar("WallRight", [quad((X1, WAIN, Z0), (0, 0, Z1 - Z0), (0, CEIL - WAIN, 0))], wp, S, S,
                             lambda p: (p[2] / S, -p[1] / S)))
    bw, bh = 1.6, 3.2
    nodes.append(wall_planar("WainBack", [quad((X0, 0, Z0 + 0.08), (X1 - X0, 0, 0), (0, WAIN, 0))], bb, bw, bh,
                             lambda p: (p[0] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    nodes.append(wall_planar("WainLeft", [quad((X0 + 0.08, 0, Z0), (0, 0, Z1 - Z0), (0, WAIN, 0))], bb, bw, bh,
                             lambda p: (-p[2] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    nodes.append(wall_planar("WainRight", [quad((X1 - 0.08, 0, Z0), (0, 0, Z1 - Z0), (0, WAIN, 0))], bb, bw, bh,
                             lambda p: (p[2] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    ceil = wall_planar("Ceiling", [quad((X0, CEIL, Z0), (X1 - X0, 0, 0), (0, 0, Z1 - Z0))], bb, bw, bh,
                       lambda p: (p[0] / bw, p[2] / bh))
    ceil["rgb"] = (ceil["rgb"].astype(float) * 0.82).astype(np.uint8)
    nodes.append(ceil)
    for nd in nodes:
        for nm in ("WainBack", "WainLeft", "WainRight", "Ceiling"):
            pass
    return nodes


# ------------------------------------------------------------------ trim, beams, window frame
def trim_node():
    P = []
    cr = M(CREAM)
    # chair rail, skirting and crown on the back, left and right walls
    for (a, b, zc, along) in (((X0, X1), None, Z0, "x"),):
        pass
    L = X1 - X0
    P.append(box(((X0 + X1) / 2, WAIN + 0.07, Z0 + 0.16), (L / 2, 0.09, 0.12), cr, r=0.04))
    P.append(box(((X0 + X1) / 2, WAIN - 0.08, Z0 + 0.12), (L / 2, 0.06, 0.06), cr, r=0.03))
    P.append(box(((X0 + X1) / 2, 0.25, Z0 + 0.14), (L / 2, 0.25, 0.07), cr, r=0.03))
    P.append(box(((X0 + X1) / 2, CEIL - 0.16, Z0 + 0.12), (L / 2, 0.16, 0.12), cr, r=0.04))
    for xw, sgn in ((X0, 1), (X1, -1)):
        zc, zh = (Z0 + Z1) / 2, (Z1 - Z0) / 2
        P.append(box((xw + sgn * 0.16, WAIN + 0.07, zc), (0.12, 0.09, zh), cr, r=0.04))
        P.append(box((xw + sgn * 0.14, 0.25, zc), (0.07, 0.25, zh), cr, r=0.03))
        P.append(box((xw + sgn * 0.12, CEIL - 0.16, zc), (0.12, 0.16, zh), cr, r=0.04))
    # window: deep frame, sill, glazing bars (left wall)
    zl, zr = WIN_Z
    yb, yt = WIN_Y
    zc, yc = (zl + zr) / 2, (yb + yt) / 2
    depth = 0.7
    P.append(box((X0 - depth / 2 + 0.12, yb - 0.06, zc), (depth / 2 + 0.28, 0.12, (zr - zl) / 2 + 0.35), cr, r=0.05))
    P.append(box((X0 + 0.1, yb - 0.32, zc), (0.06, 0.14, (zr - zl) / 2 + 0.15), cr, r=0.03))
    P.append(box((X0 - depth / 2 + 0.06, yt + 0.12, zc), (depth / 2 + 0.06, 0.12, (zr - zl) / 2 + 0.2), cr, r=0.04))
    for zz in (zl - 0.12, zr + 0.12):
        P.append(box((X0 - depth / 2 + 0.06, yc, zz), (depth / 2 + 0.06, (yt - yb) / 2 + 0.25, 0.14), cr, r=0.04))
    xg = X0 - depth + 0.12
    P.append(box((xg, yc, zc), (0.05, (yt - yb) / 2, 0.06), cr, r=0.02))
    for yy in (yb + (yt - yb) * 0.36, yb + (yt - yb) * 0.7):
        P.append(box((xg, yy, zc), (0.05, 0.05, (zr - zl) / 2), cr, r=0.02))
    # dark oak ceiling beams (z 0.2 is the hanging lamp's beam)
    for i, zb in enumerate((-4.3, 0.2, 6.2, 12.4, 18.6, 24.8)):
        R = rotm(0, RNG.normal(0, 0.25), RNG.normal(0, 0.35))
        P.append(box(((X0 + X1) / 2, CEIL - 0.4, zb), (L / 2 + 0.05, 0.4, 0.5), M(OAK, 0, i), r=0.06, R=R))
    # curtain rod with ball finials over the window
    P.append(cyl_y(V(X0 + 0.55, yt + 0.62, zl - 1.7), 0.07, (zr - zl) + 3.4, M(OAK, 2), seg=10,
                   R=C.rot((1, 0, 0), 90)))
    for zz in (zl - 1.8, zr + 1.8):
        P.append(KT.setmat(C.M.sphere((X0 + 0.55, yt + 0.62, zz), 0.16, 10, 6), M(OAK, 2)))
        P.append(box((X0 + 0.28, yt + 0.62, zz - np.sign(zz - zc) * 0.25), (0.28, 0.05, 0.05), M(OAK, 0), r=0.02))
    # a brass telescope on the sill
    P.append(cyl_y(V(X0 - 0.15, yb + 0.12, zc + 0.6), 0.09, 1.3, M(BRASS, 2), seg=12, r_top=0.06,
                   R=C.rot((0, 1, 0), 25) @ C.rot((1, 0, 0), 90) @ C.rot((0, 0, 1), 6)))
    part = merge(P)

    return KT.bake_mat("Trim", part, 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ fireplace and mantel
FIRE_C = V(FX, 0, Z0)
FB_W, FB_H = 2.9, 2.5         # firebox opening
MANTEL_Y = 5.0


def lathe(profile, c, mat, seg=20):
    p = K.lathe(profile, seg, origin=tuple(c), axis=(0, 1, 0), mat=mat)
    return KT.outward(p)


def fireplace_node():
    P = []
    st = M(STONE)
    z = Z0
    # stone surround: two jambs, a lintel, a breast up to the mantel
    jw = (6.0 - FB_W) / 2
    for s in (-1, 1):
        cx = FX + s * (FB_W / 2 + jw / 2)
        P.append(box((cx, (FB_H + 0.2) / 2 + 0.1, z + 0.5), (jw / 2, (FB_H + 0.2) / 2 + 0.1, 0.5), st, r=0.12, n=3,
                     R=crook(0.4)))
    P.append(box((FX, FB_H + 0.2 + (MANTEL_Y - FB_H - 0.2) / 2, z + 0.5), (3.0, (MANTEL_Y - FB_H - 0.2) / 2, 0.5), st,
                 r=0.12, n=3))
    # firebox: sooty back and sides, a little recessed
    so = M(SOOT)
    P.append(box((FX, FB_H / 2, z + 0.06), (FB_W / 2, FB_H / 2 + 0.1, 0.06), so, r=0.02))
    for s in (-1, 1):
        P.append(box((FX + s * (FB_W / 2 - 0.05), FB_H / 2, z + 0.5), (0.05, FB_H / 2, 0.45), so, r=0.02))
    P.append(box((FX, FB_H + 0.05, z + 0.5), (FB_W / 2, 0.05, 0.45), so, r=0.02))
    # hearth slab
    P.append(box((FX, 0.1, z + 1.05), (3.6, 0.1, 1.05), M(HEARTH), r=0.05, n=2, R=crook(0.2)))
    # chunky oak mantel beam with two corbels
    P.append(box((FX, MANTEL_Y + 0.25, z + 0.68), (3.55, 0.25, 0.68), M(OAK, 0, 1), r=0.07, n=2, R=rotm(0, 0, 0.6)))
    for s in (-1, 1):
        P.append(box((FX + s * 2.6, MANTEL_Y - 0.35, z + 0.75), (0.22, 0.35, 0.3), M(OAK, 1, 2), r=0.05))
    # iron grate and logs
    ir = M(IRON)
    for i in range(6):
        xx = FX - 0.9 + i * 0.36
        P.append(box((xx, 0.55, z + 0.95), (0.03, 0.35, 0.03), ir, r=0.01, n=1))
    P.append(box((FX, 0.3, z + 0.95), (1.05, 0.04, 0.05), ir, r=0.01, n=1))
    P.append(box((FX, 0.3, z + 0.45), (1.05, 0.04, 0.05), ir, r=0.01, n=1))
    for s in (-1, 1):
        P.append(box((FX + s * 1.05, 0.25, z + 0.7), (0.04, 0.25, 0.3), ir, r=0.01, n=1))
    lg = M(LOG, 0)
    for (dx, dy, dz, ang, ln, r) in ((-0.1, 0.5, 0.7, 8, 1.8, 0.2), (0.2, 0.52, 0.45, -12, 1.7, 0.18),
                                     (0.0, 0.82, 0.6, 20, 1.5, 0.16)):
        P.append(cyl_y(V(FX + dx - ln / 2 * np.cos(np.radians(ang)), dy, z + dz + ln / 2 * np.sin(np.radians(ang))),
                       r, ln, lg, seg=10, R=C.rot((0, 1, 0), ang) @ C.rot((0, 0, 1), -90)))
    # fire tools stand beside the hearth
    tx, tz = FX - 3.9, z + 0.9
    P.append(cyl_y(V(tx, 0, tz), 0.28, 0.08, M(BRASS), seg=14))
    P.append(cyl_y(V(tx, 0.08, tz), 0.04, 2.5, M(BRASS), seg=8))
    P.append(KT.setmat(C.M.sphere((tx, 2.62, tz), 0.09, 10, 6), M(BRASS)))
    for s, dz in ((-1, 0.1), (1, -0.08)):
        P.append(cyl_y(V(tx + s * 0.13, 0.25, tz + dz), 0.025, 2.1, M(IRON), seg=6, R=C.rot((0, 0, 1), -s * 3)))
    P.append(box((tx - 0.15, 0.35, tz + 0.1), (0.16, 0.2, 0.02), M(IRON), r=0.01, n=1))   # shovel
    # keepsakes on the mantel (top y = MANTEL_Y + 0.5)
    top = MANTEL_Y + 0.5
    mz = z + 0.65
    # brass candlestick + candle
    cx = FX - 3.0
    P.append(lathe([(0.0, 0), (0.22, 0), (0.22, 0.05), (0.08, 0.12), (0.06, 0.55), (0.12, 0.62), (0.12, 0.68),
                    (0.0, 0.68)], (cx, top, mz), M(BRASS), 14))
    P.append(cyl_y(V(cx, top + 0.68, mz), 0.08, 0.55, M(WAX), seg=12))
    # ship in a bottle on a little stand
    bx = FX - 1.9
    P.append(box((bx, top + 0.06, mz), (0.42, 0.06, 0.14), M(OAK, 0, 3), r=0.02))
    bott = lathe([(0.0, -0.55), (0.2, -0.5), (0.22, -0.3), (0.22, 0.25), (0.12, 0.42), (0.07, 0.5), (0.07, 0.62),
                  (0.0, 0.62)], (0, 0, 0), M(GLASS), 16)
    P.append(KT.xform(bott, C.rot((0, 0, 1), 90), (bx, top + 0.34, mz)))
    P.append(cyl_y(V(bx - 0.62, top + 0.34, mz), 0.065, 0.12, M(LOG), seg=8, R=C.rot((0, 0, 1), 90)))
    # lighthouse model (cream and navy stripes, brass lamp)
    lx = FX - 0.6
    P.append(lathe([(0.0, 0), (0.34, 0), (0.34, 0.1), (0.27, 0.12), (0.17, 1.35), (0.0, 1.35)], (lx, top, mz),
                   M(CERAMIC), 16))
    P.append(lathe([(0.0, 0), (0.15, 0), (0.15, 0.22), (0.2, 0.24), (0.0, 0.48)], (lx, top + 1.35, mz), M(BRASS), 12))
    # conch shell
    def conch(p):
        q = p - V(FX + 0.55, top + 0.2, mz).astype(F32)
        d = sdf.ell(q, V(0, 0, 0).astype(F32), V(0.42, 0.22, 0.26).astype(F32))
        d = sdf.smin(d, sdf.cap(q, V(0.2, 0.05, 0).astype(F32), V(0.6, 0.12, 0.05).astype(F32), 0.07), 0.08)
        for i in range(4):
            a = i * 0.9
            d = sdf.smin(d, sdf.sph(q, V(-0.25 - 0.08 * i, 0.12 + 0.03 * i, 0.12 * np.sin(a)).astype(F32),
                                    0.14 - 0.03 * i), 0.05)
        return d
    P.append(organic(conch, (FX - 0.2, top - 0.1, mz - 0.4), (FX + 1.3, top + 0.6, mz + 0.4), 0.03, 900, M(SHELL), 2))
    # a small framed photo leaning back
    R = C.rot((1, 0, 0), -12)
    P.append(box((FX + 1.5, top + 0.42, z + 0.4), (0.3, 0.4, 0.04), M(OAK, 1, 4), r=0.02, R=R))
    P.append(box((FX + 1.5, top + 0.44, z + 0.44), (0.22, 0.31, 0.01), M(PAPER, 0, 1), r=0.005, n=1, R=R))
    # brass ship's bell on a little bracket
    bx = FX + 2.55
    P.append(lathe([(0.0, 0.05), (0.26, 0.05), (0.25, 0.12), (0.18, 0.3), (0.15, 0.48), (0.07, 0.55), (0.0, 0.55)],
                   (bx, top, mz), M(BRASS), 16))
    P.append(cyl_y(V(bx, top + 0.55, mz), 0.03, 0.12, M(BRASS), seg=6))
    # ship's wheel on the chimney breast above the mantel
    wc = V(FX, 8.3, Z0 + 0.25)
    Rw = C.rot((1, 0, 0), 90)
    ring = np.array([(1.1 + 0.11 * np.cos(t), 0.11 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 9)])
    rim = K.lathe(ring, 28, origin=(0, 0, 0), axis=(0, 1, 0), mat=M(OAK, 0, 5))
    P.append(KT.xform(rim, Rw, wc))
    P.append(KT.xform(cyl_y(V(0, -0.12, 0), 0.26, 0.24, M(BRASS), seg=14), Rw, wc))
    for i in range(8):
        a = np.radians(i * 45 + 8)
        Rs = C.rot((0, 0, 1), np.degrees(a) - 90)
        P.append(KT.xform(cyl_y(V(0, 0.2, 0), 0.05, 1.45, M(OAK, 1, 6), seg=8, r_top=0.035), Rs @ np.eye(3), wc))
    part = merge(P)
    return KT.bake_mat("Fireplace", part, 1024, paint, height, hscale=1.0)


def fire_node():
    def fn(p):
        q = p.astype(np.float64)
        x, y, zz = q[:, 0] - FX, q[:, 1], q[:, 2] - (Z0 + 0.65)
        d = np.full(len(p), 9.0)
        for i, (ox, hgt, w) in enumerate(((-0.45, 1.05, 0.3), (0.0, 1.5, 0.36), (0.4, 1.15, 0.3), (-0.15, 0.85, 0.25),
                                         (0.25, 0.9, 0.22))):
            t = np.clip((y - 0.7) / hgt, 0, 1)
            sway = 0.12 * np.sin(t * 5 + i * 1.7) * t
            r = w * (1 - t) ** 0.8 * (0.6 + 0.4 * np.sin(np.pi * np.clip(t * 1.6, 0, 1)))
            di = np.hypot(x - ox - sway, zz * 1.4) - r
            di = np.maximum(di, np.maximum(0.7 - y, y - 0.7 - hgt))
            d = np.minimum(d, di)
        return d.astype(F32)
    part = organic(fn, (FX - 1.0, 0.5, Z0 + 0.2), (FX + 1.0, 2.4, Z0 + 1.1), 0.035, 1400, 0, 2)

    def pf(p, n, mat):
        t = np.clip((p[:, 1] - 0.7) / 1.3, 0, 1)
        col = np.stack([np.ones(len(p)), 0.85 - 0.55 * t, 0.45 - 0.42 * t], 1)
        return dict(col=col)
    nd = KT.bake_mat("Fire", part, 128, pf)
    return nd


# ------------------------------------------------------------------ bookshelf with books, the thirsty plant
SH = dict(x0=-9.92, x1=-6.9, z0=Z0 + 0.02, z1=Z0 + 1.15, top=8.2)
BOOKS = []


def shelf_node():
    P = []
    x0, x1, z0, z1, top = SH["x0"], SH["x1"], SH["z0"], SH["z1"], SH["top"]
    du = M(DUCK, 1)
    t = 0.12
    xc, zc = (x0 + x1) / 2, (z0 + z1) / 2
    for xx in (x0 + t / 2, x1 - t / 2):
        P.append(box((xx, top / 2, zc), (t / 2, top / 2, (z1 - z0) / 2), du, r=0.03))
    P.append(box((xc, top - 0.06, zc + 0.02), ((x1 - x0) / 2 + 0.1, 0.08, (z1 - z0) / 2 + 0.06), M(DUCK, 0), r=0.03))
    P.append(box((xc, top / 2, z0 + 0.04), ((x1 - x0) / 2, top / 2, 0.04), M(DUCK, 1, 1), r=0.01, n=1))
    shelves = [0.45, 2.3, 4.1, 5.95]
    for i, sy in enumerate(shelves):
        P.append(box((xc, sy, zc), ((x1 - x0) / 2 - t, 0.06, (z1 - z0) / 2 - 0.02), M(DUCK, 0, i + 2), r=0.02, n=1))
    P.append(box((xc, 0.22, z1 - 0.05), ((x1 - x0) / 2 - t, 0.22, 0.05), M(DUCK, 0, 7), r=0.02, n=1))
    # books: three shelves full, one with a stack lying flat and a jar
    rng = np.random.default_rng(21)
    bi = 0
    for si, sy in enumerate(shelves[:3] + [shelves[3]]):
        xs = x0 + t + 0.03
        limit = x1 - t - 0.03
        ybase = sy + 0.06
        room_h = (shelves[si + 1] - ybase - 0.12) if si < 3 else (top - 0.14 - ybase)
        while xs < limit - 0.12:
            if si == 1 and xs > xc + 0.2 and not any(b[3] == "stack" for b in BOOKS):
                # a stack of three lying flat
                yy = ybase
                for k in range(3):
                    hh = rng.uniform(0.09, 0.13)
                    w = rng.uniform(0.55, 0.7)
                    c = V(xs + w / 2 + 0.02, yy + hh, zc + 0.05)
                    P.append(box(c, (w / 2, hh, 0.38), M(BOOK, 0, bi), r=0.015, n=1, R=rotm(0, rng.normal(0, 6), 0)))
                    BOOKS.append((bi, c, (w / 2, hh, 0.38), "stack"))
                    yy += 2 * hh
                    bi += 1
                xs += 0.8
                continue
            if si == 3 and xs > x0 + 1.4:
                break
            w = rng.uniform(0.09, 0.2)
            hh = rng.uniform(0.62, 0.95) * room_h
            dpth = rng.uniform(0.32, 0.42)
            lean = 0.0
            if rng.random() < 0.1 and xs < limit - 0.6:
                lean = rng.uniform(8, 18)
            R = rotm(0, 0, -lean)
            c = V(xs + w / 2 + hh * np.sin(np.radians(lean)) * 0.5, ybase + hh / 2 * np.cos(np.radians(lean)),
                  zc + 0.05 + rng.normal(0, 0.03))
            P.append(box(c, (w / 2, hh / 2, dpth), M(BOOK, 0, bi), r=0.012, n=1, R=R))
            BOOKS.append((bi, c, (w / 2, hh / 2, dpth), "up"))
            bi += 1
            xs += w + 0.004 + hh * np.sin(np.radians(lean)) + (rng.uniform(0.02, 0.06) if rng.random() < 0.15 else 0)
    # top shelf, right part: a jar of buttons and a little wooden boat
    jx = x1 - 0.55
    P.append(lathe([(0.0, 0), (0.2, 0), (0.22, 0.05), (0.22, 0.5), (0.15, 0.58), (0.15, 0.64), (0.0, 0.64)],
                   (jx, shelves[3] + 0.06, zc + 0.05), M(GLASS), 14))
    P.append(box((x0 + 1.95, shelves[3] + 0.2, zc), (0.38, 0.12, 0.12), M(OAK, 0, 7), r=0.08, n=2))
    P.append(cyl_y(V(x0 + 1.95, shelves[3] + 0.3, zc), 0.025, 0.6, M(OAK, 1), seg=6))
    # the plant: terracotta pot on top, a pothos trailing over the front and down the side
    px, pz = xc - 0.35, zc + 0.08
    py = top + 0.02
    P.append(lathe([(0.0, 0), (0.3, 0), (0.38, 0.5), (0.43, 0.52), (0.43, 0.64), (0.37, 0.64), (0.37, 0.58),
                    (0.0, 0.58)], (px, py, pz), M(POT), 16))
    paths = [
        [(px, py + 0.6, pz), (px + 0.4, py + 0.5, pz + 0.5), (px + 0.6, py - 0.2, z1 + 0.12), (px + 0.7, py - 1.4, z1 + 0.18),
         (px + 0.75, py - 2.3, z1 + 0.2)],
        [(px, py + 0.6, pz), (px - 0.4, py + 0.6, pz + 0.3), (px - 0.75, py + 0.1, z1 + 0.05), (x0 - 0.02, py - 0.8, z1 - 0.1),
         (x0 + 0.0, py - 1.6, z1 + 0.05)],
        [(px, py + 0.6, pz), (px + 0.5, py + 0.8, pz), (px + 1.1, py + 0.3, pz + 0.2), (x1 + 0.12, py - 0.6, pz + 0.3),
         (x1 + 0.16, py - 1.3, pz + 0.4)],
        [(px, py + 0.62, pz), (px - 0.1, py + 1.0, pz + 0.1), (px + 0.1, py + 1.2, pz + 0.3)],
    ]
    pts, leaves = [], []
    for path in paths:
        Pp = np.array(path, float)
        tt = np.linspace(0, 1, 40)
        seg = np.array([np.interp(tt * (len(Pp) - 1), np.arange(len(Pp)), Pp[:, k]) for k in range(3)]).T
        pts.append(seg)
        for j in range(3, 40, 5):
            a = seg[j]
            d = seg[min(j + 1, 39)] - seg[j - 1]
            d /= np.linalg.norm(d) + 1e-9
            side = np.cross(d, [0, 0, 1.0])
            side /= np.linalg.norm(side) + 1e-9
            sgn = 1 if (j // 5) % 2 else -1
            leaves.append((a + side * 0.14 * sgn + V(0, -0.06, 0.04), d))
    leaves.append((V(px + 0.9, 0.0 + 0.03, z1 + 0.6), V(1, 0, 0)))     # a fallen leaf on the floor
    def plant(p):
        q = p.astype(np.float64)
        d = np.full(len(p), 9.0)
        for seg in pts:
            for a, b in zip(seg[:-1:3], seg[3::3]):
                d = np.minimum(d, sdf.cap(p, a.astype(F32), b.astype(F32), 0.025).astype(np.float64))
        for (c, dd) in leaves:
            rel = q - c
            # droopy heart-ish leaf: flattened ellipsoid hanging below its stem point
            dn = np.array([0.15, -1.0, 0.25])
            dn /= np.linalg.norm(dn)
            u = np.cross(dn, [0, 0, 1.0])
            u /= np.linalg.norm(u)
            w = np.cross(u, dn)
            lx, ly, lz = rel @ u, rel @ dn, rel @ w
            e = np.sqrt((lx / 0.15) ** 2 + ((ly - 0.12) / 0.2) ** 2 + (lz / 0.03) ** 2) - 1
            d = np.minimum(d, e * 0.03)
        return d.astype(F32)
    allp = np.vstack(pts + [c for c, _ in leaves])
    lo, hi = allp.min(0) - 0.4, allp.max(0) + 0.4
    P.append(organic(plant, lo, hi, 0.03, 3200, M(LEAF), 1))
    P.append(cyl_y(V(px, py + 0.5, pz), 0.36, 0.06, M(SOIL), seg=14))
    part = merge(P)
    return KT.bake_mat("Shelf", part, 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ curtains, floor lamp, wall pictures, clock
def curtain_node():
    zl, zr = WIN_Z
    yt = WIN_Y[1] + 0.55

    def panel(p, z_out, z_in, tie_y):
        q = p.astype(np.float64)
        x, y, z = q[:, 0], q[:, 1], q[:, 2]
        # width: gathered at the tie-back, flaring to the floor and the rod
        g = np.exp(-((y - tie_y) / 1.4) ** 2)
        span = (z_in - z_out)
        zin = z_out + span * (1 - 0.62 * g)
        s = np.sign(span)
        t = np.clip((z - z_out) / (zin - z_out + 1e-6), 0, 1)
        folds = 0.13 * np.sin(t * 7.0 * np.pi + y * 0.15) * (0.6 + 0.4 * g) + 0.06 * np.sin(t * 17 + y * 0.6)
        xc = X0 + 0.45 + folds
        sheet = np.abs(x - xc) - 0.04
        inside = np.maximum(s * (z_out - z), s * (z - zin))
        vert = np.maximum(0.35 - y, y - yt)
        return np.maximum(sheet, np.maximum(inside, vert))

    def fn(p):
        a = panel(p, zl - 1.5, zl + 0.6, 5.0)
        b = panel(p, zr + 1.5, zr - 0.6, 5.0)
        return np.minimum(a, b).astype(F32)
    part = organic(fn, (X0 + 0.15, 0.25, zl - 1.7), (X0 + 0.8, yt + 0.1, zr + 1.7), 0.045, 3600, M(LINEN, 0, 1), 2)
    # tie-backs (rope)
    P = [part]
    for zz in (zl - 1.0, zr + 1.0):
        P.append(cyl_y(V(X0 + 0.45, 5.0, zz - 0.6), 0.07, 1.2, M(ROPE, 2), seg=8, R=C.rot((1, 0, 0), 90)))
    return KT.bake_mat("Curtains", merge(P), 1024, paint, height, hscale=1.0)


def lamp_nodes():
    P = []
    x, z = LAMP[0], LAMP[2]
    P.append(lathe([(0.0, 0), (0.62, 0), (0.62, 0.06), (0.5, 0.14), (0.14, 0.2), (0.0, 0.22)], (x, 0, z), M(BRASS), 22))
    P.append(cyl_y(V(x, 0.2, z), 0.05, 6.1, M(BRASS), seg=10))
    P.append(lathe([(0.0, 0), (0.1, 0), (0.1, 0.3), (0.0, 0.3)], (x, 6.2, z), M(BRASS), 10))
    base = KT.bake_mat("LampStand", merge(P), 512, paint, height, hscale=1.0)
    # pleated linen shade: a frustum with pleats in the normal map, glowing from inside
    shade = lathe([(0.0, 6.15), (0.95, 6.2), (0.95, 6.22), (0.6, 7.6), (0.58, 7.62), (0.0, 7.6)], (x, 0, z),
                  M(LINEN, 0, 0), 40)

    def pf(p, n, mat):
        a = np.arctan2(p[:, 2] - z, p[:, 0] - x)
        pleat = 0.5 + 0.5 * np.cos(a * 36)
        col = np.tile(C.rgb(255, 214, 150), (len(p), 1)) * (0.8 + 0.2 * pleat)[:, None]
        col[p[:, 1] > 7.55] *= 0.5
        col[p[:, 1] < 6.24] *= 1.2
        return dict(col=col, rough=0.9)
    sh = KT.bake_mat("LampShade", shade, 256, pf)
    sh["emissive"] = 1.25
    return [base, sh]


CANVASES = {}


def walldecor_node():
    P = []
    z = Z0 + 0.02
    pics = [  # centre x, centre y, w, h, tilt (deg), kind
        (-6.3, 7.9, 2.7, 2.0, -1.8, "sea"),
        (-3.75, 8.55, 1.3, 1.6, 2.4, "boat"),
        (-3.8, 6.55, 1.5, 1.0, -1.0, "whale"),
    ]
    for i, (cx, cy, w, h, tilt, kind) in enumerate(pics):
        R = C.rot((0, 0, 1), tilt)
        fw = 0.16
        P.append(box((cx, cy, z + 0.07), (w / 2 + fw, h / 2 + fw, 0.07), M(OAK, 0, 8 + i), r=0.04, R=R))
        P.append(box((cx, cy, z + 0.12), (w / 2, h / 2, 0.03), M(CANVAS, 0, i), r=0.01, n=1, R=R))
        CANVASES[i] = (V(cx, cy, z), w, h, R, kind)
    # pendulum wall clock in the middle, above the action
    cx, cy = 2.3, 8.7
    P.append(box((cx, cy, z + 0.2), (0.62, 1.45, 0.2), M(OAK, 1, 12), r=0.06, n=2))
    P.append(box((cx, cy + 1.55, z + 0.22), (0.72, 0.14, 0.24), M(OAK, 0, 13), r=0.05))
    P.append(box((cx, cy - 1.5, z + 0.22), (0.7, 0.1, 0.24), M(OAK, 0, 13), r=0.05))
    face = cyl_y(V(0, 0, 0), 0.5, 0.06, M(CLOCKF), seg=24)
    P.append(KT.xform(face, C.rot((1, 0, 0), 90), (cx, cy + 0.72, z + 0.42)))
    rim = cyl_y(V(0, 0, 0), 0.56, 0.05, M(BRASS), seg=24)
    P.append(KT.xform(rim, C.rot((1, 0, 0), 90), (cx, cy + 0.72, z + 0.39)))
    P.append(box((cx, cy - 0.55, z + 0.4), (0.34, 0.62, 0.02), M(SOOT), r=0.01, n=1))           # pendulum window
    P.append(cyl_y(V(cx, cy - 0.95, z + 0.43), 0.16, 0.03, M(BRASS), seg=16, R=C.rot((1, 0, 0), 90)))
    P.append(box((cx, cy - 0.45, z + 0.43), (0.02, 0.45, 0.01), M(BRASS), r=0.005, n=1))
    CANVASES["clock"] = V(cx, cy + 0.72, z + 0.45)
    return KT.bake_mat("WallDecor", merge(P), 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ the goal: a slice of cake on a plate
CAKE_R = 1.45          # wedge radius (tip to the curved back)
CAKE_A = 36.0          # wedge angle


def cake_sdf(p):
    """Local frame: base centre-ish at the origin, the tip toward -X, the iced curved back toward +X."""
    q = p.astype(np.float64)
    x, y, z = q[:, 0] + CAKE_R * 0.55, q[:, 1], q[:, 2]
    r = np.hypot(x, z)
    a = np.radians(CAKE_A / 2)
    side = np.maximum(-x * np.sin(a) + z * np.cos(a), -x * np.sin(a) - z * np.cos(a))
    body = np.maximum(np.maximum(side, r - CAKE_R), np.maximum(-y, y - 1.0))
    body = body - 0.02
    # icing: a soft cap over the top and down the curved back with drips
    icing = np.maximum(np.maximum(side - 0.02, r - CAKE_R - 0.05), np.maximum(0.96 - y, y - 1.1))
    drip = np.maximum(np.maximum(side - 0.015, np.abs(r - CAKE_R - 0.02) - 0.04),
                      np.maximum(0.98 - y - (0.18 + 0.2 * np.maximum(0, np.sin(z * 9 + 1.2))), y - 1.05))
    d = np.minimum(body, sdf.smin(icing.astype(F32), drip.astype(F32), 0.05).astype(np.float64))
    # whipped cream swirl and a cherry on top, near the back
    cc = V(CAKE_R * 0.38, 1.12, 0)
    rr = np.hypot(q[:, 0] - cc[0], q[:, 2] - cc[2])
    yy = q[:, 1] - cc[1]
    swirl = np.maximum(rr - (0.26 - yy * 0.55 + 0.03 * np.sin(np.arctan2(q[:, 2], q[:, 0] - cc[0]) * 6 + yy * 18)),
                       np.maximum(-yy, yy - 0.36))
    d = np.minimum(d, swirl)
    cherry = np.linalg.norm(q - V(cc[0] + 0.02, 1.62, 0.0), axis=1) - 0.16
    d = np.minimum(d, cherry)
    stem = sdf.cap(p, V(cc[0] + 0.02, 1.72, 0).astype(F32), V(cc[0] + 0.14, 1.98, 0.05).astype(F32), 0.018)
    return np.minimum(d, stem).astype(F32)


def cake_nodes():
    part = organic(cake_sdf, (-1.2, -0.05, -0.8), (1.25, 2.05, 0.8), 0.018, 3000, M(99), 1)

    def pf(p, n, mat):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        xx = x + CAKE_R * 0.55
        r = np.hypot(xx, z)
        sponge = C.rgb(246, 206, 150)
        col = np.tile(sponge, (len(p), 1)) * (1 + 0.06 * KT.fbm(p * 1.0, 0.05, 2, 3))[:, None]
        crumb = KT.vn(p, 0.025, 5) > 0.55
        col[crumb] *= 0.86
        # two jam-and-cream fillings
        for yc in (0.34, 0.67):
            cream = np.abs(y - yc) < 0.055
            jam = np.abs(y - yc) < 0.022
            col[cream] = C.rgb(255, 246, 230)
            col[jam] = C.rgb(214, 40, 70)
        rough = np.full(len(p), 0.85)
        ic = (y > 0.95) | ((r > CAKE_R - 0.0) & (y > 0.6)) | (y > 1.0)
        ic &= ~((np.abs(n[:, 1]) < 0.4) & (r < CAKE_R - 0.06) & (y < 0.97))
        col[ic] = C.rgb(255, 120, 158) * (1 + 0.04 * KT.vn(p[ic], 0.1, 7))[:, None]
        rough[ic] = 0.22
        cc = V(CAKE_R * 0.38, 1.12, 0)
        sw = (np.hypot(x - cc[0], z) < 0.34) & (y > 1.1) & (y < 1.5)
        col[sw] = C.rgb(255, 250, 240)
        rough[sw] = 0.5
        ch = np.linalg.norm(p - V(cc[0] + 0.02, 1.62, 0), axis=1) < 0.19
        col[ch] = C.rgb(220, 20, 50)
        rough[ch] = 0.12
        stem = y > 1.76
        col[stem] = C.rgb(96, 120, 50)
        return dict(col=col, rough=rough)

    def hf(p, n, mat):
        return 0.004 * KT.vn(p, 0.03, 9)
    cake = KT.bake_mat("CakeSlice", part, 512, pf, hf, hscale=1.0)
    cake["sheen"] = 0.4
    plate = lathe([(0.0, 0.0), (0.55, 0.0), (0.6, 0.04), (0.62, 0.06), (0.92, 0.14), (0.95, 0.19), (0.9, 0.2),
                   (0.6, 0.1), (0.0, 0.1)], (0, 0, 0), M(CERAMIC, 0, 1), 40)

    def pp(p, n, mat):
        r = np.hypot(p[:, 0], p[:, 2])
        col = np.tile(C.rgb(244, 238, 222), (len(p), 1))
        band = (r > 0.74) & (r < 0.86)
        col[band] = C.rgb(48, 64, 104)
        gold = (r > 0.88) & (r < 0.9)
        col[gold] = C.rgb(200, 150, 70)
        return dict(col=col, rough=np.where(band, 0.25, 0.18))
    plate_nd = KT.bake_mat("Plate", plate, 256, pp)
    return [cake, plate_nd]


# ------------------------------------------------------------------ the knitted rug: the playable Rug prop (11.8 x 0.2 x 3.0, Layout x -1.9)
def rug_node(cx=-1.9, cz=0.2, L=11.8, Wd=3.0, T=0.2):
    col, h, rough = TX.knit()
    nu, nv = 59, 16
    us = np.linspace(-L / 2, L / 2, nu + 1)
    vs = np.linspace(-Wd / 2, Wd / 2, nv + 1)
    v, uv, f = [], [], []
    for i, a in enumerate(us):
        for j, b in enumerate(vs):
            edge = min(L / 2 - abs(a), Wd / 2 - abs(b))
            yy = 0.03 + (T - 0.03) * smoothstep(0.0, 0.18, edge) + 0.012 * np.sin(a * 1.3 + b * 2.1)
            v.append((cx + a, yy, cz + b))
            uv.append(((a + L / 2) / 1.2, (b + Wd / 2) / Wd * 0.999))
    for i in range(nu):
        for j in range(nv):
            k = i * (nv + 1) + j
            f += [(k, k + 1, k + nv + 1), (k + 1, k + nv + 2, k + nv + 1)]
    nd = KT.planar("Rug", v, f, np.array(uv), col, h, rough, su=1.2, sv=Wd, hscale=1.0)
    nd["wrap"] = True
    nd["sheen"] = 0.6
    return nd


# ------------------------------------------------------------------ foreground: his little side table by the camera
FG = V(-4.9, 0, 13.4)


def foreground_node(c=FG):
    P = []
    top = 2.35
    P.append(cyl_y(V(c[0], top - 0.14, c[2]), 1.15, 0.14, M(OAK, 0, 14), seg=28))
    P.append(cyl_y(V(c[0], 0.3, c[2]), 0.13, top - 0.44, M(OAK, 1, 15), seg=12, r_top=0.1))
    for k in range(3):
        a = np.radians(k * 120 + 30)
        P.append(box((c[0] + np.cos(a) * 0.5, 0.18, c[2] + np.sin(a) * 0.5), (0.5, 0.1, 0.09), M(OAK, 0, 16), r=0.05,
                     R=C.rot((0, 1, 0), -np.degrees(a))))
    # teacup on its saucer, a ball of saffron yarn with two needles, a closed book
    cx, cz = c[0] + 0.35, c[2] - 0.25
    P.append(lathe([(0.0, 0), (0.42, 0), (0.46, 0.05), (0.0, 0.06)], (cx, top, cz), M(CERAMIC, 0, 1), 24))
    P.append(lathe([(0.0, 0.05), (0.18, 0.05), (0.26, 0.2), (0.28, 0.42), (0.25, 0.42), (0.0, 0.36)], (cx, top, cz),
                   M(CERAMIC, 0, 1), 24))
    P.append(KT.setmat(C.M.sphere((c[0] - 0.45, top + 0.36, c[2] + 0.1), 0.36, 16, 10), M(YARN, 0, 0)))
    for s in (-1, 1):
        P.append(cyl_y(V(c[0] - 0.45 + 0.08 * s, top + 0.2, c[2] + 0.1), 0.03, 1.3, M(OAK, 1, 17), seg=6,
                       R=C.rot((0, 0, 1), 30 * s + 10) @ C.rot((1, 0, 0), -15)))
    P.append(box((c[0] + 0.1, top + 0.08, c[2] + 0.55), (0.45, 0.08, 0.32), M(BOOK, 0, 1), r=0.02, n=1,
                 R=C.rot((0, 1, 0), 15)))
    return KT.bake_mat("Foreground", merge(P), 512, paint, height, hscale=1.0)


def window_view_node():
    col = TX.window_view()
    zl, zr = WIN_Z
    yb, yt = WIN_Y
    xv = X0 - 2.4
    v = [(xv, yb - 4.0, zl - 9.0), (xv, yb - 4.0, zr + 9.0), (xv, yt + 3.0, zl - 9.0), (xv, yt + 3.0, zr + 9.0)]
    f = [(0, 2, 1), (1, 2, 3)]
    nd = C.flat("WindowView", v, f, (1, 1, 1))
    nd["uv"] = np.array([(1.0, 1.0), (0.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    nd["col"] = np.clip(col, 0, 1).astype(np.float32)
    nd["rgb"] = (np.clip(col, 0, 1) * 255).astype(np.uint8)
    nd["emissive"] = 2.2
    return nd


# ------------------------------------------------------------------ painting (all baked nodes share these)
PAL_BOOK = [C.rgb(*c) for c in ((132, 46, 40), (48, 64, 104), (196, 150, 60), (70, 98, 72), (214, 200, 170),
                                (110, 70, 46), (160, 84, 60), (60, 80, 92), (150, 120, 150), (30, 36, 52))]
YARN_C = [C.rgb(214, 150, 46), C.rgb(196, 112, 100), C.rgb(64, 84, 130), C.rgb(226, 214, 190)]


def worley2(p, cell, seed=0):
    q = np.asarray(p, np.float64) / cell
    i = np.floor(q).astype(np.int64)
    f1 = np.full(len(q), 9.0)
    f2 = np.full(len(q), 9.0)
    idv = np.zeros(len(q))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + [dx, dy, dz]
                h = lambda s: KT.hash1(c[:, 0] * 7.13 + c[:, 1] * 3.71 + c[:, 2] * 1.37, s + seed)  # noqa: E731
                d = np.sqrt(((c + np.stack([h(1), h(2), h(3)], 1) - q) ** 2).sum(1))
                m = d < f1
                f2 = np.where(m, f1, np.minimum(f2, d))
                idv = np.where(m, h(4), idv)
                f1 = np.where(m, d, f1)
    return f1, f2, idv


def axis_of(mat):
    return np.eye(3)[mat % 4 if np.isscalar(mat) else 0]


def _canvas_local(p, key):
    c, w, h, R, kind = CANVASES[key]
    loc = (p - c) @ R
    return loc[:, 0] / w + 0.5, loc[:, 1] / h + 0.5, kind


def paint_canvas(p, piece):
    s, t, kind = _canvas_local(p, piece)
    col = np.zeros((len(p), 3))
    nz = KT.fbm(p * 1.0, 0.08, 2, piece)
    if kind == "sea":
        hz = 0.42
        sky = KT.mix(C.rgb(250, 196, 120), C.rgb(120, 150, 180), smoothstep(hz, 1.0, t))
        sea = KT.mix(C.rgb(40, 92, 108), C.rgb(70, 130, 140), smoothstep(0.0, hz, t))
        sea = sea * (1 + 0.15 * np.sin(s * 40 + t * 90 + nz * 6))[:, None]
        col = np.where((t > hz)[:, None], sky, sea)
        cliff = (t < hz + 0.22 * smoothstep(0.62, 0.95, s) + 0.02 * np.sin(s * 30)) & (s > 0.62)
        col[cliff] = C.rgb(86, 76, 70)
        tower = (np.abs(s - 0.8) < 0.028 - (t - 0.6) * 0.03) & (t > 0.55) & (t < 0.86)
        col[tower] = np.where(((t[tower] * 22).astype(int) % 2 == 0)[:, None], C.rgb(240, 232, 214), C.rgb(170, 40, 44))
        lampm = np.hypot(s - 0.8, (t - 0.89) * 0.75) < 0.03
        col[lampm] = C.rgb(255, 230, 150)
        sun = np.hypot((s - 0.3), (t - hz - 0.12) * 0.75) < 0.07
        col[sun] = C.rgb(255, 236, 190)
    elif kind == "boat":
        col = KT.mix(C.rgb(232, 222, 196), C.rgb(200, 210, 210), t)
        hull = (t > 0.25) & (t < 0.36) & (np.abs(s - 0.5) < 0.32 - (0.36 - t) * 1.2)
        col[hull] = C.rgb(48, 64, 104)
        sail = (s > 0.5) & (s < 0.5 + (0.8 - t) * 0.6) & (t > 0.38) & (t < 0.8)
        col[sail] = C.rgb(196, 116, 92)
        sail2 = (s < 0.48) & (s > 0.48 - (0.72 - t) * 0.5) & (t > 0.38) & (t < 0.72)
        col[sail2] = C.rgb(244, 238, 222)
        mast = (np.abs(s - 0.49) < 0.01) & (t > 0.3) & (t < 0.84)
        col[mast] = C.rgb(60, 44, 34)
        waves = (t < 0.25) & (np.sin(s * 50 + np.sin(t * 40) * 2) > 0.3 + t * 2)
        col[waves] = C.rgb(80, 130, 150)
    elif kind == "whale":
        col = KT.mix(C.rgb(60, 100, 120), C.rgb(30, 60, 84), t)
        body = ((s - 0.5) / 0.32) ** 2 + ((t - 0.5) / 0.2) ** 2 < 1
        col[body] = C.rgb(150, 170, 186)
        belly = body & (t < 0.42)
        col[belly] = C.rgb(220, 226, 226)
        tail = (s > 0.78) & (s < 0.92) & (np.abs(t - 0.62 - (s - 0.78) * 1.4) < 0.08)
        col[tail] = C.rgb(150, 170, 186)
        eye = np.hypot(s - 0.3, t - 0.52) < 0.018
        col[eye] = C.rgb(20, 20, 30)
        spout = (np.abs(s - 0.32) < 0.02 + (t - 0.7) * 0.15) & (t > 0.7) & (t < 0.9)
        col[spout] = C.rgb(230, 240, 244)
    # varnish, craquelure, brush texture
    col = col * (1 + 0.06 * nz)[:, None]
    col = col * C.rgb(250, 236, 205)
    return col


def paint(p, n, mat):
    N = len(p)
    mid = mat // 1000
    piece = (mat % 1000) // 4
    axis = mat % 4
    col = np.zeros((N, 3)) + 0.5
    rough = np.full(N, 0.7)
    metal = np.zeros(N)
    nz = KT.fbm(p, 0.6, 3, 1)
    for m in np.unique(mid):
        S = mid == m
        q = p[S]
        if m in (CREAM, DUCK):
            base = C.rgb(226, 212, 182) if m == CREAM else C.rgb(124, 152, 150)
            br = KT.vn(q * np.array([0.25, 6.0, 0.25]), 0.5, 3) * 0.03
            c = base * (1 + br + 0.03 * nz[S])[:, None]
            chip = KT.fbm(q, 0.3, 3, 5) > 0.62
            c[chip] = C.rgb(150, 110, 72)
            grime = smoothstep(0.6, 0.0, q[:, 1]) * 0.15
            c *= (1 - grime)[:, None]
            col[S] = c
            rough[S] = np.where(chip, 0.7, 0.5)
        elif m in (OAK, LOG):
            ax = np.array([np.eye(3)[a] for a in axis[S]])
            g = np.zeros(len(q))
            fig = np.zeros(len(q))
            for a in range(3):
                sel = axis[S] == a
                if sel.any():
                    g[sel], fig[sel] = KT.wood(q[sel], np.eye(3)[a], seed=int(a + 3), ring=6.0)
            base = C.rgb(84, 54, 34) if m == OAK else C.rgb(70, 50, 36)
            c = base * (1 + 0.18 * fig - 0.35 * g)[:, None]
            if m == LOG:
                c = c * (1 + 0.3 * KT.vn(q, 0.05, 2))[:, None]
            col[S] = c
            rough[S] = 0.55 + 0.2 * g
            del ax
        elif m in (STONE, HEARTH):
            f1, f2, idv = worley2(q * np.array([1.0, 1.4, 1.0]), 0.5, 3 if m == STONE else 8)
            edge = f2 - f1
            mort = smoothstep(0.12, 0.04, edge)
            tones = np.array([C.rgb(128, 132, 136), C.rgb(150, 142, 126), C.rgb(108, 112, 120), C.rgb(162, 156, 146),
                              C.rgb(120, 110, 100)])
            if m == HEARTH:
                tones = tones * 0.75
            tcol = tones[(idv * 5).astype(int) % 5]
            tcol = tcol * (1 + 0.12 * KT.fbm(q, 0.1, 3, 4))[:, None]
            soot = smoothstep(3.0, 1.4, q[:, 1]) * np.exp(-((q[:, 0] - FX) / 2.0) ** 2) * 0.4
            c = KT.mix(tcol, np.tile(C.rgb(176, 168, 150), (len(q), 1)), mort)
            col[S] = c * (1 - soot)[:, None]
            rough[S] = 0.9
        elif m == BRASS:
            tarn = np.clip(KT.fbm(q, 0.15, 3, 6) * 0.8 + 0.2, 0, 1)
            col[S] = C.rgb(200, 150, 70) * (1 - 0.35 * tarn)[:, None]
            rough[S] = 0.28 + 0.3 * tarn
            metal[S] = 1.0
        elif m == IRON:
            col[S] = C.rgb(38, 36, 34) * (1 + 0.2 * nz[S])[:, None]
            rough[S] = 0.6
            metal[S] = 0.6
        elif m == SOOT:
            col[S] = C.rgb(26, 21, 18) * (1 + 0.3 * KT.fbm(q, 0.2, 2, 7))[:, None]
            rough[S] = 0.95
        elif m == BOOK:
            pc = piece[S]
            c = np.array([PAL_BOOK[int(k) % len(PAL_BOOK)] for k in pc]) * (1 + 0.08 * nz[S])[:, None]
            nn = n[S]
            pages = (np.abs(nn[:, 1]) > 0.7) | (nn[:, 2] < -0.7)
            c[pages] = C.rgb(222, 208, 176) * (1 + 0.05 * np.sin(q[pages, 0] * 300))[:, None]
            # gold bands near the spine ends
            for k in np.unique(pc):
                bi = [b for b in BOOKS if b[0] == k]
                if not bi:
                    continue
                _, cc, hh, kind = bi[0]
                sk = (pc == k) & (nn[:, 2] > 0.7)
                if kind == "up":
                    rel = (q[sk, 1] - cc[1]) / hh[1]
                    band = (np.abs(np.abs(rel) - 0.78) < 0.04) | (np.abs(rel - 0.35) < 0.08) * (k % 3 == 0)
                    idx = np.flatnonzero(sk)[band]
                    c[idx] = C.rgb(206, 166, 84)
            col[S] = c
            rough[S] = np.where(pages, 0.85, 0.6)
        elif m == CANVAS:
            out = np.zeros((len(q), 3))
            for k in np.unique(piece[S]):
                sk = piece[S] == k
                out[sk] = paint_canvas(q[sk], int(k))
            col[S] = out
            rough[S] = 0.4
        elif m == CLOCKF:
            cc = CANVASES["clock"]
            dx, dy = q[:, 0] - cc[0], q[:, 1] - cc[1]
            r = np.hypot(dx, dy)
            a = np.arctan2(dx, dy)
            c = np.tile(C.rgb(240, 230, 204), (len(q), 1))
            tick = (r > 0.38) & (r < 0.46) & (np.abs(((a / (2 * np.pi) * 12) + 0.5) % 1 - 0.5) < 0.07)
            c[tick] = C.rgb(40, 36, 34)
            for ang, ln, w in ((np.radians(-60), 0.26, 0.03), (np.radians(40), 0.38, 0.018)):
                along = dx * np.sin(ang) + dy * np.cos(ang)
                perp = np.abs(dx * np.cos(ang) - dy * np.sin(ang))
                c[(along > -0.04) & (along < ln) & (perp < w)] = C.rgb(30, 28, 30)
            c[r < 0.04] = C.rgb(30, 28, 30)
            col[S] = c
            rough[S] = 0.35
        elif m == GLASS:
            col[S] = C.rgb(80, 120, 96)
            rough[S] = 0.06
        elif m == CERAMIC:
            if (piece[S] == 1).all():
                col[S] = C.rgb(244, 238, 222)
            else:
                stripe = ((q[:, 1] - MANTEL_Y) * 3.2).astype(int) % 2 == 0
                col[S] = np.where(stripe[:, None], C.rgb(240, 232, 212), C.rgb(48, 64, 104))
            rough[S] = 0.25
        elif m == LEAF:
            h1 = KT.vn(q, 0.18, 12)
            dry = smoothstep(0.1, 0.5, h1) + (q[:, 1] < 0.3)
            green = C.rgb(70, 104, 48) * (1 + 0.15 * KT.vn(q, 0.05, 13))[:, None]
            c = KT.mix(green, np.tile(C.rgb(176, 140, 60), (len(q), 1)), np.clip(dry, 0, 1) * 0.85)
            col[S] = c
            rough[S] = 0.55
        elif m == POT:
            crust = smoothstep(0.3, 0.7, KT.fbm(q, 0.1, 3, 14)) * 0.6
            col[S] = KT.mix(np.tile(C.rgb(160, 88, 58), (len(q), 1)), np.tile(C.rgb(220, 214, 196), (len(q), 1)),
                            crust)
            rough[S] = 0.85
        elif m == SOIL:
            col[S] = C.rgb(96, 74, 56) * (1 + 0.3 * KT.vn(q, 0.03, 15))[:, None]
            rough[S] = 1.0
        elif m == LINEN:
            # curtains: navy ticking stripes (vertical)
            zz = q[:, 2]
            stripe = (np.abs(((zz * 1.1) % 1.0) - 0.5) < 0.1) | (np.abs(((zz * 1.1 + 0.25) % 1.0) - 0.5) < 0.035)
            c = np.tile(C.rgb(46, 60, 96), (len(q), 1)) * (1 + 0.06 * KT.vn(q * np.array([1, 20, 1]), 0.3, 16))[:, None]
            c[stripe] = C.rgb(214, 204, 178)
            hem = q[:, 1] < 0.6
            c[hem] *= 0.85
            col[S] = c
            rough[S] = 0.95
        elif m == ROPE:
            col[S] = C.rgb(176, 148, 104) * (0.85 + 0.15 * np.sin(q[:, 2] * 60 + q[:, 1] * 60))[:, None]
            rough[S] = 0.9
        elif m == WICKER:
            a = np.arctan2(q[:, 2] - 12.8, q[:, 0] + 3.6)
            weave = np.sin(a * 40) * np.sin(q[:, 1] * 40)
            col[S] = C.rgb(170, 126, 76) * (0.8 + 0.2 * weave)[:, None]
            rough[S] = 0.8
        elif m == YARN:
            pc = piece[S]
            c = np.array([YARN_C[int(k) % 4] for k in pc])
            strand = np.sin((q[:, 0] * 0.7 + q[:, 1] * 0.5 + q[:, 2] * 0.3) * 60)
            col[S] = c * (0.8 + 0.2 * strand)[:, None]
            rough[S] = 0.95
        elif m == WAX:
            col[S] = C.rgb(240, 230, 206)
            rough[S] = 0.5
        elif m == SHELL:
            stripe = 0.5 + 0.5 * np.sin(q[:, 0] * 30 + q[:, 2] * 10)
            col[S] = KT.mix(np.tile(C.rgb(240, 214, 190), (len(q), 1)), np.tile(C.rgb(214, 150, 130), (len(q), 1)),
                            stripe * 0.6)
            rough[S] = 0.35
        elif m == PAPER:
            col[S] = C.rgb(200, 186, 150) * (1 - 0.3 * (np.abs(KT.fbm(q, 0.05, 2, 17)) > 0.3))[:, None]
            rough[S] = 0.5
        elif m == FELT:
            col[S] = C.rgb(40, 52, 80)
            rough[S] = 1.0
    return dict(col=col, rough=rough, metal=metal)


def height(p, n, mat):
    mid = mat // 1000
    axis = mat % 4
    h = 0.002 * KT.fbm(p, 0.08, 2, 21)
    for m in np.unique(mid):
        S = mid == m
        q = p[S]
        if m in (OAK, LOG):
            g = np.zeros(len(q))
            for a in range(3):
                sel = axis[S] == a
                if sel.any():
                    g[sel], _ = KT.wood(q[sel], np.eye(3)[a], seed=int(a + 3), ring=6.0)
            h[S] += -0.006 * g
        elif m in (STONE, HEARTH):
            f1, f2, _ = worley2(q * np.array([1.0, 1.4, 1.0]), 0.5, 3 if m == STONE else 8)
            h[S] += 0.06 * smoothstep(0.02, 0.25, f2 - f1) + 0.01 * KT.fbm(q, 0.08, 2, 22)
        elif m in (CREAM, DUCK):
            h[S] += 0.0015 * KT.vn(q * np.array([0.25, 6.0, 0.25]), 0.5, 3) - 0.004 * (KT.fbm(q, 0.3, 3, 5) > 0.62)
        elif m == LINEN:
            h[S] += 0.002 * np.sin(q[:, 1] * 90) * np.sin(q[:, 2] * 90)
        elif m == WICKER:
            a = np.arctan2(q[:, 2] - 12.8, q[:, 0] + 3.6)
            h[S] += 0.02 * np.sin(a * 40) * np.sin(q[:, 1] * 40)
        elif m == YARN:
            h[S] += 0.012 * np.sin((q[:, 0] * 0.7 + q[:, 1] * 0.5 + q[:, 2] * 0.3) * 60)
        elif m == ROPE:
            h[S] += 0.01 * np.sin(q[:, 2] * 60 + q[:, 1] * 60)
    return h


# ------------------------------------------------------------------ main
def shadow_only():
    """Behind the camera: the front wall closes the room so the sun only comes in through the window."""
    v = [(X0, 0, Z1), (X1, 0, Z1), (X0, CEIL, Z1), (X1, CEIL, Z1)]
    nd = C.flat("FrontWall", v, [(0, 1, 2), (1, 3, 2)], C.rgb(140, 156, 126))
    return nd


def build(only=None):
    steps = [("floor", floor_nodes), ("walls", wall_nodes), ("trim", lambda: [trim_node()]),
             ("fireplace", lambda: [fireplace_node(), fire_node()]), ("shelf", lambda: [shelf_node()]),
             ("curtains", lambda: [curtain_node()]), ("lamp", lamp_nodes), ("decor", lambda: [walldecor_node()]),
             ("cake", cake_nodes), ("rug", lambda: [rug_node()]), ("foreground", lambda: [foreground_node()]),
             ("view", lambda: [window_view_node()]), ("front", lambda: [shadow_only()])]
    path = os.path.join(C.OUT, "room_nodes.pkl")
    nodes = pickle.load(open(path, "rb")) if (only and os.path.exists(path)) else {}
    for key, fn in steps:
        if only and key not in only:
            continue
        print(key, flush=True)
        for nd in fn():
            nodes[nd["name"]] = nd
    pickle.dump(nodes, open(path, "wb"))
    tris = sum(len(nd["f"]) for k, nd in nodes.items() if k not in ("FrontWall",))
    print(f"room: {len(nodes)} nodes, {tris} tris")
    return nodes


if __name__ == "__main__":
    build(sys.argv[1:] or None)
