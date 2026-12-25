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


HOUSE_CAP = 37
TREES = ("OakA", "OakB", "Blossom")


def door_offset(node):
    """The front door's local x (model frame) per house node, for the painted door paths."""
    return {"Cottage": 3.4, "Townhouse": 3.2, "Terrace": 1.6, "Corner": -4.5, "Bakery": 6.5}.get(node, 0.0)


def main():
    rng = np.random.default_rng(3006)
    ko = keepouts()
    lines = washing_lines()
    placed = []          # rects
    items = []
    paths = []           # footpath polylines [(x, z)...] (ground paints them)
    doors = []           # (door point, path point) pairs (ground paints a little path)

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
        if max(np.linalg.norm(cn - np.array([C[0], C[2]])) for cn in corners) > SAFE_R - 12:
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

    def yaw_facing(p, target):
        d = flat(target) - flat(p)
        return math.degrees(math.atan2(-d[0], -d[2]))       # model front (-Z) toward target

    def frame(yaw):
        a = math.radians(yaw)
        return np.array([-math.sin(a), 0, -math.cos(a)]), np.array([math.cos(a), 0, -math.sin(a)])

    nh = [0]

    def try_house(node, p, yaw, sc, pad=2.0, to=None):
        if nh[0] >= HOUSE_CAP:
            return False
        hx, hz = HALF[node]
        A = rect(p, yaw, hx * sc, hz * sc)
        if free_rect(A, pad):
            put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            nh[0] += 1
            fwd, right = frame(yaw)
            dp = p + fwd * (hz * sc) + right * (door_offset(node) * sc)
            if to is not None:
                doors.append(([float(dp[0]), float(dp[2])], [float(to[0]), float(to[2])]))
            return True
        return False

    def garden(it, rng):
        """Behind / beside a house: a vegetable plot, a fence or hedge line, a flower bed at the front."""
        yaw = it["r"]
        fwd, right = frame(yaw)
        hx, hz = HALF[it["n"]]
        p = np.array([it["x"], 0, it["z"]])
        if rng.random() < 0.7:
            q = p - fwd * (hz * it["s"] + 5.5) + right * rng.uniform(-hx * 0.4, hx * 0.4)
            if free(q, 3.5, 0.2):
                put("VegPlot", q, yaw + rng.choice([0, 180]) + rng.uniform(-6, 6), rng.uniform(0.9, 1.1), 3.5, "prop")
        if rng.random() < 0.6:
            g = "Fence" if rng.random() < 0.6 else "Hedge"
            span = 8.0 if g == "Fence" else 10.0
            back = p - fwd * (hz * it["s"] + 10.5)
            for j in (-1, 0, 1):
                q = back + right * j * span
                if free(q, 2.0, 0.2):
                    put(g, q, yaw + rng.uniform(-3, 3), 1.0, None, "prop")
        if rng.random() < 0.6:
            q = p + fwd * (hz * it["s"] + 2.2) - right * (door_offset(it["n"]) * it["s"] * 0.0 + rng.choice([-1, 1]) * hx * 0.45)
            if free(q, 1.1, 0.0):
                put("FlowerBed", q, yaw + 180, rng.uniform(0.85, 1.05), 1.1, "prop")

    kinds = ["Cottage", "Townhouse", "Cottage", "Terrace", "Townhouse", "Cottage", "Corner", "Townhouse"]
    ki = 0
    # 1) houses along the 5 lanes: uneven setbacks, small turns, garden gaps
    for lane, d in LANES.items():
        side = np.cross(d, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        for sgn in (1, -1):
            t = 76.0 + rng.uniform(0, 14)
            while t < 150:
                node = kinds[ki % len(kinds)]
                sc = rng.uniform(0.93, 1.07)
                hx, hz = HALF[node]
                off = 9.0 + hz * sc + rng.uniform(0, 5.5)
                p = C + d * (t + hx * sc) + side * sgn * off
                yaw = yaw_facing(p, p - side * sgn) + rng.uniform(-6, 6)
                if try_house(node, p, yaw, sc, to=C + d * (t + hx * sc)):
                    ki += 1
                    t += 2 * hx * sc + rng.uniform(2.5, 7)
                    if rng.random() < 0.28:
                        t += rng.uniform(12, 20)          # a garden gap (filled below)
                else:
                    t += 5
    # 2) one curving footpath per wedge between neighbouring lanes, with houses along it
    angs = sorted((math.atan2(d[0], d[2]), n) for n, d in LANES.items())
    for i in range(len(angs)):
        a0 = angs[i][0]
        a1 = angs[(i + 1) % len(angs)][0]
        if a1 <= a0:
            a1 += 2 * math.pi
        if a1 - a0 < 0.7:
            continue
        r0 = rng.uniform(108, 140)
        amp = rng.uniform(10, 20)
        ph = rng.uniform(0, 6.28)
        span = (a1 - a0) * rng.uniform(0.5, 0.72)
        if rng.random() < 0.5:
            ts = np.linspace(a0 + 0.1, a0 + 0.1 + span, 22)
        else:
            ts = np.linspace(a1 - 0.1 - span, a1 - 0.1, 22)
        r0 += np.linspace(0, rng.uniform(-25, 30), 22)
        pl = [(C[0] + math.sin(a) * (r0[j] + amp * math.sin(4 * (a - a0) + ph)), C[2] + math.cos(a) * (r0[j] + amp * math.sin(4 * (a - a0) + ph)))
              for j, a in enumerate(ts)]
        paths.append(pl)
        arc = [np.array([x, 0, z]) for x, z in pl]
        L = np.cumsum([0] + [np.linalg.norm(arc[k + 1] - arc[k]) for k in range(len(arc) - 1)])
        s_ = rng.uniform(4, 10)
        sgn = 1 if rng.random() < 0.5 else -1
        while s_ < L[-1] - 12:
            k = int(np.searchsorted(L, s_)) - 1
            k = max(0, min(k, len(arc) - 2))
            q = arc[k] + (arc[k + 1] - arc[k]) * ((s_ - L[k]) / max(L[k + 1] - L[k], 1e-6))
            tang = unit(arc[k + 1] - arc[k])
            nrm = np.cross(tang, [0, 1.0, 0])
            node = ["Cottage", "Townhouse", "Cottage", "Corner", "Terrace"][ki % 5]
            sc = rng.uniform(0.92, 1.06)
            hx, hz = HALF[node]
            p = q + nrm * sgn * (4.5 + hz * sc + rng.uniform(0, 3))
            yaw = yaw_facing(p, q) + rng.uniform(-7, 7)
            if try_house(node, p, yaw, sc, pad=2.5, to=q):
                ki += 1
                s_ += 2 * hx * sc + rng.uniform(3, 9)
                sgn = -sgn if rng.random() < 0.6 else sgn
            else:
                s_ += 5
    houses = [it for it in items if it["k"] == "house"]
    for it in houses:
        garden(it, rng)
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
    for node, x, z, yaw, r in (("BreadRack", 26, 26, 225, 4.5), ("Handcart", 58, 26, 200, 5.5), ("Sacks", 22, 34, 30, 2.5),
                               ("CrateStack", 60, 34, 120, 3.5), ("Barrel", 56, 58, 0, 2.0), ("Firewood", 22, 56, 90, 3.0),
                               ("Planter", 33, 28, 225, 2.8), ("Churn", 63, 40, 0, 1.2)):
        prop(node, x, z, yaw, 1.0, r)
    for node, x, z, yaw, r in (("CrateStack", -44, -12, 20, 3.5), ("Sacks", -40, 6, 0, 2.5), ("Barrel", 40, -14, 0, 2.0),
                               ("Barrel", 43, -10, 0, 2.0), ("Planter", -10, 30, 0, 2.8), ("Planter", 10, 30, 0, 2.8),
                               ("Handcart", -58, -24, 60, 5.0), ("BreadRack", -30, -24, 0, 4.0)):
        prop(node, x, z, yaw, 1.0, r)
    extras = ["Barrel", "Planter", "Firewood", "Churn", "Sacks", "Barrel", "Planter", "CrateStack"]
    for i, it in enumerate(houses):
        fwd, right = frame(it["r"])
        p = np.array([it["x"], 0, it["z"]]) + fwd * (DEPTH[it["n"]] * it["s"] + 2.5) + right * (6.5 if i % 2 else -6.5)
        node = extras[i % len(extras)]
        if i % 3 != 2 and free(p, 1.8):
            put(node, p, it["r"] + rng.uniform(-30, 30), rng.uniform(0.95, 1.05), 1.8, "prop")
    # 4) trees, bushes and tufts in the gaps (Nature pack: k = "nature"); tufts are kit nodes
    nt = 0
    for _ in range(600):
        if nt >= 11:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(80, 200)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 7.0, 1.0):
            put(TREES[nt % 3], p, rng.uniform(0, 360), rng.uniform(0.75, 0.95), 5.0, "nature")
            nt += 1
    # the outer band (r 178-210, inside the Safe Roof poles): allotments (2 x 2 vegetable plots in a fence) and trees
    na = 0
    for _ in range(400):
        if na >= 4:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(180, 196)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 11.0, 1.0):
            yaw = yaw_facing(p, C) + rng.uniform(-10, 10)
            fwd, right = frame(yaw)
            for i_ in (-1, 1):
                for j_ in (-1, 1):
                    put("VegPlot", p + right * i_ * 5.2 + fwd * j_ * 3.4, yaw + rng.uniform(-3, 3), 1.0, None, "prop")
            for j_ in (-1, 1):
                put("Fence", p + fwd * 7.6 + right * j_ * 4.0, yaw, 1.0, None, "prop")
                put("Fence", p - fwd * 7.6 + right * j_ * 4.0, yaw, 1.0, None, "prop")
            placed.append(rect(p, yaw, 10.5, 8.0))
            na += 1
    for _ in range(600):
        if nt >= 19:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(176, 208)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 7.0, 1.0):
            put(TREES[nt % 3], p, rng.uniform(0, 360), rng.uniform(0.8, 1.0), 5.0, "nature")
            nt += 1
    nb = 0
    for _ in range(600):
        if nb >= 24:
            break
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(72, 205)
        p = C + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
        if free(p, 2.5, 0.3):
            put("Bush", p, rng.uniform(0, 360), rng.uniform(0.7, 1.0), 2.0, "nature")
            nb += 1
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
    # 5) Safe Roof ring: 12 poles + 12 bunting spans (pole tops at y 29.4)
    for i in range(12):
        a = math.radians(i * 30 + 15)
        p = C + [math.sin(a) * SAFE_R, 0, math.cos(a) * SAFE_R]
        put("SafePole", p, math.degrees(a) + 180, 1.0, None, "ring")
        a2 = math.radians((i + 1) * 30 + 15)
        q = C + [math.sin(a2) * SAFE_R, 0, math.cos(a2) * SAFE_R]
        m = (p + q) / 2 + [0, 29.4, 0]
        d = flat(q - p)
        put("Bunting", m, math.degrees(math.atan2(-d[2], d[0])), 1.0, None, "ring")
    # 6) lanes (packed earth) from the kerb outwards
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
                              for d in LANES.values()]), fh)
    lua = ["--!strict", "-- GENERATED by assets/crumbsby/plan.py (do not edit by hand): every Crumbsby kit mesh placement.",
           "-- n = kit node, x/y/z = world position of the node's base centre, r = yaw degrees (model front -Z turned),",
           "-- s = scale, k = house | prop | ring | ground | nature (Nature pack via Models.Scenery)", "return {"]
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
