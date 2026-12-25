"""Millwhistle house shapes (style.md: gambrel barn, round grain silo with a dome cap, low longhouse with eyebrow
dormers, granary on staddle stones, mill bakery) + a thatched cottage. Town palette T (roof, ridge, trim, shutter,
doors, flowers). Beams / windows use arch.win / doorway / beams / flush (frames never cross openings)."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotY
from mw_shapes import BARNPLANK, FIELD, LAVD, PLANK, barn_doors, eyebrow, field_box, plank_wall, poly_wall, ridge_roll, slope_tiles, thatch_roof

FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
WS = dict(sill="wood", sill_col=PAL["white"])


def barn(T):
    """Gambrel barn, gable end (big doors, hay loft, hoist beam) to the front; ridge along z; a louvred cupola."""
    nd = kit.Node("Barn")
    hw, hd = 11.0, 13.0
    ye = 9.0
    field_box(nd, (0, 0.7, 0), (hw + 0.3, 0.7, hd + 0.3))
    for sx in (-1, 1):
        plank_wall(nd, (sx * (hw - 0.25), (1.4 + ye) / 2, 0), (0.25, (ye - 1.4) / 2, hd), color=BARNPLANK)
    knee, kh, yr = 7.0, 15.6, 19.6
    prof = [(-hw, 1.4), (hw, 1.4), (hw, ye), (knee, kh), (0, yr - 0.3), (-knee, kh), (-hw, ye)]
    for z0, z1 in ((-hd, -hd + 0.5), (hd - 0.5, hd)):
        poly_wall(nd, prof, z0, z1, color=BARNPLANK, painted=True)
    # corner boards + a white band at the eaves line
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * (hw + 0.05), (1.4 + ye) / 2, sz * (hd + 0.05)), (0.3, (ye - 1.4) / 2, 0.3), "wood", None, 0.05,
                   color=PAL["white"], grain=1)
    barn_doors(nd, (0, 1.4, -hd - 0.05), FRONT, 7.0, 7.4)
    # hay loft door + hoist beam + pulley
    O = np.array([0, 10.2, -hd - 0.05])
    nd.box(O + [0, 1.8, 0.0], (1.6, 1.8, 0.14), "wood", None, 0.05, color=BARNPLANK * 0.75, plank=0.55, grain=1)
    for sx in (-1, 1):
        nd.box(O + [sx * 1.85, 1.8, 0.1], (0.25, 2.05, 0.2), "wood", None, 0.0, color=PAL["white"], grain=1)
    nd.box(O + [0, 3.85, 0.1], (2.1, 0.25, 0.2), "wood", None, 0.0, color=PAL["white"], grain=0)
    nd.box((0, 16.8, -hd - 1.6), (0.35, 0.35, 2.2), "wood", None, 0.05, color=PAL["bark"], grain=2)
    nd.cyl((0, 15.6, -hd - 3.2), 0.5, 0.9, "metal", None, 8, 0.05, color=PAL["iron"])
    nd.seg((0, 16.0, -hd - 3.4), (0, 11.0, -hd - 3.4), 0.12, "flat", bevel=0.0, color=PAL["straw"])
    for z in (-6.0, 0.0, 6.0):
        for sx, n in ((1, RIGHT), (-1, LEFT)):
            A.win(nd, (sx * hw, 3.6, z), n, 1.8, 2.0, mull=(1, 1), shutter=T["shutter"] if z == 0 else None, **WS)
    A.win(nd, (0, 3.6, hd), BACK, 2.0, 2.0, mull=(1, 1), **WS)
    # gambrel roof: lower steep plane + upper shallow plane each side
    for side in (-1, 1):
        R = np.eye(3) if side == -1 else rotY(180)
        slope_tiles(nd, 2 * hd + 1.6, (ye - 0.5, -(hw + 0.9)), (kh, -knee), side, T["roof"], R=rotY(90) @ R, seed=1)
        slope_tiles(nd, 2 * hd + 1.6, (kh - 0.2, -knee - 0.1), (yr, 0.0), side, T["roof"] * 0.97, R=rotY(90) @ R, seed=3)
    nd.cyl((0, yr + 0.25, -hd - 0.9), 0.55, 2 * hd + 1.8, "ridge", kit.rotX(90), 10, 0.05, color=T["ridge"])
    for sz in (-1, 1):
        z = sz * (hd + 0.75)
        for sx in (-1, 1):
            nd.seg((sx * (hw + 0.9), ye - 0.6, z), (sx * knee, kh + 0.3, z), (0.5, 0.5), "wood", color=PAL["white"], bevel=0.05)
            nd.seg((sx * knee, kh + 0.3, z), (0, yr + 0.5, z), (0.5, 0.5), "wood", color=PAL["white"], bevel=0.05)
    # cupola on the ridge
    nd.box((0, yr + 1.6, 2.0), (1.6, 1.6, 1.6), "wood", None, 0.1, color=PAL["white"], plank=0.4, grain=0, painted=True)
    for k in range(3):
        nd.box((0, yr + 0.9 + k * 0.55, 2.0 - 1.65), (1.3, 0.08, 0.15), "wood", kit.rotX(-30), 0.0, color=PAL["bark"])
    nd.lathe([(0, 0), (2.5, 0), (0, 2.2)], 4, "tile", rotY(45), (0, yr + 3.2, 2.0), color=T["roof"], half=np.array([2.5, 1.1, 2.5]),
             row=0, side=0, edges=False)
    nd.cyl((0, yr + 5.2, 2.0), 0.12, 1.8, "metal", None, 6, 0.0, color=PAL["iron"])
    nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.7, 0.18), 18, seed=5, flat_bottom=False), "metal", None, (0, yr + 7.2, 2.0), color=PAL["iron"])
    A.flush(nd)
    return nd


def silo(T):
    """Round stave grain silo with iron hoops and a lavender tiled dome cap, a ladder and a lean-to shed."""
    nd = kit.Node("Silo")
    r = 6.0
    nd.cyl((0, 0, 0), r + 0.5, 3.0, "stone", None, 16, 0.2, color=FIELD, course=0.85, block=1.4)
    nd.cyl((0, 3.0, 0), r, 21.0, "wood", None, 18, 0.05, color=PLANK * 0.98, grain=1, plank=0.0, half=np.array([r, 10, r]),
           painted=False)
    for y in (6.0, 10.0, 14.0, 18.0, 22.0):
        nd.cyl((0, y - 0.15, 0), r + 0.12, 0.3, "metal", None, 18, 0.0, color=PAL["iron"])
    rows = 6
    for k in range(rows):
        a0, a1 = np.pi / 2 * k / rows, np.pi / 2 * (k + 1) / rows
        r0, r1 = (r + 0.6) * np.cos(a0), (r + 0.6) * np.cos(a1) + (0.25 if k < rows - 1 else 0.0)
        y0, y1 = 24.0 + 6.0 * np.sin(a0), 24.0 + 6.0 * np.sin(a1)
        nd.lathe([(0, y0), (r0, y0 - 0.25), (r1, y1), (0, y1)], 18, "tile", None, (0, 0, 0), color=T["roof"] * (1 - 0.03 * (k % 2)),
                 row=k, half=np.array([r, 3, r]), tile=0.9, edges=False)
    nd.cyl((0, 29.8, 0), 0.5, 1.2, "metal", None, 8, 0.05, color=PAL["brass"])
    nd.ball((0, 31.3, 0), 0.5, "metal", color=PAL["brass"])
    # ladder up the front-right
    a = np.radians(-40)
    p = np.array([np.sin(a), 0, -np.cos(a)]) * (r + 0.5)
    side = np.array([np.cos(a), 0, np.sin(a)])
    for sx in (-1, 1):
        nd.seg(p + side * sx * 0.7, p + side * sx * 0.7 + [0, 24, 0], 0.22, "wood", bevel=0.0, color=PAL["bark"])
    for k in range(12):
        nd.seg(p - side * 0.7 + [0, 1.5 + k * 1.9, 0], p + side * 0.7 + [0, 1.5 + k * 1.9, 0], 0.16, "wood", bevel=0.0, color=PAL["bark"])
    # lean-to shed on the left
    sx0 = -r - 4.0
    field_box(nd, (sx0, 0.4, 0), (4.4, 0.4, 4.4))
    plank_wall(nd, (sx0, 3.4, 0), (4.0, 2.6, 4.0), color=BARNPLANK)
    A.doorway(nd, (sx0, 0.8, -4.0), FRONT, 2.4, 4.0, color=T["doors"][0], arch=False, surround=PLANK)
    slope_tiles(nd, 9.4, (5.6, -5.0), (8.6, 3.5), -1, T["roof"], R=rotY(90), t=(sx0, 0, 0), seed=7)
    A.flush(nd)
    return nd


def longhouse(T):
    """Low fieldstone longhouse, a deep rounded thatch roof with two eyebrow dormers, a fieldstone chimney."""
    nd = kit.Node("Longhouse")
    hw, hd = 15.0, 7.0
    ye = 6.2
    field_box(nd, (0, ye / 2, 0), (hw, ye / 2, hd))
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.4, ye, color=FIELD * 1.08)
    yr = thatch_roof(nd, 2 * hw, hd, ye, 14.0, o=1.3, og=0.2, hip=3.4, color=T["roof"])
    for x in (-7.0, 6.0):
        A.win(nd, (x, 7.2, -hd - 1.2), FRONT, 2.0, 1.8, mull=(1, 0), **WS)
        nd.box((x, 8.1, -hd - 0.4), (1.5, 1.3, 1.0), "plaster", None, 0.1, color=PLANK)
        eyebrow(nd, x, hd + 1.0, 9.0, 5.4, 1.8, color=T["roof"])
    A.doorway(nd, (0, 0.0, -hd), FRONT, 2.8, 4.6, color=T["doors"][1], surround=FIELD * 1.1)
    for x in (-10.5, -4.0, 4.5, 10.5):
        A.win(nd, (x, 1.9, -hd), FRONT, 2.2, 2.2, mull=(1, 1), shutter=T["shutter"], flowers=T["flowers"] if x in (-4.0, 4.5) else None)
    for x in (-8.0, 0.0, 8.0):
        A.win(nd, (x, 1.9, hd), BACK, 2.2, 2.2, mull=(1, 1))
    A.win(nd, (hw, 1.9, 0), RIGHT, 2.0, 2.2, mull=(1, 1), shutter=T["shutter"])
    nd.box((-hw + 1.2, 9.0, 1.0), (1.4, 9.0, 1.4), "stone", None, 0.15, color=FIELD * 0.95, course=0.8, block=1.1)
    nd.box((-hw + 1.2, 18.2, 1.0), (1.7, 0.3, 1.7), "stone", None, 0.1, color=PAL["drystone"], course=0.5, block=1.0)
    nd.lathe([(0, 0), (0.46, 0), (0.36, 0.9), (0.46, 1.2), (0.3, 1.2), (0.3, 1.0), (0, 1.0)], 8, "flat", None, (-hw + 1.2, 18.5, 1.0),
             color=PAL["clay"])
    # porch hood over the door (tiles)
    slope_tiles(nd, 4.6, (4.4, -hd - 1.8), (5.6, -hd), -1, T["roof"], seed=9)
    for sx in (-1, 1):
        nd.seg((sx * 2.1, 0, -hd - 1.6), (sx * 2.1, 4.4, -hd - 1.6), 0.3, "wood", bevel=0.05, color=PAL["bark"])
    A.flush(nd)
    return nd


def granary(T):
    """A plank granary raised on 9 staddle stones (mushroom stones), wooden steps, a tiled gable roof."""
    nd = kit.Node("Granary")
    hw, hd = 6.0, 5.0
    fl = 3.2
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            x, z = i * (hw - 0.8), j * (hd - 0.8)
            nd.lathe([(0, 0), (0.9, 0), (0.5, 2.2), (0, 2.2)], 8, "stone", None, (x, 0, z), color=FIELD, course=0.7, block=1.0)
            nd.cyl((x, 2.2, z), 1.25, 0.5, "stone", None, 10, 0.15, color=FIELD * 1.05, course=0.5, block=1.0)
    nd.box((0, fl - 0.25, 0), (hw + 0.3, 0.3, hd + 0.3), "wood", None, 0.08, color=PAL["bark"], plank=0.6, grain=0)
    plank_wall(nd, (0, fl + 3.0, 0), (hw, 3.0, hd), color=BARNPLANK, plank=0.7)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * (hw + 0.05), fl + 3.0, sz * (hd + 0.05)), (0.25, 3.0, 0.25), "wood", None, 0.05, color=PAL["white"], grain=1)
    A.doorway(nd, (0, fl, -hd), FRONT, 2.4, 4.0, color=T["doors"][2], arch=False, surround=PAL["white"], step=False)
    for k in range(4):
        nd.box((0, fl - 0.4 - k * 0.8, -hd - 0.8 - k * 0.75), (1.5, 0.15, 0.45), "wood", None, 0.03, color=PAL["wood"], grain=0)
    for sx in (-1, 1):
        nd.seg((sx * 1.6, 0, -hd - 3.6), (sx * 1.6, fl, -hd - 0.4), 0.25, "wood", bevel=0.0, color=PAL["bark"])
    A.win(nd, (hw, fl + 2.0, 0), RIGHT, 1.6, 1.6, mull=(1, 0), **WS)
    yr = A.gable_roof(nd, 2 * hw + 0.2, hd + 0.05, fl + 6.0, 48, o=0.8, og=0.7, color=T["roof"], ridge=T["ridge"], seed=21)
    for sx in (-1, 1):
        x0, x1 = sx * (hw + 0.05), sx * (hw - 0.4)
        pts = [[x, y, z] for x in (x0, x1) for (z, y) in ((-hd, fl + 6.0), (hd, fl + 6.0), (0.0, yr - 0.4))]
        nd.hullp(np.array(pts), "wood", None, (0, 0, 0), color=BARNPLANK, plank=0.7, grain=1, painted=True,
                 half=np.array([0.25, (yr - fl - 6.0) / 2, hd]))
    # sacks stacked by the steps
    for k, (x, y) in enumerate(((2.8, 0.9), (3.9, 0.9), (3.3, 2.4))):
        nd.hullp(kit.lumpy((0, 0, 0), (0.7, 0.9, 0.55), 22, seed=60 + k), "flat", None, (x, y, -hd - 1.6), color=PAL["sack"])
    A.flush(nd)
    return nd


def cottage(T):
    """Thatched cottage: fieldstone ground storey, cream plank gable ends, a rounded thatch roof with one eyebrow,
    a brick chimney at the gable end, a rose arch over the door."""
    nd = kit.Node("ThatchCottage")
    hw, hd = 8.0, 6.5
    ye = 6.0
    field_box(nd, (0, ye / 2, 0), (hw, ye / 2, hd))
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.4, ye, color=FIELD * 1.08)
    thatch_roof(nd, 2 * hw, hd, ye, 14.6, o=1.3, og=-0.6, hip=3.0, color=T["roof"])
    A.win(nd, (-1.5, 7.4, -hd - 1.4), FRONT, 2.0, 1.8, mull=(1, 0), **WS)
    nd.box((-1.5, 8.3, -hd - 0.6), (1.5, 1.4, 1.0), "plaster", None, 0.1, color=PLANK)
    eyebrow(nd, -1.5, hd + 1.2, 9.4, 5.2, 1.8, color=T["roof"])
    A.doorway(nd, (3.6, 0.0, -hd), FRONT, 2.6, 4.6, color=T["doors"][0], surround=FIELD * 1.1)
    A.win(nd, (-4.4, 1.9, -hd), FRONT, 2.4, 2.4, mull=(1, 1), shutter=T["shutter"], flowers=T["flowers"])
    A.win(nd, (1.5, 2.0, hd), BACK, 2.2, 2.2, mull=(1, 1))
    A.win(nd, (-hw, 2.0, 0.5), LEFT, 2.0, 2.2, mull=(1, 1), shutter=T["shutter"])
    # rose arch over the door
    for sx in (-1, 1):
        nd.seg((3.6 + sx * 1.9, 0, -hd - 1.4), (3.6 + sx * 1.9, 5.2, -hd - 1.4), 0.22, "wood", bevel=0.0, color=PAL["white"])
    Ra = kit.wall(FRONT) @ kit.rotX(90)
    nd.lathe([(1.7, 0), (2.1, 0), (2.1, 0.4), (1.7, 0.4)], 10, "wood", Ra, (3.6, 5.2, -hd - 1.2), a0=-np.pi / 2, a1=np.pi / 2,
             color=PAL["white"])
    for k in range(5):
        a = np.pi * k / 4
        A.flower_mound(nd, (3.6 + np.cos(a) * 1.95, 5.2 + np.sin(a) * 1.95 - 0.2, -hd - 1.4), (0.55, 0.55, 0.45),
                       [PAL["rose"], PAL["white"]], seed=k + 3)
    A.chimney(nd, hw + 0.9, 1.0, 2.0, 2.4, 0.0, 17.6, pots=1)
    A.flush(nd)
    return nd


def bakery(T):
    """Baker Dough's mill bakery (Layout MillwhistleBakery 24 x 18 x 20; the 6 x 7 recipient window above y 9 at the
    front centre stays an open dark recess). Fieldstone ground storey with a bow window full of loaves, plank
    upper storey, a thatch roof, a bread-oven dome, two chimneys and a wheat-sheaf sign on an iron bracket."""
    nd = kit.Node("MillBakery")
    hw, hd = 12.0, 10.0
    h1, ye = 7.6, 17.0
    field_box(nd, (0, h1 / 2, 0), (hw, h1 / 2, hd))
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.4, h1, color=FIELD * 1.08)
    plank_wall(nd, (0, (h1 + ye) / 2, 0), (hw + 0.1, (ye - h1) / 2, hd + 0.1))
    zf = -hd - 0.1
    A.opening(nd, (0, 9.0, zf), FRONT, 4.0, -0.5, 7.6)
    nd.box((0, 12.5, zf - 0.02), (3.0, 3.5, 0.06), "flat", None, 0.0, color=kit.C(40, 36, 52), edges=False)
    for sx in (-1, 1):
        nd.box((sx * 3.45, 12.5, zf - 0.2), (0.45, 4.0, 0.25), "wood", None, 0.08, color=PAL["white"], grain=1)
    nd.box((0, 16.4, zf - 0.25), (3.9, 0.45, 0.3), "wood", None, 0.08, color=PAL["white"], grain=0)
    for sx in (-1, 1):
        A.win(nd, (sx * 8.0, 10.5, zf), FRONT, 2.4, 2.6, mull=(1, 1), shutter=T["shutter"], flowers=T["flowers"], **WS)
    nd.box((-6.0, 3.6, zf - 0.7), (3.6, 2.2, 0.75), "wood", None, 0.12, color=T["trim"])
    A.win(nd, (-6.0, 1.8, zf - 1.45), FRONT, 6.0, 3.4, mull=(3, 1), **WS)
    for k in range(4):
        nd.hullp(kit.lumpy((0, 0, 0), (0.75, 0.42, 0.45), 18, seed=k), "bread", None, (-8.1 + k * 1.4, 2.25, zf - 1.4),
                 color=PAL["crust"] * (0.95 + 0.04 * k))
    A.doorway(nd, (6.0, 0.0, -hd), FRONT, 3.0, 5.2, color=T["doors"][1], surround=FIELD * 1.1)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.win(nd, (sx * hw, 2.4, 2.0), n, 2.2, 2.4, mull=(1, 1), shutter=T["shutter"])
        A.win(nd, (sx * (hw + 0.1), 10.5, -2.0), n, 2.2, 2.4, mull=(1, 1), **WS)
    A.win(nd, (0, 10.5, hd + 0.1), BACK, 2.4, 2.4, mull=(1, 1), **WS)
    thatch_roof(nd, 2 * hw, hd, ye, 26.0, o=1.3, og=0.0, hip=3.2, color=T["roof"])
    ridge_roll(nd, -hw + 1.5, hw - 1.5, 25.8, color=T["ridge"])
    nd.lathe([(0, 0), (5.2, 0), (5.4, 0.6), (5.2, 2.4), (4.4, 4.4), (3.0, 6.0), (1.6, 6.8), (0, 7.0)], 16, "stone", None,
             (hw + 1.0, 0.0, 3.0), color=FIELD * 1.03, course=0.85, block=1.2)
    nd.box((hw + 5.6, 1.5, 3.0), (0.6, 1.3, 1.4), "flat", None, 0.1, color=kit.C(50, 34, 30))
    A.chimney(nd, hw + 2.2, 3.0, 1.6, 1.6, 5.0, 11.0, pots=1)
    A.chimney(nd, -6.0, 4.0, 2.4, 2.4, ye - 1, 29.5, pots=2)
    # wheat-sheaf sign on an iron bracket at the right front corner
    nd.seg((hw - 0.4, 13.0, zf), (hw - 0.4, 13.0, zf - 3.4), 0.26, "metal", color=PAL["iron"], bevel=0.0)
    nd.seg((hw - 0.4, 11.6, zf), (hw - 0.4, 13.0, zf - 2.4), 0.2, "metal", color=PAL["iron"], bevel=0.0)
    nd.box((hw - 0.4, 11.4, zf - 2.5), (0.15, 1.6, 1.6), "wood", None, 0.08, color=T["roof"], grain=0, painted=True)
    for k in range(5):
        a = (k - 2) * 0.22
        nd.seg((hw - 0.65, 10.3, zf - 2.5), (hw - 0.65, 12.4, zf - 2.5 + np.sin(a) * 1.2), 0.22, "flat", bevel=0.0, color=PAL["wheat"])
    A.flush(nd)
    return nd
