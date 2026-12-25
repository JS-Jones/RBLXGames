"""Gullhaven building pieces (in the house frame: origin = base centre, front -Z). Wall pieces take O (point on the
wall surface, element bottom centre) and n (outward normal), like assets/arch.py.

clap_box      a clapboard wall block with white corner boards
gable_clap    a clapboard gable triangle on a wall plane
shingle_roof  arch.gable_roof re-painted as cedar shingles (teal), returns the ridge height
tin_roof      a corrugated tin gable roof of overlapping sheets (2 rows per side), ridge flashing, barge boards
door          a ledged plank door in a white board casing with a fanlight, iron strap hinges, a granite step
sash          arch.win with clapboard-house defaults (white frame, wood sill)
stone_chimney granite chimney with a cap and 1-2 pots
fish          a chunky fish (Fish goods colours), body along local +x
"""
import numpy as np

import arch as A
import kit
import paint  # noqa: F401  (registers the painters)
from kit import PAL, rotX, rotY, rotZ, wall

FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
NAVY = kit.C(46, 64, 110)
TOWN = dict(roof=PAL["seateal"], ridge=PAL["seateald"], trim=PAL["seateald"], shutter=PAL["seateald"],
            doors=[NAVY, PAL["seateald"], PAL["cheese"] * 0.92], flowers=[PAL["white"], PAL["cheese"], PAL["lavender"]])
FISH = kit.C(110, 168, 220)
SCALE, BELLY = kit.C(140, 184, 224), kit.C(230, 240, 250)


def _w(O, n, x, y, z):
    return np.asarray(O, float) + wall(n) @ np.array([x, y, z], float)


def clap_box(nd, c, half, color=None, corners=True, board=0.75, trim=None):
    color = PAL["clapw"] if color is None else color
    nd.box(c, half, "clap", None, 0.12, color=color, board=board)
    if corners:
        trim = PAL["white"] if trim is None else trim
        hx, hy, hz = half
        for sx in (-1, 1):
            for sz in (-1, 1):
                nd.box((c[0] + sx * hx, c[1], c[2] + sz * hz), (0.32, hy, 0.32), "wood", None, 0.06, color=trim, painted=True, grain=1)


def gable_clap(nd, a, b, y0, ytop, n, color=None, thick=0.45):
    color = PAL["clapw"] if color is None else color
    a, b, n = np.asarray(a, float), np.asarray(b, float), np.asarray(n, float)
    m = (a + b) / 2
    pts = []
    for d in (0.0, -thick):
        pts += [a + n * d + [0, y0 - a[1], 0], b + n * d + [0, y0 - b[1], 0], m + n * d + [0, ytop - m[1], 0]]
    nd.hullp(np.array(pts), "clap", color=color)


def shingle_roof(nd, *args, moss=0.0, **kw):
    n0 = len(nd.specs)
    kw.setdefault("color", PAL["seateal"])
    kw.setdefault("ridge", PAL["seateald"])
    yr = A.gable_roof(nd, *args, **kw)
    barge = PAL["toastd"] * 0.8 + PAL["bark"] * 0.2
    for s in nd.specs[n0:]:
        if s["kind"] == "wood" and np.allclose(s["color"], barge):
            s["color"] = PAL["white"]
            s["painted"] = True
        if s["kind"] == "tile":
            s["kind"] = "shingle"
            s["tile"] = 0.62
            s["moss"] = moss * (s.get("row", 0) % 7) / 6
    return yr


def tin_roof(nd, L, D, ye, pitch, o=0.9, og=0.7, R=None, t=(0, 0, 0), color=None, rows=2, sheet=2.7, thk=0.22, barge=True,
             sides=(1, -1), seed=0, cap=True):
    """Ridge along local x; slopes toward +-z. Returns the ridge height."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    color = PAL["seateal"] if color is None else color
    a = np.radians(pitch)
    yr = ye + D * np.tan(a)
    S = (D + o) / np.cos(a)
    Lx = L + 2 * og
    ns = max(1, int(round(Lx / sheet)))
    sw = Lx / ns
    rng = np.random.default_rng(seed)

    def T(p):
        return t + R @ np.asarray(p, float)
    for s in sides:
        dd = np.array([0, -np.sin(a), s * np.cos(a)])
        nn = np.array([0, np.cos(a), s * np.sin(a)])
        b = a - np.arctan(thk * 0.9 / (S / rows))
        dz = np.array([0, -np.sin(b), s * np.cos(b)])
        ny = np.array([0, np.cos(b), s * np.sin(b)])
        Rr = np.stack([np.cross(ny, dz), ny, dz], 1)
        for k in range(rows):
            for i in range(ns):
                x = -Lx / 2 + (i + 0.5) * sw
                c = np.array([x, yr, 0]) + dd * ((k + 0.5) * S / rows) + nn * (thk * (0.8 + 0.25 * (i % 2)))
                tw = rng.uniform(-0.6, 0.6)
                nd.box(T(c), (sw / 2 + 0.06, thk / 2, S / rows * 0.56), "tin", R @ Rr @ rotZ(tw), 0.0,
                       color=color * rng.uniform(0.95, 1.04), row=k * 10 + i, sheet=sw, rib=0.5)
        if barge:
            for gx in (-1, 1):
                e = np.array([gx * (Lx / 2 + 0.05), ye - o * np.tan(a), s * (D + o)]) + nn * 0.35
                top = np.array([gx * (Lx / 2 + 0.05), yr, 0]) + nn * 0.35
                nd.seg(T(e), T(top), (0.5, 0.7), "wood", up=R @ np.array([0, 0, 1.0]), color=PAL["white"], painted=True)
    if cap:
        for s in (1, -1):
            nn = np.array([0, np.cos(a), s * np.sin(a)])
            dd = np.array([0, -np.sin(a), s * np.cos(a)])
            c = np.array([0, yr, 0]) + dd * 0.45 + nn * (thk + 0.12)
            Rr = np.stack([[1.0, 0, 0], nn, np.cross([1.0, 0, 0], nn)], 1)
            nd.box(T(c), (Lx / 2 + 0.1, 0.07, 0.55), "metal", R @ Rr, 0.0, color=PAL["seateald"] * 0.9)
    return yr


def door(nd, O, n, w=3.0, h=5.8, color=None, step=True, fan=True, casing=None):
    R = wall(n)
    color = NAVY if color is None else color
    casing = PAL["white"] if casing is None else casing
    nd.box(_w(O, n, 0, h / 2, 0.12), (w / 2, h / 2, 0.14), "wood", R, 0.05, color=color, painted=True, grain=1, plank=0.5)
    for yy in (0.18, 0.5, 0.82):
        nd.box(_w(O, n, 0, h * yy, 0.3), (w / 2 - 0.15, 0.14, 0.05), "wood", R, 0.02, color=color * 0.85, grain=0)
    for yy in (0.2, 0.78):
        nd.box(_w(O, n, -w * 0.18, h * yy, 0.33), (w * 0.3, 0.09, 0.04), "metal", R, 0.02, color=PAL["iron"])
    nd.ball(_w(O, n, w * 0.32, h * 0.47, 0.36), 0.17, "metal", seg=6, rings=4, color=PAL["brass"])
    ct = 0.4
    top = h + (0.9 if fan else 0)
    for sx in (-1, 1):
        nd.box(_w(O, n, sx * (w / 2 + ct / 2), top / 2, 0.2), (ct / 2, top / 2, 0.16), "wood", R, 0.04, color=casing, painted=True, grain=1)
    nd.box(_w(O, n, 0, top + 0.25, 0.25), (w / 2 + ct + 0.2, 0.25, 0.22), "wood", R, 0.05, color=casing, painted=True, grain=0)
    if fan:
        nd.box(_w(O, n, 0, h + 0.45, 0.08), (w / 2, 0.42, 0.06), "glass", R, 0.0, color=PAL["window"], edges=False)
        nd.box(_w(O, n, 0, h + 0.05, 0.18), (w / 2, 0.08, 0.1), "wood", R, 0.0, color=casing, grain=0, edges=False)
    if step:
        gy = float(np.asarray(O, float)[1])
        nd.box(_w(O, n, 0, (0.18 - gy) / 2, 0.6), (w / 2 + 0.7, (gy + 0.18) / 2, 0.6), "stone", R, 0.08, color=PAL["granite"],
               course=0.36, block=1.6)
    A.opening(nd, O, n, w / 2 + ct + 0.2, -0.2, top + 0.5)


def sash(nd, O, n, w=2.4, h=3.2, **kw):
    kw.setdefault("sill", "wood")
    kw.setdefault("sill_col", PAL["white"])
    kw.setdefault("mull", (1, 1))
    A.win(nd, O, n, w, h, **kw)


def stone_chimney(nd, x, z, w, d, y0, y1, pots=2):
    nd.box((x, (y0 + y1) / 2, z), (w / 2, (y1 - y0) / 2, d / 2), "stone", None, 0.15, color=PAL["granite"], course=0.9, block=1.4)
    nd.box((x, y1 + 0.25, z), (w / 2 + 0.3, 0.25, d / 2 + 0.3), "stone", None, 0.1, color=PAL["granite"] * 0.9, course=0.5, block=1.0)
    for i in range(pots):
        px = x + (i - (pots - 1) / 2) * (w * 0.45)
        nd.lathe([(0, 0), (0.46, 0), (0.36, 0.9), (0.46, 1.2), (0.3, 1.2), (0.3, 1.0), (0, 1.0)], 8, "flat", None,
                 (px, y1 + 0.5, z), color=PAL["clay"])


def fish(nd, c, s=1.0, R=None, seed=0, color=None):
    """Body along local +x (head at +x), tail fin at -x; eye dots painted by an Ink ball."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    c = np.asarray(c, float)
    rng = np.random.default_rng(seed)
    col = (SCALE if color is None else color) * rng.uniform(0.92, 1.06)
    body = kit.lumpy((0, 0, 0), (1.0 * s, 0.38 * s, 0.22 * s), 26, seed=seed, flat_bottom=False)
    body[:, 0] += np.where(body[:, 0] < 0, body[:, 0] * 0.15, 0)
    nd.hullp(body @ R.T + c, "flat", color=col, cell=0.4)
    tail = np.array([[-0.9, 0, 0], [-1.5, 0.42, 0.05], [-1.5, -0.42, 0.05], [-1.5, 0.42, -0.05], [-1.5, -0.42, -0.05],
                     [-0.9, 0, 0.08], [-0.9, 0, -0.08]]) * s
    nd.hullp(tail @ R.T + c, "flat", color=col * 0.85)
    for sz in (-1, 1):
        nd.ball(c + R @ (np.array([0.66, 0.1, sz * 0.17]) * s), 0.08 * s + 0.02, "flat", seg=5, rings=3, color=PAL["ink"])


def rope_seg(nd, a, b, r=0.18, color=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    nd.seg(a, b, (2 * r, 2 * r), "rope", bevel=r * 0.6, color=PAL["rope"] if color is None else color)


def rope_curve(nd, a, b, sag, n=6, r=0.16, color=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    pts = [a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0]) for t in np.linspace(0, 1, n + 1)]
    for p, q in zip(pts[:-1], pts[1:]):
        rope_seg(nd, p, q, r, color)


def buoy(nd, c, r=0.8, color=None, band=None):
    color = PAL["white"] if color is None else color
    c = np.asarray(c, float)
    nd.ball(c, r, "flat", seg=10, rings=6, scale=(1, 1.15, 1), color=color)
    if band is not None:
        nd.cyl(c - [0, r * 0.22, 0], r * 1.02, r * 0.44, "flat", None, 10, 0.03, color=band)
    nd.cyl(c + [0, r * 1.05, 0], 0.12, 0.5, "metal", None, 6, 0.02, color=PAL["iron"])
