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


# ------------------------------------------------------------------ v3 additions (beams that stop at openings)
# Use win() / doorway() instead of window() / door() and beams() instead of beams_rect(), then call flush(nd) once
# at the end of the house: every timber post, plate and brace is clipped where it would cross a window (with its
# shutters, sill and flower box) or a door, and head / sill rails frame each opening between the nearest posts.
def _openings(nd):
    if not hasattr(nd, "openings"):
        nd.openings = []
        nd.pending = []
    return nd.openings


def win(nd, O, n, w=2.6, h=3.0, **kw):
    ft = 0.32
    hw = (w / 2 + ft + (w / 2 + 0.15) + 0.12) if kw.get("shutter") is not None else (w / 2 + ft + 0.08)
    y0 = -1.3 if kw.get("flowers") is not None else -0.45
    _openings(nd).append((np.asarray(O, float), np.asarray(n, float), hw, y0, h + ft / 2 + 0.08))
    window(nd, O, n, w, h, **kw)


def doorway(nd, O, n, w=3.0, h=5.6, **kw):
    _openings(nd).append((np.asarray(O, float), np.asarray(n, float), w / 2 + 0.58, -0.2, h + 0.55))
    door(nd, O, n, w, h, **kw)


def opening(nd, O, n, hw, y0, y1):
    """Register a custom opening (bottom centre O on the wall, half width hw, local y0..y1) without drawing it."""
    _openings(nd).append((np.asarray(O, float), np.asarray(n, float), hw, y0, y1))


def beams(nd, O, n, w, h, posts=3, braces=(), color=None, t=0.45):
    _openings(nd)
    nd.pending.append((np.asarray(O, float), np.asarray(n, float), w, h, posts, tuple(braces), color, t))


def _clip(a, b, rects):
    """Pieces of segment a-b (2D) outside every rect (x0, x1, y0, y1). Returns [(p, q)]."""
    d = b - a
    cuts = []
    for (x0, x1, y0, y1) in rects:
        t0, t1 = 0.0, 1.0
        ok = True
        for p, q in ((-d[0], a[0] - x0), (d[0], x1 - a[0]), (-d[1], a[1] - y0), (d[1], y1 - a[1])):
            if abs(p) < 1e-9:
                if q < 0:
                    ok = False
                    break
            else:
                r = q / p
                if p < 0:
                    t0 = max(t0, r)
                else:
                    t1 = min(t1, r)
        if ok and t0 < t1:
            cuts.append((t0, t1))
    cuts.sort()
    out, t = [], 0.0
    for c0, c1 in cuts:
        if c0 > t:
            out.append((t, c0))
        t = max(t, c1)
    if t < 1.0:
        out.append((t, 1.0))
    L = float(np.linalg.norm(d))
    return [(a + d * s, a + d * e) for s, e in out if (e - s) * L > 0.5], sum(c1 - c0 for c0, c1 in cuts)


def flush(nd):
    """Draw every pending beams() frame, clipped at the registered openings of the same wall plane."""
    ops = _openings(nd)
    for (O, n, w, h, posts, braces, color, t) in nd.pending:
        R = wall(n)
        color = PAL["bark"] if color is None else color
        rng = np.random.default_rng(int(abs(O[0] * 13 + O[2] * 7 + O[1])) % 997)
        rects = []
        for (Oo, no, hw, y0, y1) in ops:
            if no @ n < 0.95:
                continue
            dd = Oo - O
            if abs(dd @ n) > 0.9:
                continue
            lx, ly = dd @ R[:, 0], dd @ R[:, 1]
            rects.append((lx - hw - t / 2, lx + hw + t / 2, ly + y0 - t / 2, ly + y1 + t / 2))
        kw = dict(up=R[:, 2], color=color, bevel=0.0)

        def P(p):
            return O + R @ np.array([p[0], p[1], 0.12])

        def seg(a, b, th, keep_frac=0.0):
            a, b = np.asarray(a, float), np.asarray(b, float)
            pieces, cut = _clip(a, b, rects)
            if cut > 1.0 - keep_frac:
                return False
            for p, q in pieces:
                nd.seg(P(p), P(q), th, "wood", **kw)
            return cut > 0
        seg((-w / 2, t / 2), (w / 2, t / 2), (t, 0.3))
        seg((-w / 2, h - t / 2), (w / 2, h - t / 2 + rng.uniform(-0.08, 0.08)), (t, 0.3))
        xs = np.linspace(-w / 2 + t / 2, w / 2 - t / 2, posts)
        hit = set()
        for x in xs:
            if seg((x + rng.uniform(-0.05, 0.05), t), (x, h - t), (t, 0.28)):
                for i, r in enumerate(rects):
                    if r[0] <= x <= r[1]:
                        hit.add(i)
        for (i, kind) in braces:
            x0, x1 = xs[i], xs[i + 1]
            if kind in ("x", "/"):
                seg((x0, t), (x1, h - t), (t * 0.8, 0.26), keep_frac=0.8)
            if kind in ("x", "\\"):
                seg((x1, t), (x0, h - t), (t * 0.8, 0.26), keep_frac=0.8)
        # head and sill rails between the nearest posts either side of each opening a post had to stop at
        for i in sorted(hit):
            x0r, x1r, y0r, y1r = rects[i]
            left = [x for x in xs if x < x0r]
            right = [x for x in xs if x > x1r]
            xa = max(left) if left else -w / 2
            xb = min(right) if right else w / 2
            others = [r for j, r in enumerate(rects) if j != i]
            for y in (y1r + t * 0.4, y0r - t * 0.4):
                if t * 1.5 < y < h - t * 1.5:
                    pieces, _ = _clip(np.array([xa, y]), np.array([xb, y]), others)
                    for p, q in pieces:
                        nd.seg(P(p), P(q), (t * 0.85, 0.27), "wood", **kw)
    nd.pending = []


# ================================================================== north towns (towns B builder): added pieces.
# Round roofs (dome, onion, cone of scale tiles), scallop trims, portholes, points on lathed walls, curved gables.
def lathe_r(profile, y):
    """Radius of a lathe profile [(r, y), ...] (y ascending in the outer wall part) at height y (linear)."""
    pr = np.asarray(profile, float)
    ys, rs = pr[:, 1], pr[:, 0]
    return float(np.interp(y, ys, rs))


def on_round(r, ang, y=0.0, c=(0, 0, 0)):
    """(O, n) on a round wall of radius r at angle ang (degrees; 0 = front -Z, 90 = right +X), height y."""
    a = np.radians(ang)
    n = np.array([np.sin(a), 0.0, -np.cos(a)])
    return np.asarray(c, float) + n * r + np.array([0, y, 0]), n


def tile_rings(nd, c, prof, color=None, seg=16, tile=1.0, lip=0.22, moss=0.0, off=0.0):
    """Stacked rings of scale tiles following an outline prof = [(r, y), ...] (bottom to top, local to c); each ring
    is a convex frustum whose lower edge juts out by `lip` (a visible tile row). Returns the top (r, y)."""
    color = PAL["rose"] if color is None else color
    c = np.asarray(c, float)
    for k in range(len(prof) - 1):
        (r0, y0), (r1, y1) = prof[k], prof[k + 1]
        if r0 < 0.05 and r1 < 0.05:
            continue
        p = [(0, y0 - 0.05), (r0 + lip, y0 - 0.05), (r0 + lip * 0.6, y0 + 0.12), (r1 + 0.02, y1), (0, y1)]
        nd.lathe(p, seg, "scales", None, c, color=color, row=k, ya=c[1] + y0, yb=c[1] + y1, tile=tile, moss=moss * (1 - k / len(prof)),
                 offset=off + 0.5 * (k % 2), ring_r=max((r0 + r1) / 2, 0.4), edges=False, angle=50)
    return prof[-1]


def dome_prof(r, h, rows=6, base_y=0.0, power=1.0):
    t = np.linspace(0, np.pi / 2, rows + 1)
    return [(float(r * np.cos(a) ** power), float(base_y + h * np.sin(a))) for a in t]


def onion_prof(r, h, rows=7, base_y=0.0, neck=0.55):
    """Onion dome outline: neck at the base, bulge (1.0 r) at 30 % height, ogee taper to a point."""
    ts = np.linspace(0, 1, rows + 1)
    out = []
    for t in ts:
        if t < 0.3:
            rr = neck + (1 - neck) * np.sin(t / 0.3 * np.pi / 2)
        else:
            q = (t - 0.3) / 0.7
            rr = (1 - q) ** 1.6 * (1 + 0.25 * np.sin(q * np.pi))
            rr = min(rr, 1.0)
        out.append((float(r * rr), float(base_y + h * t)))
    out[-1] = (0.0, out[-1][1])
    return out


def finial(nd, top, h=2.2, color=None, ball=True):
    color = PAL["gold"] if color is None else color
    top = np.asarray(top, float)
    nd.lathe([(0, 0), (0.42, 0), (0.28, 0.5), (0.2, h), (0, h + 0.15)], 8, "metal", None, top - [0, 0.2, 0], color=color)
    if ball:
        nd.ball(top + [0, h * 0.55, 0], 0.48, "metal", seg=8, rings=5, color=color)


def scallop_ring(nd, c, r, y, n, depth=0.9, color=None, thick=0.22, a0=0.0, a1=360.0, gap=0.04):
    """A ring of hanging scalloped boards (gingerbread trim) of radius r at height y (top edge)."""
    color = PAL["white"] if color is None else color
    c = np.asarray(c, float)
    full = abs(a1 - a0) >= 359.9
    count = n
    step = (a1 - a0) / count
    for k in range(count):
        a = np.radians(a0 + (k + 0.5) * step)
        nrm = np.array([np.sin(a), 0, -np.cos(a)])
        t = np.array([np.cos(a), 0, np.sin(a)])
        w = r * np.radians(abs(step)) / 2 * (1 - gap)
        pts = []
        for rr in (r, r + thick):
            for x in np.linspace(-w, w, 5):
                yy = -depth * np.sqrt(max(0.0, 1 - (x / w) ** 2)) - 0.12
                pts.append(c + nrm * rr + t * x + [0, y + yy, 0])
                pts.append(c + nrm * rr + t * x + [0, y, 0])
        nd.hullp(np.array(pts), "wood", color=color, painted=True, grain=0)
    return full


def scallop_row(nd, a, b, y, n, depth=0.8, color=None, thick=0.2, out=None):
    """Scalloped boards along a straight eave from a to b (xz; top edge at y), facing `out` (horizontal normal)."""
    color = PAL["white"] if color is None else color
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    d[1] = 0
    L = np.linalg.norm(d)
    t = d / L
    o = np.cross(t, [0, 1.0, 0]) if out is None else np.asarray(out, float)
    w = L / n / 2 * 0.96
    for k in range(n):
        m = a + t * (L * (k + 0.5) / n)
        pts = []
        for z in (0.0, thick):
            for x in np.linspace(-w, w, 5):
                yy = -depth * np.sqrt(max(0.0, 1 - (x / w) ** 2)) - 0.1
                pts.append(m + o * z + t * x + [0, y + yy - m[1], 0])
                pts.append(m + o * z + t * x + [0, y - m[1], 0])
        nd.hullp(np.array(pts), "wood", color=color, painted=True, grain=0)


def porthole(nd, O, n, r=1.3, frame=None, glass=None, sill=True, seg=12):
    """A round window: glass disc + a chunky frame ring + 2 crossed glazing bars, centre at O (on the wall)."""
    frame = PAL["white"] if frame is None else frame
    R = wall(n) @ rotX(90)                 # local +Y -> out of the wall
    O = np.asarray(O, float)
    nd.cyl(O, r, 0.12, "glass", R, max(seg - 2, 8), 0.0, color=PAL["window"] if glass is None else glass,
           half=np.array([r, 0.06, r]), edges=False)
    nd.lathe([(r - 0.05, 0), (r + 0.4, 0), (r + 0.4, 0.34), (r - 0.05, 0.34), (r - 0.05, 0)], seg, "wood", R, O,
             color=frame, painted=True, grain=0)
    Rw = wall(n)
    for ang in (0, 90):
        Rb = Rw @ rotZ(ang)
        nd.box(O + Rw @ np.array([0, 0, 0.12]), (r, 0.08, 0.06), "wood", Rb, 0.0, color=frame, edges=False)
    if sill:
        nd.box(O + Rw @ np.array([0, -r - 0.35, 0.3]), (r * 0.8, 0.16, 0.32), "wood", Rw, 0.04, color=frame, painted=True)


def curved_gable(nd, xc, z, w, y0, h, n=(0, 0, -1.0), thick=0.6, color=None, steps=10, kind="porcelain", **params):
    """A Dutch (curved) gable face on a wall plane: S-curved shoulders up to a round top, as a few convex slices.
    xc: centre x, z: wall plane z (n = outward normal along -z or +z), w: base width, y0: base height, h: height."""
    color = PAL["cream"] if color is None else color
    sz = np.sign(n[2]) if abs(n[2]) > 0.5 else -1.0
    xs = np.linspace(-w / 2, w / 2, steps * 2 + 1)

    def top(x):
        q = abs(x) / (w / 2)
        if q > 0.62:                                   # shoulder: concave curl down to the eave
            t = (q - 0.62) / 0.38
            return h * 0.55 * (1 - t ** 0.7) + 0.25
        if q > 0.32:                                   # convex step
            t = (q - 0.32) / 0.3
            return h * 0.55 + h * 0.2 * np.cos(t * np.pi / 2)
        return h * 0.75 + h * 0.25 * np.sqrt(max(0.0, 1 - (q / 0.32) ** 2))
    for i in range(len(xs) - 1):
        xa, xb = xs[i], xs[i + 1]
        ta, tb = top(xa), top(xb)
        pts = []
        for d in (0.0, -thick * sz):
            pts += [[xc + xa, y0, z + d], [xc + xb, y0, z + d], [xc + xa, y0 + ta, z + d], [xc + xb, y0 + tb, z + d]]
        nd.hullp(np.array(pts), kind, color=color, **params)
    return top
