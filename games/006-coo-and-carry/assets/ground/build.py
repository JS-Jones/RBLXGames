#!/usr/bin/env python3
"""Ground tiles around Crumbsby (decision 25, style.md v2 "The countryside"): rolling textured mesh tiles that follow
Layout.groundY (+0.25 .. +1.25 studs; the old Grass slabs and terrain balls stay below as invisible-enough collision),
painted with mottled meadow, a patchwork of fields with rows, worn-earth roads with ragged verges and soft AO under
trees and hedges. Also the countryside dressing plan (Nature pack meshes from assets/nature: poplars along roads, oak
copses, hedgerows, crop rows, hay) placed on the tile surface.

    python3 games/006-coo-and-carry/assets/ground/build.py [--no-render]

Inputs: terrain.json (Layout.Terrain + Ground.Roads dumped from the server). Outputs: out/ground.glb (+ .json),
out/nodes/Tile_<i>_<j>.pkl, out/plan.json, src/server/World/GroundPlan.luau. Region and tile size: REGION, TILE.
A new area = a new REGION (+ its own fields/plan); the painting and height code are shared.
"""
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import kit  # noqa: E402
from kit import PAL, smooth  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
REGION = (-500.0, 500.0, 500.0, 1500.0)       # x0, x1, z0, z1
TILE = 250.0
GRID = 32                                     # quads per tile side (2k tris)
RES = 1024                                    # texture px per tile (4 px/stud)
TOWN = np.array([0.0, 850.0])                 # Crumbsby centre (x, z)
TOWN_FLAT = 232.0                             # no rolling inside this radius
SKIP = {"Foothill", "RockTier", "Plateau"}

with open(os.path.join(HERE, "terrain.json")) as fh:
    _T = json.load(fh)
SHAPES = [s for s in _T["terrain"] if s["name"] not in SKIP and s["kind"] != "box"]
BOXES = [s for s in _T["terrain"] if s["kind"] == "box"]
ROADS = [(np.array([r[0], r[1]]), np.array([r[2], r[3]])) for r in _T["roads"]]


def ground_y(x, z):
    """Layout.groundY without boxes (vectorised)."""
    y = np.zeros_like(x)
    for s in SHAPES:
        c = s["c"]
        if s["kind"] == "ball":
            d2 = (x - c[0]) ** 2 + (z - c[2]) ** 2
            top = c[1] + np.sqrt(np.clip(s["r"] ** 2 - d2, 0, None))
            y = np.where(d2 < s["r"] ** 2, np.maximum(y, top), y)
        elif s["kind"] == "cyl":
            d2 = (x - c[0]) ** 2 + (z - c[2]) ** 2
            y = np.where(d2 <= s["r"] ** 2, np.maximum(y, c[1]), y)
    return y


def road_dist(x, z):
    d = np.full(x.shape, 1e9)
    p = np.stack([x, z], -1)
    for a, b in ROADS:
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        q = a + t[..., None] * ab
        d = np.minimum(d, np.linalg.norm(p - q, axis=-1))
    return d


def in_box(x, z, pad=0.0):
    m = np.zeros(x.shape, bool)
    for b in BOXES:
        m |= (x > b["min"][0] - pad) & (x < b["max"][0] + pad) & (z > b["min"][2] - pad) & (z < b["max"][2] + pad)
    return m


def nz(x, z, cell, oct=3, seed=0):
    p = np.stack([x.ravel(), np.zeros(x.size), z.ravel()], 1)
    return kit.fbm(p, cell, oct, seed).reshape(x.shape)


def rolling(x, z):
    dt = np.hypot(x - TOWN[0], z - TOWN[1])
    fade = smooth(TOWN_FLAT, TOWN_FLAT + 70, dt) * smooth(9, 30, road_dist(x, z)) * (~in_box(x, z, 20)).astype(float)
    return (nz(x, z, 70, 2, 5) * 0.5 + 0.5) * 1.0 * fade


def surface(x, z):
    return ground_y(x, z) + 0.25 + rolling(x, z)


# ------------------------------------------------------------------ fields + dressing plan
def make_fields(rng):
    fields = []
    kinds = ["wheat", "lavender", "cabbage", "plough", "wheat", "meadow", "sunflower"]
    for cx in np.arange(REGION[0] + 70, REGION[1] - 40, 120):
        for cz in np.arange(REGION[2] + 70, REGION[3] - 40, 120):
            c = np.array([cx + rng.uniform(-20, 20), cz + rng.uniform(-20, 20)])
            w, d = rng.uniform(60, 95), rng.uniform(50, 85)
            ang = rng.uniform(-12, 12) + (90 if rng.random() < 0.5 else 0)
            fields.append(dict(c=c, w=w, d=d, a=ang, kind=kinds[rng.integers(len(kinds))]))
    ok = []
    for f in fields:
        corners = field_corners(f)
        pts = np.vstack([corners, f["c"][None]])
        x, z = pts[:, 0], pts[:, 1]
        if (np.hypot(x - TOWN[0], z - TOWN[1]) < 250).any():
            continue
        if (road_dist(x, z) < 12).any() or road_dist(np.array([f["c"][0]]), np.array([f["c"][1]]))[0] < max(f["w"], f["d"]) / 2 + 10:
            continue
        if in_box(x, z, 25).any() or (np.hypot(x + 100, z - 1350) < 95).any():
            continue
        if (x < REGION[0] + 5).any() or (x > REGION[1] - 5).any() or (z < REGION[2] + 5).any() or (z > REGION[3] - 5).any():
            continue
        ok.append(f)
    return ok


def field_corners(f):
    a = math.radians(f["a"])
    ux, uz = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
    return np.array([f["c"] + ux * sx * f["w"] / 2 + uz * sz * f["d"] / 2 for sx in (-1, 1) for sz in (-1, 1)])


def field_local(f, x, z):
    a = math.radians(f["a"])
    dx, dz = x - f["c"][0], z - f["c"][1]
    return dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)


def make_plan(rng, fields):
    items = []

    def put(n, x, z, yaw, s=1.0):
        y = float(surface(np.array([x]), np.array([z]))[0]) - 0.15
        items.append(dict(n=n, x=round(float(x), 2), y=round(y, 2), z=round(float(z), 2), r=round(float(yaw) % 360, 1), s=round(float(s), 3)))

    def clear(x, z, r):
        X, Z = np.array([x]), np.array([z])
        if np.hypot(x - TOWN[0], z - TOWN[1]) < TOWN_FLAT - 5:
            return False
        if road_dist(X, Z)[0] < 9 + r or in_box(X, Z, 6 + r)[0] or np.hypot(x + 100, z - 1350) < 85 + r:
            return False
        for f in fields:
            u, v = field_local(f, x, z)
            if abs(u) < f["w"] / 2 + r and abs(v) < f["d"] / 2 + r:
                return False
        for it in items:
            if math.hypot(it["x"] - x, it["z"] - z) < r + 6:
                return False
        return REGION[0] + 6 < x < REGION[1] - 6 and REGION[2] + 6 < z < REGION[3] - 6
    # poplars lining the roads (route guides from the air)
    for a, b in ROADS:
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        side = np.array([-d[1], d[0]])
        for t in np.arange(20, L, 44):
            for sgn in (1, -1):
                p = a + d * (t + (11 if sgn < 0 else 0)) + side * sgn * 14
                if clear(p[0], p[1], 3):
                    put("Poplar", p[0], p[1], rng.uniform(0, 360), rng.uniform(0.9, 1.1))
    # hedgerows along two edges of most fields; crops and hay inside some
    crop_kind = {"wheat": "Wheat", "lavender": "Lavender", "cabbage": "Turnips", "sunflower": "Sunflowers"}
    crops_left = 2
    for f in fields:
        a = math.radians(f["a"])
        ux, uz = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
        for edge in (1, -1):
            if rng.random() < 0.3:
                n = max(1, int(f["w"] // 23))
                for k in range(n):
                    p = f["c"] + uz * edge * (f["d"] / 2 + 3.5) + ux * ((k - (n - 1) / 2) * 23)
                    items.append(None)
                    items.pop()
                    put("Hedge", p[0], p[1], -f["a"] + rng.uniform(-2, 2))
        ck = crop_kind.get(f["kind"])
        if ck and crops_left > 0 and np.hypot(f["c"][0] - TOWN[0], f["c"][1] - TOWN[1]) < 480:
            crops_left -= 1
            rows = int(f["d"] // 12)
            cols = max(1, int((f["w"] - 6) // 21))
            for r_ in range(rows):
                for c_ in range(cols):
                    p = f["c"] + uz * ((r_ - (rows - 1) / 2) * 12) + ux * ((c_ - (cols - 1) / 2) * 21)
                    put(ck, p[0], p[1], -f["a"])
        elif f["kind"] == "wheat":
            for k in range(rng.integers(3, 6)):
                u, v = rng.uniform(-f["w"] / 2 + 6, f["w"] / 2 - 6), rng.uniform(-f["d"] / 2 + 6, f["d"] / 2 - 6)
                p = f["c"] + ux * u + uz * v
                put("HayBale" if k % 2 else "Haystack", p[0], p[1], rng.uniform(0, 360))
    # oak copses and single trees in the free meadow, a few bushes and rocks
    for _ in range(400):
        x, z = rng.uniform(REGION[0], REGION[1]), rng.uniform(REGION[2], REGION[3])
        if clear(x, z, 8):
            for k in range(rng.integers(1, 4)):
                q = (x + rng.uniform(-12, 12), z + rng.uniform(-12, 12))
                if clear(q[0], q[1], 5):
                    put(["OakA", "OakB", "Blossom"][rng.integers(3)], q[0], q[1], rng.uniform(0, 360), rng.uniform(0.85, 1.15))
        if len([i for i in items if i["n"] in ("OakA", "OakB", "Blossom")]) > 34:
            break
    for _ in range(200):
        x, z = rng.uniform(REGION[0], REGION[1]), rng.uniform(REGION[2], REGION[3])
        if clear(x, z, 3):
            put(["Bush", "Bush", "RockA", "RockB"][rng.integers(4)], x, z, rng.uniform(0, 360), rng.uniform(0.8, 1.2))
        if len([i for i in items if i["n"] in ("Bush", "RockA", "RockB")]) > 24:
            break
    # gardens round Crumbsby: oaks and bushes just outside the Safe Roof poles
    for k in range(16):
        ang = 2 * math.pi * k / 16 + rng.uniform(-0.05, 0.05)
        r = rng.uniform(200, 214)
        x, z = TOWN[0] + math.sin(ang) * r, TOWN[1] + math.cos(ang) * r
        X, Z = np.array([x]), np.array([z])
        if road_dist(X, Z)[0] > 14 and not in_box(X, Z, 8)[0]:
            put(["OakA", "Bush", "Bush", "Blossom", "Bush", "OakB", "Bush", "Bush"][k % 8], x, z, rng.uniform(0, 360), rng.uniform(0.85, 1.1))
    return items


# ------------------------------------------------------------------ town ground (v3: paths, worn grass, gardens)
TOWN_PLANS = ["crumbsby", "millwhistle", "gullhaven"]          # assets/<town>/out/{plan,paths}.json; each town adds its name here
HALVES = {"Cottage": (10.2, 9.2), "Townhouse": (8.8, 10.5), "Terrace": (16.4, 7.6), "Corner": (14.3, 14.0), "Bakery": (13.0, 10.0)}


def _town_data():
    out = []
    for t in TOWN_PLANS:
        d = os.path.join(HERE, "..", t, "out")
        if not os.path.exists(os.path.join(d, "paths.json")):
            continue
        with open(os.path.join(d, "paths.json")) as fh:
            pj = json.load(fh)
        with open(os.path.join(d, "plan.json")) as fh:
            pl = json.load(fh)
        halves = dict(HALVES)
        halves.update({k: tuple(v) for k, v in pj.get("halves", {}).items()})
        out.append((pj, pl, halves))
    return out


_TD = None


def seg_dist2(X, Z, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((X - a[0]) * ab[0] + (Z - a[1]) * ab[1]) / max(ab @ ab, 1e-9), 0, 1)
    return np.hypot(X - (a[0] + ab[0] * t), Z - (a[1] + ab[1] * t))


def paint_towns(X, Z, col):
    """Town ground over the meadow: worn trodden grass, footpaths and door paths (warm packed earth with ragged
    verges), dark soil under vegetable plots, contact shade round every house, scattered daisies."""
    global _TD
    if _TD is None:
        _TD = _town_data()
    for pj, plan, halves in _TD:
        c = np.array(pj["center"])
        R = pj.get("radius", 215.0)
        if (np.hypot(X - c[0], Z - c[1]).min()) > R + 20:
            continue
        dt = np.hypot(X - c[0], Z - c[1])
        inside = 1 - smooth(R - 25, R + 10, dt)
        # trodden grass: lighter, yellower, in soft patches; strongest near the plaza and the lanes
        lane_d = np.full(X.shape, 1e9)
        for l in pj["lanes"]:
            lane_d = np.minimum(lane_d, seg_dist2(X, Z, l[:2], l[2:]))
        wear = np.clip(nz(X, Z, 9, 3, 31) * 1.2 + 0.25, 0, 1) * 0.35 + (1 - smooth(pj["plaza"], pj["plaza"] + 30, dt)) * 0.45
        wear += (1 - smooth(8, 20, lane_d)) * 0.35
        wear = np.clip(wear, 0, 0.75) * inside
        col = col * (1 - wear[..., None]) + kit.C(170, 184, 100)[None, None] * wear[..., None]
        # lush darker grass in patches between gardens
        lush = np.clip(nz(X, Z, 14, 2, 33) * 1.5 - 0.2, 0, 1) * 0.25 * inside
        col = col * (1 - lush[..., None] * 0.35)
        # daisies
        dots = (nz(X, Z, 0.45, 1, 35) > 0.62) & (nz(X, Z, 12, 2, 36) > 0.0) & (inside > 0.5)
        col[dots] = col[dots] * 0.3 + np.array([0.98, 0.97, 0.9]) * 0.7
        # footpaths and door paths
        pd = np.full(X.shape, 1e9)
        for pl in pj["paths"]:
            for a, b in zip(pl[:-1], pl[1:]):
                pd = np.minimum(pd, seg_dist2(X, Z, a, b))
        dd = np.full(X.shape, 1e9)
        for a, b in pj["doors"]:
            dd = np.minimum(dd, seg_dist2(X, Z, a, b))
        rag = nz(X, Z, 1.6, 2, 37) * 0.7
        earth = kit.C(196, 160, 112)[None, None] * (1 + 0.07 * nz(X, Z, 1.2, 2, 38))[..., None]
        m = np.maximum(1 - smooth(2.2, 3.4, pd + rag), 1 - smooth(1.2, 2.0, dd + rag * 0.7))
        edge = np.maximum(smooth(1.6, 2.6, pd + rag) * (1 - smooth(2.6, 4.2, pd + rag)), 0) * 0.12
        col = col * (1 - edge[..., None])
        col = col * (1 - m[..., None]) + earth * m[..., None]
        # stepping-stone flecks on the door paths
        st = (1 - smooth(0.6, 1.0, dd)) * (nz(X, Z, 0.9, 1, 39) > 0.25)
        col = col * (1 - 0.3 * st[..., None]) + PAL["drystone"][None, None] * (0.3 * st[..., None])
        # soil under vegetable plots, contact shade round houses
        occ = np.zeros(X.shape)
        for it in plan:
            if abs(it["x"] - X.mean()) > 160 or abs(it["z"] - Z.mean()) > 160:
                continue
            if it["n"] in halves and it["k"] == "house":
                hx, hz = halves[it["n"]]
                hx, hz = hx * it["s"], hz * it["s"]
                a = math.radians(it["r"])
                dx, dz = X - it["x"], Z - it["z"]
                u = dx * math.cos(a) - dz * math.sin(a)
                v = dx * math.sin(a) + dz * math.cos(a)
                e = np.maximum(np.abs(u) - hx * 0.85, np.abs(v) - hz * 0.85)
                occ = np.maximum(occ, 1 - smooth(0.0, 4.0, e))
            elif it["n"] == "VegPlot":
                a = math.radians(it["r"])
                dx, dz = X - it["x"], Z - it["z"]
                u = dx * math.cos(a) - dz * math.sin(a)
                v = dx * math.sin(a) + dz * math.cos(a)
                soil = (1 - smooth(5.2, 6.2, np.abs(u))) * (1 - smooth(3.2, 4.2, np.abs(v)))
                col = col * (1 - soil[..., None] * 0.6) + PAL["mud"][None, None] * (soil[..., None] * 0.6)
            elif it["k"] == "nature" and it["n"] in ("OakA", "OakB", "Blossom"):
                d = np.hypot(X - it["x"], Z - it["z"])
                occ = np.maximum(occ, (1 - smooth(2.0, 8.0, d)) * 0.8)
        col = col * (1 - 0.3 * occ[..., None])
    return col


# ------------------------------------------------------------------ painting
def paint_tile(x0, z0, fields, plan):
    g = (np.arange(RES) + 0.5) / RES * TILE
    X, Z = np.meshgrid(x0 + g, z0 + g, indexing="xy")     # image rows = +z, cols = +x
    m = nz(X, Z, 45, 3, 1)
    base = PAL["meadow"][None, None] * (1 - 0.5 * np.clip(m + 0.3, 0, 1))[..., None] + kit.C(98, 170, 66)[None, None] * (0.5 * np.clip(m + 0.3, 0, 1))[..., None]
    sun = np.clip(nz(X, Z, 110, 2, 2) * 2 - 0.4, 0, 1)[..., None] * 0.35
    col = base * (1 - sun) + kit.C(168, 210, 92)[None, None] * sun
    col *= (1 + 0.05 * nz(X, Z, 3.0, 2, 3) + 0.03 * nz(X, Z, 0.8, 1, 4))[..., None]
    col = paint_towns(X, Z, col)
    # fields
    for f in fields:
        u, v = field_local(f, X, Z)
        inside = (np.abs(u) < f["w"] / 2) & (np.abs(v) < f["d"] / 2)
        if not inside.any():
            continue
        edge = np.minimum(f["w"] / 2 - np.abs(u), f["d"] / 2 - np.abs(v))
        row = 0.5 + 0.5 * np.sin(v * 2 * math.pi / 4.0)
        k = f["kind"]
        if k == "wheat":
            fc = PAL["wheat"][None, None] * (0.86 + 0.18 * row)[..., None]
        elif k == "lavender":
            fc = kit.C(150, 112, 226)[None, None] * (0.75 + 0.2 * row)[..., None] + kit.C(80, 120, 60)[None, None] * (0.25 * (1 - row))[..., None]
        elif k == "cabbage":
            fc = kit.C(70, 150, 70)[None, None] * (0.8 + 0.25 * row)[..., None] + PAL["mud"][None, None] * (0.25 * (1 - row))[..., None]
        elif k == "plough":
            fc = PAL["mud"][None, None] * (0.85 + 0.25 * row)[..., None]
        elif k == "sunflower":
            fc = kit.C(110, 160, 60)[None, None] * (0.8 + 0.2 * row)[..., None] + PAL["cheese"][None, None] * (0.25 * row)[..., None]
        else:
            fc = kit.C(110, 186, 74)[None, None] * (0.92 + 0.1 * row)[..., None]
        fc = fc * (1 + 0.06 * nz(X, Z, 6, 2, 9))[..., None]
        a = (smooth(0.0, 2.5, edge) * inside)[..., None]
        margin = ((edge > -4) & (edge < 0.0))[..., None] * 0.18
        col = col * (1 - a) + fc * a
        col = col * (1 - margin)
    # roads: worn earth with ragged verges
    rd = road_dist(X, Z) + nz(X, Z, 4, 2, 7) * 1.6
    earth = kit.C(178, 140, 94)[None, None] * (1 + 0.07 * nz(X, Z, 2.5, 2, 8))[..., None]
    rut = np.exp(-((rd - 3.0) / 0.9) ** 2)[..., None] * 0.08
    e = (1 - smooth(5.5, 7.5, rd))[..., None]
    col = col * (1 - e) + earth * (1 - rut) * e
    verge = ((rd > 7.0) & (rd < 9.5))[..., None] * 0.08
    col = col * (1 + verge)
    # AO under trees and hedges
    occ = np.zeros(X.shape)
    radius = {"OakA": 9, "OakB": 8, "Blossom": 8, "Poplar": 4, "Hedge": 0, "Bush": 3.5}
    for it in plan:
        rr = radius.get(it["n"])
        if rr is None:
            continue
        if abs(it["x"] - (x0 + TILE / 2)) > TILE / 2 + 14 or abs(it["z"] - (z0 + TILE / 2)) > TILE / 2 + 14:
            continue
        if it["n"] == "Hedge":
            a = math.radians(it["r"])
            dx, dz = X - it["x"], Z - it["z"]
            along = dx * math.cos(a) - dz * math.sin(a)
            across = dx * math.sin(a) + dz * math.cos(a)
            occ = np.maximum(occ, (1 - smooth(2.5, 6.0, np.abs(across))) * (1 - smooth(11.0, 13.0, np.abs(along))))
        else:
            d = np.hypot(X - it["x"], Z - it["z"])
            occ = np.maximum(occ, 1 - smooth(rr * 0.4, rr * 1.2, d))
    col = col * (1 - 0.3 * occ[..., None])
    return np.clip(col, 0, 1)


def tile_node(i, j, fields, plan):
    x0, z0 = REGION[0] + i * TILE, REGION[2] + j * TILE
    n = GRID
    g = np.linspace(0, TILE, n + 1)
    X, Z = np.meshgrid(x0 + g, z0 + g, indexing="xy")
    Y = surface(X, Z)
    v = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    uv = np.stack([((X - x0) / TILE).ravel(), ((Z - z0) / TILE).ravel()], 1)
    f = []
    for r in range(n):
        for c in range(n):
            a, b, cc, d = r * (n + 1) + c, r * (n + 1) + c + 1, (r + 1) * (n + 1) + c, (r + 1) * (n + 1) + c + 1
            f += [(a, cc, b), (b, cc, d)]
    f = np.array(f)
    nrm = kit.K.vertex_normals(v, f)
    if nrm[:, 1].mean() < 0:
        f = f[:, ::-1].copy()
        nrm = -nrm
    col = paint_tile(x0, z0, fields, plan)
    rgba = np.concatenate([(col * 255 + 0.5).astype(np.uint8), np.full(col.shape[:2] + (1,), 255, np.uint8)], -1)
    tan = np.tile([1.0, 0, 0, 1], (len(v), 1))
    return dict(name=f"Tile_{i}_{j}", v=v, f=f, n=nrm, tan=tan, uv=uv, rgba=rgba)


def main():
    rng = np.random.default_rng(2525)
    fields = make_fields(rng)
    plan = make_plan(rng, fields)
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    nodes = []
    ni, nj = int((REGION[1] - REGION[0]) / TILE), int((REGION[3] - REGION[2]) / TILE)
    for i in range(ni):
        for j in range(nj):
            nd = tile_node(i, j, fields, plan)
            with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
                pickle.dump(nd, fh)
            nodes.append(nd)
    tris = kit.export(nodes, os.path.join(OUT, "ground.glb"))
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(OUT, "ground.json"), "w") as fh:
        json.dump(info, fh, indent=1)
    with open(os.path.join(OUT, "plan.json"), "w") as fh:
        json.dump(dict(fields=[dict(c=f["c"].tolist(), w=f["w"], d=f["d"], a=f["a"], kind=f["kind"]) for f in fields], items=plan), fh)
    lua = ["--!strict", "-- GENERATED by assets/ground/build.py (do not edit): the countryside dressing round Crumbsby.",
           "-- Nature pack nodes (Models.Scenery \"Nature\"); x/y/z = base centre on the tile surface, r = yaw degrees, s = scale.",
           f"-- Region x {REGION[0]:.0f}..{REGION[1]:.0f}, z {REGION[2]:.0f}..{REGION[3]:.0f} (the ground tiles; quilt decals there are skipped).",
           "return {", f"\tRegion = {{ x0 = {REGION[0]}, x1 = {REGION[1]}, z0 = {REGION[2]}, z1 = {REGION[3]} }},", "\tItems = {"]
    for it in plan:
        lua.append(f'\t\t{{ n = "{it["n"]}", x = {it["x"]}, y = {it["y"]}, z = {it["z"]}, r = {it["r"]}, s = {it["s"]} }},')
    lua += ["\t},", "}"]
    with open(os.path.join(GAME, "src", "server", "World", "GroundPlan.luau"), "w") as fh:
        fh.write("\n".join(lua) + "\n")
    counts = {}
    for it in plan:
        counts[it["n"]] = counts.get(it["n"], 0) + 1
    print(f"ground.glb: {len(nodes)} tiles, {tris} tris, {os.path.getsize(os.path.join(OUT, 'ground.glb')) / 1e6:.1f} MB; "
          f"{len(fields)} fields; plan {counts}")


# ================================================================== v3: the shared countryside system (add-only)
# Every builder uses these so tiles meet without seams: the same 250-stud grid aligned at x = -1500 + 250 i,
# z = -1500 + 250 j, the same height function surface_v3 (Layout.groundY terrain + 0.25 + gentle rolling that is
# flat round EVERY town centre, roads and boxes), the same meadow base paint (world-space noise), texel density
# 4 px/stud near towns (1024 px, 32 quads) and 2 px/stud far out (512 px, 16 quads). Fields never cross z = 0
# (the north/south seam) or a tile set's outer edge.
CENTERS_V3 = {"Crumbsby": (0.0, 850.0), "Millwhistle": (-1000.0, 250.0), "Gullhaven": (1000.0, 250.0),
              "Saucerton": (600.0, -850.0), "Rindleford": (-650.0, -800.0)}
FLAT_V3 = {"Crumbsby": 232.0, "Millwhistle": 300.0, "Gullhaven": 260.0, "Saucerton": 240.0, "Rindleford": 330.0}
GRID_V3 = (-1500.0, -1500.0)                  # grid origin (x, z); tiles are TILE wide


def town_fade_v3(x, z):
    f = np.ones_like(x)
    for k, (cx, cz) in CENTERS_V3.items():
        d = np.hypot(x - cx, z - cz)
        f = f * smooth(FLAT_V3[k], FLAT_V3[k] + 70, d)
    return f


def rolling_v3(x, z):
    fade = town_fade_v3(x, z) * smooth(9, 30, road_dist(x, z)) * (~in_box(x, z, 20)).astype(float)
    return (nz(x, z, 70, 2, 5) * 0.5 + 0.5) * 1.0 * fade


def surface_v3(x, z, spacing=0.0):
    """Tile surface height. spacing > 0 (mesh vertices): the max of the terrain over +-spacing/2 so coarse
    triangles never dip under the curved hill parts."""
    g = ground_y(x, z)
    if spacing > 0:
        h = spacing / 2
        for dx, dz in ((h, 0), (-h, 0), (0, h), (0, -h)):
            g = np.maximum(g, ground_y(x + dx, z + dz))
    return g + 0.25 + rolling_v3(x, z)


def near_town_v3(x, z, r):
    return min(math.hypot(x - cx, z - cz) for cx, cz in CENTERS_V3.values()) < r


def make_fields_v3(rng, tiles, extra=()):
    """Patchwork fields inside the given tile rects (x0, z0) (whole fields only), clear of towns, roads, hills."""
    fields = list(extra)
    rects = [(x0, z0, x0 + TILE, z0 + TILE) for x0, z0 in tiles]

    def inside(px, pz, pad):
        return any(a + pad < px < c - pad and b + pad < pz < d - pad for a, b, c, d in rects)
    xs = sorted({r[0] for r in rects})
    zs = sorted({r[1] for r in rects})
    kinds = ["wheat", "lavender", "cabbage", "plough", "wheat", "meadow", "sunflower", "meadow"]
    for cx in np.arange(min(xs) + 70, max(xs) + TILE - 40, 120):
        for cz in np.arange(min(zs) + 70, max(zs) + TILE - 40, 120):
            c = np.array([cx + rng.uniform(-20, 20), cz + rng.uniform(-20, 20)])
            w, d = rng.uniform(60, 95), rng.uniform(50, 85)
            ang = rng.uniform(-12, 12) + (90 if rng.random() < 0.5 else 0)
            kind = kinds[rng.integers(len(kinds))]
            if math.hypot(c[0] - CENTERS_V3["Millwhistle"][0], c[1] - CENTERS_V3["Millwhistle"][1]) < 650 and rng.random() < 0.45:
                kind = "lavender"
            f = dict(c=c, w=w, d=d, a=ang, kind=kind)
            pts = np.vstack([field_corners(f), c[None]])
            x, z = pts[:, 0], pts[:, 1]
            if any(near_town_v3(px, pz, 275) for px, pz in pts):
                continue
            if (road_dist(x, z) < 12).any() or road_dist(np.array([c[0]]), np.array([c[1]]))[0] < max(w, d) / 2 + 10:
                continue
            if in_box(x, z, 25).any() or (np.hypot(x + 100, z - 1350) < 95).any() or (ground_y(x, z) > 1.0).any():
                continue
            if not all(inside(px, pz, 5) for px, pz in pts):
                continue
            if any(np.hypot(*(np.asarray(e["c"]) - c)) < (max(e["w"], e["d"]) + max(w, d)) / 2 + 6 for e in fields):
                continue
            fields.append(f)
    return fields


def make_plan_v3(rng, fields, tiles, budget_trees=70):
    """Nature pack dressing for a tile set: poplars along roads, hedgerows and crops on fields near towns and
    roads (where birds fly low), oak copses dense near roads and towns and sparse far out, bushes and rocks.
    Far fields stay painted only. Items sit on surface_v3."""
    items = []
    rects = [(x0, z0, x0 + TILE, z0 + TILE) for x0, z0 in tiles]

    def inside(px, pz, pad=6):
        return any(a + pad < px < c - pad and b + pad < pz < d - pad for a, b, c, d in rects)

    def put(n, x, z, yaw, s=1.0):
        y = float(surface_v3(np.array([x]), np.array([z]))[0]) - 0.15
        items.append(dict(n=n, x=round(float(x), 2), y=round(y, 2), z=round(float(z), 2), r=round(float(yaw) % 360, 1), s=round(float(s), 3)))

    def clear(x, z, r):
        X, Z = np.array([x]), np.array([z])
        if near_town_v3(x, z, 232):
            return False
        if road_dist(X, Z)[0] < 9 + r or in_box(X, Z, 6 + r)[0] or ground_y(X, Z)[0] > 2.0:
            return False
        for f in fields:
            u, v = field_local(f, x, z)
            if abs(u) < f["w"] / 2 + r and abs(v) < f["d"] / 2 + r:
                return False
        for it in items:
            if abs(it["x"] - x) < r + 6 and abs(it["z"] - z) < r + 6 and math.hypot(it["x"] - x, it["z"] - z) < r + 6:
                return False
        return inside(x, z)

    def lowfly(x, z):
        """1 near towns and roads (low flight), fading to 0 far out."""
        X, Z = np.array([x]), np.array([z])
        dr = road_dist(X, Z)[0]
        dt = min(math.hypot(x - cx, z - cz) for cx, cz in CENTERS_V3.values())
        return max(1 - smooth(40, 140, dr), 1 - smooth(260, 520, dt))
    for a, b in ROADS:
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        side = np.array([-d[1], d[0]])
        for t in np.arange(20, L, 48):
            for sgn in (1, -1):
                p = a + d * (t + (12 if sgn < 0 else 0)) + side * sgn * 14
                if not near_town_v3(p[0], p[1], 250) and clear(p[0], p[1], 3):
                    put("Poplar", p[0], p[1], rng.uniform(0, 360), rng.uniform(0.9, 1.1))
    crop_kind = {"wheat": "Wheat", "lavender": "Lavender", "cabbage": "Turnips", "sunflower": "Sunflowers"}
    crops = 0
    for f in fields:
        if f.get("fixed"):
            continue
        a = math.radians(f["a"])
        ux, uz = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
        lf = lowfly(*f["c"])
        for edge in (1, -1):
            if rng.random() < 0.55 * lf:
                n = max(1, int(f["w"] // 23))
                for k in range(n):
                    p = f["c"] + uz * edge * (f["d"] / 2 + 3.5) + ux * ((k - (n - 1) / 2) * 23)
                    put("Hedge", p[0], p[1], -f["a"] + rng.uniform(-2, 2))
        ck = crop_kind.get(f["kind"])
        if ck and crops < 4 and lf > 0.6 and rng.random() < 0.6:
            crops += 1
            rows = int(f["d"] // 14)
            cols = max(1, int((f["w"] - 6) // 21))
            for r_ in range(rows):
                for c_ in range(cols):
                    p = f["c"] + uz * ((r_ - (rows - 1) / 2) * 14) + ux * ((c_ - (cols - 1) / 2) * 21)
                    put(ck, p[0], p[1], -f["a"])
        elif f["kind"] == "wheat" and rng.random() < 0.6:
            for k in range(int(rng.integers(2, 5))):
                u, v = rng.uniform(-f["w"] / 2 + 6, f["w"] / 2 - 6), rng.uniform(-f["d"] / 2 + 6, f["d"] / 2 - 6)
                p = f["c"] + ux * u + uz * v
                put("HayBale" if k % 2 else "Haystack", p[0], p[1], rng.uniform(0, 360))
    ntree = 0
    for _ in range(4000):
        if ntree >= budget_trees:
            break
        a0, b0, c0, d0 = rects[rng.integers(len(rects))]
        x, z = rng.uniform(a0, c0), rng.uniform(b0, d0)
        if rng.random() > 0.2 + 0.8 * lowfly(x, z):
            continue
        if clear(x, z, 8):
            for k in range(int(rng.integers(1, 4))):
                q = (x + rng.uniform(-12, 12), z + rng.uniform(-12, 12))
                if clear(q[0], q[1], 5):
                    put(["OakA", "OakB", "Blossom", "OakA"][rng.integers(4)], q[0], q[1], rng.uniform(0, 360), rng.uniform(0.85, 1.15))
                    ntree += 1
    nb = 0
    for _ in range(3000):
        if nb >= budget_trees:
            break
        a0, b0, c0, d0 = rects[rng.integers(len(rects))]
        x, z = rng.uniform(a0, c0), rng.uniform(b0, d0)
        if rng.random() > 0.3 + 0.7 * lowfly(x, z):
            continue
        if clear(x, z, 3):
            put(["Bush", "Bush", "RockA", "RockB"][rng.integers(4)], x, z, rng.uniform(0, 360), rng.uniform(0.8, 1.2))
            nb += 1
    return items


def tile_node_v3(x0, z0, fields, plan, res, grid, name):
    global RES
    g = np.linspace(0, TILE, grid + 1)
    X, Z = np.meshgrid(x0 + g, z0 + g, indexing="xy")
    Y = surface_v3(X, Z, TILE / grid)
    v = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    uv = np.stack([((X - x0) / TILE).ravel(), ((Z - z0) / TILE).ravel()], 1)
    f = []
    n = grid
    for r in range(n):
        for c in range(n):
            a, b, cc, d = r * (n + 1) + c, r * (n + 1) + c + 1, (r + 1) * (n + 1) + c, (r + 1) * (n + 1) + c + 1
            f += [(a, cc, b), (b, cc, d)]
    f = np.array(f)
    nrm = kit.K.vertex_normals(v, f)
    if nrm[:, 1].mean() < 0:
        f = f[:, ::-1].copy()
        nrm = -nrm
    old = RES
    RES = res
    try:
        col = paint_tile(x0, z0, fields, plan)
    finally:
        RES = old
    rgba = np.concatenate([(col * 255 + 0.5).astype(np.uint8), np.full(col.shape[:2] + (1,), 255, np.uint8)], -1)
    tan = np.tile([1.0, 0, 0, 1], (len(v), 1))
    return dict(name=name, v=v, f=f, n=nrm, tan=tan, uv=uv, rgba=rgba)


def south_tiles():
    """This builder's southern tiles (z 0..1500): everything except the Crumbsby set (x -500..500, z 500..1500,
    the "ground" kit) and Gullhaven's coast (x >= 750 for z < 500, x >= 1000 for z >= 500: the Gullhaven builder)."""
    out = []
    for i in range(12):
        for j in range(6, 12):
            x0, z0 = GRID_V3[0] + i * TILE, GRID_V3[1] + j * TILE
            if -500 <= x0 < 500 and z0 >= 500:
                continue
            if (z0 < 500 and x0 >= 750) or (z0 >= 500 and x0 >= 1000):
                continue
            out.append((x0, z0))
    return out


def build_tile_set(set_name, tiles, seed, write_lua=None, extra_fields=()):
    """Bake + export one tile set: out/<set>.glb + .json, nodes S_<x0>_<z0> (pickles), plan_<set>.json, and the
    Luau plan (tile rects + Nature items) for Dress.groundSet. Returns (nodes, items)."""
    rng = np.random.default_rng(seed)
    fields = make_fields_v3(rng, tiles, extra_fields)
    plan = make_plan_v3(rng, fields, tiles)
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    nodes = []
    for (x0, z0) in tiles:
        near = near_town_v3(x0 + TILE / 2, z0 + TILE / 2, 330)
        nd = tile_node_v3(x0, z0, fields, plan, 1024 if near else 512, 32 if near else 16, f"S_{int(x0)}_{int(z0)}".replace("-", "m"))
        with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
            pickle.dump(nd, fh)
        nodes.append(nd)
    tris = kit.export(nodes, os.path.join(OUT, set_name + ".glb"))
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(OUT, set_name + ".json"), "w") as fh:
        json.dump(info, fh, indent=1)
    with open(os.path.join(OUT, f"plan_{set_name}.json"), "w") as fh:
        json.dump(dict(fields=[dict(c=list(map(float, f["c"])), w=f["w"], d=f["d"], a=f["a"], kind=f["kind"]) for f in fields], items=plan,
                       tiles=tiles), fh)
    print(f"{set_name}.glb: {len(nodes)} tiles, {tris} tris, {os.path.getsize(os.path.join(OUT, set_name + '.glb')) / 1e6:.1f} MB; "
          f"{len(fields)} fields; {len(plan)} items")
    return nodes, plan


def write_set_lua(path, comment, sets):
    """sets: [(set_name, tiles, items)] -> a Luau module { Sets = { {name, tiles = {{x0, z0, x1, z1}}} }, Items = {...} }."""
    lua = ["--!strict", f"-- GENERATED by assets/ground/build.py (do not edit): {comment}",
           "-- Sets: tile kits (Models.Kit) + their tile rects (quilt decals / part trees under them are hidden).",
           "-- Items: Nature pack nodes (Models.Scenery \"Nature\"); x/y/z = base centre on the tile surface, r = yaw, s = scale.",
           "return {", "\tSets = {"]
    for name, tiles, _ in sets:
        rs = ", ".join(f"{{ {x0}, {z0}, {x0 + TILE}, {z0 + TILE} }}" for x0, z0 in tiles)
        lua.append(f'\t\t{{ name = "{name}", tiles = {{ {rs} }} }},')
    lua += ["\t},", "\tItems = {"]
    for _, _, items in sets:
        for it in items:
            lua.append(f'\t\t{{ n = "{it["n"]}", x = {it["x"]}, y = {it["y"]}, z = {it["z"]}, r = {it["r"]}, s = {it["s"]} }},')
    lua += ["\t},", "}"]
    with open(path, "w") as fh:
        fh.write("\n".join(lua) + "\n")


def main_south():
    """The southern countryside (this builder): two kits, groundsw (x < 0) and groundse (x >= 0)."""
    tiles = south_tiles()
    extra = []
    pj = os.path.join(HERE, "..", "millwhistle", "out", "paths.json")
    if os.path.exists(pj):
        with open(pj) as fh:
            for f in json.load(fh).get("fields", []):
                extra.append(dict(c=np.array(f["c"]), w=f["w"], d=f["d"], a=f["a"], kind=f["kind"], fixed=True))
    sets = []
    for name, sel, seed in (("groundsw", [t for t in tiles if t[0] < 0], 3101), ("groundse", [t for t in tiles if t[0] >= 0], 3102)):
        _, items = build_tile_set(name, sel, seed, extra_fields=[e for e in extra if (e["c"][0] < 0) == (name == "groundsw")])
        sets.append((name, sel, items))
    write_set_lua(os.path.join(GAME, "src", "server", "World", "GroundSouthPlan.luau"), "the southern countryside tiles + dressing", sets)
    allitems = [it for s_ in sets for it in s_[2]]
    with open(os.path.join(OUT, "plan_south.json"), "w") as fh:
        json.dump(dict(items=allitems), fh)


if __name__ == "__main__":
    if "--south" in sys.argv:
        main_south()
    else:
        main()
