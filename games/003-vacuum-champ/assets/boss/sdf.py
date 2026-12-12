"""SDF primitives, a culled tree evaluator and value noise for the boss generator (numpy only).

Points are (N, 3) float32 arrays in the Roblox frame (studs, +Y up, facing -Z). A field is a tree of nodes:
    Leaf(fn, centre, radius)     fn(p) -> (N,) signed distance; centre/radius bound where fn can be negative
    Union(children, k)           smooth union (k = 0: hard min)
    Cut(a, b, k)                 a minus b (smooth when k > 0)
    Inter(a, b)                  max(a, b)
evaluate(node, p) bins the points into cells and skips every leaf whose bound is further than its blend margin.
"""
import numpy as np

F = np.float32
FAR = F(4.0)


def V(*a):
    return np.array(a if len(a) > 1 else a[0], F)


def L(v):
    return np.sqrt((v * v).sum(-1))


def nrm(v):
    v = np.asarray(v, F)
    return v / np.linalg.norm(v)


# ---------------- primitives ----------------
def sph(p, c, r):
    return L(p - V(c)) - r


def ell(p, c, r):
    r = V(r)
    q = (p - V(c)) / r
    k0 = L(q)
    k1 = L(q / r)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def frame(axis, up=(0, 1, 0)):
    """Orthonormal frame (e1, e2, ax) with ax along axis and e1 as close to `up` as possible."""
    ax = nrm(axis)
    u = V(up)
    if abs(float(u @ ax)) > 0.97:
        u = V(1, 0, 0) if abs(ax[0]) < 0.9 else V(0, 0, 1)
    e1 = nrm(u - ax * (u @ ax))
    e2 = np.cross(ax, e1).astype(F)
    return e1, e2, ax


def mus(p, a, b, r1, r2, up=(0, 0, -1), bulge=0.0):
    """Fusiform muscle belly from a to b: an ellipsoid along a->b, r1 along the `up` hint, r2 across.
    bulge shifts the belly centre toward b (+) or a (-) as a fraction of the half length."""
    a = V(a)
    b = V(b)
    e1, e2, ax = frame(b - a, up)
    hl = float(np.linalg.norm(b - a)) / 2
    c = (a + b) / 2 + ax * (bulge * hl)
    q = p - c
    loc = np.stack([q @ e1, q @ e2, q @ ax], -1)
    return ell(loc, (0, 0, 0), (r1, r2, hl))


def cap(p, a, b, r, r2=None):
    a = V(a)
    b = V(b)
    pa = p - a
    ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    rr = r if r2 is None else r + (r2 - r) * h
    return L(pa - h[..., None] * ba) - rr


def seg_t(p, a, b):
    a = V(a)
    b = V(b)
    ba = b - a
    return np.clip(((p - a) @ ba) / (ba @ ba), 0, 1)


def cyl(p, a, b, r):
    a = V(a)
    b = V(b)
    ba = b - a
    pa = p - a
    baba = float(ba @ ba)
    paba = pa @ ba
    x = L(pa * baba - ba * paba[..., None]) - r * baba
    y = np.abs(paba - baba * 0.5) - baba * 0.5
    x2, y2 = x * x, y * y * baba
    d = np.where(np.maximum(x, y) < 0, -np.minimum(x2, y2), np.where(x > 0, x2, 0) + np.where(y > 0, y2, 0))
    return np.sign(d) * np.sqrt(np.abs(d)) / baba


def rbox(p, c, b, r):
    q = np.abs(p - V(c)) - V(b) + r
    return L(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r


def plane(p, o, n):
    return (p - V(o)) @ nrm(n)


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def rot(axis, deg):
    """3x3 rotation matrix (right-hand rule) about a unit axis."""
    x, y, z = nrm(axis)
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s],
                     [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
                     [z * x * C - y * s, z * y * C + x * s, c + z * z * C]], F)


# ---------------- tree ----------------
class Leaf:
    def __init__(self, fn, c, r):
        self.fn, self.c, self.r = fn, V(c), float(r)


class Union:
    def __init__(self, ch, k=0.0):
        self.ch, self.k = [x for x in ch if x is not None], k
        cs = np.array([x.c for x in self.ch])
        self.c = cs.mean(0).astype(F)
        self.r = max(float(np.linalg.norm(x.c - self.c)) + x.r for x in self.ch)


class Cut:
    def __init__(self, a, b, k=0.0):
        self.a, self.b, self.k, self.c, self.r = a, b, k, a.c, a.r


class Inter:
    def __init__(self, a, b):
        self.a, self.b, self.c, self.r = a, b, a.c, a.r


def _ev(n, p, cc, cr, band):
    """Evaluate node n on points p inside the cell (centre cc, radius cr). None = culled (far outside)."""
    if float(np.linalg.norm(n.c - cc)) - n.r - cr > band:
        return None
    if isinstance(n, Leaf):
        return n.fn(p).astype(F)
    if isinstance(n, Union):
        d = None
        for x in n.ch:
            v = _ev(x, p, cc, cr, band + n.k)
            if v is None:
                continue
            d = v if d is None else smin(d, v, n.k)
        return d
    if isinstance(n, Cut):
        a = _ev(n.a, p, cc, cr, band)
        if a is None:
            return None
        b = _ev(n.b, p, cc, cr, band + n.k)
        return a if b is None else (smax(a, -b, n.k) if n.k > 0 else np.maximum(a, -b))
    if isinstance(n, Inter):
        a = _ev(n.a, p, cc, cr, band)
        if a is None:
            return None
        b = _ev(n.b, p, cc, cr, band)
        return a if b is None else np.maximum(a, b)
    raise TypeError(n)


def evaluate(n, p, cell=1.2, band=0.35):
    p = np.asarray(p, F)
    out = np.full(len(p), FAR, F)
    key = np.floor(p / cell).astype(np.int64)
    key = (key[:, 0] * 73856093) ^ (key[:, 1] * 19349663) ^ (key[:, 2] * 83492791)
    order = np.argsort(key, kind="stable")
    ks = key[order]
    cuts = np.flatnonzero(np.r_[True, ks[1:] != ks[:-1], True])
    for i in range(len(cuts) - 1):
        idx = order[cuts[i]:cuts[i + 1]]
        q = p[idx]
        lo, hi = q.min(0), q.max(0)
        cc = (lo + hi) / 2
        cr = float(np.linalg.norm(hi - lo)) / 2
        v = _ev(n, q, cc, cr, band)
        if v is not None:
            out[idx] = v
    return out


def grad(fn, p, h=0.01):
    p = np.asarray(p, F)
    g = np.zeros_like(p)
    for i in range(3):
        e = np.zeros(3, F)
        e[i] = h
        g[:, i] = (fn(p + e) - fn(p - e)) / (2 * h)
    return g


# ---------------- noise ----------------
def _hash(ix, iy, iz, seed):
    M = np.uint64(0xFFFFFFFF)
    h = ((ix.astype(np.uint64) * np.uint64(0x9E3779B1)) & M) ^ ((iy.astype(np.uint64) * np.uint64(0x85EBCA77)) & M)
    h = (h * np.uint64(0x27D4EB2F) & M) ^ ((iz.astype(np.uint64) * np.uint64(0xC2B2AE3D)) & M) ^ np.uint64((seed * 0x165667B1) & 0xFFFFFFFF)
    for _ in range(2):   # murmur3 fmix32
        h ^= h >> np.uint64(16)
        h = (h * np.uint64(0x85EBCA6B)) & M
        h ^= h >> np.uint64(13)
        h = (h * np.uint64(0xC2B2AE35)) & M
        h ^= h >> np.uint64(16)
    return (h & np.uint64(0xFFFF)).astype(F) / F(65535.0)


def vnoise(p, cell, seed=0):
    """Smooth 3D value noise in [-1, 1]; cell = feature size in studs."""
    q = np.asarray(p, np.float64) / cell
    i = np.floor(q)
    f = q - i
    u = f * f * (3 - 2 * f)
    ix, iy, iz = i[:, 0].astype(np.int64), i[:, 1].astype(np.int64), i[:, 2].astype(np.int64)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2])
                out = out + w * _hash(ix + dx, iy + dy, iz + dz, seed)
    return (out * 2 - 1).astype(F)


def fbm(p, cell, octaves=4, seed=0):
    s, a, tot = 0, 1.0, 0
    for o in range(octaves):
        s = s + a * vnoise(p, cell / 2 ** o, seed + o * 17)
        tot += a
        a *= 0.5
    return (s / tot).astype(F)


def cellular(p, cell, seed=0):
    """Distance to the nearest jittered feature point (Worley F1), in cell units: pores, dust fibres."""
    q = np.asarray(p, np.float64) / cell
    i = np.floor(q).astype(np.int64)
    best = np.full(len(q), 9.0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + [dx, dy, dz]
                jx = _hash(c[:, 0], c[:, 1], c[:, 2], seed)
                jy = _hash(c[:, 0], c[:, 1], c[:, 2], seed + 7)
                jz = _hash(c[:, 0], c[:, 1], c[:, 2], seed + 13)
                d = np.sqrt(((c + np.stack([jx, jy, jz], 1) - q) ** 2).sum(1))
                best = np.minimum(best, d)
    return best.astype(F)
