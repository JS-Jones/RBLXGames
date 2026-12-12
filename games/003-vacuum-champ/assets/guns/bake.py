"""Gun baking: one UV atlas per gun (xatlas over every textured node), texel position/normal/tangent maps, sky AO from
64 depth maps, procedural painting by material, height -> tangent-space normal map, dilation, GLB export.

    bake_gun(nodes, glow, mats, height, res) -> baked dict (per-node arrays + the 3 maps)
    export(baked, path)                      -> GLB (pre-rotated 180 degrees about Y; see export())
"""
import io
import sys
from pathlib import Path

import numpy as np
import xatlas
from PIL import Image
from scipy import ndimage

from gunkit import merge
from raster import rasterize

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from mesh_glb import Mesh  # noqa: E402
import json  # noqa: E402
import struct  # noqa: E402


def srgb(*c):
    return np.array(c, float) / 255.0


# --------------------------------------------------------------------------------------------------- noise
def hash3(i):
    i = i.astype(np.int64)
    h = (i[..., 0] * 73856093) ^ (i[..., 1] * 19349663) ^ (i[..., 2] * 83492791)
    h = (h ^ (h >> 13)) * 1274126177
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def vnoise(p, cell):
    q = p / cell
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)
    acc = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                acc = acc + w * hash3(i + [dx, dy, dz])
    return acc


def fbm(p, cell, octaves=3):
    s, a, tot = 0, 1.0, 0
    for o in range(octaves):
        s = s + a * vnoise(p + o * 17.3, cell / 2 ** o)
        tot += a
        a *= 0.5
    return s / tot


# --------------------------------------------------------------------------------------------------- UVs
def unwrap(part, res, padding=8):
    atlas = xatlas.Atlas()
    atlas.add_mesh(part.v.astype(np.float32), part.f.astype(np.uint32), part.n.astype(np.float32))
    co = xatlas.ChartOptions()
    co.max_iterations = 2
    co.normal_deviation_weight = 4.0
    po = xatlas.PackOptions()
    po.resolution = res
    po.padding = padding
    po.bilinear = True
    po.blockAlign = True
    po.bruteForce = False
    atlas.generate(co, po)
    vmap, idx, uv = atlas[0]
    return vmap, idx.astype(np.int64), uv.astype(np.float64)


def tangents(v, f, n, uv):
    p0, p1, p2 = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    t0, t1, t2 = uv[f[:, 0]], uv[f[:, 1]], uv[f[:, 2]]
    e1, e2 = p1 - p0, p2 - p0
    d1, d2 = t1 - t0, t2 - t0
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]
    Bv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]
    tv = np.zeros_like(v)
    bv = np.zeros_like(v)
    for i in range(3):
        np.add.at(tv, f[:, i], T)
        np.add.at(bv, f[:, i], Bv)
    tv = tv - n * np.einsum("ij,ij->i", tv, n)[:, None]
    ln = np.linalg.norm(tv, axis=1, keepdims=True)
    fb = np.cross(n, [0.0, 1.0, 0.3])
    tv = np.where(ln > 1e-9, tv / np.maximum(ln, 1e-12), fb / np.maximum(np.linalg.norm(fb, axis=1, keepdims=True), 1e-9))
    w = np.where(np.einsum("ij,ij->i", np.cross(n, tv), -bv) < 0, -1.0, 1.0)
    return np.concatenate([tv, w[:, None]], 1)


# --------------------------------------------------------------------------------------------------- AO
def fib_sphere(k):
    i = np.arange(k) + 0.5
    phi = np.arccos(1 - 2 * i / k)
    th = np.pi * (1 + 5 ** 0.5) * i
    return np.stack([np.cos(th) * np.sin(phi), np.cos(phi), np.sin(th) * np.sin(phi)], 1)


def sky_ao(allv, allf, P, N, dirs=64, M=640):
    c = (allv.max(0) + allv.min(0)) / 2
    ext = np.linalg.norm(allv.max(0) - allv.min(0)) / 2 * 1.05
    vis = np.zeros(len(P))
    wsum = np.zeros(len(P))
    for d in fib_sphere(dirs):
        a = d
        ref = np.array([0, 1.0, 0]) if abs(a[1]) < 0.9 else np.array([1.0, 0, 0])
        u = np.cross(ref, a)
        u /= np.linalg.norm(u)
        w = np.cross(a, u)

        def proj(x):
            q = x - c
            return np.stack([(q @ u / ext * 0.5 + 0.5) * M, (q @ w / ext * 0.5 + 0.5) * M, -(q @ a)], -1)
        _, _, zb = rasterize(proj(allv)[allf], M, M)
        zb = zb.reshape(M, M)
        cosw = np.clip(N @ a, 0, 1)
        sel = cosw > 0
        q = proj(P[sel] + N[sel] * 0.006)
        ix = np.clip(q[:, 0].astype(int), 0, M - 1)
        iy = np.clip(q[:, 1].astype(int), 0, M - 1)
        blocked = q[:, 2] > zb[iy, ix] + 0.004
        vis[sel] += cosw[sel] * (~blocked)
        wsum[sel] += cosw[sel]
    return vis / np.maximum(wsum, 1e-9)


# --------------------------------------------------------------------------------------------------- bake
def bake_gun(nodes, glow, mats, height, res=1024, painter=None):
    """nodes: [(name, Part)] textured; glow: [(name, Part)] untextured (Neon in code)."""
    names = [n for n, _ in nodes]
    parts = [p for _, p in nodes]
    node_of_face = np.concatenate([np.full(len(p.f), i) for i, p in enumerate(parts)])
    M = merge(parts)
    vmap, F, UV = unwrap(M, res)
    V, Nn, E = M.v[vmap], M.n[vmap], M.e[vmap]
    mat_names = sorted(set(M.mat))
    mid = np.array([mat_names.index(m) for m in M.mat])
    TAN = tangents(V, F, Nn, UV)

    # texels
    Pr = np.zeros((len(F), 3, 3))
    Pr[:, :, :2] = UV[F] * res
    ids, bar, _ = rasterize(Pr, res, res)
    cov = np.flatnonzero(ids >= 0)
    t = ids[cov]
    b = bar[cov].astype(np.float64)
    tri = F[t]

    def interp(a):
        return (a[tri] * b[:, :, None]).sum(1) if a.ndim == 2 else (a[tri] * b).sum(1)
    P = interp(V)
    N = interp(Nn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    T = interp(TAN[:, :3])
    T -= N * np.einsum("ij,ij->i", T, N)[:, None]
    T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
    Bt = np.cross(N, T) * np.sign(TAN[tri[:, 0], 3])[:, None]
    X = dict(p=P, n=N, t=T, b=Bt, e=interp(E), mat=np.array(mat_names)[mid[t]], node=np.array(names)[node_of_face[t]])

    allp = merge(parts + [p for _, p in glow])
    X["ao"] = sky_ao(allp.v, allp.f, P, N)

    # height -> normal (central differences in the tangent plane)
    h = 0.004
    hx = height(P + T * h, X) - height(P - T * h, X)
    hy = height(P + Bt * h, X) - height(P - Bt * h, X)
    ts = np.stack([-hx / (2 * h), -hy / (2 * h), np.ones(len(P))], 1)
    ts /= np.linalg.norm(ts, axis=1, keepdims=True)
    X["h"] = height(P, X)
    X["slope"] = 1 - ts[:, 2]
    col, rough, metal = painter(X, mats)

    # finish: dilate into the gutters
    mask = np.zeros(res * res, bool)
    mask[cov] = True
    _, (iy, ix) = ndimage.distance_transform_edt(~mask.reshape(res, res), return_indices=True)

    def img(vals, ch):
        a = np.zeros((res * res, ch), np.float32)
        a[cov] = vals.reshape(len(cov), ch)
        return a.reshape(res, res, ch)[iy, ix]
    to8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    cimg = to8(img(np.clip(col, 0, 1), 3))
    nimg = to8(img(ts * 0.5 + 0.5, 3))
    mr = np.zeros((res, res, 3), np.float32)
    mr[..., 0] = 1
    mr[..., 1] = np.clip(img(rough, 1)[..., 0], 0.04, 1)
    mr[..., 2] = np.clip(img(metal, 1)[..., 0], 0, 1)
    mimg = to8(mr)

    out = {"atlas": (cimg, nimg, mimg), "nodes": [], "glow": []}
    for i, name in enumerate(names):
        fs = F[node_of_face == i]
        used = np.unique(fs)
        remap = -np.ones(len(V), np.int64)
        remap[used] = np.arange(len(used))
        out["nodes"].append(dict(name=name, v=V[used], n=Nn[used], uv=UV[used], tan=TAN[used], f=remap[fs]))
    for name, p in glow:
        out["glow"].append(dict(name=name, v=p.v, n=p.n, f=p.f))
    return out


def png(a):
    bb = io.BytesIO()
    Image.fromarray(a).save(bb, "PNG", optimize=True)
    return bb.getvalue()


def export(baked, path):
    """Roblox's glTF import turns the file 180 degrees about Y (x and z negated; verified with the asymmetric SMG
    Detail node, 2026-12-12), so we pre-rotate by 180 degrees about Y (a rotation: winding and tangent handedness stay)
    and the gun lands exactly as authored (muzzle -Z, right side +X)."""
    cimg, nimg, mimg = baked["atlas"]
    cp, np_, mp = png(cimg), png(nimg), png(mimg)
    flip = np.array([-1, 1, -1.0])
    parts = []
    for nd in baked["nodes"]:
        tan = nd["tan"].copy()
        tan[:, :3] *= flip
        m = Mesh(nd["v"] * flip, nd["f"].copy(), uv=nd["uv"], png=cp, nrm=nd["n"] * flip, tan=tan,
                 normal_png=np_, mr_png=mp)
        parts.append((nd["name"], m))
    for nd in baked["glow"]:
        col = np.tile([1.0, 1.0, 1.0], (len(nd["v"]), 1))
        parts.append((nd["name"], Mesh(nd["v"] * flip, nd["f"].copy(), col=col, nrm=nd["n"] * flip)))
    return write_glb(str(path), parts)


def write_glb(path, parts):
    """mesh_glb.write_glb with shared textures: identical PNG bytes are embedded once (one image per gun atlas)."""
    bin_ = bytearray()
    views, accessors, meshes, nodes, materials, textures, images = [], [], [], [], [], [], []

    def add(arr, comp, typ, target, minmax=False):
        while len(bin_) % 4:
            bin_.append(0)
        data = arr.tobytes()
        view = {"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data)}
        if target:
            view["target"] = target
        views.append(view)
        bin_.extend(data)
        acc = {"bufferView": len(views) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            acc["min"] = arr.min(axis=0).tolist()
            acc["max"] = arr.max(axis=0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    cache = {}

    def add_png(png: bytes) -> int:
        if id(png) in cache:
            return cache[id(png)]
        while len(bin_) % 4:
            bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(png)})
        bin_.extend(png)
        images.append({"bufferView": len(views) - 1, "mimeType": "image/png"})
        textures.append({"source": len(images) - 1, "sampler": 0})
        cache[id(png)] = len(textures) - 1
        return len(textures) - 1

    tris = 0
    for name, m in parts:
        attrs = {"POSITION": add(m.pos.astype(np.float32), 5126, "VEC3", 34962, True),
                 "NORMAL": add(m.normals().astype(np.float32), 5126, "VEC3", 34962)}
        if m.col is not None:
            attrs["COLOR_0"] = add(np.hstack([m.col, np.ones((len(m.col), 1))]).astype(np.float32), 5126, "VEC4", 34962)
        if m.tan is not None:
            attrs["TANGENT"] = add(m.tan.astype(np.float32), 5126, "VEC4", 34962)
        pbr = {"metallicFactor": float(m.metallic), "roughnessFactor": float(m.roughness)}
        mat = {"name": name + "Mat", "pbrMetallicRoughness": pbr}
        if m.uv is not None:
            attrs["TEXCOORD_0"] = add(m.uv.astype(np.float32), 5126, "VEC2", 34962)
        if m.png is not None:
            pbr["baseColorTexture"] = {"index": add_png(m.png)}
        if m.mr_png is not None:
            pbr["metallicRoughnessTexture"] = {"index": add_png(m.mr_png)}
            pbr["metallicFactor"] = 1.0
            pbr["roughnessFactor"] = 1.0
        if m.normal_png is not None:
            mat["normalTexture"] = {"index": add_png(m.normal_png)}
        materials.append(mat)
        idx = add(m.tri.astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        meshes.append({"name": name, "primitives": [{"attributes": attrs, "indices": idx, "material": len(materials) - 1}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
        tris += len(m.tri)
    while len(bin_) % 4:
        bin_.append(0)
    gltf = {"asset": {"version": "2.0", "generator": "RBLXGames mesh_glb"}, "scene": 0,
            "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
            "materials": materials, "accessors": accessors, "bufferViews": views,
            "buffers": [{"byteLength": len(bin_)}]}
    if images:
        gltf.update(images=images, textures=textures, samplers=[{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}])
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    with open(path, "wb") as fh:
        fh.write(out)
    return tris
