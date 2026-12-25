"""Crumbsby house shapes 2-5 (the Cottage lives in build.py): Townhouse, Terrace, Bakery, Corner.
Town palette T = build.TOWN (roof, ridge, trim, shutter, doors, flowers)."""
import numpy as np

import arch as A
import kit
from kit import PAL, rotY

FRONT, BACK, LEFT, RIGHT = (0, 0, -1.0), (0, 0, 1.0), (-1.0, 0, 0), (1.0, 0, 0)
WHITE_SILL = dict(sill="wood", sill_col=PAL["white"])


def gable_tri(nd, a, b, y0, ytop, n, thick=0.5):
    """A plaster gable triangle on the wall plane through a, b (bottom corners at y0), outward normal n."""
    a, b, n = np.asarray(a, float), np.asarray(b, float), np.asarray(n, float)
    m = (a + b) / 2
    pts = []
    for d in (0.0, -thick):
        pts += [a + n * d + [0, y0 - a[1], 0], b + n * d + [0, y0 - b[1], 0], m + n * d + [0, ytop - m[1], 0]]
    nd.hullp(np.array(pts), "plaster")


def end_gables(nd, xs, z0, z1, ye, yr, posts=True):
    """Plaster gable triangles at the x ends of a ridge-along-x roof, with a king post and braces."""
    for x in xs:
        n = RIGHT if x > 0 else LEFT
        sx = 1 if x > 0 else -1
        gable_tri(nd, (x, ye, z0), (x, ye, z1), ye, yr - 0.4, n)
        if posts:
            zm = (z0 + z1) / 2
            nd.seg((x + sx * 0.12, ye, zm), (x + sx * 0.12, yr - 1.1, zm), 0.42, "wood", color=PAL["bark"], bevel=0.0)
            for sz in (-1, 1):
                zz = zm + sz * (z1 - z0) * 0.32
                nd.seg((x + sx * 0.12, ye + 0.2, zz), (x + sx * 0.12, ye + (yr - ye) * 0.55, zm + sz * 0.5), 0.36, "wood",
                       color=PAL["bark"], bevel=0.0)


def bracket(nd, x, y, z0, z1, drop=1.2, w=0.5):
    """A jetty bracket under an overhang from the wall at z0 out to z1."""
    nd.hullp([[x - w / 2, y, z0], [x + w / 2, y, z0], [x - w / 2, y, z1], [x + w / 2, y, z1], [x - w / 2, y - drop, z0],
              [x + w / 2, y - drop, z0]], "wood", color=PAL["bark"], grain=1)


def plinth(nd, x, z, hw, hd, h1, stone=None):
    nd.box((x, 0.4, z), (hw + 0.3, 0.4, hd + 0.3), "stone", None, 0.15, color=PAL["drystone"], course=0.8, block=1.6)
    nd.box((x, h1 / 2 + 0.4, z), (hw, h1 / 2, hd), "stone", None, 0.2, color=PAL["honey"] if stone is None else stone)


def townhouse(T):
    """2.5 storeys, gable to the street (ridge along z), two jetties, an oriel bay. 14 x 26 x 16."""
    nd = kit.Node("Townhouse")
    hw, hd = 7.0, 8.0
    h1, h2, ye = 5.5, 10.4, 13.6
    j1, j2 = 1.0, 0.8
    plinth(nd, 0, 0, hw, hd, h1)
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.8, h1 + 0.4)
    z1f, z2f = -hd - j1, -hd - j1 - j2
    nd.box((0, (h1 + 0.4 + h2) / 2, (z1f + hd) / 2), (hw + 0.1, (h2 - h1 - 0.4) / 2, (hd - z1f) / 2), "plaster", None, 0.15)
    nd.box((0, (h2 + ye) / 2, (z2f + hd) / 2), (hw + 0.15, (ye - h2) / 2, (hd - z2f) / 2), "plaster", None, 0.15)
    for x in (-5.2, 5.2):
        bracket(nd, x, h1 + 0.4, -hd, z1f)
        bracket(nd, x, h2, z1f, z2f, 1.0)
    A.beams(nd, (0, h1 + 0.4, z1f), FRONT, 2 * hw + 0.2, h2 - h1 - 0.4, posts=4, braces=[(0, "x"), (2, "x")])
    A.beams(nd, (0, h2, z2f), FRONT, 2 * hw + 0.3, ye - h2, posts=3)
    A.beams(nd, (0, h1 + 0.4, hd), BACK, 2 * hw + 0.2, ye - h1 - 0.4, posts=4, braces=[(1, "x")])
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.beams(nd, (sx * (hw + 0.1), h1 + 0.4, (z1f + hd) / 2), n, hd - z1f, h2 - h1 - 0.4, posts=4, braces=[(1, "/")])
        A.beams(nd, (sx * (hw + 0.15), h2, (z2f + hd) / 2), n, hd - z2f, ye - h2, posts=3)
    pitch = 55
    ry = ye + (hw + 0.15) * np.tan(np.radians(pitch))
    gable_tri(nd, (-hw - 0.15, ye, z2f), (hw + 0.15, ye, z2f), ye, ry - 0.4, FRONT)
    gable_tri(nd, (-hw - 0.1, ye, hd), (hw + 0.1, ye, hd), ye, ry - 0.4, BACK)
    nd.seg((0, ye, z2f - 0.12), (0, ry - 1.0, z2f - 0.12), 0.45, "wood", color=PAL["bark"], bevel=0.0)
    for sx in (-1, 1):
        nd.seg((sx * 5.5, ye + 0.2, z2f - 0.12), (sx * 0.9, ry - 2.9, z2f - 0.12), 0.4, "wood", color=PAL["bark"], bevel=0.0)
    oy = h1 + 1.0
    nd.box((0, oy + 1.9, z1f - 0.75), (2.2, 1.9, 0.85), "plaster", None, 0.12)
    A.win(nd, (0, oy + 0.4, z1f - 1.6), FRONT, 3.2, 2.9, mull=(2, 1), **WHITE_SILL)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.win(nd, (sx * 2.2, oy + 0.6, z1f - 0.8), n, 0.9, 2.5, mull=(0, 1), **WHITE_SILL)
    A.gable_roof(nd, 4.6, 0.01, oy + 3.85, 30, o=1.8, og=0.15, t=(0, 0, z1f - 0.05), color=T["roof"], sides=(-1,), barge=False,
                 ridge_cap=False)
    nd.hullp([[-2.0, oy, z1f], [2.0, oy, z1f], [-2.0, oy, z1f - 1.6], [2.0, oy, z1f - 1.6], [-0.6, oy - 1.4, z1f], [0.6, oy - 1.4, z1f]],
             "wood", color=PAL["bark"], grain=0)
    for x in (-4.6, 4.6):
        A.win(nd, (x, h1 + 1.5, z1f), FRONT, 1.7, 2.4, mull=(0, 1), **WHITE_SILL)
    for x in (-3.5, 3.5):
        A.win(nd, (x, h2 + 0.7, z2f), FRONT, 2.2, 2.0, shutter=T["shutter"], mull=(1, 1), flowers=T["flowers"], **WHITE_SILL)
    A.win(nd, (0, ye + 1.6, z2f), FRONT, 1.5, 1.6, mull=(1, 0), **WHITE_SILL)
    A.doorway(nd, (3.2, 0.8, -hd), FRONT, 2.8, 4.7, color=T["doors"][1])
    A.win(nd, (-3.0, 2.3, -hd), FRONT, 2.8, 2.6, shutter=T["shutter"], mull=(1, 1), flowers=T["flowers"])
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.win(nd, (sx * hw, 2.3, 2.0), n, 2.2, 2.4, mull=(1, 1))
        A.win(nd, (sx * (hw + 0.15), h2 + 0.8, 3.0), n, 2.0, 1.9, mull=(1, 0), **WHITE_SILL)
    A.win(nd, (1.5, h1 + 1.5, hd), BACK, 2.2, 2.4, mull=(1, 1), **WHITE_SILL)
    zc = (z2f + hd) / 2
    yr = A.gable_roof(nd, hd - z2f + 0.2, hw + 0.15, ye, pitch, o=0.9, og=0.9, R=rotY(90), t=(0, 0, zc), color=T["roof"],
                      ridge=T["ridge"], moss_side=-1, soot=(3.8, 0, 4.5), seed=7)
    A.chimney(nd, 3.8, 4.5, 2.2, 2.4, ye - 1.0, yr + 2.2, pots=2)
    A.flush(nd)
    return nd


def terrace(T):
    """3 narrow houses in one mesh, stepped rooflines (ridges along x), 3 door colours, a shared stack. 30 x 20 x 12."""
    nd = kit.Node("Terrace")
    hd = 6.0
    for i, (x, ye) in enumerate(zip([-10.0, 0.0, 10.0], [10.2, 11.6, 9.6])):
        hw, h1 = 5.0, 5.2
        if i != 1:
            plinth(nd, x, 0, hw, hd, h1, PAL["honey"] * (0.97 + 0.03 * i))
            nd.box((x, (h1 + 0.4 + ye) / 2, 0), (hw + 0.05, (ye - h1 - 0.4) / 2, hd + 0.05), "plaster", None, 0.15,
                   color=PAL["cream"] * (1.0 - 0.02 * i))
            A.beams(nd, (x, h1 + 0.4, -hd - 0.05), FRONT, 2 * hw, ye - h1 - 0.4, posts=3,
                         braces=[(0, "/")] if i == 0 else [(1, "\\")])
            A.beams(nd, (x, h1 + 0.4, hd + 0.05), BACK, 2 * hw, ye - h1 - 0.4, posts=2)
            A.win(nd, (x - 2.2, 2.3, -hd), FRONT, 2.2, 2.4, shutter=T["shutter"], mull=(1, 1), flowers=T["flowers"])
        else:
            nd.box((x, 0.4, 0), (hw + 0.25, 0.4, hd + 0.3), "stone", None, 0.15, color=PAL["drystone"], course=0.8, block=1.6)
            nd.box((x, (ye + 0.8) / 2, 0), (hw, (ye - 0.8) / 2, hd), "plaster", None, 0.15, color=kit.C(244, 226, 196))
            A.beams(nd, (x, 0.8, -hd), FRONT, 2 * hw, ye - 0.8, posts=3, braces=[(0, "x"), (1, "x")])
        A.doorway(nd, (x + (1.6 if i != 1 else 0.0), 0.8, -hd), FRONT, 2.6, 4.5, color=T["doors"][i], step=False)
        A.win(nd, (x + (-2.4 if i != 1 else 2.6), h1 + 1.4, -hd - 0.05), FRONT, 2.0, 2.2, mull=(1, 1), **WHITE_SILL)
        if i == 1:
            A.win(nd, (x, 2.5, hd), BACK, 2.2, 2.2, mull=(0, 0))
        yr = A.gable_roof(nd, 2 * hw, hd, ye, 48 + 3 * i, o=0.9, og=0.25, t=(x, 0, 0), color=T["roof"] * (1.0 - 0.03 * (i % 2)),
                          ridge=T["ridge"], moss_side=1, barge=i != 1, seed=11 + i, rowh=1.6,
                          ridge_cap=False)
        nd.cyl((x - hw - 0.35, yr + 0.3, 0), 0.6, 2 * hw + 0.7, "ridge", kit.rotZ(-90), 6, 0.05, color=T["ridge"])
        if i != 1:
            end_gables(nd, (x + (i - 1) * (hw + 0.05),), -hd - 0.05, hd + 0.05, ye, yr, posts=False)
            A.beams(nd, (x + (i - 1) * (hw + 0.05), h1 + 0.4, 0), RIGHT if i == 2 else LEFT, 2 * hd, ye - h1 - 0.4, posts=3,
                         braces=[(0, "x")])
    for sx in (-1, 1):
        nd.seg((sx * 15.1, 0.8, -hd - 0.1), (sx * 15.1, 9.6, -hd - 0.1), 0.5, "wood", color=PAL["bark"], bevel=0.0)
    A.chimney(nd, 5.0, 1.5, 3.2, 2.4, 9.0, 18.4, pots=2)
    A.chimney(nd, -15.8, -1.0, 2.0, 2.6, 0.0, 16.6, pots=0)
    A.flush(nd)
    return nd


def bakery(T):
    """Baker Crumble's bakery (Layout CrumbsbyBakery 26 x 18 x 20; the recipient window opening 6 x 7 above y 9 at the
    front centre stays open for the spot). Long storey, a round bread-oven dome on the side, chimneys, a striped
    awning, a carved loaf sign on an iron bracket."""
    nd = kit.Node("Bakery")
    hw, hd = 13.0, 10.0
    ye = 17.2
    plinth(nd, 0, 0, hw, hd, 6.4)
    nd.box((0, (6.8 + ye) / 2, 0), (hw + 0.05, (ye - 6.8) / 2, hd + 0.05), "plaster", None, 0.15, color=kit.C(252, 236, 206))
    A.quoins(nd, [(hw, -hd, 1, -1), (-hw, -hd, -1, -1), (hw, hd, 1, 1), (-hw, hd, -1, 1)], 0.8, 6.8)
    zf = -hd - 0.05
    A.beams(nd, (-8.5, 6.8, zf), FRONT, 9.0, ye - 6.8, posts=3, braces=[(0, "x")])
    A.beams(nd, (8.5, 6.8, zf), FRONT, 9.0, ye - 6.8, posts=3, braces=[(1, "x")])
    A.beams(nd, (0, 6.8, hd + 0.05), BACK, 2 * hw, ye - 6.8, posts=5, braces=[(0, "/"), (3, "\\")])
    nd.box((0, 12.5, zf - 0.02), (3.0, 3.5, 0.06), "flat", None, 0.0, color=kit.C(40, 36, 52), edges=False)
    for sx in (-1, 1):
        nd.box((sx * 3.45, 12.5, zf - 0.2), (0.45, 4.0, 0.25), "wood", None, 0.08, color=PAL["bark"], grain=1)
    nd.box((0, 16.4, zf - 0.25), (3.9, 0.45, 0.3), "wood", None, 0.08, color=PAL["bark"], grain=0)
    # bow shop window (bread on show) + door
    nd.box((-6.5, 3.9, zf - 0.7), (3.6, 2.4, 0.75), "wood", None, 0.12, color=T["trim"])
    A.win(nd, (-6.5, 1.9, zf - 1.45), FRONT, 6.0, 3.6, mull=(3, 1), **WHITE_SILL)
    for k in range(4):
        nd.hullp(kit.lumpy((0, 0, 0), (0.75, 0.42, 0.45), 18, seed=k), "bread", None, (-8.6 + k * 1.45, 2.35, zf - 1.4),
                 color=PAL["crust"] * (0.95 + 0.04 * k))
    A.doorway(nd, (6.5, 0.8, -hd), FRONT, 3.2, 5.2, color=T["doors"][0])
    A.win(nd, (10.6, 2.6, -hd), FRONT, 1.8, 2.4, shutter=T["shutter"], mull=(0, 1))
    for k in range(10):
        x0 = -11.0 + k * 2.2
        col = T["roof"] if k % 2 == 0 else PAL["cream"]
        nd.hullp([[x0, 7.0, zf], [x0 + 2.2, 7.0, zf], [x0, 5.6, zf - 3.2], [x0 + 2.2, 5.6, zf - 3.2],
                  [x0, 7.25, zf], [x0 + 2.2, 7.25, zf], [x0, 5.85, zf - 3.2], [x0 + 2.2, 5.85, zf - 3.2]], "flat", color=col)
        nd.hullp([[x0 + 0.05, 5.6, zf - 3.2], [x0 + 2.15, 5.6, zf - 3.2], [x0 + 1.1, 4.7, zf - 3.25], [x0 + 0.05, 5.85, zf - 3.25],
                  [x0 + 2.15, 5.85, zf - 3.25]], "flat", color=col)
    yr = A.gable_roof(nd, 2 * hw + 0.1, hd + 0.05, ye, 40, o=1.2, og=1.0, color=T["roof"], ridge=T["ridge"], moss_side=1,
                      soot=(-8.0, 0, 4.0), seed=13)
    end_gables(nd, (-hw - 0.05, hw + 0.05), -hd - 0.05, hd + 0.05, ye, yr)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        A.beams(nd, (sx * (hw + 0.05), 6.8, 0), n, 2 * hd, ye - 6.8, posts=4, braces=[(0, "/"), (2, "\\")])
    nd.lathe([(0, 0), (6.2, 0), (6.4, 0.6), (6.2, 2.6), (5.4, 5.0), (3.8, 6.9), (2.0, 7.9), (0, 8.2)], 16, "stone", None,
             (-hw - 1.6, 0.0, 2.0), color=PAL["honey"] * 0.96, course=0.9, block=1.3)
    nd.box((-hw - 6.6, 1.6, 2.0), (0.7, 1.4, 1.5), "flat", None, 0.1, color=kit.C(50, 34, 30))
    A.chimney(nd, -hw - 2.6, 2.0, 1.8, 1.8, 6.0, 13.5, pots=1)
    A.chimney(nd, -8.0, 4.0, 2.6, 2.6, ye - 1, yr + 2.4, pots=2)
    A.chimney(nd, 9.0, 4.5, 2.2, 2.2, ye - 1, yr + 1.8, pots=1)
    nd.seg((hw - 0.5, 12.0, zf), (hw - 0.5, 12.0, zf - 3.6), 0.28, "metal", color=PAL["iron"], bevel=0.0)
    nd.seg((hw - 0.5, 10.6, zf), (hw - 0.5, 12.0, zf - 2.6), 0.2, "metal", color=PAL["iron"], bevel=0.0)
    nd.hullp(kit.lumpy((0, 0, 0), (0.6, 1.25, 2.2), 40, seed=3, flat_bottom=False), "bread", None, (hw - 0.5, 10.4, zf - 2.6),
             color=PAL["crust"])
    for k in range(3):
        nd.box((hw - 1.05, 11.0, zf - 1.7 - k * 0.9), (0.08, 0.6, 0.15), "flat", kit.rotX(25), 0.0, color=PAL["crumb"], edges=False)
    A.flush(nd)
    return nd


def corner(T):
    """Crooked corner house: L-plan with a cross-gable, a round turret with a cone roof, a tall leaning chimney."""
    nd = kit.Node("Corner")
    plinth(nd, -2.5, -4.5, 8.5, 6.5, 5.2)
    plinth(nd, 6.5, 2.5, 5.0, 8.5, 5.2)
    ye1, ye2 = 10.6, 12.4
    nd.box((-2.5, (5.6 + ye1) / 2, -4.5), (8.55, (ye1 - 5.6) / 2, 6.55), "plaster", None, 0.15)
    nd.box((6.5, (5.6 + ye2) / 2, 2.0), (5.05, (ye2 - 5.6) / 2, 9.05), "plaster", None, 0.15)
    A.quoins(nd, [(11.5, -6.0, 1, -1)], 0.8, 5.6)
    A.beams(nd, (-4.0, 5.6, -11.05), FRONT, 14.0, ye1 - 5.6, posts=4, braces=[(0, "\\"), (2, "/")])
    A.beams(nd, (6.5, 5.6, -7.05), FRONT, 10.1, ye2 - 5.6, posts=3, braces=[(0, "x"), (1, "x")])
    A.beams(nd, (11.55, 5.6, 2.0), RIGHT, 18.0, ye2 - 5.6, posts=4, braces=[(1, "x")])
    A.beams(nd, (-11.05, 5.6, -4.5), LEFT, 13.0, ye1 - 5.6, posts=3, braces=[(0, "/")])
    A.beams(nd, (-2.5, 5.6, 2.05), BACK, 17.0, ye1 - 5.6, posts=3)
    A.beams(nd, (6.5, 5.6, 11.05), BACK, 10.0, ye2 - 5.6, posts=3)
    yr1 = A.gable_roof(nd, 17.2, 6.6, ye1, 50, o=0.9, og=0.9, t=(-2.9, 0, -4.5), color=T["roof"], ridge=T["ridge"], moss_side=1,
                       seed=17, rowh=1.6, ridge_cap=False)
    nd.cyl((-2.9 - 9.6, yr1 + 0.3, -4.5), 0.6, 19.2, "ridge", kit.rotZ(-90), 6, 0.05, color=T["ridge"])
    end_gables(nd, (-11.05,), -11.05, 2.05, ye1, yr1)
    yr2 = A.gable_roof(nd, 18.2, 5.1, ye2, 52, o=0.9, og=0.9, R=rotY(90), t=(6.5, 0, 2.0), color=T["roof"] * 0.97,
                       ridge=T["ridge"], moss_side=-1, seed=19, rowh=1.6, ridge_cap=False)
    nd.cyl((6.5, yr2 + 0.3, 2.0 - 10.1), 0.6, 20.2, "ridge", kit.rotX(90), 6, 0.05, color=T["ridge"])
    gable_tri(nd, (1.4, ye2, -7.05), (11.6, ye2, -7.05), ye2, yr2 - 0.4, FRONT)
    gable_tri(nd, (1.4, ye2, 11.05), (11.6, ye2, 11.05), ye2, yr2 - 0.4, BACK)
    nd.seg((6.5, ye2, -7.17), (6.5, yr2 - 1.0, -7.17), 0.45, "wood", color=PAL["bark"], bevel=0.0)
    A.doorway(nd, (-4.5, 0.8, -11.0), FRONT, 2.8, 4.6, color=T["doors"][2], step=False)
    A.win(nd, (-8.2, 2.3, -11.0), FRONT, 2.2, 2.4, shutter=T["shutter"], mull=(1, 1), flowers=T["flowers"])
    A.win(nd, (0.6, 2.3, -11.0), FRONT, 2.4, 2.4, shutter=T["shutter"], mull=(1, 1))
    for x in (-6.4, -1.6):
        A.win(nd, (x, 6.9, -11.05), FRONT, 2.0, 2.4, mull=(1, 1), **WHITE_SILL)
    A.win(nd, (6.5, 2.3, -7.0), FRONT, 3.0, 2.4, shutter=T["shutter"], mull=(2, 1), flowers=T["flowers"])
    A.win(nd, (6.5, 7.0, -7.05), FRONT, 2.6, 2.6, mull=(1, 1), **WHITE_SILL)
    A.win(nd, (6.5, ye2 + 1.6, -7.05), FRONT, 1.5, 1.7, mull=(1, 0), **WHITE_SILL)
    A.win(nd, (11.5, 2.3, 4.0), RIGHT, 2.4, 2.4, shutter=T["shutter"], mull=(0, 0))
    A.win(nd, (11.55, 7.2, -1.0), RIGHT, 2.0, 2.4, mull=(0, 0), **WHITE_SILL)
    tc = np.array([-11.0, 0.0, -11.0])
    nd.cyl(tc, 3.4, 0.8, "stone", None, 10, 0.1, color=PAL["drystone"], course=0.8, block=1.6)
    nd.cyl(tc + [0, 0.8, 0], 3.1, 6.0, "stone", None, 12, 0.1, color=PAL["honey"], course=1.1, block=1.5)
    nd.cyl(tc + [0, 6.8, 0], 3.2, 7.4, "plaster", None, 12, 0.1)
    nd.cyl(tc + [0, 14.1, 0], 3.5, 0.4, "wood", None, 10, 0.05, color=PAL["bark"])
    A.hip_cone(nd, tc + [0, 14.3, 0], 4.1, 7.5, color=T["roof"], seg=12, rows=4)
    A.win(nd, tc + [-2.3, 8.6, -2.3], np.array([-1.0, 0, -1.0]), 1.4, 2.2, mull=(0, 1), **WHITE_SILL)
    lr = kit.rotZ(-4)
    nd.box((-8.3, 10.0, -1.0), (1.3, 10.0, 1.4), "brick", lr, 0.12, color=PAL["brick"], soot_y=19.5)
    top = np.array([-8.3, 10.0, -1.0]) + lr @ np.array([0, 10.25, 0])
    nd.box(top, (1.6, 0.3, 1.7), "stone", lr, 0.1, color=PAL["drystone"], course=0.5, block=1.0)
    nd.lathe([(0, 0), (0.46, 0), (0.36, 0.9), (0.46, 1.2), (0.3, 1.2), (0.3, 1.0), (0, 1.0)], 8, "flat", lr, top + [0, 0.25, 0],
             color=PAL["clay"])
    A.flush(nd)
    return nd
