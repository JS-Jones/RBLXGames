#!/usr/bin/env python3
"""Crumbsby town plan: where every kit mesh goes (houses along the 5 lanes, garden ring, plaza clutter, Safe Roof
poles + bunting). Mirrors the World/Layout data it must respect (functional pads, recipient windows, the clock tower,
roads, washing lines, Pip's intro flight path). Writes out/plan.json (the preview uses it) and
src/server/World/CrumbsbyPlan.luau (World.Build uses it). Deterministic (seeded).

    python3 games/006-coo-and-carry/assets/crumbsby/plan.py
"""
import json
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out")
C = np.array([0.0, 0.0, 850.0])          # Crumbsby centre (frame = world axes: front = -Z = toward the Scarecrow)
SAFE_R = 220.0

# footprint half extents (x = along the front, z = depth) per house node (bbox sizes / 2)
HALF = {"Cottage": (10.2, 9.2), "Townhouse": (8.8, 10.5), "Terrace": (16.4, 7.6), "Corner": (14.3, 14.0)}
FOOT = {k: float(np.hypot(*v)) for k, v in HALF.items()}
DEPTH = {k: v[1] for k, v in HALF.items()}


def rect(p, yaw, hx, hz):
    a = math.radians(yaw)
    ax = np.array([math.cos(a), -math.sin(a)])      # model +X in world xz
    az = np.array([math.sin(a), math.cos(a)])       # model +Z in world xz
    return (np.array([p[0], p[2]]), ax, az, hx, hz)


def rect_overlap(A, B, pad):
    for axis in (A[1], A[2], B[1], B[2]):
        ra = A[3] * abs(A[1] @ axis) + A[4] * abs(A[2] @ axis)
        rb = B[3] * abs(B[1] @ axis) + B[4] * abs(B[2] @ axis)
        if abs((A[0] - B[0]) @ axis) > ra + rb + pad:
            return False
    return True


def rect_circle(A, c, r):
    d = np.array([c[0], c[2]]) - A[0]
    lx = np.clip(d @ A[1], -A[3], A[3])
    lz = np.clip(d @ A[2], -A[4], A[4])
    q = A[0] + A[1] * lx + A[2] * lz
    return np.linalg.norm(np.array([c[0], c[2]]) - q) < r


def rect_seg_dist(A, a, b):
    """Min distance from segment ab (xz) to the rectangle (sampled)."""
    best = 1e9
    for t in np.linspace(0, 1, 60):
        p = a + (b - a) * t
        d = np.array([p[0], p[2]]) - A[0]
        lx = np.clip(d @ A[1], -A[3], A[3])
        lz = np.clip(d @ A[2], -A[4], A[4])
        q = A[0] + A[1] * lx + A[2] * lz
        best = min(best, float(np.linalg.norm(np.array([p[0], p[2]]) - q)))
    return best


def flat(v):
    return np.array([v[0], 0.0, v[2]])


def unit(v):
    v = flat(v)
    return v / np.linalg.norm(v)


# lanes: direction from the centre (same rule as World/Towns.plaza: road ends within 90 of the centre)
LANES = {
    "Millwhistle": unit(np.array([-1000.0, 0, 250]) - C),
    "Gullhaven": unit(np.array([1000.0, 0, 250]) - C),
    "Scarecrow": unit(-C),
    "Roost": unit(np.array([140.0, 0, 1040]) - (C + [60, 0, 30])),
    "WindyHill": unit(np.array([-96.0, 0, 1278]) - (C + [-10, 0, 62])),
}


def seg_dist(p, a, b):
    p, a, b = flat(p), flat(a), flat(b)
    ab = b - a
    t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
    return float(np.linalg.norm(p - (a + ab * t)))


def washing_lines():
    """Layout.Washing entries near Crumbsby (same formula as Layout.luau)."""
    centers = {"Crumbsby": C, "Millwhistle": np.array([-1000.0, 0, 250]), "Gullhaven": np.array([1000.0, 0, 250]),
               "Saucerton": np.array([600.0, 0, -850]), "Rindleford": np.array([-650.0, 0, -800])}
    out = []
    for b, cb in centers.items():
        if b == "Crumbsby":
            continue
        d = unit(cb - C)
        side = np.cross(d, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        for k, dist in enumerate((150, 245)):
            p = C + d * dist + side * (22 if k == 0 else -22)
            out.append((p - side * 22, p + side * 22))
    for b, cb in centers.items():          # lines of other towns ending near Crumbsby are far away; ignore
        pass
    # the intro line near Pip's window
    s, w = np.array([-100.0, 57, 1350]), np.array([-85.0, 56, 820.5])
    p = s + (w - s) * 0.88
    side = np.cross(unit(w - s), [0, 1.0, 0])
    side /= np.linalg.norm(side)
    out.append((p - side * 26, p + side * 26))
    return out


def keepouts():
    k = []
    L = lambda x, z, r: k.append((C + [x, 0, z], r))  # noqa: E731
    L(0, 0, 72)                       # plaza (r 66) + kerb
    L(-85, -15, 24)                   # clock tower
    L(40, 42, 21)                     # bakery (26 x 20)
    L(44, -70, 12)                    # town sign
    L(0, -60, 14)                     # Big Order podium
    L(-50, 4, 10)                     # goods pile (inside the plaza anyway)
    # Pip's intro flight corridor (Windy Hill -> her window): keep it free of houses near the tower
    for t in np.linspace(0.85, 1.0, 6):
        p = np.array([-100.0, 0, 1350]) + (np.array([-85.0, 0, 820]) - np.array([-100.0, 0, 1350])) * t
        k.append((p, 16))
    return k


def main():
    rng = np.random.default_rng(1006)
    ko = keepouts()
    lines = washing_lines()
    placed = []          # rects
    items = []

    def free_rect(A, pad=2.0, lane_clear=7.5):
        for q, rq in ko:
            if rect_circle(A, q, rq):
                return False
        for B in placed:
            if rect_overlap(A, B, pad):
                return False
        for d in LANES.values():
            if rect_seg_dist(A, C + d * 60, C + d * 260) < lane_clear:
                return False
        for a, b in lines:
            if rect_seg_dist(A, a, b) < 3.0:
                return False
        corners = [A[0] + A[1] * sx * A[3] + A[2] * sz * A[4] for sx in (-1, 1) for sz in (-1, 1)]
        if max(np.linalg.norm(cn - np.array([C[0], C[2]])) for cn in corners) > SAFE_R - 14:
            return False
        return True

    def free(p, r, pad=0.5):
        return free_rect(rect(p, 0, r, r), pad, 7.2)

    def put(node, p, yaw, scale=1.0, r=None, kind="house", half=None):
        items.append(dict(n=node, x=round(float(p[0]), 2), y=round(float(p[1]), 2), z=round(float(p[2]), 2),
                          r=round(float(yaw) % 360, 1), s=round(float(scale), 3), k=kind))
        if half is not None:
            placed.append(rect(p, yaw, *half))
        elif r is not None:
            placed.append(rect(p, 0, r, r))

    def yaw_facing(p, target):
        d = flat(target) - flat(p)
        return math.degrees(math.atan2(-d[0], -d[2]))       # model front (-Z) toward target

    def try_house(node, p, yaw, sc, pad=1.5):
        hx, hz = HALF[node]
        A = rect(p, yaw, hx * sc, hz * sc)
        if free_rect(A, pad):
            put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            return True
        return False

    kinds = ["Cottage", "Townhouse", "Terrace", "Cottage", "Townhouse", "Corner"]
    ki = 0
    # 1) houses lining the lanes (two rows), fronts to the lane
    for lane, d in LANES.items():
        side = np.cross(d, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        for row in (0,):
            for sgn in (1, -1):
                t = 78.0 + rng.uniform(0, 6) + row * 12
                while t < 168:
                    node = kinds[ki % len(kinds)]
                    sc = rng.uniform(0.94, 1.06)
                    hx, hz = HALF[node]
                    off = 7.5 + 1.0 + hz * sc + row * (2 * 10.5 + 6)
                    p = C + d * (t + hx * sc) + side * sgn * off
                    yaw = yaw_facing(p, p - side * sgn) + rng.uniform(-3, 3)
                    if row == 1:
                        yaw += 180 if rng.random() < 0.5 else 0
                    if try_house(node, p, yaw, sc):
                        ki += 1
                        t += 2 * hx * sc + rng.uniform(1.5, 4)
                    else:
                        t += 4
    # 2) rings between the lanes (fronts to the plaza)
    for ring, r0 in enumerate((90.0, 118.0, 147.0)):
        a = rng.uniform(0, 2 * math.pi)
        a_end = a + 2 * math.pi
        while a < a_end:
            node = kinds[ki % len(kinds)] if ring < 3 else ["Cottage", "Townhouse"][ki % 2]
            sc = rng.uniform(0.93, 1.07)
            rr = r0 + rng.uniform(-4, 4)
            p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
            yaw = yaw_facing(p, C) + rng.uniform(-8, 8)
            if try_house(node, p, yaw, sc):
                ki += 1
                if ring >= 2:
                    back = unit(p - C)
                    sideg = np.cross(back, [0, 1.0, 0])
                    gp = p + back * (DEPTH[node] * sc + 4.5)
                    gnode = "Fence" if rng.random() < 0.55 else "Hedge"
                    span = 8.0 if gnode == "Fence" else 10.0
                    for j in (-1, 0, 1):
                        q = gp + sideg * j * span
                        if free(q, 3.0):
                            put(gnode, q, yaw_facing(q, q + back) + (180 if gnode == "Fence" else 0), 1.0, None, "prop")
                a += (2 * HALF[node][0] * sc + rng.uniform(2, 5)) / rr
            else:
                a += 0.04
    # 3) plaza and street clutter
    def prop(node, x, z, yaw, s=1.0, r=3.0):
        p = C + np.array([x, 0.0, z])
        put(node, p, yaw, s, r, "prop")
    for i in range(10):
        a = math.radians(i * 36 + 18)
        x, z = math.sin(a) * 63.5, math.cos(a) * 63.5
        prop("Lamp", x, z, math.degrees(math.atan2(x, z)), 1.0, 2.0)
    prop("Well", 0, -4, 0, 1.0, 6)
    for (x, z, y) in ((-16, 40, 180), (16, 40, 180), (-44, -40, 40), (44, -36, -40)):
        prop("Bench", x, z, y, 1.0, 3.5)
    # bakery yard (bakery at (40, 42) facing the centre): bread rack, handcart, sacks, crates, planters
    for node, x, z, yaw, r in (("BreadRack", 26, 26, 225, 4.5), ("Handcart", 58, 26, 200, 5.5), ("Sacks", 22, 34, 30, 2.5),
                               ("CrateStack", 60, 34, 120, 3.5), ("Barrel", 56, 58, 0, 2.0), ("Firewood", 22, 56, 90, 3.0),
                               ("Planter", 33, 28, 225, 2.8), ("Churn", 63, 40, 0, 1.2)):
        prop(node, x, z, yaw, 1.0, r)
    # market extras by the stall and the chute
    for node, x, z, yaw, r in (("CrateStack", -44, -12, 20, 3.5), ("Sacks", -40, 6, 0, 2.5), ("Barrel", 40, -14, 0, 2.0),
                               ("Barrel", 43, -10, 0, 2.0), ("Planter", -10, 30, 0, 2.8), ("Planter", 10, 30, 0, 2.8),
                               ("Handcart", -58, -24, 60, 5.0), ("BreadRack", -30, -24, 0, 4.0)):
        prop(node, x, z, yaw, 1.0, r)
    # by each house: barrels / firewood / planters / churns near the front door
    extras = ["Barrel", "Planter", "Firewood", "Churn", "Sacks", "Barrel", "Planter", "CrateStack"]
    houses = [it for it in items if it["k"] == "house"]
    for i, it in enumerate(houses):
        yaw = math.radians(it["r"])
        fwd = np.array([-math.sin(yaw), 0, -math.cos(yaw)])
        right = np.array([math.cos(yaw), 0, -math.sin(yaw)])
        p = np.array([it["x"], 0, it["z"]]) + fwd * (DEPTH[it["n"]] * it["s"] + 3.0) + right * (6.0 if i % 2 else -6.0)
        node = extras[i % len(extras)]
        if free(p, 1.8):
            put(node, p, it["r"] + rng.uniform(-30, 30), rng.uniform(0.95, 1.05), 1.8, "prop")
    # 4) Safe Roof ring: 12 poles + 12 bunting spans (pole tops at y 29.4)
    for i in range(12):
        a = math.radians(i * 30 + 15)
        p = C + [math.sin(a) * SAFE_R, 0, math.cos(a) * SAFE_R]
        put("SafePole", p, math.degrees(a) + 180, 1.0, None, "ring")
        a2 = math.radians((i + 1) * 30 + 15)
        q = C + [math.sin(a2) * SAFE_R, 0, math.cos(a2) * SAFE_R]
        m = (p + q) / 2 + [0, 29.4, 0]
        d = flat(q - p)
        put("Bunting", m, math.degrees(math.atan2(-d[2], d[0])), 1.0, None, "ring")
    # 5) lanes (packed earth) from the kerb outwards
    for lane, d in LANES.items():
        p = C + d * 64
        put("Lane", p, math.degrees(math.atan2(-d[0], -d[2])), 1.0, None, "ground")
    put("Plaza", C, 0, 1.0, None, "ground")
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "plan.json"), "w") as fh:
        json.dump(items, fh, indent=0)
    lua = ["--!strict", "-- GENERATED by assets/crumbsby/plan.py (do not edit by hand): every Crumbsby kit mesh placement.",
           "-- n = kit node, x/y/z = world position of the node's base centre, r = yaw degrees (model front -Z turned),",
           "-- s = scale, k = house | prop | ring | ground", "return {"]
    for it in items:
        lua.append(f'\t{{ n = "{it["n"]}", x = {it["x"]}, y = {it["y"]}, z = {it["z"]}, r = {it["r"]}, s = {it["s"]}, k = "{it["k"]}" }},')
    lua.append("}")
    path = os.path.join(GAME, "src", "server", "World", "CrumbsbyPlan.luau")
    with open(path, "w") as fh:
        fh.write("\n".join(lua) + "\n")
    counts = {}
    for it in items:
        counts[it["n"]] = counts.get(it["n"], 0) + 1
    print(len(items), "placements", counts)


if __name__ == "__main__":
    main()
