#!/usr/bin/env python3
"""Saucerton town plan: where every kit mesh goes. Not rings: a crescent of shopfronts round the plaza, a wandering
loop street (Saucerton's own flagstone "Streets" mesh) with houses on both sides facing it, back gardens between
them (washing, kilns, blossom trees, flower beds), houses along the outer road lanes, a back lane to the bandstand
green. Mixed shapes, never two identical neighbours. Respects every Layout piece (pads, the teapot with its spout,
handle and balcony, Bess's teashop, the sign, the podium), the roads, World/Sky's gameplay washing lines and the Safe
Roof ring. Writes out/plan.json, out/streets.json (the Streets mesh path) and src/server/World/SaucertonPlan.luau.

    python3 games/006-coo-and-carry/assets/saucerton/plan.py
"""
import json
import math
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import townplan as TPL  # noqa: E402

GAME = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out")
TOWN = "Saucerton"
F = TPL.Frame(TOWN)
SAFE_R = 220.0
TEAPOT = F.loc(-44, 48)
MAX_HOUSES = 39


def half(name):
    with open(os.path.join(OUT, "nodes", name + ".pkl"), "rb") as fh:
        nd = pickle.load(fh)
    lo, hi = nd["v"].min(0), nd["v"].max(0)
    return (float(max(abs(lo[0]), abs(hi[0]))), float(max(abs(lo[2]), abs(hi[2]))))


def ring_r(a):
    return 132.0 + 17.0 * math.sin(2 * a + 0.8) + 9.0 * math.sin(3 * a + 2.1) + 4.0 * math.sin(5 * a)


def ring_pt(a, dr=0.0):
    r = ring_r(a) + dr
    return F.loc(math.sin(a) * r, math.cos(a) * r)


def main():
    rng = np.random.default_rng(6061)
    P = TPL.Planner(F, SAFE_R)
    HALF = {n: half(n) for n in ("Teacup", "SugarBowl", "Cake", "Potter", "Gables")}
    for (x, z, r) in ((0, 0, 72), (50, 32, 19), (44, -70, 12), (0, -60, 14)):
        P.keep(F.loc(x, z), r)
    P.keep(TEAPOT, 40)
    fwd = TPL.unit(F.c - TEAPOT)
    right = np.array([-fwd[2], 0, fwd[0]])
    for ang, dist, r in ((-65, 46, 11), (115, 42, 10), (-120, 34, 9)):        # spout, handle, balcony (teapot frame)
        a = math.radians(ang)
        P.keep(TEAPOT + (right * math.sin(a) + fwd * math.cos(a)) * dist, r)
    P.lanes_from_roads()
    P.lanes["back"] = F.dir_local(0.0, 1.0)
    P.washing_lines()
    # the loop street: keep it clear of houses (a polyline keep-out), and remember it for the Streets mesh
    loop = [ring_pt(a) for a in np.linspace(0, 2 * math.pi, 97)]
    streets = [loop]
    kinds = ["Teacup", "Potter", "SugarBowl", "Cake", "Gables", "SugarBowl", "Teacup", "Cake", "Potter", "Teacup", "SugarBowl", "Cake"]
    ki = [0]

    pend = [None, 0]

    def next_kind(avoid=None):
        """The next shape in the mix; a shape that did not fit is retried at the next few spots before moving on."""
        if pend[0] is not None and pend[1] < 8 and pend[0] != avoid:
            pend[1] += 1
            return pend[0]
        for _ in range(len(kinds)):
            k = kinds[ki[0] % len(kinds)]
            ki[0] += 1
            if k != avoid:
                pend[0], pend[1] = k, 0
                return k
        return kinds[0]

    def street_clear(A, w=5.6):
        for i in range(len(loop) - 1):
            if TPL.rect_seg_dist(A, loop[i], loop[i + 1]) < w:
                return False
        return True

    def try_house(node, p, yaw, sc):
        if len(P.houses()) >= MAX_HOUSES:
            return False
        hx, hz = HALF[node]
        A = TPL.rect(p, yaw, hx * sc, hz * sc)
        if P.free_rect(A, 1.2) and street_clear(A):
            P.put(node, p, yaw, sc, None, "house", (hx * sc, hz * sc))
            pend[0] = None
            return True
        return False

    # 1) the crescent round the plaza (fronts to the plaza), broken by lanes, the teapot and the teashop
    last = None
    a = rng.uniform(0, 2 * math.pi)
    a_end = a + 2 * math.pi
    while a < a_end:
        node = next_kind(last)
        sc = rng.uniform(0.95, 1.05)
        hx, hz = HALF[node]
        rr = 72 + 4 + hz * sc + rng.uniform(0, 6)
        p = F.loc(math.sin(a) * rr, math.cos(a) * rr)
        yaw = TPL.yaw_facing(p, F.c) + rng.uniform(-7, 7)
        if try_house(node, p, yaw, sc):
            last = node
            a += (2 * hx * sc + rng.uniform(1.5, 4)) / rr
        else:
            a += 0.05
    # 2) both sides of the loop street, fronts to the street
    for side in (-1, 1):
        last = None
        a = 0.0
        while a < 2 * math.pi:
            node = next_kind(last)
            sc = rng.uniform(0.94, 1.06)
            hx, hz = HALF[node]
            off = 4.8 + hz * sc + rng.uniform(0.3, 3.5)
            q0, q1 = ring_pt(a), ring_pt(a + 0.01)
            t = TPL.unit(q1 - q0)
            nrm = np.array([t[2], 0, -t[0]])
            if (TPL.flat(q0) - TPL.flat(F.c)) @ nrm < 0:
                nrm = -nrm
            p = q0 + nrm * side * off
            yaw = TPL.yaw_dir(-nrm * side) + rng.uniform(-5, 5)
            if try_house(node, p, yaw, sc):
                last = node
                a += (2 * hx * sc + rng.uniform(1.0, 3.5)) / ring_r(a)
            else:
                a += 0.035
    # 3) the outer road lanes beyond the loop
    for name, d in P.lanes.items():
        if name == "back":
            continue
        sd = np.array([-d[2], 0, d[0]])
        for sgn in (1, -1):
            t = 168.0 + rng.uniform(0, 6)
            last = None
            while t < 206:
                node = next_kind(last)
                sc = rng.uniform(0.94, 1.04)
                hx, hz = HALF[node]
                p = F.c + d * (t + hx * sc) + sd * sgn * (8.5 + hz * sc)
                yaw = TPL.yaw_facing(p, p - sd * sgn) + rng.uniform(-3, 3)
                if try_house(node, p, yaw, sc):
                    last = node
                    t += 2 * hx * sc + rng.uniform(2, 5)
                else:
                    t += 4
    print("houses:", len(P.houses()))
    # plaza: lamps round the rim, the fountain, benches, tea tables, flower beds, topiary
    for i in range(10):
        a = math.radians(i * 36 + 18)
        P.prop_local("Lamp", math.sin(a) * 63.5, math.cos(a) * 63.5, math.degrees(math.atan2(math.sin(a), math.cos(a))), r=2.0, force=True)
    P.prop_local("Fountain", 0, -4, 0, r=7.0, force=True)
    for (x, z, yaw) in ((-16, 40, 180), (16, 40, 180), (-44, -40, 40), (44, -36, -40)):
        P.prop_local("Bench", x, z, yaw, r=3.5, force=True)
    for (x, z) in ((20, 42), (-20, -30), (22, -30)):
        P.prop_local("TeaTable", x, z, rng.uniform(0, 360), r=4.0, force=True)
    for (x, z) in ((-12, 50), (12, 52), (-56, -26), (56, -24)):
        P.prop_local("FlowerBed", x, z, 0, r=3.4, force=True)
    for (n, x, z, yaw, r) in (("TeaTable", 34, 16, 30, 4.0), ("TeapotPlanter", 40, 22, 0, 1.8), ("TeapotPlanter", 61, 21, 0, 1.8),
                              ("CupCrates", -44, -14, 20, 3.5), ("CupStack", -40, 8, 0, 2.2), ("CupCrates", 40, -16, 200, 3.5),
                              ("Topiary", -26, 32, 0, 3.0), ("Topiary", -16, 21, 0, 3.0)):
        P.prop_local(n, x, z, yaw, r=r, force=True)
    # the bandstand green at the end of the back lane
    bp = F.loc(0, 176)
    P.put("Bandstand", bp, TPL.yaw_facing(bp, F.c), 1.0, 8.5, "prop")
    for (x, z) in ((-14, 172), (14, 172), (-9, 188), (9, 188)):
        P.prop_local("FlowerBed", x, z, 0, r=3.4)
    # back gardens: kilns, washing, flower beds, blossom trees (Nature pack, kind "nature")
    P.by_houses({"Potter": ["Kiln", "CupStack"], "Teacup": ["TeapotPlanter", "Topiary"], "SugarBowl": ["FlowerBed", "CupCrates"],
                 "Cake": ["TeaTable", "TeapotPlanter"], "Gables": ["Washing", "Topiary"]}, rng)
    for _ in range(400):
        a = rng.uniform(0, 2 * math.pi)
        rr = rng.uniform(96, 215)
        p = F.loc(math.sin(a) * rr, math.cos(a) * rr)
        A = TPL.rect(p, 0, 4.5, 4.5)
        if P.free_rect(A, 1.0, ring=False) and street_clear(A, 5.0) and np.linalg.norm(TPL.flat(p) - TPL.flat(F.c)) < SAFE_R - 6:
            node = ["Blossom", "Blossom", "OakB", "Washing", "FlowerBed", "Hedge", "Blossom"][int(rng.integers(7))]
            kind = "nature" if node in ("Blossom", "OakB") else "prop"
            P.put(node, p, rng.uniform(0, 360), rng.uniform(0.85, 1.1), 4.5, kind)
        if sum(1 for it in P.items if it["k"] == "nature") >= 14:
            break
    P.lane_lamps(spacing=52.0)
    P.safe_ring(SAFE_R, pole_top=29.4)
    back = P.lanes.pop("back")
    P.lanes_ground(start=64.0)
    P.put("LaneBack", F.c + back * 64.0, TPL.yaw_dir(back), 1.0, None, "ground")
    P.put("Streets", F.c, 0.0, 1.0, None, "ground")
    P.put("Plaza", F.c, 0, 1.0, kind="ground")
    with open(os.path.join(OUT, "streets.json"), "w") as fh:
        json.dump(dict(centre=F.c.tolist(), paths=[[(np.asarray(p) - F.c).tolist() for p in pl] for pl in streets]), fh)
    P.write(OUT, os.path.join(GAME, "src", "server", "World", "SaucertonPlan.luau"), TOWN)


if __name__ == "__main__":
    main()
