#!/usr/bin/env python3
"""Gullhaven's ground tiles and shallow water (decisions 25 + 37): 8 tiles on the shared 250-stud v3 grid (the town
and the coast strip south of it; assets/ground/build.py's surface_v3, meadow, fields, roads and town paths, so the edges
join any neighbouring tile without a seam), painted with the coast: wet sand at the waterline, a sand beach, a
shingle bank, sea-grass dunes, granite setts on the quay and the harbour lane. The tiles dip under the sea along the
beach, behind the sea walls and in the cove. Plus 6 ShoreWater overlays (y SeaY + 0.3, over the part foam strip): light shallows and foam
where the water meets the beach, the walls, the headland and the jetties' piles.

    python3 games/006-coo-and-carry/assets/gullhaven/ground.py [--render]

Writes out/nodes/S_<x0>_<z0>.pkl (8 tiles: the town x 750..1250, z 0..500 + the coast strip x 1000..1250, z 500..1500,
the tiles the southern builder leaves to Gullhaven) + ShoreWater_<k>.pkl (k 0..5, z 250 k..) and, with --export (default), out/gullground.glb + json +
the KitInfo rows (set "gullground"; nodes are authored in WORLD space) and src/server/World/GullGroundPlan.luau
(write_set_lua: tile rects + the strip's Nature items) for Dress.groundSet.
"""
import argparse
import importlib.util
import json
import math
import os
import sys

import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..")
sys.path.insert(0, ASSETS)
sys.path.insert(0, HERE)
import kit  # noqa: E402
import paint  # noqa: E402,F401
from kit import PAL, smooth  # noqa: E402

_spec = importlib.util.spec_from_file_location("ground_build", os.path.join(ASSETS, "ground", "build.py"))
GB = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(GB)
if "gullhaven" not in GB.TOWN_PLANS:
    GB.TOWN_PLANS.append("gullhaven")

OUT = os.path.join(HERE, "out")
REGION = (750.0, 1250.0, 0.0, 500.0)
TILES = [(750.0, 0.0), (750.0, 250.0), (1000.0, 0.0), (1000.0, 250.0),            # the town
         (1000.0, 500.0), (1000.0, 750.0), (1000.0, 1000.0), (1000.0, 1250.0)]     # the coast strip south to the edge
TILE = 250.0
GRID = 32
RES = 1024
C = np.array([1000.0, 250.0])
SEA_X, SEA_Y = 1150.0, -2.0
COVE = (1100.0, 1150.0, 300.0, 380.0)
QUAY_Z = (200.0, 440.0)
CLIFF = (1262.0, 175.0, 46.0)
HEAD = (1140.0, 1240.0, 150.0, 200.0)
WATER_TOP = SEA_Y + 0.3


def rect_sd(x, z, r):
    """Signed distance to an axis rect (x0, x1, z0, z1): negative inside."""
    x0, x1, z0, z1 = r
    dx = np.maximum(x0 - x, x - x1)
    dz = np.maximum(z0 - z, z - z1)
    out = np.hypot(np.maximum(dx, 0), np.maximum(dz, 0))
    return np.where((dx < 0) & (dz < 0), np.maximum(dx, dz), out)


def quay_mask(z):
    return smooth(QUAY_Z[0] - 6, QUAY_Z[0], z) * (1 - smooth(QUAY_Z[1], QUAY_Z[1] + 6, z))


def gsurf(x, z):
    """Tile surface: the shared surface (rolling fades to flat round the town), dipping under the sea at the coast."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    y = GB.surface_v3(x, z, TILE / GRID)                           # the shared v3 surface: seamless edges
    y = np.where(y > 10, 0.25, y)                                  # the cliff is the cliff mesh, not the tile
    q = quay_mask(z)
    t_beach = smooth(1149.0, 1176.0, x)
    t_quay = smooth(1145.0, 1150.5, x)
    t = t_beach * (1 - q) + t_quay * q
    t = np.maximum(t, smooth(4.0, -2.0, rect_sd(x, z, COVE)))
    t = np.maximum(t, smooth(-2.0, -8.0, rect_sd(x, z, HEAD)))
    t = np.maximum(t, smooth(CLIFF[2] - 4, CLIFF[2] - 10, np.hypot(x - CLIFF[0], z - CLIFF[1])))
    return y * (1 - t) - 4.0 * t


def is_land(x, z):
    """Above the water: the tile surface, the headland and the cliff, the quay walls (for the foam)."""
    land = gsurf(x, z) > WATER_TOP + 0.05
    land |= rect_sd(x, z, HEAD) < 1.5
    land |= np.hypot(x - CLIFF[0], z - CLIFF[1]) < CLIFF[2] + 2.5
    return land


# ------------------------------------------------------------------ painting
def nz(x, z, cell, oct=3, seed=0):
    return GB.nz(x, z, cell, oct, seed)


def setts(X, Z, col, m, along_x=True):
    u, v = (X, Z) if along_x else (Z, X)
    ch, bl = 1.4, 2.2
    row = np.floor(v / ch)
    uu = u / bl + (row % 2) * 0.5
    ci = np.floor(uu)
    fu, fv = uu - ci, v / ch - row
    e = np.minimum(np.minimum(fu, 1 - fu) * bl, np.minimum(fv, 1 - fv) * ch)
    hj = kit.h01(ci.astype(np.int64).ravel(), row.astype(np.int64).ravel(), seed=301).reshape(X.shape)
    stone = PAL["granite"][None, None] * (0.9 + 0.16 * hj)[..., None] * (0.9 + 0.1 * smooth(0.0, 0.3, e))[..., None]
    joint = PAL["granite"] * 0.55
    s = stone * smooth(0.05, 0.18, e)[..., None] + joint[None, None] * (1 - smooth(0.05, 0.18, e))[..., None]
    return col * (1 - m[..., None]) + s * m[..., None]


def paint_coast(X, Z, col):
    H = gsurf(X, Z)
    q = quay_mask(Z)
    rag = nz(X, Z, 6.0, 2, 41) * 5.0
    # bands by distance inland from the waterline (x of the coast ~ 1156 on the beaches)
    d = 1154.0 - X + rag
    sand = PAL["sandw"][None, None] * (1 + 0.06 * nz(X, Z, 2.0, 2, 42))[..., None]
    wet = kit.C(170, 148, 108)[None, None] * (1 + 0.05 * nz(X, Z, 3.0, 2, 43))[..., None]
    cl = (nz(X, Z, 0.7, 1, 44) * 0.5 + 0.5)
    pebble = PAL["shingleb"][None, None] * (0.78 + 0.35 * cl)[..., None]
    pebble = np.where((nz(X, Z, 0.35, 1, 45) > 0.45)[..., None], pebble * 0.75, pebble)
    dune_grass = kit.C(150, 170, 96)[None, None] * (0.85 + 0.25 * (nz(X, Z, 0.5, 1, 46) * 0.5 + 0.5))[..., None]
    streak = (np.abs(np.sin(X * 1.7 + nz(X, Z, 2.0, 2, 47) * 6)) > 0.92)
    dune_grass = np.where(streak[..., None], kit.C(196, 196, 120)[None, None], dune_grass)
    w_dune = smooth(52.0, 40.0, d) * (1 - smooth(34.0, 26.0, d))
    w_shingle = smooth(30.0, 22.0, d) * (1 - smooth(16.0, 11.0, d))
    w_sand = smooth(13.0, 9.0, d)
    w_wet = smooth(3.0, -1.0, d + (H + 1.0) * 2.0)
    beach = (1 - q)
    out = col.copy()
    out = out * (1 - (w_dune * beach)[..., None]) + dune_grass * (w_dune * beach)[..., None]
    out = out * (1 - (w_shingle * beach)[..., None]) + pebble * (w_shingle * beach)[..., None]
    out = out * (1 - (w_sand * beach)[..., None]) + sand * (w_sand * beach)[..., None]
    out = out * (1 - (w_wet * beach)[..., None]) + wet * (w_wet * beach)[..., None]
    # quay apron + harbour lane: granite setts (the Quay mesh sits on top; this shows at its edges)
    quay = q * smooth(1078.0, 1084.0, X)
    lane = (1 - smooth(16.0, 19.0, np.abs(Z - 250.0))) * smooth(1050.0, 1056.0, X) * (1 - smooth(1086.0, 1090.0, X))
    out = setts(X, Z, out, np.clip(quay + lane, 0, 1))
    # salty dune edge: tufts of darker sea grass painted inland of the beach, all along the coast
    tuft = (nz(X, Z, 1.1, 1, 48) > 0.5) & (w_dune * beach > 0.3)
    out[tuft] = out[tuft] * 0.7 + np.array([0.36, 0.48, 0.24]) * 0.3
    return out


def tile_node(x0, z0, fields=(), plan=()):
    g = np.linspace(0, TILE, GRID + 1)
    X, Z = np.meshgrid(x0 + g, z0 + g, indexing="xy")
    Y = gsurf(X, Z)
    v = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    uv = np.stack([((X - x0) / TILE).ravel(), ((Z - z0) / TILE).ravel()], 1)
    f = []
    n = GRID
    for r in range(n):
        for c in range(n):
            a, b, cc, d = r * (n + 1) + c, r * (n + 1) + c + 1, (r + 1) * (n + 1) + c, (r + 1) * (n + 1) + c + 1
            f += [(a, cc, b), (b, cc, d)]
    f = np.array(f)
    nrm = kit.K.vertex_normals(v, f)
    if nrm[:, 1].mean() < 0:
        f = f[:, ::-1].copy()
        nrm = -nrm
    col = GB.paint_tile(x0, z0, list(fields), list(plan))
    gp = (np.arange(RES) + 0.5) / RES * TILE
    PX, PZ = np.meshgrid(x0 + gp, z0 + gp, indexing="xy")
    col = paint_coast(PX, PZ, col)
    rgba = np.concatenate([(np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8), np.full(col.shape[:2] + (1,), 255, np.uint8)], -1)
    tan = np.tile([1.0, 0, 0, 1], (len(v), 1))
    return dict(name=f"S_{int(x0)}_{int(z0)}".replace("-", "m"), v=v, f=f, n=nrm, tan=tan, uv=uv, rgba=rgba)


WATER = (1090.0, 1250.0)


def water_node(k, extra_land=()):
    """A flat painted water sheet over x 1090..1250, z k*250 .. (k+1)*250 (16 x 50 quads)."""
    x0, x1 = WATER
    z0, z1 = k * 250.0, (k + 1) * 250.0
    nx, nzq = 16, 50
    gx, gz = np.linspace(x0, x1, nx + 1), np.linspace(z0, z1, nzq + 1)
    X, Z = np.meshgrid(gx, gz, indexing="xy")
    v = np.stack([X.ravel(), np.full(X.size, WATER_TOP), Z.ravel()], 1)
    uv = np.stack([((X - x0) / (x1 - x0)).ravel(), ((Z - z0) / (z1 - z0)).ravel()], 1)
    f = []
    for r in range(nzq):
        for c in range(nx):
            a, b, cc, d = r * (nx + 1) + c, r * (nx + 1) + c + 1, (r + 1) * (nx + 1) + c, (r + 1) * (nx + 1) + c + 1
            f += [(a, cc, b), (b, cc, d)]
    f = np.array(f)
    nrm = np.tile([0, 1.0, 0], (len(v), 1))
    W, Hh = 512, 1024
    px = x0 + (np.arange(W) + 0.5) / W * (x1 - x0)
    pz = z0 + (np.arange(Hh) + 0.5) / Hh * (z1 - z0)
    PX, PZ = np.meshgrid(px, pz, indexing="xy")
    land = is_land(PX, PZ)
    for (cx, cz, r) in extra_land:
        land |= np.hypot(PX - cx, PZ - cz) < r
    step = (x1 - x0) / W
    d = ndimage.distance_transform_edt(~land) * step
    deep = kit.C(52, 160, 226)
    shallow = kit.C(104, 204, 214)
    t = smooth(0.0, 22.0, d)
    col = shallow[None, None] * (1 - t)[..., None] + deep[None, None] * t[..., None]
    rip = np.sin(d * 0.9 + nz(PX, PZ, 6.0, 2, 61) * 4.0)
    col = col * (1 + 0.035 * rip * (1 - t * 0.7))[..., None]
    fo = 1 - smooth(0.6, 2.8, d + nz(PX, PZ, 2.0, 2, 62) * 1.2)
    band = (np.abs(d - 5.0 - nz(PX, PZ, 3.0, 2, 63) * 1.5) < 0.45) * 0.55 * (1 - t)
    sp = (nz(PX, PZ, 0.6, 1, 64) > 0.62) * (1 - smooth(2.0, 9.0, d)) * 0.6
    fm = np.clip(fo + band + sp, 0, 1)
    col = col * (1 - fm[..., None]) + PAL["foam"][None, None] * fm[..., None]
    # fade to the plain sea colour at the far (east) edge and over the open water
    edge = smooth(x1 - 30, x1 - 2, PX)
    col = col * (1 - edge[..., None]) + deep[None, None] * edge[..., None]
    col[land] = shallow
    rgba = np.concatenate([(np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8), np.full(col.shape[:2] + (1,), 255, np.uint8)], -1)
    tan = np.tile([1.0, 0, 0, 1], (len(v), 1))
    return dict(name=f"ShoreWater_{k}", v=v, f=f, n=nrm, tan=tan, uv=uv, rgba=rgba)


def jetty_piles():
    pj = os.path.join(OUT, "plan.json")
    out = []
    if os.path.exists(pj):
        with open(pj) as fh:
            for it in json.load(fh):
                if it["n"] == "Jetty":
                    a = math.radians(it["r"])
                    fwd = np.array([-math.sin(a), -math.cos(a)])
                    right = np.array([math.cos(a), -math.sin(a)])
                    for t in np.arange(3.0, 44.0, 7.0):
                        for s in (-1, 1):
                            p = np.array([it["x"], it["z"]]) + fwd * t + right * s * 3.7
                            out.append((p[0], p[1], 0.9))
    return out


def main():
    import kitio
    ap = argparse.ArgumentParser()
    ap.add_argument("--no-export", action="store_true")
    a = ap.parse_args()
    names = []
    # the coast strip south of the town: the shared v3 fields + Nature dressing (kept off the beach)
    strip = [t for t in TILES if t[1] >= 500]
    rng = np.random.default_rng(6060)
    fields = [f for f in GB.make_fields_v3(rng, strip) if max(c[0] for c in GB.field_corners(f)) < 1095]
    items = [it for it in GB.make_plan_v3(rng, fields, strip, budget_trees=24) if it["x"] < 1105]
    with open(os.path.join(OUT, "countryside.json"), "w") as fh:
        json.dump(dict(items=items, fields=[dict(c=list(map(float, f["c"])), w=f["w"], d=f["d"], a=f["a"], kind=f["kind"]) for f in fields]), fh)
    for (x0, z0) in TILES:
        nd = tile_node(x0, z0, fields if z0 >= 500 else (), items if z0 >= 500 else ())
        kitio.save(OUT, nd)
        names.append(nd["name"])
        print(nd["name"], len(nd["f"]), "tris", flush=True)
    piles = jetty_piles()
    for k in range(6):
        nd = water_node(k, piles)
        kitio.save(OUT, nd)
        names.append(nd["name"])
    if not a.no_export:
        kitio.export_set(OUT, "gullground", names)
        GB.write_set_lua(os.path.join(GB.GAME, "src", "server", "World", "GullGroundPlan.luau"),
                         "Gullhaven's tiles (assets/gullhaven/ground.py: the town + the coast strip, ShoreWater overlays) + dressing",
                         [("gullground", TILES, items)])


if __name__ == "__main__":
    main()
