#!/usr/bin/env python3
"""Gullhaven's town plan: every kit placement (houses, harbour pieces, clutter, Safe Roof, lanes, plaza, the
lighthouse + cliff + boat are placed by World/Gullhaven from Layout, not here) -> out/plan.json, out/paths.json (the
shared ground painter's town paths) and src/server/World/GullhavenPlan.luau.

Hand-placed: the quay (apron, sea walls round the cove and along the front, steps, jetties, cranes, gull posts,
bollards), the net-shed row on the quay and the boat sheds by the cove. Seeded: houses along the lanes and in rings
on the landward side, clutter by the houses, beach dressing. Keep-outs: the market, the podium, the sign, the
recipient spots, the washing lines, the lanes, the sea, the headland.

    python3 games/006-coo-and-carry/assets/gullhaven/plan.py
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import townplan as TPL  # noqa: E402
from houses import HALF  # noqa: E402

GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out")
F = TPL.Frame("Gullhaven")
SAFE_R = 220.0
QUAY_Y = 0.45
LAND_X = 1080.0          # seeded houses stay west of this (the quay and the beach are hand-placed)


def gsurf1(x, z):
    import ground
    return float(ground.gsurf(np.array([x]), np.array([z]))[0])


class Plan(TPL.Planner):
    def free_rect(self, A, pad=2.0, lane_clear=None, ring=True):
        corners = [A[0] + A[1] * sx * A[3] + A[2] * sz * A[4] for sx in (-1, 1) for sz in (-1, 1)]
        if ring and max(c[0] for c in corners) > LAND_X:
            return False
        return super().free_rect(A, pad, lane_clear, ring)

    def hand(self, node, x, z, yaw, s=1.0, kind="prop", y=None, half=None, r=None):
        self.put(node, np.array([x, 0.0, z]), yaw, s, r, kind, half, y)


def main():
    rng = np.random.default_rng(606)
    P = Plan(F, SAFE_R)
    T = (-28, -6), (28, -6), (0, 24), (0, -36), (-50, 4)
    for (x, z), r in zip(T, (16, 11, 9, 7, 9)):
        P.keep(F.loc(x, z), r)
    P.keep(F.loc(0, -60), 12)                      # podium
    P.keep(F.loc(44, -70), 12)                     # town sign
    P.keep(F.c, 70)                                # plaza
    P.lanes_from_roads()
    P.lanes["harbour"] = TPL.unit(np.array([1.0, 0, 0]))
    P.washing_lines()
    # ---------------------------------------------------------------- the quay (world space, hand-placed)
    E = 270.0                                       # yaw: front (-Z) faces +x (east, the sea)
    W = 90.0                                        # front faces -x (west)
    N = 0.0                                         # front faces -z (north)
    S = 180.0                                       # front faces +z (south)
    P.hand("Quay", 1117.5, 320.0, 0.0, kind="ground", y=0.0)
    for z in (220.0, 260.0, 280.0, 400.0, 420.0):
        P.hand("SeaWall", 1150.0, z, E, kind="ground", y=0.0)
    for x in (1120.0, 1130.0):
        P.hand("SeaWall", x, 300.0, S, kind="ground", y=0.0)
        P.hand("SeaWall", x, 380.0, N, kind="ground", y=0.0)
    for z in (320.0, 360.0):
        P.hand("SeaWall", 1100.0, z, E, kind="ground", y=0.0)
    P.hand("Steps", 1150.0, 237.0, E, y=0.0)
    P.hand("Steps", 1100.0, 372.0, E, y=0.0)
    P.hand("Steps", 1137.0, 300.0, S, y=0.0)
    for z in (250.0, 420.0):
        P.hand("Jetty", 1150.0, z, E, y=-0.5, kind="ground")
    # cranes and gull posts along the quay edge, bollards at the cove, gulls on the jetty ends
    P.hand("Crane", 1144.0, 214.0, E, y=QUAY_Y)
    P.hand("Crane", 1108.0, 296.0, S, y=QUAY_Y)
    for (x, z) in ((1147.5, 290.0), (1147.5, 392.0), (1147.5, 436.0), (1103.0, 340.0), (1146.0, 203.0)):
        P.hand("GullPost", x, z, rng.uniform(0, 360), y=QUAY_Y)
    for (x, z) in ((1104.0, 326.0), (1104.0, 356.0), (1118.0, 303.0), (1132.0, 377.0), (1147.0, 268.0), (1147.0, 408.0)):
        P.hand("Bollard", x, z, 0.0, y=QUAY_Y)
    for (x, z) in ((1194.0, 250.0 + 3.6), (1194.0, 420.0 - 3.6)):
        P.hand("GullPost", x, z, rng.uniform(0, 360), y=-1.0)
    # net sheds along the back of the quay (front to the sea), with the open harbour lane at z 232..268
    for k, z in enumerate((202.0, 217.0, 283.0, 298.0)):
        P.hand("NetShed", 1086.0, z, E + rng.uniform(-3, 3), rng.uniform(0.96, 1.04), "house", y=QUAY_Y, half=HALF["NetShed"])
    P.hand("BoatShed", 1083.0, 340.0, E, 1.0, "house", y=QUAY_Y, half=HALF["BoatShed"])
    for k, z in enumerate((390.0, 405.0, 420.0)):
        P.hand("NetShed", 1088.0, z, E + rng.uniform(-3, 3), rng.uniform(0.96, 1.04), "house", y=QUAY_Y, half=HALF["NetShed"])
    P.hand("HarbourHouse", 1080.0, 439.0, E, 1.0, "house", y=QUAY_Y, half=HALF["HarbourHouse"])
    # quay clutter: pots, nets, barrels, buoys, crates, ropes, an anchor, a bench facing the boats
    for (n, x, z, yaw) in (("LobsterPots", 1138.0, 226.0, 20), ("FishCrates", 1132.0, 214.0, 80), ("Barrels", 1124.0, 206.0, 0),
                           ("NetRack", 1112.0, 228.0, E), ("RopeCoil", 1140.0, 246.0, 0), ("Buoys", 1128.0, 284.0, 40),
                           ("LobsterPots", 1136.0, 292.0, -30), ("Anchor", 1110.0, 262.0, W - 30), ("Bench", 1112.0, 312.0, E),
                           ("FishCrates", 1092.0, 312.0, 10), ("Barrels", 1092.0, 370.0, 0), ("RopeCoil", 1093.0, 384.0, 0),
                           ("LobsterPots", 1124.0, 392.0, 60), ("FishRack", 1120.0, 430.0, 0), ("Buoys", 1138.0, 412.0, 0),
                           ("FishCrates", 1140.0, 432.0, 30), ("Bench", 1136.0, 258.0, W), ("HarbourLamp", 1146.0, 232.0, E),
                           ("HarbourLamp", 1146.0, 383.0, E), ("HarbourLamp", 1102.0, 300.0, 0), ("HarbourLamp", 1080.0, 262.0, E)):
        P.hand(n, x, z, yaw, y=QUAY_Y, r=3.0)
    # ---------------------------------------------------------------- houses on the landward side
    for _ in range(2):
        for tries in range(300):
            a = rng.uniform(0, 2 * math.pi)
            rr = rng.uniform(120, 185)
            p = F.c + np.array([math.sin(a) * rr, 0, math.cos(a) * rr])
            yaw = TPL.yaw_facing(p, F.c)
            if P.try_house("Lookout", HALF, p, yaw, 1.0, pad=4.0):
                break
    kinds = ["Cottage", "HarbourHouse", "Cottage", "NetShed", "Cottage", "HarbourHouse"]
    P.line_lanes(kinds, HALF, rng, t0=76.0, t1=172.0, setback=9.0)
    P.rings(kinds, HALF, rng, radii=(98.0, 130.0, 166.0, 196.0), ring_kinds=["Cottage", "NetShed", "HarbourHouse", "Cottage", "BoatShed"])
    # trim to the budget: keep the ~26 nearest landward houses (plus the quay row)
    hs = [it for it in P.items if it["k"] == "house"]
    land = [it for it in hs if it["x"] < LAND_X - 2 and it["n"] != "Lookout"]
    land.sort(key=lambda it: math.hypot(it["x"] - F.c[0], it["z"] - F.c[2]))
    drop = {id(it) for it in land[25:]}
    P.items = [it for it in P.items if id(it) not in drop]
    P.placed = [TPL.rect(np.array([it["x"], 0, it["z"]]), it["r"], *(np.array(HALF[it["n"]]) * it["s"]))
                for it in P.items if it["k"] == "house"] + [TPL.rect(np.array([it["x"], 0, it["z"]]), 0, 3, 3) for it in P.items
                                                             if it["k"] == "prop"]
    # clutter by the houses, lamps on the lanes, the Safe Roof, the lanes and the plaza
    P.by_houses({"Cottage": ["Barrels"], "NetShed": ["LobsterPots", "NetRack"], "HarbourHouse": ["FishCrates"],
                 "BoatShed": ["Dinghy"], "Lookout": ["Buoys", "Bench"]}, rng)
    P.lane_lamps(spacing=36.0, t0=80.0, t1=200.0, node="HarbourLamp")
    # gardens behind the landward houses: a bush or a wind-bent tree, sea-grass clumps
    for it in [h for h in P.items if h["k"] == "house" and h["x"] < LAND_X - 2]:
        a = math.radians(it["r"])
        back = np.array([math.sin(a), 0, math.cos(a)])
        side = np.array([math.cos(a), 0, -math.sin(a)])
        for k in range(2):
            p = np.array([it["x"], 0, it["z"]]) + back * (HALF[it["n"]][1] * it["s"] + 5.0) + side * rng.uniform(-6, 6)
            n = ["Bush", "Bush", "OakB", "Pine"][rng.integers(4)] if k == 0 else "Marram"
            rr = 3.0 if n != "OakB" else 5.0
            if P.free_rect(TPL.rect(p, 0, rr, rr), 0.3, 7.0, ring=False):
                P.put(n, p, rng.uniform(0, 360), rng.uniform(0.85, 1.1), rr, "nature" if n != "Marram" else "prop", y=0.0)
    # the plaza: lamps round the kerb, benches facing the market, the fish trade's clutter by the stall and pile
    for k in range(8):
        a = math.radians(22.5 + k * 45)
        p = F.c + np.array([math.sin(a), 0, math.cos(a)]) * 62.0
        P.put("HarbourLamp", p, TPL.yaw_facing(p, F.c), 1.0, None, "prop", y=0.0)
    for (n, x, z, yaw) in (("Bench", -10, 40, 180), ("Bench", 12, 40, 180), ("FishCrates", -40, -14, 20), ("LobsterPots", -38, 12, -30),
                           ("Barrels", -58, 16, 0), ("Buoys", 40, 12, 0), ("FishCrates", 44, -16, 60), ("Anchor", 0, 52, 180),
                           ("RopeCoil", -16, 30, 0), ("Barrels", 16, -24, 0)):
        P.prop_local(n, x, z, yaw, force=True)

    def y_of(p):
        g = gsurf1(p[0], p[2])
        if TPL.flat(p)[0] > 1135 and g < -1.0:
            return -2.6
        return 0.0
    P.safe_ring(SAFE_R, pole_top=29.4, y_of=y_of)
    # bunting between poles at very different heights (cliff) would float: drop those spans; average the rest
    ring = [it for it in P.items if it["k"] == "ring"]
    poles = [it for it in ring if it["n"] == "SafePole"]

    def gone(p):
        return p["x"] > 1128 or (1132 < p["x"] < 1316 and 120 < p["z"] < 230)   # the sea side is open water
    drop = set()
    for it in [it for it in ring if it["n"] == "Bunting"]:
        near = sorted(poles, key=lambda p: math.hypot(p["x"] - it["x"], p["z"] - it["z"]))[:2]
        if gone(near[0]) or gone(near[1]):
            drop.add(id(it))
        it["y"] = round((near[0]["y"] + near[1]["y"]) / 2 + 29.4, 2)
    drop |= {id(p) for p in poles if gone(p)}
    P.items = [it for it in P.items if id(it) not in drop]
    for name, d in P.lanes.items():
        if name != "harbour":
            P.put("Lane", F.c + d * 64.0, TPL.yaw_dir(d), 1.0, None, "ground")
    P.put("Plaza", F.c, 0.0, 1.0, None, "ground", y=0.0)
    # ---------------------------------------------------------------- beaches and dunes (outside the quay)
    for zr in ((40.0, 140.0), (448.0, 500.0)):
        for _ in range(60):
            z = rng.uniform(*zr)
            x = rng.uniform(1088.0, 1136.0)
            g = gsurf1(x, z)
            if g < -0.6 or not P.free_rect(TPL.rect(np.array([x, 0, z]), 0, 2.5, 2.5), 0.5, 7.2, ring=False):
                continue
            n = ["Marram", "Marram", "Marram", "ShoreRocks", "Dinghy", "NetRack", "Buoys", "LobsterPots"][rng.integers(8)]
            if n == "ShoreRocks":
                x = rng.uniform(1140.0, 1158.0)
                g = gsurf1(x, z)
            P.put(n, np.array([x, 0, z]), rng.uniform(0, 360) if n != "Dinghy" else E + rng.uniform(-20, 20), rng.uniform(0.9, 1.15),
                  3.0 if n != "Dinghy" else 5.0, "prop", y=g - 0.1)
    for _ in range(50):
        x, z = rng.uniform(800, 1080), rng.uniform(20, 480)
        if math.hypot(x - F.c[0], z - F.c[2]) < 210 or not P.free_rect(TPL.rect(np.array([x, 0, z]), 0, 4, 4), 0.5, 9.0, ring=False):
            continue
        n = ["Bush", "Bush", "RockA", "OakB", "Pine"][rng.integers(5)]
        P.put(n, np.array([x, 0, z]), rng.uniform(0, 360), rng.uniform(0.85, 1.15), 4.0, "nature", y=gsurf1(x, z) - 0.15)
    for _ in range(40):
        x, z = rng.uniform(820, 1076), rng.uniform(60, 440)
        if math.hypot(x - F.c[0], z - F.c[2]) < 75 or not P.free(np.array([x, 0, z]), 2.0):
            continue
        P.put("Marram", np.array([x, 0, z]), rng.uniform(0, 360), rng.uniform(0.7, 1.0), 2.0, "prop", y=0.0)
    lua = os.path.join(GAME, "src", "server", "World", "GullhavenPlan.luau")
    P.write(OUT, lua, "Gullhaven")
    write_paths(P)
    hs = [it for it in P.items if it["k"] == "house"]
    print("houses", len(hs), {n: sum(1 for it in hs if it["n"] == n) for n in HALF})


def write_paths(P):
    """out/paths.json for assets/ground/build.py paint_towns (worn grass, door paths, contact shade)."""
    c = F.c
    lanes = []
    for name, d in P.lanes.items():
        a, b = c + d * 60, c + d * (90 if name == "harbour" else 230)
        lanes.append([float(a[0]), float(a[2]), float(b[0]), float(b[2])])
    doors = []
    for it in P.items:
        if it["k"] != "house" or it["x"] > 1078:
            continue
        a = math.radians(it["r"])
        fwd = np.array([-math.sin(a), 0, -math.cos(a)])
        hz = HALF[it["n"]][1] * it["s"]
        p0 = np.array([it["x"], 0, it["z"]]) + fwd * (hz - 1.0)
        p1 = p0 + fwd * 9.0
        doors.append([[float(p0[0]), float(p0[2])], [float(p1[0]), float(p1[2])]])
    paths = [[[float(x), float(z)] for x, z in ((1066.0, 236.0), (1084.0, 238.0))]]
    with open(os.path.join(OUT, "paths.json"), "w") as fh:
        json.dump(dict(center=[float(c[0]), float(c[2])], radius=SAFE_R - 5, plaza=66.0, lanes=lanes, paths=paths, doors=doors,
                       halves={k: list(v) for k, v in HALF.items()}), fh)


if __name__ == "__main__":
    main()
