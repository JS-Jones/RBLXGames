#!/usr/bin/env python3
"""Crumbsby kit (style.md v2 "Crumbsby"): the 5 house meshes, market set, props and plaza, one GLB, one node each.

    python3 games/006-coo-and-carry/assets/crumbsby/build.py [--only Cottage,Bakery] [--no-render] [--res 1024]

Frame: Roblox (+Y up, front = -Z, studs), every node's origin = its base centre (y 0). Writes out/crumbsby.glb,
out/nodes/<Name>.pkl (baked nodes, reused by the town preview) and out/info.json (per node: tris, size, centre).
The town palette (roof, trim, shutters, doors) is a parameter, so other towns reuse these builders.
"""
import argparse
import json
import os
import pickle
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import arch as A  # noqa: E402
import kit  # noqa: E402
import preview  # noqa: E402
from kit import PAL, rotY  # noqa: E402

OUT = os.path.join(HERE, "out")
TOWN = dict(roof=PAL["toast"], ridge=PAL["toastd"], trim=PAL["toastd"], shutter=PAL["toast"],
            doors=[PAL["postblue"], PAL["leaf"], PAL["bark"]], flowers=[PAL["rose"], PAL["cheese"], PAL["white"]])
FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)


def lean(deg_x=0.5, deg_z=0.3):
    kx, kz = np.tan(np.radians(deg_x)), np.tan(np.radians(deg_z))

    def f(v):
        v = v.copy()
        v[:, 0] += kx * v[:, 1]
        v[:, 2] += kz * v[:, 1]
        return v
    return f


# ------------------------------------------------------------------ houses
def cottage(T=TOWN):
    """1.5 storeys: honey-stone ground storey, jettied plaster upper with beams, steep gable (ridge along x),
    a gabled dormer, porch hood, gable-end chimney. 16 x 18 x 14."""
    nd = kit.Node("Cottage")
    W, D = 16.0, 14.0
    h1, ye, jet = 5.5, 10.6, 0.8
    hw, hd = W / 2, D / 2
    nd.box((0, 0.4, 0), (hw + 0.3, 0.4, hd + 0.3), "stone", None, 0.15, color=PAL["drystone"], course=0.8, block=1.6)
    nd.box((0, h1 / 2 + 0.4, 0), (hw, h1 / 2, hd), "stone", None, 0.2, color=PAL["honey"])
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.8, h1 + 0.4)
    zc = -jet / 2
    nd.box((0, (h1 + ye) / 2 + 0.2, zc), (hw + 0.1, (ye - h1) / 2 - 0.2, hd + jet / 2), "plaster", None, 0.15)
    ry = ye + (hd + jet / 2) * np.tan(np.radians(50))
    for sx in (-1, 1):
        x = sx * (hw + 0.1)
        nd.hullp([[x, ye, -hd - jet], [x, ye, hd], [x, ry - 0.4, zc], [x - sx * 0.6, ye, -hd - jet], [x - sx * 0.6, ye, hd],
                  [x - sx * 0.6, ry - 0.4, zc]], "plaster")
    for x in (-6.0, -2.0, 2.0, 6.0):
        nd.hullp([[x - 0.25, h1 + 0.4, -hd], [x + 0.25, h1 + 0.4, -hd], [x - 0.25, h1 + 0.4, -hd - jet], [x + 0.25, h1 + 0.4, -hd - jet],
                  [x - 0.25, h1 - 0.8, -hd], [x + 0.25, h1 - 0.8, -hd]], "wood", color=PAL["bark"], grain=1)
    zf = -hd - jet
    A.beams(nd, (0, h1 + 0.4, zf), FRONT, W + 0.2, ye - h1 - 0.2, posts=5, braces=[(0, "/"), (3, "\\")])
    A.beams(nd, (0, h1 + 0.4, hd), BACK, W + 0.2, ye - h1 - 0.2, posts=4, braces=[(1, "x")])
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.beams(nd, (sx * (hw + 0.1), h1 + 0.4, zc), n, D + jet, ye - h1 - 0.2, posts=3, braces=[(0, "/"), (1, "\\")])
        nd.seg((sx * (hw + 0.22), ye, zc), (sx * (hw + 0.22), ry - 1.2, zc), 0.42, "wood", color=PAL["bark"])
    # upper windows between the posts, ground: shuttered window + arched door
    for x in (-2.0, 2.0):
        A.win(nd, (x, h1 + 1.3, zf), FRONT, 2.2, 2.3, mull=(1, 1), sill="wood", sill_col=PAL["white"])
    A.win(nd, (-3.6, 2.3, -hd), FRONT, 2.6, 2.6, shutter=T["shutter"], flowers=T["flowers"], mull=(1, 1))
    A.doorway(nd, (3.4, 0.8, -hd), FRONT, 2.8, 4.6, color=T["doors"][0])
    A.win(nd, (2.5, 2.3, hd), BACK, 2.6, 2.6, shutter=T["shutter"], mull=(1, 1))
    A.win(nd, (-2.0, h1 + 1.3, hd), BACK, 2.2, 2.3, mull=(1, 1), sill="wood", sill_col=PAL["white"])
    A.win(nd, (-(hw + 0.1), ye + 1.4, zc), LEFT, 1.8, 2.0, mull=(1, 0), sill="wood", sill_col=PAL["white"])
    # porch hood over the door (lean-to off the jetty beam)
    A.gable_roof(nd, 3.6, 0.01, h1 + 0.25, 35, o=1.5, og=0.3, t=(3.4, 0, zf - 0.05), color=T["roof"], ridge=T["ridge"],
                 sides=(-1,), barge=False, slipped=0, ridge_cap=False)
    for sx in (-1, 1):
        x = 3.4 + sx * 1.6
        nd.hullp([[x - 0.15, h1 + 0.3, zf], [x + 0.15, h1 + 0.3, zf], [x - 0.15, h1 + 0.3, zf - 1.2], [x + 0.15, h1 + 0.3, zf - 1.2],
                  [x - 0.15, h1 - 0.9, zf], [x + 0.15, h1 - 0.9, zf]], "wood", color=PAL["bark"], grain=1)
    # roof (ridge along x), dormer on the front slope, gutters, chimney at the right gable end
    yr = A.gable_roof(nd, W + 0.2, hd + jet / 2, ye, 50, o=1.0, og=0.9, t=(0, 0, zc), color=T["roof"], ridge=T["ridge"],
                      moss_side=1, soot=(9.4, 0, 1.0), seed=3)
    dz0 = zc - (hd + jet / 2) + 1.9
    dy0 = ye + 1.9 * np.tan(np.radians(50))
    nd.box((-3.6, dy0 + 1.2, dz0 + 2.2), (1.9, 1.7, 2.4), "plaster", None, 0.12)
    gy = dy0 + 2.9
    nd.hullp([[-3.6 + sx * 1.9, gy, dz0 - 0.2 + dz] for sx in (-1, 1) for dz in (0, 0.5)]
             + [[-3.6, gy + 1.9 * np.tan(np.radians(48)) - 0.3, dz0 - 0.2 + dz] for dz in (0, 0.5)], "plaster")
    A.win(nd, (-3.6, dy0 + 0.2, dz0 - 0.2), FRONT, 1.7, 1.7, mull=(1, 0), sill="wood", sill_col=PAL["white"])
    A.gable_roof(nd, 4.6, 1.9, dy0 + 2.9, 48, o=0.5, og=0.45, R=rotY(90), t=(-3.6, 0, dz0 + 2.0), color=T["roof"],
                 ridge=T["ridge"], seed=5, slipped=0)
    for sz in (-1, 1):
        z = zc + sz * (hd + jet / 2 + 1.0)
        nd.cyl((-hw - 0.9, ye - 1.25, z), 0.28, W + 1.8, "metal", kit.rotZ(-90), 8, 0.05, color=A.C_LEAD)
    A.chimney(nd, hw + 1.3, 1.0, 2.4, 2.8, 0.0, yr + 2.6, y_roof=None, pots=2)
    A.flush(nd)
    return nd


import houses as H  # noqa: E402
import market as MK  # noqa: E402
import props as P  # noqa: E402
import tower as TW  # noqa: E402

# name -> (builder, bake options)
HOUSE = dict(res=1024)
PROP = dict(res=512, maxd=2.5)
BUILDERS = {
    "Cottage": (lambda: cottage(TOWN), HOUSE),
    "Townhouse": (lambda: H.townhouse(TOWN), HOUSE),
    "Terrace": (lambda: H.terrace(TOWN), HOUSE),
    "Bakery": (lambda: H.bakery(TOWN), HOUSE),
    "Corner": (lambda: H.corner(TOWN), HOUSE),
    "Stall": (lambda: MK.stall(TOWN), dict(res=1024, maxd=3)),
    "Pile": (lambda: MK.pile(TOWN), dict(res=1024, maxd=3)),
    "Chute": (lambda: MK.chute(TOWN), dict(res=1024, maxd=3)),
    "Board": (lambda: MK.board(TOWN), PROP),
    "BellFrame": (lambda: MK.bell_frame(TOWN), PROP),
    "BellSwing": (lambda: P.bell_swing2(TOWN), dict(res=256, ground=None, maxd=1.5)),
    "VegPlot": (lambda: P.veg_plot(TOWN), dict(res=512, maxd=2)),
    "FlowerBed": (lambda: P.flower_bed(TOWN), dict(res=256, maxd=2)),
    "Tufts": (lambda: P.tufts(TOWN), dict(res=128, maxd=1.5, ao=0.15)),
    "Lamp": (lambda: P.lamp(TOWN), PROP),
    "Barrel": (lambda: P.barrel(TOWN), dict(res=256, maxd=2)),
    "Bench": (lambda: P.bench(TOWN), PROP),
    "Well": (lambda: P.well(TOWN), PROP),
    "Planter": (lambda: P.planter(TOWN), dict(res=256, maxd=2)),
    "Handcart": (lambda: P.handcart(TOWN), PROP),
    "BreadRack": (lambda: P.bread_rack(TOWN), PROP),
    "Sacks": (lambda: P.sacks(TOWN), dict(res=256, maxd=2)),
    "Churn": (lambda: P.churn(TOWN), dict(res=128, maxd=2)),
    "Firewood": (lambda: P.firewood(TOWN), dict(res=256, maxd=2)),
    "CrateStack": (lambda: P.crate_stack(TOWN), PROP),
    "Fence": (lambda: P.fence(TOWN), dict(res=256, maxd=2)),
    "Hedge": (lambda: P.hedge(TOWN), dict(res=512, maxd=2)),
    "SafePole": (lambda: P.safe_pole(TOWN), dict(res=256, maxd=2)),
    "Bunting": (lambda: P.bunting(TOWN), dict(res=512, ground=None, ao=0.0)),
    "Plaza": (lambda: P.plaza(TOWN), dict(res=2048, maxd=3, rays=4, ao=0.2, wobble=0.0, lean=False)),
    "Lane": (lambda: P.lane(TOWN), dict(res=1024, maxd=2, rays=4, ao=0.2, wobble=0.0, lean=False)),
}
for _n, _fn in TW.NODES.items():
    BUILDERS["Tower" + _n] = ((lambda f=_fn: f(TOWN)), dict(res=2048 if _n in ("Base", "Shaft", "Belfry", "Spire") else 512,
                                                          maxd=6, lean=False, wobble=0.04,
                                                          ground=None if _n.startswith("Hand") else 0.0))
SETS = {
    "crumbsby": [n for n in BUILDERS if not n.startswith("Tower")],
    "clocktower": [n for n in BUILDERS if n.startswith("Tower")],
}


# ------------------------------------------------------------------ io
def save(nd):
    os.makedirs(os.path.join(OUT, "nodes"), exist_ok=True)
    with open(os.path.join(OUT, "nodes", nd["name"] + ".pkl"), "wb") as fh:
        pickle.dump(nd, fh)


def load(name):
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
        return pickle.load(fh)


def export_sets():
    for set_name, names in SETS.items():
        nodes = [load(n) for n in names if os.path.exists(os.path.join(OUT, "nodes", n + ".pkl"))]
        tris = kit.export(nodes, os.path.join(OUT, set_name + ".glb"))
        info = {}
        for nd in nodes:
            lo, hi = nd["v"].min(0), nd["v"].max(0)
            info[nd["name"]] = dict(tris=int(len(nd["f"])), centre=[round(float(x), 3) for x in (lo + hi) / 2],
                                    size=[round(float(x), 3) for x in hi - lo])
            assert len(nd["f"]) <= 20000, nd["name"]
        with open(os.path.join(OUT, set_name + ".json"), "w") as fh:
            json.dump(info, fh, indent=1)
        print(f"{set_name}.glb: {len(nodes)} nodes, {tris} tris, {os.path.getsize(os.path.join(OUT, set_name + '.glb')) / 1e6:.1f} MB")
    write_kit_info()


def merge_kitinfo(set_name, info):
    """Replace (or append) only `set_name`'s block in src/shared/Models/KitInfo.luau (other builders' sets stay)."""
    import re
    path = os.path.join(HERE, "..", "..", "src", "shared", "Models", "KitInfo.luau")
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


def write_kit_info():
    """Merge this builder's exported sets (crumbsby, clocktower, ground, scarecrow, millwhistle, windmill) into
    KitInfo.luau, set by set."""
    for d in ("crumbsby", "ground", "scarecrow", "millwhistle"):
        folder = os.path.join(HERE, "..", d, "out")
        if not os.path.isdir(folder):
            continue
        for fn in sorted(os.listdir(folder)):
            if fn.endswith(".json") and not fn.startswith("plan") and fn != "paths.json":
                with open(os.path.join(folder, fn)) as fh:
                    merge_kitinfo(fn[:-5], json.load(fh))


def preview_one(nd, path):
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    c = (lo + hi) / 2
    s = float(np.max(hi - lo))
    g = preview.ground_disc(s * 1.6)
    ims = []
    for eye, lab in (((-0.9, 0.45, -1.1), "front 3/4"), ((1.0, 0.7, 0.8), "back 3/4"), ((-0.3, 3.2, -0.9), "flying height")):
        e = c + np.array(eye) * s * 1.25
        ims.append(preview.render([preview.inst(nd), g], e, c, 800, 600, 50, shadow_center=c, shadow_ext=s * 1.2))
    from PIL import Image
    out = Image.new("RGB", (2400, 600))
    for i, im in enumerate(ims):
        out.paste(im, (800 * i, 0))
    out.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--export", action="store_true", help="write out/<set>.glb + out/<set>.json from the saved nodes")
    a = ap.parse_args()
    names = [n for n in a.only.split(",") if n] or list(BUILDERS)
    if a.only == "none":
        names = []
    os.makedirs(OUT, exist_ok=True)
    for n in names:
        t0 = time.time()
        fn, o = BUILDERS[n]
        node = fn()
        node.name = n
        tris = node.tris()
        nd = kit.bake(node, o.get("res", 1024), ground=o.get("ground", 0.0), ao_strength=o.get("ao", 0.36), rays=o.get("rays", 10),
                      maxd=o.get("maxd", 5.0), wobble=o.get("wobble", 0.05), deform=lean() if o.get("lean", True) else None)
        save(nd)
        print(f"{n}: {tris} tris, bbox {np.round(nd['v'].max(0) - nd['v'].min(0), 1)}, {time.time() - t0:.1f}s", flush=True)
        if not a.no_render:
            os.makedirs(os.path.join(HERE, "previews"), exist_ok=True)
            preview_one(nd, os.path.join(HERE, "previews", f"{n}.png"))
    if a.export:
        export_sets()


if __name__ == "__main__":
    main()
