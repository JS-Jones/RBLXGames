"""Millwhistle shape helpers (farm village, style.md town table): rounded thatch-shaped roofs, gambrel tile roofs,
plank walls, fieldstone, the "thatch" painter. Frame as everywhere: origin = base centre, front -Z, ridge along x
unless a rotation R is given."""
import numpy as np

import arch as A
import kit
from kit import PAL, fbm, h01, jitter, noise, smooth

C = kit.C
LAV, LAVD = PAL["lavender"], C(100, 70, 170)
PLANK = C(238, 226, 200)          # cream-painted planks
BARNPLANK = C(206, 170, 118)      # warm straw-brown barn boards
FIELD = C(178, 168, 150)          # fieldstone


def p_thatch(s, P, N, L, Ln):
    """Thatch painted in the town colour: strands down the slope, layered courses with a darker lip, soft blotches."""
    c = np.asarray(s["color"])
    ax = s.get("axis", 0)                          # local axis along the ridge
    along = L[:, ax]
    y = P[:, 1]
    q = np.stack([along * 3.2, y * 0.35, np.zeros(len(P))], 1)
    strand = fbm(q, 1.0, 3, 301) * 0.22 + noise(np.stack([along * 7.0, y * 0.8, np.zeros(len(P))], 1), 1.0, 302) * 0.07
    course = s.get("course", 1.4)
    fy = (y / course) - np.floor(y / course)
    lip = 1 - 0.16 * smooth(0.0, 0.25, 0.25 - np.minimum(fy, 0.25))
    blot = fbm(P, 3.0, 2, 303) * 0.06
    out = c[None] * (1 + strand + blot)[:, None] * lip[:, None]
    fleck = smooth(0.3, 0.5, noise(np.stack([along * 6.0, y * 0.9, np.zeros(len(P))], 1), 1.0, 304))
    out = out * (1 - 0.2 * fleck)[:, None] + PAL["straw"][None] * (0.2 * fleck)[:, None]
    under = N[:, 1] < -0.3
    out[under] *= 0.6
    return out


kit.PAINTERS.setdefault("thatch", p_thatch)


def thatch_roof(nd, L, D, ye, yr, o=1.2, og=1.0, hip=3.0, R=None, t=(0, 0, 0), color=None, seg=10, bulge=0.35, thick=1.0):
    """A rounded thatch roof: one convex loaf (hipped, rounded ends) over walls L x 2D whose tops are at ye; the
    eave drops `o` past the walls, the ridge is at yr. Returns the hull's mid-slope height helper (yr)."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    color = LAV if color is None else color
    ze = D + o
    y0 = ye - o * 0.55
    pts = []
    hx = L / 2 + og

    def prof(a, sh):
        z = np.cos(a) * ze * sh
        top = y0 + (yr - y0) * (0.25 + 0.75 * sh)
        yy = y0 + (top - y0) * (1 - abs(np.cos(a)) ** (1.25 + bulge)) ** 0.9
        return z, yy
    for xs, sh in ((hx, 1.0), (hx + hip * 0.5, 0.78), (hx + hip, 0.42)):
        lift = (1 - sh) * (yr - y0) * 0.35
        for k in range(seg + 1):
            z, yy = prof(np.pi * k / seg, sh)
            for sx in (-1, 1):
                pts.append([sx * xs, max(yy, y0 + lift), z])
        for sx in (-1, 1):
            pts.append([sx * xs, y0 + lift - thick, ze * sh * 0.98])
            pts.append([sx * xs, y0 + lift - thick, -ze * sh * 0.98])
    pts = np.array(pts)
    pts = pts @ R.T + t
    nd.hullp(pts, "thatch", None, (0, 0, 0), angle=50.0, color=color, axis=0 if abs(R[0, 0]) > 0.5 else 2)
    return yr


def eyebrow(nd, x, ze, y, w=5.0, h=2.0, color=None, R=None, t=(0, 0, 0)):
    """An eyebrow bump in a thatch slope over a dormer window at (x, y, -ze) (front slope)."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    pts = []
    for k in range(9):
        a = np.pi * k / 8
        px = x + np.cos(a) * w / 2
        py = y + np.sin(a) * h
        pts += [[px, py, -ze - 0.6], [px, py + 0.9, -ze + 2.2]]
    pts += [[x - w / 2 - 0.8, y - 0.3, -ze + 0.4], [x + w / 2 + 0.8, y - 0.3, -ze + 0.4], [x, y + h + 1.2, -ze + 3.0]]
    pts = np.array(pts) @ R.T + np.asarray(t, float)
    nd.hullp(pts, "thatch", None, (0, 0, 0), angle=50.0, color=LAV if color is None else color)


def ridge_roll(nd, x0, x1, y, z=0.0, color=None):
    nd.cyl((x0, y, z), 0.75, x1 - x0, "thatch", kit.rotZ(-90), 10, 0.2, color=(LAVD if color is None else color), axis=1, course=0.5)


def slope_tiles(nd, Lx, a, b, side, color, rowh=1.15, thk=0.3, R=None, t=(0, 0, 0), seed=0, moss=0.0, x0=0.0):
    """Tile rows on one roof plane (ridge along x): from the lower edge a = (y, z) up to the upper edge b = (y, z),
    rows run along x (length Lx, centred on x0). side = +1 / -1 (which way the plane faces in z)."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    S = float(np.linalg.norm(d))
    N = max(2, int(round(S / rowh)))
    wr = S / N
    up = np.array([0, d[0], d[1]]) / S                 # up the slope
    nn = np.array([0, abs(d[1]), -np.sign(d[1]) * abs(d[0])]) / S
    if nn[1] < 0:
        nn = -nn
    tilt = np.arctan(thk / wr) * 0.8
    for k in range(N):
        c = np.array([x0, a[0], a[1]]) + up * ((k + 0.5) * wr) + nn * thk * 0.9
        # piece frame: x along ridge, y = out of roof, z = down the slope (tilted a little so rows overlap)
        dz = -up
        ny = nn
        ct, st = np.cos(tilt), np.sin(tilt)
        dz2 = dz * ct + ny * st
        ny2 = ny * ct - dz * st
        Rr = np.stack([np.cross(ny2, dz2), ny2, dz2], 1)
        if Rr[0, 0] < 0:
            Rr[:, 0] *= -1
        nd.box(t + R @ c, (Lx / 2, thk / 2, wr * 0.62), "tile", R @ Rr, 0.0, color=color, row=k, side=side + seed,
               offset=0.5 * (k % 2), moss=moss * (1 - k / max(N - 1, 1)))
    return N


def plank_wall(nd, c, half, n_axis=2, color=None, plank=0.9, R=None, ground=0.0):
    """A box of vertical painted planks (grain up)."""
    nd.box(c, half, "wood", R, 0.12, color=PLANK if color is None else color, plank=plank, grain=1, painted=True)


def field_box(nd, c, half, R=None, color=None):
    nd.box(c, half, "stone", R, 0.25, color=FIELD if color is None else color, course=0.85, block=1.25)


def poly_wall(nd, pts2, z0, z1, kind="wood", **kw):
    """A convex wall from a 2D (x, y) outline extruded between z0 and z1 (gambrel gable ends)."""
    P = [[x, y, z] for (x, y) in pts2 for z in (z0, z1)]
    kw.setdefault("color", PLANK)
    if kind == "wood":
        kw.setdefault("plank", 0.9)
        kw.setdefault("grain", 1)
        xs = [p[0] for p in pts2]
        ys = [p[1] for p in pts2]
        kw.setdefault("half", np.array([(max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2, abs(z1 - z0) / 2]))
    nd.hullp(np.array(P), kind, None, (0, 0, 0), **kw)


def barn_doors(nd, O, n, w=6.4, h=7.2, color=None, trim=None):
    """Big double barn doors with white Z braces and a frame."""
    R = kit.wall(n)
    color = BARNPLANK * 0.8 if color is None else color
    trim = PAL["white"] if trim is None else trim
    A.opening(nd, O, n, w / 2 + 0.6, -0.2, h + 0.6)
    W = lambda x, y, z: np.asarray(O, float) + R @ np.array([x, y, z])   # noqa: E731
    for sx in (-1, 1):
        nd.box(W(sx * w / 4, h / 2, 0.12), (w / 4 - 0.05, h / 2, 0.14), "wood", R, 0.05, color=color, plank=0.6, grain=1)
        for y in (0.5, h - 0.5):
            nd.box(W(sx * w / 4, y, 0.3), (w / 4 - 0.15, 0.22, 0.08), "wood", R, 0.0, color=trim, grain=0)
        a, b = W(sx * 0.3, 0.7, 0.3), W(sx * (w / 2 - 0.3), h - 0.7, 0.3)
        nd.seg(a, b, (0.4, 0.14), "wood", up=R[:, 2], color=trim, bevel=0.0)
        nd.box(W(sx * 0.35, h * 0.5, 0.36), (0.1, 0.4, 0.06), "metal", R, 0.0, color=PAL["iron"])
    for sx in (-1, 1):
        nd.box(W(sx * (w / 2 + 0.3), h / 2, 0.2), (0.3, h / 2 + 0.3, 0.22), "wood", R, 0.05, color=trim, grain=1)
    nd.box(W(0, h + 0.3, 0.2), (w / 2 + 0.6, 0.3, 0.22), "wood", R, 0.05, color=trim, grain=0)
