"""Shared build plumbing for the north towns' kits (Saucerton, Rindleford; towns B builder): bake a dict of node
builders, save/load baked nodes, export one GLB per set (kit.export), write the set's bbox json, merge the set's rows
into src/shared/Models/KitInfo.luau (only this set's block is replaced; other sets' rows are left exactly as they
are), and a 3-view preview per node."""
import json
import os
import pickle
import re
import sys
import time

import numpy as np

ASSETS = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, ASSETS)
import kit  # noqa: E402
import preview  # noqa: E402

GAME = os.path.abspath(os.path.join(ASSETS, ".."))
KITINFO = os.path.join(GAME, "src", "shared", "Models", "KitInfo.luau")


def lean(deg_x=0.5, deg_z=0.3):
    kx, kz = np.tan(np.radians(deg_x)), np.tan(np.radians(deg_z))

    def f(v):
        v = v.copy()
        v[:, 0] += kx * v[:, 1]
        v[:, 2] += kz * v[:, 1]
        return v
    return f


def save(out, nd):
    os.makedirs(os.path.join(out, "nodes"), exist_ok=True)
    with open(os.path.join(out, "nodes", nd["name"] + ".pkl"), "wb") as fh:
        pickle.dump(nd, fh)


def load(out, name):
    with open(os.path.join(out, "nodes", name + ".pkl"), "rb") as fh:
        return pickle.load(fh)


def bake_one(name, fn, o):
    node = fn()
    node.name = name
    tris = node.tris()
    nd = kit.bake(node, o.get("res", 1024), ground=o.get("ground", 0.0), ao_strength=o.get("ao", 0.36), rays=o.get("rays", 10),
                  maxd=o.get("maxd", 5.0), wobble=o.get("wobble", 0.05), deform=lean() if o.get("lean", True) else None)
    return nd, tris


def bake_all(builders, names, out, previews=None):
    for n in names:
        t0 = time.time()
        fn, o = builders[n]
        nd, tris = bake_one(n, fn, o)
        save(out, nd)
        print(f"{n}: {tris} tris, bbox {np.round(nd['v'].max(0) - nd['v'].min(0), 1)}, {time.time() - t0:.1f}s", flush=True)
        if previews:
            os.makedirs(previews, exist_ok=True)
            preview_one(nd, os.path.join(previews, f"{n}.png"))


def export_set(out, set_name, names):
    nodes = [load(out, n) for n in names]
    tris = kit.export(nodes, os.path.join(out, set_name + ".glb"))
    info = {}
    for nd in nodes:
        assert len(nd["f"]) <= 20000, nd["name"]
        lo, hi = nd["v"].min(0), nd["v"].max(0)
        info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                size=[round(float(x), 3) for x in hi - lo])
    with open(os.path.join(out, set_name + ".json"), "w") as fh:
        json.dump(info, fh, indent=1)
    print(f"{set_name}.glb: {len(nodes)} nodes, {tris} tris, {os.path.getsize(os.path.join(out, set_name + '.glb')) / 1e6:.1f} MB")
    merge_kitinfo(set_name, info)
    return info


def merge_kitinfo(set_name, info):
    """Replace (or append) only `set_name`'s block in KitInfo.luau."""
    with open(KITINFO) as fh:
        src = fh.read()
    rows = [f"\t{set_name} = {{"]
    for n, i in info.items():
        c, s = i["centre"], i["size"]
        rows.append(f"\t\t{n} = {{ c = Vector3.new({c[0]}, {c[1]}, {c[2]}), s = Vector3.new({s[0]}, {s[1]}, {s[2]}), t = {i['tris']} }},")
    rows.append("\t},")
    block = "\n".join(rows) + "\n"
    pat = re.compile(r"^\t" + re.escape(set_name) + r" = \{\n.*?^\t\},\n", re.S | re.M)
    if pat.search(src):
        src = pat.sub(lambda _m: block, src, count=1)
    else:
        k = src.rstrip().rfind("}")
        src = src[:k] + block + "}\n"
    with open(KITINFO, "w") as fh:
        fh.write(src)


def preview_one(nd, path):
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    c = (lo + hi) / 2
    s = float(np.max(hi - lo))
    g = preview.ground_disc(s * 1.6)
    ims = []
    for eye in ((-0.9, 0.45, -1.1), (1.0, 0.7, 0.8), (-0.3, 3.2, -0.9)):
        e = c + np.array(eye) * s * 1.25
        ims.append(preview.render([preview.inst(nd), g], e, c, 800, 600, 50, shadow_center=c, shadow_ext=s * 1.2))
    from PIL import Image
    out = Image.new("RGB", (2400, 600))
    for i, im in enumerate(ims):
        out.paste(im, (800 * i, 0))
    out.save(path)
