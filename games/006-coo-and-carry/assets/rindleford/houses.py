"""Rindleford house shapes (style.md town table: alpine chalets, wide shallow Cheese-yellow shingle roofs with deep
eaves and stones on top, logs, carved wood, rock). Four reused shapes + three one-offs:
  Chalet   stone ground floor, board upper floor, gable to the street, carved balcony with geraniums
  Grand    a three-storey chalet with two front balconies and a side balcony
  Barn     a stacked-log barn (crossed log ends), big double doors, a hay door in the gable, cheese racks under the eave
  Cellar   a cheese cellar dug into a rocky knoll: round plank door in a stone arch, a shingle hood, a vent chimney
  Hall     Mayor Brie's town hall (Layout RindlefordHall 30 x 26 x 22; his 6 x 7 window at y 14 on the front stays a
           dark opening with clear wall round it), a tall clock gable and a ridge turret with clock faces
  Fennel   Shepherd Fennel's chalet on the foothill shelf (Layout Chalet; his window at y 12 on the front opens onto
           the balcony through a gap in the railing), a stone stable below
  CableHut the cable-car top station at the plateau rim: a bull wheel under a shingle roof
Frame: origin = base centre, front = -Z. Windows and doors sit on clear wall; boards, posts and rails never cross them.
"""
import numpy as np

import arch as A
import kit
from kit import PAL, C, rotY, rotZ

FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
LOG = C(150, 100, 62)
LOG_D = C(118, 78, 50)
STONE = C(170, 164, 160)
GREEN = C(60, 128, 84)
WS = dict(sill="wood", sill_col=LOG_D)


def shingle_roof(nd, L, D, ye, pitch, o=2.6, og=2.6, R=None, t=(0, 0, 0), color=None, ridge=None, rowh=1.25, thk=0.36,
                 stones=True, seed=0, sides=(1, -1), cap=True):
    """A shallow shingle roof (ridge along local x, slopes toward +-z), deep eaves, log battens holding rows of round
    stones (the alpine look). Returns the ridge height."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    color = PAL["cheese"] if color is None else color
    ridge = PAL["cheesed"] if ridge is None else ridge
    a = np.radians(pitch)
    yr = ye + D * np.tan(a)
    S = (D + o) / np.cos(a)
    N = max(2, int(round(S / rowh)))
    wr = S / N
    tilt = np.arctan(thk / wr) * 0.8
    Lx = L + 2 * og
    rng = np.random.default_rng(seed)

    def T(p):
        return t + R @ np.asarray(p, float)
    for s in sides:
        dd = np.array([0, -np.sin(a), s * np.cos(a)])
        nn = np.array([0, np.cos(a), s * np.sin(a)])
        b = a - tilt
        dz = np.array([0, -np.sin(b), s * np.cos(b)])
        ny = np.array([0, np.cos(b), s * np.sin(b)])
        Rr = np.stack([np.cross(ny, dz), ny, dz], 1)
        for k in range(N):
            c = np.array([0, yr, 0]) + dd * ((k + 0.5) * wr) + nn * (thk * 0.9)
            nd.box(T(c), (Lx / 2, thk / 2, wr * 0.62), "shingle", R @ Rr, 0.0, color=color, row=k, side=s, offset=0.5 * (k % 2),
                   tile=1.15, moss=0.25 * k / max(N - 1, 1) if s == 1 else 0.0)
        # fascia board along the eave (carved edge) and the barge boards at the gable ends
        e = np.array([0, yr, 0]) + dd * S + nn * 0.2
        nd.seg(T(e + [-Lx / 2 - 0.1, 0, 0]), T(e + [Lx / 2 + 0.1, 0, 0]), (0.7, 0.45), "wood", up=R @ nn, color=LOG_D, grain=0,
               bevel=0.0)
        for gx in (-1, 1):
            top = np.array([gx * (Lx / 2 + 0.1), yr, 0]) + nn * 0.55
            nd.seg(T(top + dd * 0.0), T(top + dd * S), (0.75, 0.5), "wood", up=R @ np.array([0, 0, 1.0]), color=LOG_D, grain=0,
                   bevel=0.0)
        if stones:
            for frac in (0.55,):
                c = np.array([0, yr, 0]) + dd * (S * frac) + nn * (thk + 0.42)
                nd.cyl(T(c + [-Lx / 2 + 0.6, 0, 0]), 0.38, Lx - 1.2, "log", R @ rotZ(-90), 7, 0.0, color=LOG_D, lr=0.38)
                n_st = int((Lx - 2.0) / 3.0)
                for j in range(n_st):
                    x = -Lx / 2 + 1.6 + j * (Lx - 3.2) / max(n_st - 1, 1) + rng.uniform(-0.3, 0.3)
                    sz = rng.uniform(0.85, 1.2)
                    p = c + [x, 0, 0] + nn * sz * 0.5 - dd * 0.55
                    nd.hullp(kit.lumpy((0, 0, 0), (sz * 1.15, sz * 0.75, sz), 10, seed=int(rng.integers(999))), "stone",
                             R @ Rr, T(p), color=STONE * rng.uniform(0.9, 1.08), course=3.0, block=3.0)
    if cap:
        nd.cyl(T([-Lx / 2 - 0.1, yr + thk * 0.9, 0]), 0.58, Lx + 0.2, "log", R @ rotZ(-90), 8, 0.05, color=ridge, lr=0.58)
    return yr


def gable_boards(nd, hw, z, ye, yr, n, color=LOG, thick=0.5):
    """A triangle of vertical boards on the gable wall at z (outward normal n along z)."""
    s = 1 if n[2] > 0 else -1
    pts = []
    for d in (0.0, -thick):
        zz = z + s * d
        pts += [[-hw, ye, zz], [hw, ye, zz], [0, yr - 0.3, zz]]
    nd.hullp(np.array(pts), "wood", color=color, grain=1, plank=0.75, half=np.array([hw, (yr - ye) / 2, thick / 2]))


def purlins(nd, hw, z, ye, yr, pitch, out=2.6, n=FRONT, k=(0.0, 0.5)):
    """Carved purlin ends sticking out under the gable overhang (ridge + one each side at frac k[1])."""
    s = 1 if n[2] > 0 else -1
    for f in k:
        for sx in ((0,) if f == 0 else (-1, 1)):
            x = sx * hw * f
            y = yr - hw * f * np.tan(np.radians(pitch)) - 0.75
            z0, z1 = z, z + s * out
            pts = [[x - 0.35, y + 0.35, z0], [x + 0.35, y + 0.35, z0], [x - 0.35, y - 0.4, z0], [x + 0.35, y - 0.4, z0],
                   [x - 0.35, y + 0.35, z1], [x + 0.35, y + 0.35, z1], [x - 0.35, y - 0.05, z1 - s * 0.6], [x + 0.35, y - 0.05, z1 - s * 0.6],
                   [x - 0.35, y + 0.0, z1], [x + 0.35, y + 0.0, z1]]
            nd.hullp(np.array(pts), "wood", color=LOG_D, grain=2)


def corner_posts(nd, hw, hd, y0, y1, color=LOG_D, t=0.6):
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * (hw - t / 2 + 0.12), (y0 + y1) / 2, sz * (hd - t / 2 + 0.12)), (t / 2, (y1 - y0) / 2, t / 2), "wood", None, 0.08,
                   color=color, grain=1)


def balcony(nd, x0, x1, zw, y, depth=2.6, n=FRONT, gap=None, flowers=None, seed=0, sides=True):
    """A carved balcony along a wall (zw = wall plane, n = FRONT/BACK or LEFT/RIGHT; x0..x1 along the wall in the wall
    frame's x): floor, scalloped valance, brackets, balusters, rail, flower boxes on the rail. gap = (g0, g1) leaves an
    opening in the front railing (a recipient's window)."""
    R = kit.wall(n)
    O = np.asarray(n, float) * zw

    def W(x, yy, z):
        return O + R @ np.array([x, yy, z])
    L = x1 - x0
    xm = (x0 + x1) / 2
    nd.box(W(xm, y - 0.22, depth / 2), (L / 2, 0.22, depth / 2), "wood", R, 0.06, color=LOG, plank=0.6, grain=0)
    A.scallop_row(nd, W(x0, 0, depth + 0.05), W(x1, 0, depth + 0.05), y - 0.44, max(3, int(L / 3.0)), depth=0.55, color=LOG_D,
                  thick=0.22, out=R[:, 2])
    for x in np.linspace(x0 + 0.6, x1 - 0.6, max(2, int(L / 4.5) + 1)):
        nd.hullp(np.array([W(x + sx * 0.25, yy, zz) for sx in (-1, 1) for (yy, zz) in ((y - 0.44, 0.0), (y - 0.44, depth - 0.3), (y - 2.4, 0.0))]),
                 "wood", color=LOG_D, grain=1)
    rail_h = 2.9
    xs = np.arange(x0 + 0.45, x1 - 0.3, 0.95)
    for x in xs:
        if gap and gap[0] - 0.2 < x < gap[1] + 0.2:
            continue
        nd.box(W(x, y + rail_h / 2, depth - 0.2), (0.3, rail_h / 2, 0.13), "wood", R, 0.0, color=LOG, grain=1)
    spans = [(x0, x1)] if not gap else [(x0, gap[0]), (gap[1], x1)]
    for (a, b) in spans:
        if b - a < 0.6:
            continue
        nd.box(W((a + b) / 2, y + rail_h + 0.18, depth - 0.2), ((b - a) / 2, 0.2, 0.3), "wood", R, 0.06, color=LOG_D, grain=0)
        nd.box(W((a + b) / 2, y + 0.4, depth - 0.2), ((b - a) / 2, 0.15, 0.2), "wood", R, 0.04, color=LOG_D, grain=0)
        if flowers is not None and b - a > 3.0:
            for xc in np.arange(a + 2.2, b - 1.2, 6.0):
                w = min(1.6, (b - xc) - 0.2)
                nd.box(W(xc, y + rail_h + 0.75, depth - 0.1), (w, 0.38, 0.4), "wood", R, 0.05, color=LOG_D, grain=0)
                pts = kit.lumpy((0, 0, 0), (w + 0.2, 0.55, 0.5), 20, seed=seed + int(xc * 10) % 97)
                nd.hullp(pts, "leaf", R, W(xc, y + rail_h + 1.25, depth - 0.05), color=PAL["leaf"], flowers=flowers, dot=0.5, cell=0.3)
                drape = kit.lumpy((0, 0, 0), (w * 0.9, 0.8, 0.35), 16, seed=seed + 31 + int(xc * 10) % 97)
                nd.hullp(drape, "leaf", R, W(xc, y + rail_h + 0.1, depth + 0.35), color=PAL["leaf"], flowers=flowers, dot=0.5, cell=0.3)
    if sides:
        for xe in (x0, x1):
            for zz in np.arange(0.6, depth - 0.3, 0.95):
                nd.box(W(xe + (0.15 if xe == x0 else -0.15), y + rail_h / 2, zz), (0.13, rail_h / 2, 0.3), "wood", R, 0.0, color=LOG, grain=1)
            nd.box(W(xe + (0.15 if xe == x0 else -0.15), y + rail_h + 0.18, depth / 2), (0.3, 0.2, depth / 2), "wood", R, 0.06, color=LOG_D,
                   grain=2)


def chimney_alp(nd, x, z, y0, y1, w=1.8):
    """A stone chimney with a little pitched cap (alpine)."""
    nd.box((x, (y0 + y1) / 2, z), (w / 2, (y1 - y0) / 2, w / 2), "stone", None, 0.12, color=STONE, course=0.7, block=1.2)
    for sx in (-1, 1):
        nd.box((x + sx * (w / 2 - 0.15), y1 + 0.6, z), (0.18, 0.6, w / 2), "stone", None, 0.05, color=STONE * 0.9, course=0.6, block=1.0)
    for sz in (-1, 1):
        nd.hullp([[x - w / 2 - 0.35, y1 + 1.2, z + sz * (w / 2 + 0.35)], [x + w / 2 + 0.35, y1 + 1.2, z + sz * (w / 2 + 0.35)],
                  [x - w / 2 - 0.35, y1 + 1.9, z], [x + w / 2 + 0.35, y1 + 1.9, z], [x - w / 2 - 0.35, y1 + 1.45, z + sz * (w / 2 + 0.35)],
                  [x + w / 2 + 0.35, y1 + 1.45, z + sz * (w / 2 + 0.35)], [x - w / 2 - 0.35, y1 + 2.15, z], [x + w / 2 + 0.35, y1 + 2.15, z]],
                 "shingle", color=PAL["cheese"], row=0, side=1, half=np.array([w, 0.3, w]))


def storeys(nd, hw, hd, ys, ye):
    """Stone ground storey 0..ys, board storey ys..ye, a cornice log between."""
    nd.box((0, ys / 2, 0), (hw, ys / 2, hd), "stone", None, 0.18, color=STONE, course=0.85, block=1.6)
    nd.box((0, (ys + ye) / 2, 0), (hw - 0.15, (ye - ys) / 2, hd - 0.15), "wood", None, 0.12, color=LOG, plank=0.62, grain=0)
    nd.box((0, ys + 0.2, 0), (hw + 0.2, 0.28, hd + 0.2), "wood", None, 0.08, color=LOG_D, grain=0)


def window_s(nd, O, n, w=2.1, h=2.6, T=None, shutter=True, flowers=True):
    A.win(nd, O, n, w, h, shutter=GREEN if shutter else None, flowers=(T or {}).get("flowers") if flowers else None, mull=(0, 1), **WS)


def door_s(nd, O, n, w=2.6, h=4.4, color=None, frame=None, step=True, **_kw):
    """A plank door with a carved head board, two strap hinges and a ring (cheap: about 90 triangles)."""
    R = kit.wall(n)
    O = np.asarray(O, float)
    frame = LOG_D if frame is None else frame

    def W(x, y, z):
        return O + R @ np.array([x, y, z])
    A.opening(nd, O, n, w / 2 + 0.45, -0.2, h + 0.7)
    nd.box(W(0, h / 2, 0.12), (w / 2, h / 2, 0.14), "wood", R, 0.0, color=color if color is not None else PAL["postblue"], painted=True,
           plank=0.55, grain=1)
    for sx in (-1, 1):
        nd.box(W(sx * (w / 2 + 0.22), h / 2, 0.2), (0.24, h / 2 + 0.1, 0.2), "wood", R, 0.0, color=frame, grain=1)
    nd.hullp(np.array([W(x, y, z) for z in (0.1, 0.42) for (x, y) in ((-w / 2 - 0.5, h), (w / 2 + 0.5, h), (-w / 2 - 0.3, h + 0.6),
                                                                      (w / 2 + 0.3, h + 0.6), (0, h + 0.85))]), "wood", color=frame, grain=0)
    for yy in (0.25, 0.72):
        nd.box(W(-w * 0.12, h * yy, 0.3), (w * 0.36, 0.1, 0.04), "metal", R, 0.0, color=PAL["iron"])
    nd.box(W(w * 0.3, h * 0.48, 0.32), (0.12, 0.12, 0.06), "metal", R, 0.0, color=PAL["brass"])
    if step:
        nd.box(W(0, 0.15, 0.55), (w / 2 + 0.5, 0.15, 0.5), "stone", R, 0.0, color=PAL["drystone"], course=0.3, block=1.4)


# ------------------------------------------------------------------ 1. chalet
def chalet(T, name="Chalet"):
    nd = kit.Node(name)
    hw, hd, ys, ye, p = 9.0, 8.0, 5.4, 11.0, 24
    storeys(nd, hw, hd, ys, ye)
    corner_posts(nd, hw, hd, ys, ye)
    yr = shingle_roof(nd, 2 * hd, hw, ye, p, o=2.6, og=2.8, R=rotY(90), color=T["roof"], ridge=T["ridge"], seed=11)
    for z, n in ((-hd, FRONT), (hd, BACK)):
        gable_boards(nd, hw, z, ye, yr, n)
        purlins(nd, hw, z, ye, yr, p, 2.6, n)
    A.porthole(nd, (0, ye + 1.6, -hd - 0.1), FRONT, 0.8, frame=LOG_D, sill=False, seg=10)
    # front: ground door + window; upper: balcony door between two shuttered windows, the carved balcony
    door_s(nd, (-4.0, 0.0, -hd), FRONT, 2.8, 4.6, color=T["doors"][0], surround=STONE)
    window_s(nd, (4.2, 1.8, -hd), FRONT, 2.2, 2.3, T, shutter=False)
    door_s(nd, (0, ys, -hd), FRONT, 2.4, 4.2, color=T["doors"][2], surround=LOG_D, step=False, arch=False)
    for x in (-5.4, 5.4):
        window_s(nd, (x, ys + 1.3, -hd), FRONT, 2.0, 2.5, T, flowers=False)
    balcony(nd, -hw - 0.3, hw + 0.3, hd, ys, 2.6, FRONT, flowers=T["flowers"], seed=3)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for z in (-3.6, 3.6):
            window_s(nd, (sx * hw, ys + 1.3, z), n, 2.0, 2.5, T)
        window_s(nd, (sx * hw, 1.8, 0), n, 1.8, 2.0, T, shutter=False, flowers=False)
    for x in (-4.2, 4.2):
        window_s(nd, (x, ys + 1.3, hd), BACK, 2.0, 2.5, T, flowers=False)
    door_s(nd, (3.0, 0.0, hd), BACK, 2.4, 4.2, color=T["doors"][1], surround=STONE)
    chimney_alp(nd, 4.6, 2.4, ye - 1.0, yr + 1.6)
    A.flush(nd)
    return nd


# ------------------------------------------------------------------ 2. grand chalet
def grand(T):
    nd = kit.Node("Grand")
    hw, hd, ys, ye, p = 11.0, 9.5, 6.0, 16.0, 22
    storeys(nd, hw, hd, ys, ye)
    nd.box((0, 11.0, 0), (hw + 0.2, 0.26, hd + 0.2), "wood", None, 0.08, color=LOG_D, grain=0)
    corner_posts(nd, hw, hd, ys, ye)
    yr = shingle_roof(nd, 2 * hd, hw, ye, p, o=2.8, og=3.0, R=rotY(90), color=T["roof"], ridge=T["ridge"], seed=21)
    for z, n in ((-hd, FRONT), (hd, BACK)):
        gable_boards(nd, hw, z, ye, yr, n)
        purlins(nd, hw, z, ye, yr, p, 2.8, n)
    A.porthole(nd, (0, ye + 1.9, -hd - 0.1), FRONT, 0.9, frame=LOG_D, sill=False, seg=10)
    door_s(nd, (0, 0.0, -hd), FRONT, 3.2, 5.2, color=T["doors"][1], surround=STONE)
    for x in (-6.5, 6.5):
        window_s(nd, (x, 2.0, -hd), FRONT, 2.4, 2.6, T, shutter=False)
    door_s(nd, (0, ys, -hd), FRONT, 2.4, 4.0, color=T["doors"][2], step=False)
    for x in (-6.3, 6.3):
        window_s(nd, (x, ys + 1.2, -hd), FRONT, 2.0, 2.4, T, flowers=False)
    for x in (-6.0, 0.0, 6.0):
        window_s(nd, (x, 12.2, -hd), FRONT, 2.0, 2.4, T, shutter=x != 0)
    balcony(nd, -hw - 0.3, hw + 0.3, hd, ys, 2.6, FRONT, flowers=T["flowers"], seed=5)
    for z in (-4.5, 4.5):
        window_s(nd, (hw, ys + 1.2, z), RIGHT, 2.0, 2.4, T, flowers=z < 0)
        window_s(nd, (hw, 12.2, z), RIGHT, 2.0, 2.4, T, shutter=False, flowers=False)
        window_s(nd, (-hw, 12.2, z), LEFT, 2.0, 2.4, T, flowers=z > 0)
    window_s(nd, (-hw, ys + 1.2, 0), LEFT, 2.0, 2.4, T, shutter=False, flowers=False)
    for x in (-5.0, 5.0):
        window_s(nd, (x, 12.2, hd), BACK, 2.0, 2.4, T, shutter=False, flowers=False)
    door_s(nd, (-4.0, 0.0, hd), BACK, 2.4, 4.4, color=T["doors"][0], surround=STONE)
    chimney_alp(nd, -5.5, 3.0, ye - 1.0, yr + 1.2, 2.0)
    A.flush(nd)
    return nd


# ------------------------------------------------------------------ 3. log barn
def log_row(nd, a, b, y, r, cuts=()):
    """A horizontal log from a to b (xz, along x or z) at height y, split round cuts [(t0, t1, y0, y1)] (t along a->b)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    d = (b - a) / L
    pieces, t = [], 0.0
    for (c0, c1, y0, y1) in sorted(cuts):
        if y0 - r < y < y1 + r:
            if c0 > t:
                pieces.append((t, c0))
            t = max(t, c1)
    if t < L:
        pieces.append((t, L))
    Rl = rotZ(-90) if abs(d[0]) > 0.5 else kit.rotX(90)
    if abs(d[0]) > 0.5 and d[0] < 0 or abs(d[2]) > 0.5 and d[2] < 0:
        a, d = b, -d
        pieces = [(L - e, L - s) for s, e in pieces]
    for s, e in pieces:
        if e - s > 0.5:
            nd.cyl(a + d * s + [0, y, 0], r, e - s, "log", Rl, 7, 0.0, color=LOG * (0.92 + 0.12 * ((int(y * 7) % 5) / 5)), lr=r)


def barn(T):
    nd = kit.Node("Barn")
    hw, hd, r = 12.0, 7.5, 0.5
    nd.box((0, 0.7, 0), (hw + 0.4, 0.7, hd + 0.4), "stone", None, 0.15, color=STONE, course=0.7, block=1.6)
    nd.box((0, 5.0, 0), (hw - 0.5, 3.6, hd - 0.5), "wood", None, 0.0, color=LOG_D * 0.8, grain=1, edges=False)
    door = (hw - 3.6, hw + 3.6, 1.4, 7.6)            # front double door (t along the wall from x = -hw)
    k = 0
    for y in np.arange(1.4 + r, 9.0, 2 * r * 0.95):
        off = 0.0 if k % 2 == 0 else r * 0.95
        log_row(nd, (-hw - 1.0, 0, -hd + off * 0), (hw + 1.0, 0, -hd), y + (0 if k % 2 == 0 else 0), r, [(door[0] + 1.0, door[1] + 1.0, door[2], door[3])])
        log_row(nd, (-hw - 1.0, 0, hd), (hw + 1.0, 0, hd), y, r)
        log_row(nd, (-hw, 0, -hd - 1.0), (-hw, 0, hd + 1.0), y + r * 0.95 * 0.5, r)
        log_row(nd, (hw, 0, -hd - 1.0), (hw, 0, hd + 1.0), y + r * 0.95 * 0.5, r, [(hd + 1.0 - 2.4, hd + 1.0 + 2.4, 2.2, 6.4)])
        k += 1
    ye = 9.0
    # double doors with Z braces, a hay door in the right gable, a small window at the back
    for sx in (-1, 1):
        x0 = sx * 1.8
        nd.box((x0, 4.5, -hd - 0.25), (1.75, 3.1, 0.2), "wood", None, 0.08, color=T["doors"][2], painted=True, plank=0.6, grain=1)
        for yy in (2.2, 6.8):
            nd.box((x0, yy, -hd - 0.5), (1.6, 0.22, 0.12), "wood", None, 0.03, color=LOG_D, grain=0)
        nd.seg((x0 - sx * 1.4, 2.3, -hd - 0.52), (x0 + sx * 1.4, 6.7, -hd - 0.52), (0.4, 0.2), "wood", up=(0, 0, 1.0), color=LOG_D, bevel=0.0)
        nd.box((x0 - sx * 1.6, 4.5, -hd - 0.55), (0.15, 0.5, 0.1), "metal", None, 0.02, color=PAL["iron"])
    nd.box((0, 7.9, -hd - 0.2), (3.9, 0.35, 0.35), "wood", None, 0.06, color=LOG_D, grain=0)
    nd.box((hw + 0.3, 4.3, 0), (0.18, 2.0, 2.2), "wood", None, 0.05, color=T["doors"][0], painted=True, plank=0.55, grain=1)
    yr = shingle_roof(nd, 2 * hw, hd, ye, 26, o=2.6, og=2.6, color=T["roof"], ridge=T["ridge"], seed=31)
    for x, n in ((-hw, LEFT), (hw, RIGHT)):
        sx = 1 if x > 0 else -1
        pts = []
        for d in (0.0, -0.5):
            pts += [[x + sx * d, ye - 0.3, -hd], [x + sx * d, ye - 0.3, hd], [x + sx * d, yr - 0.3, 0]]
        nd.hullp(np.array(pts), "wood", color=LOG, grain=1, plank=0.75, half=np.array([0.25, (yr - ye) / 2, hd]))
    nd.box((hw + 0.35, ye + 1.2, 0), (0.15, 1.0, 1.1), "wood", None, 0.04, color=T["doors"][1], painted=True, plank=0.5, grain=1)
    # a cheese ageing rack along the front under the eave (left of the doors)
    for k2, y in enumerate((1.6, 3.6)):
        nd.box((-8.0, y, -hd - 1.3), (3.2, 0.12, 0.7), "wood", None, 0.03, color=LOG, grain=0)
        for j in range(4):
            nd.cyl((-10.4 + j * 1.6, y + 0.12, -hd - 1.3), 0.7, 0.55, "wheel", None, 12, 0.12, y0=y + 0.4, rad=0.7, axis="y", band=0.2)
    for sx in (-1, 1):
        nd.box((-8.0 + sx * 3.1, 2.1, -hd - 1.3), (0.15, 2.1, 0.7), "wood", None, 0.03, color=LOG_D, grain=1)
    return nd


# ------------------------------------------------------------------ 4. cheese cellar
def cellar(T):
    nd = kit.Node("Cellar")
    nd.hullp(kit.lumpy((0, 0, 0), (9.5, 9.5, 9.0), 70, seed=41), "mtn", None, (0, -1.6, 1.5))
    nd.hullp(kit.lumpy((0, 0, 0), (5.0, 5.0, 4.5), 30, seed=42), "mtn", None, (6.0, -0.8, 5.0))
    # stone front with the round door
    nd.box((0, 3.4, -5.6), (5.2, 3.4, 1.2), "stone", None, 0.2, color=STONE, course=0.8, block=1.5)
    R = kit.rotX(90)
    nd.cyl((0, 3.3, -6.85), 2.5, 0.35, "wood", R, 16, 0.08, color=T["doors"][2], painted=True, plank=0.6, grain=1,
           half=np.array([2.5, 0.2, 2.5]))
    nd.lathe([(2.45, 0), (3.25, 0), (3.25, 0.55), (2.45, 0.55), (2.45, 0)], 16, "stone", R, (0, 3.3, -6.6), color=STONE * 1.06, course=0.9, block=0.9)
    for yy in (2.2, 4.4):
        nd.box((0, yy, -7.1), (2.0, 0.14, 0.06), "metal", None, 0.02, color=PAL["iron"])
    nd.cyl((1.4, 3.3, -7.15), 0.35, 0.1, "metal", R, 10, 0.0, color=PAL["brass"])
    # a little shingle hood above the door, a lantern, a vent chimney on the knoll
    for sx in (-1, 1):
        nd.hullp([[0, 7.9, -6.0], [0, 7.9, -8.6], [sx * 3.8, 6.5, -6.0], [sx * 3.8, 6.5, -8.6], [0, 8.25, -6.0], [0, 8.25, -8.6],
                  [sx * 3.8, 6.85, -6.0], [sx * 3.8, 6.85, -8.6]], "shingle", color=T["roof"], row=0, side=1, half=np.array([2, 0.2, 2]))
    nd.cyl((0, 8.2, -8.7), 0.35, 2.8, "log", kit.rotX(90), 7, 0.0, color=LOG_D, lr=0.35)
    nd.cyl((2.0, 5.6, 3.0), 0.75, 3.4, "stone", None, 8, 0.1, color=STONE, course=0.6, block=1.0)
    nd.cyl((2.0, 9.0, 3.0), 1.1, 0.35, "stone", None, 8, 0.1, color=STONE * 0.9, course=0.6, block=1.0)
    nd.seg((3.6, 5.6, -7.0), (3.6, 5.6, -8.2), 0.18, "metal", bevel=0.0, color=PAL["iron"])
    nd.cyl((3.6, 4.4, -8.2), 0.42, 1.1, "glass", None, 8, 0.0, color=C(255, 214, 140), half=np.array([0.4, 0.5, 0.4]), edges=False)
    # wheels of cheese stacked by the door
    for (x, z, n) in ((-4.0, -8.0, 3), (4.4, -8.8, 2), (-5.8, -7.0, 1)):
        for k in range(n):
            nd.cyl((x + 0.1 * k, k * 0.95, z), 1.15, 0.9, "wheel", None, 14, 0.18, y0=k * 0.95 + 0.45, rad=1.15, axis="y", band=0.3)
    return nd


# ------------------------------------------------------------------ Mayor Brie's town hall
def hall(T):
    nd = kit.Node("Hall")
    hw, hd, ys, ye, p = 15.0, 11.0, 7.0, 18.0, 24
    storeys(nd, hw, hd, ys, ye)
    nd.box((0, 12.6, 0), (hw + 0.2, 0.26, hd + 0.2), "wood", None, 0.08, color=LOG_D, grain=0)
    corner_posts(nd, hw, hd, ys, ye)
    bw, be, bp = 7.5, 19.5, 38
    yr = shingle_roof(nd, 2 * hw, hd, ye, p, o=2.6, og=2.4, color=T["roof"], ridge=T["ridge"], seed=51, sides=(1,))
    for sx in (-1, 1):                      # the front slope stops at the clock gable (never across Brie's window)
        Lp = hw + 2.4 - bw
        shingle_roof(nd, Lp, hd, ye, p, o=2.6, og=0.0, t=(sx * (bw + Lp / 2), 0, 0), color=T["roof"], ridge=T["ridge"], seed=54 + sx,
                     sides=(-1,), cap=False)
    for x, n in ((-hw, LEFT), (hw, RIGHT)):
        sx = 1 if x > 0 else -1
        pts = []
        for d in (0.0, -0.5):
            pts += [[x + sx * d, ye, -hd], [x + sx * d, ye, hd], [x + sx * d, yr - 0.3, 0]]
        nd.hullp(np.array(pts), "wood", color=LOG, grain=1, plank=0.75, half=np.array([0.25, (yr - ye) / 2, hd]))
    # the clock gable: a front bay rising above the eave with its own steep roof (ridge along z)
    nd.box((0, (ys + be) / 2, -hd + 4.0), (bw, (be - ys) / 2, 4.0), "wood", None, 0.1, color=LOG, plank=0.62, grain=0)
    ybr = shingle_roof(nd, 9.0, bw, be, bp, o=1.4, og=1.8, R=rotY(90), t=(0, 0, -hd + 4.5), color=T["roof"], ridge=T["ridge"], seed=52,
                       stones=False)
    gable_boards(nd, bw, -hd, be, ybr, FRONT)
    purlins(nd, bw, -hd, be, ybr, bp, 1.8, FRONT, k=(0.0,))
    for sx in (-1, 1):
        nd.box((sx * (bw - 0.2), (ys + be) / 2, -hd - 0.1), (0.35, (be - ys) / 2, 0.3), "wood", None, 0.06, color=LOG_D, grain=1)
    # Mayor Brie's opening: x -3..3, y 14..21 (a dark recess; the spot's sill, shutters and flower box go on it)
    nd.box((0, 17.5, -hd + 0.25), (3.0, 3.5, 0.3), "flat", None, 0.0, color=C(40, 34, 44), edges=False)
    A.opening(nd, (0, 14.0, -hd), FRONT, 6.6, -2.4, 7.4)
    # a carved cheese-wheel crest over the gable apex, flags at the corners
    nd.cyl((0, ybr - 2.6, -hd - 0.2), 1.1, 0.5, "wheel", kit.rotX(90), 14, 0.15, y0=0.0, rad=1.1, axis="y", band=0.3)
    for sx in (-1, 1):
        x = sx * (hw + 0.9)
        nd.cyl((x, ye - 3.0, -hd - 0.9), 0.18, 9.0, "metal", None, 6, 0.0, color=PAL["iron"])
        nd.ball((x, ye + 6.1, -hd - 0.9), 0.35, "metal", color=PAL["brass"])
        nd.hullp([[x, ye + 5.6, -hd - 0.9], [x, ye + 2.8, -hd - 0.9], [x + sx * 4.2, ye + 4.4, -hd - 0.9], [x, ye + 5.6, -hd - 0.75],
                  [x, ye + 2.8, -hd - 0.75], [x + sx * 4.2, ye + 4.4, -hd - 0.75]], "flat", color=PAL["cheese"])
        nd.seg((x - sx * 0.9, ye - 2.6, -hd), (x, ye - 2.6, -hd - 0.9), 0.18, "metal", bevel=0.0, color=PAL["iron"])
    # ground floor: arched double door, steps, windows; upper floors: windows clear of the mayor's opening
    A.doorway(nd, (0, 0.0, -hd), FRONT, 4.2, 6.2, color=T["doors"][0], surround=STONE * 1.05)
    nd.box((0, 0.2, -hd - 1.6), (3.6, 0.2, 1.0), "stone", None, 0.06, color=PAL["drystone"], course=0.4, block=1.4)
    for x in (-10.0, -5.6, 5.6, 10.0):
        window_s(nd, (x, 2.2, -hd), FRONT, 2.2, 2.8, T, shutter=False, flowers=abs(x) > 8)
    for x in (-11.4, 11.4):
        for yb in (8.4, 13.8):
            window_s(nd, (x, yb, -hd), FRONT, 2.1, 2.6, T)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for z in (-5.0, 5.0):
            window_s(nd, (sx * hw, 8.4, z), n, 2.1, 2.6, T, flowers=False)
            window_s(nd, (sx * hw, 13.8, z), n, 2.1, 2.6, T, shutter=False, flowers=False)
    for x in (-9.0, 0.0, 9.0):
        window_s(nd, (x, 11.0, hd), BACK, 2.1, 2.6, T, shutter=False, flowers=False)
    # ridge turret with four clock faces, louvres and a cheese-wedge weathervane
    tz = 3.0
    nd.box((0, yr + 2.0, tz), (2.4, 3.6, 2.4), "wood", None, 0.1, color=LOG, plank=0.6, grain=0)
    for k in range(4):
        n = np.array([np.sin(np.radians(90 * k)), 0, -np.cos(np.radians(90 * k))])
        c = np.array([0, yr + 3.0, tz]) + n * 2.45
        Rf = kit.wall(n) @ kit.rotX(90)
        nd.cyl(c, 1.75, 0.18, "flat", Rf, 12, 0.0, color=PAL["white"])
        nd.lathe([(1.7, 0), (2.05, 0), (2.05, 0.3), (1.7, 0.3), (1.7, 0)], 12, "metal", Rf, c, color=PAL["brass"])
        Rw = kit.wall(n)
        nd.box(c + Rw @ np.array([0, 0.55, 0.22]), (0.12, 0.6, 0.05), "metal", Rw, 0.0, color=PAL["ink"])
        nd.box(c + Rw @ np.array([0.45, -0.25, 0.22]) , (0.5, 0.1, 0.05), "metal", Rw @ rotZ(-30), 0.0, color=PAL["ink"])
    ytop = shingle_roof(nd, 4.8, 2.4, yr + 5.6, 40, o=0.7, og=0.6, t=(0, 0, tz), color=T["roof"], ridge=T["ridge"], seed=53, stones=False)
    nd.cyl((0, ytop + 0.3, tz), 0.15, 2.4, "metal", None, 6, 0.0, color=PAL["iron"])
    nd.hullp([[0, ytop + 2.0, tz], [0, ytop + 2.0, tz + 0.2], [2.2, ytop + 2.0, tz], [2.2, ytop + 2.0, tz + 0.2], [2.2, ytop + 3.2, tz],
              [2.2, ytop + 3.2, tz + 0.2]], "wheel", y0=0.0, rad=9.0, axis="z", band=0.0)
    chimney_alp(nd, -8.0, 4.0, ye - 1.0, yr + 0.8, 2.0)
    A.flush(nd)
    return nd


# ------------------------------------------------------------------ Shepherd Fennel's chalet
def fennel(T):
    nd = kit.Node("Fennel")
    hw, hd, ys, ye, p = 11.0, 9.0, 9.6, 16.5, 30
    nd.box((0, ys / 2, 0), (hw, ys / 2, hd), "stone", None, 0.18, color=STONE, course=0.85, block=1.6)
    nd.box((0, (ys + ye) / 2, 0), (hw - 0.15, (ye - ys) / 2, hd - 0.15), "wood", None, 0.12, color=LOG, plank=0.62, grain=0)
    nd.box((0, ys + 0.1, 0), (hw + 0.2, 0.28, hd + 0.2), "wood", None, 0.08, color=LOG_D, grain=0)
    corner_posts(nd, hw, hd, ys, ye)
    yr = shingle_roof(nd, 2 * hd, hw, ye, p, o=2.6, og=2.8, R=rotY(90), color=T["roof"], ridge=T["ridge"], seed=61)
    for z, n in ((-hd, FRONT), (hd, BACK)):
        gable_boards(nd, hw, z, ye, yr, n)
        purlins(nd, hw, z, ye, yr, p, 2.6, n, k=(0.0, 0.62))
    # Fennel's opening: x -3..3, y 12..19 on the front (dark recess), balcony floor top y 9.6 with a railing gap
    nd.box((0, 15.5, -hd + 0.25), (3.0, 3.5, 0.3), "flat", None, 0.0, color=C(40, 34, 44), edges=False)
    A.opening(nd, (0, 12.0, -hd), FRONT, 6.6, -2.4, 7.4)
    balcony(nd, -hw - 0.3, hw + 0.3, hd, 9.4, 3.0, FRONT, gap=(-4.6, 4.6), flowers=T["flowers"], seed=13)
    for x in (-8.7, 8.7):
        window_s(nd, (x, 11.4, -hd), FRONT, 1.8, 2.5, T, shutter=False)
    A.porthole(nd, (0, ye + 3.4, -hd - 0.1), FRONT, 0.9, frame=LOG_D, sill=False, seg=10)
    # the stone stable below: a wide plank door, a hay window; sheep fence beside it
    nd.box((-4.0, 3.0, -hd - 0.2), (2.6, 3.0, 0.2), "wood", None, 0.08, color=T["doors"][2], painted=True, plank=0.6, grain=1)
    nd.box((-4.0, 6.25, -hd - 0.2), (3.0, 0.3, 0.32), "wood", None, 0.06, color=LOG_D, grain=0)
    nd.seg((-6.2, 0.6, -hd - 0.45), (-1.8, 5.4, -hd - 0.45), (0.4, 0.2), "wood", up=(0, 0, 1.0), color=LOG_D, bevel=0.0)
    door_s(nd, (5.0, 0.0, -hd), FRONT, 2.6, 4.6, color=T["doors"][0], surround=STONE)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for z in (-3.8, 3.8):
            window_s(nd, (sx * hw, ys + 2.0, z), n, 2.0, 2.5, T)
        window_s(nd, (sx * hw, 3.6, 0), n, 1.6, 1.8, T, shutter=False, flowers=False)
    window_s(nd, (0, ys + 2.0, hd), BACK, 2.0, 2.5, T, flowers=False)
    chimney_alp(nd, -5.0, 3.0, ye - 1.0, yr + 1.0)
    # wool bales and a hay pile by the stable
    for (x, z) in ((-9.0, -11.2), (-11.4, -10.4)):
        nd.hullp(kit.lumpy((0, 0, 0), (1.1, 0.9, 1.1), 24, seed=int(x * 3) % 50), "leaf", None, (x, 0.9, z), color=C(246, 242, 228), cell=0.25)
    nd.hullp(kit.lumpy((0, 0, 0), (2.2, 1.4, 1.8), 30, seed=63), "leaf", None, (9.0, 1.1, -11.4), color=PAL["straw"], cell=0.3)
    A.flush(nd)
    return nd


# ------------------------------------------------------------------ cable-car top station
def cable_hut(T):
    nd = kit.Node("CableHut")
    hw, hd = 6.0, 5.0
    nd.box((0, 1.4, 0), (hw, 1.4, hd), "stone", None, 0.15, color=STONE, course=0.8, block=1.5)
    nd.box((0, 5.6, -1.5), (hw - 0.2, 2.8, hd - 1.7), "wood", None, 0.1, color=LOG, plank=0.6, grain=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * (hw - 0.4), 6.0, sz * (hd - 0.4)), (0.35, 3.2, 0.35), "wood", None, 0.06, color=LOG_D, grain=1)
    yr = shingle_roof(nd, 2 * hw, hd, 9.2, 24, o=2.0, og=1.8, color=T["roof"], ridge=T["ridge"], seed=71)
    door_s(nd, (-2.6, 2.8, -hd + 3.4), FRONT, 2.2, 3.6, color=T["doors"][0], surround=LOG_D, step=False, arch=False)
    window_s(nd, (2.6, 4.4, -hd + 3.4), FRONT, 2.0, 2.0, T)
    # the bull wheel (a big spoked wheel lying flat at the open back, cable groove), the cable stub
    c = np.array([0, 6.2, 3.0])
    nd.lathe([(3.3, -0.4), (3.8, -0.4), (3.8, 0.4), (3.3, 0.4), (3.3, -0.4)], 20, "metal", None, c, color=PAL["iron"])
    for k in range(6):
        a = np.radians(30 * k)
        nd.box(c, (3.4, 0.12, 0.18), "metal", rotY(30 * k), 0.0, color=PAL["iron"] * 1.2)
    nd.cyl(c - [0, 3.4, 0], 0.5, 3.8, "metal", None, 8, 0.05, color=PAL["iron"])
    nd.lathe([(0, 0), (0.9, 0), (0.9, 0.6), (0, 0.6)], 10, "metal", None, c - [0, 0.3, 0], color=PAL["brass"])
    for sx in (-1, 1):
        nd.seg(c + [sx * 3.55, 0, 0], c + [sx * 3.0, -1.0, 9.0], 0.3, "metal", bevel=0.0, color=C(60, 56, 64))
    nd.box((0, 3.0, 6.8), (hw, 0.3, 2.0), "wood", None, 0.05, color=LOG, plank=0.6, grain=0)
    return nd
