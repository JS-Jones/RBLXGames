"""HOW TO MAKE A NEW TOWN (read first; Crumbsby is the worked example in assets/crumbsby/):
  1. Copy assets/crumbsby/ to assets/<town>/ and set TOWN in build.py (roof, ridge, trim, shutter, doors, flowers from
     style.md's town table). Keep the shared pieces in arch.py (window, door, gable_roof, hip_cone, chimney, beams_rect,
     quoins) and the painters here; write the town's own house shapes (houses.py) and signature clutter (props.py).
  2. Budgets: house 2-4k tris (check node.tris()), props 0.2-1.5k, landmark 8-18k over nodes. Look at every
     previews/<Node>.png and at a town_preview.py shot before uploading; preview.py draws what a TextureID MeshPart shows.
  3. Market pieces must keep Layout.Template heights (stall rail top (0, 14, -5), chute rim (0, 14, 0), board ridge
     (0, 13, 0), bell (0, 11, 0)); recipient windows stay open 6 x 7 at their Layout spot (a dark recess).
  4. plan.py writes src/server/World/<Town>Plan.luau; build.py --export writes out/<set>.glb + KitInfo.luau. Upload with
     scripts/upload_asset.py, put the id in MeshIds.World, and add a Dress.<town>(world) like Dress.crumbsby.
  5. Export ONLY with kit.export (it negates X and Z: Roblox's glTF import turns the scene 180 degrees about +Y,
     measured with a probe; meshlib.export mirrors instead). Needs embreex for AO (pip install embreex; without it the
     bake still works, minus AO).
"""
"""Coo & Carry world kit: shared geometry + hand-painted texture baking for the mesh-first world (style.md v2).

A Node collects convex pieces (hull boxes with chamfered edges, lathes, custom hulls). Every piece carries its own
paint spec (kind + a local frame + params), so patterns (tile rows, planks, bricks, stone courses) follow the piece,
not the world axes. bake() unwraps (xatlas), paints every texel, bakes ambient occlusion (embree rays against the
node itself + optional occluders + the ground plane) and an edge highlight, and returns a meshlib node dict
(export- and preview-ready).

Frame: Roblox (+Y up, front = -Z, studs); every asset's origin = its base centre on the ground (y 0).
Wall frames: wall(n) gives R whose columns are (x along the wall, y up, z = outward normal n).
"""
import io
import os
import sys

import numpy as np
from scipy.spatial import ConvexHull

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshlib as M  # noqa: E402
from meshlib import K, sdf  # noqa: E402


def C(*c):
    return np.array(c, np.float64) / 255.0


PAL = dict(
    cream=C(250, 240, 218), toast=C(245, 140, 44), toastd=C(184, 90, 28), bark=C(108, 76, 52), window=C(58, 70, 120),
    brass=C(210, 162, 60), ink=C(44, 36, 60), cobble=C(214, 200, 176), hedge=C(46, 128, 64), leaf=C(60, 156, 72),
    straw=C(220, 180, 110), rock=C(128, 122, 142), meadow=C(124, 196, 84), sand=C(236, 214, 160), rose=C(246, 110, 170),
    cheese=C(255, 206, 60), postblue=C(52, 96, 200), white=C(248, 246, 238), honey=C(226, 196, 140), brick=C(180, 88, 60),
    drystone=C(190, 182, 166), wheat=C(232, 192, 96), mud=C(140, 106, 72), coingold=C(255, 196, 40),
    leather=C(150, 96, 58), lavender=C(150, 112, 226), seateal=C(24, 184, 178), iron=C(58, 54, 70), clay=C(206, 112, 62),
    sea=C(52, 160, 226), seadeep=C(36, 120, 192), foam=C(244, 250, 255), wood=C(176, 128, 82), sack=C(222, 204, 160),
    crust=C(200, 122, 52), crumb=C(244, 210, 150), crate=C(232, 168, 92),
)


# ------------------------------------------------------------------ rotations
def rotX(d):
    a = np.radians(d)
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def rotY(d):
    a = np.radians(d)
    return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])


def rotZ(d):
    a = np.radians(d)
    return np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])


def wall(n):
    """R with columns (along-wall x, up, outward n) for a wall whose outward normal is n (horizontal)."""
    n = np.asarray(n, np.float64)
    n = n / np.linalg.norm(n)
    up = np.array([0, 1.0, 0])
    x = np.cross(up, n)
    return np.stack([x, up, n], 1)


# ------------------------------------------------------------------ geometry
def hull(pts):
    pts = np.asarray(pts, np.float64)
    h = ConvexHull(pts)
    f = h.simplices.copy()
    c = pts[h.vertices].mean(0)
    a, b, cc = pts[f[:, 0]], pts[f[:, 1]], pts[f[:, 2]]
    fn = np.cross(b - a, cc - a)
    flip = np.einsum("ij,ij->i", fn, (a + b + cc) / 3 - c) < 0
    f[flip] = f[flip][:, ::-1]
    used = np.unique(f)
    remap = -np.ones(len(pts), np.int64)
    remap[used] = np.arange(len(used))
    return pts[used], remap[f]


def box_pts(half, bevel=0.0):
    hx, hy, hz = half
    b = min(bevel, hx * 0.45, hy * 0.45, hz * 0.45)
    if b <= 1e-4:
        return np.array([[sx * hx, sy * hy, sz * hz] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)])
    out = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                out += [[sx * hx, sy * (hy - b), sz * (hz - b)], [sx * (hx - b), sy * hy, sz * (hz - b)],
                        [sx * (hx - b), sy * (hy - b), sz * hz]]
    return np.array(out)


def lathe_vf(profile, seg, a0=0.0, a1=2 * np.pi):
    """Revolve (r, y) around local +Y. Returns (v, f) (no welding)."""
    p = K.lathe(profile, seg, origin=(0, 0, 0), axis=(0, 1, 0), mat=0, a0=a0, a1=a1)
    return p.v, p.f


def lumpy(center, half, n=40, seed=0, flat_bottom=True):
    """A rounded lumpy blob (hull of jittered ellipsoid points): bushes, flower mounds, bread, sacks."""
    rng = np.random.default_rng(seed)
    d = rng.normal(size=(n, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    r = 1 + rng.uniform(-0.12, 0.12, (n, 1))
    p = d * r * np.asarray(half)
    if flat_bottom:
        p[:, 1] = np.maximum(p[:, 1], -half[1] * 0.6)
    return p + np.asarray(center)


class Node:
    """One mesh node (one MeshPart): convex pieces + their paint specs."""

    def __init__(self, name):
        self.name = name
        self.parts = []
        self.specs = []

    def add(self, v, f, kind, R=None, t=(0, 0, 0), angle=32.0, **params):
        R = np.eye(3) if R is None else np.asarray(R, np.float64)
        t = np.asarray(t, np.float64)
        v = np.asarray(v, np.float64) @ R.T + t
        f = np.asarray(f, np.int64)
        c = v.mean(0)
        a, b, cc = v[f[:, 0]] - c, v[f[:, 1]] - c, v[f[:, 2]] - c
        if np.einsum("ij,ij->i", a, np.cross(b, cc)).sum() < 0:   # inside-out (mirrored R or profile order): flip
            f = f[:, ::-1].copy()
        mid = len(self.specs)
        params.setdefault("color", PAL["cream"])
        self.specs.append(dict(kind=kind, R=R, t=t, **params))
        p = K.Part(v, np.asarray(f, np.int64), mid)
        p = K.weld_split(p, angle)
        self.parts.append(p)
        return mid

    def box(self, c, half, kind, R=None, bevel=0.15, **params):
        v, f = hull(box_pts(half, bevel))
        params.setdefault("half", np.asarray(half, np.float64))
        params.setdefault("bevel", bevel)
        return self.add(v, f, kind, R, c, **params)

    def seg(self, a, b, thick, kind, up=(0, 1, 0), bevel=0.08, **params):
        """A beam from a to b with square section `thick` (width, depth)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        L = np.linalg.norm(d)
        x = d / L
        u = np.asarray(up, float)
        if abs(x @ u) > 0.95:
            u = np.array([0, 0, 1.0])
        z = np.cross(x, u)
        z /= np.linalg.norm(z)
        y = np.cross(z, x)
        R = np.stack([x, y, z], 1)
        tw, td = (thick, thick) if np.isscalar(thick) else thick
        return self.box((a + b) / 2, (L / 2, tw / 2, td / 2), kind, R, bevel, **params)

    def hullp(self, pts, kind, R=None, t=(0, 0, 0), angle=32.0, **params):
        if len(pts) >= 18 and kind in ("leaf", "bread", "flat", "metal"):
            angle = 85.0          # lumpy blobs (bushes, bread, sacks, coins) shade smooth
        v, f = hull(pts)
        return self.add(v, f, kind, R, t, angle, **params)

    def lathe(self, profile, seg, kind, R=None, t=(0, 0, 0), a0=0.0, a1=2 * np.pi, angle=40.0, **params):
        v, f = lathe_vf(profile, seg, a0, a1)
        return self.add(v, f, kind, R, t, angle, **params)

    def cyl(self, c, r, h, kind, R=None, seg=12, bevel=0.1, **params):
        """A capped cylinder along local +Y from c (base centre) up h; R turns it."""
        b = min(bevel, r * 0.4, h * 0.4)
        prof = [(0, 0), (r - b, 0), (r, b), (r, h - b), (r - b, h), (0, h)]
        return self.lathe(prof, seg, kind, R, c, **params)

    def ball(self, c, r, kind, seg=10, rings=6, scale=(1, 1, 1), **params):
        p = M.sphere((0, 0, 0), 1.0, seg, rings)
        v = p.v * np.asarray(scale) * r
        return self.add(v, p.f, kind, None, c, 60.0, **params)

    def tris(self):
        return sum(len(p.f) for p in self.parts)

    def merged(self):
        return K.merge(self.parts)


# ------------------------------------------------------------------ noise helpers
def noise(p, cell, seed=0):
    return sdf.vnoise(np.asarray(p, np.float32), cell, seed).astype(np.float64)


def fbm(p, cell, oct=3, seed=0):
    return sdf.fbm(np.asarray(p, np.float32), cell, oct, seed).astype(np.float64)


def h01(*ints, seed=0):
    """Hash of integer arrays -> 0..1."""
    a = [np.asarray(i, np.int64) for i in ints]
    while len(a) < 3:
        a.append(np.zeros_like(a[0]))
    return sdf._hash(a[0], a[1], a[2], seed).astype(np.float64)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def jitter(col, h, amt):
    """Value jitter (+-amt) and a tiny warm/cool hue shift from h in 0..1."""
    v = 1 + (h - 0.5) * 2 * amt
    warm = (h - 0.5) * 0.04
    return col * v[:, None] + np.stack([warm, warm * 0.3, -warm], 1)


# ------------------------------------------------------------------ painting
def _inplane(L, Ln):
    """For each texel: (u, v) in-plane coords of the dominant face (v = local y when the face is vertical)."""
    ax = np.abs(Ln).argmax(1)
    u = np.where(ax == 0, L[:, 2], L[:, 0])
    v = np.where(ax == 1, L[:, 2], L[:, 1])
    return u, v, ax


def paint(specs, pos, nrm, mat):
    n = len(pos)
    col = np.zeros((n, 3))
    for mid in np.unique(mat):
        s = specs[mid]
        sel = mat == mid
        P = pos[sel]
        N = nrm[sel]
        L = (P - s["t"]) @ s["R"]
        Ln = N @ s["R"]
        col[sel] = PAINTERS[s["kind"]](s, P, N, L, Ln)
        if "half" in s and s.get("edges", True):
            d = np.asarray(s["half"]) - np.abs(L)
            near = (d < max(s.get("bevel", 0.1) * 1.6, 0.12)).sum(1) >= 2
            col[sel] = np.where(near[:, None], np.clip(col[sel] * 1.08 + 0.01, 0, 1), col[sel])
    return col


def p_flat(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    return c[None] * (1 + 0.035 * fbm(P, s.get("cell", 2.5), 2, s.get("seed", 3)))[:, None]


def p_plaster(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    blot = fbm(P, 3.2, 3, 11) * 0.05 + fbm(P, 0.9, 2, 12) * 0.015
    out = c[None] * (1 + blot)[:, None]
    y0 = s.get("ground", 0.0)
    dirt = 1 - smooth(0, 1.5, P[:, 1] - y0)
    out = out * (1 - 0.1 * dirt)[:, None] + PAL["mud"][None] * (0.06 * dirt)[:, None]
    return out


def p_stone(s, P, N, L, Ln):
    """Rounded honey-stone blocks in courses (local frame), lighter tops, dark mortar, lichen dots."""
    c = np.asarray(s["color"])
    u, v, ax = _inplane(L, Ln)
    ch = s.get("course", 1.1)
    bl = s.get("block", 1.9)
    row = np.floor(v / ch)
    off = (row % 2) * 0.5 + h01(row, ax, seed=5) * 0.3
    uu = u / bl + off
    col_i = np.floor(uu)
    fu, fv = uu - col_i, v / ch - row
    hj = h01(col_i, row, ax, seed=9)
    edge = np.minimum(np.minimum(fu, 1 - fu) * bl, np.minimum(fv, 1 - fv) * ch)
    m = smooth(0.03, 0.14, edge)
    base = jitter(c[None] * np.ones((len(P), 1)), hj, 0.07)
    base = base * (0.94 + 0.1 * fv)[:, None]
    mortar = c * 0.62
    out = base * m[:, None] + mortar[None] * (1 - m)[:, None]
    lichen = (fbm(P, 0.35, 2, 21) > 0.55) & (hj > 0.6)
    out[lichen] = out[lichen] * 0.8 + np.array([0.55, 0.62, 0.32]) * 0.2
    return out


def p_brick(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    u, v, ax = _inplane(L, Ln)
    ch, bl = 0.55, 1.15
    row = np.floor(v / ch)
    uu = u / bl + (row % 2) * 0.5
    ci = np.floor(uu)
    fu, fv = uu - ci, v / ch - row
    edge = np.minimum(np.minimum(fu, 1 - fu) * bl, np.minimum(fv, 1 - fv) * ch)
    m = smooth(0.02, 0.08, edge)
    base = jitter(c[None] * np.ones((len(P), 1)), h01(ci, row, ax, seed=31), 0.09)
    out = base * m[:, None] + C(214, 196, 170)[None] * (1 - m)[:, None]
    soot = smooth(s.get("soot_y", 1e9) - 2.5, s.get("soot_y", 1e9), P[:, 1])
    return out * (1 - 0.35 * soot)[:, None]


def p_wood(s, P, N, L, Ln):
    """Planks with long grain. grain = local axis index along the grain; planks split across `across` axis."""
    c = np.asarray(s["color"])
    half = np.asarray(s.get("half", (1, 1, 1)))
    g = s.get("grain", int(np.argmax(half)))
    ax = np.abs(Ln).argmax(1)
    other = [i for i in range(3) if i != g]
    a_idx = np.where(ax == other[0], other[1], other[0])
    across = L[np.arange(len(L)), a_idx]
    along = L[:, g]
    w = s.get("plank", 0.0)
    if w > 0:
        k = np.floor(across / w)
        fa = across / w - k
        seam = smooth(0.0, 0.07, np.minimum(fa, 1 - fa))
    else:
        k = np.zeros(len(L))
        seam = np.ones(len(L))
    hj = h01(k, a_idx, seed=s.get("seed", 41))
    q = np.stack([along * 0.25, across * 5.0 + k * 13.0, k], 1)
    grain = fbm(q, 1.0, 3, 43) * 0.09 + noise(np.stack([along * 2.0, across * 14.0, k], 1), 1.0, 44) * 0.035
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.06) * (1 + grain)[:, None]
    out = out * (0.7 + 0.3 * seam)[:, None]
    end = np.abs(Ln[:, g]) > 0.7
    out[end] *= 0.82
    if s.get("painted", False) and "half" in s:
        near = ((np.asarray(s["half"]) - np.abs(L)) < 0.07).sum(1) >= 2
        chip = (fbm(P, 0.22, 2, 47) > 0.3) & near
        out[chip] = out[chip] * 0.5 + C(170, 150, 120) * 0.5
    return out


def p_tile(s, P, N, L, Ln):
    """A row of clay tiles (piece local: x along the ridge, z down the slope, y = out of the roof)."""
    c = np.asarray(s["color"])
    tw = s.get("tile", 1.05)
    half = np.asarray(s["half"])
    x = L[:, 0] / tw + s.get("offset", 0.0)
    ti = np.floor(x)
    fx = x - ti
    hj = h01(ti, np.full(len(L), s.get("row", 0)), np.full(len(L), s.get("side", 0)), seed=51)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.06)
    curve = np.sin(fx * np.pi) ** 0.6
    out *= (0.82 + 0.18 * curve)[:, None]
    if "ya" in s:
        zrel = 1 - (P[:, 1] - s["ya"]) / (s["yb"] - s["ya"])
    else:
        zrel = (L[:, 2] + half[2]) / (2 * half[2])           # 0 top .. 1 lip
    if s.get("fish"):
        lip = zrel - (0.55 + 0.4 * np.sin(fx * np.pi))
        out *= (1 - 0.3 * smooth(-0.05, 0.08, lip))[:, None]
    else:
        out *= (1 - 0.22 * smooth(0.78, 1.0, zrel))[:, None]
    under = Ln[:, 1] < -0.5
    out[under] *= 0.55
    if s.get("moss", 0) > 0:
        mz = smooth(0.4, 1.0, zrel) * (fbm(P, 1.2, 2, 53) * 0.5 + 0.5) * s["moss"]
        out = out * (1 - mz)[:, None] + PAL["leaf"][None] * mz[:, None]
    if "soot" in s:
        d = np.linalg.norm(P[:, [0, 2]] - np.asarray(s["soot"])[None, [0, 2]], axis=1)
        k = (1 - smooth(1.0, 4.5, d)) * 0.35
        out *= (1 - k)[:, None]
    return out


def p_glass(s, P, N, L, Ln):
    c = np.asarray(s.get("color", PAL["window"]))
    half = np.asarray(s["half"])
    u = L[:, 0] / max(half[0], 1e-3)
    v = L[:, 1] / max(half[1], 1e-3)
    out = c[None] * (0.85 + 0.25 * (v * 0.5 + 0.5))[:, None]
    streak = np.exp(-((u * 0.8 + v * 0.6 - 0.2) / 0.16) ** 2) * 0.45 + np.exp(-((u * 0.8 + v * 0.6 - 0.62) / 0.06) ** 2) * 0.3
    out = out + streak[:, None] * np.array([0.6, 0.7, 0.8])
    return out


def p_metal(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    out = c[None] * (1 + 0.06 * fbm(P, 0.6, 2, 61))[:, None]
    if "half" in s:
        d = (np.asarray(s["half"]) - np.abs(L) < 0.08).sum(1) >= 2
        out[d] = np.clip(out[d] * 1.25 + 0.05, 0, 1)
    return out


def p_cloth(s, P, N, L, Ln):
    c1, c2 = np.asarray(s["color"]), np.asarray(s.get("color2", PAL["cream"]))
    k = np.floor(L[:, s.get("axis", 0)] / s.get("stripe", 1.5) + 0.5)
    out = np.where((k % 2 == 0)[:, None], c1[None], c2[None])
    return out * (1 + 0.04 * fbm(P, 0.8, 2, 71))[:, None]


def p_leaf(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    cl = sdf.cellular(np.asarray(P, np.float32), s.get("cell", 0.55), 73).astype(np.float64)
    big = fbm(P, 2.0, 2, 74)
    out = c[None] * (0.82 + 0.3 * np.clip(cl, 0, 1) + 0.1 * big)[:, None]
    out *= (0.85 + 0.2 * np.clip(N[:, 1], 0, 1))[:, None]
    fl = s.get("flowers")
    if fl is not None:
        dots = sdf.cellular(np.asarray(P, np.float32), s.get("dot", 0.45), 75).astype(np.float64) < 0.32
        pick = h01(np.floor(P[:, 0] / 0.45).astype(np.int64), np.floor(P[:, 1] / 0.45).astype(np.int64),
                   np.floor(P[:, 2] / 0.45).astype(np.int64), seed=76)
        fc = np.asarray(fl)[np.minimum((pick * len(fl)).astype(int), len(fl) - 1)]
        m = dots & (N[:, 1] > -0.2)
        out[m] = fc[m]
    return out


def p_cobble(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    q = np.asarray(P, np.float32) * np.array([1, 0, 1], np.float32)
    cl = sdf.cellular(q, s.get("cell", 0.9), 81).astype(np.float64)
    cell_id = np.floor(P[:, [0, 2]] / s.get("cell", 0.9)).astype(np.int64)
    hj = h01(cell_id[:, 0], cell_id[:, 1], seed=82)
    stone = jitter(c[None] * np.ones((len(P), 1)), hj, 0.09) * (1.04 - 0.25 * np.clip(cl, 0, 1) ** 2)[:, None]
    gap = smooth(0.6, 0.85, cl)
    moss = PAL["leaf"] * 0.8
    mz = np.clip(fbm(P, 6.0, 2, 83) * 1.5, 0, 1)[:, None]
    gapc = c * 0.68 * (1 - 0.5 * mz) + moss * 0.5 * mz
    out = stone * (1 - gap)[:, None] + gapc * gap[:, None]
    return out


def p_earth(s, P, N, L, Ln):
    """Packed-earth lane: warm mottled browns, wheel ruts, grass creeping in at the edges (local x across)."""
    c = np.asarray(s["color"])
    half = np.asarray(s["half"])
    m = fbm(P, 2.5, 3, 85) * 0.08 + fbm(P, 0.6, 2, 86) * 0.04
    out = c[None] * (1 + m)[:, None]
    ax = np.abs(L[:, 0]) / half[0]
    rut = np.exp(-((ax - 0.45) / 0.08) ** 2) * 0.1
    out *= (1 - rut)[:, None]
    g = smooth(0.7, 1.0, ax + fbm(P, 1.2, 2, 87) * 0.25)
    grass = PAL["meadow"] * (0.9 + 0.15 * fbm(P, 0.8, 2, 88))[:, None]
    return out * (1 - g)[:, None] + grass * g[:, None]


def p_bread(s, P, N, L, Ln):
    c = np.asarray(s.get("color", PAL["crust"]))
    top = np.clip(N[:, 1], 0, 1)
    out = c[None] * (0.9 + 0.25 * top)[:, None] * (1 + 0.06 * fbm(P, 0.3, 2, 91))[:, None]
    sl = s.get("slash")
    if sl:
        u = L[:, 0] / (0.5 * sl)
        fu = u - np.round(u)
        cut = (np.abs(fu) < 0.12) & (np.abs(np.round(u)) <= 1) & (Ln[:, 1] > 0.5) & (np.abs(L[:, 2]) < 0.4 * sl)
        out[cut] = PAL["crumb"]
    return out


def p_ridge(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    y = L[:, 1] / 1.4
    f = y - np.floor(y)
    hj = h01(np.floor(y), seed=57)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.05)
    return out * (0.78 + 0.22 * smooth(0.0, 0.18, np.minimum(f, 1 - f) * 1.4))[:, None]


PAINTERS = dict(ridge=p_ridge, earth=p_earth, flat=p_flat, plaster=p_plaster, stone=p_stone, brick=p_brick, wood=p_wood, tile=p_tile, glass=p_glass,
                metal=p_metal, cloth=p_cloth, leaf=p_leaf, cobble=p_cobble, bread=p_bread)


# ------------------------------------------------------------------ ambient occlusion
_RNG = np.random.default_rng(7)


def ao_rays(V, F, pos, nrm, rays=10, maxd=5.0, ground=0.0, extra=None):
    """Fraction of a cosine hemisphere that is open (1 = open). extra: list of (v, f) occluders."""
    import trimesh
    try:
        from trimesh.ray.ray_pyembree import RayMeshIntersector
    except Exception:  # embree missing: no AO (still a valid texture)
        return np.ones(len(pos))
    vs, fs, off = [V], [F], len(V)
    for v, f in extra or []:
        vs.append(v)
        fs.append(f + off)
        off += len(v)
    tm = trimesh.Trimesh(np.vstack(vs), np.vstack(fs), process=False)
    ri = RayMeshIntersector(tm)
    n = len(pos)
    t1 = np.cross(nrm, np.where(np.abs(nrm[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]]))
    t1 /= np.maximum(np.linalg.norm(t1, axis=1, keepdims=True), 1e-9)
    t2 = np.cross(nrm, t1)
    occl = np.zeros(n)
    for k in range(rays):
        u1, u2 = (k + 0.5) / rays, _RNG.random(n)
        r = np.sqrt(u1)
        phi = 2 * np.pi * (u2 + k * 0.618)
        d = t1 * (r * np.cos(phi))[:, None] + t2 * (r * np.sin(phi))[:, None] + nrm * np.sqrt(1 - u1)
        o = pos + nrm * 0.03
        loc, idx, _ = ri.intersects_location(o, d, multiple_hits=False)
        hit = np.zeros(n)
        if len(idx):
            dist = np.linalg.norm(loc - o[idx], axis=1)
            hit[idx] = np.clip(1 - dist / maxd, 0, 1) ** 0.5
        if ground is not None:
            with np.errstate(divide="ignore", invalid="ignore"):
                tg = (o[:, 1] - ground) / -d[:, 1]
            g = (d[:, 1] < -1e-3) & (tg < maxd) & (tg > 0)
            hit = np.maximum(hit, np.where(g, np.clip(1 - tg / maxd, 0, 1) ** 0.5, 0))
        occl += hit
    return 1 - occl / rays


def bake(node, res=1024, ground=0.0, extra=None, ao_strength=0.36, rays=10, maxd=5.0, wobble=0.0, deform=None):
    """Unwrap + paint + AO -> meshlib node dict (name, v, f, n, tan, uv, rgba)."""
    part = node.merged()
    if deform is not None:
        part.v = deform(part.v)
    if wobble > 0:
        w = np.stack([noise(part.v, 6.0, s) for s in (1, 2, 3)], 1) * wobble
        part.v = part.v + w
    p = K.unwrap(part, res)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, mat = M.texels(p, res)
    col = paint(node.specs, pos, n, mat)
    if ao_strength > 0:
        ao = ao_rays(part.v, part.f, pos, n, rays, maxd, ground, extra)
        col = col * (1 - ao_strength + ao_strength * ao)[:, None]
    alpha = np.ones(len(pos))
    img = M.dilate(cov, np.concatenate([np.clip(col, 0, 1), alpha[:, None]], 1), res)
    rgba = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    return dict(name=node.name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgba=rgba)


def png_bytes(a):
    from PIL import Image
    b = io.BytesIO()
    Image.fromarray(a).save(b, "PNG", optimize=True)
    return b.getvalue()


def export(nodes, path):
    """GLB for Roblox: Roblox's glTF import turns the scene 180 degrees about +Y (measured with a probe on slot 5:
    authored (3, 1, -5) arrives at (3, 1, -5) only when the file negates X and Z), so negate X and Z (a rotation:
    winding and handedness stay). Colour texture only (TextureID, no SurfaceAppearance)."""
    from mesh_glb import Mesh, write_glb
    parts = []
    for nd in nodes:
        v = nd["v"].copy()
        n = nd["n"].copy()
        v[:, [0, 2]] *= -1
        n[:, [0, 2]] *= -1
        rgba = nd["rgba"]
        img = rgba if (rgba[..., 3] < 255).any() else rgba[..., :3]
        m = Mesh(v, nd["f"].copy(), uv=nd["uv"], png=png_bytes(np.ascontiguousarray(img)))
        m.nrm = n
        m.roughness = 0.7
        parts.append((nd["name"], m))
    return write_glb(path, parts)


# ================================================================== north towns (Saucerton, Rindleford): added painters
# (towns B builder; existing painters above are unchanged). Registered into PAINTERS at the bottom.
PAL.update(rosed=C(188, 62, 120), cheesed=C(214, 154, 28), rind=C(232, 160, 40), paste=C(255, 220, 110),
           slate=C(128, 122, 142), slated=C(90, 84, 104), mint=C(196, 236, 214), blush=C(255, 222, 232),
           sky=C(150, 196, 236), gold=C(226, 182, 76), log=C(150, 100, 62), pine=C(40, 104, 70), snow=C(246, 248, 255))


def _around(L, s):
    """(u, v) on a piece: u = arc length round local +Y for round pieces (s['round']), else local x; v = local y."""
    if s.get("round"):
        r = np.hypot(L[:, 0], L[:, 2])
        return np.arctan2(L[:, 0], L[:, 2]) * s.get("u_r", np.maximum(r, 1e-3)), L[:, 1]
    return L[:, 0], L[:, 1]


def p_porcelain(s, P, N, L, Ln):
    """Glossy glazed plaster / china: soft mottling, a fake gloss sheen, optional painted decoration in the piece
    frame: band=(y0, y1, colour) (border lines + a rosette-and-leaf vine between), dots=(spacing, radius, colour)
    polka dots, rim=(y, colour) a gold line; ground dirt like plaster."""
    c = np.asarray(s["color"])
    out = c[None] * (1 + fbm(P, 2.6, 2, 101) * 0.025)[:, None]
    gloss = np.clip(N[:, 1] * 0.5 + 0.5, 0, 1) ** 6 * 0.08
    out = out + gloss[:, None]
    u, v = _around(L, s)
    if "dots" in s:
        sp, rr, dc = s["dots"]
        row = np.floor(v / sp)
        uu = u / sp + 0.5 * (row % 2)
        du, dv = (uu - np.round(uu)) * sp, (v / sp - row - 0.5) * sp
        d = np.hypot(du, dv)
        m = smooth(rr, rr * 0.8, d)
        out = out * (1 - m)[:, None] + np.asarray(dc)[None] * m[:, None]
    if "band" in s:
        y0, y1, bc = s["band"]
        bc = np.asarray(bc)
        inb = (v > y0) & (v < y1)
        line = (np.abs(v - y0 - 0.18) < 0.12) | (np.abs(v - y1 + 0.18) < 0.12)
        mid = (y0 + y1) / 2
        hgt = (y1 - y0) * 0.5
        per = max(hgt * 2.2, 1.2)
        k = u / per
        f = (k - np.floor(k)) - 0.5
        vine = np.abs((v - mid) - 0.35 * hgt * np.sin(2 * np.pi * k)) < 0.09
        ros = np.hypot(f * per, (v - mid) - 0.35 * hgt * np.sin(2 * np.pi * np.round(k))) < hgt * 0.42
        petal = ros & (np.hypot(f * per, (v - mid) - 0.35 * hgt * np.sin(2 * np.pi * np.round(k))) > hgt * 0.14)
        m = inb & (line | vine | petal)
        out[m] = bc
        eye = inb & ros & ~petal
        out[eye] = PAL["cheese"]
    if "rim" in s:
        ry, rc = s["rim"]
        m = np.abs(v - ry) < s.get("rim_w", 0.22)
        out[m] = np.asarray(rc) * (1 + 0.15 * np.clip(N[m, 1], 0, 1))[:, None]
    y0 = s.get("ground", None)
    if y0 is not None:
        dirt = 1 - smooth(0, 1.2, P[:, 1] - y0)
        out = out * (1 - 0.08 * dirt)[:, None] + PAL["mud"][None] * (0.05 * dirt)[:, None]
    return out


def p_saucer(s, P, N, L, Ln):
    """Glazed ceramic paving in rings round the piece origin (plaza): tiles split by angle, grout lines, rings of
    colours from s['rings'] = [(r_out, colour), ...] (sorted), a little wear and moss in the grout."""
    rr = np.hypot(L[:, 0], L[:, 2])
    ang = np.arctan2(L[:, 0], L[:, 2])
    rings = s["rings"]
    edges = np.array([r for r, _ in rings])
    k = np.clip(np.searchsorted(edges, rr), 0, len(rings) - 1)
    cols = np.array([c for _, c in rings])
    base = cols[k]
    r0 = np.concatenate([[0.0], edges])[k]
    w = s.get("tile", 2.2)
    nseg = np.maximum(np.round(2 * np.pi * np.maximum((r0 + edges[k]) / 2, 1) / w), 6)
    t = (ang / (2 * np.pi) + 0.5) * nseg + (k % 2) * 0.5
    ti = np.floor(t)
    rowh = s.get("row", 2.0)
    rk = np.floor((rr - r0) / rowh)
    fu = t - ti
    fv = (rr - r0) / rowh - rk
    hj = h01(ti.astype(np.int64), (k * 100 + rk).astype(np.int64), seed=111)
    tile = jitter(base, hj, 0.05)
    tile = tile * (1 + 0.03 * fbm(P, 0.7, 2, 112))[:, None]
    seg_len = 2 * np.pi * np.maximum(rr, 0.5) / nseg
    e = np.minimum(np.minimum(fu, 1 - fu) * seg_len, np.minimum(fv, 1 - fv) * rowh)
    g = 1 - smooth(0.03, 0.11, e)
    grout = C(176, 166, 152)
    mz = np.clip(fbm(P, 5.0, 2, 113) * 1.4, 0, 1)
    grout_c = grout[None] * (1 - 0.4 * mz)[:, None] + (PAL["leaf"] * 0.7)[None] * (0.4 * mz)[:, None]
    out = tile * (1 - g)[:, None] + grout_c * g[:, None]
    wear = np.clip(fbm(P, 9.0, 2, 114), 0, 1) * 0.06
    return out * (1 - wear)[:, None]


def p_flag(s, P, N, L, Ln):
    """Flagstone paving (irregular cellular stones) in a warm tint: lanes and paths."""
    c = np.asarray(s["color"])
    q = np.asarray(P, np.float32) * np.array([1, 0, 1], np.float32)
    cl = sdf.cellular(q, s.get("cell", 1.6), 121).astype(np.float64)
    cid = np.floor(P[:, [0, 2]] / s.get("cell", 1.6)).astype(np.int64)
    hj = h01(cid[:, 0], cid[:, 1], seed=122)
    stone = jitter(c[None] * np.ones((len(P), 1)), hj, 0.07) * (1.03 - 0.16 * np.clip(cl, 0, 1) ** 2)[:, None]
    gap = smooth(0.65, 0.88, cl)
    gc = c * 0.62
    out = stone * (1 - gap)[:, None] + gc[None] * gap[:, None]
    if "half" in s:
        ax = np.abs(L[:, 0]) / s["half"][0]
        gr = smooth(0.78, 1.0, ax + fbm(P, 1.2, 2, 123) * 0.2)
        grass = PAL["meadow"] * (0.9 + 0.15 * fbm(P, 0.8, 2, 124))[:, None]
        out = out * (1 - gr)[:, None] + grass * gr[:, None]
    return out


def p_cheese(s, P, N, L, Ln):
    """Cheese paste with painted holes and a waxy rind. holes: (n, 4) world x, y, z, r (painted dark bowls with a
    lit lower lip); rind_y: world y above which the side turns to rind (top rim band); rind faces: s['rind'] = True."""
    c = np.asarray(s.get("color", PAL["paste"]))
    out = c[None] * (1 + fbm(P, 6.0, 3, 131) * 0.05 + fbm(P, 1.2, 2, 132) * 0.025)[:, None]
    pin = sdf.cellular(np.asarray(P, np.float32), 1.9, 133).astype(np.float64) < 0.12
    out[pin] *= 0.86
    holes = s.get("holes")
    if holes is not None and len(holes):
        H = np.asarray(holes, np.float64)
        best = np.full(len(P), 9.0)
        dy = np.zeros(len(P))
        for h in H:
            d = np.linalg.norm(P - h[:3], axis=1) / h[3]
            closer = d < best
            best = np.where(closer, d, best)
            dy = np.where(closer, (P[:, 1] - h[1]) / h[3], dy)
        inside = best < 1.0
        depth = np.clip(1 - best, 0, 1)
        shade = 0.55 + 0.3 * np.clip(-dy, 0, 1) - 0.25 * np.clip(dy, 0, 1)
        hole_c = (np.asarray(s.get("hole", PAL["cheesed"])) * shade[:, None]) * (0.85 + 0.15 * (1 - depth))[:, None]
        out = np.where(inside[:, None], hole_c, out)
        lip = (best >= 1.0) & (best < 1.12) & (dy < 0)
        out[lip] = np.clip(out[lip] * 1.12, 0, 1)
    if s.get("rind") or "rind_y" in s:
        rc = np.asarray(s.get("rind_col", PAL["rind"]))
        m = np.ones(len(P)) if s.get("rind") else smooth(s["rind_y"] - 0.6, s["rind_y"] + 0.6, P[:, 1])
        rind = rc[None] * (1 + fbm(P, 3.0, 2, 134) * 0.06)[:, None]
        out = out * (1 - m)[:, None] + rind * m[:, None]
    return out


def p_slate(s, P, N, L, Ln):
    """Cliff rock in strata: horizontal bands (world y), vertical cracks, lighter ledges, optional grass on tops."""
    c = np.asarray(s.get("color", PAL["slate"]))
    y = P[:, 1]
    band = fbm(np.stack([P[:, 0] * 0.05, y * 0.6, P[:, 2] * 0.05], 1), 1.0, 2, 141)
    k = np.floor(y / s.get("strata", 3.2) + band * 0.8)
    hj = h01(k.astype(np.int64), seed=142)
    out = jitter(c[None] * np.ones((len(P), 1)), hj, 0.08)
    crack = np.abs(fbm(np.stack([P[:, 0] * 0.4, y * 0.05, P[:, 2] * 0.4], 1), 1.0, 2, 143)) < 0.03
    out[crack] *= 0.72
    out *= (1 + 0.06 * fbm(P, 1.1, 2, 144))[:, None]
    top = np.clip((N[:, 1] - 0.45) / 0.35, 0, 1)
    out = out * (1 + 0.12 * top)[:, None]
    if s.get("grass"):
        g = smooth(0.55, 0.8, N[:, 1] + fbm(P, 2.0, 2, 145) * 0.15)
        gc = PAL["meadow"] * (0.85 + 0.2 * fbm(P, 3.0, 2, 146))[:, None]
        out = out * (1 - g)[:, None] + gc * g[:, None]
    if s.get("moss"):
        mz = (fbm(P, 2.5, 2, 147) > 0.35) & (N[:, 1] > 0.1)
        out[mz] = out[mz] * 0.7 + PAL["leaf"] * 0.3
    return out


def p_grass(s, P, N, L, Ln):
    """Mottled meadow with sun patches and flower specks (mountain shelves, gardens)."""
    c = np.asarray(s.get("color", PAL["meadow"]))
    m = fbm(P, 9.0, 3, 151)
    out = c[None] * (0.9 + 0.14 * m)[:, None]
    sun = np.clip(fbm(P, 25.0, 2, 152) * 2 - 0.3, 0, 1) * 0.25
    out = out * (1 - sun)[:, None] + C(168, 210, 92)[None] * sun[:, None]
    fl = sdf.cellular(np.asarray(P, np.float32), 1.3, 153).astype(np.float64) < 0.07
    pick = h01(np.floor(P[:, 0] / 1.3).astype(np.int64), np.floor(P[:, 2] / 1.3).astype(np.int64), seed=154)
    fc = np.array([PAL["white"], PAL["cheese"], PAL["lavender"]])[np.minimum((pick * 3).astype(int), 2)]
    out[fl] = fc[fl]
    side = np.clip(1 - N[:, 1], 0, 1)
    out = out * (1 - 0.25 * side)[:, None] + PAL["mud"][None] * (0.25 * side)[:, None]
    return out


PAINTERS.update(porcelain=p_porcelain, saucer=p_saucer, flag=p_flag, cheese=p_cheese, slate=p_slate, grass=p_grass)


def p_scales(s, P, N, L, Ln):
    """Round-roof tiles (domes, onion domes, cones): u = arc length round local +Y, rows from world y (ya..yb of
    the ring); fish-scale lips, per-tile jitter, a darker lower lip, optional moss low on the roof."""
    c = np.asarray(s["color"])
    tw = s.get("tile", 1.0)
    r = np.maximum(np.hypot(L[:, 0], L[:, 2]), 0.3)
    ring_r = s.get("ring_r", None)
    u = np.arctan2(L[:, 0], L[:, 2]) * (ring_r if ring_r else r)
    x = u / tw + s.get("offset", 0.0)
    ti = np.floor(x)
    fx = x - ti
    hj = h01(ti.astype(np.int64), np.full(len(L), s.get("row", 0)), seed=161)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.06)
    out *= (0.84 + 0.16 * np.sin(fx * np.pi) ** 0.6)[:, None]
    zrel = np.clip(1 - (P[:, 1] - s["ya"]) / max(s["yb"] - s["ya"], 1e-3), 0, 1)
    lip = zrel - (0.5 + 0.45 * np.sin(fx * np.pi))
    out *= (1 - 0.3 * smooth(-0.05, 0.1, lip))[:, None]
    out[Ln[:, 1] < -0.5] *= 0.55
    if s.get("moss", 0) > 0:
        mz = (fbm(P, 1.0, 2, 162) * 0.5 + 0.5) * s["moss"]
        out = out * (1 - mz)[:, None] + PAL["leaf"][None] * mz[:, None]
    return out


PAINTERS.update(scales=p_scales)
