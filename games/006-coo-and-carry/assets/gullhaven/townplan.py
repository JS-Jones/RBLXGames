"""Shared town-plan helpers for the north towns (towns B builder): the Layout town frame in Python, keep-outs, lanes
from the road network, World/Sky's gameplay washing lines (Layout.Washing formula), house rows along lanes, rings
between lanes, gardens, props by houses, lane lamps, the Safe Roof ring, lane meshes, and the plan writers
(out/plan.json + a generated Luau plan module). Mirrors Layout.luau's maths exactly (frames, loc, yaw)."""
import json
import math
import os

import numpy as np

ASSETS = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
CENTERS = {"Crumbsby": (0.0, 0.0, 850.0), "Millwhistle": (-1000.0, 0.0, 250.0), "Gullhaven": (1000.0, 0.0, 250.0),
           "Saucerton": (600.0, 0.0, -850.0), "Rindleford": (-650.0, 230.0, -800.0)}
ORDER = ["Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford"]


def flat(v):
    return np.array([v[0], 0.0, v[2]], float)


def unit(v):
    v = flat(v)
    return v / np.linalg.norm(v)


def yaw_facing(p, target):
    d = flat(target) - flat(p)
    return math.degrees(math.atan2(-d[0], -d[2]))       # model front (-Z) toward target


def yaw_dir(d):
    return math.degrees(math.atan2(-d[0], -d[2]))


def rotY(deg):
    a = math.radians(deg)
    return np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])


def ground_y(x, z):
    """Layout.groundY for the Cheese Mountain tiers only (enough for town plans; the north towns sit on flat ground
    or on the plateau)."""
    c = CENTERS["Rindleford"]
    d = math.hypot(x - c[0], z - c[2])
    if d <= 175:
        return 230.0
    if d <= 225:
        return 125.0
    if d <= 290:
        return 50.0
    return 0.0


class Frame:
    """Layout town frame: CFrame.lookAt(c, (0, c.y, 0)): forward toward the Scarecrow, right = forward x up."""

    def __init__(self, town):
        self.town = town
        self.c = np.array(CENTERS[town], float)
        self.f = unit(-self.c)
        self.right = np.array([-self.f[2], 0.0, self.f[0]])
        self.back = -self.f
        self.yaw = yaw_dir(self.f)

    def loc(self, x, z, y=0.0):
        return self.c + self.right * x + self.back * z + np.array([0, y, 0])

    def dir_local(self, x, z):
        d = self.right * x + self.back * z
        return d / np.linalg.norm(d)

    def dir_from_local_yaw(self, yaw):
        R = rotY(yaw)
        return R @ np.array([0, 0, -1.0])

    def to_local(self, p):
        d = flat(p) - flat(self.c)
        return float(d @ self.right), float(d @ self.back)


def rect(p, yaw, hx, hz):
    a = math.radians(yaw)
    ax = np.array([math.cos(a), -math.sin(a)])
    az = np.array([math.sin(a), math.cos(a)])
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
    best = 1e9
    for t in np.linspace(0, 1, 40):
        p = a + (b - a) * t
        d = np.array([p[0], p[2]]) - A[0]
        lx = np.clip(d @ A[1], -A[3], A[3])
        lz = np.clip(d @ A[2], -A[4], A[4])
        q = A[0] + A[1] * lx + A[2] * lz
        best = min(best, float(np.linalg.norm(np.array([p[0], p[2]]) - q)))
    return best


def all_washing():
    """Layout.Washing (route lines; the intro line is Crumbsby's and far from the north)."""
    out = []
    for a in ORDER:
        for b in ORDER:
            if a == b:
                continue
            ca, cb = flat(CENTERS[a]), flat(CENTERS[b])
            d = unit(cb - ca)
            side = np.array([-d[2], 0, d[0]])
            d1, d2 = (130, 245) if a == "Rindleford" else (150, 245)
            for k, dist in enumerate((d1, d2)):
                p = ca + d * dist + side * (22 if k == 0 else -22)
                gy = ground_y(p[0], p[2])
                p = p + np.array([0, gy + (30 if k == 0 else 42), 0])
                out.append((a, p - side * 22, p + side * 22))
    return out


def roads():
    with open(os.path.join(ASSETS, "ground", "terrain.json")) as fh:
        T = json.load(fh)
    return [(np.array([r[0], 0, r[1]]), np.array([r[2], 0, r[3]])) for r in T["roads"]]


class Planner:
    def __init__(self, F, safe_r, base_y=0.0):
        self.F = F
        self.safe_r = safe_r
        self.y = base_y
        self.ko = []
        self.placed = []
        self.items = []
        self.lanes = {}
        self.lines = []
        self.lane_clear = 7.5

    # ---------------------------------------------------------------- constraints
    def keep(self, p, r):
        self.ko.append((np.asarray(p, float), float(r)))

    def lanes_from_roads(self, near=90.0, extra=()):
        c = flat(self.F.c)
        for i, (a, b) in enumerate(roads()):
            for e, o in ((a, b), (b, a)):
                if np.linalg.norm(flat(e) - c) < near:
                    self.lanes[f"road{i}"] = unit(flat(o) - flat(e))
        for name, d in extra:
            self.lanes[name] = unit(d)

    def washing_lines(self, reach=300.0):
        c = flat(self.F.c)
        for _t, a, b in all_washing():
            if min(np.linalg.norm(flat(a) - c), np.linalg.norm(flat(b) - c)) < reach:
                self.lines.append((a, b))

    def free_rect(self, A, pad=2.0, lane_clear=None, ring=True):
        lane_clear = self.lane_clear if lane_clear is None else lane_clear
        for q, rq in self.ko:
            if rect_circle(A, q, rq):
                return False
        for B in self.placed:
            if rect_overlap(A, B, pad):
                return False
        c = self.F.c
        for d in self.lanes.values():
            if rect_seg_dist(A, c + d * 60, c + d * 260) < lane_clear:
                return False
        for a, b in self.lines:
            if rect_seg_dist(A, a, b) < 3.0:
                return False
        if ring:
            corners = [A[0] + A[1] * sx * A[3] + A[2] * sz * A[4] for sx in (-1, 1) for sz in (-1, 1)]
            if max(np.linalg.norm(cn - np.array([c[0], c[2]])) for cn in corners) > self.safe_r - 14:
                return False
        return True

    def free(self, p, r, pad=0.5):
        return self.free_rect(rect(p, 0, r, r), pad, 7.2)

    # ---------------------------------------------------------------- placing
    def put(self, node, p, yaw, scale=1.0, r=None, kind="house", half=None, y=None):
        yy = self.y if y is None else y
        self.items.append(dict(n=node, x=round(float(p[0]), 2), y=round(float(yy if kind != "ring_free" else p[1]), 2), z=round(float(p[2]), 2),
                               r=round(float(yaw) % 360, 1), s=round(float(scale), 3), k=kind))
        if half is not None:
            self.placed.append(rect(p, yaw, *half))
        elif r is not None:
            self.placed.append(rect(p, 0, r, r))

    def try_house(self, node, HALF, p, yaw, sc, pad=1.5):
        hx, hz = HALF[node]
        A = rect(p, yaw, hx * sc, hz * sc)
        if self.free_rect(A, pad):
            self.put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            return True
        return False

    def line_lanes(self, kinds, HALF, rng, t0=78.0, t1=168.0, setback=8.5):
        c = self.F.c
        ki = 0
        for _lane, d in self.lanes.items():
            side = np.array([-d[2], 0, d[0]])
            for sgn in (1, -1):
                t = t0 + rng.uniform(0, 6)
                while t < t1:
                    node = kinds[ki % len(kinds)]
                    sc = rng.uniform(0.94, 1.06)
                    hx, hz = HALF[node]
                    off = setback + hz * sc
                    p = c + d * (t + hx * sc) + side * sgn * off
                    yaw = yaw_facing(p, p - side * sgn) + rng.uniform(-3, 3)
                    if self.try_house(node, HALF, p, yaw, sc):
                        ki += 1
                        t += 2 * hx * sc + rng.uniform(1.5, 4)
                    else:
                        t += 4
        self.ki = ki

    def rings(self, kinds, HALF, rng, radii=(90.0, 118.0, 147.0), ring_kinds=None):
        c = self.F.c
        ki = getattr(self, "ki", 0)
        for ring, r0 in enumerate(radii):
            a = rng.uniform(0, 2 * math.pi)
            a_end = a + 2 * math.pi
            while a < a_end:
                node = (ring_kinds or kinds)[ki % len(ring_kinds or kinds)]
                sc = rng.uniform(0.93, 1.07)
                rr = r0 + rng.uniform(-4, 4)
                p = c + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
                yaw = yaw_facing(p, c) + rng.uniform(-8, 8)
                if self.try_house(node, HALF, p, yaw, sc):
                    ki += 1
                    a += (2 * HALF[node][0] * sc + rng.uniform(2, 5)) / rr
                else:
                    a += 0.04
        self.ki = ki

    def houses(self):
        return [it for it in self.items if it["k"] == "house"]

    def gardens(self, rng, nodes=("Hedge", "Fence"), min_r=140.0, depth=None):
        c = self.F.c
        for it in self.houses():
            p = np.array([it["x"], 0, it["z"]])
            if np.linalg.norm(flat(p) - flat(c)) < min_r:
                continue
            back = unit(p - c)
            sideg = np.array([-back[2], 0, back[0]])
            gp = p + back * ((depth or 12.0) + 4.5) * it["s"]
            gnode = nodes[0] if rng.random() < 0.5 else nodes[1]
            span = 8.0 if gnode == "Fence" else 10.0
            for j in (-1, 0, 1):
                q = gp + sideg * j * span
                if self.free(q, 3.0):
                    self.put(gnode, q, yaw_facing(q, q + back) + (180 if gnode == "Fence" else 0), 1.0, None, "prop")

    def prop_local(self, node, x, z, yaw_local, s=1.0, r=3.0, force=False):
        p = self.F.loc(x, z)
        if force or self.free(p, r):
            self.put(node, p, self.F.yaw + yaw_local, s, r, "prop")

    def special(self, node, r, rng, rr_range, tries=400):
        c = self.F.c
        for _ in range(tries):
            a = rng.uniform(0, 2 * math.pi)
            rr = rng.uniform(*rr_range)
            p = c + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
            if self.free(p, r, 2.0):
                self.put(node, p, yaw_facing(p, c), 1.0, r, "prop")
                return p
        return None

    def by_houses(self, mapping, rng, depth_of=None):
        for i, it in enumerate(self.houses()):
            opts = mapping.get(it["n"])
            if not opts:
                continue
            yaw = math.radians(it["r"])
            fwd = np.array([-math.sin(yaw), 0, -math.cos(yaw)])
            right = np.array([math.cos(yaw), 0, -math.sin(yaw)])
            dep = (depth_of or {}).get(it["n"], 11.0) * it["s"]
            for k, node in enumerate(opts):
                side = (1 if (i + k) % 2 else -1)
                p = np.array([it["x"], 0, it["z"]]) + fwd * (dep + 3.0) + right * side * (7.0 + 2 * k)
                if node == "Kiln":
                    p = np.array([it["x"], 0, it["z"]]) - fwd * (dep + 7.0) + right * side * 4.0
                rr = 6.0 if node in ("Kiln", "Washing") else 2.2
                if self.free(p, rr, 0.5):
                    self.put(node, p, it["r"] + rng.uniform(-25, 25) + (90 if node == "Washing" else 0), rng.uniform(0.95, 1.05), rr, "prop")

    def lane_lamps(self, spacing=34.0, t0=78.0, t1=200.0, node="Lamp"):
        c = self.F.c
        for d in self.lanes.values():
            side = np.array([-d[2], 0, d[0]])
            for k, t in enumerate(np.arange(t0, t1, spacing)):
                sgn = 1 if k % 2 == 0 else -1
                p = c + d * t + side * sgn * 8.2
                if self.free_rect(rect(p, 0, 1.0, 1.0), 0.2, 0.0):
                    self.put(node, p, yaw_dir(-side * sgn), 1.0, 1.0, "prop")

    def safe_ring(self, R, pole_top=29.4, y_of=None, nodes=("SafePole", "Bunting")):
        c = self.F.c
        for i in range(12):
            a = math.radians(i * 30 + 15)
            p = flat(c) + np.array([math.sin(a) * R, 0, math.cos(a) * R])
            y0 = self.y if y_of is None else y_of(p)
            self.put(nodes[0], p, math.degrees(a) + 180, 1.0, None, "ring", y=y0)
            a2 = math.radians((i + 1) * 30 + 15)
            q = flat(c) + np.array([math.sin(a2) * R, 0, math.cos(a2) * R])
            m = (p + q) / 2
            d = flat(q - p)
            self.put(nodes[1], m, math.degrees(math.atan2(-d[2], d[0])), 1.0, None, "ring", y=y0 + pole_top)

    def lanes_ground(self, start=64.0, node="Lane"):
        for d in self.lanes.values():
            p = self.F.c + d * start
            self.put(node, p, yaw_dir(d), 1.0, None, "ground")

    # ---------------------------------------------------------------- output
    def write(self, out, lua_path, town, header=None):
        os.makedirs(out, exist_ok=True)
        with open(os.path.join(out, "plan.json"), "w") as fh:
            json.dump(self.items, fh, indent=0)
        lua = ["--!strict", f"-- GENERATED by assets/{town.lower()}/plan.py (do not edit by hand): every {town} kit mesh placement.",
               "-- n = kit node, x/y/z = world position of the node's base centre, r = yaw degrees (model front -Z turned),",
               "-- s = scale, k = house | prop | ring | ground", "return {"]
        for it in self.items:
            lua.append(f'\t{{ n = "{it["n"]}", x = {it["x"]}, y = {it["y"]}, z = {it["z"]}, r = {it["r"]}, s = {it["s"]}, k = "{it["k"]}" }},')
        lua.append("}")
        with open(lua_path, "w") as fh:
            fh.write("\n".join(lua) + "\n")
        counts = {}
        for it in self.items:
            counts[it["n"]] = counts.get(it["n"], 0) + 1
        print(len(self.items), "placements", counts)
