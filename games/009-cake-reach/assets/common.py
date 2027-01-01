"""Shared mesh helpers for game 009 (Walrus Wants Cake). Owner: world-builder.

Reuses the proven pipeline by path (never copied): game 003's meshkit / sdf / raster (SDF -> marching cubes ->
decimate -> xatlas UVs), game 006's meshlib texel bake helpers and scripts/mesh_glb.py (GLB with PBR maps), plus
game 008's hs.py (lathe / loft / grid_surface) for crisp hard surfaces.

What 009 adds:
  * T: Theme colours parsed from src/shared/Theme.luau (`Name = rgb(r, g, b)` lines), 0..1 floats.
  * bake(name, part, texres, paint, height=None, hscale=1): one MeshPart node with THREE maps:
        colour (RGB), tangent-space normal (OpenGL green-up, glTF convention) baked from a procedural height field
        (thumbprints, scrapes, bristle dimples, knit stitches) and metallic-roughness (G = rough, B = metal).
        paint(p, n) -> dict(col=(n,3), rough=(n,), metal=(n,) optional)
  * organic(fn, lo, hi, res, budget, smooth): SDF -> smoothed, decimated meshkit Part.
  * render(): preview renderer that uses all three maps: warm low key from camera-left (style guide), cool dusk
    fill, warm floor bounce, a cool rim, soft PCF shadows, GGX specular and an environment reflection, ACES.
  * export(nodes, pack, extra): GLB in the rot180 convention (X and Z negated, lands as authored in Roblox).
Frame: Roblox (+Y up, front = -Z, studs). Origin = the seat (tub) centre on the floor.
"""
import io
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, ".."))
ROOT = os.path.abspath(os.path.join(GAME, "..", ".."))
OUT = os.path.join(HERE, "out")
REN = os.path.join(GAME, "reviews", "renders")
sys.path.insert(0, os.path.join(ROOT, "games", "006-coo-and-carry", "assets"))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import meshlib as M  # noqa: E402  (006: wraps 003 meshkit / sdf / raster)
from meshlib import K, sdf  # noqa: E402
from raster import rasterize  # noqa: E402
from mesh_glb import Mesh, write_glb  # noqa: E402

sys.path.append(os.path.join(ROOT, "games", "008-fork-duel", "assets"))  # hs.py (it imports `common` = this file)

os.makedirs(OUT, exist_ok=True)
os.makedirs(REN, exist_ok=True)
F32 = np.float32


def _theme():
    src = open(os.path.join(GAME, "src", "shared", "Theme.luau")).read()
    out = {}
    for k, r, g, b in re.findall(r"(\w+)\s*=\s*rgb\((\d+),\s*(\d+),\s*(\d+)\)", src):
        out.setdefault(k, np.array([int(r), int(g), int(b)], np.float64) / 255)
    return out


T = _theme()


def rgb(*c):
    return np.array(c, np.float64) / 255


def V(*a):
    return np.array(a, np.float64)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, np.float64)
    if t.ndim == 1:
        t = t[:, None]
    return a * (1 - t) + b * t


def ao(fn, p, n, steps=(0.06, 0.16, 0.36)):
    acc = np.zeros(len(p))
    base = fn(p.astype(F32))
    for i, d in enumerate(steps):
        v = fn((p + n * d).astype(F32)) - base
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.5, 0, 1)


def rot(axis, deg):
    return np.asarray(sdf.rot(axis, deg), np.float64)


# ------------------------------------------------------------------ geometry
def organic(fn, lo, hi, res, budget, smooth=4):
    v, f = K.from_sdf(fn, lo, hi, res, 0)
    v, f = K.clean_organic(v, f, budget, smooth=smooth)
    p = K.Part(v, f, 0, (0, 1, 0))
    p.n = K.vertex_normals(p.v, p.f)
    return p


# ------------------------------------------------------------------ bake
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
    return cov, pos, n, tg, w


def grad3(fn, p, h=0.004):
    g = np.zeros_like(p)
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        g[:, i] = (fn(p + e) - fn(p - e)) / (2 * h)
    return g


def bake(name, part, texres, paint, height=None, hscale=1.0, padding=6, nres=None):
    p = K.unwrap(part, texres, padding)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, tg, w = _texels(p, texres)
    res = paint(pos, n)
    col = np.clip(res["col"], 0, 1)
    rough = np.clip(np.broadcast_to(res.get("rough", 0.7), (len(pos),)), 0.02, 1)
    metal = np.clip(np.broadcast_to(res.get("metal", 0.0), (len(pos),)), 0, 1)
    if height is not None:
        g = grad3(height, pos) * hscale
        gt = g - n * np.einsum("ij,ij->i", g, n)[:, None]
        nn = n - gt
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    else:
        nn = n
    bt = np.cross(n, tg) * w[:, None]
    ts = np.stack([np.einsum("ij,ij->i", nn, tg), np.einsum("ij,ij->i", nn, bt), np.einsum("ij,ij->i", nn, n)], 1)
    ts = ts * 0.5 + 0.5
    mr = np.stack([np.zeros(len(pos)), rough, metal], 1)
    img = M.dilate(cov, np.concatenate([col, ts, mr], 1), texres)
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    nd = dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgb=u8(img[..., 0:3]), nrm=u8(img[..., 3:6]),
              mr=u8(img[..., 6:9]))
    print(f"  {name}: {len(p.f)} tris, tex {texres}", flush=True)
    return nd


def png(a):
    b = io.BytesIO()
    Image.fromarray(np.ascontiguousarray(a)).save(b, "PNG", optimize=True)
    return b.getvalue()


def _shrink(a, res):
    if res is None or a.shape[0] <= res:
        return a
    return np.asarray(Image.fromarray(a).resize((res, res), Image.LANCZOS))


def export(nodes, pack, extra=None, map_res=None):
    """map_res: {name: px} caps the normal / MR maps (style guide: 512 for the body detail maps)."""
    parts = []
    for nd in nodes:
        v, n = nd["v"].copy(), nd["n"].copy()
        v[:, [0, 2]] *= -1
        n[:, [0, 2]] *= -1
        m = Mesh(v, nd["f"].copy(), uv=nd["uv"], png=png(nd["rgb"]))
        m.nrm = n
        t = nd["tan"].copy()
        t[:, [0, 2]] *= -1
        m.tan = t
        cap = (map_res or {}).get(nd["name"])
        m.normal_png = png(_shrink(nd["nrm"], cap))
        m.mr_png = png(_shrink(nd["mr"], cap))
        parts.append((nd["name"], m))
    path = os.path.join(OUT, f"{pack}.glb")
    tris = write_glb(path, parts)
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = {"centre": ((lo + hi) / 2).round(4).tolist(), "size": (hi - lo).round(4).tolist(),
                            "tris": int(len(nd["f"]))}
    data = {"pack": pack, "tris": tris, "nodes": info}
    if extra:
        data["extra"] = extra
    with open(os.path.join(OUT, f"{pack}.json"), "w") as fh:
        json.dump(data, fh, indent=1)
    print(f"{pack}: {len(nodes)} nodes, {tris} tris -> {path} ({os.path.getsize(path) // 1024} KB)")
    return tris


# ------------------------------------------------------------------ instances for the renderer
def inst(nd, Mx=None, tint=None, name=None, emissive=0.0, sheen=0.0, alpha_col=None):
    """A placed node. Mx = (R 3x3, t 3) world transform."""
    R, t = (np.eye(3), np.zeros(3)) if Mx is None else Mx
    col = nd["rgb"].astype(np.float32) / 255
    if tint is not None:
        col = col * np.asarray(tint, np.float32)
    return dict(name=name or nd["name"], v=nd["v"] @ R.T + t, n=nd["n"] @ R.T, tan=nd["tan"][:, :3] @ R.T,
                w=np.sign(nd["tan"][:, 3]), f=nd["f"], uv=nd["uv"], col=col,
                nrm=nd["nrm"].astype(np.float32) / 255 * 2 - 1, mr=nd["mr"].astype(np.float32) / 255,
                emissive=emissive, sheen=sheen)


def flat(name, v, f, color, rough=0.8, emissive=0.0):
    v = np.asarray(v, np.float64)
    f = np.asarray(f)
    n = K.vertex_normals(v, f)
    tan = np.cross(n, [0.0, 1.0, 0.01])
    tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
    return dict(name=name, v=v, n=n, tan=tan, w=np.ones(len(v)), f=f, uv=np.zeros((len(v), 2)) + 0.5,
                col=np.tile(np.asarray(color, np.float32), (2, 2, 1)), nrm=np.tile(F32([0, 0, 1]), (2, 2, 1)),
                mr=np.tile(F32([0, rough, 0]), (2, 2, 1)), emissive=emissive, sheen=0.0)


def quad_grid(name, corner, du, dv, n, color, **kw):
    corner, du, dv = (np.asarray(x, np.float64) for x in (corner, du, dv))
    i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1), indexing="ij")
    v = corner + i.reshape(-1, 1) / n * du + j.reshape(-1, 1) / n * dv
    f = []
    for a in range(n):
        for b in range(n):
            p, q, r, s = a * (n + 1) + b, (a + 1) * (n + 1) + b, a * (n + 1) + b + 1, (a + 1) * (n + 1) + b + 1
            f += [(p, r, q), (q, r, s)]
    return flat(name, v, f, color, **kw)


# ------------------------------------------------------------------ renderer
def look(eye, tgt):
    e = np.asarray(eye, float)
    f = np.asarray(tgt, float) - e
    f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0])
    r /= np.linalg.norm(r)
    return e, f, r, np.cross(r, f)


def _sample(img, uv):
    h, w = img.shape[:2]
    x = np.clip(uv[:, 0] * w - 0.5, 0, w - 1.001)
    y = np.clip(uv[:, 1] * h - 0.5, 0, h - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    x1, y1 = np.minimum(x0 + 1, w - 1), np.minimum(y0 + 1, h - 1)
    a = img[y0, x0] * (1 - fx) + img[y0, x1] * fx
    b = img[y1, x0] * (1 - fx) + img[y1, x1] * fx
    return a * (1 - fy) + b * fy


def env(d):
    """Dusk lighthouse room for reflections: dark teal walls, a warm low window band on the key side, terracotta
    floor, a cool porthole glow."""
    y = d[:, 1:2]
    wall = np.array([0.05, 0.12, 0.13]) + np.array([0.06, 0.08, 0.1]) * np.clip(y, 0, 1)
    floor = np.array([0.16, 0.07, 0.04])
    c = np.where(y > 0, wall, floor)
    win = np.exp(-((y[:, 0] - 0.25) / 0.2) ** 2) * np.clip(-d[:, 0] * 0.8 + 0.1, 0, 1) ** 2
    return c + win[:, None] * np.array([2.4, 1.7, 1.0])


def render(nodes, eye, tgt, W_=1200, H_=900, fov=34, key=None, ss=2, bg=None, shadow_center=None, shadow_ext=10.0,
           exposure=1.0, sun=(2.45, 1.95, 1.45), fill=1.0, rim=0.6, vignette=0.35, silhouette=False):
    """key: direction TOWARD the sun. Default = low warm light from camera-left (style guide)."""
    W_, H_ = W_ * ss, H_ * ss
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H_ / np.tan(np.radians(fov) / 2)
    if key is None:
        key = -r * 0.78 + u * 0.42 - f * 0.35
    key = np.asarray(key, float)
    key /= np.linalg.norm(key)
    rimd = r * 0.7 + u * 0.35 + f * 0.6
    rimd /= np.linalg.norm(rimd)

    def proj(v):
        d = v - e
        zc = d @ f
        return np.stack([W_ / 2 + fl * (d @ r) / zc, H_ / 2 - fl * (d @ u) / zc, zc], 1)

    P, owner, base = [], [], []
    for i, nd in enumerate(nodes):
        pp = proj(nd["v"])[nd["f"]]
        pp[(pp[:, :, 2] < 0.1).any(1)] = np.nan
        P.append(pp)
        owner.append(np.full(len(nd["f"]), i))
        base.append(np.arange(len(nd["f"])))
    ids, bar, _ = rasterize(np.concatenate(P), W_, H_)
    if silhouette:
        m = (ids >= 0).reshape(H_, W_)
        im = Image.fromarray(np.where(m, 0, 255).astype(np.uint8))
        return im.resize((W_ // ss, H_ // ss), Image.LANCZOS) if ss > 1 else im

    SM = 2048
    lr = np.cross(key, [0, 0, 1.0])
    lr /= np.linalg.norm(lr)
    lu = np.cross(lr, key)
    sc = np.asarray(tgt if shadow_center is None else shadow_center, float)

    def lproj(v):
        c = v - sc
        return np.stack([(c @ lr / shadow_ext * 0.5 + 0.5) * SM, (0.5 - c @ lu / shadow_ext * 0.5) * SM, -(c @ key)], 1)

    _, _, szb = rasterize(np.concatenate([lproj(nd["v"])[nd["f"]] for nd in nodes if nd.get("shadow", True)]), SM, SM)
    szb = szb.reshape(SM, SM)

    owner, base = np.concatenate(owner), np.concatenate(base)
    out = np.zeros((W_ * H_, 3))
    pix = np.flatnonzero(ids >= 0)
    oi = owner[ids[pix]]
    ti = base[ids[pix]]
    Lc = np.asarray(sun, float)
    for i in np.unique(oi):
        nd = nodes[i]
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
        tn = _sample(nd["nrm"], uv)
        Nm = Tg * tn[:, 0:1] + Bt * tn[:, 1:2] + N * tn[:, 2:3]
        Nm /= np.maximum(np.linalg.norm(Nm, axis=1, keepdims=True), 1e-9)
        Vv = e - Pp
        Vv /= np.linalg.norm(Vv, axis=1, keepdims=True)
        flip = np.einsum("ij,ij->i", N, Vv) < 0
        Nm[flip] *= -1
        alb = np.clip(_sample(nd["col"], uv), 0, 1) ** 2.2
        if nd.get("emissive", 0):
            out[px] = alb * nd["emissive"]
            continue
        mr = _sample(nd["mr"], uv)
        rough = np.clip(mr[:, 1], 0.05, 1)
        metal = mr[:, 2]
        sp = lproj(Pp)
        sx = sp[:, 0].astype(int)
        sy = sp[:, 1].astype(int)
        sh = np.zeros(len(Pp))
        k = 0
        for dx in (-2, -1, 0, 1, 2):
            for dy in (-2, -1, 0, 1, 2):
                sh += (sp[:, 2] - 0.03 <= szb[np.clip(sy + dy * 2, 0, SM - 1), np.clip(sx + dx * 2, 0, SM - 1)])
                k += 1
        sh /= k
        NL = np.einsum("ij,j->i", Nm, key)
        wrap = 0.35
        dif = np.clip((NL + wrap) / (1 + wrap), 0, 1) ** 1.4
        # clay subsurface tint in the terminator
        sss = np.clip(1 - np.abs(NL) * 3, 0, 1) * 0.12
        hemi = (np.array([0.20, 0.27, 0.36]) * (Nm[:, 1:2] * 0.5 + 0.5) +
                np.array([0.20, 0.11, 0.07]) * (0.5 - Nm[:, 1:2] * 0.5)) * fill
        NV = np.clip(np.einsum("ij,ij->i", Nm, Vv), 1e-3, 1)
        rimt = (1 - NV) ** 3 * np.clip(np.einsum("ij,j->i", Nm, rimd) + 0.3, 0, 1) * rim
        sheen = nd.get("sheen", 0.0)
        rimc = np.array([0.55, 0.7, 1.0]) * (rimt * (1 + sheen * 2.5))[:, None]
        Hh = key + Vv
        Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
        a2 = rough ** 4
        NH = np.clip(np.einsum("ij,ij->i", Nm, Hh), 0, 1)
        D = a2 / (np.pi * (NH * NH * (a2 - 1) + 1) ** 2)
        F0 = 0.04 * (1 - metal)[:, None] + alb * metal[:, None]
        Fr = F0 + (1 - F0) * ((1 - NV) ** 5)[:, None]
        spec = Fr * (D * np.clip(NL, 0, 1) / (4 * NV + 1e-3))[:, None] * 0.3
        Rr = 2 * NV[:, None] * Nm - Vv
        envc = env(Rr)
        envc = envc + (np.array([0.12, 0.13, 0.14]) - envc) * (rough ** 0.6)[:, None]
        diff = (dif * sh)[:, None] * Lc + hemi + sss[:, None] * Lc * np.array([1.0, 0.4, 0.3])
        col = (alb * (1 - metal)[:, None] * diff + alb * rimc * 0.5 + spec * Lc * sh[:, None]
               + Fr * envc * (0.35 + 0.65 * metal)[:, None])
        out[px] = col
    hit = ids >= 0
    yy = np.repeat(np.linspace(0, 1, H_), W_)
    bgc = np.array([0.10, 0.22, 0.24]) if bg is None else np.asarray(bg, float)
    back = ((1 - yy)[:, None] * bgc * 1.25 + yy[:, None] * bgc * 0.7) ** 2.2
    out[~hit] = back[~hit]
    img = out.reshape(H_, W_, 3) * exposure
    if vignette:
        X, Y = np.meshgrid(np.linspace(-1, 1, W_), np.linspace(-1, 1, H_))
        img = img * (1 - vignette * np.clip((X * X * 0.7 + Y * Y) - 0.25, 0, 1.5))[:, :, None]
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)
    im = Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
    if ss > 1:
        im = im.resize((W_ // ss, H_ // ss), Image.LANCZOS)
    return im


def label(im, text, size=None, pos=(14, 10)):
    d = ImageDraw.Draw(im)
    try:
        fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size or max(14, im.size[1] // 28))
    except OSError:
        fnt = None
    d.text(pos, text, fill=(244, 234, 212), font=fnt, stroke_width=2, stroke_fill=(28, 26, 32))
    return im


def sheet(tiles, cols, path):
    w, h = tiles[0].size
    rows = (len(tiles) + cols - 1) // cols
    out = Image.new("RGB", (w * cols, h * rows), (28, 26, 32))
    for i, t in enumerate(tiles):
        out.paste(t, ((i % cols) * w, (i // cols) * h))
    out.save(path)
    return out


# ------------------------------------------------------------------ high-detail bake (added for the low-poly pass)
def bake_hi(name, part, texres, paint, fn, height=None, hscale=1.0, padding=6, reach=0.12):
    """Like bake(), for a decimated mesh: every texel is projected onto the full-resolution SDF `fn` (up to `reach`
    studs away), paint and height are evaluated there, and the normal map carries fn's own gradient. So the creases,
    folds and lumps that decimation flattens come back in the normal map (bake the detail, keep the triangles low)."""
    p = K.unwrap(part, texres, padding)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, tg, w = _texels(p, texres)
    f64 = lambda x: np.asarray(fn(np.asarray(x, F32)), np.float64)  # noqa: E731
    q = pos.copy()
    for _ in range(4):
        g = grad3(f64, q, 0.005)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        q = q - g * f64(q)[:, None]
    far = np.linalg.norm(q - pos, axis=1) > reach
    q[far] = pos[far]
    hn = grad3(f64, q, 0.005)
    hn /= np.maximum(np.linalg.norm(hn, axis=1, keepdims=True), 1e-9)
    bad = far | (np.einsum("ij,ij->i", hn, n) < 0.25)
    hn[bad] = n[bad]
    res = paint(q, hn)
    col = np.clip(res["col"], 0, 1)
    rough = np.clip(np.broadcast_to(res.get("rough", 0.7), (len(q),)), 0.02, 1)
    metal = np.clip(np.broadcast_to(res.get("metal", 0.0), (len(q),)), 0, 1)
    nn = hn
    if height is not None:
        g = grad3(height, q) * hscale
        gt = g - hn * np.einsum("ij,ij->i", g, hn)[:, None]
        nn = hn - gt
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    bt = np.cross(n, tg) * w[:, None]
    ts = np.stack([np.einsum("ij,ij->i", nn, tg), np.einsum("ij,ij->i", nn, bt), np.einsum("ij,ij->i", nn, n)], 1)
    ts[:, 2] = np.maximum(ts[:, 2], 0.05)
    ts /= np.linalg.norm(ts, axis=1, keepdims=True)
    ts = ts * 0.5 + 0.5
    mr = np.stack([np.zeros(len(q)), rough, metal], 1)
    img = M.dilate(cov, np.concatenate([col, ts, mr], 1), texres)
    u8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    nd = dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgb=u8(img[..., 0:3]), nrm=u8(img[..., 3:6]),
              mr=u8(img[..., 6:9]))
    print(f"  {name}: {len(p.f)} tris, tex {texres} (hi bake)", flush=True)
    return nd
