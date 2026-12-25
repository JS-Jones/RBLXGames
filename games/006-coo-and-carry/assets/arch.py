"""HOW TO USE (new towns): every function adds convex pieces to a kit.Node in the house's own frame (origin = base
centre, front -Z). Wall elements take O = a point on the wall surface (bottom centre of the element) and n = the
wall's outward normal. Typical house: plinth/stone storey boxes -> plaster storey boxes -> beams_rect on each face ->
window()/door() -> gable_roof() (ridge along local x; pass R=rotY(90) for a ridge along z) -> gable triangles ->
chimney(). Change the look per town with colours (roof/trim/shutter/doors), roof pitch and shape (gable_roof pitch,
hip_cone for domes/turrets), materials (painter kinds in kit.PAINTERS) and new pieces, not by editing these.
"""
"""Architecture pieces for the town kits (windows, doors, tiled roofs, chimneys, beams, stone storeys, props bits).
Every function adds pieces to a kit.Node. Wall elements take O (point on the wall surface, element bottom centre)
and n (outward normal); their local frame is kit.wall(n): x along the wall, y up, z out of the wall.
"""
import numpy as np

import kit
from kit import PAL, rotX, rotZ, wall


def _w(O, n, x, y, z):
    R = wall(n)
    return np.asarray(O, float) + R @ np.array([x, y, z], float)


def window(nd, O, n, w=2.6, h=3.0, frame=None, shutter=None, flowers=None, sill="stone", mull=(1, 1), sill_col=None):
    """Mullioned window: pane, white frame + bars, sill, optional shutters and flower box."""
    R = wall(n)
    frame = PAL["white"] if frame is None else frame
    nd.box(_w(O, n, 0, h / 2, 0.06), (w / 2, h / 2, 0.08), "glass", R, 0.0, color=PAL["window"], edges=False)
    ft = 0.32
    for sx in (-1, 1):
        nd.box(_w(O, n, sx * (w / 2 + ft / 2), h / 2, 0.18), (ft / 2, h / 2 + ft, 0.2), "wood", R, 0.0, color=frame,
               painted=True, grain=1)
    for sy in (0, 1):
        nd.box(_w(O, n, 0, sy * h, 0.18), (w / 2 + ft * 0.6, ft / 2, 0.2), "wood", R, 0.0, color=frame, painted=True, grain=0)
    mx, my = mull
    for i in range(1, mx + 1):
        x = -w / 2 + w * i / (mx + 1)
        nd.box(_w(O, n, x, h / 2, 0.14), (0.09, h / 2, 0.1), "wood", R, 0.0, color=frame, grain=1, edges=False)
    for j in range(1, my + 1):
        y = h * j / (my + 1)
        nd.box(_w(O, n, 0, y, 0.14), (w / 2, 0.09, 0.1), "wood", R, 0.0, color=frame, grain=0, edges=False)
    sc = PAL["honey"] if sill_col is None else sill_col
    nd.box(_w(O, n, 0, -0.2, 0.38), (w / 2 + 0.55, 0.2, 0.42), "stone" if sill == "stone" else "wood", R, 0.0,
           color=sc, course=0.4, block=1.2, painted=sill != "stone")
    if shutter is not None:
        sw = w / 2 + 0.15
        for sx in (-1, 1):
            nd.box(_w(O, n, sx * (w / 2 + ft + sw / 2 + 0.05), h / 2, 0.16), (sw / 2, h / 2 + 0.15, 0.13), "wood", R, 0.0,
                   color=shutter, painted=True, grain=1, plank=0.42)
    if flowers is not None:
        nd.box(_w(O, n, 0, -0.85, 0.75), (w / 2 + 0.2, 0.42, 0.38), "wood", R, 0.0, color=PAL["bark"], grain=0, plank=0.3)
        pts = kit.lumpy((0, 0, 0), (w / 2 + 0.15, 0.5, 0.36), 22, seed=int(abs(O[0] * 7 + O[2] * 3)) % 1000)
        nd.hullp(pts, "leaf", R, _w(O, n, 0, -0.3, 0.78), color=PAL["leaf"], flowers=flowers, dot=0.5, cell=0.3)


def door(nd, O, n, w=3.0, h=5.6, color=None, surround=PAL["honey"], step=True, arch=True):
    """Round-topped plank door with iron hinges, a stone surround and a step."""
    R = wall(n)
    color = PAL["postblue"] if color is None else color
    r = w / 2
    hs = h - r if arch else h
    pts = []
    for z in (0.0, 0.26):
        pts += [[-r, 0, z], [r, 0, z]]
        if arch:
            for a in np.linspace(0, np.pi, 9):
                pts.append([r * np.cos(a), hs + r * np.sin(a), z])
        else:
            pts += [[-r, h, z], [r, h, z]]
    nd.hullp(np.array(pts), "wood", R, np.asarray(O, float), color=color, painted=True, grain=1, plank=0.55,
             half=np.array([r, h / 2, 0.13]), edges=False)
    for yy in (0.25, 0.62):
        nd.box(_w(O, n, -r * 0.25, h * yy, 0.3), (r * 0.62, 0.12, 0.05), "metal", R, 0.03, color=PAL["iron"])
    nd.ball(_w(O, n, r * 0.62, h * 0.45, 0.36), 0.17, "metal", seg=6, rings=4, color=PAL["brass"])
    jw = 0.5
    for sx in (-1, 1):
        nd.box(_w(O, n, sx * (r + jw / 2), hs / 2, 0.12), (jw / 2, hs / 2, 0.22), "stone", R, 0.08, color=surround,
               course=0.9, block=0.7)
    if arch:
        Ra = R @ rotX(90)
        nd.lathe([(r, 0), (r + jw, 0), (r + jw, 0.44), (r, 0.44), (r, 0)], 10, "stone", Ra, _w(O, n, 0, hs, -0.1),
                 a0=-np.pi / 2, a1=np.pi / 2, color=surround, course=0.9, block=0.7)
    else:
        nd.box(_w(O, n, 0, h + 0.3, 0.12), (r + jw, 0.3, 0.22), "wood", R, 0.08, color=PAL["bark"])
    if step:
        nd.box(_w(O, n, 0, 0.15, 0.5), (r + 0.6, 0.15, 0.5), "stone", R, 0.08, color=PAL["drystone"], course=0.3, block=1.4)


def gable_roof(nd, L, D, ye, pitch, o=1.0, og=0.8, R=None, t=(0, 0, 0), color=None, ridge=None, rowh=1.2, thk=0.34,
               moss_side=None, soot=None, sides=(1, -1), barge=True, seed=0, slipped=0, ridge_cap=True):
    """A tiled gable roof in a local frame (ridge along x, slopes toward +-z). L = wall length along the ridge,
    D = half the wall depth (ridge to wall), ye = eave (wall top) height, pitch in degrees, o = eave overhang,
    og = gable overhang. Returns the ridge height (local y)."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    color = PAL["toast"] if color is None else color
    ridge = PAL["toastd"] if ridge is None else ridge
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
        xr = np.cross(ny, dz)
        Rr = np.stack([xr, ny, dz], 1)
        for k in range(N):
            c = np.array([0, yr, 0]) + dd * ((k + 0.5) * wr) + nn * (thk * 0.9)
            half = (Lx / 2, thk / 2, wr * 0.62)
            moss = 0.0
            if moss_side is not None and s == moss_side:
                moss = 0.5 * (k / max(N - 1, 1))
            sp = dict(color=color, row=k, side=s, offset=0.5 * (k % 2), moss=moss)
            if soot is not None:
                sp["soot"] = T(soot)
            nd.box(T(c), half, "tile", R @ Rr, 0.0, **sp)
        for _ in range(slipped):
            k = rng.integers(1, N - 1)
            x = rng.uniform(-Lx / 2 + 1.5, Lx / 2 - 1.5)
            c = np.array([x, yr, 0]) + dd * ((k + 0.65) * wr) + nn * (thk * 1.9)
            nd.box(T(c), (0.52, thk / 2, wr * 0.55), "tile", R @ Rr @ kit.rotY(rng.uniform(-14, 14)), 0.05, color=color * 0.92,
                   row=k + 50, side=s)
        if barge:
            for gx in (-1, 1):
                e = np.array([gx * (Lx / 2 + 0.05), ye - o * np.tan(a), s * (D + o)]) + nn * 0.6
                top = np.array([gx * (Lx / 2 + 0.05), yr, 0]) + nn * 0.6
                nd.seg(T(e), T(top), (0.55, 0.9), "wood", up=R @ np.array([0, 0, 1.0]), color=PAL["toastd"] * 0.8 + PAL["bark"] * 0.2)
    if not ridge_cap:
        return yr
    Rc = R @ rotZ(-90)
    nd.cyl(T([-Lx / 2 - 0.1, yr + thk * 0.9, 0]), 0.62, Lx + 0.2, "ridge", Rc, 10, 0.05, color=ridge)
    return yr


def hip_cone(nd, c, r, h, color=None, seg=14, rows=6, ridge=None):
    """A cone roof of tile rings (turrets)."""
    color = PAL["toast"] if color is None else color
    c = np.asarray(c, float)
    for k in range(rows):
        t0, t1 = k / rows, (k + 1) / rows
        r0, r1 = r * (1 - t0) + 0.25, r * (1 - t1) + 0.25
        prof = [(0, h * t0), (r0, h * t0 - 0.25), (r1, h * t1), (0, h * t1)]
        nd.lathe(prof, seg, "tile", None, c, color=color, row=k, half=np.array([r, h / 2, r]), tile=0.9, edges=False)
    nd.cyl(c + [0, h - 0.4, 0], 0.35, 1.6, "metal", None, 8, 0.05, color=PAL["brass"])
    nd.ball(c + [0, h + 1.3, 0], 0.4, "metal", color=PAL["brass"])


def chimney(nd, x, z, w, d, y0, y1, y_roof=None, pots=2, color=None):
    color = PAL["brick"] if color is None else color
    nd.box((x, (y0 + y1) / 2, z), (w / 2, (y1 - y0) / 2, d / 2), "brick", None, 0.12, color=color, soot_y=y1)
    nd.box((x, y1 + 0.25, z), (w / 2 + 0.3, 0.25, d / 2 + 0.3), "stone", None, 0.1, color=PAL["drystone"], course=0.5, block=1.0)
    if y_roof is not None:
        nd.box((x, y_roof + 0.2, z), (w / 2 + 0.25, 0.3, d / 2 + 0.25), "metal", None, 0.06, color=C_LEAD)
    for i in range(pots):
        px = x + (i - (pots - 1) / 2) * (w * 0.45)
        nd.lathe([(0, 0), (0.46, 0), (0.36, 0.9), (0.46, 1.2), (0.3, 1.2), (0.3, 1.0), (0, 1.0)],
                 8, "flat", None, (px, y1 + 0.5, z), color=PAL["clay"])


C_LEAD = kit.C(112, 104, 98)


def beams_rect(nd, O, n, w, h, posts=3, braces=(), color=None, t=0.45):
    """Timber frame on a plaster wall face: sill, top plate, posts, X / diagonal braces (proud by 0.2)."""
    R = wall(n)
    color = PAL["bark"] if color is None else color
    rng = np.random.default_rng(int(abs(O[0] * 13 + O[2] * 7 + O[1])) % 997)

    def P(x, y):
        return _w(O, n, x, y, 0.12)
    kw = dict(up=R[:, 2], color=color, bevel=0.0)
    nd.seg(P(-w / 2, t / 2), P(w / 2, t / 2), (t, 0.3), "wood", **kw)
    nd.seg(P(-w / 2, h - t / 2), P(w / 2, h - t / 2 + rng.uniform(-0.08, 0.08)), (t, 0.3), "wood", **kw)
    xs = np.linspace(-w / 2 + t / 2, w / 2 - t / 2, posts)
    for x in xs:
        nd.seg(P(x + rng.uniform(-0.05, 0.05), t), P(x, h - t), (t, 0.28), "wood", **kw)
    for (i, kind) in braces:
        x0, x1 = xs[i], xs[i + 1]
        if kind in ("x", "/"):
            nd.seg(P(x0, t), P(x1, h - t), (t * 0.8, 0.26), "wood", **kw)
        if kind in ("x", "\\"):
            nd.seg(P(x1, t), P(x0, h - t), (t * 0.8, 0.26), "wood", **kw)


def quoins(nd, corners, y0, y1, color=None, size=0.9):
    """Alternating long/short corner stones. corners: [(x, z, sx, sz)] with sx/sz the outward signs."""
    color = PAL["honey"] if color is None else color
    for (x, z, sx, sz) in corners:
        y = y0
        k = 0
        while y + size <= y1 + 0.01:
            lx, lz = (1.5, 0.8) if k % 2 == 0 else (0.8, 1.5)
            c = (x - sx * (lx / 2 - 0.15), y + size / 2, z - sz * (lz / 2 - 0.15))
            nd.box(c, (lx / 2, size / 2 - 0.03, lz / 2), "stone", None, 0.0, color=color * 1.04, course=size, block=2.0)
            y += size
            k += 1


def flower_mound(nd, c, half, flowers, seed=0, leaf=None):
    pts = kit.lumpy((0, 0, 0), half, 56, seed=seed)
    nd.hullp(pts, "leaf", None, c, color=PAL["leaf"] if leaf is None else leaf, flowers=flowers, dot=0.35, cell=0.35)
