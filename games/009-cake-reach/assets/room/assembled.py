#!/usr/bin/env python3
"""Render the assembled scene exactly as a real server built it (game 009). Owner: world-builder.

Input: the output of assets/room/assembled_dump.luau (luau_test.py on the newest main): every visible part's full
name, class, shape, CFrame, size and colour, at rest and holding the fork at full reach. Each MeshPart is drawn with
its real node mesh and maps (out/{room,walrus,chair,table,fork}_nodes.pkl) placed by its CFrame and scaled to its
Size; plain Parts are drawn as boxes, cylinders and balls in their colour (so any fallback still showing is obvious).
The camera is CamMath.frame (src/shared/CamMath.luau) at Config.CamFov.

  reviews/renders/assembled_rest.png    16:9, at rest
  reviews/renders/assembled_reach.png   16:9, holding the fork at full reach
  reviews/renders/assembled_phone.png   a landscape phone (19.5:9), at full reach, phone pixel size

    python3 games/009-cake-reach/assets/room/assembled.py <dump.txt>
"""
import os
import pickle
import re
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import kit as KT  # noqa: E402
from kit import C, K, V  # noqa: E402



class Packs(dict):     # loaded when first needed: all of them at once is too much memory
    def __contains__(self, k):
        return os.path.exists(os.path.join(C.OUT, f"{k}_nodes.pkl"))

    def __missing__(self, k):
        self[k] = pickle.load(open(os.path.join(C.OUT, f"{k}_nodes.pkl"), "rb"))
        return self[k]


PK = Packs()
SRC = os.path.join(C.GAME, "src", "shared")


def luau_box():
    s = open(os.path.join(SRC, "CamMath.luau")).read()
    m = re.search(r"CamMath.Box = \{ min = Vector3.new\(([^)]*)\), max = Vector3.new\(([^)]*)\)", s)
    lift = float(re.search(r"local LIFT = ([0-9.]+)", s).group(1))
    margin = float(re.search(r"local MARGIN = ([0-9.]+)", s).group(1))
    fov = float(re.search(r"CamFov = ([0-9.]+)", open(os.path.join(SRC, "Config.luau")).read()).group(1))
    return V(*map(float, m.group(1).split(","))), V(*map(float, m.group(2).split(","))), lift, margin, fov


def frame(aspect):
    bmin, bmax, lift, margin, fov = luau_box()
    c = (bmin + bmax) / 2
    hw, hh = (bmax[0] - bmin[0]) / 2, (bmax[1] - bmin[1]) / 2
    a = min(max(aspect, 0.5), 3)
    need = max(hh, hw / a) * margin
    dist = need / np.tan(np.radians(fov) / 2) + (bmax[2] - c[2])
    return V(c[0], c[1] + lift, bmax[2] + dist), c, fov


def parse(path):
    poses = {}
    for line in open(path, errors="replace"):
        line = line.strip()
        i = line.find("P|")
        if i < 0:
            continue
        f = line[i:].split("|")
        if len(f) < 10:
            continue
        _, tag, name, cls, shape, cf, size, col, tr, mid = f[:10]
        cf = np.array(list(map(float, cf.split(","))))
        poses.setdefault(tag, []).append(dict(name=name, cls=cls, shape=shape, pos=cf[:3], R=cf[3:].reshape(3, 3),
                                              size=np.array(list(map(float, size.split(",")))),
                                              col=np.array(list(map(float, col.split(",")))), tr=float(tr)))
    return poses


def pack_of(full):
    parts = full.split(".")
    leaf = parts[-1]
    if ".Scenery.Meshes." in full or any(p in ("RugSkin", "CakeSliceSkin", "PlateSkin") for p in parts):
        return "room", leaf
    if leaf in ("Rug", "CakeSlice", "Plate"):
        return "room", leaf
    for p, k in (("Chair", "chair"), ("Table", "table"), ("Fork", "fork")):
        if p in parts or (p + "Skin") in parts:
            return k, leaf
    if ".Mortimer." in full:
        return "walrus", leaf
    for who in ("prudence", "yuzu", "pip", "bartleby", "dolores"):
        if who in PK and f".{who.capitalize()}." in full:
            return who, leaf
    for k in PK:
        if leaf in PK[k]:
            return k, leaf
    return None, leaf


def _room_nodes_luau():
    out = {}
    num = r"(-?[0-9.]+)"
    pat = re.compile(rf"(\w+) = {{ c = Vector3.new\({num}, {num}, {num}\), s = Vector3.new\({num}, {num}, {num}\)")
    for m in pat.finditer(open(os.path.join(SRC, "Models", "RoomNodes.luau")).read()):
        out[m.group(1)] = (V(*map(float, m.group(2, 3, 4))), V(*map(float, m.group(5, 6, 7))))
    return out


OLD_ROOM = _room_nodes_luau()


def mesh_inst(nd, R, t, size, name):
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    ca, sa = (lo + hi) / 2, np.maximum(hi - lo, 1e-6)
    leaf = name.split(".")[-1]
    if ".Scenery.Meshes." in name and leaf in OLD_ROOM:
        # room art newer than the dump: keep the new node's own size, moved as the server moved the old one
        t = ca + (t - OLD_ROOM[leaf][0])
        size = sa
    k = np.where(sa < 1e-3, 1.0, size / sa)     # flat nodes (walls) report ~0 thickness: keep that axis as is
    v = ((nd["v"] - ca) * k) @ R.T + t
    n0 = nd["n"].copy()
    n0[np.linalg.norm(n0, axis=1) < 1e-6] = (0, 1, 0)     # a few degenerate vertices carry zero normals
    n = (n0 / k) @ R.T
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    tan = (nd["tan"][:, :3] * k) @ R.T
    if "w" in nd:        # an already render-ready flat node (FloorGaps)
        return dict(nd, name=name, v=v, n=n, tan=tan)
    out = dict(name=name, v=v, n=n, tan=tan, w=np.sign(nd["tan"][:, 3]), f=nd["f"], uv=nd["uv"],
               col=nd["rgb"].astype(np.float32) / 255, nrm=nd["nrm"].astype(np.float32) / 255 * 2 - 1,
               mr=nd["mr"].astype(np.float32) / 255, emissive=nd.get("emissive", 0.0), sheen=nd.get("sheen", 0.0))
    if nd.get("wrap"):
        out["wrap"] = True
    return out


def prim(p):
    s = p["size"] / 2
    if p["shape"] == "Ball":
        part = C.M.sphere((0, 0, 0), 1.0, 16, 10)
        v = part.v * s
    elif p["shape"] == "Cylinder":
        part = K.lathe([(0.0, -1), (1, -1), (1, 1), (0.0, 1)], 20, origin=(0, 0, 0), axis=(1, 0, 0))
        v = part.v * s
    elif p["shape"] == "Wedge":     # a WedgePart: full height at +Z, nothing at -Z
        part = K.rbox((0, 0, 0), (1, 1, 1), 0.001, 1)
        part.v[:, 1] = np.where(part.v[:, 1] > 0, part.v[:, 2], part.v[:, 1])
        v = part.v * s
    else:
        part = K.rbox((0, 0, 0), (1, 1, 1), 0.001, 1)
        v = part.v * s
    v = v @ p["R"].T + p["pos"]
    f = part.f
    nd = C.flat(p["name"], v, f, np.clip(p["col"], 0, 1), rough=0.7)
    if "Neon" in p["name"] or p["name"].split(".")[-1] in ("FireGlow", "Flame1", "Flame2", "Flame3"):
        nd["emissive"] = 2.0
    return nd


SHELL = {"WallBack", "WallLeft", "WallRight", "WainBack", "WainLeft", "WainRight", "Ceiling", "Trim", "Floor",
         "FloorGaps"}


def scene(parts):
    nodes, unknown = [], []
    for p in parts:
        leaf = p["name"].split(".")[-1]
        if p["cls"] == "MeshPart":
            k, nm = pack_of(p["name"])
            if k is None or nm not in PK[k]:
                unknown.append(p["name"])
                continue
            nd = mesh_inst(PK[k][nm], p["R"], p["pos"], p["size"], p["name"])
            if p["col"].min() < 0.995 and "col" in nd:
                nd["col"] = nd["col"] * p["col"].astype(np.float32)     # SurfaceAppearance.Color
        else:
            if leaf == "View":       # the SurfaceGui picture: draw the real view image
                vw = dict(PK["room"]["WindowView"])
                nodes.append(dict(vw, name="View"))
                continue
            nd = prim(p)
        nd["shadow_room"] = leaf in SHELL or ".Shell." in p["name"]
        nodes.append(nd)
    return nodes, unknown


def shoot(nodes, aspect, W, H, out, ss=int(os.environ.get("SS", 2)), shift=0.0):
    import importlib.util
    spec = importlib.util.spec_from_file_location("room_preview", os.path.join(HERE, "preview.py"))
    PV = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(PV)
    eye, tgt, fov = frame(aspect)
    eye, tgt = eye + V(shift, 0, 0), tgt + V(shift, 0, 0)     # CamMath.roomShift
    if os.environ.get("LOOK"):     # a portrait: "x,y,fov"
        lx, ly, fov = map(float, os.environ["LOOK"].split(","))
        eye, tgt = V(lx - 6, ly + 1.2, eye[2]), V(lx, ly, 0)
    im = KT.render(nodes, eye, tgt, W, H, fov=fov, lights=PV.lights(nodes), ss=ss,
                   dof=(np.linalg.norm(tgt - eye), 3.0, 2), grade=PV.grade, near=1.0, **PV.RENDER)
    im.save(os.path.join(C.REN, out))
    print("wrote", out, "eye", eye.round(2), "fov", fov)


def main(path):
    poses = parse(path)
    only = os.environ.get("ONLY")
    for tag, parts in poses.items():
        if only and tag != only:
            continue
        nodes, unknown = scene(parts)
        print(tag, len(parts), "parts;", len(unknown), "unknown meshes", unknown[:6])
        if tag[0] == "L" and tag[1:].isdigit():     # levels_dump.luau: every level at its start
            shoot(nodes, 16 / 9, int(os.environ.get("W", 960)), int(os.environ.get("H", 540)),
                  os.environ.get("OUT", f"level_{tag[1:]}.png"), shift=float(os.environ.get("SHIFT", 0)))
        elif tag[0] == "P" and tag[1:].isdigit():     # poses_dump.luau: the arm in several places
            shoot(nodes, 16 / 9, int(os.environ.get("W", 640)), int(os.environ.get("H", 360)),
                  os.environ.get("OUT", f"pose_{tag[1:]}.png"))
        elif tag in ("S1", "S2"):     # levels_dump.luau: the chair halfway to the telephone, and there
            shoot(nodes, 16 / 9, 960, 540, f"shimmy_{tag[1:]}.png", shift={"S1": 15.9, "S2": 21.0}[tag])
        elif tag == "rest":
            shoot(nodes, 16 / 9, int(os.environ.get("W", 1600)), int(os.environ.get("H", 900)), "assembled_rest.png")
        else:
            shoot(nodes, 16 / 9, 1600, 900, "assembled_reach.png")
            shoot(nodes, 19.5 / 9, 844, 390, "assembled_phone.png", ss=3)


if __name__ == "__main__":
    main(sys.argv[1])
