"""Shared helpers for game 004's hero meshes. A thin shim over game 003's proven pipeline (imported by path, never
copied or edited): meshkit (lathe, sweep, rounded box, SDF -> mesh, xatlas UVs), sdf (primitives, noise), raster
(UV texel rasteriser) and render (offline preview), plus scripts/mesh_glb.py (GLB writer).

What 004 adds on top:
  * colour-only textures (base colour PNG, RGBA): no normal / metal-roughness maps, so Roblox sets MeshPart.TextureID
    and no SurfaceAppearance. Alpha < 1 lets MeshPart.Color show through (recolourable skins); the RGB under those
    pixels is the default colour, so the model still looks right if Roblox ignores the alpha.
  * paint(node_part, res, fn): fn(pos, nrm, mat) -> (rgb 0..1, alpha 0..1), baked per texel and edge-dilated.
  * export(): Roblox frame (+Y up, facing -Z, studs) -> glTF with Z negated and winding flipped (Roblox mirrors Z).
  * preview(): renders with a flat normal map, roughness 0.6, metal 0 (what a TextureID-only MeshPart looks like),
    on a blue winter sky, and a 64 px "small screen" inset.
"""
import io
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "games", "003-vacuum-champ", "assets", "boss"))
sys.path.insert(0, os.path.join(ROOT, "scripts"))

import meshkit as K  # noqa: E402,F401
import sdf  # noqa: E402,F401
from raster import rasterize  # noqa: E402
from render import render  # noqa: E402
from mesh_glb import Mesh, write_glb  # noqa: E402


def rgb(*c):
    return np.array(c, np.float64) / 255.0


# ---------------- geometry ----------------
def organic(fn, lo, hi, res, budget, mat, smooth=6):
    """SDF fn(points) -> smoothed, decimated Part with smooth vertex normals."""
    v, f = K.from_sdf(fn, lo, hi, res, mat)
    v, f = K.clean_organic(v, f, budget, smooth=smooth)
    p = K.Part(v, f, mat, (0, 1, 0))
    p.n = K.vertex_normals(p.v, p.f)
    return p


def sphere(c, r, seg=16, rings=10, mat=0, axis=(0, 1, 0)):
    a = np.linspace(-np.pi / 2, np.pi / 2, rings + 1)
    prof = [(float(np.cos(t)) * r, float(np.sin(t)) * r) for t in a]
    prof[0] = (0.0, -r)
    prof[-1] = (0.0, r)
    return K.lathe(prof, seg, origin=c, axis=axis, mat=mat)


def transform(p, R=None, t=(0, 0, 0)):
    R = np.eye(3) if R is None else np.asarray(R, np.float64)
    q = K.Part(p.v @ R.T + np.asarray(t), p.f, p.mat, p.brush @ R.T, None if p.n is None else p.n @ R.T)
    return q


# ---------------- texture ----------------
def texels(part, res):
    P = np.zeros((len(part.f), 3, 3))
    P[:, :, :2] = part.uv[part.f] * res
    ids, bar, _ = rasterize(P, res, res)
    cov = np.flatnonzero(ids >= 0)
    t = ids[cov]
    b = bar[cov].astype(np.float64)
    tri = part.f[t]
    pos = (part.v[tri] * b[:, :, None]).sum(1)
    n = (part.n[tri] * b[:, :, None]).sum(1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    return cov, pos, n, part.mat[t]


def dilate(cov, vals, res):
    mask = np.zeros(res * res, bool)
    mask[cov] = True
    _, (iy, ix) = ndimage.distance_transform_edt(~mask.reshape(res, res), return_indices=True)
    ch = vals.shape[1]
    a = np.zeros((res * res, ch), np.float32)
    a[cov] = vals
    return a.reshape(res, res, ch)[iy, ix]


def build_node(name, part, res, paint):
    """UV-unwrap, bake paint(pos, n, mat) -> (rgb, alpha) and return a node dict (render + export ready)."""
    p = K.unwrap(part, res)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, mat = texels(p, res)
    col, alpha = paint(pos.astype(np.float32), n, mat)
    img = dilate(cov, np.concatenate([np.clip(col, 0, 1), np.clip(alpha, 0, 1)[:, None]], 1), res)
    rgba = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    return dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgba=rgba)


def png(a):
    b = io.BytesIO()
    Image.fromarray(a).save(b, "PNG", optimize=True)
    return b.getvalue()


def export(nodes, path):
    parts = []
    for nd in nodes:
        v = nd["v"].copy()
        n = nd["n"].copy()
        v[:, 2] *= -1
        n[:, 2] *= -1
        rgba = nd["rgba"]
        img = rgba if (rgba[..., 3] < 255).any() else rgba[..., :3]
        m = Mesh(v, nd["f"][:, ::-1].copy(), uv=nd["uv"], png=png(np.ascontiguousarray(img)))
        m.nrm = n
        m.roughness = 0.6
        parts.append((nd["name"], m))
    return write_glb(path, parts)


# ---------------- preview ----------------
def as_render(nd, tint=None, emissive=0):
    """tint: the MeshPart.Color shown through alpha < 1 (None = trust the RGB, i.e. alpha ignored)."""
    a = nd["rgba"].astype(np.float32) / 255
    col = a[..., :3]
    if tint is not None:
        al = a[..., 3:4]
        col = col * al + np.asarray(tint, np.float32)[None, None] * (1 - al)
    h, w = col.shape[:2]
    return dict(name=nd["name"], v=nd["v"], f=nd["f"], n=nd["n"], tan=nd["tan"], uv=nd["uv"], col=col,
                nrm=np.tile(np.array([0.5, 0.5, 1.0], np.float32), (h, w, 1)),
                mr=np.tile(np.array([1.0, 0.6, 0.0], np.float32), (h, w, 1)), emissive=emissive)


def ball_node(name, c, r, color, emissive=1.4):
    p = sphere(c, r, 12, 8)
    uv = np.zeros((len(p.v), 2)) + 0.5
    return dict(name=name, v=p.v, f=p.f, n=p.n, tan=np.tile([1.0, 0, 0, 1], (len(p.v), 1)), uv=uv,
                col=np.tile(np.asarray(color, np.float32), (4, 4, 1)), nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                mr=np.tile([1.0, 0.6, 0.0], (4, 4, 1)).astype(np.float32), emissive=emissive)


SKY_TOP, SKY_LOW = rgb(120, 170, 235), rgb(214, 230, 250)


def shot(nodes, poses, eye, tgt, W, H, fov, label="", scale=1.0):
    """Render over a winter sky; nodes are render dicts, poses name -> (R, t).
    scale < 1 shrinks the whole scene and camera uniformly (same image) so tall scenes fit the renderer's fixed
    26-stud shadow-map window."""
    if scale != 1.0:
        nodes = [dict(nd, v=nd["v"] * scale) for nd in nodes]
        poses = {k: (R, np.asarray(t, np.float64) * scale) for k, (R, t) in poses.items()}
        eye = np.asarray(eye, np.float64) * scale
        tgt = np.asarray(tgt, np.float64) * scale
    raw = render(nodes, poses, eye, tgt, W, H, fov, floor=False, bg=False)
    # find coverage by rendering again with a sentinel background is costly; use the visibility pass directly
    hit = _coverage(nodes, poses, eye, tgt, W, H, fov)
    yy = np.linspace(0, 1, H)[:, None, None]
    sky = (SKY_TOP * (1 - yy) + SKY_LOW * yy) * np.ones((1, W, 1))
    out = np.where(hit[..., None], raw.astype(np.float64) / 255, sky)
    im = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
    if label:
        d = ImageDraw.Draw(im)
        try:
            fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
        except OSError:
            fnt = None
        d.text((12, 10), label, fill=(255, 255, 255), font=fnt, stroke_width=2, stroke_fill=(22, 26, 48))
    return im


def _coverage(nodes, poses, eye, tgt, W, H, fov):
    from render import look
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    P = []
    for nd in nodes:
        R, t = poses[nd["name"]]
        v = nd["v"] @ R.T + t
        d = v - e
        zc = d @ f
        pp = np.stack([W / 2 + fl * (d @ r) / zc, H / 2 - fl * (d @ u) / zc, zc], 1)[nd["f"]]
        pp[(pp[:, :, 2] < 0.1).any(1)] = np.nan          # same near-clip as the renderer
        P.append(pp)
    ids, _, _ = rasterize(np.concatenate(P), W, H)
    return (ids >= 0).reshape(H, W)


def with_inset(im, small=64, scale=3):
    """Paste a nearest-upscaled 'small screen' copy (the model at ~small px) in the bottom-right corner."""
    s = im.resize((small, int(small * im.height / im.width)), Image.LANCZOS)
    s = s.resize((s.width * scale, s.height * scale), Image.NEAREST)
    out = im.copy()
    out.paste(s, (im.width - s.width - 6, im.height - s.height - 6))
    d = ImageDraw.Draw(out)
    d.rectangle([im.width - s.width - 7, im.height - s.height - 7, im.width - 5, im.height - 5], outline=(22, 26, 48), width=2)
    return out


def rot(axis, deg):
    return sdf.rot(axis, deg).astype(np.float64)


def about(R, piv):
    """(R, t) rotating about pivot piv."""
    piv = np.asarray(piv, np.float64)
    return R, piv - R @ piv
