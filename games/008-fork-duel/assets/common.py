"""Shared mesh helpers for game 008 (Fork Duel). Owner: world-builder.

Reuses the proven pipeline by path (never copied): game 006's wb kit (SDF -> marching cubes -> decimate -> xatlas UVs
-> baked RGBA PNG, rot180 GLB export) and game 003's meshkit / sdf / raster, plus scripts/mesh_glb.py.

What 008 adds:
  * T: Theme colours parsed from src/shared/Theme.luau (`Name = rgb(r, g, b)` lines), 0..1 floats.
  * node(name, fn, lo, hi, res, budget, texres, paint, metal=0, rough=0.7): a baked node; metal/rough > 0 export a
    metallicRoughness map, so Roblox makes a SurfaceAppearance (real reflections) for that node (003's probe).
  * tinted(paint): RGBA paint whose alpha lets MeshPart.Color show through (recolourable accents).
  * export(nodes, pack): GLB (rot180, lands as authored) + <pack>.json bounding boxes.
  * render(): a PBR-ish preview (003's renderer idea): baked colour, metal/rough per node, a bright cafe
    environment for reflections, a key light with a shadow map, ACES tone map.
Frame: Roblox (+Y up, front = -Z, studs).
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
sys.path.insert(0, os.path.join(ROOT, "games", "006-coo-and-carry", "assets", "wb"))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import kit as W  # noqa: E402
from kit import M, K, sdf  # noqa: E402
from raster import rasterize  # noqa: E402
from mesh_glb import Mesh, write_glb  # noqa: E402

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


def ao(fn, p, n, steps=(0.04, 0.1, 0.22)):
    return W.M_ao(fn, p, n, steps)


# ------------------------------------------------------------------ nodes
def node(name, fn, lo, hi, res, budget, texres, paint, metal=0.0, rough=0.7, smooth=3, padding=6):
    part = M.organic(fn, lo, hi, res, budget, 0, smooth=smooth)
    nd = W.build_node(name, part, texres, paint, padding)
    nd["metal"], nd["rough"] = metal, rough
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    return nd


def part_node(name, part, texres, paint, metal=0.0, rough=0.7, padding=6):
    if part.n is None:
        part.n = K.vertex_normals(part.v, part.f)
    nd = W.build_node(name, part, texres, paint, padding)
    nd["metal"], nd["rough"] = metal, rough
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    return nd


def tinted(shade):
    """shade(p, n, m) -> k (n,) (1 = MeshPart.Color, < 1 darker, > 1 lighter) or (k, over_rgb, over_a). Default colour
    under the alpha is `default` (white works: previews pass the tint)."""
    def paint(p, n, mat):
        res = shade(p, n, mat)
        k, over, oa = (res + (None, None))[:3] if isinstance(res, tuple) else (res, None, None)
        k = np.asarray(k, np.float64)
        dark = k < 1
        col = np.where(dark[:, None], 0.0, 1.0) * np.ones((len(p), 3))
        alpha = np.where(dark, 1 - k, (k - 1) * 0.6)
        if over is not None:
            col = col * (1 - oa[:, None]) + over * oa[:, None]
            alpha = alpha + oa * (1 - alpha)
        col = np.where(alpha[:, None] > 1e-3, col, 1.0)
        return np.clip(col, 0, 1), np.clip(alpha, 0, 1)
    return paint


def solid(color, fn=None, ao_strength=0.45, top=0.06, extra=None):
    color = np.asarray(color, np.float64)

    def paint(p, n, mat):
        c = np.tile(color, (len(p), 1)) if extra is None else extra(p, n)
        if fn is not None:
            c = c * (1 - (1 - ao(fn, p, n)) * ao_strength)[:, None]
        c = c * (1 - top + top * 2 * np.clip(n[:, 1] * 0.5 + 0.5, 0, 1))[:, None]
        return np.clip(c, 0, 1), np.ones(len(p))
    return paint


def png(a):
    b = io.BytesIO()
    Image.fromarray(a).save(b, "PNG", optimize=True)
    return b.getvalue()


def export(nodes, pack, extra=None):
    parts = []
    for nd in nodes:
        v, n = nd["v"].copy(), nd["n"].copy()
        v[:, [0, 2]] *= -1
        n[:, [0, 2]] *= -1
        rgba = nd["rgba"]
        img = rgba if (rgba[..., 3] < 255).any() else rgba[..., :3]
        m = Mesh(v, nd["f"].copy(), uv=nd["uv"], png=png(np.ascontiguousarray(img)))
        m.nrm = n
        m.roughness = nd.get("rough", 0.7)
        if nd.get("metal", 0) > 0:
            mr = np.zeros(rgba.shape[:2] + (3,), np.uint8)
            mr[..., 1] = int(nd["rough"] * 255)
            mr[..., 2] = int(nd["metal"] * 255)
            m.mr_png = png(mr)
            nm = np.zeros(rgba.shape[:2] + (3,), np.uint8)
            nm[...] = (128, 128, 255)
            m.normal_png = png(nm)
            if nd.get("tan") is not None:
                t = nd["tan"].copy()
                t[:, [0, 2]] *= -1
                m.tan = t
        parts.append((nd["name"], m))
    path = os.path.join(OUT, f"{pack}.glb")
    tris = write_glb(path, parts)
    info = W.bbox(nodes)
    data = {"pack": pack, "tris": tris, "nodes": info}
    if extra:
        data["extra"] = extra
    W.save_json(data, os.path.join(OUT, f"{pack}.json"))
    print(f"{pack}: {len(nodes)} nodes, {tris} tris -> {path} ({os.path.getsize(path) // 1024} KB)")
    return tris


# ------------------------------------------------------------------ preview renderer
def inst(nd, R=None, t=(0, 0, 0), tint=None, name=None, scale=None, emissive=0.0):
    """A placed instance of a node for render(). tint shows MeshPart.Color under the texture alpha."""
    R = np.eye(3) if R is None else np.asarray(R, np.float64)
    a = nd["rgba"].astype(np.float32) / 255
    col = a[..., :3]
    if tint is not None:
        al = a[..., 3:4]
        col = col * al + np.asarray(tint, np.float32)[None, None] * (1 - al)
    v = nd["v"] if scale is None else nd["v"] * np.asarray(scale)
    nn = nd["n"] if scale is None else nd["n"] / np.asarray(scale)
    nn = nn / np.linalg.norm(nn, axis=1, keepdims=True)
    return dict(name=name or nd["name"], v=v @ R.T + np.asarray(t, np.float64), n=nn @ R.T, f=nd["f"], uv=nd["uv"],
                col=col, metal=nd.get("metal", 0.0), rough=nd.get("rough", 0.7), emissive=emissive)


def flat(name, v, f, color, metal=0.0, rough=0.8, emissive=0.0):
    v = np.asarray(v, np.float64)
    f = np.asarray(f)
    return dict(name=name, v=v, n=K.vertex_normals(v, f), f=f, uv=np.zeros((len(v), 2)) + 0.5,
                col=np.tile(np.asarray(color, np.float32), (2, 2, 1)), metal=metal, rough=rough, emissive=emissive)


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


def box(name, c, size, color, **kw):
    c, h = np.asarray(c, np.float64), np.asarray(size, np.float64) / 2
    s = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], np.float64)
    v = []
    f = []
    faces = [(0, -1), (0, 1), (1, -1), (1, 1), (2, -1), (2, 1)]
    for ax, sg in faces:
        a, b = [k for k in range(3) if k != ax]
        base = len(v)
        for ua, ub in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = np.zeros(3)
            p[ax], p[a], p[b] = sg, ua, ub
            v.append(c + p * h)
        q = [(base, base + 1, base + 2), (base, base + 2, base + 3)]
        nrm = np.zeros(3)
        nrm[ax] = sg
        tri = q[0]
        e1 = v[tri[1]] - v[tri[0]]
        e2 = v[tri[2]] - v[tri[0]]
        if np.dot(np.cross(e1, e2), nrm) < 0:
            q = [(t[0], t[2], t[1]) for t in q]
        f += q
    _ = s
    v = np.array(v)
    nd = flat(name, v, f, color, **kw)
    nn = np.zeros_like(v)
    for i, (ax, sg) in enumerate(faces):
        nn[i * 4:(i + 1) * 4, ax] = sg
    nd["n"] = nn
    return nd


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
    a = img[y0, x0] * (1 - fx) + img[np.minimum(y0, h - 1), np.minimum(x0 + 1, w - 1)] * fx
    b = img[np.minimum(y0 + 1, h - 1), x0] * (1 - fx) + img[np.minimum(y0 + 1, h - 1), np.minimum(x0 + 1, w - 1)] * fx
    return a * (1 - fy) + b * fy


def env(d):
    """A bright cafe for reflections: cream walls with darker wood panels low down, a big bright window band, a dark
    honey floor (contrast so polished metal reads as metal)."""
    y = d[:, 1:2]
    wall = np.array([0.95, 0.82, 0.7]) * (0.55 + 0.5 * np.clip(y, 0, 1))
    panel = np.array([0.35, 0.22, 0.15])
    c = np.where(y > 0.12, wall, panel + (wall - panel) * np.clip((y - 0.0) / 0.12, 0, 1))
    floor = np.array([0.18, 0.11, 0.07])
    c = np.where(y > 0, c, floor + (panel - floor) * np.clip(1 + y * 6, 0, 1))
    win = np.exp(-((y[:, 0] - 0.35) / 0.16) ** 2) * np.clip(-d[:, 0] * 0.9 + 0.2, 0, 1) ** 1.5
    lamp = np.exp(-((y[:, 0] - 0.95) / 0.05) ** 2)
    return c + win[:, None] * np.array([2.2, 2.3, 2.4]) + lamp[:, None] * np.array([2.5, 2.0, 1.4])


def render(nodes, eye, tgt, W_=1200, H_=800, fov=40, key=(-0.4, 0.8, -0.45), bg=None, shadow_center=None,
           shadow_ext=12.0, exposure=1.0, ss=1):
    W_, H_ = W_ * ss, H_ * ss
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H_ / np.tan(np.radians(fov) / 2)
    key = np.asarray(key, float)
    key /= np.linalg.norm(key)
    lr = np.cross(key, [0, 0, 1.0])
    lr /= np.linalg.norm(lr)
    lu = np.cross(lr, key)
    SM = 1600
    sc = np.asarray(tgt if shadow_center is None else shadow_center, float)

    def lproj(v):
        c = v - sc
        return np.stack([(c @ lr / shadow_ext * 0.5 + 0.5) * SM, (0.5 - c @ lu / shadow_ext * 0.5) * SM, -(c @ key)], 1)

    _, _, szb = rasterize(np.concatenate([lproj(nd["v"])[nd["f"]] for nd in nodes if nd.get("shadow", True)]), SM, SM)
    szb = szb.reshape(SM, SM)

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
    owner, base = np.concatenate(owner), np.concatenate(base)
    out = np.zeros((W_ * H_, 3))
    pix = np.flatnonzero(ids >= 0)
    oi = owner[ids[pix]]
    ti = base[ids[pix]]
    for i in np.unique(oi):
        nd = nodes[i]
        sel = oi == i
        px = pix[sel]
        tri = nd["f"][ti[sel]]
        b = bar[px][:, :, None].astype(float)
        Pp = (nd["v"][tri] * b).sum(1)
        N = (nd["n"][tri] * b).sum(1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        Vv = e - Pp
        Vv /= np.linalg.norm(Vv, axis=1, keepdims=True)
        flip = np.einsum("ij,ij->i", N, Vv) < 0
        N[flip] *= -1
        uv = (nd["uv"][tri] * b).sum(1)
        alb = np.clip(_sample(nd["col"], uv), 0, 1) ** 2.2
        if nd.get("emissive", 0):
            out[px] = alb * nd["emissive"]
            continue
        metal, rough = nd.get("metal", 0.0), max(nd.get("rough", 0.7), 0.06)
        sp = lproj(Pp)
        sx = np.clip(sp[:, 0].astype(int), 0, SM - 1)
        sy = np.clip(sp[:, 1].astype(int), 0, SM - 1)
        sh = np.ones(len(Pp))
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                sh -= (sp[:, 2] - 0.04 > szb[np.clip(sy + dy, 0, SM - 1), np.clip(sx + dx, 0, SM - 1)]) / 9
        NL = np.einsum("ij,j->i", N, key)
        Lc = np.array([2.0, 1.85, 1.65])
        dif = np.clip(NL, 0, 1)[:, None] * Lc * sh[:, None]
        hemi = np.array([0.42, 0.38, 0.36]) + (N[:, 1:2] * 0.5 + 0.5) * np.array([0.22, 0.2, 0.18])
        Hh = key + Vv
        Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
        a2 = rough ** 4
        NH = np.clip(np.einsum("ij,ij->i", N, Hh), 0, 1)
        D = a2 / (np.pi * (NH * NH * (a2 - 1) + 1) ** 2)
        F0 = 0.04 * (1 - metal) + alb * metal
        NV = np.clip(np.einsum("ij,ij->i", N, Vv), 1e-3, 1)
        Fr = F0 + (1 - F0) * ((1 - NV) ** 5)[:, None]
        spec = Fr * (D * np.clip(NL, 0, 1) / (4 * NV + 1e-3))[:, None] * 0.25
        Rr = 2 * NV[:, None] * N - Vv
        envc = env(Rr)
        envc = envc + (np.array([0.7, 0.62, 0.55]) - envc) * rough ** 0.7
        col = alb * (1 - metal) * (dif + hemi) + spec * Lc * sh[:, None] + Fr * envc * (0.25 + 0.75 * metal)
        out[px] = col
    hit = ids >= 0
    yy = np.repeat(np.linspace(0, 1, H_), W_)
    bgc = np.array([0.95, 0.8, 0.7]) if bg is None else np.asarray(bg, float)
    back = (1 - yy)[:, None] * bgc + yy[:, None] * bgc * 0.7
    out[~hit] = (back[~hit]) ** 2.2
    img = out.reshape(H_, W_, 3) * exposure * 0.85
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)
    im = Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
    if ss > 1:
        im = im.resize((W_ // ss, H_ // ss), Image.LANCZOS)
    return im


def label(im, text, size=None):
    d = ImageDraw.Draw(im)
    try:
        fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size or max(14, im.size[1] // 30))
    except OSError:
        fnt = None
    d.text((12, 8), text, fill=(255, 255, 255), font=fnt, stroke_width=2, stroke_fill=(52, 36, 48))
    return im


def sheet(tiles, cols, path):
    return W.sheet(tiles, cols, path)


def rot(axis, deg):
    return W.M.rot(axis, deg)
