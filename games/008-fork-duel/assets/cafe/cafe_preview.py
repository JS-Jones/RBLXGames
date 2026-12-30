"""Cafe previews (game 008): the props, and the duel table from the duel camera with the real fork and cake meshes.
Writes reviews/renders/cafe_props.png and duel_view.png."""
import os
import pickle
import sys

import numpy as np

import common as C

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fork"))
T = C.T
TOP_H = 3.0


def table_insts(by, origin=(0, 0, 0)):
    o = np.asarray(origin, float)
    out = [C.inst(by["Cloth"], t=o), C.inst(by["TableRim"], t=o), C.inst(by["TableBase"], t=o)]
    for side, sg in ((1, -1), (2, 1)):
        out.append(C.inst(by["Plate"], t=o + [0, 0.0, sg * 8.75], tint=T["Side1"] if side == 1 else T["Side2"]))
        R = C.rot((0, 1, 0), 0 if side == 2 else 180)   # chair faces -Z: side 2 (at +z) faces -z already
        cpos = o + [0, -TOP_H, sg * 12]
        out.append(C.inst(by["ChairFrame"], R, cpos))
        out.append(C.inst(by["ChairCushion"], R, cpos, tint=T["Side1"] if side == 1 else T["Side2"]))
    return out


def floor(y=-TOP_H, s=40):
    return C.box("_floor", (0, y - 0.05, 0), (s * 2, 0.1, s * 2), T["Floor"], rough=0.8)


def props(nodes):
    by = {nd["name"]: nd for nd in nodes}
    tiles = []
    sc = table_insts(by) + [floor()]
    tiles.append(C.label(C.render(sc, (17, 11, -16), (0, -1, 0), 900, 600, 50, shadow_ext=18, ss=2), "Duel table and chairs"))
    ch = [C.inst(by["ChairFrame"], C.rot((0, 1, 0), 200)), C.inst(by["ChairCushion"], C.rot((0, 1, 0), 200), tint=T["Side2"]),
          C.box("_f", (0, -0.05, 0), (12, 0.1, 12), T["Floor"], rough=0.8)]
    tiles.append(C.label(C.render(ch, (4.5, 4.2, -5.5), (0, 2.2, 0), 900, 600, 40, shadow_ext=4, ss=2), "Bistro chair"))
    items = [C.inst(by["Stand"], t=(-3, 0, 0)), C.inst(by["Mug"], t=(0.2, 0, -0.6)), C.inst(by["Jar"], t=(1.6, 0, 0.4), tint=T["Mint"]),
             C.inst(by["Plate"], t=(0, 0, 1.6), tint=T["Side1"]), C.inst(by["Dome"], t=(-3, 0, 0)), C.inst(by["Shade"], t=(3.6, 1.6, 0)), C.inst(by["Bulb"], t=(3.6, 1.6, 0)),
             C.box("_c", (0, -0.1, 0), (14, 0.2, 8), C.rgb(250, 244, 236), rough=0.3)]
    tiles.append(C.label(C.render(items, (2, 4.5, -8), (0.2, 1.0, 0), 900, 600, 45, shadow_ext=7, ss=2), "Counter pieces"))
    tiles.append(duel_view(by))
    C.sheet(tiles, 2, os.path.join(C.REN, "cafe_props.png"))
    print("-> reviews/renders/cafe_props.png")


def duel_view(by, path=None):
    import importlib.util
    fdir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "fork")
    spec = importlib.util.spec_from_file_location("build", os.path.join(fdir, "build.py"))
    FB = importlib.util.module_from_spec(spec)
    saved = sys.modules.get("build")
    sys.modules["build"] = FB
    spec.loader.exec_module(FB)
    import fork_preview as FP
    if saved is not None:
        sys.modules["build"] = saved
    fork_nodes = pickle.load(open(os.path.join(C.OUT, "fork_nodes.pkl"), "rb"))
    cake_nodes = {nd["name"]: nd for nd in pickle.load(open(os.path.join(C.OUT, "cake_nodes.pkl"), "rb"))}
    sc = table_insts(by) + [floor()]
    sc += FP.avatar(-12, 1, shirt=C.rgb(90, 180, 130))
    sc += FP.avatar(12, -1, shirt=C.rgb(240, 200, 80))
    sc += FP.fork_at(fork_nodes, (1.3, 1.7, -11), (0.9, 0.05, -0.6), T["Side1"])
    sc += FP.fork_at(fork_nodes, (-1.3, 1.7, 11), (-0.8, 0.05, 2.9), T["Side2"])
    for n, tint in (("Body", T["Frosting"]), ("Glaze", C.rgb(214, 40, 90)), ("Cream", None), ("Fruit", None)):
        sc.append(C.inst(cake_nodes[n], t=(0.3, 0.0, 0.6), tint=tint))
    _ = FB
    im = C.render(sc, (0, 10.5, -22), (0, 0, 0.5), 1200, 760, 55, shadow_ext=16, shadow_center=(0, 0, 0), ss=2)
    return C.label(im, "Duel camera (side 1)")
