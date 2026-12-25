"""Cheese Mountain (Rindleford's landmark; style.md "The sky" + town table; the Producer's brief: a mountain that is
obviously cheese and a joy to fly around). Nodes, all in the TOWN frame of Layout.Towns.Rindleford (x right, z back
= away from the Scarecrow, y = world height), origin = the mountain centre on the ground (-650, 0, -800):
  MtnRock0..3    the base in quarters: a grassy, bouldery foot round the Foothill shelf (top y 50, r 290), crumbly rock
                 cliffs up to the RockTier shelf (top y 125, r 225), meadow on both shelves
  MtnCheese0..3  the giant cheese wheel the town sits on (Plateau, r 175, 120 -> 230): a bulging waxy rind with
                 crumbly breaks, hole craters, a rounded lip and melted drips running down onto the rock shelf
  MtnTop         the plateau top (y 230.5): alpine meadow with the town's paths painted in (assets/rindleford/out/paths.json)
Landmark nodes (own frame: origin = Layout.Towns.Rindleford.landmark, base on the plateau, front -Z = the town):
  MtnWheel       the giant CUT WHEEL standing on the back rim (radius 75, 50 thick, centre 79 up): a wedge sector cut out
                 of its upper right, three holes big enough to fly through (World colliders mirror WHEEL below), rind
                 side, Cheese faces with a rind band, craters, stone chocks and a pool of melted cheese at its foot
  MtnWedge       the slice that was cut out, lying on its side beside the wheel (its own hole to fly through)
Every visual surface is at or outside the Layout.Terrain colliders (cylinders), so a bird never meets an invisible wall.
"""
import numpy as np

import kit
import paint  # noqa: F401  (registers the painters)
from kit import PAL, C
from meshlib import K

# ------------------------------------------------------------------ shared numbers (World/Rindleford mirrors these)
WHEEL = dict(R=75.0, T=50.0, y0=79.0, notch=(25.0, 80.0),
             holes=[(-36.0, 100.0, 15.0), (20.0, 44.0, 16.0), (-30.0, 45.0, 14.0)])   # (x, y, r) in the landmark frame
WEDGE = dict(R=72.0, T=44.0, ang=52.0, hole=(40.0, 17.5, 11.5))                        # sector radius, thickness, angle
WEDGE_AT = (52.0, -60.0, -18.0)     # landmark-frame x, z (the apex) and yaw of the lying wedge (rind arc to the right)
TOP_Y = 230.5


def add_raw(nd, v, f, kind, angle=40.0, **params):
    """Node.add without the inside-out flip (open terrain surfaces): faces must already wind outward."""
    params.setdefault("color", PAL["cream"])
    mid = len(nd.specs)
    nd.specs.append(dict(kind=kind, R=np.eye(3), t=np.zeros(3), **params))
    p = K.Part(np.asarray(v, np.float64), np.asarray(f, np.int64), mid)
    nd.parts.append(K.weld_split(p, angle))
    return mid


def grid_faces(ni, nj):
    f = []
    for i in range(ni - 1):
        for j in range(nj - 1):
            a, b, c, d = i * nj + j, (i + 1) * nj + j, i * nj + j + 1, (i + 1) * nj + j + 1
            f += [(a, b, c), (b, d, c)]
    return np.array(f, np.int64)


def orient_up(v, f):
    """Flip all faces if the average face normal points down (terrain surfaces face up / out)."""
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return f if n[:, 1].sum() >= 0 else f[:, ::-1].copy()


def orient_out(v, f):
    """Flip all faces if they point toward the mountain axis (walls)."""
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    c = (v[f[:, 0]] + v[f[:, 1]] + v[f[:, 2]]) / 3
    out = np.einsum("ij,ij->i", n[:, [0, 2]], c[:, [0, 2]])
    return f if out.sum() >= 0 else f[:, ::-1].copy()


def ring_surface(a0, a1, nseg, prof, disp=None):
    """Revolve a (r, y, w) profile between angles a0..a1 (degrees, 0 = +z back, 90 = +x right). disp(p, w) -> outward
    radial offset per vertex (crumbly cliffs); returns (v, f)."""
    th = np.radians(np.linspace(a0, a1, nseg + 1))
    pr = np.asarray(prof, float)
    V = np.zeros((len(th), len(pr), 3))
    for i, t in enumerate(th):
        for j, (r, y, w) in enumerate(pr):
            V[i, j] = (np.sin(t) * r, y, np.cos(t) * r)
    if disp is not None:
        flat = V.reshape(-1, 3)
        w = np.tile(pr[:, 2], len(th))
        d = disp(flat, w)
        rad = np.hypot(flat[:, 0], flat[:, 2])
        k = (rad + d) / np.maximum(rad, 1e-6)
        flat[:, 0] *= k
        flat[:, 2] *= k
        V = flat.reshape(V.shape)
    return V.reshape(-1, 3), grid_faces(len(th), len(pr))


# ------------------------------------------------------------------ the rock and meadow base
ROCK_PROF = [(320, -2.5, 0), (306, 0.2, 0.15), (298, 3.5, 0.7), (294, 14, 1), (292.4, 30, 1), (291.4, 44, 1), (290.6, 49.0, 0.7),
             (289.0, 50.35, 0.15), (284, 50.32, 0), (268, 50.3, 0), (250, 50.3, 0), (234, 50.32, 0), (231, 50.5, 0.2),
             (229.6, 53, 0.7), (228.8, 66, 1), (228.0, 82, 1), (227.2, 98, 1), (226.4, 112, 1), (225.7, 121, 0.9),
             (225.1, 124.6, 0.5), (223.8, 125.35, 0.1), (218, 125.32, 0), (200, 125.3, 0), (185, 125.3, 0), (177.6, 125.2, 0),
             (176.4, 121.0, 0)]


def rock_disp(p, w):
    big = kit.fbm(p * np.array([1, 0.35, 1]), 26.0, 3, 301)
    fine = kit.fbm(p, 7.0, 2, 302)
    butt = np.clip(kit.fbm(p * np.array([1, 0.05, 1]), 40.0, 2, 303) * 2.0, 0, 1)
    d = np.clip(2.6 + 4.2 * big + 1.2 * fine + 5.0 * butt, 0.0, 12.0)
    return w * d


def rock_node(q, nseg=72):
    nd = kit.Node(f"MtnRock{q}")
    a0 = q * 90.0
    v, f = ring_surface(a0, a0 + 90.0, nseg, ROCK_PROF, rock_disp)
    # shelves get a soft roll (+-0.25) away from their edges
    r = np.hypot(v[:, 0], v[:, 2])
    shelf = ((r > 234) & (r < 285)) | ((r > 182) & (r < 219))
    v[shelf, 1] += np.abs(kit.fbm(v[shelf], 18.0, 2, 304)) * 0.4
    f = orient_up(v, f)
    add_raw(nd, v, f, "mtn", 55.0)
    # boulders on the shelves and at the foot (outside the town), scree heaps at the cliff feet
    rng = np.random.default_rng(310 + q)
    for k in range(16):
        a = np.radians(a0 + rng.uniform(4, 86))
        band = rng.choice([0, 1, 2])
        rr = [rng.uniform(296, 312), rng.uniform(240, 282), rng.uniform(186, 216)][band]
        y = [0.0, 50.3, 125.3][band]
        s = rng.uniform(2.5, 6.5) * (1.4 if band == 0 else 1.0)
        c = np.array([np.sin(a) * rr, y - s * 0.25, np.cos(a) * rr])
        nd.hullp(kit.lumpy((0, 0, 0), (s * 1.2, s * 0.8, s), 18, seed=int(rng.integers(999))), "mtn", kit.rotY(rng.uniform(0, 360)), c)
    return nd


# ------------------------------------------------------------------ the cheese wheel (plateau side)
CHEESE_PROF = [(177.2, 124.6, 0), (178.6, 130, 0.2), (179.6, 140, 0.4), (180.4, 152, 0.5), (180.9, 164, 0.6), (181.1, 176, 0.6),
               (181.0, 188, 0.6), (180.6, 199, 0.5), (179.9, 209, 0.4), (179.0, 217, 0.3), (178.1, 223, 0.2), (177.2, 227.2, 0.1),
               (176.1, 229.6, 0), (174.4, 231.0, 0), (172.2, 231.5, 0), (169.8, 231.3, 0), (167.6, 230.8, 0), (165.4, 230.52, 0)]


def side_holes(rng, n=26):
    """Hole craters on the wheel's side: (angle deg, y, radius, depth)."""
    out = []
    while len(out) < n:
        a = rng.uniform(0, 360)
        y = rng.uniform(140, 214)
        r = rng.choice([rng.uniform(5, 8), rng.uniform(8, 13), rng.uniform(13, 18)], p=[0.45, 0.4, 0.15])
        ok = all(abs(((a - b + 180) % 360) - 180) * np.pi / 180 * 180 > r + rb + 3 or abs(y - yb) > r + rb + 3 for b, yb, rb, _ in out)
        if ok:
            out.append((a, y, r, min(r * 0.5, 6.0)))
    return out


HOLES = side_holes(np.random.default_rng(3333))


def cheese_disp(p, w):
    rad = np.hypot(p[:, 0], p[:, 2])
    ang = np.degrees(np.arctan2(p[:, 0], p[:, 2]))
    d = w * (0.6 * kit.fbm(p * np.array([1, 0.5, 1]), 14.0, 2, 321))
    for (a, y, r, dep) in HOLES:
        da = ((ang - a + 180) % 360 - 180) * np.pi / 180 * rad
        dd = np.hypot(da, p[:, 1] - y) / r
        d = d - np.where(dd < 1, dep * np.sqrt(np.clip(1 - dd * dd, 0, 1)), 0) * (w > 0.05)
    return d


def drip(nd, ang, length, width, seed, y_top=231.2, pool=False):
    """A melted drip from the lip down the wall (a chain of convex slices hugging the rind), a bulb at the end."""
    rng = np.random.default_rng(seed)
    a = np.radians(ang)
    out = np.array([np.sin(a), 0, np.cos(a)])
    side = np.array([np.cos(a), 0, -np.sin(a)])
    prof = np.asarray(CHEESE_PROF)[:, :2]

    def wall_r(y):
        ys, rs = prof[:, 1], prof[:, 0]
        o = np.argsort(ys)
        return float(np.interp(y, ys[o], rs[o]))
    ys = list(np.linspace(y_top, y_top - length, max(4, int(length / 9)) + 1))
    pts = []
    for k, y in enumerate(ys):
        t = k / (len(ys) - 1)
        wd = width * (1 - 0.35 * t + 0.25 * np.sin(t * 7 + seed)) * (1.35 if k == len(ys) - 1 else 1.0)
        th = 1.0 + 0.9 * (wd / width) + (0.6 if k == len(ys) - 1 else 0)
        r = wall_r(min(y, 229.0)) - 0.4
        c = out * r + np.array([0, y, 0]) + side * rng.uniform(-0.5, 0.5)
        if y > 229.0:
            c = out * (172.0 + (y_top - y)) + np.array([0, y_top + 0.15, 0])
        pts.append((c, wd, th))
    for (c0, w0, t0), (c1, w1, t1) in zip(pts[:-1], pts[1:]):
        P = []
        for (c, w, t) in ((c0, w0, t0), (c1, w1, t1)):
            for e in np.linspace(0, 2 * np.pi, 8, endpoint=False):
                P.append(c + side * np.cos(e) * w / 2 + out * (np.sin(e) * t * 0.5 + t * 0.35))
        nd.hullp(np.array(P), "drip", angle=70.0)
    c, w, t = pts[-1]
    nd.ball(c + out * t * 0.5, w * 0.55, "drip", seg=10, rings=6, scale=(1.0, 1.25, 0.6 * t / max(w * 0.55, 0.1) * 2))
    if pool:
        pc = out * 186.0 + np.array([0, 125.3, 0])
        nd.hullp(kit.lumpy((0, 0, 0), (w * 1.5, 0.7, w * 1.2), 26, seed=seed + 7), "drip", kit.wall(out), pc)


DRIPS = [(12, 40, 9), (38, 70, 12), (61, 24, 7), (83, 104, 14), (101, 52, 10), (128, 30, 8), (152, 88, 13), (176, 46, 9),
         (199, 104, 12), (222, 28, 8), (247, 64, 11), (268, 36, 9), (293, 104, 15), (316, 54, 10), (338, 32, 8), (355, 76, 11)]


def cheese_node(q, nseg=84):
    nd = kit.Node(f"MtnCheese{q}")
    a0 = q * 90.0
    v, f = ring_surface(a0, a0 + 90.0, nseg, CHEESE_PROF, cheese_disp)
    f = orient_out(v, f)
    holes = np.array([[np.sin(np.radians(a)) * 180.5, y, np.cos(np.radians(a)) * 180.5, r * 0.95] for (a, y, r, _) in HOLES])
    add_raw(nd, v, f, "rind", 50.0, holes=holes)
    for k, (ang, length, width) in enumerate(DRIPS):
        if a0 + 3 <= ang < a0 + 87:
            drip(nd, ang, length, width, 400 + k, pool=length > 100)
    return nd


def top_node(paths=None, shade=None):
    nd = kit.Node("MtnTop")
    rs = [0, 12, 26, 42, 58, 66, 74, 90, 106, 122, 138, 152, 160, 166.2]
    nseg = 96
    th = np.radians(np.linspace(0, 360, nseg + 1))
    V = np.array([(np.sin(t) * r, TOP_Y, np.cos(t) * r) for t in th for r in rs])
    f = orient_up(V, grid_faces(len(th), len(rs)))
    add_raw(nd, V, f, "alp", 30.0, paths=paths or [], shade=shade or [], plaza=66.0)
    return nd


# ------------------------------------------------------------------ the cut wheel and its wedge (SDF)
def _smax(a, b, k):
    h = np.clip(0.5 - 0.5 * (b - a) / k, 0, 1)
    return a * h + b * (1 - h) + k * h * (1 - h)


def wheel_sdf(P):
    R, T, y0 = WHEEL["R"], WHEEL["T"], WHEEL["y0"]
    x, y, z = P[:, 0], P[:, 1] - y0, P[:, 2]
    rr = np.hypot(x, y)
    q0, q1 = rr - (R - 3.0), np.abs(z) - (T / 2 - 3.0)
    d = np.hypot(np.maximum(q0, 0), np.maximum(q1, 0)) + np.minimum(np.maximum(q0, q1), 0) - 3.0
    t1, t2 = np.radians(WHEEL["notch"][0]), np.radians(WHEEL["notch"][1])
    n1 = np.array([-np.cos(t1), np.sin(t1)])
    n2 = np.array([np.cos(t2), -np.sin(t2)])
    sec = np.maximum(x * n1[0] + y * n1[1], x * n2[0] + y * n2[1])
    d = _smax(d, -sec, 2.5)
    for (hx, hy, hr) in WHEEL["holes"]:
        dh = np.hypot(x - hx, y - (hy - y0)) - hr
        d = _smax(d, -dh, 2.0)
    # craters (dimples) on the faces and the rind
    rng = np.random.default_rng(77)
    for _ in range(14):
        a = rng.uniform(0, 2 * np.pi)
        rad = rng.uniform(12, R - 12)
        cx, cy = np.sin(a) * rad, np.cos(a) * rad
        ok = all(np.hypot(cx - hx, cy - (hy - y0)) > hr + 9 for hx, hy, hr in WHEEL["holes"])
        ang = np.degrees(np.arctan2(cx, cy)) % 360
        if not ok or WHEEL["notch"][0] - 8 < ang < WHEEL["notch"][1] + 8:
            continue
        rs = rng.uniform(3.5, 7.0)
        zc = rng.choice([-1, 1]) * (T / 2 + rs * 0.45)
        d = _smax(d, -(np.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - zc) ** 2) - rs), 1.2)
    d = d + kit.fbm(P, 5.0, 2, 501).astype(np.float64) * 0.35
    return d.astype(np.float32)


def wedge_sdf(P):
    """The cut slice lying on one cut face: sector in the local x-z plane (apex at the origin, pointing -x toward
    the town side, thickness along y), lifted so it rests on y = 0."""
    R, T, ang = WEDGE["R"], WEDGE["T"], np.radians(WEDGE["ang"])
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    # local wedge coords: u along the ground cut face (+x), w up the angle; thickness along z
    rr = np.hypot(x, y)
    q0, q1 = rr - (R - 2.5), np.abs(z) - (T / 2 - 2.5)
    d = np.hypot(np.maximum(q0, 0), np.maximum(q1, 0)) + np.minimum(np.maximum(q0, q1), 0) - 2.5
    lo = -y                                         # above the ground cut face (y >= 0)
    hi = x * np.sin(ang) * -1 + y * np.cos(ang)     # below the upper cut face (angle ang from +x)
    d = _smax(_smax(d, lo, 2.0), hi, 2.0)
    hx, hy, hr = WEDGE["hole"]
    d = _smax(d, -(np.hypot(x - hx, y - hy) - hr), 1.8)
    nu = np.array([-np.sin(ang), np.cos(ang)])          # outward normal of the sloped cut face
    for (t, zz, rs) in ((22.0, -10.0, 5.0), (48.0, 9.0, 6.5), (60.0, -8.0, 4.0), (34.0, 13.0, 3.5), (14.0, 4.0, 3.0)):
        cx, cy = np.cos(ang) * t + nu[0] * rs * 0.4, np.sin(ang) * t + nu[1] * rs * 0.4
        d = _smax(d, -(np.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - zz) ** 2) - rs), 1.0)
    for (cx, cy, rs) in ((20.0, 8.0, 4.0), (55.0, 30.0, 5.0)):
        d = _smax(d, -(np.sqrt((x - cx) ** 2 + (y - cy) ** 2 + (z - T / 2 - rs * 0.4) ** 2) - rs), 1.0)
    d = d + kit.fbm(P, 4.0, 2, 511).astype(np.float64) * 0.3
    return d.astype(np.float32)


def sdf_mesh(fn, lo, hi, res, budget, smooth=4):
    v, f = K.from_sdf(fn, lo, hi, res, 0)
    v, f = K.clean_organic(v, f, budget, smooth=smooth)
    return np.asarray(v, float), np.asarray(f, np.int64)


def wheel_node(budget=7400, res=1.0):
    nd = kit.Node("MtnWheel")
    R, T, y0 = WHEEL["R"], WHEEL["T"], WHEEL["y0"]
    v, f = sdf_mesh(wheel_sdf, (-R - 3, y0 - R - 3, -T / 2 - 3), (R + 3, y0 + R + 3, T / 2 + 3), res, budget)
    f = orient_closed(v, f)
    add_raw(nd, v, f, "wheel", 60.0, y0=y0, rad=R, axis="z", band=5.0)
    # stone chocks and a pool of melted cheese under the wheel
    for sx in (-1, 1):
        c = np.array([sx * 25.0, 3.0, 0.0])
        nd.hullp(kit.lumpy((0, 0, 0), (12.0, 8.5, T / 2 + 3), 30, seed=60 + sx), "mtn", kit.rotZ(sx * 12), c)
    nd.hullp(kit.lumpy((0, 0, 0), (20.0, 1.0, 16.0), 30, seed=66), "drip", None, (6.0, 0.2, -T / 2 - 9))
    nd.hullp(kit.lumpy((0, 0, 0), (12.0, 0.9, 10.0), 24, seed=67), "drip", None, (-14.0, 0.2, T / 2 + 6))
    return nd


def wedge_node(budget=2600, res=0.9):
    nd = kit.Node("MtnWedge")
    R, T = WEDGE["R"], WEDGE["T"]
    v, f = sdf_mesh(wedge_sdf, (-3, -3, -T / 2 - 3), (R + 3, R * np.sin(np.radians(WEDGE["ang"])) + 3, T / 2 + 3), res, budget)
    f = orient_closed(v, f)
    # authored with thickness along z; the painter wants the sector axis: it uses axis "y" -> swap via R (rotX 90)
    add_raw(nd, v, f, "wheel_w", 60.0, y0=0.0, rad=R, band=4.0)
    return nd


def orient_closed(v, f):
    c = v.mean(0)
    a, b, cc = v[f[:, 0]] - c, v[f[:, 1]] - c, v[f[:, 2]] - c
    return f if np.einsum("ij,ij->i", a, np.cross(b, cc)).sum() >= 0 else f[:, ::-1].copy()


def p_wheel_w(s, P, N, L, Ln):
    """The lying wedge: its sector faces are the +-z faces (axis z through the apex at the origin, y0 = 0)."""
    return kit.PAINTERS["wheel"](dict(s, axis="z"), P, N, L, Ln)


kit.PAINTERS.update(wheel_w=p_wheel_w)
