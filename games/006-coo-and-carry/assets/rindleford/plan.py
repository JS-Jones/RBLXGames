#!/usr/bin/env python3
"""Rindleford town plan: every kit mesh on the cheese plateau (y 230), the shelves and the mountain itself.
A plaza in the middle, Mayor Brie's hall on its edge, a wandering ring street (painted on MtnTop) with chalets on
both sides facing it, lanes out to the four routes, the giant cut wheel and its wedge on the back rim, the empty Big
Wheel plinth, the cable car down to the foothill shelf, Shepherd Fennel's chalet on that shelf, pines and sheep on the
shelves. Respects every Layout piece (pads, bell, pile, podium, sign, hall, Fennel's chalet), World/Sky's washing
lines and the plateau rim. Writes out/plan.json, out/paths.json (MtnTop paint) and src/server/World/RindlefordPlan.luau.

    python3 games/006-coo-and-carry/assets/rindleford/plan.py
"""
import importlib.util
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("north_townplan", os.path.join(HERE, "..", "saucerton", "townplan.py"))
TPL = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(TPL)
sys.path.insert(0, os.path.join(HERE, ".."))
sys.path.insert(0, HERE)

GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out")
TOWN = "Rindleford"
F = TPL.Frame(TOWN)
TOP = 230.4
MAX_HOUSES = 31
WEDGE_AT = (52.0, -60.0, -18.0)          # mountain.WEDGE_AT (landmark frame; the landmark = town local (0, 150))
CABLE_ANG = -122.0                        # local bearing (deg, 0 = back/+z, 90 = right/+x) of the cable car


def half(name):
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
        nd = pickle.load(fh)
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    return (float(max(abs(lo[0]), abs(hi[0]))), float(max(abs(lo[2]), abs(hi[2]))))


def local_dir(ang):
    a = math.radians(ang)
    return F.dir_local(math.sin(a), math.cos(a))


def ring_r(a):
    return 114.0 + 9.0 * math.sin(2 * a + 0.4) + 6.0 * math.sin(3 * a + 1.7)


def main():
    rng = np.random.default_rng(7077)
    P = TPL.Planner(F, 177.0, base_y=TOP)
    HALF = {n: half(n) for n in ("Chalet", "Grand", "Barn", "Cellar")}
    P.lane_clear = 6.5
    # keep-outs: plaza + market, the sign, the hall, the wheel and its wedge, the plinth, the cable hut
    P.keep(F.loc(0, 0), 73)
    P.keep(F.loc(44, -70), 9)
    P.keep(F.loc(0, -60), 10)
    hall = F.loc(36, 56)
    P.put("Hall", hall, TPL.yaw_facing(hall, F.c), 1.0, None, "unique", (17.0, 13.0))
    P.placed.append(TPL.rect(F.loc(0, 150), F.yaw, 80.0, 34.0))
    wa = math.radians(WEDGE_AT[2])
    wl = np.array(WEDGE_AT[:2]) + np.array([0, 150.0])
    wc = wl + np.array([math.cos(wa), -math.sin(wa)]) * 36.0 * np.array([1, 1])
    P.placed.append(TPL.rect(F.loc(wc[0], wc[1]), F.yaw + WEDGE_AT[2], 40.0, 26.0))
    P.keep(F.loc(-62, 60), 15)
    cab_d = local_dir(CABLE_ANG)
    cab = F.c + cab_d * 160.0
    P.put("CableHut", cab, TPL.yaw_dir(-cab_d), 1.0, None, "prop", (8.0, 9.0))
    # lanes to the four routes (birds arrive along them) + one to the wheel; World/Sky's washing lines
    for b in ("Crumbsby", "Millwhistle", "Gullhaven", "Saucerton"):
        P.lanes[b] = TPL.unit(TPL.flat(np.array(TPL.CENTERS[b])) - TPL.flat(F.c))
    P.washing_lines()
    loop = [F.loc(math.sin(a) * ring_r(a), math.cos(a) * ring_r(a)) for a in np.linspace(0, 2 * math.pi, 97)]
    kinds = ["Grand", "Chalet", "Barn", "Chalet", "Grand", "Cellar", "Chalet", "Barn", "Grand", "Chalet", "Cellar"]
    ki = [0]

    def next_kind(avoid=None):
        for _ in range(len(kinds)):
            k = kinds[ki[0] % len(kinds)]
            ki[0] += 1
            if k != avoid:
                return k
        return kinds[0]

    def street_clear(A, w=4.4):
        return all(TPL.rect_seg_dist(A, loop[i], loop[i + 1]) >= w for i in range(len(loop) - 1))

    def try_house(node, p, yaw, sc):
        if len(P.houses()) >= MAX_HOUSES or (node == "Cellar" and sum(1 for h in P.houses() if h["n"] == "Cellar") >= 7):
            return False
        hx, hz = HALF[node]
        A = TPL.rect(p, yaw, hx * sc, hz * sc)
        if P.free_rect(A, 1.5) and street_clear(A):
            P.put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            return True
        return False

    for side in (-1, 1):
        last = None
        a = rng.uniform(0, 0.3)
        while a < 2 * math.pi:
            first = next_kind(last)
            order = [first] + [k for k in ("Grand", "Chalet", "Barn", "Cellar") if k != first and k != last]
            q0 = F.loc(math.sin(a) * ring_r(a), math.cos(a) * ring_r(a))
            q1 = F.loc(math.sin(a + 0.01) * ring_r(a + 0.01), math.cos(a + 0.01) * ring_r(a + 0.01))
            t = TPL.unit(q1 - q0)
            nrm = np.array([t[2], 0, -t[0]])
            if (TPL.flat(q0) - TPL.flat(F.c)) @ nrm < 0:
                nrm = -nrm
            placed = False
            for node in order:
                sc = rng.uniform(0.94, 1.06)
                hx, hz = HALF[node]
                p = q0 + nrm * side * (6.2 + hz * sc + rng.uniform(0.2, 2.0))
                yaw = TPL.yaw_dir(-nrm * side) + rng.uniform(-6, 6)
                if try_house(node, p, yaw, sc):
                    last = node
                    a += (2 * hx * sc + rng.uniform(2.0, 5.0)) / ring_r(a)
                    placed = True
                    break
            if not placed:
                a += 0.03
    # houses along the lanes beyond the ring street
    for name, d in P.lanes.items():
        sd = np.array([-d[2], 0, d[0]])
        for sgn in (1, -1):
            t = 132.0 + rng.uniform(0, 4)
            last = None
            while t < 158:
                node = next_kind(last)
                sc = rng.uniform(0.94, 1.04)
                hx, hz = HALF[node]
                p = F.c + d * (t + hx * sc) + sd * sgn * (7.5 + hz * sc)
                yaw = TPL.yaw_facing(p, p - sd * sgn) + rng.uniform(-4, 4)
                if try_house(node, p, yaw, sc):
                    last = node
                    t += 2 * hx * sc + rng.uniform(2, 4)
                else:
                    t += 3
    print("houses:", len(P.houses()), {k: sum(1 for h in P.houses() if h["n"] == k) for k in HALF})
    # plaza dressing
    for i in range(10):
        a = math.radians(i * 36 + 18)
        P.prop_local("Lamp", math.sin(a) * 63.5, math.cos(a) * 63.5, math.degrees(math.atan2(math.sin(a), math.cos(a))), r=2.0, force=True)
    for (n, x, z, yaw, r) in (("Trough", 16, 30, 90, 4.5), ("Bench", -16, 40, 180, 3.5), ("Bench", 30, 18, 230, 3.5),
                              ("Bench", -44, -34, 40, 3.5), ("Bench", 46, -32, -40, 3.5), ("WheelStack", -44, -18, 20, 5.0),
                              ("CheeseRack", -18, 46, 170, 4.5), ("Churns", 44, -20, 0, 3.5), ("AlpHorn", 22, 46, 200, 5.5),
                              ("WheelStack", 50, 22, 110, 5.0), ("Churns", -36, 26, 60, 3.5)):
        P.prop_local(n, x, z, yaw, r=r, force=True)
    P.put("Plinth", F.loc(-62, 60), F.yaw + 150, 1.0, 13.0, "prop")
    for k, (x, z) in enumerate(((-70, 84), (-52, 92), (-80, 70))):
        P.prop_local("Sheep", x, z, rng.uniform(0, 360), r=2.5, force=True)
    # by the houses: woodpiles, cheese racks, churns, fences
    P.by_houses({"Chalet": ["Woodpile"], "Grand": ["Churns", "Woodpile"], "Barn": ["CheeseRack", "Fence"], "Cellar": ["WheelStack", "Churns"]},
                rng, depth_of={n: HALF[n][1] + 1.2 for n in HALF})
    # pines and sheep in the free meadow near the rim
    n_tree = 0
    for _ in range(600):
        a = rng.uniform(0, 2 * math.pi)
        rr = rng.uniform(128, 166)
        p = F.loc(math.sin(a) * rr, math.cos(a) * rr)
        A = TPL.rect(p, 0, 4.5, 4.5)
        if P.free_rect(A, 1.0, ring=False) and street_clear(A, 4.0):
            if n_tree < 12:
                P.put("Pine", p, rng.uniform(0, 360), rng.uniform(0.85, 1.15), 4.5, "nature")
                n_tree += 1
            elif rng.random() < 0.5:
                P.put("Sheep", p, rng.uniform(0, 360), rng.uniform(0.9, 1.1), 2.5, "prop")
        if n_tree >= 12 and sum(1 for it in P.items if it["n"] == "Sheep") >= 10:
            break
    # the shelves: pines, rocks, sheep (outside the town planner; their own y)
    shelf = []
    fennel = F.loc(0, -252)
    for (r0, r1, y, n_p, n_s) in ((186, 216, 125.3, 12, 4), (238, 282, 50.3, 18, 8)):
        got_p = got_s = 0
        for _ in range(800):
            a = rng.uniform(0, 2 * math.pi)
            rr = rng.uniform(r0, r1)
            p = F.loc(math.sin(a) * rr, math.cos(a) * rr)
            if np.linalg.norm(TPL.flat(p) - TPL.flat(fennel)) < 26:
                continue
            if any(np.linalg.norm(TPL.flat(p) - TPL.flat(np.array([q["x"], 0, q["z"]]))) < 9 for q in shelf):
                continue
            if any(TPL.rect_seg_dist(TPL.rect(p, 0, 3, 3), a_, b_) < 4 for a_, b_ in P.lines):
                continue
            if abs(((math.degrees(a) - CABLE_ANG + 180) % 360) - 180) < 5:
                continue
            if got_p < n_p:
                n, s = "Pine", rng.uniform(0.9, 1.25)
                got_p += 1
            elif got_s < n_s:
                n, s = "Sheep", rng.uniform(0.9, 1.1)
                got_s += 1
            else:
                break
            shelf.append(dict(n=n, x=round(float(p[0]), 2), y=y, z=round(float(p[2]), 2), r=round(float(rng.uniform(0, 360)), 1),
                              s=round(float(s), 3), k="nature" if n == "Pine" else "prop"))
    P.items += shelf
    # Fennel's sheep pen and hay by his chalet (on the foothill shelf)
    for (x, z, yaw) in ((-16, -262, 90), (-16, -272, 90), (-11, -277, 0)):
        p = F.loc(x, z)
        P.items.append(dict(n="Fence", x=round(float(p[0]), 2), y=50.3, z=round(float(p[2]), 2), r=round((F.yaw + yaw) % 360, 1), s=1.0, k="prop"))
    for (x, z) in ((-20, -268), (-24, -274)):
        p = F.loc(x, z)
        P.items.append(dict(n="Sheep", x=round(float(p[0]), 2), y=50.3, z=round(float(p[2]), 2), r=round(float(rng.uniform(0, 360)), 1), s=1.0, k="prop"))
    # the cable car: lower post on the foothill shelf, the basket half way (World hangs the cable as a Beam)
    post = F.c + cab_d * 262.0
    P.items.append(dict(n="CablePost", x=round(float(post[0]), 2), y=50.3, z=round(float(post[2]), 2), r=round(TPL.yaw_dir(cab_d) % 360, 1), s=1.0,
                        k="prop"))
    top = F.c + cab_d * 168.0 + np.array([0, 6.2 - 230.0 + TOP, 0])
    bot = post + np.array([0, 50.3 + 14.6 - post[1], 0])
    mid = top + (bot - top) * 0.42
    P.items.append(dict(n="Basket", x=round(float(mid[0]), 2), y=round(float(mid[1] - 9.6), 2), z=round(float(mid[2]), 2),
                        r=round(TPL.yaw_dir(cab_d) % 360, 1), s=1.0, k="prop"))
    # the Safe Roof ring (r 300, round the mountain foot)
    P.safe_ring(300.0, pole_top=29.4, y_of=lambda p: 0.0)
    # the mountain and the landmark
    base = np.array([F.c[0], 0.0, F.c[2]])
    for n in ["MtnRock0", "MtnRock1", "MtnRock2", "MtnRock3", "MtnCheese0", "MtnCheese1", "MtnCheese2", "MtnCheese3", "MtnTop"]:
        P.items.append(dict(n=n, x=round(float(base[0]), 2), y=0.0, z=round(float(base[2]), 2), r=round(F.yaw % 360, 3), s=1.0, k="mtn"))
    lm = F.loc(0, 150)
    P.items.append(dict(n="MtnWheel", x=round(float(lm[0]), 2), y=230.3, z=round(float(lm[2]), 2), r=round(F.yaw % 360, 3), s=1.0, k="mtn"))
    wp = F.loc(WEDGE_AT[0], 150 + WEDGE_AT[1])
    P.items.append(dict(n="MtnWedge", x=round(float(wp[0]), 2), y=230.3, z=round(float(wp[2]), 2), r=round((F.yaw + WEDGE_AT[2]) % 360, 3), s=1.0,
                        k="mtn"))
    # paths for MtnTop (town local x, z): the ring street, lanes to the routes, door paths, the wheel path
    paths = [[[*F.to_local(q)] for q in loop]]
    for name, d in P.lanes.items():
        dl = F.to_local(F.c + d * 100.0)
        u = np.array(dl) / 100.0
        paths.append([[float(u[0] * 64), float(u[1] * 64), 2.5], [float(u[0] * 166), float(u[1] * 166), 2.5]])
    paths.append([[0.0, 64.0], [6.0, 100.0], [0.0, 122.0]])
    paths.append([[-40.0, 52.0], [-62.0, 60.0]])
    cl = F.to_local(cab)
    paths.append([[cl[0] * 0.45, cl[1] * 0.45], [cl[0] * 0.95, cl[1] * 0.95]])
    shade = []
    for it in P.items:
        if it["k"] in ("house", "unique"):
            x, z = F.to_local(np.array([it["x"], 0, it["z"]]))
            yaw = math.radians(it["r"])
            fwd = np.array([-math.sin(yaw), 0, -math.cos(yaw)])
            hz = HALF.get(it["n"], (17.0, 13.0))[1] * it["s"]
            door = np.array([it["x"], 0, it["z"]]) + fwd * (hz + 5.0)
            dx, dz = F.to_local(door)
            paths.append([[x, z], [dx, dz]])
            shade.append([x, z, max(HALF.get(it["n"], (17.0, 13.0))) * it["s"] * 0.9])
        elif it["n"] == "Pine" and it["y"] > 200:
            x, z = F.to_local(np.array([it["x"], 0, it["z"]]))
            shade.append([x, z, 6.0])
    with open(os.path.join(OUT, "paths.json"), "w") as fh:
        json.dump(dict(paths=paths, shade=shade), fh)
    P.write(OUT, os.path.join(GAME, "src", "server", "World", "RindlefordPlan.luau"), TOWN)


if __name__ == "__main__":
    main()
