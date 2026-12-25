"""World-builder 2 mesh kit for game 006 (people, hawk, postie gear, crates, nature, sky). Owner: world-builder (W3/W4).

Built on ../meshlib.py (copied from 004: SDF -> marching cubes -> decimate -> xatlas UVs -> baked RGBA PNG) and
scripts/mesh_glb.py. What this adds:

  Shape          a list of coloured SDF primitives. Geometry = their (smooth) union; paint = the colour of the nearest
                 primitive at each texel (+ optional per-primitive pattern), then soft AO and a little noise.
                     s = Shape(); s.add(lambda p: sdf.sph(p, c, r), CREAM, k=0.1, pat=None)
  node(name, shape, lo, hi, res, budget, texres)      -> node dict (meshlib format: v f n tan uv rgba)
  plain(name, part_or_shape, ...)                      -> untextured node (colour comes from MeshPart.Color)
  export(nodes, path)    GLB in the "rot180" convention: X and Z negated (a rotation, no winding flip). Roblox's glTF
                         import turns the data 180 degrees about Y (004 measured the X swap, 003 the Z swap), so the
                         model lands exactly as authored (+Y up, facing -Z, studs).
  bbox(nodes)            {name: {centre, size, tris}} for the Luau data tables
  sheet(tiles, cols, path)   paste preview tiles into one PNG
"""
import json
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import meshlib as M  # noqa: E402
from meshlib import K, sdf, rgb  # noqa: E402

__all__ = ["M", "K", "sdf", "rgb", "Shape", "node", "plain", "export", "bbox", "sheet", "luau"]

INK = rgb(44, 36, 60)


class Shape:
    def __init__(self):
        self.prims = []   # (fn, colour, k, pattern, mat)

    def add(self, fn, color, k=0.0, pat=None, mat=0, cut=False):
        self.prims.append((fn, np.asarray(color, np.float64), k, pat, mat, cut))
        return self

    def sdf(self, p):
        d = None
        for fn, _, k, _, _, cut in self.prims:
            v = fn(p)
            if d is None:
                d = v
            elif cut:
                d = sdf.smax(d, -v, k) if k > 0 else np.maximum(d, -v)
            else:
                d = sdf.smin(d, v, k) if k > 0 else np.minimum(d, v)
        return d

    def paint(self, p, n, mat, ao_strength=0.55, noise=0.05, ao=True):
        ds = []
        for fn, _, _, _, _, cut in self.prims:
            ds.append(np.full(len(p), 9e9) if cut else fn(p))
        ds = np.stack(ds, 1)
        idx = np.argmin(ds, 1)
        col = np.zeros((len(p), 3))
        for i, (_, c, _, pat, _, cut) in enumerate(self.prims):
            sel = idx == i
            if not sel.any():
                continue
            cc = np.tile(c, (int(sel.sum()), 1))
            if pat is not None:
                cc = pat(p[sel], n[sel], cc)
            col[sel] = cc
        if ao:
            occ = M_ao(self.sdf, p, n)
            col = col * (1 - (1 - occ) * ao_strength)[:, None]
        if noise:
            col = col * (1 + noise * sdf.fbm(p, 0.6, 3, 5))[:, None]
        # soft top light baked in (storybook)
        col = col * (0.92 + 0.1 * np.clip(n[:, 1], -1, 1))[:, None]
        return np.clip(col, 0, 1), np.ones(len(p))


def M_ao(fn, p, n, steps=(0.12, 0.3, 0.6)):
    acc = np.zeros(len(p))
    base = fn(p.astype(np.float32))
    for i, d in enumerate(steps):
        v = fn((p + n * d).astype(np.float32)) - base
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.5, 0, 1)


def build_node(name, part, res, paint, padding=8):
    """meshlib.build_node with wider UV island padding (no seam bleed on hard edges)."""
    p = K.unwrap(part, res, padding)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    cov, pos, n, mat = M.texels(p, res)
    col, alpha = paint(pos.astype(np.float32), n, mat)
    img = M.dilate(cov, np.concatenate([np.clip(col, 0, 1), np.clip(alpha, 0, 1)[:, None]], 1), res)
    rgba = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    return dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, rgba=rgba)


def node(name, shape, lo, hi, res, budget, texres=256, smooth=4, paint=None, ao_strength=0.55, noise=0.05, padding=8):
    part = M.organic(shape.sdf, lo, hi, res, budget, 0, smooth=smooth)
    fn = paint or (lambda p, n, m: shape.paint(p, n, m, ao_strength, noise))
    nd = build_node(name, part, texres, fn, padding)
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    return nd


def plain(name, shape, lo, hi, res, budget, smooth=4, color=(1, 1, 1)):
    """Untextured node: geometry only (MeshPart.Color colours it). Kept in meshlib's node format for previews."""
    part = M.organic(shape.sdf, lo, hi, res, budget, 0, smooth=smooth)
    p = K.unwrap(part, 32) if False else part
    nd = dict(name=name, v=p.v, f=p.f, n=p.n, tan=np.tile([1.0, 0, 0, 1], (len(p.v), 1)),
              uv=np.zeros((len(p.v), 2)) + 0.5, rgba=None, color=np.asarray(color, np.float64))
    print(f"  {name}: {len(nd['f'])} tris (plain)", flush=True)
    return nd


def export(nodes, path):
    from mesh_glb import Mesh, write_glb
    parts = []
    for nd in nodes:
        v = nd["v"].copy()
        n = nd["n"].copy()
        v[:, 0] *= -1
        v[:, 2] *= -1
        n[:, 0] *= -1
        n[:, 2] *= -1
        if nd.get("rgba") is not None:
            rgba = nd["rgba"]
            img = rgba if (rgba[..., 3] < 255).any() else rgba[..., :3]
            m = Mesh(v, nd["f"].copy(), uv=nd["uv"], png=M.png(np.ascontiguousarray(img)))
        else:
            m = Mesh(v, nd["f"].copy())
        m.nrm = n
        m.roughness = 0.7
        parts.append((nd["name"], m))
    return write_glb(path, parts)


def bbox(nodes):
    out = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        out[nd["name"]] = {"centre": ((lo + hi) / 2).round(3).tolist(), "size": (hi - lo).round(3).tolist(), "tris": int(len(nd["f"]))}
    return out


def luau(info, indent="\t"):
    """{name: {centre, size}} -> Luau table body lines: Name = { c = Vector3.new(..), s = Vector3.new(..) },"""
    lines = []
    for k in sorted(info):
        c, s = info[k]["centre"], info[k]["size"]
        lines.append(f"{indent}{k} = {{ c = Vector3.new({c[0]}, {c[1]}, {c[2]}), s = Vector3.new({s[0]}, {s[1]}, {s[2]}) }},")
    return "\n".join(lines)


def render_node(nd, tint=None):
    if nd.get("rgba") is None:
        c = nd.get("color", np.ones(3))
        h = w = 4
        return dict(name=nd["name"], v=nd["v"], f=nd["f"], n=nd["n"], tan=nd["tan"], uv=nd["uv"],
                    col=np.tile(np.asarray(c, np.float32), (h, w, 1)), nrm=np.tile(np.array([0.5, 0.5, 1.0], np.float32), (h, w, 1)),
                    mr=np.tile(np.array([1.0, 0.92, 0.0], np.float32), (h, w, 1)), emissive=0)
    r = M.as_render(nd, tint)
    r["mr"] = r["mr"].copy()
    r["mr"][..., 1] = 0.92        # SmoothPlastic-like matte (the default preview roughness glints white on bevels)
    return r


def shot(nodes, eye, tgt, W=900, H=700, fov=36, label="", poses=None, scale=1.0, colors=None):
    """nodes: meshlib node dicts (textured or plain); poses: name -> (R, t) (default identity); colors: name -> rgb."""
    rn = []
    for nd in nodes:
        if colors and nd["name"] in colors:
            nd = dict(nd, color=colors[nd["name"]])
        rn.append(render_node(nd))
    P = {nd["name"]: (np.eye(3), np.zeros(3)) for nd in nodes}
    if poses:
        P.update(poses)
    return M.shot(rn, P, eye, tgt, W, H, fov, label, scale)


def sheet(tiles, cols, path):
    w, h = tiles[0].size
    rows = (len(tiles) + cols - 1) // cols
    im = Image.new("RGB", (w * cols, h * rows), (30, 30, 40))
    for i, t in enumerate(tiles):
        im.paste(t, ((i % cols) * w, (i // cols) * h))
    im.save(path)
    return im


def moved(nd, t, R=None, name=None):
    """A copy of a node translated (and rotated about the origin first)."""
    R = np.eye(3) if R is None else np.asarray(R)
    out = dict(nd)
    out["v"] = nd["v"] @ R.T + np.asarray(t)
    out["n"] = nd["n"] @ R.T
    if name:
        out["name"] = name
    return out


def save_json(obj, path):
    with open(path, "w") as fh:
        json.dump(obj, fh, indent=1)
