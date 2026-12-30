"""Shared mesh helpers for game 007 (Spud Gets Up). Owner: world-builder.

Reuses game 006's proven pipeline by path (never copied): assets/wb/kit.py (coloured SDF Shape -> marching cubes ->
decimate -> xatlas UVs -> baked RGBA PNG, rot180 GLB export, bbox data), assets/preview.py (the daylight preview
renderer) and, through them, game 003's meshkit / sdf / raster and scripts/mesh_glb.py.

What 007 adds:
  * Theme colours parsed from src/shared/Theme.luau (one source of truth): T["CakePink"] -> rgb 0..1
  * tinted(paint): alpha textures for recolourable nodes. Roblox shows MeshPart.Color where the texture alpha < 1,
    so a node painted with tinted() carries only shading (AO, freckles, stitches) and takes its base colour from
    MeshPart.Color in code (skins). The RGB under transparent texels is the default colour, so it still looks right
    if alpha were ignored.
  * shell(): a thin decal that hugs another SDF surface (mouths, brows, cheeks, lashes) cut by a 2D shape.
  * strokes / 2D shapes for faces.
  * view(): renders nodes from the PLAY CAMERA (side-on, camera at -Z looking +Z, FieldOfView 30) over a zone
    backdrop, with the tint applied the way Roblox shows it.
Frame: Roblox (+Y up, front = -Z, studs). Every build script authors in its own documented frame.
"""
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
DATA_LUAU = os.path.join(GAME, "src", "shared", "Models", "MeshData.luau")
sys.path.insert(0, os.path.join(ROOT, "games", "006-coo-and-carry", "assets"))
sys.path.insert(0, os.path.join(ROOT, "games", "006-coo-and-carry", "assets", "wb"))
import kit as W  # noqa: E402  (006 wb kit)
import preview as PV  # noqa: E402  (006 renderer)
from kit import M, K, sdf  # noqa: E402

os.makedirs(OUT, exist_ok=True)
os.makedirs(REN, exist_ok=True)


# ------------------------------------------------------------------ theme colours
def _theme():
    src = open(os.path.join(GAME, "src", "shared", "Theme.luau")).read()
    out = {}
    for k, r, g, b in re.findall(r"(\w+)\s*=\s*rgb\((\d+),\s*(\d+),\s*(\d+)\)", src):
        out.setdefault(k, np.array([int(r), int(g), int(b)], np.float64) / 255)
    return out


T = _theme()


def rgb(*c):
    return np.array(c, np.float64) / 255


def faces_table():
    """Theme.Spud.Faces parsed: {expr: {Lids, Pupil, Brows, Mouth, Cheeks, Sweat, ...}} (the previews use the same
    numbers the game uses)."""
    src = open(os.path.join(GAME, "src", "shared", "Theme.luau")).read()
    blk = src[src.index("Faces = {"):]
    blk = blk[:blk.index("\n\t},")]
    out = {}
    for name, body in re.findall(r"\n\t\t(\w+) = \{([^}]*)\}", blk):
        d = {}
        for k, v in re.findall(r"(\w+) = ([^,]+)", body):
            v = v.strip()
            d[k] = (v == "true") if v in ("true", "false") else (v.strip('"') if v.startswith('"') else float(v))
        out[name] = d
    return out


# ------------------------------------------------------------------ 2D shapes (x, y in studs)
def seg2(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = np.clip(((px - ax) * dx + (py - ay) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1)
    return np.hypot(px - ax - t * dx, py - ay - t * dy)


def stroke(pts, r):
    """2D SDF of a polyline with round caps; r may be a float or a list (one per point, linear between)."""
    pts = np.asarray(pts, np.float64)
    rr = np.full(len(pts), r, np.float64) if np.isscalar(r) else np.asarray(r, np.float64)

    def f(x, y):
        d = np.full(np.shape(x), 9.0)
        for i in range(len(pts) - 1):
            (ax, ay), (bx, by) = pts[i], pts[i + 1]
            dx, dy = bx - ax, by - ay
            t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1)
            rad = rr[i] + (rr[i + 1] - rr[i]) * t
            d = np.minimum(d, np.hypot(x - ax - t * dx, y - ay - t * dy) - rad)
        return d
    return f


def arc_pts(cx, cy, R, a0, a1, n=12):
    a = np.radians(np.linspace(a0, a1, n))
    return np.stack([cx + R * np.cos(a), cy + R * np.sin(a)], 1)


def ellipse2(cx, cy, rx, ry):
    def f(x, y):
        q = np.hypot((x - cx) / rx, (y - cy) / ry)
        return (q - 1) * min(rx, ry)
    return f


def union2(*fs):
    def f(x, y):
        return np.min(np.stack([g(x, y) for g in fs]), 0)
    return f


def inter2(a, b):
    return lambda x, y: np.maximum(a(x, y), b(x, y))


def halfplane2(nx, ny, c):
    """n . (x, y) <= c inside."""
    return lambda x, y: (nx * x + ny * y - c) / np.hypot(nx, ny)


# ------------------------------------------------------------------ 3D helpers
def project(fn, p, d=(0, 0, 1.0), iters=40):
    """March point p along direction d until fn = 0 (surface hit). Returns the surface point."""
    p = np.asarray(p, np.float64).copy()
    d = np.asarray(d, np.float64) / np.linalg.norm(d)
    for _ in range(iters):
        v = float(fn(p[None].astype(np.float32))[0])
        p = p + d * v * 0.9
    return p


def normal(fn, p):
    g = sdf.grad(fn, np.asarray(p, np.float32)[None], 0.005)[0]
    return g / np.linalg.norm(g)


def shell(surf, shape2, off=0.02, th=0.035, axis=2):
    """A decal that hugs surface `surf` (3D SDF): |surf - off| <= th, cut by shape2(x, y) <= 0 (projected along Z)."""
    def f(p):
        a = np.abs(surf(p) - off) - th
        b = shape2(p[:, 0].astype(np.float64), p[:, 1].astype(np.float64)).astype(np.float32)
        return np.maximum(a, b)
    return f


def region(shape2, lo_z, hi_z, pad=0.08):
    """Bounding box (lo, hi) for a decal: sample the 2D shape on a grid."""
    xs = np.linspace(-3, 3, 601)
    X, Y = np.meshgrid(xs, np.linspace(-3, 4, 701))
    m = shape2(X, Y) <= 0
    if not m.any():
        raise ValueError("empty shape")
    return (X[m].min() - pad, Y[m].min() - pad, lo_z), (X[m].max() + pad, Y[m].max() + pad, hi_z)


def tinted(paint_shading):
    """Wrap fn(p, n, mat) -> shade factor k (n,) (1 = the MeshPart colour, < 1 darker, > 1 lighter) [and an optional
    (n, 3) fixed-colour layer with its own alpha] into an RGBA paint: dark = black at alpha 1 - k, light = white at
    alpha (k - 1) * 0.6. `default` is the colour previews and the alpha-ignoring path show."""
    def paint(p, n, mat):
        res = paint_shading(p, n, mat)
        k, over, over_a = (res + (None, None))[:3] if isinstance(res, tuple) else (res, None, None)
        k = np.asarray(k, np.float64)
        dark = k < 1
        col = np.where(dark[:, None], 0.0, 1.0) * np.ones((len(p), 3))
        alpha = np.where(dark, 1 - k, (k - 1) * 0.6)
        if over is not None:
            col = col * (1 - over_a[:, None]) + over * over_a[:, None]
            alpha = alpha + over_a * (1 - alpha)
        col = np.where(alpha[:, None] > 1e-3, col, 1.0)
        return np.clip(col, 0, 1), np.clip(alpha, 0, 1)
    return paint


def ao_sdf(fn, p, n, steps=(0.08, 0.2, 0.45)):
    return W.M_ao(fn, p, n, steps)


def node(name, fn, lo, hi, res, budget, texres, paint, smooth=4, padding=6):
    part = M.organic(fn, lo, hi, res, budget, 0, smooth=smooth)
    nd = W.build_node(name, part, texres, paint, padding)
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    return nd


def hard_node(name, parts, texres, paint, padding=6):
    """A node from meshkit Parts (lathe / sweep / rbox): merged, unwrapped and painted."""
    part = K.merge(parts) if isinstance(parts, list) else parts
    if part.n is None:
        part.n = K.vertex_normals(part.v, part.f)
    nd = W.build_node(name, part, texres, paint, padding)
    print(f"  {name}: {len(nd['f'])} tris", flush=True)
    return nd


def flat_paint(color, ao_fn=None, strength=0.4, top=0.08):
    color = np.asarray(color, np.float64)

    def paint(p, n, mat):
        c = np.tile(color, (len(p), 1))
        if ao_fn is not None:
            c = c * (1 - (1 - ao_sdf(ao_fn, p, n)) * strength)[:, None]
        c = c * (1 - top + top * 2 * np.clip(n[:, 1] * 0.5 + 0.5, 0, 1))[:, None]
        return np.clip(c, 0, 1), np.ones(len(p))
    return paint


def transformed(nd, R=None, t=(0, 0, 0), name=None):
    R = np.eye(3) if R is None else np.asarray(R, np.float64)
    out = dict(nd)
    out["v"] = nd["v"] @ R.T + np.asarray(t, np.float64)
    out["n"] = nd["n"] @ R.T
    if name:
        out["name"] = name
    return out


def about(nd, R, pivot, name=None):
    pivot = np.asarray(pivot, np.float64)
    return transformed(nd, R, pivot - np.asarray(R) @ pivot, name)


def rx(deg):
    return W.M.rot((1, 0, 0), deg)


def ry(deg):
    return W.M.rot((0, 1, 0), deg)


def rz(deg):
    return W.M.rot((0, 0, 1), deg)


def scaled_about(nd, s, centre):
    c = np.asarray(centre, np.float64)
    out = dict(nd)
    out["v"] = (nd["v"] - c) * np.asarray(s, np.float64) + c
    n = nd["n"] / np.asarray(s, np.float64)
    out["n"] = n / np.linalg.norm(n, axis=1, keepdims=True)
    return out


# ------------------------------------------------------------------ export + data
def bbox(nodes):
    return W.bbox(nodes)


def export(nodes, pack):
    path = os.path.join(OUT, f"{pack}.glb")
    tris = W.export(nodes, path)
    info = bbox(nodes)
    W.save_json({"pack": pack, "tris": tris, "nodes": info}, os.path.join(OUT, f"{pack}.json"))
    print(f"{pack}: {len(nodes)} nodes, {tris} tris -> {path} ({os.path.getsize(path) // 1024} KB)")
    return tris


# ------------------------------------------------------------------ previews (play camera)
def colour_of(nd, tint=None):
    a = nd["rgba"].astype(np.float32) / 255
    col = a[..., :3]
    if tint is not None:
        al = a[..., 3:4]
        col = col * al + np.asarray(tint, np.float32)[None, None] * (1 - al)
    return col


def inst(nd, tint=None, R=None, t=(0, 0, 0), name=None):
    R = np.eye(3) if R is None else np.asarray(R, np.float64)
    return dict(name=name or nd["name"], v=nd["v"] @ R.T + np.asarray(t, np.float64), n=nd["n"] @ R.T, f=nd["f"],
                uv=nd["uv"], col=colour_of(nd, tint))


def backdrop(colour, z=12.0, w=200.0, h=120.0, cx=0.0, cy=0.0, name="_wall"):
    v = np.array([[cx - w, cy - h, z], [cx + w, cy - h, z], [cx + w, cy + h, z], [cx - w, cy + h, z]], np.float64)
    # subdivide so the near clip never eats it
    n = 24
    xs = np.linspace(cx - w, cx + w, n + 1)
    ys = np.linspace(cy - h, cy + h, n + 1)
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    v = np.stack([X.ravel(), Y.ravel(), np.full(X.size, z)], 1)
    f = []
    for i in range(n):
        for j in range(n):
            a, b, c, d = i * (n + 1) + j, (i + 1) * (n + 1) + j, i * (n + 1) + j + 1, (i + 1) * (n + 1) + j + 1
            f += [(a, b, c), (b, d, c)]
    return PV.flat(name, v, np.array(f), colour)


def floor(colour, y, z0=-6, z1=14, x0=-60, x1=60, name="_floor"):
    n = 24
    xs = np.linspace(x0, x1, n + 1)
    zs = np.linspace(z0, z1, n + 1)
    X, Z = np.meshgrid(xs, zs, indexing="ij")
    v = np.stack([X.ravel(), np.full(X.size, y), Z.ravel()], 1)
    f = []
    for i in range(n):
        for j in range(n):
            a, b, c, d = i * (n + 1) + j, (i + 1) * (n + 1) + j, i * (n + 1) + j + 1, (i + 1) * (n + 1) + j + 1
            f += [(a, c, b), (b, c, d)]
    return PV.flat(name, v, np.array(f), colour)


def view(nodes, target, height, W_=1200, H_=900, fov=30, label="", wall=None, floor_y=None, ss=1, eye=None):
    """Side-on play camera: at -Z looking +Z, framed so `height` studs are visible vertically."""
    target = np.asarray(target, np.float64)
    dist = (height / 2) / np.tan(np.radians(fov / 2))
    eye = target + np.array([0, 0, -dist]) if eye is None else np.asarray(eye, np.float64)
    scene = list(nodes)
    if wall is not None:
        scene.append(backdrop(wall, z=target[2] + 12, cx=target[0], cy=target[1], w=height * 2, h=height * 1.2))
    if floor_y is not None:
        scene.append(floor(T["NoteCream"] * 0.92, floor_y, x0=target[0] - height * 2, x1=target[0] + height * 2))
    PV.SUN = np.array([0.38, 0.62, -0.68]) / np.linalg.norm([0.38, 0.62, -0.68])
    im = PV.render(scene, eye, target, W_, H_, fov, shadow_center=target, shadow_ext=height * 0.9, haze=0.0, ss=ss)
    if label:
        d = ImageDraw.Draw(im)
        try:
            fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", max(14, H_ // 36))
        except OSError:
            fnt = None
        d.text((10, 8), label, fill=(255, 255, 255), font=fnt, stroke_width=2, stroke_fill=(48, 34, 62))
    return im


def sheet(tiles, cols, path):
    return W.sheet(tiles, cols, path)
