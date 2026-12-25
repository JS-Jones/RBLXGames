#!/usr/bin/env python3
"""The world's edge (core-gate must-fix 3, decisions 51 + 55): beyond the +-1,500 play square the land rises in rolling
hill rings (fields, hedges and woods painted in) to a ring of hazy mountains on the west, north and south; on the east
the sea runs into a wide bay with low sea cliffs, a few islands and far mountains across the water. Every mountain
crest is >= 700 studs, so from the highest a bird can fly (y 600) every downward view ray ends on land or sea: no
square edge, seam or empty plane in any direction.

One heightfield over +-6,500 minus the play square, cut into world-space nodes (inner ring: 1,000-stud nodes, 512 px;
outer ring: 2,000-stud nodes, 256 px), with skirts on every border and under-water triangles dropped. The seam rows
follow the shared tile surface (assets/ground/build.py surface_v3) 0.6 under it, plus one skirt row inside.
Distance haze is baked into the textures (cooler and bluer with distance; the Atmosphere finishes the job).

    python3 games/006-coo-and-carry/assets/edge/build.py [--render] [--export]

Outputs: out/edgenear.glb, out/edgefar.glb (+ .json), out/nodes/*.pkl, the KitInfo rows (sets edgenear, edgefar).
"""
import argparse
import importlib.util
import json
import math
import os
import pickle
import re
import sys

import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..")
GAME = os.path.abspath(os.path.join(ASSETS, ".."))
sys.path.insert(0, ASSETS)
import kit  # noqa: E402
from kit import PAL, smooth  # noqa: E402

_spec = importlib.util.spec_from_file_location("ground_build_edge", os.path.join(ASSETS, "ground", "build.py"))
GB = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(GB)

OUT = os.path.join(HERE, "out")
SQ = 1500.0
INNER = 2500.0          # inner ring: Chebyshev 1500..2500 (1,000-stud nodes)
DOM = 6500.0            # outer ring: 2500..6500 (2,000-stud nodes)
SEA_Y = -2.0
RAS = 10.0
ISLANDS = [(2050.0, -650.0, 110.0), (2700.0, 1150.0, 170.0), (3600.0, -1250.0, 260.0), (4250.0, 700.0, 300.0),
           (2400.0, 300.0, 60.0)]
HAZE = kit.C(168, 196, 232)


def nz(x, z, cell, oct=3, seed=0):
    x = np.asarray(x, float)
    return GB.nz(x, np.asarray(z, float) + 0 * x, cell, oct, seed)


# ------------------------------------------------------------------ land / sea + coast distance (raster)
def _mask():
    g = np.arange(-DOM - 200, DOM + 200 + RAS, RAS)
    X, Z = np.meshgrid(g, g, indexing="xy")
    n = nz(X, Z, 520, 3, 701) * 0.14 + nz(X, Z, 160, 2, 702) * 0.05
    bay = (((X - 3450) / 2150) ** 2 + (Z / 2300) ** 2 + n) < 1
    for cx, cz, r in ISLANDS:
        bay &= ~(np.hypot(X - cx, Z - cz) < r * (1 + 0.3 * nz(X, Z, r * 0.8, 2, int(cx) % 97)))
    sea = ((X > 1150) & (X < SQ + 60) & (np.abs(Z) < SQ)) | bay
    inside = (np.abs(X) < SQ) & (np.abs(Z) < SQ)
    sea = np.where(inside, X > 1150, sea)
    dl = ndimage.distance_transform_edt(~sea) * RAS
    ds = ndimage.distance_transform_edt(sea) * RAS
    return g, np.where(~sea, dl, -ds).astype(np.float32)


_G, _CD = _mask()


def coast(x, z):
    i = (np.asarray(z, float) - _G[0]) / RAS
    j = (np.asarray(x, float) - _G[0]) / RAS
    return ndimage.map_coordinates(_CD, [i.ravel(), j.ravel()], order=1, mode="nearest").reshape(np.shape(x))


def outside(x, z):
    return np.hypot(np.maximum(np.abs(x) - SQ, 0), np.maximum(np.abs(z) - SQ, 0))


def seam_surface(x, z):
    xc, zc = np.clip(x, -SQ, SQ), np.clip(z, -SQ, SQ)
    y = GB.surface_v3(xc, zc, 15.625)
    east = xc > 980
    yb = np.where(y > 10, 0.25, y)
    t = smooth(1149.0, 1176.0, xc)
    yb = yb * (1 - t) - 4.0 * t
    return np.where(east, yb, y)


def height(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    d = outside(x, z)
    cd = coast(x, z)
    n1 = nz(x, z, 300, 3, 711) * 0.5 + 0.5
    n2 = nz(x, z, 650, 3, 712) * 0.5 + 0.5
    r3 = 1 - np.abs(nz(x, z, 900, 4, 713))
    roll = nz(x, z, 150, 2, 714)
    near = smooth(0, 380, d) * (38 + 60 * n1) + smooth(0, 450, d) * 28 * roll
    mid = smooth(300, 1400, d) * (100 + 190 * n2)
    mount = smooth(1500, 3000, d) * (590 + 270 * r3 ** 1.5)
    H = near + (mid + mount) * smooth(80, 650, cd)
    top = 42 + 46 * (nz(x, z, 240, 2, 715) * 0.5 + 0.5)
    cliff = -14 + (top + 14) * smooth(1, 24, cd)
    Hc = cliff + np.maximum(H - top, 0) * smooth(24, 420, cd)
    w = 1 - smooth(260, 620, cd)
    H = H * (1 - w) + Hc * w
    land = cd > 0
    H = np.where(land, H, -14.0)
    S = seam_surface(x, z)
    h = S - 0.6 + (H - (S - 0.6)) * smooth(0, 220, d)
    inside = (np.abs(x) < SQ - 0.01) & (np.abs(z) < SQ - 0.01)
    return np.where(inside, S - 4.0, h)


# ------------------------------------------------------------------ painting (world-space planar texture)
def voronoi(x, z, cell, seed):
    qx, qz = x / cell, z / cell
    ix, iz = np.floor(qx).astype(np.int64), np.floor(qz).astype(np.int64)
    f1 = np.full(x.shape, 9.0)
    f2 = np.full(x.shape, 9.0)
    idx = np.zeros(x.shape, np.int64)
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            cx, cz = ix + dx, iz + dz
            jx = kit.h01(cx, cz, seed=seed)
            jz = kit.h01(cx, cz, seed=seed + 5)
            dd = np.hypot(cx + 0.15 + 0.7 * jx - qx, cz + 0.15 + 0.7 * jz - qz)
            closer = dd < f1
            f2 = np.where(closer, f1, np.minimum(f2, dd))
            idx = np.where(closer, cx * 100003 + cz, idx)
            f1 = np.minimum(f1, dd)
    return f1, f2, idx


def paint(X, Z, Hg, px):
    """X, Z, Hg: texel grids (world); px = studs per texel."""
    gy, gx = np.gradient(Hg, px)
    slope = np.hypot(gx, gy)
    d = outside(X, Z)
    cd = coast(X, Z)
    m = nz(X, Z, 45, 3, 1)
    base = PAL["meadow"][None, None] * (1 - 0.5 * np.clip(m + 0.3, 0, 1))[..., None] + kit.C(98, 170, 66)[None, None] * (0.5 * np.clip(m + 0.3, 0, 1))[..., None]
    sun = np.clip(nz(X, Z, 110, 2, 2) * 2 - 0.4, 0, 1)[..., None] * 0.35
    col = base * (1 - sun) + kit.C(168, 210, 92)[None, None] * sun
    # patchwork fields with hedgerows
    f1, f2, idx = voronoi(X, Z, 170.0, 731)
    pick = kit.h01(idx, seed=732)
    kinds = np.array([PAL["wheat"], kit.C(150, 112, 226), kit.C(84, 156, 70), kit.C(160, 120, 80), kit.C(150, 206, 96),
                      kit.C(110, 176, 74), kit.C(226, 200, 96), kit.C(132, 190, 84)])
    k = np.minimum((pick * len(kinds)).astype(int), len(kinds) - 1)
    fc = kinds[k] * (0.93 + 0.1 * nz(X, Z, 20, 2, 733))[..., None]
    fa = smooth(30, 120, d) * (1 - smooth(0.22, 0.42, slope)) * (1 - smooth(260, 420, Hg)) * smooth(20, 60, cd)
    col = col * (1 - fa[..., None]) + fc * fa[..., None]
    hedge = (1 - smooth(0.02, 0.045 * 170 / max(170, px * 30), f2 - f1)) * smooth(30, 90, d) * (1 - smooth(300, 480, Hg))
    col = col * (1 - hedge[..., None]) + (PAL["hedge"] * 0.85)[None, None] * hedge[..., None]
    # woods: dark green masses on slopes and hilltops, canopy dots
    wm = smooth(0.12, 0.3, nz(X, Z, 260, 3, 721) + 0.25 * smooth(0.25, 0.6, slope)) * smooth(20, 80, d) * smooth(25, 70, cd)
    dots = kit.noise(np.stack([X.ravel(), np.zeros(X.size), Z.ravel()], 1), max(9.0, px * 2.2), 722).reshape(X.shape)
    wc = kit.C(40, 110, 58)[None, None] * (0.8 + 0.28 * dots)[..., None]
    col = col * (1 - wm[..., None]) + wc * wm[..., None]
    # mountains: forest skirts, rock, snow caps on the highest peaks
    mt = smooth(260, 520, Hg)
    mcol = kit.C(70, 124, 96)[None, None] * (0.88 + 0.16 * nz(X, Z, 120, 3, 741))[..., None]
    col = col * (1 - mt[..., None]) + mcol * mt[..., None]
    rk = np.maximum(smooth(0.75, 1.2, slope), smooth(620, 820, Hg) * smooth(0.35, 0.7, slope))
    band = kit.h01(np.floor(Hg / 14 + nz(X, Z, 200, 2, 742) * 2).astype(np.int64), seed=743)
    rcol = kit.C(122, 118, 146)[None, None] * (0.86 + 0.2 * band)[..., None]
    col = col * (1 - rk[..., None]) + rcol * rk[..., None]
    snow = smooth(1040, 1100, Hg + 40 * nz(X, Z, 90, 2, 744)) * (1 - smooth(1.1, 1.6, slope))
    col = col * (1 - snow[..., None]) + kit.C(244, 246, 255)[None, None] * snow[..., None]
    # coast: sand coves, cliff rock, foam at the waterline
    beach = (1 - smooth(10, 26, cd)) * (1 - smooth(0.25, 0.5, slope))
    col = col * (1 - beach[..., None]) + PAL["sand"][None, None] * beach[..., None]
    cr = (1 - smooth(18, 34, cd)) * smooth(0.5, 0.9, slope)
    col = col * (1 - cr[..., None]) + (kit.C(150, 140, 150) * (0.9 + 0.15 * band)[..., None]) * cr[..., None]
    foam = (1 - smooth(-1.2, 1.5, Hg - SEA_Y)) * (Hg > SEA_Y - 3)
    col = col * (1 - foam[..., None]) + PAL["foam"][None, None] * foam[..., None]
    # soft sun shading so far slopes read (Roblox lights the mesh too; this is the painted AO)
    nx, nzv = -gx, -gy
    ln = (nx * -0.45 + 1.0 * 0.78 + nzv * 0.43) / np.sqrt(nx ** 2 + 1 + nzv ** 2)
    col *= (0.82 + 0.22 * np.clip(ln, 0, 1))[..., None]
    hz = (smooth(500, 4800, d) * 0.42)[..., None]
    col = col * (1 - hz) + HAZE[None, None] * hz
    return np.clip(col, 0, 1)


# ------------------------------------------------------------------ nodes
def node_rects():
    out = []
    for x0 in np.arange(-INNER, INNER, 1000.0):
        for z0 in np.arange(-INNER, INNER, 1000.0):
            if -SQ <= x0 < SQ and -SQ <= z0 < SQ:
                continue
            out.append(("near", x0, z0, (1000.0, 1000.0), 31.25, 512))
    B = [-DOM, -4500.0, -INNER, -1500.0, -500.0, 500.0, 1500.0, INNER, 4500.0, DOM]
    for i in range(len(B) - 1):
        for j in range(len(B) - 1):
            x0, x1, z0, z1 = B[i], B[i + 1], B[j], B[j + 1]
            if -INNER <= x0 < INNER and -INNER <= z0 < INNER:
                continue
            dmin = outside(np.array([np.clip(0, x0, x1)]), np.array([np.clip(0, z0, z1)]))[0]
            out.append(("far", x0, z0, (x1 - x0, z1 - z0), 100.0 if dmin < 2600 else 200.0, 256))
    return out


def build_node(kind, x0, z0, size, sp, res):
    sx, sz = size
    # one extra row/col past a border that touches the play square (it tucks under the tiles)
    zin = z0 < SQ and z0 + sz > -SQ
    xin = x0 < SQ and x0 + sx > -SQ
    ax0, ax1 = int(x0 == SQ and zin), int(x0 + sx == -SQ and zin)
    az0, az1 = int(z0 == SQ and xin), int(z0 + sz == -SQ and xin)
    gx = np.arange(-ax0, int(round(sx / sp)) + 1 + ax1) * sp
    gz = np.arange(-az0, int(round(sz / sp)) + 1 + az1) * sp
    X, Z = np.meshgrid(x0 + gx, z0 + gz, indexing="xy")
    Y = height(X, Z)
    NZ, N = X.shape
    v = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    f = []
    for r in range(NZ - 1):
        for c in range(N - 1):
            a, b, cc, dd = r * N + c, r * N + c + 1, (r + 1) * N + c, (r + 1) * N + c + 1
            f += [(a, cc, b), (b, cc, dd)]
    f = np.array(f)
    keep = ~(v[f][:, :, 1] < SEA_Y - 4).all(1)
    f = f[keep]
    if len(f) == 0:
        return None
    nsurf = kit.K.vertex_normals(v, f)
    nsurf[nsurf[:, 1] < 0] *= -1
    # skirts along the four borders (hide cracks to neighbours with another spacing)
    vs, fs, ns = [v], [f], [nsurf]
    off = len(v)
    for line in (np.arange(N), np.arange(N) + (NZ - 1) * N, np.arange(NZ) * N, np.arange(NZ) * N + N - 1):
        top = v[line]
        if (top[:, 1] < SEA_Y - 4).all():
            continue
        bot = top - [0, 25, 0]
        vs.append(bot)
        ns.append(nsurf[line])
        for i in range(len(line) - 1):
            a, b = line[i], line[i + 1]
            c, d = off + i, off + i + 1
            fs.append(np.array([(a, c, b), (b, c, d), (a, b, c), (b, d, c)]))
        off += len(line)
    v = np.vstack(vs)
    f = np.vstack(fs)
    nall = np.vstack(ns)
    used = np.unique(f)
    remap = -np.ones(len(v), np.int64)
    remap[used] = np.arange(len(used))
    v, f, nrm = v[used], remap[f], nall[used]
    # texture: planar over the node rect
    px = max(sx, sz) / res
    rx, rz = int(round(sx / px)), int(round(sz / px))
    TX, TZ = np.meshgrid(x0 + (np.arange(rx) + 0.5) * px, z0 + (np.arange(rz) + 0.5) * px, indexing="xy")
    col = paint(TX, TZ, height(TX, TZ), px)
    rgba = np.concatenate([(col * 255 + 0.5).astype(np.uint8), np.full(col.shape[:2] + (1,), 255, np.uint8)], -1)
    uv = np.stack([(v[:, 0] - x0) / sx, (v[:, 2] - z0) / sz], 1).clip(0, 1)
    tan = np.tile([1.0, 0, 0, 1], (len(v), 1))
    name = f"E_{int(x0)}_{int(z0)}".replace("-", "m")
    return dict(name=name, v=v, f=f, n=nrm, tan=tan, uv=uv, rgba=rgba, kind=kind)


def merge_kitinfo(set_name, info):
    """Replace (or append) only `set_name`'s block in src/shared/Models/KitInfo.luau (re-read right before writing)."""
    path = os.path.join(GAME, "src", "shared", "Models", "KitInfo.luau")
    with open(path) as fh:
        src = fh.read()
    rows = [f"\t{set_name} = {{"]
    for n, i in info.items():
        c, sz = i["centre"], i["size"]
        rows.append(f"\t\t{n} = {{ c = Vector3.new({c[0]}, {c[1]}, {c[2]}), s = Vector3.new({sz[0]}, {sz[1]}, {sz[2]}), t = {i['tris']} }},")
    rows.append("\t},")
    block = "\n".join(rows) + "\n"
    pat = re.compile(r"^\t" + re.escape(set_name) + r" = \{\n.*?^\t\},\n", re.S | re.M)
    if pat.search(src):
        src = pat.sub(lambda _m: block, src, count=1)
    else:
        k = src.rstrip().rfind("}")
        src = src[:k] + block + "}\n"
    with open(path, "w") as fh:
        fh.write(src)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--export", action="store_true")
    ap.add_argument("--reuse", action="store_true", help="load nodes from out/nodes instead of rebuilding")
    a = ap.parse_args()
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    nodes = []
    if a.reuse:
        for fn in sorted(os.listdir(os.path.join(OUT, "nodes"))):
            with open(os.path.join(OUT, "nodes", fn), "rb") as fh:
                nodes.append(pickle.load(fh))
    else:
        for rect in node_rects():
            nd = build_node(*rect)
            if nd is None:
                continue
            with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
                pickle.dump(nd, fh)
            nodes.append(nd)
            print(nd["name"], rect[0], len(nd["f"]), "tris", flush=True)
    print("edge total:", len(nodes), "nodes,", sum(len(n["f"]) for n in nodes), "tris")
    if a.export:
        for set_name, kind in (("edgenear", "near"), ("edgefar", "far")):
            sel = [n for n in nodes if n["kind"] == kind]
            tris = kit.export(sel, os.path.join(OUT, set_name + ".glb"))
            info = {}
            for nd in sel:
                assert len(nd["f"]) <= 20000
                lo, hi = nd["v"].min(0), nd["v"].max(0)
                assert (hi - lo).max() <= 2048, nd["name"]
                info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                        size=[round(float(x), 3) for x in hi - lo])
            with open(os.path.join(OUT, set_name + ".json"), "w") as fh:
                json.dump(info, fh, indent=1)
            merge_kitinfo(set_name, info)
            print(f"{set_name}.glb: {len(sel)} nodes, {tris} tris, {os.path.getsize(os.path.join(OUT, set_name + '.glb')) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
