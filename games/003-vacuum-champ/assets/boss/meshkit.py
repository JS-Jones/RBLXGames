"""Mesh building blocks for the boss: hard-surface generators (lathe, sweep, rounded box), SDF -> mesh,
hard-edge normals, decimation, xatlas UVs and tangents. Every part carries a material id per face and a
per-vertex "brush" direction (the grain of brushed metal, the axis of a tube)."""
import numpy as np
import trimesh
import xatlas
from skimage.measure import marching_cubes

import sdf

# material ids
SKIN, EYE, TOOTH, GUNMETAL, SATIN, CHROME, COPPER, CHARCOAL, RED, BLACK, RUBBER, BINCLEAR, DUST, GLOVE, LACE, CUFF, \
    BRUSH, GRIP, VENT = range(19)


class Part:
    def __init__(self, v, f, mat, brush=None, nrm=None):
        self.v = np.asarray(v, np.float64)
        self.f = np.asarray(f, np.int64)
        self.mat = np.full(len(self.f), mat, np.int32) if np.isscalar(mat) else np.asarray(mat, np.int32)
        self.brush = np.tile([0, 1, 0], (len(self.v), 1)).astype(np.float64) if brush is None else np.asarray(brush, np.float64)
        if self.brush.ndim == 1:
            self.brush = np.tile(self.brush, (len(self.v), 1))
        self.n = nrm

    def tris(self):
        return len(self.f)


def merge(parts):
    v, f, m, b, n, off = [], [], [], [], [], 0
    for p in parts:
        v.append(p.v)
        f.append(p.f + off)
        m.append(p.mat)
        b.append(p.brush)
        n.append(p.n if p.n is not None else vertex_normals(p.v, p.f))
        off += len(p.v)
    return Part(np.vstack(v), np.vstack(f), np.concatenate(m), np.vstack(b), np.vstack(n))


def frame_to(origin, axis):
    """Matrix taking local (x, y=axis, z) into world, plus the origin."""
    ax = sdf.nrm(axis).astype(np.float64)
    ref = np.array([1.0, 0, 0]) if abs(ax[0]) < 0.9 else np.array([0, 0, 1.0])
    x = np.cross(ax, ref)
    x /= np.linalg.norm(x)
    z = np.cross(x, ax)
    return np.stack([x, ax, z], 1), np.asarray(origin, np.float64)


def lathe(profile, seg, origin=(0, 0, 0), axis=(0, 1, 0), mat=GUNMETAL, a0=0.0, a1=2 * np.pi, phase=0.0):
    """Revolve (radius, height) points around `axis` through `origin`. Returns a Part (welded, hard edges split)."""
    prof = np.asarray(profile, np.float64)
    closed = abs(a1 - a0 - 2 * np.pi) < 1e-6
    n_a = seg if closed else seg + 1
    ang = a0 + phase + (a1 - a0) * np.arange(n_a) / seg
    R, o = frame_to(origin, axis)
    loc = np.stack([prof[:, 0][:, None] * np.cos(ang)[None], np.repeat(prof[:, 1][:, None], n_a, 1),
                    prof[:, 0][:, None] * np.sin(ang)[None]], -1).reshape(-1, 3)
    v = loc @ R.T + o
    f = []
    for j in range(len(prof) - 1):
        for i in range(seg):
            a = j * n_a + i
            b = j * n_a + (i + 1) % n_a
            c = (j + 1) * n_a + i
            d = (j + 1) * n_a + (i + 1) % n_a
            f += [(a, b, c), (b, d, c)]
    f = np.array(f)[:, ::-1]                       # outward winding
    p = Part(v, f, mat, R[:, 1])
    return weld_split(p)


def sweep(path, radius, seg=24, samples=None, mat=CHARCOAL, cap=True, profile=None):
    """A tube along a Catmull-Rom path (parallel-transport frames). radius: float or fn(t 0..1).
    profile: optional (k, 2) closed 2D outline (unit scale) instead of a circle."""
    P = np.asarray(path, np.float64)
    n = samples or len(P) * 8
    pts = catmull(P, n)
    tan = np.gradient(pts, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    ref = np.array([0, 0, 1.0]) if abs(tan[0, 2]) < 0.9 else np.array([1.0, 0, 0])
    nx = np.cross(tan[0], ref)
    nx /= np.linalg.norm(nx)
    frames = []
    for i in range(n):
        if i:
            nx = nx - tan[i] * (nx @ tan[i])
            nx /= np.linalg.norm(nx)
        frames.append((nx, np.cross(tan[i], nx)))
    if profile is None:
        a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        prof = np.stack([np.cos(a), np.sin(a)], 1)
    else:
        prof = np.asarray(profile, np.float64)
    k = len(prof)
    v = []
    for i in range(n):
        r = radius(i / (n - 1)) if callable(radius) else radius
        ex, ey = frames[i]
        v.append(pts[i] + r * (prof[:, 0:1] * ex + prof[:, 1:2] * ey))
    v = np.vstack(v)
    f = []
    for i in range(n - 1):
        for j in range(k):
            a, b, c, d = i * k + j, i * k + (j + 1) % k, (i + 1) * k + j, (i + 1) * k + (j + 1) % k
            f += [(a, c, b), (b, c, d)]
    brush = np.repeat(tan, k, 0)
    if cap:
        for i, flip in ((0, True), (n - 1, False)):
            ci = len(v)
            v = np.vstack([v, pts[i]])
            brush = np.vstack([brush, tan[i]])
            for j in range(k):
                a, b = i * k + j, i * k + (j + 1) % k
                f.append((ci, b, a) if flip else (ci, a, b))
    return weld_split(Part(v, np.array(f)[:, ::-1], mat, brush))


def catmull(P, n):
    P = np.vstack([P[0] * 2 - P[1], P, P[-1] * 2 - P[-2]])
    seglen = np.linalg.norm(np.diff(P[1:-1], axis=0), axis=1)
    cum = np.r_[0, np.cumsum(seglen)]
    ts = np.linspace(0, cum[-1], n)
    out = []
    for t in ts:
        i = min(np.searchsorted(cum, t, side="right") - 1, len(seglen) - 1)
        u = (t - cum[i]) / max(seglen[i], 1e-9)
        p0, p1, p2, p3 = P[i], P[i + 1], P[i + 2], P[i + 3]
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3))
    return np.array(out)


def rbox(center, half, r, n=6, mat=GUNMETAL, brush=(1, 0, 0), rotm=None):
    """Rounded box by projection: a subdivided cube whose vertices are pushed onto the rounded shell."""
    half = np.asarray(half, np.float64)
    inner = half - r
    g = np.linspace(-1, 1, n + 1)
    v, f = [], []
    for axis in range(3):
        for sgn in (-1, 1):
            u, w = np.meshgrid(g, g, indexing="ij")
            pts = np.zeros(u.shape + (3,))
            a1, a2 = [i for i in range(3) if i != axis]
            pts[..., axis] = sgn
            pts[..., a1] = u
            pts[..., a2] = w
            base = len(v) and sum(len(x) for x in v)
            v.append(pts.reshape(-1, 3))
            for i in range(n):
                for j in range(n):
                    a, b, c, d = base + i * (n + 1) + j, base + (i + 1) * (n + 1) + j, base + i * (n + 1) + j + 1, base + (i + 1) * (n + 1) + j + 1
                    tri = [(a, b, c), (b, d, c)]
                    if (sgn > 0) != (axis == 1):
                        tri = [(a, c, b), (b, c, d)]
                    f += tri
    v = np.vstack(v)
    # cube in [-1,1]^3 -> warp toward the box with slight edge clustering, then project onto the rounded shell
    q = np.sign(v) * np.abs(v) ** 0.75
    p = q * half
    c = np.clip(p, -inner, inner)
    d = p - c
    ln = np.linalg.norm(d, axis=1, keepdims=True)
    p = c + np.where(ln > 1e-9, d / np.maximum(ln, 1e-9) * r, 0)
    if rotm is not None:
        p = p @ np.asarray(rotm).T
    part = Part(p + np.asarray(center), np.array(f), mat, brush)
    part = weld_split(part)
    # fix winding so normals face outward
    fn = np.cross(part.v[part.f[:, 1]] - part.v[part.f[:, 0]], part.v[part.f[:, 2]] - part.v[part.f[:, 0]])
    cen = part.v[part.f].mean(1) - np.asarray(center)
    if (np.einsum("ij,ij->i", fn, cen) < 0).mean() > 0.5:
        part.f = part.f[:, ::-1]
        part.n = None
        part = weld_split(part)
    return part


def from_sdf(fn, lo, hi, res, mat):
    lo, hi = np.asarray(lo), np.asarray(hi)
    xs, ys, zs = [np.arange(lo[i], hi[i] + res, res) for i in range(3)]
    G = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), -1).reshape(-1, 3).astype(np.float32)
    vals = np.concatenate([fn(G[i:i + 2_000_000]) for i in range(0, len(G), 2_000_000)])
    fld = vals.reshape(len(xs), len(ys), len(zs))
    v, f, _, _ = marching_cubes(fld, 0, spacing=(res,) * 3)
    return v + [xs[0], ys[0], zs[0]], f.copy()        # skimage 0.26 winds outward for a negative-inside SDF


def clean_organic(v, f, budget, smooth=8, min_frac=0.02):
    m = trimesh.Trimesh(v, f, process=True)
    comps = m.split(only_watertight=False)
    keep = [c for c in comps if len(c.faces) >= min_frac * len(m.faces)]
    m = trimesh.util.concatenate(keep) if len(keep) > 1 else keep[0]
    trimesh.smoothing.filter_taubin(m, lamb=0.5, nu=-0.53, iterations=smooth)
    if len(m.faces) > budget:
        m = m.simplify_quadric_decimation(face_count=budget)
    return np.asarray(m.vertices), np.asarray(m.faces)


def vertex_normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def weld_split(p, angle=40.0):
    """Weld coincident vertices, then split normals along edges sharper than `angle`."""
    key = np.round(p.v / 1e-5).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    v = p.v[first]
    brush = p.brush[first]
    f = inv[p.f]
    good = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])
    f, mat = f[good], p.mat[good]
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    area = np.linalg.norm(fn, axis=1, keepdims=True)
    fu = fn / np.maximum(area, 1e-12)
    nv = len(v)
    corners_v = f.reshape(-1)
    corners_f = np.repeat(np.arange(len(f)), 3)
    order = np.argsort(corners_v, kind="stable")
    counts = np.bincount(corners_v, minlength=nv)
    vmax = counts.max()
    starts = np.r_[0, np.cumsum(counts)[:-1]]
    pos = np.arange(len(order)) - np.repeat(starts, counts)
    nb = np.full((nv, vmax), -1)
    nb[corners_v[order], pos] = corners_f[order]
    cn = nb[corners_v]                                  # (corners, vmax)
    valid = cn >= 0
    cnf = np.where(valid, cn, 0)
    dots = np.einsum("ckj,cj->ck", fu[cnf], fu[corners_f])
    w = (valid & (dots > np.cos(np.radians(angle)))) * area[cnf][..., 0]
    nrm = np.einsum("ck,ckj->cj", w, fu[cnf])
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
    key2 = np.concatenate([corners_v[:, None], np.round(nrm * 1000).astype(np.int64)], 1)
    _, first2, inv2 = np.unique(key2, axis=0, return_index=True, return_inverse=True)
    out = Part(v[corners_v[first2]], inv2.reshape(-1, 3), mat, brush[corners_v[first2]], nrm[first2])
    return out


def unwrap(part, res, padding=4):
    """xatlas UVs (vertices split at seams). Returns a new Part with .uv (n, 2) in 0..1 (v down, glTF)."""
    atlas = xatlas.Atlas()
    atlas.add_mesh(part.v.astype(np.float32), part.f.astype(np.uint32), part.n.astype(np.float32))
    co = xatlas.ChartOptions()
    co.max_iterations = 2
    po = xatlas.PackOptions()
    po.resolution = res
    po.padding = padding
    po.bilinear = True
    po.blockAlign = True
    atlas.generate(co, po)
    vmap, idx, uv = atlas[0]
    out = Part(part.v[vmap], idx.astype(np.int64), part.mat, part.brush[vmap], part.n[vmap])
    out.uv = uv.astype(np.float64)
    return out


def tangents(v, f, n, uv):
    """Per-vertex tangents (xyz, w) from UVs; bitangent = cross(n, t) * w points toward image-up (-v)."""
    p0, p1, p2 = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    t0, t1, t2 = uv[f[:, 0]], uv[f[:, 1]], uv[f[:, 2]]
    e1, e2 = p1 - p0, p2 - p0
    d1, d2 = t1 - t0, t2 - t0
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]          # dP/du
    Bv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]         # dP/dv
    tv = np.zeros_like(v)
    bv = np.zeros_like(v)
    for i in range(3):
        np.add.at(tv, f[:, i], T)
        np.add.at(bv, f[:, i], Bv)
    tv = tv - n * np.einsum("ij,ij->i", tv, n)[:, None]
    ln = np.linalg.norm(tv, axis=1, keepdims=True)
    fallback = np.cross(n, [0.0, 1.0, 0.3])
    tv = np.where(ln > 1e-9, tv / np.maximum(ln, 1e-12), fallback / np.maximum(np.linalg.norm(fallback, axis=1, keepdims=True), 1e-9))
    w = np.where(np.einsum("ij,ij->i", np.cross(n, tv), -bv) < 0, -1.0, 1.0)
    return np.concatenate([tv, w[:, None]], 1)
