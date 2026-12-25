"""Saucerton house shapes (style.md "The other four towns": porcelain town, Rose domes and onion domes, curly
scalloped eaves, gingerbread trim, glossy painted plaster with white trim). Five reused shapes + Bess's teashop:
  Teacup     a round teacup on its saucer, a scale-tiled dome inside the rim, the cup handle is an outside stair
  SugarBowl  a bulging sugar bowl with ear handles, a domed lid with a knob, a porch with its own little dome
  Cake       a three-tier cake: icing drips, candle chimneys, a cherry on the top dome
  Potter     a two-storey potter's house, curly scalloped eaves, an onion-dome turret and a brick bottle kiln
  Gables     a row of three narrow houses with curved (Dutch) gables in three pastels
  Teashop    Bess's teashop (Layout SaucertonTeashop 24 x 18 x 20; her 6 x 7 window above y 9 at the front centre
             stays a plain dark opening with clear wall round it for the spot's sill and shutters)
Frame: origin = base centre, front = -Z. Windows, doors and trims are placed on clear wall only: nothing crosses them.
"""
import numpy as np

import arch as A
import kit
from kit import PAL, rotY, rotZ

FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
WS = dict(sill="wood", sill_col=PAL["white"])
GLAZE = dict(white=kit.C(250, 247, 240), blush=kit.C(255, 228, 236), mint=kit.C(214, 240, 224), sky=kit.C(222, 234, 250),
             butter=kit.C(255, 244, 210))


def nrm_at(ang):
    a = np.radians(ang)
    return np.array([np.sin(a), 0.0, -np.cos(a)])


def round_window(nd, r_wall, ang, y, T, w=2.4, h=3.0, shutter=True, flowers=True, mull=(1, 1)):
    O, n = A.on_round(r_wall - 0.08, ang, y)
    A.window(nd, O, n, w, h, shutter=T["shutter"] if shutter else None, flowers=T["flowers"] if flowers else None, mull=mull, **WS)


def round_door(nd, r_wall, ang, y, T, k=0, w=2.8, h=4.8):
    O, n = A.on_round(r_wall - 0.1, ang, y)
    A.door(nd, O, n, w, h, color=T["doors"][k % len(T["doors"])], surround=PAL["white"], step=True)


def chimney_round(nd, x, z, y0, y1, r=0.85, color=None, band=None):
    """A ceramic chimney (glazed, a coloured band) with one pot."""
    color = GLAZE["white"] if color is None else color
    nd.cyl((x, y0, z), r, y1 - y0, "porcelain", None, 8, 0.12, color=color, round=True,
           band=(y1 - y0 - 1.4, y1 - y0 - 0.3, PAL["rose"] if band is None else band))
    nd.lathe([(0, 0), (r + 0.25, 0), (r + 0.25, 0.35), (r * 0.6, 0.5), (r * 0.55, 1.2), (r * 0.7, 1.45), (0, 1.45)], 8, "flat", None,
             (x, y1, z), color=PAL["clay"])


def ear(nd, c, n, rr=2.2, thick=0.7, color=None, rise=0.0):
    """A C-shaped loop handle on a round wall (vertical plane through the wall normal n), centre c."""
    color = GLAZE["white"] if color is None else color
    n = np.asarray(n, float)
    up = np.array([0, 1.0, 0])
    pts = [np.asarray(c, float) + n * (rr * np.sin(t)) + up * (rr * -np.cos(t) * (1 + rise)) for t in np.linspace(0.15, np.pi - 0.15, 6)]
    for a, b in zip(pts[:-1], pts[1:]):
        nd.seg(a, b, (thick, thick * 1.3), "porcelain", up=np.cross(n, up), bevel=0.18, color=color)


# ------------------------------------------------------------------ 1. teacup
CUP = [(0, 0.8), (6.6, 0.8), (6.9, 1.2), (6.7, 1.8), (8.0, 2.5), (8.6, 3.6), (8.7, 7.4), (9.3, 9.6), (10.3, 11.6), (11.2, 13.1),
       (11.35, 13.5), (11.1, 13.75), (0, 13.75)]


def teacup(T, glaze="white"):
    nd = kit.Node("Teacup")
    body = GLAZE[glaze]
    # saucer
    nd.lathe([(0, 0), (12.6, 0), (13.3, 0.4), (13.5, 1.0), (13.0, 1.15), (9.0, 0.85), (0, 0.85)], 18, "porcelain", None, (0, 0, 0),
             color=GLAZE["white"], round=True, angle=40)
    nd.lathe([(13.0, 0.95), (13.6, 0.95), (13.6, 1.25), (13.0, 1.25), (13.0, 0.95)], 18, "metal", None, (0, 0, 0), color=PAL["gold"])
    # cup (walls), a rose band of vines under the lip, a gold lip line
    nd.lathe(CUP, 20, "porcelain", None, (0, 0, 0), color=body, round=True, band=(10.4, 12.6, PAL["rose"]),
             rim=(13.45, PAL["gold"]), rim_w=0.2, ground=0.85, angle=35)
    # dome roof inside the rim, finial, a teaspoon leaning in the cup and a ceramic chimney
    top = A.tile_rings(nd, (0, 0, 0), A.dome_prof(10.9, 5.6, rows=5, base_y=13.3, power=0.8), color=T["roof"], seg=16, tile=1.1,
                       moss=0.25)
    A.finial(nd, (0, top[1], 0), 2.4)
    a, b = np.array([-4.2, 15.4, 4.2]), np.array([-7.6, 24.0, 7.2])
    nd.seg(a, b, (1.0, 1.9), "metal", bevel=0.35, color=kit.C(206, 210, 222))
    nd.ball(b + (b - a) / np.linalg.norm(b - a) * 1.0, 1.5, "metal", seg=10, rings=6, scale=(1.0, 0.5, 1.4), color=kit.C(206, 210, 222))
    chimney_round(nd, 4.4, 4.2, 15.5, 22.0, 0.8)
    # ground floor: door + 3 windows (vertical wall r 8.75 between y 3.4 and 8.8)
    round_door(nd, 8.66, 0, 1.25, T, 0, 2.6, 5.0)
    for ang in (-62, 180):
        round_window(nd, 8.66, ang, 3.9, T, 2.3, 2.7)
    for ang in (-30, 30, 130, -130):
        r = A.lathe_r([(p[0], p[1]) for p in CUP[6:9]], 9.2) + 0.1
        O, n = A.on_round(r, ang, 9.2)
        A.porthole(nd, O, n, 0.72, sill=False, seg=10)
    # the handle is the stair: a big C loop on the right side (+X) with treads on top, up to a little upper door
    hc = np.array([9.2, 7.6, 0.0])
    pts = [hc + np.array([5.6 * np.sin(t), -5.0 * np.cos(t), 0]) for t in np.linspace(0.0, np.pi, 11)]
    for p0, p1 in zip(pts[:-1], pts[1:]):
        nd.seg(p0, p1, (2.0, 3.0), "porcelain", up=(0, 0, 1.0), bevel=0.55, color=body)
    for k, t in enumerate(np.linspace(np.pi * 0.5, np.pi - 0.18, 5)):
        p = hc + np.array([(5.6 + 1.2) * np.sin(t) - 0.3, -(5.0 + 1.2) * np.cos(t) + 0.2, 0])
        nd.box(p, (0.8, 0.17, 1.7), "wood", None, 0.05, color=PAL["wood"], grain=2)
    O, n = A.on_round(9.9, 90, 12.3)
    nd.box(O + [-0.1, 1.2, 0], (0.12, 1.15, 0.8), "wood", None, 0.03, color=T["doors"][1], painted=True, grain=1, plank=0.4)
    return nd


# ------------------------------------------------------------------ 2. sugar bowl
BOWL = [(0, 0), (8.2, 0), (8.6, 0.5), (8.3, 0.9), (9.7, 2.0), (10.6, 4.0), (10.8, 6.0), (10.75, 8.4), (10.3, 10.4), (9.5, 11.6),
        (9.9, 12.0), (9.9, 12.6), (0, 12.6)]


def sugar_bowl(T, glaze="blush"):
    nd = kit.Node("SugarBowl")
    body = GLAZE[glaze]
    nd.lathe(BOWL, 20, "porcelain", None, (0, 0, 0), color=body, round=True, dots=(2.6, 0.42, PAL["white"]),
             rim=(12.3, PAL["gold"]), rim_w=0.25, ground=0.0, angle=35)
    nd.lathe([(9.4, 9.6), (10.75, 9.6), (10.75, 11.0), (9.4, 11.0), (9.4, 9.6)], 20, "porcelain", None, (0, 0, 0), color=GLAZE["white"],
             round=True, band=(9.62, 10.98, PAL["rosed"]), angle=40)
    A.scallop_ring(nd, (0, 0, 0), 10.0, 12.55, 16, depth=0.7, thick=0.2)
    top = A.tile_rings(nd, (0, 0, 0), A.dome_prof(10.3, 8.6, rows=6, base_y=12.6, power=0.85), color=T["roof"], seg=16, tile=1.1,
                       moss=0.2)
    # the lid knob (a glazed ball on a stem)
    nd.lathe([(0, 0), (1.2, 0), (0.8, 0.6), (0.7, 1.2), (1.5, 2.0), (1.5, 2.8), (0.9, 3.5), (0, 3.6)], 12, "porcelain", None,
             (0, top[1] - 0.3, 0), color=GLAZE["white"], round=True, rim=(2.4, PAL["gold"]))
    # ear handles left and right
    for sx in (-1, 1):
        ear(nd, (sx * 10.4, 7.4, 0), (sx, 0, 0), 2.0, 0.75, GLAZE["white"])
    # porch with a little dome + door; 3 windows round the belly; 2 dormer portholes in the lid; chimney at the back
    nd.box((0, 3.4, -10.6), (2.9, 3.4, 1.4), "porcelain", None, 0.25, color=GLAZE["white"])
    nd.box((0, 6.95, -10.6), (3.3, 0.22, 1.8), "porcelain", None, 0.1, color=PAL["gold"])
    A.tile_rings(nd, (0, 7.1, -10.6), A.dome_prof(3.2, 2.6, rows=3), color=T["roof"], seg=12, tile=0.8)
    A.scallop_row(nd, (-3.3, 0, -12.42), (3.3, 0, -12.42), 6.85, 5, depth=0.5)
    A.door(nd, (0, 0.0, -12.0), FRONT, 2.6, 5.4, color=T["doors"][2], surround=PAL["white"], step=True)
    for ang in (-70, 70, 180):
        round_window(nd, 10.8, ang, 4.4, T, 2.3, 2.8, flowers=ang in (-70, 70))
    for ang in (-40, 140):
        O, n = A.on_round(7.6, ang, 15.4)
        R = kit.wall(n)
        nd.box(O + R @ np.array([0, 1.3, -0.6]), (1.7, 1.6, 1.4), "porcelain", R, 0.3, color=GLAZE["white"])
        A.tile_rings(nd, O + R @ np.array([0, 2.9, -0.6]), A.dome_prof(1.9, 1.3, rows=2), color=T["roof"], seg=10, tile=0.7)
        A.porthole(nd, O + R @ np.array([0, 1.3, 0.8]), n, 0.8, sill=False, seg=10)
    chimney_round(nd, -3.0, 5.0, 14.0, 22.0, 0.9)
    return nd


# ------------------------------------------------------------------ 3. three-tier cake
def icing(nd, r, y, n, seed, drop=(0.9, 2.2)):
    """An icing roll round a tier's top edge plus hanging drips."""
    rng = np.random.default_rng(seed)
    nd.lathe([(r - 0.6, y - 0.1), (r + 0.45, y - 0.25), (r + 0.35, y + 0.5), (r - 0.6, y + 0.5), (r - 0.6, y - 0.1)],
             18, "porcelain", None, (0, 0, 0), color=PAL["white"], round=True, angle=60)
    for k in range(n):
        a = 2 * np.pi * (k + rng.uniform(-0.2, 0.2)) / n
        d = rng.uniform(*drop)
        nrm = np.array([np.sin(a), 0, -np.cos(a)])
        c = nrm * (r + 0.12) + [0, y - d / 2, 0]
        nd.hullp(kit.lumpy((0, 0, 0), (0.55, d / 2 + 0.2, 0.3), 12, seed=seed + k, flat_bottom=False), "porcelain", kit.wall(nrm), c,
                 color=PAL["white"])


def cake(T):
    nd = kit.Node("Cake")
    nd.cyl((0, 0, 0), 12.6, 0.45, "porcelain", None, 18, 0.15, color=PAL["gold"], round=True)
    tiers = [(11.0, 0.45, 7.6, GLAZE["butter"]), (8.0, 7.6, 13.4, GLAZE["blush"]), (5.4, 13.4, 17.6, GLAZE["mint"])]
    for i, (r, y0, y1, col) in enumerate(tiers):
        deco = dict(band=(1.0, 2.0, PAL["rose"])) if i == 0 else dict(dots=(2.2, 0.35, PAL["rose"])) if i == 1 else {}
        nd.cyl((0, y0, 0), r, y1 - y0, "porcelain", None, 18, 0.3, color=col, round=True, **deco)
        icing(nd, r, y1, 12 if i == 0 else 9 if i == 1 else 6, 300 + i * 20)
    top = A.tile_rings(nd, (0, 0, 0), A.dome_prof(5.8, 3.8, rows=4, base_y=17.9), color=T["roof"], seg=16, tile=0.9)
    nd.ball((0, top[1] + 1.1, 0), 1.35, "porcelain", seg=12, rings=8, color=kit.C(214, 40, 60))
    nd.seg((0, top[1] + 2.2, 0), (0.7, top[1] + 4.0, 0.3), 0.22, "wood", bevel=0.0, color=kit.C(90, 120, 50))
    # candles (the chimneys) on the tier ledges
    for (x, z, y, h) in ((6.2, 5.6, 13.9, 3.6), (-7.3, 3.4, 13.9, 3.0), (2.8, -6.9, 13.9, 3.2), (-2.6, 3.6, 18.1, 2.4)):
        nd.cyl((x, y, z), 0.55 if y < 15 else 0.45, h, "porcelain", None, 8, 0.08, color=PAL["white"], round=True, dots=(0.8, 0.22, PAL["rose"]))
        nd.hullp(kit.lumpy((0, 0, 0), (0.36, 0.7, 0.36), 14, seed=int(x * 10) % 97, flat_bottom=False), "flat", None, (x, y + h + 0.6, z),
                 color=kit.C(255, 190, 60))
    # strawberries on the bottom ledge
    rng = np.random.default_rng(5)
    for k in range(6):
        a = 2 * np.pi * (k + 0.5) / 6
        c = np.array([np.sin(a) * 9.6, 8.5, -np.cos(a) * 9.6])
        nd.hullp(kit.lumpy((0, 0, 0), (0.75, 0.85, 0.75), 16, seed=40 + k), "porcelain", None, c, color=kit.C(222, 50, 66), dots=(0.4, 0.07, PAL["cheese"]))
    # tier 1: door + 4 windows; tier 2: portholes; tier 3: 2 portholes
    round_door(nd, 11.0, 0, 0.45, T, 1, 2.8, 5.0)
    for ang in (-60, 60, 180):
        round_window(nd, 11.0, ang, 3.2, T, 2.3, 2.6, flowers=False)
    for ang in (-35, 35, 140, -140):
        O, n = A.on_round(8.05, ang, 10.6)
        A.porthole(nd, O, n, 0.95, sill=False, seg=10)
    for ang in (-20, 160):
        O, n = A.on_round(5.45, ang, 15.6)
        A.porthole(nd, O, n, 0.75, sill=False, seg=10)
    return nd


# ------------------------------------------------------------------ 4. potter's house with kiln
def potter(T, wall_col=None):
    nd = kit.Node("Potter")
    wc = GLAZE["sky"] if wall_col is None else wall_col
    hw, hd, ye = 7.0, 6.5, 12.4
    nd.box((0, 0.35, 0), (hw + 0.3, 0.35, hd + 0.3), "stone", None, 0.12, color=PAL["drystone"], course=0.7, block=1.6)
    nd.box((0, (0.7 + ye) / 2, 0), (hw, (ye - 0.7) / 2, hd), "porcelain", None, 0.2, color=wc, band=(ye - 2.3, ye - 0.9, PAL["rose"]),
           ground=0.7)
    for sx in (-1, 1):                      # white corner pilasters (no beams over openings)
        for sz in (-1, 1):
            nd.box((sx * (hw - 0.05), (0.7 + ye) / 2, sz * (hd - 0.05)), (0.42, (ye - 0.7) / 2, 0.42), "wood", None, 0.12,
                   color=PAL["white"], painted=True, grain=1)
    nd.box((0, 6.55, -hd - 0.05), (hw + 0.1, 0.22, 0.22), "wood", None, 0.06, color=PAL["white"], painted=True, grain=0)
    yr = A.gable_roof(nd, 2 * hw, hd, ye, 42, o=1.0, og=0.8, color=T["roof"], ridge=T["ridge"], moss_side=1, seed=21)
    for x in (-hw, hw):
        n = RIGHT if x > 0 else LEFT
        pts = []
        for d in (0.0, -0.5):
            xx = x + (d if x > 0 else -d)
            pts += [[xx, ye, -hd], [xx, ye, hd], [xx, yr - 0.4, 0]]
        nd.hullp(np.array(pts), "porcelain", color=wc)
        A.porthole(nd, (x, ye + 2.0, 0), n, 0.9, seg=10)
    for sz in (-1, 1):
        z = sz * (hd + 1.0 * 0.74 + 0.05)
        A.scallop_row(nd, (-hw - 0.8, 0, z), (hw + 0.8, 0, z), ye - 0.75, 8, depth=0.7, out=(0, 0, sz))
    # front: door + a pottery shop window (vases on the sill); upper: 2 shuttered windows
    A.door(nd, (3.4, 0.7, -hd), FRONT, 2.8, 5.0, color=T["doors"][0], surround=PAL["white"])
    A.window(nd, (-2.8, 2.0, -hd), FRONT, 4.2, 3.0, mull=(2, 0), **WS)
    for k in range(3):
        nd.lathe([(0, 0), (0.32, 0), (0.45, 0.35), (0.28, 0.75), (0.34, 0.9), (0, 0.9)], 8, "porcelain", None, (-4.2 + k * 1.4, 1.95, -hd - 0.35),
                 color=[PAL["rose"], GLAZE["sky"] * 0.8, PAL["white"]][k], round=True)
    for x in (-3.4, 3.4):
        A.window(nd, (x, 8.0, -hd), FRONT, 2.3, 2.8, shutter=T["shutter"], flowers=T["flowers"], **WS)
    A.window(nd, (2.6, 8.0, hd), BACK, 2.3, 2.8, shutter=T["shutter"], **WS)
    # onion-dome turret on the front-right corner
    tc = np.array([hw + 0.6, 0, -hd - 0.6])
    nd.cyl(tc, 2.7, 15.2, "porcelain", None, 14, 0.2, color=GLAZE["white"], round=True, band=(13.4, 14.6, PAL["rose"]))
    A.scallop_ring(nd, tc, 2.75, 15.2, 10, depth=0.5)
    top = A.tile_rings(nd, tc, A.onion_prof(3.4, 7.2, rows=7, base_y=15.2), color=T["roof"], seg=14, tile=0.8)
    A.finial(nd, tc + [0, top[1] - 0.2, 0], 2.2)
    for ang in (-45, 45):
        O, n = A.on_round(2.72, ang + 0, 10.5, tc)
        A.porthole(nd, O, n, 0.7, sill=False, seg=10)
    # brick bottle kiln at the back-left, joined by a low wall; chimney on the right
    kc = np.array([-hw - 3.6, 0, hd - 1.0])
    nd.lathe([(0, 0), (4.4, 0), (4.6, 1.2), (4.7, 4.0), (4.3, 7.0), (3.0, 10.0), (1.6, 13.0), (1.45, 14.8), (1.9, 15.3), (1.9, 15.7),
              (0, 15.7)], 12, "brick", None, kc, color=PAL["brick"], soot_y=kc[1] + 15.7, angle=40)
    for y, r in ((3.0, 4.7),):
        nd.lathe([(r - 0.3, y), (r + 0.18, y), (r + 0.18, y + 0.35), (r - 0.3, y + 0.35), (r - 0.3, y)], 12, "metal", None, kc, color=PAL["iron"])
    O, n = A.on_round(4.62, 230, 0.0, kc)
    nd.hullp(np.array([O + kit.wall(n) @ np.array([x, y, z]) for x in (-1.1, 1.1) for z in (0.0, 0.3) for y in (0.0, 2.2)]
                      + [O + kit.wall(n) @ np.array([0, 3.2, z]) for z in (0.0, 0.3)]), "flat", color=kit.C(46, 34, 34))
    A.chimney(nd, hw - 2.0, 3.2, 1.8, 1.8, ye - 1.0, yr + 2.0, pots=1, color=PAL["brick"])
    return nd


# ------------------------------------------------------------------ 5. row of three curved gables
def gables(T):
    nd = kit.Node("Gables")
    hd = 6.2
    specs = [(-8.4, 8.0, 11.8, GLAZE["blush"], 0), (0.0, 8.4, 13.6, GLAZE["mint"], 1), (8.4, 8.0, 11.0, GLAZE["butter"], 2)]
    nd.box((0, 0.35, 0), (12.7, 0.35, hd + 0.3), "stone", None, 0.12, color=PAL["drystone"], course=0.7, block=1.6)
    for i, (x, w, ye, col, k) in enumerate(specs):
        hw = w / 2
        nd.box((x, (0.7 + ye) / 2, 0), (hw, (ye - 0.7) / 2, hd), "porcelain", None, 0.15, color=col, ground=0.7)
        gh = 6.4 if i != 1 else 7.2
        A.curved_gable(nd, x, -hd, w, ye, gh, FRONT, 0.6, col, steps=6, kind="porcelain")
        # coping line along the curved gable edge (a white trim, set on top: never over openings)
        nd.box((x, ye + 0.15, -hd - 0.12), (hw + 0.15, 0.2, 0.2), "wood", None, 0.05, color=PAL["white"], painted=True, grain=0)
        yr = A.gable_roof(nd, 2 * hd - 0.6, hw, ye, 52 if i != 1 else 55, o=0.6, og=0.3, R=rotY(90), t=(x, 0, 0.3), color=T["roof"],
                          ridge=T["ridge"], seed=31 + i, barge=False)
        A.porthole(nd, (x, ye + gh * 0.62, -hd), FRONT, 0.85, seg=10)
        A.door(nd, (x + (1.6 if i % 2 == 0 else -1.6), 0.7, -hd), FRONT, 2.4, 4.6, color=T["doors"][k], surround=PAL["white"])
        A.window(nd, (x - (1.9 if i % 2 == 0 else -1.9), 2.2, -hd), FRONT, 2.0, 2.6, shutter=None, flowers=T["flowers"], mull=(1, 1), **WS)
        for sx in (-1, 1):
            A.window(nd, (x + sx * 1.9, ye - 4.2, -hd), FRONT, 1.8, 2.6, mull=(0, 1), **WS)
        A.window(nd, (x, ye - 4.2, hd), BACK, 2.2, 2.6, shutter=T["shutter"], **WS)
        chimney_round(nd, x + (1.8 if i != 1 else -1.6), 3.4, ye - 0.5, yr + 1.8, 0.7, band=[PAL["rose"], PAL["seateal"], PAL["lavender"]][i])
    for sx in (-1, 1):
        A.scallop_row(nd, (sx * 12.7, 0, -hd - 0.4), (sx * 12.7, 0, hd + 0.6), 11.2, 8, depth=0.6, out=(sx, 0, 0))
    return nd


# ------------------------------------------------------------------ Bess's teashop (unique)
def teashop(T):
    nd = kit.Node("Teashop")
    hw, hd, ye = 12.0, 10.0, 16.6
    wc = GLAZE["white"]
    nd.box((0, 0.4, 0), (hw + 0.3, 0.4, hd + 0.3), "stone", None, 0.12, color=PAL["drystone"], course=0.8, block=1.6)
    zf = -hd
    # walls: the front is built round Bess's opening (x -3..3, y 9..16): left, right, below, above pieces
    nd.box((0, ye / 2 + 0.4, 1.0), (hw, (ye - 0.8) / 2, hd - 1.0), "porcelain", None, 0.15, color=wc, ground=0.8)
    for (x0, x1, y0, y1) in ((-hw, -3.0, 0.8, ye), (3.0, hw, 0.8, ye), (-3.0, 3.0, 0.8, 9.0), (-3.0, 3.0, 16.0, ye)):
        deco = dict(band=(ye - 1.6 - (y0 + y1) / 2, ye - 0.5 - (y0 + y1) / 2, PAL["rose"])) if y1 >= ye - 0.01 else {}
        nd.box(((x0 + x1) / 2, (y0 + y1) / 2, zf + 1.0), ((x1 - x0) / 2, (y1 - y0) / 2, 1.0), "porcelain", None, 0.0, color=wc,
               ground=0.8, edges=False, **deco)
    nd.box((0, 12.5, zf + 1.6), (3.0, 3.5, 0.4), "flat", None, 0.0, color=kit.C(40, 36, 52), edges=False)
    # first-floor band (a white cornice under the upper storey, stopped clear of the opening)
    for (x0, x1) in ((-hw - 0.1, -6.6), (6.6, hw + 0.1)):
        nd.box(((x0 + x1) / 2, 8.2, zf - 0.12), ((x1 - x0) / 2, 0.25, 0.25), "wood", None, 0.06, color=PAL["white"], painted=True, grain=0)
    # curved Dutch gable on the front, round window, then the roof (ridge along z)
    A.curved_gable(nd, 0, zf, 2 * hw, ye, 9.6, FRONT, 0.7, wc, steps=8, kind="porcelain")
    A.porthole(nd, (0, ye + 5.6, zf), FRONT, 1.5)
    nd.box((0, ye + 0.15, zf - 0.14), (hw + 0.2, 0.24, 0.24), "wood", None, 0.05, color=PAL["white"], painted=True, grain=0)
    yr = A.gable_roof(nd, 2 * hd - 0.8, hw, ye, 40, o=0.9, og=0.3, R=rotY(90), t=(0, 0, 0.4), color=T["roof"], ridge=T["ridge"], seed=41,
                      moss_side=1, barge=False)
    for sx in (-1, 1):
        A.scallop_row(nd, (sx * (hw + 0.95), 0, zf + 0.3), (sx * (hw + 0.95), 0, hd + 0.4), ye - 0.45, 9, depth=0.7, out=(sx, 0, 0))
    gb = []
    for d in (0.0, -0.5):
        gb += [[-hw - 0.1, ye, hd + 0.1 - d], [hw + 0.1, ye, hd + 0.1 - d], [0, yr - 0.4, hd + 0.1 - d]]
    nd.hullp(np.array(gb), "porcelain", color=wc)
    # ground floor: bay shop window (teacups on show) left, door right, a striped awning over each (clear of Bess)
    nd.box((-7.6, 1.5, zf - 0.8), (3.9, 0.7, 0.85), "wood", None, 0.12, color=PAL["white"], painted=True)
    A.window(nd, (-7.6, 2.3, zf - 1.55), FRONT, 6.4, 3.8, mull=(3, 1), **WS)
    for k in range(4):
        x = -10.0 + k * 1.6
        nd.lathe([(0, 0), (0.5, 0), (0.62, 0.65), (0.66, 0.7), (0, 0.7)], 10, "porcelain", None, (x, 2.35, zf - 1.2), color=PAL["white"],
                 round=True, band=(0.25, 0.55, PAL["rose"]))
    A.door(nd, (7.4, 0.8, zf), FRONT, 3.0, 5.4, color=T["doors"][0], surround=PAL["white"])
    for (xc, w) in ((-7.6, 8.4), (7.4, 5.4)):
        n = 6 if w > 6 else 4
        for k in range(n):
            x0 = xc - w / 2 + k * w / n
            col = T["roof"] if k % 2 == 0 else PAL["cream"]
            nd.hullp([[x0, 7.5, zf], [x0 + w / n, 7.5, zf], [x0, 6.3, zf - 2.8], [x0 + w / n, 6.3, zf - 2.8],
                      [x0, 7.75, zf], [x0 + w / n, 7.75, zf], [x0, 6.55, zf - 2.8], [x0 + w / n, 6.55, zf - 2.8]], "flat", color=col)
            nd.hullp([[x0 + 0.05, 6.3, zf - 2.8], [x0 + w / n - 0.05, 6.3, zf - 2.8], [x0 + w / n / 2, 5.5, zf - 2.85],
                      [x0 + 0.05, 6.55, zf - 2.85], [x0 + w / n - 0.05, 6.55, zf - 2.85]], "flat", color=col)
    # upper side windows (well clear of the opening) and side / back windows
    for x in (-9.0, 9.0):
        A.window(nd, (x, 10.2, zf), FRONT, 2.2, 3.0, shutter=None, flowers=T["flowers"], mull=(1, 1), **WS)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for z in (-4.0, 4.0):
            A.window(nd, (sx * hw, 10.0, z), n, 2.2, 2.8, shutter=T["shutter"], **WS)
        A.window(nd, (sx * hw, 2.6, 0), n, 2.4, 2.6, mull=(1, 1), **WS)
    A.window(nd, (0, 10.0, hd), BACK, 2.4, 2.8, shutter=T["shutter"], **WS)
    A.door(nd, (-6.0, 0.8, hd), BACK, 2.6, 4.8, color=T["doors"][1], surround=PAL["white"])
    # a teapot sign on an iron bracket at the right corner (above the door awning, clear of every window)
    nd.seg((hw - 0.2, 13.4, zf), (hw - 0.2, 13.4, zf - 3.4), 0.26, "metal", bevel=0.0, color=PAL["iron"])
    nd.seg((hw - 0.2, 11.8, zf), (hw - 0.2, 13.4, zf - 2.3), 0.2, "metal", bevel=0.0, color=PAL["iron"])
    tc = np.array([hw - 0.2, 10.6, zf - 2.7])
    nd.ball(tc, 1.4, "porcelain", seg=12, rings=8, scale=(0.55, 0.95, 1.2), color=PAL["rose"], dots=(0.9, 0.18, PAL["white"]))
    nd.seg(tc + [0, 0.2, -1.4], tc + [0, 1.2, -2.6], (0.35, 0.45), "porcelain", bevel=0.1, color=PAL["rose"])
    nd.ball(tc + [0, 1.35, 0], 0.4, "porcelain", seg=8, rings=5, color=PAL["white"])
    A.chimney(nd, 4.5, 6.0, 2.0, 2.0, ye - 1.0, yr + 2.2, pots=2, color=PAL["brick"])
    return nd
