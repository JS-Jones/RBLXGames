#!/usr/bin/env python3
"""K.O. Nozzle boss generator (game 003): SDF + marching cubes for the organic nodes, lathe / sweep / rounded-box
hardware, xatlas UVs, numpy+PIL baked colour / normal / roughness-metalness maps, one GLB with 14 nodes.

Run from anywhere:
    python3 games/003-vacuum-champ/assets/boss/build_boss.py            # build every node, GLB + previews
    python3 .../build_boss.py --nodes Head,Torso                        # rebuild only these (others from cache)
    python3 .../build_boss.py --render-only                             # re-render previews from the cache
Outputs (gitignored, regenerate any time): assets/boss/out/{boss.glb, pivots.json, preview.png, nodes/*.pkl}.
Authored in the Roblox frame (+Y up, facing -Z, studs, crawl pose). Export negates Z and flips the winding because
Roblox's glTF import mirrors Z (design/mesh-pipeline.md), so the model lands exactly as authored.
"""
import argparse
import json
import os
import pickle
import sys
import time

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "..", "scripts"))

import anatomy as A  # noqa: E402
import bake  # noqa: E402
import hardware as HWm  # noqa: E402
import meshkit as K  # noqa: E402
import sdf  # noqa: E402
from mesh_glb import Mesh, write_glb  # noqa: E402
from render import render  # noqa: E402

OUT = os.path.join(HERE, "out")

# name: (kind, triangle budget, marching-cubes res, texture res)
SKIN_NODES = {
    "Head": ("head", 18000, 0.03, 1024), "Torso": ("skin", 16000, 0.05, 1024), "Legs": ("skin", 12000, 0.055, 1024),
    "UpperArmL": ("skin", 7000, 0.04, 512), "UpperArmR": ("skin", 7000, 0.04, 512),
    "ForearmL": ("skin", 7000, 0.035, 512), "ForearmR": ("skin", 7000, 0.035, 512),
}
HW_NODES = {"VacBody": 1024, "Bin": 512, "Dust": 512, "Wand": 1024, "Wheels": 512, "GloveL": 512, "GloveR": 512}
ORDER = ["Torso", "Legs", "Head", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "GloveL", "GloveR", "VacBody",
         "Bin", "Dust", "Wand", "Wheels"]

# joints: child -> (parent, pivot, kind). Root is the code-made anchor Part (Motor6D base).
JOINTS = {
    "Legs": ("Root", A.AXLE, "Axle"), "Torso": ("Legs", A.HIP, "Hip"), "Head": ("Torso", A.NECK, "Neck"),
    "UpperArmL": ("Torso", A.SH(-1), "ShoulderL"), "UpperArmR": ("Torso", A.SH(1), "ShoulderR"),
    "ForearmL": ("UpperArmL", A.EL(-1), "ElbowL"), "ForearmR": ("UpperArmR", A.EL(1), "ElbowR"),
    "GloveL": ("ForearmL", None, "Weld"), "GloveR": ("ForearmR", None, "Weld"),
    "VacBody": ("Torso", None, "Weld"), "Bin": ("Torso", None, "Weld"), "Dust": ("Torso", None, "Weld"),
    "Wand": ("Torso", A.INLET, "Inlet"), "Wheels": ("Root", A.AXLE, "Spin"),
}


def build_skin(ctx, name):
    kind, budget, res, tex = SKIN_NODES[name]
    lo, hi = A.BBOX[name]
    field = A.node_field(ctx.tree, name)
    v, f = K.from_sdf(field, lo, hi, res, K.SKIN)
    hwp = HWm.leg_hardware() if name == "Legs" else None
    v, f = K.clean_organic(v, f, budget - (hwp.tris() if hwp else 0), smooth=6)
    p = K.Part(v, f, K.SKIN, (0, 1, 0))
    p.n = K.vertex_normals(p.v, p.f)
    if hwp:
        p = K.merge([p, hwp])
    return p, kind, tex


def build_hw(name):
    side = None
    if name == "VacBody":
        p = HWm.vac_body()
    elif name == "Bin":
        p = HWm.bin_shell()
    elif name == "Dust":
        p = HWm.dust()
    elif name == "Wand":
        p = HWm.wand()
    elif name == "Wheels":
        p = HWm.wheels()
    else:
        side = -1 if name == "GloveL" else 1
        p = HWm.glove(side)
    return p, side


def build_node(ctx, name):
    t0 = time.time()
    side = None
    if name in SKIN_NODES:
        p, kind, tex = build_skin(ctx, name)
    else:
        p, side = build_hw(name)
        kind, tex = "hw", HW_NODES[name]
    p = K.unwrap(p, tex)
    p.tan = K.tangents(p.v, p.f, p.n, p.uv)
    col, nrm, mr = bake.bake(ctx, p, tex, kind, side)
    node = dict(name=name, v=p.v, f=p.f, n=p.n, tan=p.tan, uv=p.uv, col=col, nrm=nrm, mr=mr,
                skin=kind in ("skin", "head"))
    print(f"  {name}: {len(p.f)} tris, {tex}px, {time.time() - t0:.1f}s", flush=True)
    return node


def save_node(node):
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    with open(os.path.join(OUT, "nodes", node["name"] + ".pkl"), "wb") as fh:
        pickle.dump(node, fh)


def load_nodes():
    out = []
    for n in ORDER:
        with open(os.path.join(OUT, "nodes", n + ".pkl"), "rb") as fh:
            out.append(pickle.load(fh))
    return out


def as_float(node):
    nd = dict(node)
    nd["col"] = node["col"].astype(np.float32) / 255
    nd["nrm"] = node["nrm"].astype(np.float32) / 255
    nd["mr"] = node["mr"].astype(np.float32) / 255
    return nd


# ---------------- export ----------------
def export(nodes, path):
    parts = []
    for nd in nodes:
        v = nd["v"].copy()
        n = nd["n"].copy()
        t = nd["tan"].copy()
        v[:, 2] *= -1
        n[:, 2] *= -1
        t[:, 2] *= -1
        t[:, 3] *= -1
        m = Mesh(v, nd["f"][:, ::-1].copy(), uv=nd["uv"], png=bake.png(nd["col"]))
        m.nrm = n
        if nd["name"] != "Bin":          # Bin stays colour-only (TextureID) so Transparency behaves
            m.tan = t
            m.normal_png = bake.png(nd["nrm"])
            m.mr_png = bake.png(nd["mr"])
        parts.append((nd["name"], m))
    tris = write_glb(path, parts)
    return tris


def pivots_json():
    out = {"frame": "Roblox studs, crawl pose, facing -Z, origin = floor under the body centre",
           "joints": {}, "codeParts": {
               "Root": {"size": [15, 20, 26], "pos": [0, 10, -3]},
               "Leds": [[-3.2, 0.42, -15.42], [0, 0.42, -15.42], [3.2, 0.42, -15.42]],
               "ToothGlow": (A.HEADC + A.TOOTH_LOCAL * A.HS + np.array([0, 0, -0.05])).round(3).tolist(),
               "VentGlow": [0, 12.4, 7.47]}}
    for child, (parent, piv, kind) in JOINTS.items():
        out["joints"][child] = {"part0": parent, "kind": kind, "pivot": None if piv is None else np.round(piv, 3).tolist()}
    return out


# ---------------- poses (preview only; the game drives Motor6D.Transform) ----------------
def pose_mats(pose):
    """pose: joint kind -> pitch degrees (+ = nose up, about +X through the pivot). Returns name -> (R, t)."""
    M = {"Root": (np.eye(3), np.zeros(3))}

    def get(name):
        if name in M:
            return M[name]
        parent, piv, kind = JOINTS[name]
        Rp, tp = get(parent)
        deg = pose.get(kind, 0.0)
        if piv is None or deg == 0:
            R, t = np.eye(3), np.zeros(3)
        else:
            R = sdf.rot((1, 0, 0), deg).astype(np.float64)
            t = piv - R @ piv
        M[name] = (Rp @ R, Rp @ t + tp)
        return M[name]
    for n in ORDER:
        get(n)
    return M


CRAWL = {}
PUNCH = {"Axle": 23, "Hip": 45, "Neck": -55, "ShoulderR": -65, "ElbowR": 150, "ShoulderL": 22, "ElbowL": 0, "Inlet": -68}


def led_nodes():
    out = []
    for x in (-3.2, 0.0, 3.2):
        p = K.rbox((x, 0.42, -15.42), (0.38, 0.16, 0.08), 0.04, 2, K.RED)
        uv = np.zeros((len(p.v), 2)) + 0.5
        out.append(dict(name="Led", v=p.v, f=p.f, n=p.n, tan=np.tile([1.0, 0, 0, 1], (len(p.v), 1)), uv=uv,
                        col=np.ones((4, 4, 3), np.float32), nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                        mr=np.ones((4, 4, 3), np.float32), emissive=1.6))
    return out


def player_node():
    p = K.merge([K.rbox((-12, 2.5, -15), (1, 1, 0.5), 0.05, 1, K.RED), K.rbox((-12, 4.25, -15), (0.6, 0.6, 0.6), 0.05, 1, K.RED),
                 K.rbox((-12, 0.0, -15), (0.95, 1.5, 0.45), 0.05, 1, K.RED)])
    p.v[:, 1] += 0.0
    return dict(name="Player", v=p.v, f=p.f, n=p.n, tan=np.tile([1.0, 0, 0, 1], (len(p.v), 1)), uv=np.zeros((len(p.v), 2)) + 0.5,
                col=np.tile([0.25, 0.5, 0.9], (4, 4, 1)).astype(np.float32), nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                mr=np.tile([1, 0.6, 0], (4, 4, 1)).astype(np.float32))


def previews(nodes, path, scale=1.0):
    nodes = [as_float(n) for n in nodes]
    extra = led_nodes()
    pl = player_node()
    pl["v"] = pl["v"] + [0, 1.5, 0]

    def scene(pose, gloves):
        M = pose_mats(pose)
        ns = []
        for n in nodes:
            n = dict(n)
            if n["name"].startswith("Glove") and not gloves:
                n["hidden"] = True
            ns.append(n)
        for e in extra:
            ns.append(e)
            M[e["name"]] = M["Wand"]
        ns.append(pl)
        M["Player"] = (np.eye(3), np.zeros(3))
        return ns, M
    s = scale
    views = [
        (scene(CRAWL, False), (-25, 9.5, -36), (0.5, 8.6, -4), 36, "Crawl, the reference's 3/4 camera (blue = 5-stud player)", (1100, 900)),
        (scene(CRAWL, False), (-4.6, 15.3, -23.5), (-0.25, 14.85, -12.8), 21, "Face close-up: our own sculpt and mark", (700, 900)),
        (scene(PUNCH, True), (-40, 13, -18), (0, 14, 1), 44, "Rear-up punch: gloves on (jab + guard)", (1800, 760)),
    ]
    try:
        fnt = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(22 * s))
    except OSError:
        fnt = None
    ims = []
    for (ns, M), eye, tgt, fov, lab, (W, H) in views:
        W, H = int(W * s), int(H * s)
        t0 = time.time()
        im = Image.fromarray(render(ns, M, eye, tgt, W, H, fov))
        print(f"  render {lab[:20]}: {time.time() - t0:.1f}s", flush=True)
        d = ImageDraw.Draw(im)
        d.text((16, 14), lab, fill=(255, 255, 255), font=fnt, stroke_width=2, stroke_fill=(40, 20, 10))
        ims.append(im)
    canvas = Image.new("RGB", (int(1800 * s), int(1660 * s)))
    canvas.paste(ims[0], (0, 0))
    canvas.paste(ims[1], (int(1100 * s), 0))
    canvas.paste(ims[2], (0, int(900 * s)))
    canvas.save(path)
    return ims


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--nodes", default="")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--scale", type=float, default=1.0)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    if not a.render_only:
        want = [n for n in a.nodes.split(",") if n] or ORDER
        have = {n for n in ORDER if os.path.exists(os.path.join(OUT, "nodes", n + ".pkl"))}
        todo = [n for n in ORDER if n in want or n not in have]
        print("building", todo, flush=True)
        t0 = time.time()
        ctx = bake.Ctx()
        print(f"  ctx {time.time() - t0:.1f}s", flush=True)
        for n in todo:
            save_node(build_node(ctx, n))
    nodes = load_nodes()
    total = sum(len(n["f"]) for n in nodes)
    print("triangles per node:", {n["name"]: len(n["f"]) for n in nodes}, "total", total)
    for n in nodes:
        assert len(n["f"]) <= 20000, n["name"]
    tris = export(nodes, os.path.join(OUT, "boss.glb"))
    with open(os.path.join(OUT, "pivots.json"), "w") as fh:
        json.dump(pivots_json(), fh, indent=1)
    print(f"boss.glb: {tris} tris, {os.path.getsize(os.path.join(OUT, 'boss.glb')) / 1e6:.1f} MB")
    if not a.no_render:
        previews(nodes, os.path.join(OUT, "preview.png"), a.scale)


if __name__ == "__main__":
    main()
