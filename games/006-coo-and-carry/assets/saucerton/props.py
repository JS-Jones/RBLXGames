"""Saucerton clutter and street pieces (style.md town table: tiny tea tables and parasols, topiary, striped awnings,
teapot planters, bunting; plus the potters' kilns, stacked cups and washing the Producer asked for):
Lamp, TeaTable, Topiary, TeapotPlanter, CupStack, Kiln, Washing, Bandstand, Fountain, CupCrates, FlowerBed, and the
street kit: Bench, Hedge, Fence (Crumbsby's builders, own nodes), SafePole + Bunting (Rose), Plaza (a glazed saucer
of rings, r 66), Lane (pink-cream flagstones, 151 long)."""
import importlib.util
import os
import sys

import numpy as np

import arch as A
import kit
import market as MK
from kit import PAL, rotX, rotY, rotZ

WHITE = MK.WHITE
_d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "crumbsby")
_mine = sys.modules.get("market")
sys.modules["market"] = MK.CM                      # crumbsby/props.py does `from market import crate, loaf`
_spec = importlib.util.spec_from_file_location("crumbsby_props", os.path.join(_d, "props.py"))
CP = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(CP)
if _mine is not None:
    sys.modules["market"] = _mine


def lamp(T):
    nd = kit.Node("Lamp")
    nd.lathe([(0, 0), (0.95, 0), (0.95, 0.5), (0.55, 0.9), (0.4, 1.4), (0.32, 8.6), (0.45, 9.0), (0, 9.1)], 10, "porcelain", None, (0, 0, 0),
             color=WHITE, round=True, band=(1.0, 1.5, PAL["rose"]))
    pts = [np.array([0, 8.9 + 0.9 * np.sin(t), -0.9 + 0.9 * np.cos(t) * -1]) for t in np.linspace(0, np.pi, 6)]
    for a, b in zip(pts[:-1], pts[1:]):
        nd.seg(a, b, 0.24, "metal", bevel=0.0, color=PAL["iron"])
    c = np.array([0, 7.6, -1.8])
    nd.lathe([(0, 0.0), (0.45, 0.0), (0.6, 0.2), (0.6, 1.2), (0.9, 1.35), (0.25, 1.95), (0, 2.05)], 8, "metal", None, c - [0, 0.6, 0],
             color=PAL["iron"])
    nd.cyl(c - [0, 0.45, 0], 0.5, 1.05, "glass", None, 8, 0.0, color=kit.C(255, 214, 226), half=np.array([0.5, 0.5, 0.5]), edges=False)
    A.finial(nd, c + [0, 1.45, 0], 0.7, ball=False)
    return nd


def tea_table(T):
    nd = kit.Node("TeaTable")
    nd.lathe([(0, 0), (1.0, 0), (1.0, 0.2), (0.25, 0.4), (0.2, 2.6), (1.7, 2.7), (1.7, 2.9), (0, 2.95)], 12, "porcelain", None, (0, 0, 0),
             color=WHITE, round=True)
    nd.cyl((0, 2.9, 0), 1.75, 0.08, "cloth", None, 12, 0.0, color=PAL["rose"], color2=PAL["white"], axis=0, stripe=0.5)
    MK.teacup(nd, (0.6, 2.98, 0.3), 0.5, WHITE)
    MK.teacup(nd, (-0.7, 2.98, -0.2), 0.5, PAL["rose"])
    MK.teapot_small(nd, (0.0, 2.98, -0.8), 0.45, PAL["seateal"])
    for sx in (-1, 1):                     # two wrought chairs
        c = np.array([sx * 2.6, 0, 0.2])
        nd.cyl(c, 0.75, 1.6, "porcelain", None, 10, 0.1, color=WHITE, round=True)
        nd.cyl(c + [0, 1.6, 0], 0.9, 0.18, "cloth", None, 10, 0.05, color=PAL["seateal"], color2=PAL["white"], stripe=0.4)
        nd.box(c + [sx * 0.75, 2.6, 0], (0.12, 1.0, 0.8), "porcelain", rotZ(-sx * 8), 0.08, color=WHITE)
    # parasol
    nd.cyl((0, 2.9, 0), 0.12, 4.6, "metal", None, 6, 0.0, color=WHITE)
    for k in range(8):
        a0, a1 = 2 * np.pi * k / 8, 2 * np.pi * (k + 1) / 8
        col = PAL["rose"] if k % 2 == 0 else PAL["cream"]
        p = [[0, 7.9, 0], [np.sin(a0) * 3.6, 6.6, np.cos(a0) * 3.6], [np.sin(a1) * 3.6, 6.6, np.cos(a1) * 3.6]]
        nd.hullp(np.array(p + [[x, y - 0.12, z] for x, y, z in p]), "flat", color=col)
        am = (a0 + a1) / 2
        nd.hullp(np.array([[np.sin(a0) * 3.6, 6.6, np.cos(a0) * 3.6], [np.sin(a1) * 3.6, 6.6, np.cos(a1) * 3.6],
                           [np.sin(am) * 3.65, 6.1, np.cos(am) * 3.65], [np.sin(a0) * 3.55, 6.55, np.cos(a0) * 3.55]]) + [0, 0, 0], "flat", color=col)
    nd.ball((0, 8.0, 0), 0.25, "metal", seg=6, rings=4, color=PAL["gold"])
    return nd


def topiary(T):
    nd = kit.Node("Topiary")
    nd.lathe([(0, 0), (1.2, 0), (1.5, 1.6), (1.65, 1.8), (1.65, 2.0), (0, 2.0)], 12, "porcelain", None, (0, 0, 0), color=WHITE, round=True,
             band=(0.7, 1.2, PAL["rose"]))
    nd.cyl((0, 1.9, 0), 0.18, 2.4, "wood", None, 6, 0.0, color=PAL["bark"])
    nd.hullp(kit.lumpy((0, 0, 0), (1.5, 1.5, 1.5), 50, seed=11, flat_bottom=False), "leaf", None, (0, 5.0, 0), color=PAL["hedge"], cell=0.35)
    nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.9, 0.9), 34, seed=12, flat_bottom=False), "leaf", None, (0, 7.2, 0), color=PAL["hedge"], cell=0.35)
    # a spiral cone beside it in its own pot
    c = np.array([3.0, 0, 0.6])
    nd.lathe([(0, 0), (1.0, 0), (1.2, 1.3), (1.3, 1.5), (0, 1.5)], 12, "porcelain", None, c, color=WHITE, round=True)
    for k in range(5):
        r = 1.15 * (1 - k / 5.5)
        nd.hullp(kit.lumpy((0, 0, 0), (r, 0.55, r), 24, seed=20 + k, flat_bottom=False), "leaf", None, c + [0.15 * np.sin(k * 2.1), 2.0 + k * 0.95,
                 0.15 * np.cos(k * 2.1)], color=PAL["hedge"] * 1.05, cell=0.3)
    return nd


def teapot_planter(T):
    nd = kit.Node("TeapotPlanter")
    MK.teapot_small(nd, (0, 0, 0), 1.6, PAL["rose"])
    A.flower_mound(nd, (0, 2.4, 0), (1.0, 0.7, 1.0), T["flowers"], seed=31)
    return nd


def cup_stack(T):
    """A wonky tower of six big cups on saucers (a potter's display), 8 tall."""
    nd = kit.Node("CupStack")
    y = 0.0
    rng = np.random.default_rng(8)
    cols = [WHITE, PAL["rose"], PAL["mint"], WHITE, PAL["sky"], PAL["rose"]]
    for k in range(6):
        s = 1.7 - k * 0.12
        x, z = rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15)
        R = rotY(rng.uniform(0, 360)) @ rotZ(rng.uniform(-4, 4))
        MK.teacup(nd, (x, y, z), s, cols[k], R)
        y += s * 0.86
    return nd


def kiln(T):
    """A free-standing brick bottle kiln with an arched firing door, iron bands, and pots stacked at its foot."""
    nd = kit.Node("Kiln")
    nd.lathe([(0, 0), (5.0, 0), (5.2, 1.2), (5.3, 4.2), (4.9, 7.4), (3.4, 10.8), (1.8, 14.0), (1.6, 16.4), (2.1, 16.9), (2.1, 17.3),
              (0, 17.3)], 16, "brick", None, (0, 0, 0), color=PAL["brick"], soot_y=17.3, angle=40)
    for y, r in ((2.2, 5.32), (5.4, 5.2)):
        nd.lathe([(r - 0.3, y), (r + 0.18, y), (r + 0.18, y + 0.38), (r - 0.3, y + 0.38), (r - 0.3, y)], 16, "metal", None, (0, 0, 0),
                 color=PAL["iron"])
    O, n = A.on_round(5.2, 0, 0.0)
    R = kit.wall(n)
    nd.hullp(np.array([O + R @ np.array([x, y, z]) for x in (-1.2, 1.2) for z in (0.0, 0.3) for y in (0.0, 2.4)]
                      + [O + R @ np.array([0, 3.5, z]) for z in (0.0, 0.3)]), "flat", color=kit.C(46, 34, 34))
    nd.lathe([(1.35, 0), (1.85, 0), (1.85, 3.0), (1.35, 3.0), (1.35, 0)], 10, "stone", R @ rotX(90), O + R @ np.array([0, 2.4, -0.2]),
             a0=-np.pi / 2, a1=np.pi / 2, color=PAL["drystone"], course=0.6, block=0.8)
    for k, (x, z) in enumerate(((3.8, -4.4), (4.8, -3.4), (4.4, -4.0), (-4.2, -4.0))):
        y = 0.0 if k != 2 else 1.1
        nd.lathe([(0, 0), (0.5, 0), (0.75, 0.5), (0.55, 1.1), (0.62, 1.2), (0, 1.2)], 8, "porcelain", None, (x, y, z),
                 color=[PAL["clay"], WHITE, PAL["rose"], PAL["clay"]][k], round=True)
    return nd


def washing(T):
    """Two white posts and a short line of laundry (tablecloth, apron, doilies, a pinny), 14 long. Decorative only:
    the gameplay washing lines are World/Sky's."""
    nd = kit.Node("Washing")
    for sx in (-1, 1):
        nd.cyl((sx * 7.0, 0, 0), 0.3, 9.0, "wood", None, 8, 0.05, color=WHITE, painted=True, grain=1)
        nd.box((sx * 7.0, 8.7, 0), (0.15, 0.15, 0.9), "wood", None, 0.03, color=WHITE, grain=2)
    xs = np.linspace(-7, 7, 9)
    ys = 8.6 - 0.9 * (1 - (xs / 7) ** 2)
    for i in range(len(xs) - 1):
        nd.seg((xs[i], ys[i], 0), (xs[i + 1], ys[i + 1], 0), 0.16, "flat", bevel=0.0, color=PAL["cream"] * 0.9)
    items = [(-4.6, 3.2, 2.6, PAL["rose"], PAL["white"]), (-1.0, 1.6, 2.6, PAL["seateal"], PAL["white"]), (2.2, 2.4, 2.0, PAL["white"], PAL["rose"]),
             (5.2, 1.4, 1.4, PAL["lavender"], PAL["white"])]
    for x, w, h, c1, c2 in items:
        y = 8.6 - 0.9 * (1 - (x / 7) ** 2)
        nd.box((x, y - h / 2, 0), (w / 2, h / 2, 0.06), "cloth", rotZ(np.degrees(np.arctan(1.8 * x / 49))), 0.02, color=c1, color2=c2,
               axis=0, stripe=0.5)
    return nd


def bandstand(T):
    """A round bandstand (Ø 14): a white plinth with steps, 8 fluted columns, scalloped eaves, a Rose onion dome."""
    nd = kit.Node("Bandstand")
    nd.lathe([(0, 0), (7.4, 0), (7.4, 1.4), (7.0, 1.6), (0, 1.6)], 16, "stone", None, (0, 0, 0), color=PAL["drystone"] * 1.05, course=0.7,
             block=1.8, angle=50)
    nd.box((0, 0.5, -7.6), (2.0, 0.5, 1.0), "stone", None, 0.08, color=PAL["drystone"], course=0.5, block=1.4)
    for k in range(8):
        a = 2 * np.pi * (k + 0.5) / 8
        p = np.array([np.sin(a) * 6.2, 1.6, -np.cos(a) * 6.2])
        nd.lathe([(0, 0), (0.7, 0), (0.7, 0.4), (0.4, 0.7), (0.35, 7.0), (0.6, 7.3), (0, 7.4)], 8, "porcelain", None, p, color=WHITE, round=True)
        if k != 4:                           # railing between columns (open at the front for the steps)
            b = 2 * np.pi * (k + 1.5) / 8
            q = np.array([np.sin(b) * 6.2, 1.6, -np.cos(b) * 6.2])
            if k != 3:
                nd.seg(p + [0, 2.4, 0], q + [0, 2.4, 0], 0.25, "porcelain", bevel=0.05, color=WHITE)
    nd.lathe([(0, 8.8), (7.3, 8.8), (7.3, 9.6), (0, 9.6)], 16, "porcelain", None, (0, 0, 0), color=WHITE, round=True, band=(8.95, 9.45, PAL["rose"]))
    A.scallop_ring(nd, (0, 0, 0), 7.3, 8.85, 16, depth=0.8)
    top = A.tile_rings(nd, (0, 0, 0), A.onion_prof(7.6, 9.0, rows=7, base_y=9.6, neck=0.92), color=T["roof"], seg=16, tile=1.0)
    A.finial(nd, (0, top[1] - 0.2, 0), 2.8)
    return nd


def fountain(T):
    """The plaza fountain: a wide saucer basin (r 6) with painted water, a cup on a pedestal, a tilted teapot above
    pouring a solid glossy stream into it."""
    nd = kit.Node("Fountain")
    nd.lathe([(0, 0), (6.4, 0), (6.6, 0.4), (6.8, 1.5), (6.2, 1.7), (5.8, 1.0), (0, 1.0)], 24, "porcelain", None, (0, 0, 0), color=WHITE,
             round=True, band=(1.0, 1.5, PAL["rose"]))
    nd.cyl((0, 0.9, 0), 5.85, 0.3, "flat", None, 24, 0.0, color=PAL["sea"] * 0.95)
    nd.lathe([(0, 0), (1.2, 0), (0.7, 0.6), (0.6, 3.6), (1.0, 4.0), (0, 4.0)], 12, "porcelain", None, (0, 1.0, 0), color=WHITE, round=True)
    MK.teacup(nd, (0, 5.0, 0), 2.4, WHITE, saucer=True)
    nd.cyl((0, 6.9, 0), 1.65, 0.12, "flat", None, 12, 0.0, color=kit.C(176, 104, 60))
    # the teapot on a curled iron bracket, tilted, its spout over the cup
    tp = np.array([-3.6, 9.6, 0.0])
    MK.teapot_small(nd, tp, 1.9, PAL["rose"], rotZ(-28))
    nd.seg((-5.6, 1.6, 0), (-5.6, 9.0, 0), 0.4, "metal", bevel=0.05, color=PAL["iron"])
    nd.seg((-5.6, 9.0, 0), (-4.4, 9.8, 0), 0.32, "metal", bevel=0.05, color=PAL["iron"])
    spout = tp + rotZ(-28) @ np.array([1.55 * 1.9, 1.15 * 1.9, 0])
    nd.cyl(np.array([spout[0] + 0.25, 6.9, 0]), 0.32, spout[1] - 6.9, "glass", None, 8, 0.0, color=kit.C(176, 214, 240),
           half=np.array([0.3, 1.0, 0.3]), edges=False)
    return nd


def cup_crates(T):
    nd = kit.Node("CupCrates")
    MK.CM.crate(nd, (0, 1.0, 0), 2.6, MK.CRATE, seed=1)
    MK.CM.crate(nd, (2.8, 1.0, 0.3), 2.6, MK.CRATE * 0.94, rotY(8), seed=2)
    MK.CM.crate(nd, (1.3, 3.0, 0.1), 2.6, MK.CRATE * 1.03, rotY(-10), seed=3)
    for k in range(3):
        MK.teacup(nd, (0.5 + k * 0.85, 4.0, 0.1), 0.55, [WHITE, PAL["rose"], WHITE][k], saucer=False)
    return nd


def flower_bed(T):
    """A round flower bed (r 3.2) with a white scalloped edging."""
    nd = kit.Node("FlowerBed")
    nd.lathe([(0, 0), (3.3, 0), (3.3, 0.7), (3.0, 0.75), (0, 0.6)], 16, "porcelain", None, (0, 0, 0), color=WHITE, round=True,
             band=(0.2, 0.55, PAL["rose"]))
    A.flower_mound(nd, (0, 0.6, 0), (2.9, 0.9, 2.9), [PAL["rose"], PAL["white"], PAL["cheese"], PAL["lavender"]], seed=41)
    return nd


def plaza(T, r=66.0):
    """The glazed saucer plaza (top y 0.5 at the rim): rings of tiles (cream, white, a Rose band, a mint ring), a gold-
    glazed kerb."""
    nd = kit.Node("Plaza")
    seg = 64
    rings = [(8.0, kit.C(236, 222, 204)), (12.0, PAL["rose"] * 0.92), (24.0, kit.C(226, 208, 188)), (27.0, PAL["mint"] * 0.9),
             (44.0, kit.C(232, 216, 196)), (47.0, PAL["rose"] * 0.92), (64.8, kit.C(222, 204, 184))]
    edges = [0.0, 8, 12, 24, 27, 44, 47, r - 1.2]
    for k in range(len(edges) - 1):
        r0, r1 = edges[k], edges[k + 1]
        prof = [(r0, 0.0), (r0, 0.5), (r1, 0.5), (r1, 0.0), (r0, 0.0)] if r0 > 0 else [(0, 0.5), (r1, 0.5), (r1, 0.0), (0, 0.0)]
        nd.lathe(prof, seg, "saucer", None, (0, 0, 0), rings=rings, tile=2.4, row=2.2, angle=60, edges=False)
    nd.lathe([(r - 1.2, 0.0), (r - 1.2, 0.75), (r - 0.9, 0.95), (r - 0.1, 0.95), (r, 0.75), (r, 0.0), (r - 1.2, 0.0)], seg, "porcelain", None,
             (0, 0, 0), color=PAL["gold"] * 0.95 + 0.04, round=True, angle=50)
    return nd


def lane(T, length=151.0, w=14.0):
    nd = kit.Node("Lane")
    nd.box((0, 0.2, -length / 2), (w / 2 + 2.5, 0.2, length / 2), "flag", None, 0.0, color=kit.C(236, 204, 196), cell=1.7, edges=False)
    return nd


def streets(T, w=9.0):
    """The loop street as flagstone strips following out/streets.json (town-local offsets from the centre; the node is
    placed at the town centre with yaw 0). Top y 0.42 (just above the straight lanes where they cross)."""
    import json
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "streets.json")) as fh:
        S = json.load(fh)
    nd = kit.Node("Streets")
    for path in S["paths"]:
        pts = np.asarray(path, float)
        for a, b in zip(pts[:-1], pts[1:]):
            d = b - a
            d[1] = 0
            L = float(np.linalg.norm(d))
            z = d / L
            x = np.array([z[2], 0, -z[0]])
            R = np.stack([x, [0, 1.0, 0], z], 1)
            m = (a + b) / 2
            nd.box((m[0], 0.21, m[2]), (w / 2 + 1.5, 0.21, L / 2 + 0.6), "flag", R, 0.0, color=kit.C(236, 204, 196), cell=1.7, edges=False)
    return nd


def builders(T, PROP, SMALL):
    return {
        "Lamp": (lambda: lamp(T), PROP),
        "TeaTable": (lambda: tea_table(T), PROP),
        "Topiary": (lambda: topiary(T), SMALL),
        "TeapotPlanter": (lambda: teapot_planter(T), SMALL),
        "CupStack": (lambda: cup_stack(T), PROP),
        "Kiln": (lambda: kiln(T), dict(res=512, maxd=3)),
        "Washing": (lambda: washing(T), dict(res=256, maxd=2)),
        "Bandstand": (lambda: bandstand(T), dict(res=1024, maxd=4)),
        "Fountain": (lambda: fountain(T), dict(res=512, maxd=3)),
        "CupCrates": (lambda: cup_crates(T), SMALL),
        "FlowerBed": (lambda: flower_bed(T), SMALL),
        "Bench": (lambda: CP.bench(T), PROP),
        "Hedge": (lambda: CP.hedge(T), dict(res=512, maxd=2)),
        "Fence": (lambda: CP.fence(T), SMALL),
        "SafePole": (lambda: CP.safe_pole(T), SMALL),
        "Bunting": (lambda: CP.bunting(T), dict(res=512, ground=None, ao=0.0)),
        "Plaza": (lambda: plaza(T), dict(res=2048, maxd=3, rays=4, ao=0.2, wobble=0.0, lean=False)),
        "Lane": (lambda: lane(T), dict(res=1024, maxd=2, rays=4, ao=0.2, wobble=0.0, lean=False)),
        "LaneBack": (lambda: lane(T, 104.0, 10.0), dict(res=512, maxd=2, rays=4, ao=0.2, wobble=0.0, lean=False)),
        "Streets": (lambda: streets(T), dict(res=2048, maxd=2, rays=2, ao=0.0, wobble=0.0, lean=False)),
    }
