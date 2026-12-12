"""The M1 guns (tiers 1-3) for Knock Out the Vacuum: Pop Pistol, Jab Revolver, Combo SMG (style.md "The 10 guns").

Each gun is designed in millimetres (a believable, chunky, toy-oversized profile; no real make, model, logo or text),
then scaled so its length matches style.md. Frame: +Y up, muzzle -Z, the grip point (the hand) at the origin.
Nodes: Body, Barrel, Mag, Detail (one shared 1024 atlas: colour + normal + roughness/metalness), Glow (untextured,
Neon in code) and Muzzle (a tiny marker at the muzzle tip). Revolver: Mag is the cylinder (it rotates about +Z through
`SPIN` below).
"""
import numpy as np

from bake import fbm, srgb, vnoise
from gunkit import band, extrude, fillet, fit, fluted, lathe, marker, merge, rbox, rot, sweep

Z = (0, 0, -1)   # lathe axis pointing at the muzzle


def bore(r_out, r_in, z_back, z_front, y, depth, mat, bevel=0.8, seg=40, x=0.0):
    """A barrel/muzzle tube along -Z: solid back cap, chamfered crown, a bore hole `depth` deep."""
    t0, t1 = -z_back, -z_front
    b = bevel
    prof = [(0, t0), (r_out - b, t0), (r_out - b, t0), (r_out, t0 + b), (r_out, t0 + b),
            (r_out, t1 - b), (r_out, t1 - b), (r_out - b, t1), (r_out - b, t1), (r_in + b * 0.6, t1), (r_in + b * 0.6, t1),
            (r_in, t1 - b * 0.6), (r_in, t1 - b * 0.6), (r_in, t1 - depth), (r_in, t1 - depth), (0, t1 - depth)]
    return lathe(prof, seg, (x, y, 0), Z, mat)


def rod(r, z0, z1, y, mat, x=0.0, bevel=None, seg=20):
    b = r * 0.3 if bevel is None else bevel
    t0, t1 = -z0, -z1
    prof = [(0, t0), (r - b, t0), (r, t0 + b), (r, t1 - b), (r - b, t1), (0, t1)]
    return lathe(prof, seg, (x, y, 0), Z, mat)


# =================================================================================================== POP PISTOL
def pop_pistol():
    LENGTH = 1.3
    BORE = 84.0
    # frame + grip (black polymer)
    frame_o = [(28, 62), (42, 64), (44, 56), (34, 47), (31, 38), (55, -52), (52, -60), (8, -60), (2, -52),
               (-26, 30), (-30, 44), (-36, 50), (-148, 50), (-153, 54), (-153, 62)]
    frame = extrude(fillet(frame_o, [3, 4, 4, 6, 4, 6, 5, 5, 6, 4, 4, 6, 3, 3, 2], 5), -14.5, 14.5, 3.6, "polymer")
    guard_path = [(-29, 36), (-31, 18), (-40, 7), (-62, 5), (-84, 6), (-97, 12), (-101, 28), (-101, 46), (-99, 52)]
    guard = extrude(band(guard_path, 8.0), -9, 9, 3.0, "polymer")
    trig = extrude(band([(-54, 50), (-57, 38), (-56, 26), (-52, 18)], [7, 6.5, 5.5, 4.5]), -3.6, 3.6, 1.6, "steel_dark")
    rail = rbox((0, 47, -112), (12.5, 3.5, 30), 1.5, "polymer", n=2)
    body = merge([frame, guard, trig, rail])

    # slide + barrel + guide rod (warm gunmetal)
    slide_o = [(30, 63), (30, 96), (26, 101), (-142, 101), (-157, 92), (-157, 63)]
    slide = extrude(fillet(slide_o, [2, 3, 4, 5, 3, 2], 5), -15.5, 15.5, 4.0, "slide")
    barrel = bore(8.2, 5.0, -150, -159.5, BORE, 14, "barrel")
    guide = rod(4.2, -150, -158.5, 70, "steel_dark")
    hood = rbox((0, 96.5, -26), (10.5, 4.8, 15), 1.5, "barrel", n=2)      # barrel hood showing in the port
    barrel_n = merge([slide, barrel, guide, hood])

    # mag baseplate
    mag = rbox((0, -63.5, 31), (16.5, 4.2, 26), 3.0, "polymer", n=2)
    mag = merge([mag, rbox((0, -58, 31), (13.5, 2.4, 22), 1.0, "steel_dark", n=2)])

    # details: sights, slide stop, mag release, takedown
    fs = extrude(fillet([(-136, 100), (-136, 109), (-141, 109), (-146, 100)], [1, 1.5, 1.5, 1], 3), -3, 3, 1.2, "sight")
    rs_l = extrude(fillet([(27, 100), (27, 110), (17, 110), (13, 100)], [1, 1.6, 1.6, 1], 3), -14.5, -3.2, 1.2, "sight")
    rs_r = extrude(fillet([(27, 100), (27, 110), (17, 110), (13, 100)], [1, 1.6, 1.6, 1], 3), 3.2, 14.5, 1.2, "sight")
    stop = extrude(fillet([(-30, 57), (-62, 57), (-66, 63), (-30, 64)], 2, 3), -17, -14, 1.0, "steel_dark")
    rel = rbox((-14.8, 38, -24), (2.2, 5, 5), 1.6, "steel_dark", n=1)
    take = lathe([(0, -16.6), (3.2, -16.6), (4.2, -15.8), (4.2, 15.8), (3.2, 16.6), (0, 16.6)], 16, (0, 57, -80), (1, 0, 0), "steel_dark")
    detail = merge([fs, rs_l, rs_r, stop, rel, take])

    glow = lathe([(0, 0), (6.0, 0), (6.0, 0.6), (0, 0.6)], 24, (0, BORE, -159.0), Z, "glow")
    muzzle = marker((0, BORE, -160.5), 0.8)

    nodes = [("Body", body), ("Barrel", barrel_n), ("Mag", mag), ("Detail", detail)]
    glows = [("Glow", glow), ("Muzzle", muzzle)]
    nodes, glows, MM = fit(nodes, glows, LENGTH)

    mats = {
        "polymer": dict(col=srgb(34, 32, 34), rough=0.72, metal=0.0, wear=srgb(74, 72, 74), weark=0.5),
        "slide": dict(col=srgb(98, 97, 100), rough=0.34, metal=0.9, wear=srgb(178, 176, 176), weark=1.0, brush=2),
        "barrel": dict(col=srgb(112, 110, 108), rough=0.3, metal=0.9, wear=srgb(180, 178, 174), weark=0.6, brush=2),
        "steel_dark": dict(col=srgb(58, 58, 62), rough=0.4, metal=0.85, wear=srgb(140, 140, 146), weark=0.8),
        "sight": dict(col=srgb(40, 40, 44), rough=0.5, metal=0.6, wear=srgb(110, 110, 114), weark=0.5),
    }

    def height(p, X):
        q = p / MM
        m = X["mat"]
        h = np.zeros(len(p))
        side = np.abs(X["n"][:, 0]) > 0.4
        # rear slide serrations: 8 grooves
        s = (m == "slide") & (q[:, 2] > -10) & (q[:, 2] < 24) & (q[:, 1] > 67) & (q[:, 1] < 97) & side
        g = np.abs(((q[:, 2] - 24) / 4.2) % 1.0 - 0.5) * 2
        h += np.where(s, -0.012 * np.clip(1 - g * 1.6, 0, 1) ** 0.6, 0)
        # ejection port edge (right side), a recessed rim
        port = (m == "slide") & (q[:, 0] > 9) & (q[:, 2] < -8) & (q[:, 2] > -44) & (q[:, 1] > 84)
        h += np.where(port, -0.01, 0)
        # grip stippling (sides, front + back straps of the grip)
        grip = (m == "polymer") & (q[:, 1] < 34) & (q[:, 1] > -50) & (q[:, 2] > -40) & (np.abs(X["n"][:, 0]) > 0.9)
        st = vnoise(q * MM, 0.0055)
        h += np.where(grip, -np.clip(st - 0.35, 0, 1) * 0.008, 0)
        # front/back strap grooves
        strap = (m == "polymer") & (q[:, 1] < 30) & (q[:, 1] > -48) & (q[:, 2] > -40) & (np.abs(X["n"][:, 0]) < 0.3)
        gs = np.abs(((q[:, 1] + 48) / 7) % 1.0 - 0.5) * 2
        h += np.where(strap, -0.006 * (gs < 0.4), 0)
        # accessory rail slots
        rl = (m == "polymer") & (q[:, 1] < 45) & (q[:, 1] > 40) & (q[:, 2] < -86) & (q[:, 2] > -140)
        gg = np.abs(((q[:, 2] + 86) / 9) % 1.0 - 0.5) * 2
        h += np.where(rl, -0.01 * (gg < 0.45), 0)
        # the slide/frame split line and a takedown notch
        return h

    def extra(X, col, rough, metal):
        q = X["p"] / MM
        m = X["mat"]
        n = X["n"]
        # orange safety tip: last 9 mm of the slide + the muzzle crown
        tip = ((m == "slide") & (q[:, 2] < -148)) | ((m == "barrel") & (q[:, 2] < -157) & (np.abs(n[:, 2]) > 0.3))
        col[tip] = srgb(255, 140, 40) * (0.85 + 0.15 * X["ao"][tip, None])
        rough[tip], metal[tip] = 0.45, 0.0
        # ejection port: dark recess on the right side of the slide
        port = (m == "slide") & (q[:, 0] > 9) & (q[:, 2] < -10) & (q[:, 2] > -42) & (q[:, 1] > 86)
        col[port] *= 0.35
        # 3-dot sights (cream)
        for c in ((0, 104.5, -136.5), (-8.5, 104.5, 27.2), (8.5, 104.5, 27.2)):
            d = np.linalg.norm(q - c, axis=1)
            dot = (m == "sight") & (d < 1.9) & (n[:, 2] > 0.6)
            col[dot] = srgb(246, 232, 200)
            rough[dot], metal[dot] = 0.4, 0.0
        # bore: black
        b = (m == "barrel") & (np.hypot(q[:, 0], q[:, 1] - BORE) < 5.2) & (q[:, 2] < -140)
        col[b] *= 0.15
        # a thin stamped gold star on the left of the frame (our only mark)
        star = (m == "polymer") & (n[:, 0] < -0.8) & star_mask(q[:, 2], q[:, 1], -122, 56.5, 3.2) & (q[:, 1] > 51)
        col[star] = srgb(214, 160, 70)
        rough[star], metal[star] = 0.35, 0.9

    return dict(name="Pop Pistol", nodes=nodes, glow=glows, mats=mats, height=height, extra=extra, scale=MM,
                glow_col=(1.0, 0.86, 0.6), glow_alpha=0.0)


def star_mask(x, y, cx, cy, r):
    a = np.arctan2(y - cy, x - cx)
    d = np.hypot(x - cx, y - cy)
    k = np.cos(5 * (a - np.pi / 2))
    rr = r * (0.55 + 0.45 * (k + 1) / 2) ** 1.6
    return d < rr


# =================================================================================================== JAB REVOLVER
def jab_revolver():
    LENGTH = 1.6
    CY = 72.0        # cylinder axis height
    BORE = 88.0      # = CY + chamber radius 16
    # grip frame (steel) + pillowed walnut panels; a raked, flared "banana" grip
    grip_o = [(4, 46), (5, 22), (12, -16), (21, -50), (25, -68), (34, -75), (64, -75), (71, -64), (64, -24),
              (52, 14), (42, 44), (36, 56)]
    grip_f = extrude(fillet(grip_o, [4, 10, 14, 10, 6, 6, 6, 8, 14, 12, 8, 4], 5), -11, 11, 3.0, "steel")
    panel_o = [(7, 44), (8, 22), (15, -16), (24, -50), (28, -66), (36, -72), (63, -72), (68, -62), (61, -24),
               (49, 14), (39, 44)]
    panels = extrude(fillet(panel_o, [5, 10, 14, 10, 6, 6, 6, 10, 14, 12, 6], 5), -17.5, 17.5, 7.5, "walnut", steps=3)
    # main frame (the window behind the cylinder is hidden inside the wider cylinder)
    frame_o = [(34, 56), (37, 86), (24, 100), (-4, 106), (-66, 106), (-74, 101), (-74, 60), (-64, 50), (-10, 44),
               (10, 44), (24, 48)]
    frame = extrude(fillet(frame_o, [4, 8, 6, 3, 3, 3, 4, 6, 4, 4, 4], 5), -12.5, 12.5, 3.2, "steel")
    guard = extrude(band([(3, 46), (1, 26), (-8, 15), (-28, 13), (-43, 22), (-47, 38), (-45, 48)], 7.0), -7.5, 7.5, 2.6, "steel")
    trig = extrude(band([(-17, 46), (-20, 34), (-18, 22), (-13, 16)], [8, 7, 6, 4.5]), -3.8, 3.8, 1.7, "steel")
    body = merge([grip_f, panels, frame, guard, trig])

    # barrel: thick round tube + full under-lug + vented top rib
    tube = bore(12.5, 5.4, -72, -205, BORE, 18, "steel", bevel=1.2, seg=44)
    lug = extrude(fillet([(-72, 60), (-200, 60), (-205, 70), (-205, 88), (-72, 88)], [2, 8, 3, 2, 2], 5), -10.5, 10.5, 4.5, "steel")
    rib = extrude(fillet([(-70, 94), (-203, 94), (-203, 104), (-70, 104)], [1, 2, 2, 1], 3), -6, 6, 1.8, "steel")
    shank = rod(15.0, -70, -80, BORE, "steel", bevel=1.8, seg=36)
    barrel = merge([tube, lug, rib, shank])

    # cylinder: big, 6 flutes, blued; z -8 .. -60
    cyl = fluted(27.0, 8.0, 60.0, 84, 6, 4.2, 24, 3.0, (0, CY, 0), Z, "blued", phase=np.pi / 6)
    pin = rod(3.4, -60, -68, CY, "steel")
    mag = merge([cyl, pin])

    # details: hammer, rear sight, front sight ramp, cylinder latch, side-plate screws
    ham_o = [(22, 92), (24, 104), (30, 113), (42, 119), (51, 117), (46, 109), (39, 99), (36, 88)]
    hammer = extrude(fillet(ham_o, [2, 5, 6, 4, 3, 5, 4, 2], 4), -6, 6, 2.2, "steel_dark")
    rsight = rbox((0, 108.5, 4), (8, 3.5, 9), 1.5, "steel_dark", n=2)
    fsight = extrude(fillet([(-186, 103), (-196, 116), (-202, 116), (-202, 103)], [1, 2, 1.5, 1], 3), -3.2, 3.2, 1.0, "steel_dark")
    latch = extrude(fillet([(18, 66), (2, 66), (2, 74), (18, 76)], 2.2, 3), -15.5, -12.0, 1.1, "steel_dark")
    screws = merge([lathe([(0, -13.6), (3.2, -13.6), (3.6, -13.0), (3.6, 13.0), (3.2, 13.6), (0, 13.6)], 14, (0, yy, zz), (1, 0, 0), "steel_dark")
                    for yy, zz in ((54, -40), (58, 16), (92, 18))])
    detail = merge([hammer, rsight, fsight, latch, screws])

    # glow: a thin static coil wrapped round the barrel's base (violet-white) between two thin bands
    hel = [(np.cos(a) * 13.8, BORE + np.sin(a) * 13.8, -86 - a / (2 * np.pi) * 9.0) for a in np.linspace(0, 2 * np.pi * 3, 96)]
    coil = sweep(hel, 1.1, "glow", seg=8, n=1, smooth=False)
    ring_a = lathe([(12.4, 0), (14.6, 0), (14.6, 1.6), (12.4, 1.6), (12.4, 0)], 40, (0, BORE, -83.5), Z, "glow")
    ring_b = lathe([(12.4, 0), (14.6, 0), (14.6, 1.6), (12.4, 1.6), (12.4, 0)], 40, (0, BORE, -114.5), Z, "glow")
    glow = merge([coil, ring_a, ring_b])
    muzzle = marker((0, BORE, -206), 0.8)

    nodes = [("Body", body), ("Barrel", barrel), ("Mag", mag), ("Detail", detail)]
    glows = [("Glow", glow), ("Muzzle", muzzle)]
    nodes, glows, MM = fit(nodes, glows, LENGTH)

    mats = {
        "steel": dict(col=srgb(170, 174, 182), rough=0.18, metal=1.0, wear=srgb(214, 218, 224), weark=0.4, brush=2),
        "blued": dict(col=srgb(88, 96, 120), rough=0.2, metal=0.95, wear=srgb(170, 176, 190), weark=1.0, brush=2),
        "steel_dark": dict(col=srgb(96, 98, 106), rough=0.3, metal=0.95, wear=srgb(170, 172, 180), weark=0.6),
        "walnut": dict(col=srgb(92, 56, 36), rough=0.42, metal=0.0, wear=srgb(126, 84, 54), weark=0.5, wood=True),
    }

    def height(p, X):
        q = p / MM
        m = X["mat"]
        h = np.zeros(len(p))
        # rib vent cuts (top of the rib)
        rb = (m == "steel") & (q[:, 1] > 103) & (q[:, 2] < -76) & (q[:, 2] > -198) & (np.abs(q[:, 0]) < 6.1)
        g = np.abs(((q[:, 2] + 76) / 12) % 1.0 - 0.5) * 2
        h += np.where(rb, -0.008 * (g < 0.35), 0)
        # hammer spur checkering
        hs = (m == "steel_dark") & (q[:, 2] > 30) & (q[:, 1] > 114)
        ck = np.sin(q[:, 2] * 2.2 + q[:, 1] * 2.2) * np.sin(q[:, 2] * 2.2 - q[:, 1] * 2.2)
        h += np.where(hs, ck * 0.002, 0)
        # cylinder chamber mouths (front face) + ratchet ring lines
        cyl = m == "blued"
        rr = np.hypot(q[:, 0], q[:, 1] - CY)
        ang = np.arctan2(q[:, 1] - CY, q[:, 0])
        for k in range(6):
            a = k * np.pi / 3
            cx, cy = np.cos(a) * 16.0, CY + np.sin(a) * 16.0
            d = np.hypot(q[:, 0] - cx, q[:, 1] - cy)
            front = cyl & (q[:, 2] < -59.0)
            h += np.where(front & (d < 5.0), -0.02, 0) + np.where(front & (d >= 5.0) & (d < 6.4), -0.006 * (6.4 - d), 0)
        # walnut: fine grain bump
        w = m == "walnut"
        h += np.where(w, (vnoise(q * [1, 0.05, 1] * MM, 0.004) - 0.5) * 0.0025, 0)
        del rr, ang
        return h

    def extra(X, col, rough, metal):
        q = X["p"] / MM
        m = X["mat"]
        n = X["n"]
        b = (m == "steel") & (np.hypot(q[:, 0], q[:, 1] - BORE) < 5.6) & (q[:, 2] < -190)
        col[b] *= 0.12
        cyl = m == "blued"
        for k in range(6):
            a = k * np.pi / 3
            d = np.hypot(q[:, 0] - np.cos(a) * 16.0, q[:, 1] - (CY + np.sin(a) * 16.0))
            hole = cyl & (q[:, 2] < -59.0) & (d < 5.0)
            col[hole] *= 0.1
            # brass case heads at the back face
            back = cyl & (q[:, 2] > -9.0) & (d < 6.0)
            col[back] = srgb(214, 160, 70)
            rough[back], metal[back] = 0.3, 1.0
        # brass oval medallion on the grip panels
        md = (m == "walnut") & (np.abs(n[:, 0]) > 0.85) & (((q[:, 2] - 30) / 5.5) ** 2 + ((q[:, 1] + 4) / 7.5) ** 2 < 1)
        col[md] = srgb(214, 160, 70) * 0.95
        rough[md], metal[md] = 0.3, 1.0
        # front sight insert: cream
        ins = (m == "steel_dark") & (q[:, 2] < -186) & (q[:, 1] > 108) & (n[:, 2] > 0.3)
        col[ins] = srgb(246, 232, 200)
        rough[ins], metal[ins] = 0.4, 0

    return dict(name="Jab Revolver", nodes=nodes, glow=glows, mats=mats, height=height, extra=extra, scale=MM,
                glow_col=(0.93, 0.87, 1.0), glow_alpha=1.0, spin=dict(node="Mag", axis=(0, 0, -1), at=(0, CY * MM, 0)))


# =================================================================================================== COMBO SMG
def combo_smg():
    LENGTH = 2.2
    BORE = 86.0
    # lower receiver + grip + guard (black polymer)
    lower_o = [(78, 48), (78, 74), (-150, 74), (-150, 48), (-96, 48), (-96, 40), (-58, 40), (-58, 48), (-14, 48),
               (-22, 34), (-10, -46), (-4, -58), (26, -60), (32, -50), (26, 0), (30, 36), (44, 48)]
    lower = extrude(fillet(lower_o, [6, 2, 2, 6, 2, 3, 3, 2, 6, 6, 6, 6, 6, 6, 8, 6, 6], 5), -19, 19, 3.5, "polymer")
    guard = extrude(band([(-16, 42), (-17, 22), (-26, 12), (-46, 12), (-56, 24), (-58, 40)], 6.5), -8, 8, 2.6, "polymer")
    trig = extrude(band([(-32, 46), (-35, 36), (-33, 26), (-28, 20)], [7, 6.5, 5.5, 4.5]), -3.6, 3.6, 1.6, "steel_dark")
    # front vertical grip with finger ridges
    vg_prof = [(0, 0)]
    for i, t in enumerate(np.linspace(4, 68, 17)):
        vg_prof.append((13.5 + (1.6 if i % 4 == 2 else 0) - (0.5 if i % 4 == 0 else 0), t))
    vg_prof += [(13.5, 72), (12.5, 76), (0, 76)]
    vgrip = lathe([(r, t) for r, t in vg_prof], 28, (0, 48, -128), (0, -1, 0), "polymer")
    vcap = lathe([(0, 0), (14.5, 0), (15.5, 1), (15.5, 5), (14.5, 6), (0, 6)], 28, (0, -26, -128), (0, -1, 0), "polymer")
    body = merge([lower, guard, trig, vgrip, vcap])

    # upper receiver (lime anodised panels on black) is part of Body too
    upper_o = [(78, 74), (78, 100), (70, 106), (-150, 106), (-150, 74)]
    upper = extrude(fillet(upper_o, [2, 4, 4, 3, 2], 4), -20, 20, 3.5, "anodised")
    body = merge([body, upper])

    # barrel: vented shroud + muzzle + compensator
    shroud = bore(17.0, 7.0, -148, -214, BORE, 6, "shroud", bevel=2.0, seg=48)
    muzzle_t = bore(8.0, 4.6, -212, -232, BORE, 16, "steel_dark", bevel=0.8)
    comp = lathe([(0, 214), (9.8, 214), (10.8, 215), (10.8, 226), (9.8, 227), (0, 227)], 28, (0, BORE, 0), Z, "steel_dark")
    barrel = merge([shroud, muzzle_t, comp])

    # stick magazine (silver), slight forward cant
    mag_o = [(-96, 44), (-58, 44), (-52, -150), (-90, -152)]
    magp = extrude(fillet(mag_o, [2, 2, 5, 5], 4), -12.5, 12.5, 3.0, "mag")
    mbase = extrude(fillet([(-56, -146), (-50, -164), (-96, -166), (-94, -146)], [2, 4, 4, 2], 4), -14.5, 14.5, 3.0, "polymer")
    mag = merge([magp, mbase])

    # details: top rail, red-dot sight, charging handle, folded wire stock
    rail = rbox((0, 111, -40), (10.5, 5.5, 96), 1.2, "rail", n=2)
    fpost = extrude(fillet([(-196, 100), (-200, 114), (-206, 114), (-208, 100)], [1, 1.5, 1.5, 1], 3), -3, 3, 1.0, "steel_dark")
    cap = rbox((0, 106, 74), (16, 10, 6), 3.0, "polymer", n=2)
    rd_mount = rbox((0, 119, 4), (11, 4.5, 20), 2.0, "steel_dark")
    rd_body = lathe([(0, -27), (11.5, -27), (11.5, -24), (15.5, -24), (15.5, -21), (14, -19), (14, 19), (15.5, 21), (15.5, 24),
                     (11.5, 24), (11.5, 27), (0, 27)], 40, (0, 138, 4), (0, 0, 1), "steel_dark")
    knob = lathe([(0, 0), (5.5, 0), (6.5, 1.5), (6.5, 7), (5.5, 8.5), (0, 8.5)], 20, (14, 138, 6), (1, 0, 0), "steel_dark")
    ch = merge([rbox((-24, 94, 30), (4, 4, 6), 1.5, "steel_dark"), rbox((-30, 94, 30), (4, 6.5, 7.5), 2.5, "steel_dark")])
    # folded wire stock along the left side: hinge at the rear, 2 struts forward, a curved butt loop at the front
    hinge = lathe([(0, -9), (7, -9), (8, -8), (8, 8), (7, 9), (0, 9)], 20, (-24, 70, 70), (0, 1, 0), "steel_dark")
    s1 = sweep([(-24, 62, 72), (-25.5, 62, 20), (-25.5, 62, -60), (-25.5, 62, -100)], 3.2, "wire", seg=12, n=4)
    s2 = sweep([(-24, 92, 72), (-25.5, 92, 20), (-25.5, 92, -60), (-25.5, 92, -100)], 3.2, "wire", seg=12, n=4)
    loop = sweep([(-25.5, 62, -100), (-26.5, 58, -112), (-27, 77, -120), (-26.5, 96, -112), (-25.5, 92, -100)], 3.6, "wire", seg=12, n=6)
    pad = extrude(fillet([(-104, 58), (-122, 62), (-122, 92), (-104, 96)], [3, 6, 6, 3], 4), -30.5, -24.5, 2.0, "polymer")
    detail = merge([rail, fpost, rd_mount, rd_body, knob, ch, hinge, s1, s2, loop, pad, cap])

    # glow: the red-dot lens (lime) + a lime stripe on each side of the upper receiver
    lens = lathe([(0, 0), (11.2, 0), (11.2, 0.8), (0, 0.8)], 32, (0, 138, -19.5), Z, "glow")
    lens2 = lathe([(0, 0), (11.2, 0), (11.2, 0.8), (0, 0.8)], 32, (0, 138, 25.5), (0, 0, 1), "glow")
    st_l = rbox((-20.2, 77.5, -40), (0.6, 1.5, 104), 0.4, "glow", n=2)
    st_r = rbox((20.2, 77.5, -40), (0.6, 1.5, 104), 0.4, "glow", n=2)
    glow = merge([lens, lens2, st_l, st_r])
    muzzle = marker((0, BORE, -233), 0.8)

    nodes = [("Body", body), ("Barrel", barrel), ("Mag", mag), ("Detail", detail)]
    glows = [("Glow", glow), ("Muzzle", muzzle)]
    nodes, glows, MM = fit(nodes, glows, LENGTH)

    mats = {
        "polymer": dict(col=srgb(30, 30, 32), rough=0.7, metal=0.0, wear=srgb(70, 70, 72), weark=0.5),
        "anodised": dict(col=srgb(120, 200, 70), rough=0.34, metal=0.5, wear=srgb(196, 200, 196), weark=0.9),
        "rail": dict(col=srgb(44, 44, 48), rough=0.42, metal=0.8, wear=srgb(150, 150, 156), weark=0.8),
        "shroud": dict(col=srgb(46, 46, 50), rough=0.4, metal=0.85, wear=srgb(140, 140, 146), weark=0.7, brush=2),
        "steel_dark": dict(col=srgb(50, 50, 54), rough=0.42, metal=0.85, wear=srgb(140, 140, 146), weark=0.7),
        "mag": dict(col=srgb(180, 184, 190), rough=0.28, metal=1.0, wear=srgb(220, 222, 226), weark=0.4, brush=1),
        "wire": dict(col=srgb(150, 154, 160), rough=0.25, metal=1.0, wear=srgb(210, 212, 216), weark=0.3),
    }

    def height(p, X):
        q = p / MM
        m = X["mat"]
        h = np.zeros(len(p))
        # shroud vent holes: 3 rows each side + top
        sh = m == "shroud"
        ang = np.arctan2(q[:, 1] - BORE, q[:, 0])
        zz = q[:, 2]
        holes = vent_mask(ang, zz)
        h += np.where(sh & holes, -0.02, 0)
        # mag ribs + witness holes
        mg = m == "mag"
        rib = np.abs(((q[:, 1] + 140) / 26) % 1.0 - 0.5) * 2
        h += np.where(mg & (np.abs(X["n"][:, 0]) > 0.6) & (q[:, 1] < 30), -0.006 * (rib < 0.18), 0)
        # grip stippling
        gr = (m == "polymer") & (q[:, 1] < 40) & (q[:, 1] > -56) & (q[:, 2] > -30)
        h += np.where(gr, (vnoise(q * MM, 0.012) - 0.5) * 0.006, 0)
        # picatinny-style cross slots on the rail top + sides
        rl = (m == "rail") & (q[:, 1] > 109)
        gs = np.abs(((q[:, 2] + 136) / 9.0) % 1.0 - 0.5) * 2
        h += np.where(rl, -0.012 * (gs < 0.42), 0)
        # ejection port recess + a panel line between upper and lower
        port = (m == "anodised") & (X["n"][:, 0] > 0.8) & (q[:, 2] < -60) & (q[:, 2] > -110) & (q[:, 1] > 82) & (q[:, 1] < 100)
        h += np.where(port, -0.012, 0)
        return h

    def vent_mask(ang, zz):
        # rows at 3 angles on each side (±35°, ±90°... ) and on top: holes every 11 mm
        out = np.zeros(len(ang), bool)
        for a in (np.radians(20), np.radians(90), np.radians(160)):
            for kz0 in range(5):
                zc = -158 - kz0 * 11.5
                d = np.hypot((zz - zc), (ang - a) * 17)
                out |= d < 3.4
        return out

    def extra(X, col, rough, metal):
        q = X["p"] / MM
        m = X["mat"]
        n = X["n"]
        # ejection port (right side of the upper): dark recess with a steel bolt face
        port = (m == "anodised") & (n[:, 0] > 0.8) & (q[:, 2] < -60) & (q[:, 2] > -110) & (q[:, 1] > 82) & (q[:, 1] < 100)
        col[port] = srgb(40, 40, 44) * (0.5 + 0.5 * X["ao"][port, None])
        rough[port], metal[port] = 0.4, 0.85
        sh = m == "shroud"
        ang = np.arctan2(q[:, 1] - BORE, q[:, 0])
        holes = sh & vent_mask(ang, q[:, 2])
        col[holes] *= 0.12
        b = (m == "steel_dark") & (np.hypot(q[:, 0], q[:, 1] - BORE) < 4.8) & (q[:, 2] < -225)
        col[b] *= 0.12
        # mag witness: a gold star stamp near the top of the mag (our only mark)
        star = (m == "mag") & (np.abs(n[:, 0]) > 0.8) & star_mask(q[:, 2], q[:, 1], -74, 10, 6)
        col[star] = srgb(214, 160, 70)
        rough[star] = 0.3

    return dict(name="Combo SMG", nodes=nodes, glow=glows, mats=mats, height=height, extra=extra, scale=MM,
                glow_col=(0.84, 1.0, 0.67), glow_alpha=1.0)


GUNS = {1: pop_pistol, 2: jab_revolver, 3: combo_smg}


# =================================================================================================== painter
def painter(spec):
    def paint(X, mats):
        m = X["mat"]
        n = len(m)
        col = np.zeros((n, 3))
        rough = np.zeros(n)
        metal = np.zeros(n)
        wear = np.zeros((n, 3))
        wk = np.zeros(n)
        brush = np.zeros(n)
        wood = np.zeros(n, bool)
        for k, d in mats.items():
            s = m == k
            col[s] = d["col"]
            rough[s] = d["rough"]
            metal[s] = d["metal"]
            wear[s] = d.get("wear", d["col"])
            wk[s] = d.get("weark", 0.5)
            brush[s] = d.get("brush", 0)
            wood[s] = d.get("wood", False)
        p = X["p"]
        # large-scale tone variation + micro speckle
        lo = fbm(p, 0.18, 2)
        mi = vnoise(p * [1, 1, 1], 0.01)
        col *= (0.94 + 0.12 * lo)[:, None] * (0.97 + 0.06 * mi)[:, None]
        rough = rough + (lo - 0.5) * 0.08 + (mi - 0.5) * 0.06
        # brushed streaks along Z (slides, barrels)
        bs = brush > 0
        if bs.any():
            st = vnoise(p[bs] * [60, 60, 1.0], 0.02)
            col[bs] *= (0.95 + 0.1 * st)[:, None]
            rough[bs] += (st - 0.5) * 0.08
        # walnut grain: stretched noise along the grip axis + darker rings
        if wood.any():
            q = p[wood]
            g = fbm(q * [3.0, 0.25, 3.0], 0.02, 3)
            rings = np.sin((q[:, 0] * 0 + q[:, 2] * 3 + g * 6) * 40) * 0.5 + 0.5
            col[wood] *= (0.78 + 0.3 * rings ** 2 * g)[:, None]
        # edge wear: lighter on convex edges, modulated by noise so it chips
        ew = np.clip((X["e"] - 0.35) * 2.2, 0, 1) * (0.55 + 0.45 * vnoise(p, 0.006)) * wk
        col = col * (1 - ew[:, None]) + wear * ew[:, None]
        rough = rough - ew * 0.12 * (metal > 0.5)
        # grooves from the height map: darker cavities
        cav = np.clip(-X["h"] / 0.012, 0, 1)
        col *= (1 - 0.55 * cav)[:, None]
        # ambient occlusion
        ao = X["ao"]
        col *= (0.28 + 0.72 * ao ** 0.8)[:, None]
        rough = rough + (1 - ao) * 0.15
        spec["extra"](X, col, rough, metal)
        return np.clip(col, 0, 1), np.clip(rough, 0.05, 1), np.clip(metal, 0, 1)
    return paint
