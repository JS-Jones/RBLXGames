"""Gullhaven's 5 house shapes (style.md town table: harbour on stilts, teal tin and shingle roofs, white clapboard):
NetShed (tall tarred net hut, tin roof, hoist), Cottage (clapboard on a granite plinth, shingle roof, dormer, porch),
HarbourHouse (tall narrow, bay window, roof walk), BoatShed (big doors, porthole, tin roof), Lookout (round granite
tower house, scale-tiled cone, gallery). Origin = base centre, front -Z. Nothing crosses a window or a door."""
import numpy as np

import arch as A
import common as G
import kit
from common import BACK, FRONT, LEFT, NAVY, RIGHT, TOWN
from kit import PAL, rotY

TAR = PAL["tar"]


def net_drape(nd, O, n, w, h, floats=True):
    """A fishing net hung flat on a wall (bottom centre O), with cork floats along the top rope."""
    R = kit.wall(n)
    O = np.asarray(O, float)
    pts = []
    for z in (0.08, 0.3):
        for (x, y) in ((-w / 2, h), (w / 2, h), (w * 0.42, h * 0.15), (-w * 0.38, 0.0), (0.05 * w, -0.3)):
            pts.append(O + R @ np.array([x, y, z]))
    nd.hullp(np.array(pts), "net", color=PAL["net"], gap=TAR * 1.1, mesh=0.5)
    G.rope_seg(nd, O + R @ np.array([-w / 2 - 0.3, h, 0.35]), O + R @ np.array([w / 2 + 0.3, h, 0.35]), 0.12)
    if floats:
        for k in range(5):
            x = -w / 2 + w * (k + 0.5) / 5
            nd.ball(O + R @ np.array([x, h - 0.15, 0.5]), 0.32, "flat", seg=6, rings=4, scale=(1.2, 0.8, 0.8), color=PAL["cheese"] * 0.95)


def net_shed(T=TOWN):
    """A tall tarred net hut: 10 x 24 x 10, gable (and hoist) to the front, a lean-to store on the right."""
    nd = kit.Node("NetShed")
    hw, hd, ye = 5.0, 5.0, 14.0
    nd.box((0, 0.4, 0), (hw + 0.35, 0.4, hd + 0.35), "stone", None, 0.15, color=PAL["granite"], course=0.8, block=1.5)
    nd.box((0, (ye + 0.8) / 2, 0), (hw, (ye - 0.8) / 2, hd), "wood", None, 0.12, color=TAR, grain=1, plank=0.85, seed=3)
    for sx in (-1, 1):
        for sz in (-1, 1):
            nd.box((sx * hw, (ye + 0.8) / 2, sz * hd), (0.3, (ye - 0.8) / 2, 0.3), "wood", None, 0.05, color=PAL["tarl"], grain=1)
    pitch = 58
    yr = ye + (hw + 0.1) * np.tan(np.radians(pitch))
    for z, n in ((-hd, FRONT), (hd, BACK)):
        pts = []
        for d in (0.0, -0.5):
            zz = z + np.asarray(n)[2] * d
            pts += [[-hw, ye, zz], [hw, ye, zz], [0, yr - 0.3, zz]]
        nd.hullp(np.array(pts), "wood", color=TAR, grain=1, plank=0.85, half=np.array([hw, (yr - ye) / 2, 0.25]))
    # big ground doors, loft door, hoist beam + pulley (above the loft door), a side window per floor
    G.door(nd, (0, 0.8, -hd), FRONT, 5.0, 7.0, color=PAL["seateald"], fan=False, casing=PAL["tarl"])
    nd.box((0, 4.3, -hd - 0.36), (0.12, 3.4, 0.05), "wood", None, 0.0, color=PAL["seateald"] * 0.7, edges=False)
    G.door(nd, (0, 9.6, -hd), FRONT, 3.0, 3.8, color=PAL["seateald"], fan=False, step=False, casing=PAL["tarl"])
    nd.seg((0, yr - 2.4, -hd + 1.0), (0, yr - 2.4, -hd - 3.2), (0.7, 0.7), "wood", color=PAL["tarl"], bevel=0.1)
    nd.cyl((0, yr - 3.4, -hd - 2.7), 0.45, 0.5, "metal", kit.rotZ(90), 8, 0.05, color=PAL["iron"])
    G.rope_seg(nd, (0, yr - 2.8, -hd - 2.7), (0, yr - 4.7, -hd - 2.7), 0.1)
    nd.box((0, yr - 4.9, -hd - 2.7), (0.25, 0.3, 0.1), "metal", None, 0.03, color=PAL["iron"])
    for y in (4.2, 10.0):
        G.sash(nd, (-hw, y, -1.0), LEFT, 1.8, 2.2, mull=(1, 0))
    G.sash(nd, (0.0, 10.4, hd), BACK, 1.8, 2.2, mull=(1, 0))
    # nets and floats on the left wall (clear of its windows), buoys on the front corner
    net_drape(nd, (-hw, 1.5, 2.6), LEFT, 4.0, 6.0)
    for k, (y, col) in enumerate(((6.0, PAL["white"]), (4.8, PAL["cheese"]), (3.6, PAL["seateal"]))):
        G.buoy(nd, (hw + 0.95, y, -hd - 0.4 - 0.2 * k), 0.55, col, band=PAL["seateald"] if k == 0 else None)
    G.rope_seg(nd, (hw + 0.95, 7.2, -hd - 0.4), (hw + 0.95, 3.0, -hd - 0.6), 0.08)
    # lean-to store on the right with its own tin roof
    lx = hw + 2.2
    nd.box((lx, 0.3, 1.0), (2.2, 0.3, 3.8), "stone", None, 0.1, color=PAL["granite"], course=0.6, block=1.4)
    nd.box((lx, 3.3, 1.0), (2.0, 3.0, 3.6), "wood", None, 0.1, color=PAL["tarl"], grain=1, plank=0.8)
    G.tin_roof(nd, 7.6, 2.2, 6.3, 22, o=0.6, og=0.3, R=rotY(90), t=(lx - 2.2, 0, 1.0), sides=(-1,), barge=False, cap=False, seed=4)
    G.tin_roof(nd, 2 * hd, hw + 0.1, ye, pitch, o=0.8, og=0.7, R=rotY(90), color=T["roof"], seed=1)
    nd.box((0, yr + 0.55, -hd - 0.2), (0.12, 0.9, 0.12), "metal", None, 0.03, color=PAL["iron"])
    return nd


def cottage(T=TOWN):
    """Clapboard cottage on a granite plinth: 17 x 16 x 12, shingle roof (ridge along x), gabled dormer, porch hood."""
    nd = kit.Node("Cottage")
    hw, hd, yp, ye = 8.5, 6.0, 0.7, 9.4
    nd.box((0, yp / 2, 0), (hw + 0.3, yp / 2, hd + 0.3), "stone", None, 0.12, color=PAL["granite"], course=0.7, block=1.6)
    G.clap_box(nd, (0, (yp + ye) / 2, 0), (hw, (ye - yp) / 2, hd))
    G.door(nd, (0, yp, -hd), FRONT, 2.8, 5.6, color=T["doors"][0])
    for sx in (-1, 1):
        G.sash(nd, (sx * 5.2, yp + 2.0, -hd), FRONT, 2.2, 3.2, shutter=T["shutter"], flowers=T["flowers"] if sx < 0 else None)
        G.sash(nd, (sx * 4.0, yp + 2.0, hd), BACK, 2.2, 3.2, shutter=T["shutter"])
    pitch = 42
    yr = G.shingle_roof(nd, 2 * hw, hd, ye, pitch, o=1.0, og=0.8, seed=3, moss_side=1, moss=0.4)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        G.gable_clap(nd, (sx * hw, ye, -hd), (sx * hw, ye, hd), ye, yr - 0.3, n)
        G.sash(nd, (sx * hw, ye + 0.9, 0), n, 1.8, 2.2, mull=(1, 0))
    # porch hood over the door on two brackets
    zf = -hd
    G.shingle_roof(nd, 4.0, 0.01, yp + 6.9, 32, o=1.5, og=0.3, t=(0, 0, zf - 0.05), sides=(-1,), barge=False, ridge_cap=False)
    for sx in (-1, 1):
        x = sx * 1.75
        nd.hullp([[x - 0.15, yp + 6.9, zf], [x + 0.15, yp + 6.9, zf], [x - 0.15, yp + 6.9, zf - 1.3], [x + 0.15, yp + 6.9, zf - 1.3],
                  [x - 0.15, yp + 5.7, zf], [x + 0.15, yp + 5.7, zf]], "wood", color=PAL["white"], grain=1, painted=True)
    # gabled dormer on the front slope (window centred, clear of the porch)
    t = np.tan(np.radians(pitch))
    dz0 = -hd + 2.2
    dy0 = ye + 2.2 * t
    G.clap_box(nd, (0, dy0 + 1.3, dz0 + 1.9), (1.9, 1.8, 2.1), corners=False)
    gy = dy0 + 3.1
    nd.hullp([[sx * 1.9, gy, dz0 - 0.2 + dz] for sx in (-1, 1) for dz in (0, 0.5)]
             + [[0, gy + 1.9 * np.tan(np.radians(45)) - 0.3, dz0 - 0.2 + dz] for dz in (0, 0.5)], "clap", color=PAL["clapw"])
    G.sash(nd, (0, dy0 + 0.4, dz0 - 0.2), FRONT, 1.7, 1.9, mull=(1, 0))
    G.shingle_roof(nd, 4.2, 1.9, gy, 45, o=0.5, og=0.45, R=rotY(90), t=(0, 0, dz0 + 1.7), seed=5)
    for sz in (-1, 1):
        nd.cyl((-hw - 0.9, ye - 1.0, sz * (hd + 1.0)), 0.26, 2 * hw + 1.8, "metal", kit.rotZ(-90), 8, 0.05, color=PAL["white"] * 0.9)
    G.stone_chimney(nd, hw + 1.1, 1.2, 2.2, 2.6, 0.0, yr + 2.2, pots=2)
    return nd


def harbour_house(T=TOWN):
    """Tall narrow harbour house: 13 x 28 x 12, three storeys of pale yellow clapboard, a bay, a roof walk."""
    nd = kit.Node("HarbourHouse")
    hw, hd, yp, ye = 6.5, 6.0, 0.7, 19.0
    col = PAL["clapy"]
    nd.box((0, yp / 2, 0), (hw + 0.3, yp / 2, hd + 0.3), "stone", None, 0.12, color=PAL["granite"], course=0.7, block=1.6)
    G.clap_box(nd, (0, (yp + ye) / 2, 0), (hw, (ye - yp) / 2, hd), color=col)
    for y in (6.4, 12.6):                                     # white string courses between the storeys
        nd.box((0, y, 0), (hw + 0.2, 0.22, hd + 0.2), "wood", None, 0.05, color=PAL["white"], painted=True, grain=0)
    G.door(nd, (-3.4, yp, -hd), FRONT, 2.6, 5.4, color=T["doors"][1])
    # the bay (ground floor right): a box out of the wall with 3 sashes and its own little roof
    bx, bz = 2.6, -hd - 0.75
    G.clap_box(nd, (bx, yp + 2.6, bz), (2.6, 2.6, 0.75), color=col, corners=False)
    G.sash(nd, (bx, yp + 1.5, -hd - 1.5), FRONT, 3.0, 2.9, mull=(2, 1))
    G.shingle_roof(nd, 5.4, 0.01, yp + 5.4, 28, o=1.0, og=0.15, t=(bx, 0, -hd - 1.5 + 0.02), sides=(-1,), barge=False, ridge_cap=False)
    for x in (-3.4, 3.4):
        G.sash(nd, (x, 7.4, -hd), FRONT, 2.0, 3.0, shutter=T["shutter"])
        G.sash(nd, (x, 13.6, -hd), FRONT, 2.0, 3.0, shutter=T["shutter"])
        G.sash(nd, (x, 7.4, hd), BACK, 2.0, 3.0)
        G.sash(nd, (x, 13.6, hd), BACK, 2.0, 3.0)
    G.sash(nd, (-3.0, 1.9, hd), BACK, 2.0, 3.0)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for y in (1.9, 7.4, 13.6):
            G.sash(nd, (sx * hw, y, 0), n, 1.8, 3.0)
    pitch = 34
    yr = G.shingle_roof(nd, 2 * hw, hd, ye, pitch, o=0.9, og=0.6, seed=7, moss_side=1, moss=0.3)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        G.gable_clap(nd, (sx * hw, ye, -hd), (sx * hw, ye, hd), ye, yr - 0.3, n, color=col)
        G.stone_chimney(nd, sx * (hw - 1.4), 2.4, 1.8, 2.0, ye - 2, yr + 2.4, pots=1)
    # roof walk: a deck on the ridge with a white railing of chunky balusters
    dy = yr + 1.0
    nd.box((0, dy, 0), (3.2, 0.25, 1.7), "wood", None, 0.08, color=PAL["wood"], grain=0, plank=0.5)
    for sx in (-1, 1):
        nd.box((sx * 2.4, (yr + dy) / 2 - 0.1, 0), (0.25, (dy - yr) / 2 + 0.2, 0.25), "wood", None, 0.03, color=PAL["white"], painted=True)
    for x in np.linspace(-3.0, 3.0, 7):
        for sz in (-1, 1):
            nd.box((x, dy + 0.85, sz * 1.5), (0.13, 0.6, 0.13), "wood", None, 0.0, color=PAL["white"], painted=True, edges=False)
    for z in (-0.75, 0.0, 0.75):
        for sx in (-1, 1):
            nd.box((sx * 3.0, dy + 0.85, z), (0.13, 0.6, 0.13), "wood", None, 0.0, color=PAL["white"], painted=True, edges=False)
    for sz in (-1, 1):
        nd.box((0, dy + 1.55, sz * 1.5), (3.15, 0.14, 0.16), "wood", None, 0.04, color=PAL["white"], painted=True, grain=0)
    for sx in (-1, 1):
        nd.box((sx * 3.0, dy + 1.55, 0), (0.16, 0.14, 1.6), "wood", None, 0.04, color=PAL["white"], painted=True, grain=2)
    return nd


def boat_shed(T=TOWN):
    """Boat shed: 21 x 16 x 18, granite base, weathered vertical boards, big white doors, a porthole, tin roof."""
    nd = kit.Node("BoatShed")
    hw, hd, yb, ye = 10.0, 9.0, 1.8, 9.0
    drift = kit.C(156, 146, 132)
    nd.box((0, yb / 2, 0), (hw + 0.25, yb / 2, hd + 0.25), "stone", None, 0.15, color=PAL["granite"], course=0.9, block=1.8)
    nd.box((0, (yb + ye) / 2, 0), (hw, (ye - yb) / 2, hd), "wood", None, 0.12, color=drift, grain=1, plank=0.9, seed=5)
    pitch = 30
    yr = ye + (hw + 0.1) * np.tan(np.radians(pitch))
    for z, n in ((-hd, FRONT), (hd, BACK)):
        pts = []
        for d in (0.0, -0.5):
            zz = z + np.asarray(n)[2] * d
            pts += [[-hw, ye, zz], [hw, ye, zz], [0, yr - 0.3, zz]]
        nd.hullp(np.array(pts), "wood", color=drift, grain=1, plank=0.9, half=np.array([hw, (yr - ye) / 2, 0.25]))
    # big double doors (white, X-braced), header beam, porthole in the gable
    dw, dh = 10.0, 8.0
    for sx in (-1, 1):
        c = np.array([sx * dw / 4, dh / 2, -hd - 0.15])
        nd.box(c, (dw / 4 - 0.05, dh / 2, 0.15), "wood", None, 0.05, color=PAL["white"], painted=True, grain=1, plank=0.7)
        for a, b in (((-1, -1), (1, 1)), ((-1, 1), (1, -1))):
            nd.seg(c + [a[0] * (dw / 4 - 0.5), a[1] * (dh / 2 - 0.5), -0.25], c + [b[0] * (dw / 4 - 0.5), b[1] * (dh / 2 - 0.5), -0.25],
                   (0.45, 0.16), "wood", up=(0, 0, 1.0), color=PAL["white"] * 0.93, bevel=0.0)
        nd.box(c + [0, dh / 2 - 0.4, -0.25], (dw / 4 - 0.1, 0.25, 0.08), "wood", None, 0.0, color=PAL["white"] * 0.93, grain=0)
        nd.box(c + [0, -dh / 2 + 0.4, -0.25], (dw / 4 - 0.1, 0.25, 0.08), "wood", None, 0.0, color=PAL["white"] * 0.93, grain=0)
        nd.ball(c + [-sx * (dw / 4 - 0.6), 0, -0.35], 0.2, "metal", seg=6, rings=4, color=PAL["iron"])
    nd.box((0, dh + 0.45, -hd - 0.3), (dw / 2 + 0.8, 0.45, 0.3), "wood", None, 0.08, color=PAL["seateald"], painted=True, grain=0)
    A.porthole(nd, (0, ye + 2.6, -hd - 0.3), FRONT, r=1.4)
    A.opening(nd, (0, 0, -hd), FRONT, dw / 2 + 0.9, 0.0, dh + 1.0)
    for sx, n in ((1, RIGHT), (-1, LEFT)):
        for z in (-4.5, 0.0, 4.5):
            G.sash(nd, (sx * hw, 4.0, z), n, 2.0, 2.2, mull=(1, 0))
    G.door(nd, (5.5, 0.0, hd), BACK, 2.6, 5.8, color=T["doors"][1], fan=False)
    G.sash(nd, (-4.5, 4.0, hd), BACK, 2.0, 2.2, mull=(1, 0))
    G.tin_roof(nd, 2 * hd, hw + 0.1, ye, pitch, o=0.9, og=0.7, R=rotY(90), color=T["roof"], seed=2)
    nd.cyl((0, yr + 0.3, -hd - 0.5), 0.12, 2.6, "metal", None, 6, 0.02, color=PAL["iron"])      # a little gull vane
    nd.hullp(kit.lumpy((0, 0, 0), (0.9, 0.45, 0.35), 20, seed=3) + [0, yr + 3.2, -hd - 0.5], "flat", color=PAL["white"])
    nd.hullp(np.array([[0.4, 0, -0.1], [0.4, 0, 0.1], [-0.6, 0.9, 0], [1.6, 0.6, 0], [0.4, 0.1, 0]]) + [0, yr + 3.3, -hd - 0.5], "flat",
             color=PAL["granite"] * 0.9)
    return nd


def lookout(T=TOWN):
    """Round lookout: a granite tower (r 6, 17 tall) with a gallery and a teal scale-tiled cone, plus a clapboard
    wing on the right. 22 x 28 x 14."""
    nd = kit.Node("Lookout")
    r, h = 6.0, 16.0
    nd.lathe([(0, 0), (r + 0.4, 0), (r + 0.4, 0.8), (r, 1.0), (r - 0.15, h), (0, h)], 20, "rstone", None, (0, 0, 0),
             color=PAL["granite"], u_r=r, angle=30)
    G.door(nd, (0, 0.6, -r + 0.05), FRONT, 2.6, 5.4, color=T["doors"][2])
    for ang, y in ((-45, 2.4), (45, 2.4), (180, 2.4), (-30, 8.4), (30, 8.4), (150, 8.4), (-150, 8.4), (-90, 8.4)):
        O, n = A.on_round(r - 0.1, ang, y)
        G.sash(nd, O, n, 1.6, 2.6, mull=(0, 1))
    # gallery: corbelled ring + deck + balustrade, then the lamp room drum and the cone
    nd.lathe([(r - 0.2, h - 1.4), (r + 1.8, h - 0.2), (r + 1.8, h + 0.3), (0, h + 0.3)], 20, "stone", None, (0, 0, 0),
             color=PAL["granite"] * 0.95, course=0.6, block=1.6)
    for k in range(20):
        a = 2 * np.pi * (k + 0.5) / 20
        nd.box((np.sin(a) * (r + 1.5), h + 1.1, -np.cos(a) * (r + 1.5)), (0.14, 0.8, 0.14), "wood", None, 0.0, color=PAL["white"],
               painted=True, edges=False)
    nd.lathe([(r + 1.35, h + 1.8), (r + 1.75, h + 1.8), (r + 1.75, h + 2.1), (r + 1.35, h + 2.1), (r + 1.35, h + 1.8)], 20, "wood", None,
             (0, 0, 0), color=PAL["white"], painted=True)
    nd.lathe([(0, h + 0.3), (r - 1.2, h + 0.3), (r - 1.2, h + 4.6), (0, h + 4.6)], 16, "clap", None, (0, 0, 0), color=PAL["clapw"])
    for ang in (0, 90, 180, 270):
        O, n = A.on_round(r - 1.15, ang, h + 1.3)
        G.sash(nd, O, n, 1.6, 2.4, mull=(1, 0))
    A.tile_rings(nd, (0, h + 4.6, 0), [(r + 0.2, 0.0), (r - 1.0, 2.0), (r - 2.4, 3.8), (r - 3.6, 5.2), (r - 4.8, 6.4), (0.4, 7.4)],
                 color=T["roof"], seg=16, tile=1.0, lip=0.3)
    A.finial(nd, (0, h + 12.0, 0), 2.0, color=PAL["brass"])
    nd.cyl((0, h + 14.0, 0), 0.1, 3.0, "metal", None, 6, 0.02, color=PAL["iron"])
    nd.box((0.9, h + 16.3, 0), (0.9, 0.55, 0.05), "cloth", None, 0.0, color=T["roof"], color2=PAL["white"], axis=1, stripe=0.55)
    # the clapboard wing (right), shingle roof ridge along z
    wx, ww, wd, we = r + 3.6, 4.2, 5.5, 7.6
    nd.box((wx, 0.35, 1.0), (ww + 0.25, 0.35, wd + 0.25), "stone", None, 0.1, color=PAL["granite"], course=0.7, block=1.6)
    G.clap_box(nd, (wx, (0.7 + we) / 2, 1.0), (ww, (we - 0.7) / 2, wd))
    G.sash(nd, (wx + 0.6, 2.4, 1.0 - wd), FRONT, 2.0, 2.8, shutter=T["shutter"], flowers=T["flowers"])
    G.sash(nd, (wx + ww, 2.4, 1.0), RIGHT, 2.0, 2.8, shutter=T["shutter"])
    yr = G.shingle_roof(nd, 2 * wd, ww, we, 40, o=0.8, og=0.6, R=rotY(90), t=(wx, 0, 1.0), seed=9)
    for z, n in ((1.0 - wd, FRONT), (1.0 + wd, BACK)):
        G.gable_clap(nd, (wx - ww, we, z), (wx + ww, we, z), we, yr - 0.3, n)
    G.stone_chimney(nd, wx + 1.5, 1.0 + wd - 1.4, 1.6, 1.6, we - 1, yr + 1.6, pots=1)
    return nd


HALF = {"NetShed": (7.8, 5.6), "Cottage": (10.0, 7.4), "HarbourHouse": (7.6, 7.6), "BoatShed": (11.0, 10.0), "Lookout": (11.5, 8.0)}
