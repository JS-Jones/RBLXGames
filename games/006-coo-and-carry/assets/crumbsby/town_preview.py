#!/usr/bin/env python3
"""Assemble Crumbsby from the baked kit nodes + out/plan.json + the functional/landmark positions World uses, and
render review shots with assets/preview.py (textures as a TextureID MeshPart shows them).

    python3 games/006-coo-and-carry/assets/crumbsby/town_preview.py [--shots fly,street,market,top] [--out DIR]
"""
import argparse
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import preview  # noqa: E402
from kit import rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
C = np.array([0.0, 0.0, 850.0])
_cache = {}


def node(name):
    if name not in _cache:
        p = os.path.join(OUT, "nodes", name + ".pkl")
        if not os.path.exists(p):
            for d in ("nature", "ground", "scarecrow"):
                q = os.path.join(HERE, "..", d, "out", "nodes", name + ".pkl")
                if os.path.exists(q):
                    p = q
                    break
        with open(p, "rb") as fh:
            _cache[name] = pickle.load(fh)
    return _cache[name]


def town_nodes(with_ground=True):
    insts = []
    k = 0

    def add(name, pos, yaw=0.0, scale=1.0):
        nonlocal k
        k += 1
        insts.append(preview.inst(node(name), rotY(yaw), pos, scale, name=f"{name}#{k}"))
    with open(os.path.join(OUT, "plan.json")) as fh:
        plan = json.load(fh)
    nat = nature_nodes()
    for it in plan:
        if it["k"] == "nature":
            if it["n"] in nat:
                k += 1
                insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), (it["x"], it["y"], it["z"]), it["s"], name=f"{it['n']}#{k}"))
            continue
        add(it["n"], (it["x"], it["y"], it["z"]), it["r"], it["s"])
    # functional pieces (Layout.Template; Crumbsby's frame = world axes), turned about their pads to face FACE_AT
    for name, (x, z), pad in (("Stall", (-28, -6), (0, -5)), ("Chute", (28, -6), (0, 0)), ("Board", (0, 24), (0, 0))):
        base = C + [x, 0, z]
        padw = base + [pad[0], 0, pad[1]]
        yaw = face_yaw(padw)
        R = rotY(yaw)
        add(name, padw - R @ np.array([pad[0], 0, pad[1]]), yaw)
    for name, (x, z) in (("BellFrame", (0, -36)), ("Pile", (-50, 4))):
        add(name, C + [x, 0, z], 0.0)
    add("BellSwing", C + [0, 11, -36], 0.0)
    # bakery (Layout.Buildings.CrumbsbyBakery: local (40, 42) facing the centre)
    p = C + [40, 0, 42]
    d = C - p
    add("Bakery", p, math.degrees(math.atan2(-d[0], -d[2])))
    # clock tower at (-85, 0, 835), front (Pip's window) facing south
    tp = np.array([-85.0, 0, 835])
    for n in ("Base", "Shaft", "Belfry", "Faces", "Spire"):
        add("Tower" + n, tp, 180.0)
    for i, (nx, nz) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
        yaw = 180.0 + 90 * i
        R = rotY(yaw)
        fc = tp + R @ np.array([0, 78.0, -14.6])
        for hn, ang in (("TowerHandHour", -60.0), ("TowerHandMinute", 10.0)):
            k += 1
            nd = node(hn)
            a = math.radians(ang)
            Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
            insts.append(preview.inst(nd, R @ Rz, fc + R @ np.array([0, 0, -0.1 if hn.endswith("Hour") else -0.5]), name=f"{hn}#{k}"))
    sdir = os.path.join(HERE, "..", "scarecrow", "out", "nodes")
    if os.path.isdir(sdir):
        for fn in sorted(os.listdir(sdir)):
            with open(os.path.join(sdir, fn), "rb") as fh:
                k += 1
                insts.append(preview.inst(pickle.load(fh), rotY(180.0), (0, 0, 0), name=f"Scarecrow{k}"))
    if with_ground:
        gdir = os.path.join(HERE, "..", "ground", "out")
        tiles = sorted(f[:-4] for f in os.listdir(os.path.join(gdir, "nodes")) if f.startswith("Tile_"))
        for tn in tiles:
            with open(os.path.join(gdir, "nodes", tn + ".pkl"), "rb") as fh:
                insts.append(preview.inst(pickle.load(fh), name=tn))
        insts.append(preview.ground_disc(1400, color=(0.49, 0.77, 0.33), y=-0.05, center=C, n=60))
        with open(os.path.join(gdir, "plan.json")) as fh:
            gp = json.load(fh)
        nat = nature_nodes()
        for it in gp["items"] + town_trees():
            if it["n"] in nat:
                k += 1
                insts.append(preview.inst(nat[it["n"]], rotY(it["r"]), (it["x"], it["y"], it["z"]), it["s"], name=f"{it['n']}#{k}"))
    return insts


FACE_AT = np.array([150.0, 0, 1080.0])   # stall, chute and board fronts face the Roost Row / Windy Hill arrivals


def face_yaw(p):
    d = FACE_AT - p
    return math.degrees(math.atan2(-d[0], -d[2]))


def town_trees():
    return []


_nat = None


def nature_nodes():
    """The second builder's Nature pack (assets/nature/out/nature.glb, exported rot180) as preview nodes."""
    global _nat
    if _nat is not None:
        return _nat
    import trimesh
    _nat = {}
    path = os.path.join(HERE, "..", "nature", "out", "nature.glb")
    if not os.path.exists(path):
        return _nat
    sc = trimesh.load(path, force="scene")
    for name, geom in sc.geometry.items():
        node_name = name
        for nn in sc.graph.nodes_geometry:
            if sc.graph[nn][1] == name:
                node_name = nn
        v = np.asarray(geom.vertices, float).copy()
        v[:, [0, 2]] *= -1
        f = np.asarray(geom.faces)
        try:
            img = np.asarray(geom.visual.material.baseColorTexture.convert("RGBA"))
            uv = np.asarray(geom.visual.uv, float).copy()
            uv[:, 1] = 1 - uv[:, 1]
        except Exception:
            img = np.full((2, 2, 4), 200, np.uint8)
            uv = np.zeros((len(v), 2))
        n = preview.M.K.vertex_normals(v, f)
        _nat[node_name] = dict(name=node_name, v=v, f=f, n=n, uv=uv, rgba=img)
    return _nat


def view_tris(nodes, eye, fov_h=70.0, fov_v=44.0, far=1000.0):
    best = 0
    for h in range(8):
        a = math.radians(h * 45)
        f = np.array([math.sin(a), -0.25, math.cos(a)])
        f /= np.linalg.norm(f)
        r = np.cross(f, [0, 1.0, 0])
        r /= np.linalg.norm(r)
        u = np.cross(r, f)
        n = 0
        for nd in nodes:
            if nd["name"].startswith("_"):
                continue
            v = nd["v"]
            lo, hi = v.min(0), v.max(0)
            c, rad = (lo + hi) / 2, float(np.linalg.norm(hi - lo)) / 2
            d = c - eye
            z = d @ f
            if z < -rad or z - rad > far:
                continue
            if abs(d @ r) - rad > max(z, 0) * math.tan(math.radians(fov_h / 2)) or abs(d @ u) - rad > max(z, 0) * math.tan(math.radians(fov_v / 2)):
                continue
            n += len(nd["f"])
        best = max(best, n)
    return best


SHOTS = {
    "fly": ((-150, 175, 1090), (-10, 20, 820), 1600, 900, 55),
    "street": ((50, 6, 952), (8, 11, 862), 1600, 900, 62),
    "market": ((-4, 24, 800), (-24, 6, 846), 1600, 900, 58),
    "top": ((0, 700, 851), (0, 0, 850), 1200, 1200, 40),
    "lane": ((-30, 7, 985), (-2, 12, 868), 1600, 900, 62),
    "perch": ((8, 20, 900), (-20, 8, 820), 1600, 900, 62),
    "far": ((420, 330, 1450), (0, 30, 850), 1600, 900, 50),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="fly,street,market")
    ap.add_argument("--out", default=os.path.join(GAME, "reviews", "renders"))
    ap.add_argument("--prefix", default="crumbsby_v2_")
    a = ap.parse_args()
    nodes = town_nodes()
    tris = sum(len(n["f"]) for n in nodes if not n["name"].startswith("_"))
    print("town triangles (all placed meshes):", tris)
    print("in view from the plaza (worst of 8 headings, 70 deg phone frustum, <= 1000 studs):", view_tris(nodes, C + [0, 30, 0]))
    os.makedirs(a.out, exist_ok=True)
    for s in a.shots.split(","):
        eye, tgt, W, H, fov = SHOTS[s]
        im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=C + [0, 10, 0], shadow_ext=260, haze=0.0003)
        path = os.path.join(a.out, f"{a.prefix}{s}.png")
        im.save(path)
        print("wrote", path)


if __name__ == "__main__":
    main()
