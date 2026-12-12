"""Hard-surface geometry for the gun generators (game 003). Roblox frame: +Y up, muzzle toward -Z, grip at the origin.

Every primitive returns a `Part`: vertices, faces, smooth per-primitive normals (hard edges come from separate
primitives / separate cap vertices), a per-vertex `e` (edge-wear factor 0..1, high on bevels and sharp profile turns)
and a per-face material name. Primitives:
    extrude(outline_zy, x0, x1, r)   side-profile slab with rounded bevels (frames, grips, slides, triggers, hammers)
    rbox(center, half, r)            rounded box by projection (receivers, sights, plates)
    lathe(profile [(r, t)], axis)    anything round (barrels, cylinders, screws, lenses); duplicate a point = hard edge
    sweep(path, radius)              tube along a Catmull-Rom path (trigger guards, wire stocks, coils)
    fillet(poly, r)                  rounds every corner of a 2D polygon (r may be a list per corner)
"""
from dataclasses import dataclass

import numpy as np


@dataclass
class Part:
    v: np.ndarray
    f: np.ndarray
    n: np.ndarray
    e: np.ndarray
    mat: list            # per-face material names

    def moved(self, R=None, t=(0, 0, 0)):
        R = np.eye(3) if R is None else np.asarray(R, float)
        return Part(self.v @ R.T + np.asarray(t, float), self.f, self.n @ R.T, self.e, self.mat)


def merge(parts):
    v, f, n, e, mat, off = [], [], [], [], [], 0
    for p in parts:
        v.append(p.v)
        f.append(p.f + off)
        n.append(p.n)
        e.append(p.e)
        mat += list(p.mat)
        off += len(p.v)
    return Part(np.vstack(v), np.vstack(f).astype(np.int64), np.vstack(n), np.concatenate(e), mat)


def rot(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    if axis == "x":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == "y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def _vnormals(v, f):
    n = np.zeros_like(v)
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    fn = np.cross(b - a, c - a)
    for i in range(3):
        np.add.at(n, f[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def _grid_faces(rows, cols, closed=True):
    """Quads between consecutive rows (each row `cols` verts; closed = wrap around)."""
    f = []
    cc = cols if closed else cols - 1
    for j in range(rows - 1):
        for i in range(cc):
            a, b = j * cols + i, j * cols + (i + 1) % cols
            c, d = a + cols, b + cols
            f += [(a, c, b), (b, c, d)]
    return np.array(f, np.int64)


# ---------------------------------------------------------------------------------------------- 2D outline helpers
def fillet(poly, r, seg=6):
    """Round each corner of a closed polygon. r: float or per-corner list (0 = keep sharp)."""
    P = np.asarray(poly, float)
    k = len(P)
    rr = r if isinstance(r, (list, tuple, np.ndarray)) else [r] * k
    out = []
    for i in range(k):
        p0, p1, p2 = P[i - 1], P[i], P[(i + 1) % k]
        d0, d1 = p0 - p1, p2 - p1
        l0, l1 = np.linalg.norm(d0), np.linalg.norm(d1)
        d0, d1 = d0 / l0, d1 / l1
        cosang = np.clip(d0 @ d1, -1, 1)
        ang = np.arccos(cosang)
        if rr[i] <= 0 or ang > np.radians(175):
            out.append(p1)
            continue
        t = min(rr[i] / np.tan(ang / 2), 0.45 * l0, 0.45 * l1)
        rad = t * np.tan(ang / 2)
        a, b = p1 + d0 * t, p1 + d1 * t
        bis = (d0 + d1) / np.linalg.norm(d0 + d1)
        c = p1 + bis * (rad / np.sin(ang / 2))
        a0 = np.arctan2(*(a - c)[::-1])
        a1 = np.arctan2(*(b - c)[::-1])
        da = (a1 - a0 + np.pi) % (2 * np.pi) - np.pi
        for s in np.linspace(0, 1, seg + 1):
            ang_s = a0 + da * s
            out.append(c + rad * np.array([np.cos(ang_s), np.sin(ang_s)]))
    return np.array(out)


def resample(poly, step):
    """Insert points so no closed-polygon edge is longer than `step`."""
    P = np.asarray(poly, float)
    out = []
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]
        n = max(1, int(np.ceil(np.linalg.norm(b - a) / step)))
        for s in range(n):
            out.append(a + (b - a) * s / n)
    return np.array(out)


def _area(P):
    return 0.5 * np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1])


def _clean(P, tol=1e-5):
    keep = [P[0]]
    for p in P[1:]:
        if np.linalg.norm(p - keep[-1]) > tol:
            keep.append(p)
    if np.linalg.norm(keep[0] - keep[-1]) <= tol:
        keep.pop()
    return np.array(keep)


def earclip(P):
    """Triangulate a simple CCW polygon. Returns (m, 3) indices."""
    idx = list(range(len(P)))
    tris = []

    def inside(p, a, b, c):
        d1 = (p[0] - b[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (p[1] - b[1])
        d2 = (p[0] - c[0]) * (b[1] - c[1]) - (b[0] - c[0]) * (p[1] - c[1])
        d3 = (p[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (p[1] - a[1])
        neg = (d1 < 0) or (d2 < 0) or (d3 < 0)
        pos = (d1 > 0) or (d2 > 0) or (d3 > 0)
        return not (neg and pos)
    guard = 0
    while len(idx) > 3 and guard < 100000:
        guard += 1
        n = len(idx)
        best = None
        for k in range(n):
            i0, i1, i2 = idx[k - 1], idx[k], idx[(k + 1) % n]
            a, b, c = P[i0], P[i1], P[i2]
            cr = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if cr <= 1e-12:
                continue
            if any(inside(P[j], a, b, c) for j in idx if j not in (i0, i1, i2)):
                continue
            # prefer fat ears (less slivers)
            q = cr / (np.linalg.norm(b - a) * np.linalg.norm(c - b) * np.linalg.norm(a - c) + 1e-12)
            if best is None or q > best[0]:
                best = (q, k)
        if best is None:
            break
        k = best[1]
        tris.append((idx[k - 1], idx[k], idx[(k + 1) % n]))
        idx.pop(k)
    if len(idx) == 3:
        tris.append(tuple(idx))
    return np.array(tris, np.int64)


def _inset(P, d):
    """Miter-offset a CCW polygon inward by d."""
    prev = np.roll(P, 1, 0)
    nxt = np.roll(P, -1, 0)
    e0 = P - prev
    e1 = nxt - P
    e0 /= np.maximum(np.linalg.norm(e0, axis=1, keepdims=True), 1e-12)
    e1 /= np.maximum(np.linalg.norm(e1, axis=1, keepdims=True), 1e-12)
    n0 = np.stack([-e0[:, 1], e0[:, 0]], 1)     # inward (left) normals for CCW
    n1 = np.stack([-e1[:, 1], e1[:, 0]], 1)
    m = n0 + n1
    dot = np.einsum("ij,ij->i", n0, n1)
    m = m / np.maximum(1 + dot, 0.25)[:, None]
    return P + m * d, -(n0 + n1) / np.maximum(np.linalg.norm(n0 + n1, axis=1, keepdims=True), 1e-12)


# ---------------------------------------------------------------------------------------------- primitives
def extrude(outline, x0, x1, r, mat, steps=2):
    """Slab between x0 and x1 whose side profile (z, y) is `outline`, with quarter-round bevels of radius r."""
    P = _clean(np.asarray(outline, float))
    if _area(P) < 0:
        P = P[::-1]
    r = min(r, (x1 - x0) / 2 * 0.98)
    rings, norms, es = [], [], []
    phis = np.linspace(0, np.pi / 2, steps + 1)
    for side, sgn in ((x1, 1), (x0, -1)):
        seq = phis[::-1] if sgn > 0 else phis
        for phi in seq:
            ins, out2 = _inset(P, r * (1 - np.cos(phi)))
            x = side - sgn * r + sgn * r * np.sin(phi)
            rings.append(np.column_stack([np.full(len(P), x), ins[:, 1], ins[:, 0]]))
            nn = np.column_stack([np.full(len(P), sgn * np.sin(phi)), out2[:, 1] * np.cos(phi), out2[:, 0] * np.cos(phi)])
            norms.append(nn)
            es.append(np.full(len(P), np.sin(2 * phi) ** 0.7))
    # rings: front cap edge ... side ... back cap edge (side x1 then x0). Remove the duplicated middle (phi=0 twice)
    V = np.vstack(rings)
    N = np.vstack(norms)
    E = np.concatenate(es)
    k = len(P)
    nr = len(rings)
    F = _grid_faces(nr, k)
    # orientation: polygon CCW in (z, y); x = col0. Check one face and flip if inward
    a, b, c = V[F[0, 0]], V[F[0, 1]], V[F[0, 2]]
    if np.cross(b - a, c - a) @ N[F[0, 0]] < 0:
        F = F[:, ::-1]
    tri = earclip(P)
    capP = rings[0]
    capB = rings[-1]
    base = len(V)
    V = np.vstack([V, capP, capB])
    N = np.vstack([N, np.tile([1.0, 0, 0], (k, 1)), np.tile([-1.0, 0, 0], (k, 1))])
    E = np.concatenate([E, np.zeros(2 * k)])
    t1 = tri + base
    t2 = tri + base + k
    # (z, y) CCW seen from +x: x right-handed -> verts (x, y, z); the 2D (z, y) CCW means normal along -x for (y,z)?
    def orient(t, want):
        a, b, c = V[t[:, 0]], V[t[:, 1]], V[t[:, 2]]
        s = np.einsum("ij,j->i", np.cross(b - a, c - a), want)
        return np.where((s < 0)[:, None], t[:, ::-1], t)
    F = np.vstack([F, orient(t1, np.array([1.0, 0, 0])), orient(t2, np.array([-1.0, 0, 0]))])
    return Part(V, F, N, E, [mat] * len(F))


def rbox(center, half, r, mat, n=4, R=None):
    """Rounded box (projection). n = interior subdivisions per face; bevels get 3 rings."""
    h = np.asarray(half, float)
    r = min(r, h.min() * 0.98)
    inner = h - r

    def axis_coords(hh, ii):
        th = np.linspace(0, np.pi / 2, 4)
        bev = -ii - r * np.cos(th)            # -h .. -inner (the bevel band)
        mid = np.linspace(-ii, ii, n + 2)[1:-1] if ii > 1e-6 else np.array([])
        return np.concatenate([bev, mid, -bev[::-1]])
    cs = [axis_coords(h[i], inner[i]) for i in range(3)]
    V, F, N, E = [], [], [], []
    off = 0
    for ax in range(3):
        for sgn in (-1, 1):
            u, w = [a for a in range(3) if a != ax]
            cu, cw = cs[u], cs[w]
            U, W = np.meshgrid(cu, cw, indexing="ij")
            p = np.zeros((U.size, 3))
            p[:, ax] = sgn * h[ax]
            p[:, u] = U.ravel()
            p[:, w] = W.ravel()
            pc = np.clip(p, -inner, inner)
            d = p - pc
            dn = d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-12)
            q = pc + dn * r
            e = np.clip((1 - np.abs(dn).max(1)) / 0.29, 0, 1)
            nu, nw = len(cu), len(cw)
            f = []
            for i in range(nu - 1):
                for j in range(nw - 1):
                    a, b, c, dd = i * nw + j, (i + 1) * nw + j, i * nw + j + 1, (i + 1) * nw + j + 1
                    f += [(a, b, c), (b, dd, c)]
            f = np.array(f, np.int64)
            a, b, c = q[f[:, 0]], q[f[:, 1]], q[f[:, 2]]
            cr = np.cross(b - a, c - a)
            bad = np.einsum("ij,ij->i", cr, dn[f[:, 0]]) < 0
            f[bad] = f[bad][:, ::-1]
            V.append(q)
            N.append(dn)
            E.append(e)
            F.append(f + off)
            off += len(q)
    V, N = np.vstack(V), np.vstack(N)
    if R is not None:
        V, N = V @ np.asarray(R).T, N @ np.asarray(R).T
    return Part(V + np.asarray(center, float), np.vstack(F), N, np.concatenate(E), [mat] * sum(len(x) for x in F))


def _frame(axis):
    a = np.asarray(axis, float)
    a = a / np.linalg.norm(a)
    ref = np.array([0, 1.0, 0]) if abs(a[1]) < 0.9 else np.array([1.0, 0, 0])
    u = np.cross(ref, a)
    u /= np.linalg.norm(u)
    w = np.cross(a, u)
    return a, u, w


def lathe(profile, seg, origin=(0, 0, 0), axis=(0, 0, -1), mat="steel", phase=0.0, a0=0.0, a1=2 * np.pi):
    """Revolve (r, t) points around `axis` through `origin` (t along the axis). Repeat a point for a hard edge."""
    pr = np.asarray(profile, float)
    a, u, w = _frame(axis)
    full = abs((a1 - a0) - 2 * np.pi) < 1e-9
    nseg = seg
    ang = np.linspace(a0, a1, nseg + 1)[:-1] + phase if full else np.linspace(a0, a1, nseg + 1) + phase
    cols = len(ang)
    rows = len(pr)
    # 2D profile normals (in (r, t)); outward = rotate tangent
    seg_d = np.diff(pr, axis=0)
    seg_l = np.linalg.norm(seg_d, axis=1)
    seg_n = np.stack([seg_d[:, 1], -seg_d[:, 0]], 1) / np.maximum(seg_l, 1e-12)[:, None]
    nrm2, wear = [], []
    for j in range(rows):
        acc = np.zeros(2)
        dirs = []
        if j > 0 and seg_l[j - 1] > 1e-9:
            acc += seg_n[j - 1]
            dirs.append(seg_d[j - 1] / seg_l[j - 1])
        if j < rows - 1 and seg_l[j] > 1e-9:
            acc += seg_n[j]
            dirs.append(seg_d[j] / seg_l[j])
        nrm2.append(acc / max(np.linalg.norm(acc), 1e-12))
        if j > 0 and j < rows - 1:
            # turning angle across the neighbourhood (looks through duplicates)
            jp, jn = j - 1, j + 1
            while jp > 0 and np.linalg.norm(pr[jp] - pr[j]) < 1e-9:
                jp -= 1
            while jn < rows - 1 and np.linalg.norm(pr[jn] - pr[j]) < 1e-9:
                jn += 1
            d0, d1 = pr[j] - pr[jp], pr[jn] - pr[j]
            if np.linalg.norm(d0) > 1e-9 and np.linalg.norm(d1) > 1e-9:
                c = np.clip(d0 @ d1 / np.linalg.norm(d0) / np.linalg.norm(d1), -1, 1)
                wear.append(np.clip(np.degrees(np.arccos(c)) / 55, 0, 1))
            else:
                wear.append(0.0)
        else:
            wear.append(0.0)
    nrm2 = np.array(nrm2)
    # the profile normal sign: (dt, -dr) points away from the axis when the profile runs with increasing t... fix by
    # checking the radial component on average
    if np.mean(nrm2[:, 0]) < 0:
        nrm2 = -nrm2
    ca, sa = np.cos(ang), np.sin(ang)
    radial = ca[None, :, None] * u + sa[None, :, None] * w                       # (1, cols, 3)
    V = np.asarray(origin, float) + pr[:, 0][:, None, None] * radial + pr[:, 1][:, None, None] * a
    N = nrm2[:, 0][:, None, None] * radial + nrm2[:, 1][:, None, None] * a
    V = V.reshape(-1, 3)
    N = N.reshape(-1, 3)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    E = np.repeat(np.array(wear), cols)
    F = _grid_faces(rows, cols, closed=full)
    # drop degenerate triangles (r = 0 rows)
    tv = V[F]
    ar = np.linalg.norm(np.cross(tv[:, 1] - tv[:, 0], tv[:, 2] - tv[:, 0]), axis=1)
    F = F[ar > 1e-10]
    tv = V[F]
    cr = np.cross(tv[:, 1] - tv[:, 0], tv[:, 2] - tv[:, 0])
    nf = N[F].sum(1)
    bad = np.einsum("ij,ij->i", cr, nf) < 0
    F[bad] = F[bad][:, ::-1]
    return Part(V, F, N, E, [mat] * len(F))


def catmull(P, n):
    P = np.asarray(P, float)
    P2 = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(P2) - 2):
        p0, p1, p2, p3 = P2[i - 1], P2[i], P2[i + 1], P2[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-1])
    return np.array(out)


def sweep(path, radius, mat, seg=14, n=6, cap=True, smooth=True, ry=None):
    """Tube along a path (Catmull-Rom through the points when smooth). radius may be (r_start, r_end).
    ry: optional second radius (an elliptical section, x/y of the frame)."""
    C = catmull(path, n) if smooth else np.asarray(path, float)
    T = np.gradient(C, axis=0)
    T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)
    ref = np.array([1.0, 0, 0]) if abs(T[0, 0]) < 0.9 else np.array([0, 1.0, 0])
    U = [np.cross(T[0], ref)]
    U[0] /= np.linalg.norm(U[0])
    for i in range(1, len(C)):
        u = U[-1] - T[i] * (U[-1] @ T[i])
        U.append(u / max(np.linalg.norm(u), 1e-12))
    U = np.array(U)
    W = np.cross(T, U)
    r0, r1 = (radius, radius) if np.isscalar(radius) else radius
    rs = np.linspace(r0, r1, len(C))
    ry_s = rs if ry is None else rs * (ry / r0)
    ang = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    ca, sa = np.cos(ang), np.sin(ang)
    V = C[:, None, :] + rs[:, None, None] * ca[None, :, None] * U[:, None, :] + ry_s[:, None, None] * sa[None, :, None] * W[:, None, :]
    N = ca[None, :, None] * U[:, None, :] * ry_s[:, None, None] + sa[None, :, None] * W[:, None, :] * rs[:, None, None]
    V = V.reshape(-1, 3)
    N = N.reshape(-1, 3)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    F = _grid_faces(len(C), seg)
    tv = V[F]
    cr = np.cross(tv[:, 1] - tv[:, 0], tv[:, 2] - tv[:, 0])
    bad = np.einsum("ij,ij->i", cr, N[F].sum(1)) < 0
    F[bad] = F[bad][:, ::-1]
    E = np.full(len(V), 0.35)
    parts = [Part(V, F, N, E, [mat] * len(F))]
    if cap:
        for end, d in ((0, -T[0]), (len(C) - 1, T[-1])):
            ring = V[end * seg:(end + 1) * seg]
            cv = np.vstack([C[end], ring])
            cf = np.array([(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)], np.int64)
            a, b, c = cv[cf[:, 0]], cv[cf[:, 1]], cv[cf[:, 2]]
            bad = np.cross(b - a, c - a) @ d < 0
            cf[bad] = cf[bad][:, ::-1]
            parts.append(Part(cv, cf, np.tile(d, (len(cv), 1)), np.full(len(cv), 0.6), [mat] * len(cf)))
    return merge(parts)


def scaled(part, s):
    return Part(part.v * s, part.f, part.n, part.e, part.mat)


def band(path, thick, n=8):
    """Closed 2D polygon of a thick curved band along an open (z, y) path (Catmull-Rom smoothed)."""
    C = catmull(np.asarray(path, float), n)
    d = np.gradient(C, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-12)
    nrm = np.stack([-d[:, 1], d[:, 0]], 1)
    th = np.broadcast_to(np.asarray(thick, float), (len(C),)) if np.ndim(thick) == 0 else np.interp(
        np.linspace(0, 1, len(C)), np.linspace(0, 1, len(thick)), thick)
    a = C + nrm * th[:, None] / 2
    b = C - nrm * th[:, None] / 2
    return np.vstack([a, b[::-1]])


def fluted(radius, t0, t1, seg, flutes, depth, width_deg, chamfer, origin, axis, mat, phase=0.0):
    """A revolver cylinder: lathe with chamfered ends and `flutes` shallow lengthwise grooves (smooth normals)."""
    c = chamfer
    prof = [(0, t0), (radius - c * 2.2, t0), (radius - c, t0 + c * 0.25), (radius, t0 + c), (radius, t0 + c * 2)]
    mids = np.linspace(t0 + c * 2, t1 - c * 2, 10)[1:-1]
    prof += [(radius, t) for t in mids]
    prof += [(radius, t1 - c * 2), (radius, t1 - c), (radius - c, t1 - c * 0.25), (radius - c * 2.2, t1), (0, t1)]
    p = lathe(prof, seg, origin, axis, mat, phase=phase)
    a, u, w = _frame(axis)
    q = p.v - np.asarray(origin, float)
    t = q @ a
    ang = np.arctan2(q @ w, q @ u)
    k = flutes * (ang - phase) / (2 * np.pi)
    dist = np.abs(((k + 0.5) % 1.0) - 0.5) * 360 / flutes       # degrees from a flute centre
    prof_mask = np.clip(1 - (dist / (width_deg / 2)) ** 2, 0, 1)
    tmid = (t - t0 - c * 2.6) / max(t1 - t0 - c * 5.2, 1e-6)
    along = np.clip(np.minimum(tmid, 1 - tmid) * 6, 0, 1)
    along = np.where((tmid > 0) & (tmid < 1), along, 0)
    rr = np.linalg.norm(q - t[:, None] * a, axis=1)
    radial = (q - t[:, None] * a) / np.maximum(rr, 1e-9)[:, None]
    on_wall = rr > radius - 1e-6
    off = depth * np.sqrt(prof_mask) * along * on_wall
    v = p.v - radial * off[:, None]
    n = _vnormals(v, p.f)
    e = np.maximum(p.e, (np.sqrt(prof_mask) * along > 0.05) * (1 - np.sqrt(prof_mask)) * 0.8 * on_wall)
    return Part(v, p.f, n, e, p.mat)


def marker(center, s):
    """A tiny octahedron (8 tris): the Muzzle marker node."""
    v = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    f = np.array([(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)], np.int64)
    return Part(v * s + np.asarray(center, float), f, v.copy(), np.zeros(6), ["glow"] * 8)


def fit(nodes, glows, length):
    """Scale mm-designed nodes so the textured nodes' Z extent equals `length` studs. Returns (nodes, glows, mm)."""
    allv = np.vstack([p.v for _, p in nodes])
    mm = length / (allv[:, 2].max() - allv[:, 2].min())
    return [(n, scaled(p, mm)) for n, p in nodes], [(n, scaled(p, mm)) for n, p in glows], mm
