#!/usr/bin/env python3
"""The northern countryside (z -1500..0): rolling, painted ground tiles on the shared v3 grid (assets/ground/build.py
surface_v3 / make_fields_v3 / make_plan_v3 / tile_node_v3 / write_set_lua: one height function, so the seam with the
southern tiles at z 0 is invisible), plus:
  * Saucerton's town ground painted in (worn grass, door paths, contact shade, daisies) from its plan
  * the river from Cheese Mountain to the sea painted on the tiles (deep middle, light edges, foam, sandy mud banks),
    rolling flattened along it, no fields or trees in it, reeds on the banks
  * the coast tiles (x 1000..1250) dip under the sea past Layout.SeaX with a sandy shore; tiles fully at sea are left out
Two kits: groundnw (x < 0) and groundne (x >= 0). Writes out/{groundnw,groundne}.glb (+ json, node pickles, plan.json)
and src/server/World/GroundNorthPlan.luau (Dress.groundSet).

    python3 games/006-coo-and-carry/assets/ground_north/build.py
"""
import importlib.util
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
_spec = importlib.util.spec_from_file_location("ground_build", os.path.join(HERE, "..", "ground", "build.py"))
GB = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(GB)
import kit  # noqa: E402
from kit import smooth  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
TILE = GB.TILE
RIVER = [(-377, -708), (-60, -600), (300, -560), (760, -640), (1160, -560)]     # Ground.River
SEA_X = 1150.0


def river_dist(x, z):
    d = np.full(np.shape(x), 1e9)
    for a, b in zip(RIVER[:-1], RIVER[1:]):
        d = np.minimum(d, GB.seg_dist2(x, z, a, b))
    return d


_roll = GB.rolling_v3


def rolling_north(x, z):
    """The shared rolling, flattened along the river (identical to the shared one near z 0)."""
    return _roll(x, z) * smooth(24, 48, river_dist(x, z))


GB.rolling_v3 = rolling_north          # this process only (surface_v3 looks it up at call time)


def saucerton_ground():
    """Saucerton's plan as paint_towns town data (centre, lanes, plaza, door paths, house footprints)."""
    with open(os.path.join(HERE, "..", "saucerton", "out", "plan.json")) as fh:
        plan = json.load(fh)
    c = (600.0, -850.0)
    halves = {}
    for n in ("Teacup", "SugarBowl", "Cake", "Potter", "Gables", "Teashop"):
        p = os.path.join(HERE, "..", "saucerton", "out", "nodes", n + ".pkl")
        with open(p, "rb") as fh:
            nd = pickle.load(fh)
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        halves[n] = (float(max(-lo[0], hi[0])), float(max(-lo[2], hi[2])))
    lanes, doors = [], []
    for it in plan:
        yaw = math.radians(it["r"])
        fwd = np.array([-math.sin(yaw), -math.cos(yaw)])
        if it["n"] in ("Lane", "LaneBack"):
            p = np.array([it["x"], it["z"]])
            lanes.append([*p, *(p + fwd * 150)])
        elif it["k"] == "house" and it["n"] in halves:
            p = np.array([it["x"], it["z"]])
            hz = halves[it["n"]][1] * it["s"]
            doors.append([list(p + fwd * hz), list(p + fwd * (hz + 7))])
    return dict(center=list(c), radius=225.0, lanes=lanes, plaza=66.0, paths=[], doors=doors, halves=halves), plan


def north_tiles():
    out = []
    for i in range(12):
        for j in range(6):
            x0, z0 = GB.GRID_V3[0] + i * TILE, GB.GRID_V3[1] + j * TILE
            if x0 >= SEA_X:
                continue
            out.append((x0, z0))
    return out


WATER_D, WATER, FOAM, BANK = kit.C(36, 120, 192), kit.C(52, 160, 226), kit.C(232, 244, 250), kit.C(196, 176, 130)


def water_paint(nd, x0, z0):
    """River + coast over a baked tile's texture (image rows = +z, cols = +x)."""
    img = nd["rgba"][..., :3].astype(np.float64) / 255
    res = img.shape[0]
    g = (np.arange(res) + 0.5) / res * TILE
    X, Z = np.meshgrid(x0 + g, z0 + g, indexing="xy")
    rag = GB.nz(X, Z, 3.0, 2, 61) * 1.6
    rd = river_dist(X, Z) + rag
    sx = X + rag * 1.5
    for d, sea in ((rd, False), (None, True)):
        if sea and x0 + TILE < SEA_X - 30:
            continue
        dd = d if not sea else np.maximum(18.0 + (SEA_X - sx), 0.0)
        bank = (1 - smooth(18.0, 24.0, dd)) * smooth(10.0, 17.0, dd)
        wet = 1 - smooth(14.0, 18.5, dd)
        depth = 1 - smooth(2.0, 13.0, dd)
        wc = WATER[None, None] * (1 - depth[..., None]) + WATER_D[None, None] * depth[..., None]
        ripple = (np.sin((X * 0.35 + Z * 0.9) + GB.nz(X, Z, 6, 2, 62) * 4) > 0.93) & (dd < 12)
        wc[ripple] = wc[ripple] * 0.6 + FOAM * 0.4
        foam = (np.abs(dd - 16.0 - GB.nz(X, Z, 2.0, 1, 63) * 0.8) < 0.7)
        img = img * (1 - bank[..., None]) + BANK[None, None] * bank[..., None]
        img = img * (1 - wet[..., None]) + wc * wet[..., None]
        img[foam & (wet > 0.3)] = FOAM
    nd["rgba"][..., :3] = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)


def coast_dip(nd):
    v = nd["v"]
    t = smooth(SEA_X - 12, SEA_X + 6, v[:, 0])
    v[:, 1] = v[:, 1] * (1 - t) + (-5.0) * t


def build_set(name, tiles, seed):
    rng = np.random.default_rng(seed)
    fields = GB.make_fields_v3(rng, tiles)
    fields = [f for f in fields if river_dist(np.array([f["c"][0]]), np.array([f["c"][1]]))[0] > max(f["w"], f["d"]) / 2 * 1.3 + 26
              and f["c"][0] + max(f["w"], f["d"]) < SEA_X - 20]
    items = GB.make_plan_v3(rng, fields, tiles, budget_trees=60)
    items = [it for it in items if river_dist(np.array([it["x"]]), np.array([it["z"]]))[0] > 24 and it["x"] < SEA_X - 20]
    # reeds along the river banks (in this set's tiles)
    rects = [(x0, z0, x0 + TILE, z0 + TILE) for x0, z0 in tiles]
    for a, b in zip(RIVER[:-1], RIVER[1:]):
        a, b = np.array(a, float), np.array(b, float)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        side = np.array([-d[1], d[0]])
        for t in np.arange(10, L, 26):
            for sgn in (1, -1):
                p = a + d * (t + rng.uniform(-6, 6)) + side * sgn * rng.uniform(17.5, 20.5)
                if any(r[0] + 3 < p[0] < r[2] - 3 and r[1] + 3 < p[1] < r[3] - 3 for r in rects) and p[0] < SEA_X - 10:
                    y = float(GB.surface_v3(np.array([p[0]]), np.array([p[1]]))[0]) - 0.15
                    items.append(dict(n="Reeds", x=round(float(p[0]), 2), y=round(y, 2), z=round(float(p[1]), 2), r=round(float(rng.uniform(0, 360)), 1),
                                      s=round(float(rng.uniform(0.9, 1.3)), 3)))
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    nodes = []
    for (x0, z0) in tiles:
        near = GB.near_town_v3(x0 + TILE / 2, z0 + TILE / 2, 330)
        nd = GB.tile_node_v3(x0, z0, fields, items, 1024 if near else 512, 32 if near else 16, f"S_{int(x0)}_{int(z0)}".replace("-", "m"))
        if x0 + TILE > SEA_X:
            coast_dip(nd)
        water_paint(nd, x0, z0)
        with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
            pickle.dump(nd, fh)
        nodes.append(nd)
    tris = kit.export(nodes, os.path.join(OUT, name + ".glb"))
    info = {}
    for nd in nodes:
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2], size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(OUT, name + ".json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print(f"{name}.glb: {len(nodes)} tiles, {tris} tris, {os.path.getsize(os.path.join(OUT, name + '.glb')) / 1e6:.1f} MB; {len(fields)} fields; "
          f"{len(items)} items", flush=True)
    return info, items


def main():
    td, _ = saucerton_ground()
    GB._TD = GB._town_data() + [(td, json.load(open(os.path.join(HERE, "..", "saucerton", "out", "plan.json"))), td["halves"])]
    tiles = north_tiles()
    sets = []
    allitems = []
    for name, sel, seed in (("groundnw", [t for t in tiles if t[0] < 0], 4101), ("groundne", [t for t in tiles if t[0] >= 0], 4102)):
        info, items = build_set(name, sel, seed)
        sets.append((name, sel, items))
        allitems += items
        kitio_merge(name, info)
    GB.write_set_lua(os.path.join(GAME, "src", "server", "World", "GroundNorthPlan.luau"), "the northern countryside tiles + dressing", sets)
    with open(os.path.join(OUT, "plan.json"), "w") as fh:
        json.dump(dict(items=allitems), fh)


def kitio_merge(name, info):
    spec = importlib.util.spec_from_file_location("north_kitio", os.path.join(HERE, "..", "saucerton", "kitio.py"))
    kio = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(kio)
    kio.merge_kitinfo(name, {k: dict(tris=v["tris"], centre=v["centre"], size=v["size"]) for k, v in info.items()})


if __name__ == "__main__":
    main()
