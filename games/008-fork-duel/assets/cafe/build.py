#!/usr/bin/env python3
"""The cafe props (game 008): the duel table, chair, plate, pendant lamp and counter pieces. Owner: world-builder.

Exact hard-surface geometry (assets/hs.py). Nodes (pack "Cafe"):
  Cloth       the play surface, exactly 10 x 20 (TABLE frame: origin = the top centre, y = 0 on top): a cream gingham
              field, the side-coloured scoring bands (side 1 blueberry at -z, side 2 strawberry at +z) behind a crisp
              white line at |z| = 7.5, a dashed chocolate middle line with a pink centre dot. Painted, not tinted.
  TableRim    a dark chocolate bullnose moulding around the cloth (the deadly edge reads as a dark band)
  TableBase   apron and four turned legs (TABLE frame, down to the floor at y = -3)
  Plate       a china plate with a rim band (tinted: MeshPart.Color = the side colour), radius 1.3 (PLATE frame:
              origin = the centre of its base)
  ChairFrame  a bentwood bistro chair (CHAIR frame: origin = the floor under the seat centre, faces -Z), seat top
              at y = 2.4;  ChairCushion  its cushion (tinted: the side colour)
  Shade       a pendant lamp shade (origin = the bulb), Bulb (Neon in code)
  Stand, Dome a cake stand and its glass dome (origin = the base centre); Mug; Jar (tinted lid)

    python3 games/008-fork-duel/assets/cafe/build.py [--cached]
"""
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import common as C  # noqa: E402
import hs  # noqa: E402

T = C.T
HW, HL = 5.0, 10.0
TOP_H = 3.0
WOOD, WOOD_D, WOOD_L = T["Wood"], T["WoodDark"], T["WoodLight"]
CHOC = C.rgb(84, 50, 38)
WHITE = C.rgb(255, 255, 255)


def box_part(c, half, r=0.05, n=4):
    """A rounded box (meshkit.rbox) as a Part."""
    p = C.K.rbox(c, half, r, n)
    p.n = C.K.vertex_normals(p.v, p.f)
    return hs.outward(p)


# ---------------------------------------------------------------- table
def cloth_part():
    th, b = 0.25, 0.06
    from shapely.geometry import box as sbox
    outline = sbox(-HW, -HL, HW, HL)
    p = hs.plate(outline, lambda x, z: np.full_like(x, -th / 2), lambda x, z: np.full_like(x, th / 2),
                 lambda x, z: np.full_like(x, b), edge=0.12, grid=0.5, rings=(0, 0.01, 0.03, 0.06))
    return p


def cloth_paint(p, n, m):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    cream = T["Cream"]
    # gingham: soft butter checks (1 stud) in the neutral field
    cx = (np.floor(x + 0.5) % 2 == 0)
    cz = (np.floor(z + 0.5) % 2 == 0)
    g = cx.astype(float) * 0.5 + cz.astype(float) * 0.5
    col = cream * (1 - 0.1 * g[:, None]) + T["Butter"] * (0.16 * g[:, None])
    az = np.abs(z)
    side1 = z < 0
    band = az >= 7.5
    bcol = np.where(side1[:, None], T["Side1"], T["Side2"])
    lite = np.where(side1[:, None], T["Side1Light"], T["Side2Light"])
    # zone: a lighter field with diagonal stripes of the side colour, so it reads as "this end is yours"
    stripe = (np.sin((x + z) * 2.2) > 0.2).astype(float)
    zone = lite * (1 - 0.35 * stripe[:, None]) + bcol * (0.35 * stripe[:, None])
    col = np.where(band[:, None], zone, col)
    # crisp white line, then a side-colour line, at the zone's front edge
    line = (az >= 7.5) & (az < 7.68)
    col[line] = WHITE
    line2 = (az >= 7.68) & (az < 7.82)
    col[line2] = bcol[line2]
    # middle: dashed chocolate line and the centre dot
    dash = (np.abs(z) < 0.09) & (np.sin(x * np.pi / 0.7) > -0.3)
    col[dash] = CHOC
    dot = np.hypot(x, z) < 0.32
    col[dot] = T["CakePink"]
    ring = (np.hypot(x, z) >= 0.32) & (np.hypot(x, z) < 0.4)
    col[ring] = WHITE
    # sides of the cloth slab (below the top face): plain cream
    side = n[:, 1] < 0.5
    col[side] = cream * 0.92
    return np.clip(col, 0, 1), np.ones(len(p))


def rim_part():
    """A bullnose moulding swept around the cloth: inner face flush with the cloth, top just below the cloth top."""
    r_c = 0.25
    w, h = 0.42, 0.75

    def path(u):
        # rounded rectangle offset outward by w / 2 around (HW, HL), param u in [0, 1)
        a, bb = HW + w / 2 - r_c, HL + w / 2 - r_c
        L = [2 * a, np.pi * r_c / 2, 2 * bb, np.pi * r_c / 2] * 2
        tot = sum(L)
        s = (u % 1) * tot
        P = np.zeros(u.shape + (2,))
        Nn = np.zeros(u.shape + (2,))
        acc = 0.0
        segs = [("line", (-a, -bb - r_c), (1, 0), (0, -1)), ("arc", (a, -bb), -np.pi / 2),
                ("line", (a + r_c, -bb), (0, 1), (1, 0)), ("arc", (a, bb), 0.0),
                ("line", (a, bb + r_c), (-1, 0), (0, 1)), ("arc", (-a, bb), np.pi / 2),
                ("line", (-a - r_c, bb), (0, -1), (-1, 0)), ("arc", (-a, -bb), np.pi)]
        for (kind, *args), ln in zip(segs, L):
            sel = (s >= acc) & (s < acc + ln + 1e-9)
            t = (s[sel] - acc)
            if kind == "line":
                o, d, nn = args
                P[sel] = np.stack([o[0] + d[0] * t, o[1] + d[1] * t], -1)
                Nn[sel] = nn
            else:
                c, a0 = args
                ang = a0 + t / r_c
                P[sel] = np.stack([c[0] + r_c * np.cos(ang), c[1] + r_c * np.sin(ang)], -1)
                Nn[sel] = np.stack([np.cos(ang), np.sin(ang)], -1)
            acc += ln
        return P, Nn

    # cross-section (offset along the outward normal, y): a rounded bullnose, inner face at -w / 2
    prof = []
    for ang in np.linspace(np.pi, 0, 12):
        prof.append((w / 2 * np.cos(ang) * 1.0, -0.02 - 0.13 + 0.13 * np.sin(ang) if ang > np.pi / 2 else -0.02 - 0.13 + 0.13 * np.sin(ang)))
    prof = [(-w / 2, -0.03)] + [(w / 2 * np.cos(a), -0.16 + 0.14 * np.sin(a)) for a in np.linspace(np.pi * 0.85, 0, 12)]
    prof += [(w / 2, -h * 0.55), (w / 2 - 0.08, -h * 0.62), (w / 2 - 0.08, -h), (-w / 2, -h), (-w / 2, -0.03)]
    prof = np.array(prof)
    pv = np.linspace(0, 1, len(prof))

    def fn(U, Vv):
        P, Nn = path(U)
        o = np.interp(Vv, pv, prof[:, 0])
        y = np.interp(Vv, pv, prof[:, 1])
        return np.stack([P[..., 0] + Nn[..., 0] * o, y, P[..., 1] + Nn[..., 1] * o], -1)
    return hs.grid_surface(fn, 320, len(prof), wrap_u=True, crease=40)


def leg_part(x, z, top=-0.55, floor=-TOP_H):
    h = top - floor
    prof = [(0.0, 0.0), (0.34, 0.0), (0.36, 0.05), (0.3, 0.14), (0.2, 0.3), (0.17, 0.5), (0.2, 0.62), (0.26, 0.7),
            (0.2, 0.78), (0.17, 0.95), (0.2, 1.15), (0.27, 1.45), (0.3, 1.6), (0.3, 1.62), (0.33, 1.65), (0.33, 1.75),
            (0.0, 1.75)]
    prof = [(r, z_ * h / 1.75) for r, z_ in prof]
    leg = hs.yup(hs.lathe(prof, 32, crease=40))
    return hs.transform(leg, None, (x, floor, z))


def base_part():
    parts = [box_part((0, -0.55, 0), (HW - 0.45, 0.28, HL - 0.45), 0.08)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            parts.append(leg_part(sx * (HW - 0.9), sz * (HL - 1.4), top=-0.6))
    return hs.merge(parts)


def wood_paint(base, axis=0, k=3.0):
    base = np.asarray(base, np.float64)

    def paint(p, n, m):
        u = p[:, axis] * k + 0.6 * np.sin(p[:, (axis + 1) % 3] * 1.3 + p[:, (axis + 2) % 3] * 0.7)
        g = 0.5 + 0.5 * np.sin(u * 6.0 + np.sin(u * 1.7) * 2)
        c = base * (0.9 + 0.12 * g)[:, None]
        c = c * (0.9 + 0.1 * np.clip(n[:, 1] * 0.5 + 0.5, 0, 1))[:, None]
        return np.clip(c, 0, 1), np.ones(len(p))
    return paint


# ---------------------------------------------------------------- plate
def plate_part(R=1.3):
    prof = [(0.0, 0.0), (R * 0.55, 0.0), (R * 0.58, 0.02), (R * 0.6, 0.035), (R * 0.62, 0.03), (R * 0.85, 0.08),
            (R * 0.97, 0.12), (R, 0.135), (R * 0.995, 0.15), (R * 0.97, 0.15), (R * 0.85, 0.105), (R * 0.62, 0.055),
            (R * 0.6, 0.05), (0.0, 0.05)]
    return hs.yup(hs.lathe(prof, 96, crease=None))


def plate_paint(p, n, m):
    r = np.hypot(p[:, 0], p[:, 2])
    k = np.ones(len(p)) * 1.0
    over = np.tile(WHITE * 0.98, (len(p), 1))
    oa = np.ones(len(p))
    band = (r > 1.3 * 0.8) & (r < 1.3 * 0.93) & (n[:, 1] > 0.3)
    oa[band] = 0.0     # the tinted side-colour band
    gold = (r >= 1.3 * 0.93) & (r < 1.3 * 0.955) & (n[:, 1] > 0.3)
    over[gold] = C.rgb(255, 200, 92)
    return k, over, oa


# ---------------------------------------------------------------- chair
SEAT_Y = 2.4


def chair_frame_part():
    """A classic cafe chair: four turned legs with a stretcher ring, a seat rim under the cushion, two turned
    uprights and a curved, rounded backrest panel (behind the seat, +Z)."""
    parts = []

    def hoop(U, Vv, R=1.35, y=SEAT_Y - 0.32, rt=0.09):
        a = U * 2 * np.pi
        b = Vv * 2 * np.pi
        r = R + rt * np.cos(b)
        return np.stack([r * np.cos(a), y + rt * 1.3 * np.sin(b), r * np.sin(a)], -1)
    parts.append(hs.grid_surface(hoop, 96, 12))
    parts.append(hs.grid_surface(lambda U, Vv: hoop(U, Vv, R=1.0, y=0.8, rt=0.06), 72, 10))
    for i in range(4):
        a = np.pi / 4 + i * np.pi / 2
        x, z = np.cos(a) * 1.0, np.sin(a) * 1.0
        prof = [(0.0, 0.0), (0.12, 0.0), (0.13, 0.05), (0.1, 0.3), (0.09, 0.75), (0.13, 0.82), (0.09, 0.9),
                (0.11, 1.6), (0.14, SEAT_Y - 0.42), (0.14, SEAT_Y - 0.3), (0.0, SEAT_Y - 0.3)]
        parts.append(hs.transform(hs.yup(hs.lathe(prof, 20, crease=40)), None, (x, 0, z)))
    # uprights from the seat to the backrest
    for sx in (-1, 1):
        prof = [(0.0, 0.0), (0.1, 0.0), (0.08, 0.3), (0.11, 0.55), (0.08, 0.8), (0.09, 1.25), (0.0, 1.28)]
        parts.append(hs.transform(hs.yup(hs.lathe(prof, 16, crease=40)), None, (sx * 0.6, SEAT_Y - 0.1, 1.04)))
    # curved backrest panel: an arc of a cylinder (radius 1.25 about the seat axis), rounded edges
    def panel(U, Vv):
        # U: around the outline of the panel's cross-section (a rounded slab: width along the arc, height)
        # parameterise as a closed loop in (s, h): s in [-1, 1] along the arc, h in [0, 1]
        t = U * 2 * np.pi
        cs, sn = np.cos(t), np.sin(t)
        sq = 4.0
        s_ = np.sign(cs) * np.abs(cs) ** (2 / sq)
        h_ = np.sign(sn) * np.abs(sn) ** (2 / sq)
        ang = s_ * np.radians(48)
        y = SEAT_Y + 1.6 + h_ * 0.5 + 0.12 * (1 - s_ ** 2)     # the top edge arches up in the middle
        thick = 0.08 * (2 * Vv - 1)
        r = 1.2 + thick
        return np.stack([r * np.sin(ang), y, r * np.cos(ang)], -1)

    def panel_face(U, Vv):
        return panel(U, Vv)
    # build the panel as two faces (front / back) plus a rim
    n_u = 96
    us = np.linspace(0, 1, n_u, endpoint=False)
    outer = panel(us, np.ones_like(us))
    inner = panel(us, np.zeros_like(us))
    # rim: a loop of quads between inner and outer
    v = list(outer) + list(inner)
    f = []
    for i in range(n_u):
        j = (i + 1) % n_u
        f += [(i, j, n_u + i), (j, n_u + j, n_u + i)]
    # faces: fan from centre points
    co = len(v)
    v.append(panel(np.array([0.0]), np.array([1.0]))[0] * 0 + np.array([0, SEAT_Y + 1.6 + 0.12, 1.28]))
    ci = len(v)
    v.append(np.array([0, SEAT_Y + 1.6 + 0.12, 1.12]))
    for i in range(n_u):
        j = (i + 1) % n_u
        f += [(co, j, i), (ci, n_u + i, n_u + j)]
    parts.append(hs._part(np.array(v), np.array(f), crease=50))
    return hs.merge(parts)


def cushion_part():
    prof = [(0.0, SEAT_Y - 0.3), (1.25, SEAT_Y - 0.3), (1.38, SEAT_Y - 0.24), (1.42, SEAT_Y - 0.12), (1.38, SEAT_Y - 0.03),
            (1.2, SEAT_Y + 0.02), (0.6, SEAT_Y + 0.04), (0.0, SEAT_Y + 0.03)]
    return hs.yup(hs.lathe(prof, 72, crease=None))


def cushion_paint(p, n, m):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    tuft = (np.abs(r - 0.7) < 0.05) & (np.cos(a * 6) > 0.97)
    piping = (r > 1.36)
    k = 1.0 - 0.25 * tuft - 0.1 * piping + 0.04 * np.clip(n[:, 1], 0, 1)
    return k


# ---------------------------------------------------------------- lamp and counter pieces
def shade_part():
    prof = [(0.12, 1.2), (0.3, 1.1), (0.5, 0.75), (1.4, 0.0), (1.5, -0.12), (1.45, -0.15), (1.33, -0.02), (0.45, 0.68),
            (0.25, 1.02), (0.1, 1.1)]
    return hs.yup(hs.lathe(prof, 64, crease=35))


def bulb_part():
    prof = [(0.0, -0.55)] + [(0.42 * np.sin(t), -0.13 - 0.42 * np.cos(t)) for t in np.linspace(0.3, np.pi, 10)] + [(0.18, 0.2), (0.0, 0.2)]
    return hs.yup(hs.lathe(prof, 32, crease=None))


def stand_part():
    prof = [(0.0, 0.0), (0.9, 0.0), (0.92, 0.06), (0.6, 0.12), (0.25, 0.3), (0.18, 0.7), (0.22, 0.9), (0.4, 1.0),
            (1.8, 1.05), (1.85, 1.12), (1.8, 1.17), (0.0, 1.17)]
    return hs.yup(hs.lathe(prof, 64, crease=40))


def dome_part():
    prof = [(1.72, 1.17), (1.72, 1.3)] + [(1.72 * np.cos(t), 1.3 + 1.6 * np.sin(t)) for t in np.linspace(0.05, np.pi / 2 - 0.08, 12)]
    prof += [(0.18, 3.0), (0.2, 3.08), (0.16, 3.18), (0.0, 3.2)]
    return hs.yup(hs.lathe(prof, 64, crease=None))


def mug_part():
    body = hs.lathe([(0.0, 0.0), (0.38, 0.0), (0.42, 0.05), (0.45, 0.85), (0.42, 0.88), (0.36, 0.82), (0.34, 0.12), (0.0, 0.12)],
                    48, crease=40)

    def handle(U, Vv):
        a = U * np.pi * 1.2 - np.pi * 0.6
        b = Vv * 2 * np.pi
        R = 0.25
        cx = 0.45 + R * np.cos(a) * 0.9
        cy = 0.45 + R * np.sin(a)
        rt = 0.06
        return np.stack([cx + rt * np.cos(b) * np.cos(a), cy + rt * np.cos(b) * np.sin(a), rt * np.sin(b)], -1)
    return hs.merge([hs.yup(body), hs.grid_surface(handle, 24, 10, wrap_u=False)])


def jar_part():
    prof = [(0.0, 0.0), (0.5, 0.0), (0.55, 0.06), (0.55, 1.2), (0.42, 1.38), (0.42, 1.48), (0.5, 1.5), (0.5, 1.7),
            (0.3, 1.78), (0.12, 1.8), (0.14, 1.92), (0.0, 1.95)]
    return hs.yup(hs.lathe(prof, 48, crease=40))


def jar_paint(p, n, m):
    lid = p[:, 1] > 1.45
    k = np.where(lid, 1.0, 1.0)
    over = np.tile(C.rgb(250, 246, 236), (len(p), 1))
    oa = np.where(lid, 0.0, 1.0)
    label = (p[:, 1] > 0.45) & (p[:, 1] < 0.95)
    over[label] = C.rgb(255, 255, 250)
    return k, over, oa


def solid(col):
    return C.solid(col, None, 0.0, 0.08)


def build():
    return [
        C.part_node("Cloth", cloth_part(), 1024, cloth_paint),
        C.part_node("TableRim", rim_part(), 256, solid(CHOC), metal=0.0001, rough=0.35),
        C.part_node("TableBase", base_part(), 512, wood_paint(WOOD, 1, 2.0)),
        C.part_node("Plate", plate_part(), 256, C.tinted(plate_paint), metal=0.0001, rough=0.12),
        C.part_node("ChairFrame", chair_frame_part(), 512, wood_paint(WOOD_D, 1, 3.0), metal=0.0001, rough=0.4),
        C.part_node("ChairCushion", cushion_part(), 256, C.tinted(cushion_paint)),
        C.part_node("Shade", shade_part(), 128, solid(T["Butter"]), metal=0.0001, rough=0.3),
        C.part_node("Bulb", bulb_part(), 32, solid(WHITE)),
        C.part_node("Stand", stand_part(), 128, solid(C.rgb(250, 248, 244)), metal=0.0001, rough=0.15),
        C.part_node("Dome", dome_part(), 64, solid(C.rgb(230, 244, 255))),
        C.part_node("Mug", mug_part(), 128, solid(C.rgb(250, 246, 236)), metal=0.0001, rough=0.2),
        C.part_node("Jar", jar_part(), 128, C.tinted(jar_paint)),
    ]


def main():
    cache = os.path.join(C.OUT, "cafe_nodes.pkl")
    if "--cached" in sys.argv and os.path.exists(cache):
        nodes = pickle.load(open(cache, "rb"))
    else:
        nodes = build()
        pickle.dump(nodes, open(cache, "wb"))
        C.export(nodes, "cafe", extra={"SeatY": SEAT_Y, "TopH": TOP_H})
    import cafe_preview
    cafe_preview.props(nodes)


if __name__ == "__main__":
    main()
