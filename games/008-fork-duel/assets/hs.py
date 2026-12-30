"""Hard-surface mesh helpers for game 008 (owner: world-builder). Exact, symmetric geometry instead of blended SDFs:

  loft(sections, n, axis="z", cap0=True, cap1=True, crease=35)
        sections: [(t, rx, ry, shape)] along the axis; each ring is a superellipse-ish closed curve
        shape(theta) -> radius multiplier (fluting / facets). Rows placed close together make crisp bevels.
  lathe(profile, n, crease=35)    profile [(r, z)] revolved about Z (rings of radius r at z)
  plate(outline, y_fn, h_fn, b_fn, ...)   a thick 2D outline (shapely Polygon in x, z) as a closed shell:
        top/bottom = y_fn(x, z) +- h_fn(x, z) * round(d / b_fn(x, z)) where d = distance to the outline, so edges
        are rounded (vertical tangent at the rim), the faces follow the S-curve/dish exactly.
  outward(part)   flips faces so the shell's signed volume is positive (Roblox culls back faces).
Every function returns a meshkit Part (v, f, n) ready for common.part_node (UV unwrap + bake).
"""
import numpy as np
from scipy.spatial import Delaunay
import shapely
from shapely.geometry import Point, Polygon  # noqa: F401

import common as C
from common import K


def _part(v, f, crease=None, mat=0):
    p = K.Part(np.asarray(v, np.float64), np.asarray(f, np.int64), mat, (0, 1, 0))
    if crease:
        p = K.weld_split(p, crease)
    else:
        p.n = K.vertex_normals(p.v, p.f)
    return outward(p)


def outward(p):
    v, f = p.v, p.f
    vol = np.einsum("ij,ij->i", v[f[:, 0]], np.cross(v[f[:, 1]], v[f[:, 2]])).sum()
    if vol < 0:
        p.f = p.f[:, ::-1].copy()
    if p.n is not None:
        # make normals agree with the (possibly flipped) winding
        fn = np.cross(p.v[p.f[:, 1]] - p.v[p.f[:, 0]], p.v[p.f[:, 2]] - p.v[p.f[:, 0]])
        acc = np.zeros_like(p.v)
        for i in range(3):
            np.add.at(acc, p.f[:, i], fn)
        flip = np.einsum("ij,ij->i", acc, p.n) < 0
        p.n[flip] *= -1
    return p


def ring_shape(kind="round", k=8, depth=0.0):
    if kind == "flute":
        return lambda th: 1 - depth * (0.5 - 0.5 * np.cos(k * th)) ** 2
    if kind == "facet":
        # a k-sided prism with slightly rounded corners
        return lambda th: np.cos(np.pi / k) / np.cos(((th + np.pi / k) % (2 * np.pi / k)) - np.pi / k) ** (1 - depth)
    return lambda th: np.ones_like(th)


def loft(sections, n=48, cap0=True, cap1=True, crease=35, offset=(0.0, 0.0), mat=0):
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    v, f = [], []
    for (t, rx, ry, shape) in sections:
        m = shape(th) if shape is not None else 1.0
        v += list(np.stack([offset[0] + rx * m * np.cos(th), offset[1] + ry * m * np.sin(th), np.full(n, t)], 1))
    rows = len(sections)
    for j in range(rows - 1):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            c, d = a + n, b + n
            f += [(a, b, c), (b, d, c)]
    if cap0:
        ci = len(v)
        v.append([offset[0], offset[1], sections[0][0]])
        f += [(ci, (i + 1) % n, i) for i in range(n)]
    if cap1:
        ci = len(v)
        v.append([offset[0], offset[1], sections[-1][0]])
        base = (rows - 1) * n
        f += [(ci, base + i, base + (i + 1) % n) for i in range(n)]
    return _part(v, f, crease, mat)


def lathe(profile, n=48, crease=35, shape=None, mat=0):
    """profile: [(r, z)] from one end to the other; r = 0 at an end closes it."""
    secs = [(z, r, r, shape) for r, z in profile]
    cap0 = profile[0][0] > 1e-6
    cap1 = profile[-1][0] > 1e-6
    return loft(secs, n, cap0, cap1, crease, mat=mat)


def grid_surface(fn, nu, nv, wrap_u=True, mat=0, crease=None):
    """A surface from fn(u, v) -> (..., 3) points over u, v in [0, 1] (u wraps around when wrap_u)."""
    us = np.linspace(0, 1, nu, endpoint=not wrap_u)
    vs = np.linspace(0, 1, nv)
    U, Vv = np.meshgrid(us, vs, indexing="ij")
    P = fn(U, Vv).reshape(-1, 3)
    f = []
    cols = nu if wrap_u else nu - 1
    for i in range(cols):
        i2 = (i + 1) % nu
        for j in range(nv - 1):
            a, b, c, d = i * nv + j, i2 * nv + j, i * nv + j + 1, i2 * nv + j + 1
            f += [(a, b, c), (b, d, c)]
    return _part(P, f, crease, mat)


def yup(part):
    """Turn a part authored along +Z (loft/lathe axis) to stand along +Y: (x, y, z) -> (x, z, -y)."""
    R = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], np.float64)
    return transform(part, R)


def transform(part, R=None, t=(0, 0, 0), s=1.0):
    R = np.eye(3) if R is None else np.asarray(R, np.float64)
    v = (part.v * s) @ R.T + np.asarray(t, np.float64)
    p = K.Part(v, part.f.copy(), part.mat.copy(), part.brush @ R.T, None if part.n is None else part.n @ R.T)
    return p


def plate(outline, y_fn, h_fn, b_fn, edge=0.025, grid=0.08, rings=(0, 0.006, 0.02, 0.04, 0.065),
          deep=(0.1, 0.15, 0.2), deep_where=None):
    """outline: shapely Polygon in (x, z). Returns a closed rounded shell Part. Ring points are the outer boundary
    points projected onto each inset ring (radially aligned strips, so the rounded rim shades cleanly). `deep` rings
    are kept only where deep_where(x, z) is true (e.g. the round neck)."""
    ext = outline.exterior
    L = ext.length
    k = max(int(L / edge), 8)
    outer = np.array([ext.interpolate(x).coords[0] for x in np.linspace(0, L, k, endpoint=False)])
    pts = [outer]
    for d in list(rings[1:]) + list(deep):
        g = outline.buffer(-d, join_style=1)
        if g.is_empty:
            continue
        bnd = g.boundary
        q = np.array([bnd.interpolate(bnd.project(Point(*xy))).coords[0] for xy in outer])
        moved = np.hypot(*(q - outer).T)
        ok = moved < d * 1.6
        if d in deep and deep_where is not None:
            ok &= deep_where(q[:, 0], q[:, 1])
        pts.append(q[ok])
    pts = np.vstack(pts)
    rings = tuple(rings) + tuple(deep)
    minx, minz, maxx, maxz = outline.bounds
    gx, gz = np.meshgrid(np.arange(minx, maxx, grid), np.arange(minz, maxz, grid))
    cand = np.stack([gx.ravel(), gz.ravel()], 1)
    inner = outline.buffer(-max(rings) - grid * 0.4)
    ok = shapely.contains_xy(inner, cand[:, 0], cand[:, 1]) if not inner.is_empty else np.zeros(len(cand), bool)
    pts = np.vstack([np.array(pts), cand[ok]])
    pts = np.unique(np.round(pts, 6), axis=0)
    tri = Delaunay(pts).simplices
    cen = pts[tri].mean(1)
    keep = shapely.contains_xy(outline.buffer(-1e-4), cen[:, 0], cen[:, 1])
    # also drop slivers that bridge a slot (an edge longer than 4 x the edge spacing outside the polygon)
    tri = tri[keep]
    x, z = pts[:, 0], pts[:, 1]
    d = shapely.distance(outline.exterior, shapely.points(pts))
    b = b_fn(x, z)
    u = np.clip(d / np.maximum(b, 1e-6), 0, 1)
    rnd = np.sqrt(np.clip(1 - (1 - u) ** 2, 0, 1))
    yc, h = y_fn(x, z), h_fn(x, z)
    rim = d < 1e-5
    top = np.stack([x, yc + h * rnd, z], 1)
    bot = np.stack([x, yc - h * rnd, z], 1)
    # share rim vertices
    n = len(pts)
    idx_bot = np.arange(n) + n
    idx_bot[rim] = np.flatnonzero(rim)
    v = np.vstack([top, bot])
    f_top = tri
    f_bot = idx_bot[tri][:, ::-1]
    f = np.vstack([f_top, f_bot])
    used = np.unique(f)
    remap = -np.ones(len(v), np.int64)
    remap[used] = np.arange(len(used))
    p = _part(v[used], remap[f], None)
    return p


def mirror_x(part):
    v = part.v * [-1, 1, 1]
    return _part(v, part.f[:, ::-1], None)


def merge(parts, crease=None):
    p = K.merge(parts)
    return _part(p.v, p.f, crease) if crease else p


def tri_count(p):
    return len(p.f)


C  # noqa: B018  (keeps the import for callers that expect hs.C)
