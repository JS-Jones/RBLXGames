#!/usr/bin/env python3
"""Mortimer's cottage living room (game 009). Owner: world-builder. Our own room (design/decisions.md 7).

FRAME = WORLD: Roblox studs, +Y up, floor top y = 0, the play camera looks toward -Z. Matches the engineer's Room
shell (Sim/Props.luau): back wall face z = -5, left wall face x = -10. The play space (chair at x 9.4, table at -4.2,
the rug, the crate, the books, the hanging lamp on the beam at z 0.2, the fork along the back wall) is left free.

Look (owner, 2027-01-01): a stylised, grown-up cosy cottage in bright daylight (animated-feature style, not a nursery). Chunky, slightly wonky,
rounded shapes; flat colours from a limited palette (sage, cream, honey, brick, navy, brass) with a soft two-tone shade; no photo
grain, stains or stone noise. Pink is
reserved for the cake. The wall behind the play plane stays calm and lighter than the characters.

Layout, left to right as the camera sees it:
  left wall   plain, one framed lighthouse picture; a shallow muted-teal bookcase in the back corner (books brick,
              mustard, teal, navy), a trailing plant on top
  back wall   warm sage wallpaper with a quiet tone-on-tone sprig over clean cream wainscoting; ONE big window
              (x -5.5 .. -0.5, y 5.6 .. 9.2, deep cream frame, six panes, a deep sill with a plant) with short mustard
              cafe curtains (scalloped brick hem, tied back) on a wooden rod, a bright day outside (sky, sea, hills,
              his little lighthouse); a handsome pendulum clock at (3.1, 8.9) over the keepsake shelf (House.luau)
  right       a brass floor lamp behind the chair; a rounded fireplace of big slate and sandstone blocks with a small
              friendly fire, a chunky oak mantel; MantelDecor (his own, hidden in the other houses): a striped
              lighthouse model, a photo and a ship's wheel above
  right half  two framed sea pictures (x 26, 29); the Nook flat to the back wall between x 20 and 31: a brass
              porthole, a wall coat rack with a mustard raincoat and a navy scarf, a tall plant, a narrow hall table
              with a lamp
  end wall    x 33: the WallPhone in profile (box centre (32.4, 6.6, 1.6), hook pointing left, empty)
  ceiling     low, cream boards, warm mid-brown beams (one is the lamp's beam at z 0.2, y 11.0 .. 11.8)
  floor       wide honey-yellow planks running toward the camera
  foreground  his little side table with a teacup and his knitting, by the camera on the left (out of focus)
Also here: the hero cake slice with its plate. No rug (owner, 2027-01-01). The floor from x -9 to 32, z -4.6 to 4
stays clear for the chair's travel: every scenery piece stays behind z -4.62 (CLEAR).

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
X0, X1, Z0, Z1 = -10.0, 33.0, -5.0, 27.0
CEIL, WAIN = 11.8, 3.6
FX = 16.0                      # fireplace centre x
WIN_X = (-5.5, -0.5)           # the big window opening on the back wall
WIN_Y = (5.6, 9.2)
WIN_D = 0.7                    # its depth (the wall's thickness at the window)
PHONE = V(32.4, 6.6, 1.6)      # the wall telephone's box centre, on the right end wall (x 33), in the play plane
CLEAR = (-9.0, 32.0, -4.6, 4.0)  # floor kept clear for the chair's travel (x0, x1, z0, z1): scenery stays behind z -4.62
LAMP = V(-8.1, 0, 5.4)

# material ids (mat = id * 1000 + piece * 4 + grain axis)
CREAM, OAK, STONE, BRASS, IRON, SOOT, DUCK, BOOK, CANVAS, CLOCKF, GLASS, CERAMIC, LEAF, POT, SOIL, LOG, LINEN, ROPE, \
    WICKER, YARN, WAX, SHELL, FELT, PAPER, HEARTH, TOY = range(1, 27)
TOY_C = [(168, 72, 54), (214, 166, 72), (48, 64, 104), (70, 128, 124), (150, 96, 58), (236, 224, 198)]


def M(mid, axis=0, piece=0):
    return mid * 1000 + piece * 4 + axis


def crook(a=1.0):
    return rotm(RNG.normal(0, 0.6 * a), RNG.normal(0, 0.6 * a), RNG.normal(0, 0.8 * a))


# ------------------------------------------------------------------ floor
def floor_nodes():
    col, h, rough = TX.floor_atlas()
    bw, gap, L = 2.4, 0.05, 12.8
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
                tilt = RNG.normal(0, 0.004)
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
    gaps = C.flat("FloorGaps", gv, gf, C.rgb(150, 88, 40), rough=0.9)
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
    S = 6.0
    nodes = []
    xl, xr = WIN_X
    yb, yt = WIN_Y
    back = [quad((X0, WAIN, Z0), (xl - X0, 0, 0), (0, CEIL - WAIN, 0)),
            quad((xr, WAIN, Z0), (X1 - xr, 0, 0), (0, CEIL - WAIN, 0)),
            quad((xl, WAIN, Z0), (xr - xl, 0, 0), (0, yb - WAIN, 0)),
            quad((xl, yt, Z0), (xr - xl, 0, 0), (0, CEIL - yt, 0))]
    nodes.append(wall_planar("WallBack", back, wp, S, S, lambda p: (p[0] / S, -p[1] / S)))
    nodes.append(wall_planar("WallLeft", [quad((X0, WAIN, Z0), (0, 0, Z1 - Z0), (0, CEIL - WAIN, 0))], wp, S, S,
                             lambda p: (-p[2] / S, -p[1] / S)))
    nodes.append(wall_planar("WallRight", [quad((X1, WAIN, Z0), (0, 0, Z1 - Z0), (0, CEIL - WAIN, 0))], wp, S, S,
                             lambda p: (p[2] / S, -p[1] / S)))
    bw, bh = 1.6, 3.2
    fa, fb = FX - FB_W / 2, FX + FB_W / 2          # the firebox opening (the fireplace is set into the wall)
    zw = Z0 + 0.08
    wain = [quad((X0, 0, zw), (fa - X0, 0, 0), (0, WAIN, 0)), quad((fb, 0, zw), (X1 - fb, 0, 0), (0, WAIN, 0)),
            quad((fa, FB_H, zw), (FB_W, 0, 0), (0, WAIN - FB_H, 0))]
    nodes.append(wall_planar("WainBack", wain, bb, bw, bh, lambda p: (p[0] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    nodes.append(wall_planar("WainLeft", [quad((X0 + 0.08, 0, Z0), (0, 0, Z1 - Z0), (0, WAIN, 0))], bb, bw, bh,
                             lambda p: (-p[2] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    nodes.append(wall_planar("WainRight", [quad((X1 - 0.08, 0, Z0), (0, 0, Z1 - Z0), (0, WAIN, 0))], bb, bw, bh,
                             lambda p: (p[2] / bw, (WAIN - p[1]) / WAIN * 0.999)))
    ceil = wall_planar("Ceiling", [quad((X0, CEIL, Z0), (X1 - X0, 0, 0), (0, 0, Z1 - Z0))], bb, bw, bh,
                       lambda p: (p[0] / bw, p[2] / bh))
    ceil["rgb"] = (ceil["rgb"].astype(float) * 0.96).astype(np.uint8)
    nodes.append(ceil)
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
    # the big window on the back wall: a deep cream frame, a deep sill, glazing bars (three by two panes)
    xl, xr = WIN_X
    yb, yt = WIN_Y
    xc, yc = (xl + xr) / 2, (yb + yt) / 2
    hw, hh = (xr - xl) / 2, (yt - yb) / 2
    zb = Z0 - WIN_D
    for sx in (-1, 1):                                    # jambs through the wall and a face frame
        P.append(box((xc + sx * (hw + 0.09), yc, Z0 - WIN_D / 2 + 0.06), (0.1, hh + 0.1, WIN_D / 2 + 0.06), cr, r=0.04))
        P.append(box((xc + sx * (hw + 0.22), yc, Z0 + 0.07), (0.2, hh + 0.32, 0.07), cr, r=0.06))
    P.append(box((xc, yt + 0.1, Z0 - WIN_D / 2 + 0.06), (hw + 0.1, 0.1, WIN_D / 2 + 0.06), cr, r=0.04))
    P.append(box((xc, yt + 0.32, Z0 + 0.07), (hw + 0.42, 0.2, 0.07), cr, r=0.06))
    P.append(box((xc, yb - 0.08, Z0 - WIN_D / 2 + 0.1), (hw + 0.5, 0.1, WIN_D / 2 + 0.28), cr, r=0.05))   # deep sill
    P.append(box((xc, yb - 0.32, Z0 + 0.1), (hw + 0.3, 0.14, 0.08), cr, r=0.04))
    zg = zb + 0.12
    for k in (1, 2):
        P.append(box((xl + (xr - xl) * k / 3, yc, zg), (0.055, hh, 0.06), cr, r=0.02))
    P.append(box((xc, yb + (yt - yb) * 0.55, zg), (hw, 0.055, 0.06), cr, r=0.02))
    # a plant pot on the sill
    px, pz = xc + 1.3, Z0 - 0.2
    P.append(lathe([(0.0, 0), (0.24, 0), (0.3, 0.42), (0.34, 0.44), (0.34, 0.54), (0.0, 0.54)], (px, yb + 0.02, pz),
                   M(POT), 16))

    def sill_plant(pp):
        q = pp.astype(np.float64)
        d = np.full(len(q), 9.0)
        for (ox, oy, oz, rx, ry) in ((0, 0.95, 0, 0.3, 0.42), (-0.32, 0.8, 0.02, 0.26, 0.3), (0.3, 0.78, -0.02, 0.24, 0.32),
                                     (0.1, 1.25, 0.0, 0.2, 0.3)):
            e = np.sqrt(((q[:, 0] - px - ox) / rx) ** 2 + ((q[:, 1] - yb - oy) / ry) ** 2 + ((q[:, 2] - pz - oz) / 0.2) ** 2)
            d = np.minimum(d, (e - 1) * 0.2)
        return d.astype(F32)
    P.append(organic(sill_plant, (px - 0.7, yb + 0.4, pz - 0.3), (px + 0.6, yb + 1.6, pz + 0.3), 0.04, 900, M(LEAF), 2))
    # the wooden curtain rod over the window, with ball finials
    ry = yt + 0.7
    P.append(cyl_y(V(xl - 0.95, ry, Z0 + 0.3), 0.07, (xr - xl) + 1.9, M(OAK, 2), seg=10, R=C.rot((0, 0, 1), -90)))
    for xx in (xl - 1.0, xr + 1.0):
        P.append(KT.setmat(C.M.sphere((xx, ry, Z0 + 0.3), 0.15, 10, 6), M(OAK, 2)))
        P.append(box((xx - np.sign(xx - xc) * 0.2, ry, Z0 + 0.15), (0.05, 0.05, 0.15), M(OAK, 0), r=0.02))
    # dark oak ceiling beams (z 0.2 is the hanging lamp's beam)
    for i, zbm in enumerate((-4.3, 0.2, 6.2, 12.4, 18.6, 24.8)):
        R = rotm(0, RNG.normal(0, 0.15), RNG.normal(0, 0.2))
        P.append(box(((X0 + X1) / 2, CEIL - 0.4, zbm), (L / 2 + 0.05, 0.4, 0.5), M(OAK, 0, i), r=0.16, R=R))
    part = merge(P)

    return KT.bake_mat("Trim", part, 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ fireplace and mantel
FIRE_C = V(FX, 0, Z0)
FB_W, FB_H = 2.9, 2.5         # firebox opening (cut into the wainscot; the firebox sits behind the wall)
FB_D = 1.1                    # firebox depth behind the wall face
MANTEL_Y = 5.0
FRONT = -4.62                 # nothing of the fireplace comes further forward (the chair's path)


def lathe(profile, c, mat, seg=20):
    p = K.lathe(profile, seg, origin=tuple(c), axis=(0, 1, 0), mat=mat)
    return KT.outward(p)


def fireplace_node():
    """Set into the wall: a shallow stone facing, the firebox recessed behind the wall, a thin hearth, a shallow
    mantel. Nothing comes further forward than FRONT."""
    P = []
    st = M(STONE)
    z = Z0
    fd = FRONT - z                                # facing depth in front of the wall (0.38)
    jw = (6.0 - FB_W) / 2
    for sx in (-1, 1):
        cx = FX + sx * (FB_W / 2 + jw / 2)
        P.append(box((cx, (MANTEL_Y) / 2, z + fd / 2), (jw / 2, MANTEL_Y / 2, fd / 2), st, r=0.12, n=3))
    P.append(box((FX, FB_H + (MANTEL_Y - FB_H) / 2, z + fd / 2), (FB_W / 2 + 0.05, (MANTEL_Y - FB_H) / 2, fd / 2), st,
                 r=0.12, n=3))
    # the firebox behind the wall: back, sides, top and its own hearth floor
    so = M(SOOT)
    P.append(box((FX, FB_H / 2, z - FB_D), (FB_W / 2, FB_H / 2 + 0.05, 0.06), so, r=0.02))
    for sx in (-1, 1):
        P.append(box((FX + sx * FB_W / 2, FB_H / 2, z - FB_D / 2), (0.06, FB_H / 2, FB_D / 2), so, r=0.02))
    P.append(box((FX, FB_H, z - FB_D / 2), (FB_W / 2, 0.06, FB_D / 2), so, r=0.02))
    P.append(box((FX, 0.03, z - FB_D / 2), (FB_W / 2, 0.03, FB_D / 2), M(HEARTH), r=0.01, n=1))
    # a thin hearth strip in front, flush with the facing
    P.append(box((FX, 0.05, z + fd / 2), (3.3, 0.05, fd / 2), M(HEARTH), r=0.03, n=1))
    # a shallow oak mantel shelf on two small corbels
    P.append(box((FX, MANTEL_Y + 0.25, z + fd / 2), (3.4, 0.25, fd / 2), M(OAK, 0, 1), r=0.1, n=2))
    for sx in (-1, 1):
        P.append(box((FX + sx * 2.6, MANTEL_Y - 0.3, z + fd / 2), (0.2, 0.3, fd / 2 - 0.02), M(OAK, 1, 2), r=0.05))
    lg = M(LOG, 0)
    zf = z - FB_D / 2
    for (dx, dy, dz, ang, ln, r) in ((-0.1, 0.22, 0.1, 8, 1.8, 0.2), (0.2, 0.24, -0.15, -12, 1.7, 0.18),
                                     (0.0, 0.52, 0.0, 20, 1.5, 0.16)):
        P.append(cyl_y(V(FX + dx - ln / 2 * np.cos(np.radians(ang)), dy, zf + dz + ln / 2 * np.sin(np.radians(ang))),
                       r, ln, lg, seg=10, R=C.rot((0, 1, 0), ang) @ C.rot((0, 0, 1), -90)))
    part = merge(P)
    return KT.bake_mat("Fireplace", part, 1024, paint, height, hscale=1.0)


def mantel_decor_node():
    """Mortimer's own keepsakes (a node of their own so the other characters' houses can hide them)."""
    P = []
    top = MANTEL_Y + 0.5
    mz = Z0 + (FRONT - Z0) / 2
    # a slim striped lighthouse model (white and red, a brass lamp under a red cap)
    lx = FX - 1.8
    P.append(lathe([(0.0, 0), (0.18, 0), (0.18, 0.1), (0.15, 0.13), (0.1, 1.4), (0.0, 1.4)], (lx, top, mz),
                   M(CERAMIC), 18))
    P.append(lathe([(0.0, 0), (0.12, 0), (0.12, 0.22), (0.0, 0.22)], (lx, top + 1.4, mz), M(BRASS), 12))
    P.append(lathe([(0.0, 0), (0.17, 0), (0.15, 0.05), (0.0, 0.3)], (lx, top + 1.62, mz), M(TOY, 0, 0), 14))
    # a framed photo leaning on the wall
    Rp = C.rot((1, 0, 0), -8) @ C.rot((0, 0, 1), -4)
    P.append(box((FX + 1.4, top + 0.62, Z0 + 0.14), (0.55, 0.62, 0.06), M(TOY, 0, 4), r=0.1, R=Rp))
    P.append(box((FX + 1.4, top + 0.64, Z0 + 0.2), (0.4, 0.46, 0.01), M(PAPER, 0, 1), r=0.005, n=1, R=Rp))
    # ship's wheel on the wall above the mantel
    wc = V(FX, 8.3, Z0 + 0.25)
    Rw = C.rot((1, 0, 0), 90)
    ring = np.array([(1.1 + 0.16 * np.cos(t), 0.16 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 9)])
    rim = K.lathe(ring, 28, origin=(0, 0, 0), axis=(0, 1, 0), mat=M(OAK, 0, 5))
    P.append(KT.xform(rim, Rw, wc))
    P.append(KT.xform(cyl_y(V(0, -0.14, 0), 0.34, 0.28, M(BRASS), seg=16), Rw, wc))
    for i in range(6):
        a = np.radians(i * 60 + 8)
        Rs = C.rot((0, 0, 1), np.degrees(a) - 90)
        P.append(KT.xform(cyl_y(V(0, 0.2, 0), 0.09, 1.45, M(OAK, 1, 6), seg=10, r_top=0.08), Rs @ np.eye(3), wc))
    return KT.bake_mat("MantelDecor", merge(P), 512, paint, height, hscale=1.0)


def fire_node():
    def fn(p):
        q = p.astype(np.float64)
        x, y, zz = q[:, 0] - FX, q[:, 1] - 0.3, q[:, 2] - (Z0 - FB_D / 2)
        d = np.full(len(p), 9.0)
        for i, (ox, hgt, w) in enumerate(((-0.4, 0.8, 0.3), (0.0, 1.1, 0.38), (0.38, 0.85, 0.3))):
            t = np.clip((y - 0.7) / hgt, 0, 1)
            sway = 0.12 * np.sin(t * 5 + i * 1.7) * t
            r = w * (1 - t) ** 0.8 * (0.6 + 0.4 * np.sin(np.pi * np.clip(t * 1.6, 0, 1)))
            di = np.hypot(x - ox - sway, zz * 1.4) - r
            di = np.maximum(di, np.maximum(0.7 - y, y - 0.7 - hgt))
            d = np.minimum(d, di)
        return d.astype(F32)
    part = organic(fn, (FX - 1.0, 0.8, Z0 - FB_D / 2 - 0.45), (FX + 1.0, 2.4, Z0 - FB_D / 2 + 0.45), 0.035, 1400, 0, 2)

    def pf(p, n, mat):
        t = np.clip((p[:, 1] - 1.0) / 1.2, 0, 1)
        col = np.stack([np.ones(len(p)), 0.9 - 0.35 * t, 0.35 - 0.25 * t], 1)
        return dict(col=col)
    nd = KT.bake_mat("Fire", part, 128, pf)
    return nd


# ------------------------------------------------------------------ bookshelf with books, the thirsty plant
SH = dict(x0=-9.92, x1=-6.9, z0=Z0 + 0.02, z1=FRONT - 0.01, top=8.2)
BOOKS = []


def shelf_node():
    P = []
    x0, x1, z0, z1, top = SH["x0"], SH["x1"], SH["z0"], SH["z1"], SH["top"]
    du = M(DUCK, 1)
    t = 0.12
    xc, zc = (x0 + x1) / 2, (z0 + z1) / 2
    for xx in (x0 + t / 2, x1 - t / 2):
        P.append(box((xx, top / 2, zc), (t / 2, top / 2, (z1 - z0) / 2), du, r=0.03))
    P.append(box((xc, top - 0.06, zc), ((x1 - x0) / 2 + 0.1, 0.08, (z1 - z0) / 2), M(DUCK, 0), r=0.03))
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
                    hh = rng.uniform(0.15, 0.19)
                    w = rng.uniform(0.75, 0.9)
                    c = V(xs + w / 2 + 0.02, yy + hh, zc)
                    P.append(box(c, (w / 2, hh, 0.15), M(BOOK, 0, bi), r=0.05, n=2, R=rotm(0, rng.normal(0, 2), 0)))
                    BOOKS.append((bi, c, (w / 2, hh, 0.15), "stack"))
                    yy += 2 * hh
                    bi += 1
                xs += 1.0
                continue
            if si == 3 and xs > x0 + 1.4:
                break
            w = rng.uniform(0.24, 0.4)
            hh = rng.uniform(0.72, 0.92) * room_h
            dpth = rng.uniform(0.13, 0.16)
            lean = 0.0
            if rng.random() < 0.1 and xs < limit - 0.6:
                lean = rng.uniform(8, 18)
            R = rotm(0, 0, -lean)
            c = V(xs + w / 2 + hh * np.sin(np.radians(lean)) * 0.5, ybase + hh / 2 * np.cos(np.radians(lean)),
                  zc + rng.normal(0, 0.01))
            P.append(box(c, (w / 2, hh / 2, dpth), M(BOOK, 0, bi), r=0.05, n=2, R=R))
            BOOKS.append((bi, c, (w / 2, hh / 2, dpth), "up"))
            bi += 1
            xs += w + 0.004 + hh * np.sin(np.radians(lean)) + (rng.uniform(0.02, 0.06) if rng.random() < 0.15 else 0)
    # top shelf, right part: a jar of buttons and a little wooden boat
    P.append(box((x0 + 2.0, shelves[3] + 0.26, zc), (0.5, 0.18, 0.13), M(TOY, 0, 0), r=0.1, n=2))
    P.append(cyl_y(V(x0 + 2.0, shelves[3] + 0.4, zc), 0.05, 0.9, M(TOY, 0, 1), seg=8))
    P.append(box((x0 + 2.2, shelves[3] + 0.95, zc), (0.22, 0.3, 0.03), M(WAX), r=0.03, n=1))
    # the plant: terracotta pot on top, a pothos trailing over the front and down the side
    px, pz = xc - 0.35, zc
    py = top + 0.02
    P.append(lathe([(0.0, 0), (0.12, 0), (0.15, 0.5), (0.17, 0.52), (0.17, 0.64), (0.14, 0.64), (0.14, 0.58),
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
        Pp[:, 2] = np.minimum(Pp[:, 2], z1 - 0.08)       # trails hug the shelf front (the chair's path)
        tt = np.linspace(0, 1, 40)
        seg = np.array([np.interp(tt * (len(Pp) - 1), np.arange(len(Pp)), Pp[:, k]) for k in range(3)]).T
        pts.append(seg)
        for j in range(4, 40, 7):
            a = seg[j]
            d = seg[min(j + 1, 39)] - seg[j - 1]
            d /= np.linalg.norm(d) + 1e-9
            side = np.cross(d, [0, 0, 1.0])
            side /= np.linalg.norm(side) + 1e-9
            sgn = 1 if (j // 5) % 2 else -1
            leaves.append((a + side * 0.2 * sgn + V(0, -0.08, 0.04), d))
    def plant(p):
        q = p.astype(np.float64)
        d = np.full(len(p), 9.0)
        for seg in pts:
            for a, b in zip(seg[:-1:3], seg[3::3]):
                d = np.minimum(d, sdf.cap(p, a.astype(F32), b.astype(F32), 0.04).astype(np.float64))
        for (c, dd) in leaves:
            rel = q - c
            # droopy heart-ish leaf: flattened ellipsoid hanging below its stem point
            dn = np.array([0.15, -1.0, 0.0])
            dn /= np.linalg.norm(dn)
            u = np.cross(dn, [0, 0, 1.0])
            u /= np.linalg.norm(u)
            w = np.cross(u, dn)
            lx, ly, lz = rel @ u, rel @ dn, rel @ w
            e = np.sqrt((lx / 0.24) ** 2 + ((ly - 0.18) / 0.3) ** 2 + (lz / 0.04) ** 2) - 1
            d = np.minimum(d, e * 0.03)
        return d.astype(F32)
    allp = np.vstack(pts + [c for c, _ in leaves])
    lo, hi = allp.min(0) - 0.4, allp.max(0) + 0.4
    P.append(organic(plant, lo, hi, 0.03, 3200, M(LEAF), 1))
    P.append(cyl_y(V(px, py + 0.5, pz), 0.14, 0.06, M(SOIL), seg=14))
    part = merge(P)
    return KT.bake_mat("Shelf", part, 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ curtains, floor lamp, wall pictures, clock
def curtain_node():
    """Short cafe curtains on the back window: two mustard linen panels with a scalloped hem, tied back, hanging from
    the wooden rod (Trim)."""
    xl, xr = WIN_X
    yb, yt = WIN_Y
    top = yt + 0.7
    bot = yb + 0.35
    tie = yb + 1.3

    def panel(p, x_out, x_in):
        q = p.astype(np.float64)
        x, y, z = q[:, 0], q[:, 1], q[:, 2]
        g = np.exp(-((y - tie) / 0.9) ** 2)
        span = x_in - x_out
        xin = x_out + span * (1 - 0.6 * g)
        sgn = np.sign(span)
        t = np.clip((x - x_out) / (xin - x_out + 1e-6), 0, 1)
        folds = 0.07 * np.sin(t * 5.0 * np.pi) * (0.5 + 0.5 * g)
        sheet = np.abs(z - (Z0 + 0.24 + folds)) - 0.035
        inside = np.maximum(sgn * (x_out - x), sgn * (x - xin))
        # scalloped hem: little arcs along the bottom edge
        u = (x - x_out) * sgn
        hem = bot + 0.09 * np.abs(np.sin(u * np.pi / 0.38))
        vert = np.maximum(hem - y, y - top)
        return np.maximum(sheet, np.maximum(inside, vert))

    def fn(p):
        return np.minimum(panel(p, xl - 0.75, xl + 1.15), panel(p, xr + 0.75, xr - 1.15)).astype(F32)
    part = organic(fn, (xl - 0.95, bot - 0.1, Z0 + 0.05), (xr + 0.95, top + 0.1, Z0 + 0.45), 0.04, 2600,
                   M(LINEN, 0, 1), 2)
    P = [part]
    for xx in (xl - 0.3, xr + 0.3):                     # tie-backs
        P.append(cyl_y(V(xx - 0.32, tie, Z0 + 0.3), 0.06, 0.64, M(ROPE, 2), seg=8, R=C.rot((0, 0, 1), -90)))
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
CLOCK_XY = (3.1, 8.9)          # Room.luau CLOCK (the pendulum swings there)


def walldecor_node():
    P = []
    z = Z0 + 0.02
    rl = C.rot((0, 1, 0), 90)                        # on the left wall, facing +X (local x runs toward -Z)
    pics = [  # centre, w, h, base rotation, tilt (deg), kind
        (V(29.0, 7.7, z), 2.7, 2.0, np.eye(3), -1.5, "sea"),
        (V(25.9, 7.9, z), 1.3, 1.6, np.eye(3), 2.0, "boat"),
        (V(X0 + 0.02, 7.4, 1.2), 1.6, 2.0, rl, -1.0, "tower"),
    ]
    for i, (c, w, h, Rb, tilt, kind) in enumerate(pics):
        R = Rb @ C.rot((0, 0, 1), tilt)
        fw = 0.2
        P.append(box(c + R @ V(0, 0, 0.08), (w / 2 + fw, h / 2 + fw, 0.08), M(TOY, 0, (4, 1, 4)[i]), r=0.1, R=R))
        P.append(box(c + R @ V(0, 0, 0.15), (w / 2, h / 2, 0.03), M(CANVAS, 0, i), r=0.01, n=1, R=R))
        CANVASES[i] = (c, w, h, R, kind)
    # a handsome simple pendulum clock over the keepsake shelf
    cx, cy = CLOCK_XY
    P.append(box((cx, cy - 0.4, z + 0.2), (0.6, 1.15, 0.2), M(OAK, 1, 12), r=0.18, n=3))
    P.append(box((cx, cy - 1.6, z + 0.24), (0.7, 0.1, 0.24), M(OAK, 0, 13), r=0.08))
    body = cyl_y(V(0, 0, 0), 0.86, 0.4, M(OAK, 0, 13), seg=32)
    P.append(KT.xform(body, C.rot((1, 0, 0), 90), (cx, cy + 0.72, z + 0.02)))
    rim = cyl_y(V(0, 0, 0), 0.74, 0.06, M(BRASS), seg=32)
    P.append(KT.xform(rim, C.rot((1, 0, 0), 90), (cx, cy + 0.72, z + 0.44)))
    face = cyl_y(V(0, 0, 0), 0.64, 0.06, M(CLOCKF), seg=32)
    P.append(KT.xform(face, C.rot((1, 0, 0), 90), (cx, cy + 0.72, z + 0.5)))
    P.append(KT.setmat(C.M.sphere((cx, cy + 1.62, z + 0.2), 0.14, 12, 8), M(BRASS)))      # finial
    P.append(box((cx, cy - 0.55, z + 0.4), (0.34, 0.6, 0.02), M(SOOT), r=0.01, n=1))           # pendulum window
    CANVASES["clock"] = V(cx, cy + 0.72, z + 0.53)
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
    """The bright day outside the back window: a picture on a plane behind the wall, facing the room (+Z)."""
    col = TX.window_view()
    xl, xr = WIN_X
    yb, yt = WIN_Y
    zv = Z0 - 3.0
    xa, xb, ya, yb2 = xl - 7.0, xr + 7.0, yb - 5.0, yt + 3.5
    v = [(xa, ya, zv), (xb, ya, zv), (xa, yb2, zv), (xb, yb2, zv)]
    f = [(0, 1, 2), (1, 3, 2)]
    nd = C.flat("WindowView", v, f, (1, 1, 1))
    nd["uv"] = np.array([(0.0, 1.0), (1.0, 1.0), (0.0, 0.0), (1.0, 0.0)])
    nd["col"] = np.clip(col, 0, 1).astype(np.float32)
    nd["rgb"] = (np.clip(col, 0, 1) * 255).astype(np.uint8)
    nd["emissive"] = 1.15
    return nd


# ------------------------------------------------------------------ the telephone on the right end wall
def phone_node(c=PHONE):
    """An old-fashioned wall telephone in profile on the end wall (x 33): wooden back plate, a brick-red box, two brass
    bells on top, a mouthpiece, a crank, a little writing shelf. The cradle hook points left (-X) at about
    (31.6, 7.0) and stays EMPTY: the handset is the engineer's physical prop."""
    P = []
    xw = X1
    R90 = C.rot((0, 0, 1), 90)                       # cylinder axis +Y -> -X
    P.append(box((xw - 0.05, c[1] - 0.2, c[2]), (0.05, 1.7, 0.62), M(OAK, 1, 20), r=0.04, n=2))      # back plate
    P.append(box((c[0], c[1], c[2]), (0.28, 0.72, 0.44), M(TOY, 0, 0), r=0.1, n=3))                  # the box
    P.append(box((c[0] - 0.27, c[1], c[2]), (0.03, 0.56, 0.32), M(OAK, 0, 21), r=0.03, n=1))         # front panel
    for dz in (-0.22, 0.22):                                                                         # bells
        P.append(lathe([(0.0, 0), (0.2, 0), (0.19, 0.08), (0.14, 0.2), (0.0, 0.24)], (c[0] + 0.02, c[1] + 0.72, c[2] + dz),
                       M(BRASS), 16))
    P.append(box((c[0] + 0.02, c[1] + 0.76, c[2]), (0.04, 0.04, 0.2), M(BRASS), r=0.02, n=1))
    # mouthpiece: a short brass arm and a dark horn facing the room (-X)
    P.append(KT.xform(cyl_y(V(0, 0, 0), 0.06, 0.3, M(BRASS), seg=10), R90, (c[0] - 0.28, c[1] - 0.12, c[2])))
    horn = lathe([(0.0, 0), (0.08, 0), (0.18, 0.14), (0.16, 0.16), (0.0, 0.06)], (0, 0, 0), M(SOOT), 16)
    P.append(KT.xform(horn, R90, (c[0] - 0.56, c[1] - 0.12, c[2])))
    # the cradle hook: from the box's top front corner, pointing left, with a small upturned fork at its tip
    hz = c[2] + 0.3
    P.append(KT.xform(cyl_y(V(0, 0, 0), 0.04, 0.55, M(BRASS), seg=8), R90, (c[0] - 0.25, 7.0, hz)))
    P.append(cyl_y(V(31.62, 7.0, hz), 0.04, 0.16, M(BRASS), seg=8))
    # a crank on the back side
    P.append(KT.xform(cyl_y(V(0, 0, 0), 0.04, 0.22, M(BRASS), seg=8), C.rot((1, 0, 0), -90), (c[0], c[1] + 0.1, c[2] - 0.44)))
    P.append(box((c[0] - 0.1, c[1] - 0.05, c[2] - 0.68), (0.14, 0.03, 0.03), M(BRASS), r=0.015, n=1))
    # a little slanted writing shelf under it
    P.append(box((xw - 0.2, c[1] - 1.05, c[2]), (0.2, 0.05, 0.5), M(OAK, 0, 22), r=0.03, R=C.rot((0, 0, 1), 8)))
    return KT.bake_mat("WallPhone", merge(P), 512, paint, height, hscale=1.0)


# ------------------------------------------------------------------ the nook on the back wall (x 20 .. 31), flat to the wall
def nook_node():
    P = []
    zf = FRONT - 0.01
    # a brass porthole window (a painted view behind a thick ring)
    pc = V(20.9, 7.9, Z0)
    ring = np.array([(0.82 + 0.13 * np.cos(t), 0.13 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 10)])
    P.append(KT.xform(K.lathe(ring, 32, origin=(0, 0, 0), axis=(0, 1, 0), mat=M(BRASS)), C.rot((1, 0, 0), 90),
                      pc + V(0, 0, 0.16)))
    for i in range(8):
        a = np.radians(i * 45 + 22.5)
        P.append(KT.setmat(C.M.sphere(tuple(pc + V(np.cos(a) * 0.82, np.sin(a) * 0.82, 0.3)), 0.05, 6, 4), M(BRASS)))
    P.append(KT.xform(cyl_y(V(0, 0, 0), 0.8, 0.04, M(CANVAS, 0, 5), seg=32), C.rot((1, 0, 0), 90), pc + V(0, 0, 0.06)))
    CANVASES[5] = (pc, 1.6, 1.6, np.eye(3), "port")
    # a wall coat rack: a board with pegs, a mustard raincoat and a navy scarf hanging on it
    rx, ry = 23.3, 7.3
    P.append(box((rx, ry, Z0 + 0.06), (1.2, 0.18, 0.06), M(OAK, 0, 23), r=0.05))
    for k in range(4):
        P.append(cyl_y(V(rx - 0.9 + k * 0.6, ry, Z0 + 0.1), 0.05, 0.22, M(BRASS), seg=8, R=C.rot((1, 0, 0), 80)))
    P.append(box((rx - 0.3, ry - 1.05, Z0 + 0.2), (0.42, 0.95, 0.14), M(TOY, 0, 1), r=0.14, n=2))
    P.append(box((rx - 0.3, ry - 0.2, Z0 + 0.28), (0.18, 0.12, 0.06), M(TOY, 0, 1), r=0.05))
    P.append(box((rx + 0.62, ry - 0.75, Z0 + 0.17), (0.12, 0.7, 0.07), M(TOY, 0, 2), r=0.06, R=C.rot((0, 0, 1), 3)))
    # a tall plant in a slim pot, its big leaves spread flat along the wall
    tx = 25.9
    P.append(lathe([(0.0, 0), (0.24, 0), (0.3, 1.1), (0.0, 1.1)], (tx, 0, Z0 + 0.34), M(POT), 18))
    P.append(cyl_y(V(tx, 1.08, Z0 + 0.34), 0.27, 0.04, M(SOIL), seg=14))

    def plant(pp):
        q = pp.astype(np.float64)
        d = np.full(len(q), 9.0)
        for (a, b) in (((tx, 1.1), (tx - 0.3, 3.3)), ((tx, 1.1), (tx + 0.35, 4.1)), ((tx, 1.1), (tx + 0.05, 2.5))):
            d = np.minimum(d, sdf.cap(pp, V(a[0], a[1], Z0 + 0.34).astype(F32), V(b[0], b[1], Z0 + 0.34).astype(F32),
                                      0.035).astype(np.float64))
        for (lx, ly, rx_, ry_) in ((tx - 0.3, 3.4, 0.42, 0.55), (tx + 0.35, 4.2, 0.45, 0.6), (tx + 0.35, 2.7, 0.36, 0.45),
                                   (tx - 0.45, 2.4, 0.34, 0.42), (tx + 0.05, 3.6, 0.3, 0.42)):
            e = np.sqrt(((q[:, 0] - lx) / rx_) ** 2 + ((q[:, 1] - ly) / ry_) ** 2 + ((q[:, 2] - Z0 - 0.3) / 0.07) ** 2)
            d = np.minimum(d, (e - 1) * 0.07)
        return d.astype(F32)
    P.append(organic(plant, (tx - 1.0, 1.0, Z0 + 0.1), (tx + 1.0, 4.9, zf), 0.035, 1500, M(LEAF), 2))
    # a narrow hall table flat to the wall, a little lamp and a dish on it
    hx, ht = 29.0, 2.9
    P.append(box((hx, ht - 0.06, Z0 + 0.19), (1.1, 0.07, 0.18), M(OAK, 0, 24), r=0.04))
    P.append(box((hx, ht - 0.3, Z0 + 0.2), (1.0, 0.16, 0.16), M(OAK, 1, 25), r=0.04))
    P.append(box((hx + 0.55, ht - 0.3, Z0 + 0.37), (0.06, 0.06, 0.01), M(BRASS), r=0.02, n=1))
    for sx in (-1, 1):
        P.append(box((hx + sx * 0.92, (ht - 0.12) / 2, Z0 + 0.2), (0.06, (ht - 0.12) / 2, 0.06), M(OAK, 1, 26), r=0.03))
    P.append(lathe([(0.0, 0), (0.18, 0), (0.18, 0.05), (0.08, 0.12), (0.07, 0.6), (0.0, 0.6)], (hx - 0.5, ht, Z0 + 0.19),
                   M(CERAMIC, 0, 1), 14))
    P.append(lathe([(0.0, 0.55), (0.2, 0.55), (0.14, 0.95), (0.0, 0.95)], (hx - 0.5, ht, Z0 + 0.2), M(LINEN, 0, 2), 18))
    P.append(lathe([(0.0, 0), (0.26, 0), (0.3, 0.08), (0.0, 0.08)], (hx + 0.35, ht, Z0 + 0.2), M(TOY, 0, 3), 16))
    return KT.bake_mat("Nook", merge(P), 1024, paint, height, hscale=1.0)


# ------------------------------------------------------------------ painting (all baked nodes share these)
PAL_BOOK = [C.rgb(*c) for c in ((160, 68, 52), (206, 158, 58), (64, 124, 122), (46, 62, 100), (226, 212, 180),
                                (118, 124, 70), (180, 104, 60), (62, 96, 72), (140, 56, 46), (84, 110, 140))]
YARN_C = [C.rgb(206, 158, 58), C.rgb(168, 72, 54), C.rgb(64, 124, 122), C.rgb(236, 224, 198)]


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
        sky = KT.mix(C.rgb(244, 226, 184), C.rgb(140, 184, 210), smoothstep(hz, 1.0, t))
        sea = KT.mix(C.rgb(46, 96, 124), C.rgb(76, 134, 152), smoothstep(0.0, hz, t))
        
        col = np.where((t > hz)[:, None], sky, sea)
        cliff = (t < hz + 0.22 * smoothstep(0.62, 0.95, s) + 0.02 * np.sin(s * 30)) & (s > 0.62)
        col[cliff] = C.rgb(112, 140, 92)
        tower = (np.abs(s - 0.8) < 0.028 - (t - 0.6) * 0.03) & (t > 0.55) & (t < 0.86)
        col[tower] = np.where(((t[tower] * 22).astype(int) % 2 == 0)[:, None], C.rgb(240, 232, 212), C.rgb(168, 72, 54))
        lampm = np.hypot(s - 0.8, (t - 0.89) * 0.75) < 0.03
        col[lampm] = C.rgb(255, 230, 150)
        sun = np.hypot((s - 0.3), (t - hz - 0.12) * 0.75) < 0.07
        col[sun] = C.rgb(250, 228, 170)
    elif kind == "boat":
        col = KT.mix(C.rgb(236, 224, 196), C.rgb(180, 204, 210), t)
        hull = (t > 0.25) & (t < 0.36) & (np.abs(s - 0.5) < 0.32 - (0.36 - t) * 1.2)
        col[hull] = C.rgb(48, 64, 104)
        sail = (s > 0.5) & (s < 0.5 + (0.8 - t) * 0.6) & (t > 0.38) & (t < 0.8)
        col[sail] = C.rgb(168, 72, 54)
        sail2 = (s < 0.48) & (s > 0.48 - (0.72 - t) * 0.5) & (t > 0.38) & (t < 0.72)
        col[sail2] = C.rgb(244, 238, 222)
        mast = (np.abs(s - 0.49) < 0.01) & (t > 0.3) & (t < 0.84)
        col[mast] = C.rgb(60, 44, 34)
        waves = (t < 0.25) & (np.sin(s * 50 + np.sin(t * 40) * 2) > 0.3 + t * 2)
        col[waves] = C.rgb(76, 134, 152)
    elif kind == "port":
        r = np.hypot(s - 0.5, t - 0.5)
        col = KT.mix(C.rgb(76, 134, 152), C.rgb(150, 200, 236), smoothstep(0.35, 0.75, t))
        col[t < 0.36] = C.rgb(60, 118, 140)
        cl = (np.hypot((s - 0.38) / 1.6, t - 0.7) < 0.08) | (np.hypot((s - 0.5) / 1.6, t - 0.74) < 0.08)
        col[cl] = C.rgb(246, 244, 236)
        col[r > 0.5] = C.rgb(60, 118, 140)
    elif kind == "tower":
        col = KT.mix(C.rgb(76, 134, 152), C.rgb(160, 196, 212), smoothstep(0.3, 0.9, t))
        rock = (t < 0.3 + 0.08 * np.sin(s * 9)) & (np.abs(s - 0.35) < 0.3)
        col[rock] = C.rgb(120, 112, 100)
        tw = (np.abs(s - 0.35) < 0.07 - (t - 0.3) * 0.05) & (t > 0.3) & (t < 0.78)
        col[tw] = np.where(((t[tw] * 12).astype(int) % 2 == 0)[:, None], C.rgb(240, 232, 212), C.rgb(168, 72, 54))
        col[(np.abs(s - 0.35) < 0.06) & (t >= 0.78) & (t < 0.88)] = C.rgb(232, 196, 110)
    return col


def two_tone(base, n, lift=0.08):
    """Flat cartoon colour with a soft painted shade: a touch lighter on upward faces, darker underneath."""
    up = np.clip(n[:, 1], -1, 1)
    k = 1 + lift * smoothstep(0.2, 0.9, up) - 1.6 * lift * smoothstep(-0.2, -0.9, up)
    return np.asarray(base, float) * k[:, None]


def paint(p, n, mat):
    N = len(p)
    mid = mat // 1000
    piece = (mat % 1000) // 4
    col = np.zeros((N, 3)) + 0.5
    rough = np.full(N, 0.6)
    metal = np.zeros(N)
    for m in np.unique(mid):
        S = mid == m
        q = p[S]
        nn = n[S]
        if m in (CREAM, DUCK):
            base = C.rgb(242, 232, 206) if m == CREAM else C.rgb(96, 140, 136)
            col[S] = two_tone(base, nn)
            rough[S] = 0.5
        elif m in (OAK, LOG):
            base = C.rgb(150, 96, 58) if m == OAK else C.rgb(120, 80, 52)
            c = two_tone(base, nn)
            if m == LOG:      # cut log ends: a pale ring
                c[np.abs(nn[:, 0]) > 0.8] = C.rgb(214, 176, 120)
            col[S] = c
            rough[S] = 0.55
        elif m in (STONE, HEARTH):
            f1, f2, idv = worley2(q * np.array([1.0, 1.25, 1.0]), 1.05, 3 if m == STONE else 8)
            edge = f2 - f1
            mort = smoothstep(0.1, 0.03, edge)
            tones = np.array([C.rgb(206, 180, 138), C.rgb(122, 130, 140), C.rgb(190, 164, 124), C.rgb(104, 112, 124),
                              C.rgb(218, 196, 154), C.rgb(140, 136, 128)])
            if m == HEARTH:
                tones = np.array([C.rgb(112, 118, 128), C.rgb(98, 104, 114)] * 3)
            tcol = tones[(idv * len(tones)).astype(int) % len(tones)]
            c = KT.mix(two_tone(tcol, nn), np.tile(C.rgb(226, 214, 190), (len(q), 1)), mort)
            col[S] = c
            rough[S] = 0.75
        elif m == BRASS:
            col[S] = two_tone(C.rgb(216, 168, 76), nn, 0.12)
            rough[S] = 0.35
            metal[S] = 0.5
        elif m == IRON:
            col[S] = two_tone(C.rgb(62, 60, 62), nn)
            rough[S] = 0.6
        elif m == SOOT:
            col[S] = C.rgb(54, 40, 36)
            rough[S] = 0.95
        elif m == TOY:
            c = np.array([C.rgb(*TOY_C[int(k) % len(TOY_C)]) for k in piece[S]])
            col[S] = two_tone(c, nn)
            rough[S] = 0.45
        elif m == BOOK:
            pc = piece[S]
            c = np.array([PAL_BOOK[int(k) % len(PAL_BOOK)] for k in pc])
            pages = (np.abs(nn[:, 1]) > 0.7) | (nn[:, 2] < -0.7)
            c = two_tone(c, nn)
            c[pages] = C.rgb(240, 228, 200)
            # one brass band on the spine of every other upright book
            for k in np.unique(pc):
                bi = [b for b in BOOKS if b[0] == k]
                if not bi or k % 2:
                    continue
                _, cc, hh, kind = bi[0]
                sk = (pc == k) & (nn[:, 2] > 0.7)
                if kind == "up":
                    rel = (q[sk, 1] - cc[1]) / hh[1]
                    idx = np.flatnonzero(sk)[np.abs(rel - 0.45) < 0.1]
                    c[idx] = C.rgb(214, 170, 84)
            col[S] = c
            rough[S] = 0.6
        elif m == CANVAS:
            out = np.zeros((len(q), 3))
            for k in np.unique(piece[S]):
                sk = piece[S] == k
                out[sk] = paint_canvas(q[sk], int(k))
            col[S] = out
            rough[S] = 0.5
        elif m == CLOCKF:
            cc = CANVASES["clock"]
            dx, dy = (q[:, 0] - cc[0]) / 0.8 * 0.5, (q[:, 1] - cc[1]) / 0.8 * 0.5
            r = np.hypot(dx, dy)
            a = np.arctan2(dx, dy)
            c = np.tile(C.rgb(242, 232, 206), (len(q), 1))
            ink = C.rgb(44, 40, 40)
            dot = (r > 0.4) & (r < 0.46) & (np.abs(((a / (2 * np.pi) * 12) + 0.5) % 1 - 0.5) < 0.1)
            c[dot] = ink
            for ang, ln, w in ((np.radians(-60), 0.28, 0.025), (np.radians(40), 0.36, 0.018)):
                along = dx * np.sin(ang) + dy * np.cos(ang)
                perp = np.abs(dx * np.cos(ang) - dy * np.sin(ang))
                c[(along > -0.03) & (along < ln) & (perp < w)] = ink
            c[r < 0.035] = ink
            col[S] = c
            rough[S] = 0.4
        elif m == GLASS:
            col[S] = C.rgb(120, 160, 150)
            rough[S] = 0.1
        elif m == CERAMIC:
            if (piece[S] == 1).all():
                col[S] = two_tone(C.rgb(242, 236, 222), nn)
            else:
                stripe = ((q[:, 1] - MANTEL_Y) * 2.2).astype(int) % 2 == 0
                col[S] = two_tone(np.where(stripe[:, None], C.rgb(240, 232, 212), C.rgb(168, 72, 54)), nn)
            rough[S] = 0.3
        elif m == LEAF:
            col[S] = two_tone(np.tile(C.rgb(84, 150, 78), (len(q), 1)), nn, 0.15)
            rough[S] = 0.5
        elif m == POT:
            col[S] = two_tone(C.rgb(188, 104, 66), nn)
            rough[S] = 0.7
        elif m == SOIL:
            col[S] = C.rgb(120, 82, 60)
            rough[S] = 1.0
        elif m == LINEN:
            pc = piece[S]
            c = np.tile(C.rgb(212, 160, 62), (len(q), 1))            # the cafe curtains: mustard linen
            weave = (np.sin(q[:, 0] * 70) * np.sin(q[:, 1] * 70)) > 0.6
            c[weave] *= 0.96
            c[(pc == 1) & (q[:, 1] < WIN_Y[0] + 0.62)] = C.rgb(168, 72, 54)   # a brick band along the scalloped hem
            c[pc == 2] = C.rgb(240, 228, 200)                          # the nook lamp's shade
            col[S] = c
            rough[S] = 0.95
        elif m == ROPE:
            col[S] = two_tone(C.rgb(196, 164, 112), nn)
            rough[S] = 0.9
        elif m == WICKER:
            col[S] = C.rgb(230, 170, 96)
            rough[S] = 0.8
        elif m == YARN:
            pc = piece[S]
            col[S] = np.array([YARN_C[int(k) % 4] for k in pc])
            rough[S] = 0.95
        elif m == WAX:
            col[S] = C.rgb(240, 232, 212)
            rough[S] = 0.5
        elif m == SHELL:
            col[S] = C.rgb(255, 222, 190)
            rough[S] = 0.35
        elif m == PAPER:
            # the photo: Mortimer's little lighthouse under a blue sky (flat shapes)
            t = q[:, 1] - (MANTEL_Y + 0.5 + 0.64)
            c = np.where((t > -0.1)[:, None], C.rgb(150, 190, 210), C.rgb(112, 140, 92))
            col[S] = c
            rough[S] = 0.5
        elif m == FELT:
            col[S] = C.rgb(70, 110, 210)
            rough[S] = 1.0
    return dict(col=col, rough=rough, metal=metal)


def height(p, n, mat):
    """Hardly any normal detail: only the stones' rounded bulges and the beadboard grooves."""
    mid = mat // 1000
    h = np.zeros(len(p))
    for m in np.unique(mid):
        S = mid == m
        q = p[S]
        if m in (STONE, HEARTH):
            f1, f2, _ = worley2(q * np.array([1.0, 1.25, 1.0]), 1.05, 3 if m == STONE else 8)
            h[S] += 0.09 * smoothstep(0.02, 0.35, f2 - f1)
    return h


# ------------------------------------------------------------------ main
def shadow_only():
    """Behind the camera: the front wall closes the room so the sun only comes in through the window."""
    v = [(X0, 0, Z1), (X1, 0, Z1), (X0, CEIL, Z1), (X1, CEIL, Z1)]
    nd = C.flat("FrontWall", v, [(0, 1, 2), (1, 3, 2)], C.rgb(140, 156, 126))
    return nd


def build(only=None):
    steps = [("floor", floor_nodes), ("walls", wall_nodes), ("trim", lambda: [trim_node()]),
             ("fireplace", lambda: [fireplace_node(), fire_node(), mantel_decor_node()]), ("shelf", lambda: [shelf_node()]),
             ("curtains", lambda: [curtain_node()]), ("lamp", lamp_nodes), ("decor", lambda: [walldecor_node()]),
             ("cake", cake_nodes), ("foreground", lambda: [foreground_node()]),
             ("view", lambda: [window_view_node()]), ("front", lambda: [shadow_only()]),
             ("phone", lambda: [phone_node()]), ("nook", lambda: [nook_node()])]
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
