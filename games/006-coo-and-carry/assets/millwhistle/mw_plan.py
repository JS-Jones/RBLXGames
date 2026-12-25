#!/usr/bin/env python3
"""Millwhistle town plan (farm village): cottages and longhouses along the 3 lanes, 4 farmsteads (barn + silo +
granary round a hay yard in rail fences) in the wedges, gardens with veg plots, beehives and little scarecrows,
lavender rows and hay in the outer band, the windmill, Baker Dough's bakery, the market at Layout.Template spots,
Safe Roof poles + bunting, lanes and the farmyard square. Also Farmer Oats's turnip field (Nature turnip rows).
Writes out/plan.json, out/paths.json (the ground painter) and src/server/World/MillwhistlePlan.luau.

    python3 games/006-coo-and-carry/assets/millwhistle/mw_plan.py
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "crumbsby"))
from plan import flat, rect, rect_circle, rect_overlap, rect_seg_dist, unit  # noqa: E402  (crumbsby geometry helpers)

GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out")
C = np.array([-1000.0, 0.0, 250.0])
SAFE_R = 220.0
CENTERS = {"Crumbsby": np.array([0.0, 0, 850]), "Millwhistle": C, "Gullhaven": np.array([1000.0, 0, 250]),
           "Saucerton": np.array([600.0, 0, -850]), "Rindleford": np.array([-650.0, 0, -800])}
LOOK = unit(-C)                                   # town frame LookVector (toward the Scarecrow) = local -Z
RIGHT = np.array([-LOOK[2], 0, LOOK[0]])          # local +X
BACK = -LOOK                                      # local +Z
HALF = {"Barn": (12.4, 15.5), "Silo": (11.0, 6.7), "Longhouse": (18.6, 8.8), "Granary": (7.4, 7.6), "ThatchCottage": (10.4, 8.3),
        "MillBakery": (12.0, 10.0)}
DOOR = {"Barn": 0.0, "Silo": -10.0, "Longhouse": 0.0, "Granary": 0.0, "ThatchCottage": 3.6, "MillBakery": 6.0}


def W(x, z):
    return C + RIGHT * x + BACK * z


LANES = {"Crumbsby": unit(CENTERS["Crumbsby"] - C), "Rindleford": unit(CENTERS["Rindleford"] - C), "Scarecrow": LOOK}


def yaw_facing(p, target):
    d = flat(target) - flat(p)
    return math.degrees(math.atan2(-d[0], -d[2]))


def frame(yaw):
    a = math.radians(yaw)
    return np.array([-math.sin(a), 0, -math.cos(a)]), np.array([math.cos(a), 0, -math.sin(a)])


FACE_AT = C + LANES["Crumbsby"] * 200          # arrivals: the Crumbsby road (home side)


def mill_cap_yaw(mp, my):
    """The windmill cap turns so the sails face the Crumbsby arrivals, on the side away from Barnaby's window."""
    back = -frame(my)[0]
    u = unit(FACE_AT - mp)
    if u @ back < 0:
        u = -u
    return math.degrees(math.atan2(-u[0], -u[2])) + 180.0      # cap +Z (the hub side) along u


def washing_lines():
    out = []
    for b, cb in CENTERS.items():
        if b == "Millwhistle":
            continue
        d = unit(cb - C)
        side = np.cross(d, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        for k, dist in enumerate((150, 245)):
            p = C + d * dist + side * (22 if k == 0 else -22)
            out.append((p - side * 22, p + side * 22))
    for a, ca in CENTERS.items():        # lines of routes INTO Millwhistle end 150 / 245 out from the other town: far
        pass
    return out


def keepouts():
    k = []
    L = lambda x, z, r: k.append((W(x, z), r))  # noqa: E731
    L(0, 0, 72)
    L(-62, 62, 26)        # windmill (tower r 17.5, stage 21)
    L(55, 35, 19)         # bakery
    L(44, -70, 12)        # town sign
    L(0, -60, 14)         # podium
    return k


def main():
    rng = np.random.default_rng(4006)
    ko = keepouts()
    lines = washing_lines()
    placed, items, paths, doors = [], [], [], []

    def free_rect(A, pad=2.0, lane_clear=7.5, path_clear=3.5):
        for q, rq in ko:
            if rect_circle(A, q, rq):
                return False
        for B in placed:
            if rect_overlap(A, B, pad):
                return False
        for d in LANES.values():
            if rect_seg_dist(A, C + d * 60, C + d * 260) < lane_clear:
                return False
        for pl in paths:
            for a, b in zip(pl[:-1], pl[1:]):
                if rect_seg_dist(A, np.array([a[0], 0, a[1]]), np.array([b[0], 0, b[1]])) < path_clear:
                    return False
        for a, b in lines:
            if rect_seg_dist(A, a, b) < 3.0:
                return False
        corners = [A[0] + A[1] * sx * A[3] + A[2] * sz * A[4] for sx in (-1, 1) for sz in (-1, 1)]
        if max(np.linalg.norm(cn - np.array([C[0], C[2]])) for cn in corners) > SAFE_R - 10:
            return False
        return True

    def free(p, r, pad=0.5):
        return free_rect(rect(p, 0, r, r), pad, 7.2, 2.2)

    def put(node, p, yaw, scale=1.0, r=None, kind="house", half=None):
        items.append(dict(n=node, x=round(float(p[0]), 2), y=round(float(p[1]), 2), z=round(float(p[2]), 2),
                          r=round(float(yaw) % 360, 1), s=round(float(scale), 3), k=kind))
        if half is not None:
            placed.append(rect(p, yaw, *half))
        elif r is not None:
            placed.append(rect(p, 0, r, r))

    nh = [0]

    def try_house(node, p, yaw, sc, pad=2.0, to=None, cap=36):
        if nh[0] >= cap:
            return False
        hx, hz = HALF[node]
        A = rect(p, yaw, hx * sc, hz * sc)
        if free_rect(A, pad):
            put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            nh[0] += 1
            fwd, right = frame(yaw)
            dp = p + fwd * (hz * sc) + right * (DOOR[node] * sc)
            if to is not None:
                doors.append(([float(dp[0]), float(dp[2])], [float(to[0]), float(to[2])]))
            return True
        return False

    # 1) cottages and longhouses along the 3 lanes
    kinds = ["ThatchCottage", "Longhouse", "ThatchCottage", "Granary", "ThatchCottage", "Longhouse"]
    ki = 0
    for lane, d in LANES.items():
        side = np.cross(d, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        for sgn in (1, -1):
            t = 76.0 + rng.uniform(0, 12)
            while t < 165:
                node = kinds[ki % len(kinds)]
                sc = rng.uniform(0.94, 1.06)
                hx, hz = HALF[node]
                off = 9.0 + hz * sc + rng.uniform(0, 6)
                p = C + d * (t + hx * sc) + side * sgn * off
                yaw = yaw_facing(p, p - side * sgn) + rng.uniform(-6, 6)
                if try_house(node, p, yaw, sc, to=C + d * (t + hx * sc), cap=24):
                    ki += 1
                    t += 2 * hx * sc + rng.uniform(4, 10)
                    if rng.random() < 0.3:
                        t += rng.uniform(12, 22)
                else:
                    t += 5
    # 2) farmsteads in the wedges: barn facing the centre, silo beside it, a granary, a hay yard in rail fences
    angs = sorted((math.atan2(d[0], d[2]), n) for n, d in LANES.items())
    for i in range(len(angs)):
        a0 = angs[i][0]
        a1 = angs[(i + 1) % len(angs)][0]
        if a1 <= a0:
            a1 += 2 * math.pi
        nfarm = 2 if a1 - a0 > 2.4 else 1
        for f in range(nfarm):
            a = a0 + (a1 - a0) * (f + 1) / (nfarm + 1) + rng.uniform(-0.12, 0.12)
            for _ in range(12):
                rr = rng.uniform(118, 165)
                p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
                yaw = yaw_facing(p, C) + rng.uniform(-12, 12)
                fwd, right = frame(yaw)
                if try_house("Barn", p, yaw, rng.uniform(0.95, 1.05), pad=3.0, to=p + fwd * 24, cap=36):
                    sgn = 1 if rng.random() < 0.5 else -1
                    got = 0
                    for s2 in (sgn, -sgn):
                        for dd in (20.0, 23.0, 26.0):
                            for ff in (2.0, -6.0, 10.0):
                                if got == 0 and try_house("Silo", p + right * s2 * dd + fwd * ff, yaw + (0 if s2 > 0 else 180), 1.0,
                                                          pad=1.0, cap=40):
                                    got = s2
                    s3 = -got if got else sgn
                    done = False
                    for dd in (18.0, 21.0, 24.0):
                        for ff in (6.0, -4.0, 14.0):
                            if not done and try_house("Granary", p + right * s3 * dd + fwd * ff, yaw + rng.uniform(-15, 15),
                                                      rng.uniform(0.95, 1.05), pad=1.5, cap=40):
                                done = True
                    yard = p + fwd * 24
                    for (u, v, nm, rot) in ((-5, 2, "HayBale", 30), (6, -1, "HayCart", 100), (2, 5, "HayBale", 200), (-7, -4, "Pumpkins", 0)):
                        q = yard + right * u + fwd * v
                        if free(q, 2.5, 0.2):
                            put(nm, q, yaw + rot, rng.uniform(0.9, 1.1), 2.5, "prop")
                    for j in (-1, 0, 1):
                        q = yard + fwd * 9 + right * j * 8
                        if free(q, 1.0, 0.0):
                            put("RailFence", q, yaw + rng.uniform(-4, 4), 1.0, None, "prop")
                    break
                a += rng.uniform(-0.1, 0.1)
    # 2b) a curving footpath in each wedge with cottages along it
    for i in range(len(angs)):
        a0 = angs[i][0]
        a1 = angs[(i + 1) % len(angs)][0]
        if a1 <= a0:
            a1 += 2 * math.pi
        for part in range(2 if a1 - a0 > 2.4 else 1):
            lo = a0 + (a1 - a0) * part / 2 if a1 - a0 > 2.4 else a0
            hi = a0 + (a1 - a0) * (part + 1) / 2 if a1 - a0 > 2.4 else a1
            r0 = rng.uniform(92, 120) + np.linspace(0, rng.uniform(-10, 30), 20)
            amp, ph = rng.uniform(8, 16), rng.uniform(0, 6.28)
            ts = np.linspace(lo + 0.12, hi - 0.12, 20)
            pl = [(C[0] + math.sin(a) * (r0[j] + amp * math.sin(4 * (a - lo) + ph)), C[2] + math.cos(a) * (r0[j] + amp * math.sin(4 * (a - lo) + ph)))
                  for j, a in enumerate(ts)]
            arc = [np.array([x, 0, z]) for x, z in pl]
            L = np.cumsum([0] + [np.linalg.norm(arc[k + 1] - arc[k]) for k in range(len(arc) - 1)])
            s_ = rng.uniform(4, 10)
            sg = 1 if rng.random() < 0.5 else -1
            nput = 0
            while s_ < L[-1] - 10:
                k = max(0, min(int(np.searchsorted(L, s_)) - 1, len(arc) - 2))
                q = arc[k] + (arc[k + 1] - arc[k]) * ((s_ - L[k]) / max(L[k + 1] - L[k], 1e-6))
                tang = unit(arc[k + 1] - arc[k])
                nrm = np.cross(tang, [0, 1.0, 0])
                node = ["ThatchCottage", "Longhouse", "ThatchCottage", "Granary"][ki % 4]
                sc = rng.uniform(0.93, 1.06)
                hx, hz = HALF[node]
                pp = q + nrm * sg * (4.5 + hz * sc + rng.uniform(0, 3))
                if try_house(node, pp, yaw_facing(pp, q) + rng.uniform(-7, 7), sc, pad=2.5, to=q, cap=37):
                    ki += 1
                    nput += 1
                    s_ += 2 * hx * sc + rng.uniform(3, 9)
                    sg = -sg if rng.random() < 0.6 else sg
                else:
                    s_ += 5
            if nput:
                paths.append(pl)
    houses = [it for it in items if it["k"] == "house"]
    # 3) gardens: veg plots with a little scarecrow, beehives, flower beds, fences
    for it in houses:
        if it["n"] in ("Silo", "Barn"):
            continue
        fwd, right = frame(it["r"])
        hx, hz = HALF[it["n"]]
        p = np.array([it["x"], 0, it["z"]])
        if rng.random() < 0.7:
            q = p - fwd * (hz * it["s"] + 5.5) + right * rng.uniform(-hx * 0.4, hx * 0.4)
            if free(q, 3.5, 0.2):
                put("VegPlot", q, it["r"] + rng.choice([0, 180]) + rng.uniform(-6, 6), 1.0, 3.5, "prop")
                if rng.random() < 0.4:
                    put("LittleScarecrow", q + right * 3.0, it["r"] + rng.uniform(-30, 30), 0.9, None, "prop")
        if rng.random() < 0.35:
            q = p - fwd * (hz * it["s"] + 4.0) + right * (hx * 0.8 + 3.0) * rng.choice([-1, 1])
            if free(q, 2.0, 0.2):
                put("Beehives", q, it["r"] + rng.uniform(-20, 20), 1.0, 2.0, "prop")
        if rng.random() < 0.6:
            g = "RailFence" if rng.random() < 0.6 else "Hedge"
            span = 8.0 if g == "RailFence" else 10.0
            back = p - fwd * (hz * it["s"] + 10.5)
            for j in (-1, 0, 1):
                q = back + right * j * span
                if free(q, 2.0, 0.2):
                    put(g, q, it["r"] + rng.uniform(-3, 3), 1.0, None, "prop")
        if rng.random() < 0.55:
            q = p + fwd * (hz * it["s"] + 2.2) + right * rng.choice([-1, 1]) * hx * 0.45
            if free(q, 1.1, 0.0):
                put("FlowerBed", q, it["r"] + 180, rng.uniform(0.85, 1.05), 1.1, "prop")
        if rng.random() < 0.5:
            q = p + fwd * (hz * it["s"] + 2.5) + right * rng.choice([-1, 1]) * (hx * 0.8)
            if free(q, 1.8, 0.2):
                put(["Sacks", "Barrel", "Pumpkins", "Firewood", "HayBale"][int(rng.integers(5))], q, it["r"] + rng.uniform(-30, 30),
                    1.0, 1.8, "prop")
    # 4) the square: pump, benches, lamps, hay and sacks by the market
    def prop(node, x, z, yaw_local, s=1.0, r=3.0):
        p = W(x, z)
        put(node, p, yaw_facing(p, C) + yaw_local, s, r, "prop")
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        x, z = math.sin(a) * 63.5, math.cos(a) * 63.5
        prop("Lamp", x, z, 180, 1.0, 2.0)
    prop("Pump", 0, -6, 180, 1.0, 4)
    for (x, z, y) in ((-18, 40, 0), (18, 40, 0), (-44, -38, 0), (44, -36, 0)):
        prop("Bench", x, z, y + 180, 1.0, 3.5)
    for node, x, z, y, r in (("HayBale", -42, -14, 20, 3), ("Sacks", -40, 12, 0, 2.5), ("Barrel", 40, -16, 0, 2),
                             ("HayCart", 60, 10, 70, 5), ("Pumpkins", -20, 34, 0, 3), ("Beehives", 30, 52, 0, 3.5),
                             ("Sacks", 46, 22, 30, 2.5), ("HayBale", 66, 48, 120, 3), ("Firewood", 68, 30, 90, 3)):
        prop(node, x, z, y, 1.0, r)
    # 5) trees, bushes, tufts; the outer band: lavender rows and hay
    TREES = ("OakA", "OakB", "Blossom")
    nt = 0
    for _ in range(800):
        if nt >= 26:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(80, 208)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 7.0, 1.0):
            put(TREES[nt % 3], p, rng.uniform(0, 360), rng.uniform(0.75, 0.95), 5.0, "nature")
            nt += 1
    nl = 0
    for _ in range(400):
        if nl >= 7:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(182, 196)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 11.0, 1.0):
            yaw = yaw_facing(p, C) + 90
            fwd, right = frame(yaw)
            for j in (-2, -1, 0, 1, 2):
                put("Lavender", p + fwd * j * 6.5, yaw, 0.9, None, "nature")
            placed.append(rect(p, yaw, 10.5, 15.0))
            nl += 1
    for name, cnt, r_in, r_out, rad in (("Bush", 30, 72, 208, 2.0), ("HayBale", 14, 172, 206, 2.5), ("LittleScarecrow", 4, 176, 204, 2.0)):
        n = 0
        for _ in range(600):
            if n >= cnt:
                break
            a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(r_in, r_out)
            p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
            if free(p, rad, 0.3):
                put(name, p, rng.uniform(0, 360), rng.uniform(0.85, 1.05), rad, "nature" if name == "Bush" else "prop")
                n += 1
    ntf = 0
    for _ in range(1500):
        if ntf >= 70:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(68, 212)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 1.6, 0.0):
            items.append(dict(n="Tufts", x=round(float(p[0]), 2), y=0.0, z=round(float(p[2]), 2), r=round(float(rng.uniform(0, 360)), 1),
                              s=round(float(rng.uniform(0.8, 1.3)), 3), k="prop"))
            ntf += 1
    # 6) Farmer Oats's turnip field (Layout.Buildings.TurnipField: local (170, 196), 60 x 44, facing the centre)
    fp = W(170, 196)
    fyaw = yaw_facing(fp, C)
    ffwd, fright = frame(fyaw)
    for r_ in range(-3, 4):
        for c_ in (-1, 1):
            if r_ == 0 and c_ == -1:
                continue                 # Oats stands here
            put("Turnips", fp + ffwd * (r_ * 6.0) + fright * (c_ * 13.0), fyaw, 1.0, None, "nature")
    put("LittleScarecrow", fp + fright * 26 - ffwd * 16, fyaw, 1.1, None, "prop")
    for j in range(-3, 4):
        put("RailFence", fp - ffwd * 24 + fright * j * 8.2, fyaw, 1.0, None, "prop")
    # 7) Safe Roof ring, lanes, the square
    for i in range(12):
        a = math.radians(i * 30 + 15)
        p = C + [math.sin(a) * SAFE_R, 0, math.cos(a) * SAFE_R]
        put("SafePole", p, math.degrees(a) + 180, 1.0, None, "ring")
        a2 = math.radians((i + 1) * 30 + 15)
        q = C + [math.sin(a2) * SAFE_R, 0, math.cos(a2) * SAFE_R]
        m = (p + q) / 2 + [0, 29.4, 0]
        d = flat(q - p)
        put("Bunting", m, math.degrees(math.atan2(-d[2], d[0])), 1.0, None, "ring")
    for lane, d in LANES.items():
        p = C + d * 64
        put("Lane", p, math.degrees(math.atan2(-d[0], -d[2])), 1.0, None, "ground")
    put("Plaza", C, 0, 1.0, None, "ground")
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "plan.json"), "w") as fh:
        json.dump(items, fh, indent=0)
    with open(os.path.join(OUT, "paths.json"), "w") as fh:
        json.dump(dict(paths=paths, doors=doors, center=[float(C[0]), float(C[2])], plaza=66.0,
                       lanes=[[float(C[0] + d[0] * 60), float(C[2] + d[2] * 60), float(C[0] + d[0] * 215), float(C[2] + d[2] * 215)]
                              for d in LANES.values()],
                       halves={k: list(v) for k, v in HALF.items()},
                       fields=[dict(c=[float(fp[0]), float(fp[2])], w=60.0, d=44.0, a=float(-fyaw), kind="cabbage")]), fh)
    lua = ["--!strict", "-- GENERATED by assets/millwhistle/mw_plan.py (do not edit by hand): every Millwhistle kit mesh placement.",
           "-- n = kit node, x/y/z = world position of the node's base centre, r = yaw degrees (model front -Z turned),",
           "-- s = scale, k = house | prop | ring | ground | nature (Nature pack via Models.Scenery)", "return {"]
    for it in items:
        lua.append(f'\t{{ n = "{it["n"]}", x = {it["x"]}, y = {it["y"]}, z = {it["z"]}, r = {it["r"]}, s = {it["s"]}, k = "{it["k"]}" }},')
    lua.append("}")
    with open(os.path.join(GAME, "src", "server", "World", "MillwhistlePlan.luau"), "w") as fh:
        fh.write("\n".join(lua) + "\n")
    counts = {}
    for it in items:
        counts[it["n"]] = counts.get(it["n"], 0) + 1
    print(len(items), "placements", counts)


if __name__ == "__main__":
    main()
