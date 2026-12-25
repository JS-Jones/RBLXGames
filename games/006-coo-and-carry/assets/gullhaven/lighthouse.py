"""Gullhaven's landmark set: the banded lighthouse (nodes LightBase, LightTower, LightRoom, LightLamp, LightRoof), the
headland cliff dressing (LightCliff, LightCap, LightStairs) and Captain Flounder's boat (Boat_Flounder).

Lighthouse frame = Layout.Towns.Gullhaven.landmark (base centre on the cliff top, y 24 in the world; front -Z faces
the town). Keeper Wick's window: sill top at (0, 80, -13) in the wall plane z = -13, a 6 x 7 dark opening, shutters
(the spot's) swing out at x = +-3 onto a flat bay; his little balcony sits below the flower box (floor top y 77.6).
LightLamp turns about local +Y (World/Gullhaven spins it); its lens and bullseyes go Neon in Roblox.
LightCliff / LightCap / LightStairs are authored in WORLD axes round (1262, 24, 175) (place with no rotation).
Boat_Flounder: origin = deck centre (y 0 = Layout's spot, deck 3 above the sea), bow toward -Z; deck centre clear.
"""
import numpy as np

import arch as A
import common as G
import kit
from kit import PAL, rotX, rotY, rotZ

WHITE = PAL["white"]
TEAL = PAL["seateal"]
BANDS = [(6.0, PAL["granite"]), (18.0, WHITE), (30.0, TEAL), (42.0, WHITE), (54.0, TEAL), (66.0, WHITE), (78.0, TEAL), (91.0, WHITE)]
LAMP = kit.C(255, 236, 180)
CLIFF_C = np.array([1262.0, 24.0, 175.0])


def r_at(y):
    return 14.6 - 2.2 * y / 90.0


def tower(T):
    nd = kit.Node("LightTower")
    prof = [(0, 6.0)] + [(r_at(y), y) for y in np.linspace(6.0, 90.0, 15)] + [(0, 90.0)]
    nd.lathe(prof, 32, "band", None, (0, 0, 0), bands=BANDS, u_r=13.0, angle=20)
    # stair windows spiralling up the sides (never on Wick's front bay), each with a white surround
    for ang, y in ((60, 14), (-70, 24), (120, 34), (-120, 44), (55, 52), (-60, 62), (150, 70), (-160, 28)):
        O, n = A.on_round(r_at(y) - 0.25, ang, y)
        G.sash(nd, O, n, 1.8, 3.0, mull=(0, 1))
    # Wick's bay: a flat white frame round the 6 x 7 opening (wall plane z = -13), a dark recess, a hood
    zf = -13.0
    for (x0, x1, y0, y1) in ((-4.8, -3.0, 77.6, 89.2), (3.0, 4.8, 77.6, 89.2), (-3.0, 3.0, 87.0, 89.2), (-3.0, 3.0, 77.6, 79.2)):
        nd.box(((x0 + x1) / 2, (y0 + y1) / 2, zf + 0.9), ((x1 - x0) / 2, (y1 - y0) / 2, 0.9), "band", None, 0.08,
               bands=[(200.0, WHITE)], u_r=13.0)
    nd.box((0, 83.5, zf + 1.6), (3.0, 3.5, 0.2), "flat", None, 0.0, color=kit.C(40, 44, 70), edges=False)
    nd.box((0, 89.5, zf - 0.2), (5.2, 0.35, 1.3), "wood", None, 0.08, color=PAL["seateald"], painted=True, grain=0)
    # Wick's balcony: a half-round floor on 3 iron brackets, a low railing well below the delivery sill
    nd.lathe([(0, 76.9), (4.6, 76.9), (4.6, 77.6), (0, 77.6)], 16, "wood", np.diag([1.0, 1, 0.75]), (0, 0, zf + 0.4),
             a0=np.pi, a1=2 * np.pi, color=PAL["wood"], grain=0, plank=0.5)
    for x in (-3.0, 0.0, 3.0):
        nd.seg((x, 74.0, zf + 0.6), (x, 76.9, zf - 2.0 * (1 - abs(x) / 5)), (0.3, 0.3), "metal", color=PAL["iron"], bevel=0.04)
    for k in range(9):
        a = np.pi + np.pi * (k + 0.5) / 9
        nd.box((np.cos(a) * 4.35, 78.7, zf + 0.4 + np.sin(a) * 4.35 * 0.75), (0.1, 1.1, 0.1), "metal", None, 0.0, color=PAL["iron"],
               edges=False)
    nd.lathe([(4.2, 79.8), (4.5, 79.8), (4.5, 80.0), (4.2, 80.0)], 16, "metal", np.diag([1.0, 1, 0.75]), (0, 0, zf + 0.4), a0=np.pi,
             a1=2 * np.pi, color=PAL["iron"])
    # gallery at the top: corbel ring, deck, iron railing
    nd.lathe([(r_at(86) - 0.3, 86.0), (r_at(90) + 3.4, 89.6), (r_at(90) + 3.4, 90.6), (0, 90.6)], 32, "stone", None, (0, 0, 0),
             color=PAL["granite"] * 1.05, course=0.8, block=2.0)
    rg = r_at(90) + 3.0
    for k in range(28):
        a = 2 * np.pi * (k + 0.5) / 28
        nd.box((np.sin(a) * rg, 91.9, -np.cos(a) * rg), (0.12, 1.3, 0.12), "metal", None, 0.0, color=PAL["iron"], edges=False)
    nd.lathe([(rg - 0.2, 93.1), (rg + 0.2, 93.1), (rg + 0.2, 93.4), (rg - 0.2, 93.4)], 32, "metal", None, (0, 0, 0), color=PAL["iron"])
    return nd


def base(T):
    """Granite plinth, front door with a porch, and the keeper's cottage beside the tower (right side)."""
    nd = kit.Node("LightBase")
    nd.lathe([(0, 0), (16.2, 0), (16.2, 1.0), (15.4, 1.4), (15.0, 6.0), (14.3, 6.4), (0, 6.4)], 32, "rstone", None, (0, 0, 0),
             color=PAL["granite"], u_r=15.5, course=1.1, block=2.2)
    zf = -15.2
    G.door(nd, (0, 0.0, zf), G.FRONT, 3.2, 6.0, color=PAL["seateald"])
    G.shingle_roof(nd, 5.2, 0.01, 7.8, 30, o=2.0, og=0.3, t=(0, 0, zf - 0.05), sides=(-1,), barge=False, ridge_cap=False)
    for sx in (-1, 1):
        nd.cyl((sx * 2.3, 0, zf - 1.9), 0.3, 6.9, "wood", None, 8, 0.05, color=WHITE, painted=True, grain=1)
    # keeper's cottage (to the right of the tower, ridge along x)
    cx, cz, hw, hd, ye = 21.0, 4.0, 7.0, 5.5, 8.0
    nd.box((cx, 0.35, cz), (hw + 0.3, 0.35, hd + 0.3), "stone", None, 0.1, color=PAL["granite"], course=0.7, block=1.6)
    G.clap_box(nd, (cx, (0.7 + ye) / 2, cz), (hw, (ye - 0.7) / 2, hd))
    G.door(nd, (cx + 2.5, 0.7, cz - hd), G.FRONT, 2.6, 5.4, color=PAL["seateald"])
    G.sash(nd, (cx - 2.6, 2.4, cz - hd), G.FRONT, 2.2, 3.0, shutter=PAL["seateald"], flowers=T["flowers"])
    G.sash(nd, (cx + hw, 2.4, cz), G.RIGHT, 2.2, 3.0, shutter=PAL["seateald"])
    yr = G.shingle_roof(nd, 2 * hw, hd, ye, 40, o=0.8, og=0.6, t=(cx, 0, cz), seed=4)
    G.gable_clap(nd, (cx + hw, ye, cz - hd), (cx + hw, ye, cz + hd), ye, yr - 0.3, G.RIGHT)
    G.stone_chimney(nd, cx + 4.0, cz + 1.5, 1.8, 1.8, ye - 1, yr + 2.0, pots=2)
    # a fence of white pickets round the cliff-top garden, a bench and a barrel
    for k in range(10):
        a = np.radians(-150 + k * 12)
        p = np.array([np.sin(a) * 26.0, 0, -np.cos(a) * 26.0])
        nd.box(p + [0, 1.4, 0], (0.18, 1.4, 0.18), "wood", None, 0.03, color=WHITE, painted=True, edges=False)
        if k < 9:
            q = np.array([np.sin(a + np.radians(12)) * 26.0, 0, -np.cos(a + np.radians(12)) * 26.0])
            nd.seg(p + [0, 2.1, 0], q + [0, 2.1, 0], (0.25, 0.15), "wood", color=WHITE, painted=True, bevel=0.0)
            nd.seg(p + [0, 0.9, 0], q + [0, 0.9, 0], (0.25, 0.15), "wood", color=WHITE, painted=True, bevel=0.0)
    return nd


def room(T):
    """The open lantern: parapet, 12 chunky glazing bars, top ring (the lamp shows between the bars)."""
    nd = kit.Node("LightRoom")
    rr = 8.0
    nd.lathe([(0, 90.6), (rr + 0.3, 90.6), (rr + 0.3, 93.2), (rr - 0.2, 93.4), (0, 93.4)], 24, "band", None, (0, 0, 0),
             bands=[(200.0, WHITE)], u_r=rr)
    for k in range(12):
        a = 2 * np.pi * k / 12
        p = np.array([np.sin(a) * rr, 0, -np.cos(a) * rr])
        nd.box(p + [0, 97.4, 0], (0.32, 4.0, 0.32), "metal", rotY(-np.degrees(a)), 0.05, color=PAL["seateald"] * 0.8)
    nd.lathe([(rr - 0.4, 101.2), (rr + 0.4, 101.2), (rr + 0.4, 101.9), (rr - 0.4, 101.9)], 24, "metal", None, (0, 0, 0),
             color=PAL["seateald"] * 0.8)
    for k in range(12):
        a = 2 * np.pi * (k + 0.5) / 12
        p = np.array([np.sin(a) * rr, 0, -np.cos(a) * rr])
        nd.box(p + [0, 95.6, 0], (rr * np.pi / 12 - 0.3, 0.1, 0.1), "metal", rotY(-np.degrees(a)), 0.0, color=PAL["seateald"] * 0.8,
               edges=False)
    return nd


def lamp(T):
    """The lens on its brass pedestal: a glowing barrel lens with prism rings and 2 big bullseyes (front and back);
    authored round local +Y (it turns), base at the lantern floor (y 93.4)."""
    nd = kit.Node("LightLamp")
    nd.lathe([(0, 93.4), (2.4, 93.4), (2.0, 94.2), (1.2, 94.6), (1.2, 95.0), (0, 95.0)], 14, "metal", None, (0, 0, 0), color=PAL["brass"])
    for y in (96.0, 97.2, 98.8, 100.0):
        nd.lathe([(3.25, y - 0.12), (3.55, y - 0.12), (3.55, y + 0.12), (3.25, y + 0.12)], 18, "metal", None, (0, 0, 0), color=PAL["brass"])
    for sz in (-1, 1):
        R = rotX(90) if sz < 0 else rotX(-90)
        nd.lathe([(1.9, -0.1), (2.3, -0.1), (2.3, 0.25), (1.9, 0.25)], 14, "metal", R, (0, 97.8, sz * 3.2), color=PAL["brass"])
    nd.lathe([(0, 100.6), (2.2, 100.6), (0.6, 102.0), (0, 102.0)], 12, "metal", None, (0, 0, 0), color=PAL["brass"])
    return nd


def lens(T):
    """The glowing part of the lamp (World sets it Neon): barrel lens + the 2 bullseyes; turns with LightLamp."""
    nd = kit.Node("LightLens")
    nd.lathe([(0, 95.0), (3.0, 95.0), (3.3, 96.5), (3.4, 98.0), (3.3, 99.5), (3.0, 100.6), (0, 100.6)], 18, "flat", None, (0, 0, 0),
             color=LAMP)
    for sz in (-1, 1):
        R = rotX(90) if sz < 0 else rotX(-90)
        nd.lathe([(0, 0), (1.9, 0), (1.7, 0.45), (1.0, 0.75), (0, 0.85)], 14, "flat", R, (0, 97.8, sz * 3.2), color=LAMP)
    return nd


def roof(T):
    nd = kit.Node("LightRoof")
    rr = 9.2
    A.tile_rings(nd, (0, 101.9, 0), [(rr, 0.0), (rr - 1.0, 1.6), (rr - 2.6, 3.2), (rr - 4.4, 4.5), (rr - 6.4, 5.4), (0.8, 6.0)],
                 color=TEAL, seg=24, tile=1.1, lip=0.35)
    nd.ball((0, 108.6, 0), 1.3, "metal", seg=12, rings=7, color=PAL["brass"])
    nd.cyl((0, 109.6, 0), 0.18, 4.2, "metal", None, 6, 0.03, color=PAL["iron"])
    for a in (0, 90):
        nd.box((0, 111.2, 0), (1.6, 0.08, 0.08), "metal", rotY(a), 0.0, color=PAL["iron"])
    # gull weathervane
    body = kit.lumpy((0, 0, 0), (0.6, 0.5, 1.2), 20, seed=7, flat_bottom=False)
    nd.hullp(body + [0, 114.2, 0], "flat", color=WHITE)
    for sx in (-1, 1):
        nd.hullp(np.array([[0, 114.4, -0.4], [0, 114.4, 0.5], [sx * 2.6, 115.4, 0.4], [sx * 2.4, 115.0, -0.2]]), "flat",
                 color=kit.C(170, 176, 190))
    nd.hullp(np.array([[0.1, 114.3, -1.1], [-0.1, 114.3, -1.1], [0, 114.5, -1.1], [0, 114.2, -1.8]]), "flat", color=kit.C(250, 190, 60))
    return nd


# ------------------------------------------------------------------ cliff dressing (world axes round CLIFF_C)
def _to_local(p):
    return np.asarray(p, float) - CLIFF_C


def cliff(T):
    """Faceted slate chunks round the lighthouse cliff (r 46, top y 24) and along the headland (x 1140-1240, z
    150-200, top 24), down below the sea (y -6); tops at 24.3 so the part rock never shows."""
    nd = kit.Node("LightCliff")
    rng = np.random.default_rng(31)
    n = 16
    for k in range(n):
        a0 = 2 * np.pi * k / n + rng.uniform(-0.04, 0.04)
        a1 = 2 * np.pi * (k + 1) / n + 0.05
        pts = []
        for a in (a0, (a0 + a1) / 2, a1):
            for (r, y) in ((40.0, 24.35), (46.4 + rng.uniform(-0.5, 1.5), 23.6), (48.0 + rng.uniform(0, 2.5), 14.0 + rng.uniform(-3, 3)),
                           (49.5 + rng.uniform(0, 3), 2.0), (47.0, -7.0), (40.0, -7.0)):
                pts.append([np.cos(a) * r, y - 24.0, np.sin(a) * r])
        nd.hullp(np.array(pts), "slate", color=PAL["rock"], strata=2.6, grass=True, moss=True, angle=22)
    for (z0, sgn) in ((150.0, -1), (200.0, 1)):
        for k in range(5):
            x0, x1 = 1136.0 + k * 20.0, 1136.0 + (k + 1) * 20.0 + 1.0
            out = rng.uniform(2.0, 4.0)
            pts = []
            for x in (x0, (x0 + x1) / 2, x1):
                for (dz, y) in ((-6.0, 24.35), (0.6, 23.5), (out, 12.0 + rng.uniform(-2, 2)), (out + 1.0, 1.0), (out, -7.0), (-6.0, -7.0)):
                    pts.append(_to_local([x, y, z0 + sgn * dz]))
            nd.hullp(np.array(pts), "slate", color=PAL["rock"], strata=2.6, grass=True, moss=True, angle=22)
    pts = []
    for z in (148.0, 175.0, 202.0):
        for (dx, y) in ((6.0, 24.35), (-0.6, 23.5), (-3.0, 12.0), (-3.8, 0.5), (6.0, 0.5)):
            pts.append(_to_local([1140.0 + dx, y, z]))
    nd.hullp(np.array(pts), "slate", color=PAL["rock"], strata=2.6, grass=True, moss=True, angle=22)
    return nd


def cap(T):
    """The grassy cliff top (disc r 41 + the headland strip) with a worn path from the stairs to the door."""
    nd = kit.Node("LightCap")
    prof = [(0, 0.25), (41.0, 0.25), (41.0, 0.0), (0, 0.0)]
    nd.lathe(prof, 32, "grass", None, (0, 0, 0), color=kit.C(130, 186, 90))
    a, b = _to_local([1136.0, 0, 145.0]), _to_local([1222.0, 0, 205.0])
    nd.box(((a[0] + b[0]) / 2, 0.125, (a[2] + b[2]) / 2), ((b[0] - a[0]) / 2, 0.125, (b[2] - a[2]) / 2), "grass", None, 0.0,
           color=kit.C(130, 186, 90), edges=False)
    return nd


def stairs(T):
    """Granite stairs up the headland's west face: from the quay (1131, 0, 214) north up to the top (1131, 24, 152)."""
    nd = kit.Node("LightStairs")
    nsteps = 24
    for k in range(nsteps):
        z = 213.0 - k * 2.5
        y = (k + 1) * 1.0
        c = _to_local([1131.0, y / 2, z])
        nd.box(c, (3.0, y / 2, 1.3), "stone", None, 0.06, color=PAL["granite"] * (0.97 + 0.06 * (k % 2)), course=1.0, block=1.8)
    for k in range(0, nsteps, 3):
        z = 213.0 - k * 2.5
        y = (k + 1) * 1.0
        c = _to_local([1127.8, y + 1.5, z])
        nd.box(c, (0.18, 1.5, 0.18), "metal", None, 0.0, color=PAL["iron"], edges=False)
    a, b = _to_local([1127.8, 4.0, 213.0]), _to_local([1127.8, 27.0, 153.0])
    nd.seg(a, b, (0.3, 0.3), "metal", color=PAL["iron"], bevel=0.03)
    return nd


# ------------------------------------------------------------------ Captain Flounder's boat
def boat(T):
    nd = kit.Node("Boat_Flounder")
    hull = []
    stations = ((-15.0, 0.4, -1.2, 1.6), (-12.0, 3.6, -3.0, 0.9), (-7.0, 6.0, -3.6, 0.5), (0.0, 6.6, -3.8, 0.3),
                (7.0, 6.2, -3.6, 0.4), (12.5, 5.0, -3.0, 0.7), (14.6, 4.0, -2.0, 1.0))
    for z, w, yk, sheer in stations:
        for sx in (-1, 1):
            hull += [[sx * w, sheer * 0.6, z], [sx * w * 0.8, yk * 0.55, z], [sx * w * 0.25, yk, z]]
    bands = [(-3.15, kit.C(96, 60, 46)), (-2.6, WHITE), (-0.35, TEAL), (5.0, WHITE)]
    nd.hullp(np.array(hull) + [0, -0.05, 0], "band", bands=bands, u_r=6.0)
    nd.box((0, -0.15, 0.0), (5.6, 0.2, 12.0), "wood", None, 0.05, color=kit.C(196, 160, 112), grain=2, plank=0.6)
    # bulwarks (white planks) along the sheer, a stem post at the bow
    for (z0, w0, s0), (z1, w1, s1) in zip([(s[0], s[1], s[3]) for s in stations[:-1]], [(s[0], s[1], s[3]) for s in stations[1:]]):
        for sx in (-1, 1):
            nd.seg((sx * w0 * 0.98, s0 * 0.6 + 0.6, z0), (sx * w1 * 0.98, s1 * 0.6 + 0.6, z1), (1.2, 0.35), "wood", up=(0, 1.0, 0),
                   color=WHITE, painted=True, bevel=0.05)
    nd.seg((0, -2.5, -15.6), (0, 2.6, -15.2), (0.7, 0.6), "wood", color=PAL["seateald"], painted=True)
    nd.seg((-4.4, 1.0, 14.6), (4.4, 1.0, 14.6), (2.2, 0.4), "wood", up=(0, 0, 1.0), color=TEAL, painted=True)
    # fenders (buoys) hanging over the sides
    for z in (-6.0, 0.0, 6.0):
        for sx in (-1, 1):
            G.buoy(nd, (sx * 6.9, -0.9, z), 0.55, WHITE if z else PAL["cheese"], band=TEAL if z == 0 else None)
    # wheelhouse aft (z 4.5 .. 11), clapboard, teal tin roof, windows all round, a life ring
    wz, hw, hd, ye = 7.8, 3.4, 3.2, 6.2
    G.clap_box(nd, (0, ye / 2, wz), (hw, ye / 2, hd))
    for x in (-1.6, 1.6):
        G.sash(nd, (x, 3.0, wz - hd), G.FRONT, 1.8, 2.0, mull=(1, 0))
    for sx, n in ((1, G.RIGHT), (-1, G.LEFT)):
        G.sash(nd, (sx * hw, 3.0, wz - 0.6), n, 1.8, 2.0, mull=(1, 0))
    G.door(nd, (0, 0.0, wz + hd), G.BACK, 2.0, 5.0, color=G.NAVY, step=False, fan=False)
    G.tin_roof(nd, 2 * hd, hw + 0.1, ye, 12, o=0.7, og=0.6, R=rotY(90), t=(0, 0, wz), seed=8)
    nd.lathe([(1.0, 0), (1.45, 0), (1.45, 0.35), (1.0, 0.35)], 14, "cloth", rotZ(90), (hw + 0.05, 3.2, wz + 1.8), color=WHITE,
             color2=PAL["cheese"], axis=1, stripe=0.6)
    nd.cyl((1.3, ye + 0.5, wz + 1.6), 0.25, 2.4, "metal", None, 8, 0.04, color=PAL["iron"])
    # the mast forward with boom and furled sail, rigging to bow and stern
    mz = -8.0
    nd.cyl((0, -0.2, mz), 0.45, 19.0, "wood", None, 10, 0.08, color=PAL["wood"] * 0.85, grain=1)
    nd.cyl((0, 4.2, mz), 0.28, 7.0, "wood", rotX(-90), 8, 0.05, color=PAL["wood"] * 0.85, grain=1)
    sail = kit.lumpy((0, 0, 0), (0.7, 0.75, 3.4), 24, seed=4, flat_bottom=False)
    nd.hullp(sail + [0, 4.9, mz + 3.6], "flat", color=PAL["cream"] * 0.95)
    for z in (mz + 1.3, mz + 3.6, mz + 5.9):
        nd.cyl((0, 4.9, z - 0.15), 0.8, 0.3, "rope", rotX(90), 8, 0.03, color=PAL["rope"], axis=1)
    G.rope_seg(nd, (0, 18.4, mz), (0, 2.4, -15.3), 0.08)
    for sx in (-1, 1):
        G.rope_seg(nd, (0, 17.0, mz), (sx * 5.6, 0.9, mz + 1.0), 0.07)
    G.rope_seg(nd, (0, 18.4, mz), (0, ye + 0.4, wz - hd), 0.07)
    nd.box((0.7, 18.2, mz), (0.7, 0.45, 0.04), "cloth", None, 0.0, color=TEAL, color2=WHITE, axis=1, stripe=0.3)
    # cargo: fish crates, a pile of net, lobster pots and a coil of rope, kept clear of the deck centre
    import market as MK
    import props as P
    for i, (x, z) in enumerate(((-3.6, -4.6), (-3.6, -2.4), (3.8, 2.6))):
        MK.crate(nd, (x, 0.75, z), 1.9, None, rotY(8 * i), seed=i)
        G.fish(nd, (x, 1.55, z), 0.5, rotY(60 + i * 40), seed=70 + i)
    netpile = kit.lumpy((0, 0, 0), (2.0, 0.8, 1.6), 26, seed=6)
    nd.hullp(netpile + [3.2, 0.2, -5.0], "net", color=PAL["net"] * 1.2, gap=PAL["seateald"] * 0.6, mesh=0.4)
    P.pot(nd, (-3.6, 0, 3.2), rotY(90), 0.9)
    P.rope_coil(nd, (2.8, 0, -10.6), 0.8)
    return nd


def builders(T):
    big = dict(res=2048, maxd=6, lean=False, wobble=0.03)
    return {
        "LightBase": (lambda: base(T), dict(res=1024, maxd=5, lean=False, wobble=0.03)),
        "LightTower": (lambda: tower(T), big),
        "LightRoom": (lambda: room(T), dict(res=512, maxd=3, lean=False, wobble=0.0, ground=None)),
        "LightLamp": (lambda: lamp(T), dict(res=512, maxd=2, lean=False, wobble=0.0, ground=None, ao=0.1)),
        "LightLens": (lambda: lens(T), dict(res=128, maxd=1, lean=False, wobble=0.0, ground=None, ao=0.0)),
        "LightRoof": (lambda: roof(T), dict(res=1024, maxd=3, lean=False, wobble=0.02, ground=None)),
        "LightCliff": (lambda: cliff(T), dict(res=2048, maxd=10, rays=6, lean=False, wobble=0.0, ground=None)),
        "LightCap": (lambda: cap(T), dict(res=1024, maxd=2, rays=4, ao=0.15, lean=False, wobble=0.0, ground=None)),
        "LightStairs": (lambda: stairs(T), dict(res=512, maxd=3, lean=False, wobble=0.0)),
        "Boat_Flounder": (lambda: boat(T), dict(res=1024, maxd=3, lean=False, wobble=0.02, ground=None)),
    }
