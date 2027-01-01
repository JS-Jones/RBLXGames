"""Room toolkit (game 009, Mortimer's cottage living room). Owner: world-builder.

Adds to assets/common.py without changing it:
  * box(...) / merge(...): chunky rounded boxes (meshkit rbox) carrying a material id per face (mat = id * 1000 + piece)
  * bake_mat(name, part, res, paint, height): like common.bake, but paint(p, n, mat) / height(p, n, mat) also get the
    material id of each texel, so one node (one texture set) can hold many materials (stone, oak, brass, books...)
  * planar(name, v, f, uv, col, h, rough, ...): a node whose maps are authored directly as images (tiled wallpaper,
    the floorboard atlas); the normal map comes from an image height field in the mesh's exact tangent frame
  * wood(), paintwork(): shared procedural surfaces
  * render(...): the room renderer: several lights (a shadowed sun through the window, a shadowed soft key, point
    lights for the fire and lamps), wrapped UVs, emissive nodes, a warm room for reflections, bloom and depth of
    field (Roblox has Bloom and DepthOfField), filmic tone map and vignette.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import common as C  # noqa: E402
from common import K, sdf, V, F32, smoothstep, mix  # noqa: E402
from raster import rasterize  # noqa: E402

ROOM_OUT = os.path.join(C.OUT)


# ------------------------------------------------------------------ geometry
def rotm(rx=0.0, ry=0.0, rz=0.0):
    return C.rot((0, 1, 0), ry) @ C.rot((1, 0, 0), rx) @ C.rot((0, 0, 1), rz)


def box(c, h, mat, r=0.04, n=2, R=None):
    r = min(r, min(h) * 0.45)
    return K.rbox(np.asarray(c, float), np.asarray(h, float), r, n, mat=mat, rotm=R)


def setmat(part, mat):
    part.mat = np.full(len(part.f), mat, np.int32)
    return part


def merge(parts):
    return K.merge(parts)


def xform(part, R=None, t=(0, 0, 0)):
    R = np.eye(3) if R is None else np.asarray(R, float)
    q = K.Part(part.v @ R.T + np.asarray(t, float), part.f.copy(), part.mat.copy(), part.brush @ R.T,
               None if part.n is None else part.n @ R.T)
    return q


def organic(fn, lo, hi, res, budget, mat, smooth=3):
    p = C.organic(fn, lo, hi, res, budget, smooth)
    return setmat(p, mat)


def cyl_y(c, r, h, mat, seg=16, r_top=None, R=None):
    """A capped cylinder (or cone frustum) standing on c, crisp rims."""
    rt = r if r_top is None else r_top
    th = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    ring = lambda rr, y: np.stack([np.cos(th) * rr, np.full(seg, y), np.sin(th) * rr], 1)  # noqa: E731
    v = np.vstack([ring(r, 0), ring(rt, h), ring(r, 0), ring(rt, h), [[0, 0, 0], [0, h, 0]]])
    f = []
    for i in range(seg):
        j = (i + 1) % seg
        f += [(i, seg + i, j), (j, seg + i, seg + j)]
        f += [(4 * seg, 2 * seg + i, 2 * seg + j), (4 * seg + 1, 3 * seg + j, 3 * seg + i)]
    p = K.Part(v, np.array(f), mat)
    p = K.weld_split(p, 50)
    p = outward(p)
    return xform(p, R, c)


def outward(p):
    v, f = p.v, p.f
    vol = np.einsum("ij,ij->i", v[f[:, 0]], np.cross(v[f[:, 1]], v[f[:, 2]])).sum()
    if vol < 0:
        p.f = p.f[:, ::-1].copy()
    return p


# ------------------------------------------------------------------ bake with material ids
def _texels(part, res):
    P = np.zeros((len(part.f), 3, 3))
    P[:, :, :2] = part.uv[part.f] * res
    ids, bar, _ = rasterize(P, res, res)
    cov = np.flatnonzero(ids >= 0)
    t = ids[cov]
    b = bar[cov].astype(np.float64)[:, :, None]
    tri = part.f[t]
    pos = (part.v[tri] * b).sum(1)
    n = (part.n[tri] * b).sum(1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    tg = (part.tan[tri][:, :, :3] * b).sum(1)
    tg = tg - n * np.einsum("ij,ij->i", tg, n)[:, None]
    tg /= np.maximum(np.linalg.norm(tg, axis=1, keepdims=True), 1e-9)
    w = np.sign(part.tan[tri][:, 0, 3])
    w[w == 0] = 1
    return cov, pos, n, tg, w, t


def bake_mat(name, part, texres, paint, height=None, hscale=1.0, padding=6):
    p = K.unwrap(part, texres, padding)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, tg, w, t = _texels(p, texres)
    mat = p.mat[t]
    res = paint(pos, n, mat)
    col = np.clip(res["col"], 0, 1)
    rough = np.clip(np.broadcast_to(res.get("rough", 0.7), (len(pos),)), 0.02, 1)
    metal = np.clip(np.broadcast_to(res.get("metal", 0.0), (len(pos),)), 0, 1)
    nn = n
    if height is not None:
        h = 0.004
        g = np.zeros_like(pos)
        for i in range(3):
            e = np.zeros(3)
            e[i] = h
            g[:, i] = (height(pos + e, n, mat) - height(pos - e, n, mat)) / (2 * h)
        g *= hscale
        gt = g - n * np.einsum("ij,ij->i", g, n)[:, None]
        nn = n - gt
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    bt = np.cross(n, tg) * w[:, None]
    ts = np.stack([np.einsum("ij,ij->i", nn, tg), np.einsum("ij,ij->i", nn, bt), np.einsum("ij,ij->i", nn, n)], 1)
    ts = ts * 0.5 + 0.5
    mr = np.stack([np.zeros(len(pos)), rough, metal], 1)
    img = C.M.dilate(cov, np.concatenate([col, ts, mr], 1), texres)
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    nd = dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgb=u8(img[..., 0:3]), nrm=u8(img[..., 3:6]),
              mr=u8(img[..., 6:9]))
    print(f"  {name}: {len(p.f)} tris, tex {texres}", flush=True)
    return nd


def planar(name, v, f, uv, col, h, rough, metal=None, su=1.0, sv=1.0, hscale=1.0):
    """A flat mesh whose maps are images. uv is in texture units (may exceed 0..1: Roblox wraps). su / sv: studs per
    one uv unit along u / v. h: height image in studs (same size as col)."""
    v = np.asarray(v, float)
    f = np.asarray(f)
    n = K.vertex_normals(v, f)
    tan = K.tangents(v, f, n, uv)
    N = n[0]
    tg = tan[0, :3] - N * (tan[0, :3] @ N)
    tg /= np.linalg.norm(tg)
    bt = np.cross(N, tg) * np.sign(tan[0, 3])
    # world directions of +u and +v (texture rows go down = +v)
    tri = f[0]
    P0, P1, P2 = v[tri]
    U0, U1, U2 = uv[tri]
    dP = np.stack([P1 - P0, P2 - P0], 1)
    dU = np.stack([U1 - U0, U2 - U0], 1)
    Juv = dP @ np.linalg.inv(dU)               # columns: dP/du, dP/dv (world per uv unit)
    du_w, dv_w = Juv[:, 0], Juv[:, 1]
    H, Wd = h.shape
    gy, gx = np.gradient(h)                    # per pixel along rows (v) and columns (u)
    dh_du = gx * Wd                            # studs of height per uv unit
    dh_dv = gy * H
    # surface gradient = dh/du * grad(u) + dh/dv * grad(v); grad(u) = du_w / |du_w|^2 for orthogonal maps
    gu = du_w / (du_w @ du_w)
    gvv = dv_w / (dv_w @ dv_w)
    G = (dh_du[..., None] * gu + dh_dv[..., None] * gvv) * hscale
    G = G - (G @ N)[..., None] * N
    nn = N - G
    nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
    ts = np.stack([nn @ tg, nn @ bt, nn @ N], -1) * 0.5 + 0.5
    if metal is None:
        metal = np.zeros_like(rough)
    mr = np.stack([np.zeros_like(rough), rough, metal], -1)
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    nd = dict(name=name, v=v, f=f, n=n, tan=tan, uv=np.asarray(uv, float), rgb=u8(col), nrm=u8(ts), mr=u8(mr))
    print(f"  {name}: {len(f)} tris, tex {col.shape[1]}x{col.shape[0]}", flush=True)
    return nd


# ------------------------------------------------------------------ procedural surfaces
def f32(p):
    return np.ascontiguousarray(p, dtype=F32)


def fbm(p, cell, octaves=3, seed=0):
    return sdf.fbm(f32(p), cell, octaves, seed).astype(np.float64)


def vn(p, cell, seed=0):
    return sdf.vnoise(f32(p), cell, seed).astype(np.float64)


def hash1(i, s=0.0):
    return (np.sin(np.asarray(i, float) * 12.9898 + s * 78.233 + 4.1) * 43758.5453) % 1.0


def wood(p, axis, seed=0, ring=7.0):
    """Wood grain along `axis`. Returns (grain 0..1 dark lines, figure 0..1 slow variation)."""
    a = np.asarray(axis, float)
    a /= np.linalg.norm(a)
    b = np.cross(a, [0.3, 1, 0.2])
    b /= np.linalg.norm(b)
    c = np.cross(a, b)
    off = 3.0 + hash1(seed) * 4
    pa, pb, pc = p @ a, p @ b + off, p @ c + off * 0.6
    warp = fbm(np.stack([pa * 0.15, pb * 0.5, pc * 0.5], 1), 1.0, 3, seed) * 2.2
    r = np.hypot(pb, pc) * ring + warp + vn(np.stack([pa * 0.4, pb, pc], 1), 1.0, seed + 3) * 0.8
    fr = r % 1.0
    grain = smoothstep(0.55, 0.95, fr) * (1 - smoothstep(0.95, 1.0, fr))
    fine = vn(np.stack([pa * 0.6, pb * 40, pc * 40], 1), 1.0, seed + 7)
    figure = fbm(np.stack([pa * 0.08, pb * 0.6, pc * 0.6], 1), 1.0, 3, seed + 11)
    return np.clip(grain * 0.8 + fine * 0.25, 0, 1), figure


def warm_light(x):
    return x


# ------------------------------------------------------------------ renderer
def _sample(img, uv, wrap=True):
    h, w = img.shape[:2]
    if wrap:
        x = (uv[:, 0] * w - 0.5) % w
        y = (uv[:, 1] * h - 0.5) % h
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = (x - x0)[:, None], (y - y0)[:, None]
        x1, y1 = (x0 + 1) % w, (y0 + 1) % h
    else:
        x = np.clip(uv[:, 0] * w - 0.5, 0, w - 1.001)
        y = np.clip(uv[:, 1] * h - 0.5, 0, h - 1.001)
        x0, y0 = x.astype(int), y.astype(int)
        fx, fy = (x - x0)[:, None], (y - y0)[:, None]
        x1, y1 = np.minimum(x0 + 1, w - 1), np.minimum(y0 + 1, h - 1)
    a = img[y0, x0] * (1 - fx) + img[y0, x1] * fx
    b = img[y1, x0] * (1 - fx) + img[y1, x1] * fx
    return a * (1 - fy) + b * fy


def env(d):
    """A warm, dim cottage for reflections: cream-sage walls, a golden window on the left, dark floor."""
    y = d[:, 1:2]
    wall = np.array([0.16, 0.15, 0.11]) + np.array([0.05, 0.05, 0.04]) * np.clip(y, 0, 1)
    floor = np.array([0.10, 0.06, 0.035])
    c = np.where(y > 0, wall, floor)
    win = np.exp(-((y[:, 0] - 0.3) / 0.25) ** 2) * np.clip(-d[:, 0], 0, 1) ** 3
    fire = np.exp(-((y[:, 0] + 0.1) / 0.2) ** 2) * np.clip(d[:, 0], 0, 1) ** 4
    return c + win[:, None] * np.array([2.0, 1.4, 0.75]) + fire[:, None] * np.array([1.2, 0.5, 0.15])


class ShadowMap:
    def __init__(self, nodes, toward, center, ext, res=2048, bias=0.03, soft=2):
        k = np.asarray(toward, float)
        self.k = k / np.linalg.norm(k)
        lr = np.cross(self.k, [0, 0, 1.0]) if abs(self.k[2]) < 0.9 else np.cross(self.k, [1.0, 0, 0])
        self.lr = lr / np.linalg.norm(lr)
        self.lu = np.cross(self.lr, self.k)
        self.c = np.asarray(center, float)
        self.ext, self.res, self.bias, self.soft = ext, res, bias, soft
        tris = [self.proj(nd["v"])[nd["f"]] for nd in nodes]
        _, _, zb = rasterize(np.concatenate(tris), res, res)
        self.zb = zb.reshape(res, res)

    def proj(self, v):
        c = v - self.c
        R = self.res
        return np.stack([(c @ self.lr / self.ext * 0.5 + 0.5) * R, (0.5 - c @ self.lu / self.ext * 0.5) * R,
                         -(c @ self.k)], 1)

    def lit(self, P):
        sp = self.proj(P)
        sx, sy = sp[:, 0].astype(int), sp[:, 1].astype(int)
        R = self.res
        out = np.zeros(len(P))
        k = 0
        s = self.soft
        for dx in (-2, -1, 0, 1, 2):
            for dy in (-2, -1, 0, 1, 2):
                out += sp[:, 2] - self.bias <= self.zb[np.clip(sy + dy * s, 0, R - 1), np.clip(sx + dx * s, 0, R - 1)]
                k += 1
        inside = (sx >= 0) & (sx < R) & (sy >= 0) & (sy < R)
        return np.where(inside, out / k, 1.0)


def render(nodes, eye, tgt, W_=1600, H_=900, fov=34, lights=(), hemi=((0.10, 0.11, 0.13), (0.10, 0.06, 0.035)),
           ss=2, exposure=1.0, vignette=0.4, dof=None, bloom=0.18, bg=(0.05, 0.04, 0.03), env_fn=env, grade=None, near=0.1):
    """lights: dicts
         {"kind": "dir", "toward": vec, "col": rgb, "shadow": ShadowMap or None}
         {"kind": "point", "pos": vec, "col": rgb, "range": r, "shadow": None}
       node keys used: v n tan w f uv col nrm mr emissive sheen, optional render=False (shadow-only), wrap.
       dof: (focus_depth, strength_px_per_unit, max_px)."""
    W_, H_ = W_ * ss, H_ * ss
    e, f, r, u = C.look(eye, tgt)
    fl = 0.5 * H_ / np.tan(np.radians(fov) / 2)
    vis = [nd for nd in nodes if nd.get("render", True)]

    def proj(v):
        d = v - e
        zc = d @ f
        return np.stack([W_ / 2 + fl * (d @ r) / zc, H_ / 2 - fl * (d @ u) / zc, zc], 1)

    P, owner, base = [], [], []
    for i, nd in enumerate(vis):
        pp = proj(nd["v"])[nd["f"]]
        pp[(pp[:, :, 2] < near).any(1)] = np.nan   # no clipping: triangles crossing the near plane are dropped
        P.append(pp)
        owner.append(np.full(len(nd["f"]), i))
        base.append(np.arange(len(nd["f"])))
    ids, bar, zbuf = rasterize(np.concatenate(P), W_, H_)
    owner, base = np.concatenate(owner), np.concatenate(base)
    out = np.zeros((W_ * H_, 3))
    pix = np.flatnonzero(ids >= 0)
    oi = owner[ids[pix]]
    ti = base[ids[pix]]
    sky_c, gnd_c = np.asarray(hemi[0]), np.asarray(hemi[1])
    for i in np.unique(oi):
        nd = vis[i]
        sel = oi == i
        px = pix[sel]
        tri = nd["f"][ti[sel]]
        b = bar[px][:, :, None].astype(float)
        Pp = (nd["v"][tri] * b).sum(1)
        N = (nd["n"][tri] * b).sum(1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        Tg = (nd["tan"][tri] * b).sum(1)
        Tg = Tg - N * np.einsum("ij,ij->i", Tg, N)[:, None]
        Tg /= np.maximum(np.linalg.norm(Tg, axis=1, keepdims=True), 1e-9)
        wv = nd["w"][tri[:, 0]]
        Bt = np.cross(N, Tg) * wv[:, None]
        uv = (nd["uv"][tri] * b).sum(1)
        wrap = nd.get("wrap", False)
        tn = _sample(nd["nrm"], uv, wrap)
        Nm = Tg * tn[:, 0:1] + Bt * tn[:, 1:2] + N * tn[:, 2:3]
        Nm /= np.maximum(np.linalg.norm(Nm, axis=1, keepdims=True), 1e-9)
        Vv = e - Pp
        Vv /= np.linalg.norm(Vv, axis=1, keepdims=True)
        flip = np.einsum("ij,ij->i", N, Vv) < 0
        Nm[flip] *= -1
        alb = np.clip(_sample(nd["col"], uv, wrap), 0, 1) ** 2.2
        if nd.get("emissive", 0):
            out[px] = alb * nd["emissive"]
            continue
        mr = _sample(nd["mr"], uv, wrap)
        rough = np.clip(mr[:, 1], 0.05, 1)
        metal = mr[:, 2]
        NV = np.clip(np.einsum("ij,ij->i", Nm, Vv), 1e-3, 1)
        F0 = 0.04 * (1 - metal)[:, None] + alb * metal[:, None]
        Fr = F0 + (1 - F0) * ((1 - NV) ** 5)[:, None]
        a2 = rough ** 4
        diff = (sky_c * (Nm[:, 1:2] * 0.5 + 0.5) + gnd_c * (0.5 - Nm[:, 1:2] * 0.5))
        spec = np.zeros_like(diff)
        for L in lights:
            if L["kind"] == "dir":
                k = np.asarray(L["toward"], float)
                k = k / np.linalg.norm(k)
                Ld = np.broadcast_to(k, Pp.shape)
                att = np.ones(len(Pp))
            else:
                d = np.asarray(L["pos"], float) - Pp
                dist = np.linalg.norm(d, axis=1)
                Ld = d / dist[:, None]
                att = np.clip(1 - (dist / L["range"]) ** 2, 0, 1) ** 2
            sh = L["shadow"].lit(Pp) if L.get("shadow") is not None else 1.0
            NL = np.einsum("ij,ij->i", Nm, Ld)
            wrapk = L.get("wrap", 0.3)
            dif = np.clip((NL + wrapk) / (1 + wrapk), 0, 1) ** 1.3
            sss = np.clip(1 - np.abs(NL) * 3, 0, 1) * 0.1
            Lc = np.asarray(L["col"], float)
            diff = diff + ((dif * sh + sss) * att)[:, None] * Lc
            Hh = Ld + Vv
            Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
            NH = np.clip(np.einsum("ij,ij->i", Nm, Hh), 0, 1)
            D = a2 / (np.pi * (NH * NH * (a2 - 1) + 1) ** 2)
            spec = spec + (D * np.clip(NL, 0, 1) / (4 * np.maximum(NV, 0.2)) * 0.25 * sh * att)[:, None] * Lc
        sheen = nd.get("sheen", 0.0)
        rimc = ((1 - NV) ** 3 * sheen)[:, None] * np.array([0.35, 0.3, 0.25])
        Rr = 2 * NV[:, None] * Nm - Vv
        envc = env_fn(Rr)
        envc = envc + (np.array([0.10, 0.09, 0.07]) - envc) * (rough ** 0.6)[:, None]
        col = (alb * (1 - metal)[:, None] * (diff + rimc) + np.minimum(spec * Fr * 1.5, 6.0) + Fr * envc * (0.3 + 0.7 * metal)[:, None])
        out[px] = col
    hit = ids >= 0
    out[~hit] = np.asarray(bg, float) ** 2.2
    img = np.nan_to_num(out.reshape(H_, W_, 3) * exposure)
    depth = np.where(hit, zbuf, 1e4).reshape(H_, W_)
    if dof is not None:
        fz, k, mx = dof
        coc = np.clip(np.abs(depth - fz) / depth * k * ss, 0, mx * ss)
        levels = [0, 1.5, 3, 6, 10, 16]
        levels = [s * ss for s in levels if s * ss <= mx * ss + 1e-6] or [0]
        blurred = [img if s == 0 else np.stack([ndimage.gaussian_filter(img[..., c], s * 0.6) for c in range(3)], -1)
                   for s in levels]
        res = np.zeros_like(img)
        lv = np.asarray(levels)
        idx = np.clip(np.searchsorted(lv, coc) - 1, 0, len(lv) - 2) if len(lv) > 1 else np.zeros_like(coc, int)
        if len(lv) > 1:
            t = np.clip((coc - lv[idx]) / (lv[idx + 1] - lv[idx]), 0, 1)
            for j in range(len(lv) - 1):
                m = idx == j
                res[m] = blurred[j][m] * (1 - t[m, None]) + blurred[j + 1][m] * t[m, None]
            img = res
    if bloom:
        br = np.clip(img - 1.2, 0, None)
        small = np.asarray(Image.fromarray(np.zeros((1, 1), np.uint8)))  # noqa: F841
        bl = np.stack([ndimage.gaussian_filter(br[..., c], H_ / 40) for c in range(3)], -1)
        bl2 = np.stack([ndimage.gaussian_filter(br[..., c], H_ / 12) for c in range(3)], -1)
        img = img + (bl * 0.6 + bl2 * 0.8) * bloom * 4
    if vignette:
        X, Y = np.meshgrid(np.linspace(-1, 1, W_), np.linspace(-1, 1, H_))
        img = img * (1 - vignette * np.clip((X * X * 0.6 + Y * Y * 0.9) - 0.2, 0, 1.5))[:, :, None]
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)
    img = np.clip(img, 0, 1) ** (1 / 2.2)
    if grade is not None:
        img = grade(img)
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    if ss > 1:
        im = im.resize((W_ // ss, H_ // ss), Image.LANCZOS)
    return im
