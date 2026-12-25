"""Daylight preview renderer for the Coo & Carry mesh kits (adapted from game 003's offline renderer, which stays
untouched): baked base colour only (what a TextureID MeshPart shows), a warm sun with a shadow map whose window
fits the scene, a blue sky fill (shadowed sides go soft blue-grey, never black), Atmosphere-like haze, and the
sunny-afternoon sky gradient. Roblox will not look identical; this is for honest proportion / texture checks.

    nodes = [preview.inst(nd, R, t, name?) ...]   # meshlib node dicts (kit.bake output) placed in the world
    img = preview.render(nodes, eye, tgt, W, H, fov=60, ground=None)
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshlib as M  # noqa: E402
from raster import rasterize  # noqa: E402

SUN = np.array([-0.45, 0.78, 0.43])
SUN /= np.linalg.norm(SUN)
SKY_TOP, SKY_LOW = np.array([0.36, 0.58, 0.9]), np.array([0.78, 0.87, 0.98])


def inst(nd, R=None, t=(0, 0, 0), scale=1.0, name=None):
    """A placed instance of a baked node (arrays shared)."""
    R = np.eye(3) if R is None else np.asarray(R, float)
    t = np.asarray(t, float)
    a = nd["rgba"].astype(np.float32) / 255
    return dict(name=name or nd["name"], v=(nd["v"] * scale) @ R.T + t, n=nd["n"] @ R.T, f=nd["f"], uv=nd["uv"],
                col=a[..., :3])


def flat(name, v, f, color):
    v = np.asarray(v, float)
    return dict(name=name, v=v, n=M.K.vertex_normals(v, np.asarray(f)), f=np.asarray(f), uv=np.zeros((len(v), 2)) + 0.5,
                col=np.tile(np.asarray(color, np.float32), (2, 2, 1)))


def _sample(img, uv):
    h, w = img.shape[:2]
    x = np.clip(uv[:, 0] * w - 0.5, 0, w - 1.001)
    y = np.clip(uv[:, 1] * h - 0.5, 0, h - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    a = img[y0, x0] * (1 - fx) + img[y0, x0 + 1] * fx
    b = img[y0 + 1, x0] * (1 - fx) + img[y0 + 1, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def look(eye, tgt):
    e = np.asarray(eye, float)
    f = np.asarray(tgt, float) - e
    f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0])
    r /= np.linalg.norm(r)
    return e, f, r, np.cross(r, f)


def render(nodes, eye, tgt, W=1600, H=900, fov=60, shadow_center=None, shadow_ext=None, haze=0.0012, ss=1):
    W, H = W * ss, H * ss
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    allv = np.concatenate([nd["v"] for nd in nodes])
    lo, hi = allv.min(0), allv.max(0)
    sc = (lo + hi) / 2 if shadow_center is None else np.asarray(shadow_center, float)
    ext = float(np.max(hi - lo)) * 0.6 if shadow_ext is None else shadow_ext
    lr = np.cross(SUN, [0, 0, 1.0])
    lr /= np.linalg.norm(lr)
    lu = np.cross(lr, SUN)
    SM = 2048

    def lproj(v):
        c = v - sc
        return np.stack([(c @ lr / ext * 0.5 + 0.5) * SM, (0.5 - c @ lu / ext * 0.5) * SM, -(c @ SUN)], 1)
    _, _, szb = rasterize(np.concatenate([lproj(nd["v"])[nd["f"]] for nd in nodes]), SM, SM)
    szb = szb.reshape(SM, SM)
    bias = ext / SM * 2.5

    P, owner, base = [], [], []
    for i, nd in enumerate(nodes):
        d = nd["v"] - e
        zc = d @ f
        pp = np.stack([W / 2 + fl * (d @ r) / zc, H / 2 - fl * (d @ u) / zc, -1.0 / np.maximum(zc, 1e-6)], 1)[nd["f"]]
        pp[(zc[nd["f"]] < 0.3).any(1)] = np.nan            # depth = -1/z: affine in screen space (big triangles)
        P.append(pp)
        owner.append(np.full(len(nd["f"]), i))
        base.append(np.arange(len(nd["f"])))
    Pall = np.concatenate(P)
    ids, bar, zb = rasterize(Pall, W, H)
    owner, base = np.concatenate(owner), np.concatenate(base)
    out = np.zeros((W * H, 3))
    pix = np.flatnonzero(ids >= 0)
    oi, ti = owner[ids[pix]], base[ids[pix]]
    for i in np.unique(oi):
        nd = nodes[i]
        sel = oi == i
        px = pix[sel]
        tri = nd["f"][ti[sel]]
        bb = bar[px].astype(float) * -Pall[ids[px]][:, :, 2]          # perspective-correct barycentrics
        bb /= bb.sum(1, keepdims=True)
        b = bb[:, :, None]
        Pp = (nd["v"][tri] * b).sum(1)
        N = (nd["n"][tri] * b).sum(1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        V = e - Pp
        V /= np.linalg.norm(V, axis=1, keepdims=True)
        flip = np.einsum("ij,ij->i", N, V) < 0
        N[flip] *= -1
        uv = (nd["uv"][tri] * b).sum(1)
        alb = _sample(nd["col"], uv) ** 2.2
        sp = lproj(Pp)
        sx = np.clip(sp[:, 0].astype(int), 0, SM - 1)
        sy = np.clip(sp[:, 1].astype(int), 0, SM - 1)
        sh = np.ones(len(Pp))
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                sh -= (sp[:, 2] - bias > szb[np.clip(sy + dy, 0, SM - 1), np.clip(sx + dx, 0, SM - 1)]) / 9
        NL = np.clip(N @ SUN, 0, 1)
        sun = np.array([2.3, 2.1, 1.85]) * (NL * sh)[:, None]
        sky = np.array([0.42, 0.5, 0.66]) * (0.55 + 0.45 * N[:, 1:2]) + np.array([0.2, 0.18, 0.14]) * (0.5 - 0.5 * N[:, 1:2])
        Hh = SUN + V
        Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
        spec = (np.clip(np.einsum("ij,ij->i", N, Hh), 0, 1) ** 24 * 0.12 * sh)[:, None]
        col = alb * (sun + sky) + spec
        dist = np.linalg.norm(Pp - e, axis=1)
        hz = 1 - np.exp(-dist * haze)
        col = col * (1 - hz[:, None]) + (SKY_LOW ** 2.2)[None] * hz[:, None] * 1.1
        out[px] = col
    yy = np.repeat(np.linspace(0, 1, H), W)
    sky = (1 - yy)[:, None] * SKY_TOP ** 2.2 + yy[:, None] * SKY_LOW ** 2.2
    hit = ids >= 0
    out[~hit] = sky[~hit]
    img = out.reshape(H, W, 3) * 0.85
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)
    im = Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
    if ss > 1:
        im = im.resize((W // ss, H // ss), Image.LANCZOS)
    return im


def ground_disc(r=80, color=(0.49, 0.77, 0.33), y=0.0, name="_ground", center=(0, 0, 0), n=48):
    """A flat square grid of small triangles (near-clip safe) of half-size r."""
    g = np.linspace(-r, r, n + 1)
    X, Z = np.meshgrid(g, g, indexing="ij")
    v = np.stack([X.ravel() + center[0], np.full(X.size, y), Z.ravel() + center[2]], 1)
    f = []
    for i in range(n):
        for j in range(n):
            a, b, c, d = i * (n + 1) + j, (i + 1) * (n + 1) + j, i * (n + 1) + j + 1, (i + 1) * (n + 1) + j + 1
            f += [(a, c, b), (b, c, d)]
    return flat(name, v, np.array(f), color)
