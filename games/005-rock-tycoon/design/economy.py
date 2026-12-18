#!/usr/bin/env python3
"""Rock Tycoon economy model, rev 3.3 (game-designer; Goals capped, aimed bot calibrated to QA test 88). Run from the repo root:
    python3 games/005-rock-tycoon/design/economy.py            checkpoints for 3 bots, the no-softlock proof
    python3 games/005-rock-tycoon/design/economy.py --pads     + every pad with its price and the minute the model buys it
    python3 games/005-rock-tycoon/design/economy.py --table    + the button table rows (markdown, for the GDD)
    python3 games/005-rock-tycoon/design/economy.py --need     + the worst-order bot's rock need per stage (to size veins)

Bots (model-aim aims at the best lane like QA's test-88 bot, until the Cliff Belt; the rest drop UNAIMED = 0.77 of the aimed bin mean; Goals + Daily day 1 paid; no events, no passes):
  model     buys the cheapest visible pad it can afford (a reasonable first-run player)
  careless  buys a random affordable visible pad (seeded)
  worst     the M1-gate WORST-ORDER bot: it buys every non-income pad of the stage (backpack, boots, pickaxe, tank,
            furnace speed, platform, Cliff Belt) before ANY income pad (gates, rows, peg types, bins, Twin Mold,
            producers), and never aims. It is the least helpful purchase order.
Each bot mines the best rock it can reach and carry, fills the backpack, walks home, drops everything on the platform.

REV 3: PRICES ARE SET, ROCKS ARE DERIVED. The no-softlock proof (proof()) starts each stage k with every earlier pad
owned and $0, gives the worst-order bot ONLY stage k's area rocks divided by MARGIN (1.15), and no elemental income.
No Goals or Daily cash either. It must buy every pad of the stage, including the next pickaxe and the gate, with 0 safety nets. Each area's rocks
are then cut to just above that need, so the model player uses 50-70% of an area by its gate (M1 gate must-fix 1).
Board numbers (hits per row, bin means) are MEASURED (GE tests 11-13, Saved v29); 15 bins, Portal, Vortex: estimates.
"""
import math
import random
import sys

# ---------------------------------------------------------------- rocks, areas, producers
# tier: (name, base $ per ball, hits per rock with the matching pickaxe, pickaxe level needed)
ROCK = {
    "stone": ("Stone", 5, 3, 1),
    "iron": ("Iron", 25, 4, 2),
    "gold": ("Gold", 500, 5, 3),
    "crystal": ("Crystal", 3_500, 6, 4),
    "magma": ("Magma", 7_000, 7, 5),
    "diamond": ("Diamond", 60_000, 8, 6),
}
# area: (name, mean tank-to-vein walk in studs (rev 3.1: Quarry 302 and Cave 344 MEASURED on the v40 paths; Magma and
# Diamond = GDD walk + ~20% path overhead), [(rock, veins, rocks per vein)]). REV 3: fewer rocks per vein, same vein counts where built.
AREAS = [
    ("The Edge", 70, [("stone", 15, 3)]),
    ("Quarry Ledge", 302, [("stone", 8, 3), ("iron", 32, 12)]),
    ("Crystal Cave", 344, [("gold", 14, 12), ("crystal", 14, 16)]),
    ("Magma Vent", 455, [("magma", 24, 37)]),
    ("Diamond Core", 575, [("diamond", 20, 44)]),
]
# elemental producers at the core: id -> (name, balls per second, base $ per ball)
ELEM = {
    "water": ("Water Well", 0.5, 2e5),
    "fire": ("Fire Brazier", 0.5, 1e6),
    "lightning": ("Lightning Coil", 0.5, 5e6),
    "void": ("Void Rift", 0.5, 2.5e7),
}
# bins by split level (always the same 120-stud row at the bottom of the cliff, y 0)
BIN_MEAN = [2.0, 2.64, 3.62, 6.03, 7.37, 12.0, 21.2]  # aimed mean per split level: MEASURED (GE tests 12, Saved v29)
# 15 bins (rev 3.2): the x100 cup MEASURED at ~6% of unaimed balls (8% aimed; v44). Unaimed = 0.94 x ~11 (bins) + 0.06
# x 100 = ~16.3 = 21.2 x 0.77. Stage-6 aim pays only ~1.14x (portals and the vortex centre unaimed balls); accepted.
CUP_RATE = 0.06  # unaimed balls caught by the cup at 15 bins (counts toward the Jackpots goal)
# GOALS (Kit Milestones; Config.Goals, v44): each step pays max(GOAL_MIN, k x the average of your last 10 drops)
GOAL_MIN = 10  # rev 3.2 (was 50: the $50 floor paid most of stage 1 and skipped the Edge)
GOALS = {
    "pads": ([5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 81], 0.5),  # rev 3.2 k (v44 values: 0.75 / 1 / 1 / 2.5 / 1.25 / 5)
    "rocks": ([25, 100, 250, 500, 1000, 2500, 5000], 0.5),
    "drops": ([10, 25, 50, 100, 250, 500, 1000], 0.5),
    "areas": ([2, 3, 4, 5, 6], 2.5),
    "bestdrop": ([100 * 10 ** i for i in range(13)], 1.0),
    "jackpots": ([1, 5, 25], 5.0),
}
# DAILY (Kit Daily; Config.Daily rev 3.2): streak day d pays max(base_d, avg x base_d / 25), base 10/20/30/50/75/100/250
# (v44: 100..2500 / 250: day 1's $100 at the first join was half of stage 1); 3 quests pay max(10, 1 x avg) when done (modelled as the pool's first three: rocks 150, drops 25, pads 15).
DAILY_STREAK = (10, 25)
DAILY_QUESTS = {"rocks": 150, "drops": 25, "pads": 15}
DAILY_Q_MIN, DAILY_SCALE = 10, 1.0
# 15 bins: estimate 20 with the drifting x100 cup (rev 2); the engineer re-measures in M2.
UNAIMED = 0.77  # measured 0.69-0.85
AIM6 = 1.14  # stage 6 (15 bins + portals + vortex): aimed / unaimed MEASURED 1.14 (floor 1.1 accepted)
GOAL_CAP = 0.02  # rev 3.3: a Goal / Daily reward is at most 2% of the cheapest visible pad (v46 paid $487B of Goals)
HITS_PER_ROW = 1.0  # measured ~1.0 pegs only (1.06-1.19 with elements)
SWING = 0.45  # s per swing (Wooden Pickaxe)
DROP_TIME = 12.0  # s: platform -> ledge (34 studs), pour, most of the fall (12-14 s p95 on the full board)
DEPOSIT_TIME = 2.0
PAD_TIME = 2.0
VEIN_WALK = 3.0  # s between veins inside an area (rev 3: fewer rocks per vein, so more vein-to-vein walking)
MARGIN = 1.15  # the worst-order bot must finish each stage on (stage rocks / MARGIN)
REBIRTH = 1e12
NON_INCOME = {"pack", "walk", "pick", "tank", "smelt", "platform", "autobelt"}  # effect keys of non-income pads

# ---------------------------------------------------------------- pads (order = the order they appear per chain)
# chains: gear (tool rack), factory (tank / furnace / platform), belt (gates beside the conveyor), board (pegs, by
# the ledge), bins (by the ledge), area (the trailhead gate; appears once every other pad of its stage is bought).
P = []


def pad(stage, chain, pid, name, cost, **eff):
    P.append(dict(stage=stage, chain=chain, id=pid, name=name, cost=float(cost), eff=eff))


pad(0, "gear", "pick1", "Wooden Pickaxe", 5, pick=1)
pad(0, "factory", "tank", "Rock Tank", 8, tank=10)
pad(0, "factory", "furnace", "Furnace + Conveyor", 12, smelt=3.0)
# Stage 1: The Edge (stone). Hand-priced: a smooth $12 -> $40 climb.
pad(1, "belt", "gate1", "Rinse Gate x1.5", 12, gate=1.5)
pad(1, "gear", "pack5", "Backpack 5", 14, pack=5)
pad(1, "board", "row4", "Peg Row 4", 16, rows=4)
pad(1, "board", "pegv1", "Peg Value 2", 18, pegrate=0.2)
pad(1, "factory", "smelt2", "Furnace Fan", 20, smelt=2.0)
pad(1, "bins", "split5", "Bin Split 5", 22, binlv=1)
pad(1, "board", "row5", "Peg Row 5", 25, rows=5)
pad(1, "belt", "gate2", "Polish Gate x1.5", 28, gate=1.5)
pad(1, "gear", "pick2", "Stone Pickaxe", 32, pick=2, swing=0.42)
pad(1, "area", "area1", "Rope Bridge: Quarry Ledge", 40, area=1)
# Stage 2: Quarry Ledge (iron). Rev 3.3: non-income pads (trek gear, factory) cheap, income pads and the Cave Door
# ($90K, a big build) dear: the cost sits where every order pays it at full multipliers, so the worst order needs
# only ~1.3x the rocks of the aimed model and the Quarry is used 54-68% by the Cave Door.
pad(2, "gear", "pack8", "Backpack 8", 500, pack=8)
pad(2, "board", "row6", "Peg Row 6", 1400, rows=6)
pad(2, "factory", "tank25", "Tank 25", 800, tank=25)
pad(2, "board", "bumpers", "Bumpers", 2500, mult=1.20)  # measured pay +20%
pad(2, "gear", "boots1", "Trail Boots", 1200, walk=19)
pad(2, "belt", "gate3", "Heat Gate x1.5", 4000, gate=1.5)
pad(2, "board", "row7", "Peg Row 7", 5300, rows=7)
pad(2, "factory", "smelt3", "Bellows", 2400, smelt=1.5)
pad(2, "bins", "split7", "Bin Split 7", 9000, binlv=2)
pad(2, "bins", "boost1", "Bin Boost 1", 18e3, binboost=1.25)
pad(2, "gear", "pack12", "Backpack 12", 5000, pack=12)
pad(2, "board", "row8", "Peg Row 8", 30e3, rows=8)
pad(2, "factory", "platform2", "Platform 50", 7000, platform=50)
pad(2, "gear", "pick3", "Iron Pickaxe", 10e3, pick=3, swing=0.4)
pad(2, "area", "area2", "Cave Door: Crystal Cave", 65e3, area=2)
# Stage 3: Crystal Cave (gold, crystal). Rev 3.3: entry pads from $130K; trek gear and pickaxes ~40% cheaper, the
# Basalt Bridge $30M (same idea as the Cave Door).
pad(3, "board", "row9", "Peg Row 9", 150e3, rows=9)
pad(3, "factory", "tank60", "Tank 60", 130e3, tank=60)
pad(3, "gear", "pack18", "Backpack 18", 180e3, pack=18)
pad(3, "board", "goldpegs", "Gold Pegs", 450e3, mult=1.37)  # measured +37%
pad(3, "gear", "pick4", "Gold Pickaxe", 400e3, pick=4, swing=0.38)
pad(3, "bins", "split9", "Bin Split 9", 1.0e6, binlv=3)
pad(3, "bins", "boost2", "Bin Boost 2", 1.5e6, binboost=1.5)
pad(3, "gear", "boots2", "Cave Boots", 1.2e6, walk=22)
pad(3, "board", "row10", "Peg Row 10", 2.6e6, rows=10)
pad(3, "factory", "smelt4", "Blast Furnace", 2.0e6, smelt=1.0)
pad(3, "gear", "pack25", "Backpack 25", 2.6e6, pack=25)
pad(3, "factory", "mold2", "Twin Mold", 5.6e6, mold=2)
pad(3, "board", "row11", "Peg Row 11", 7.3e6, rows=11)
pad(3, "gear", "pick5", "Crystal Pickaxe", 5.7e6, pick=5, swing=0.35)
pad(3, "area", "area3", "Basalt Bridge: Magma Vent", 30e6, area=3)
# Stage 4: Magma Vent (magma). Rev 3 prices (the stage restarts below the $30M bridge, like every new area).
pad(4, "board", "row12", "Peg Row 12", 14e6, rows=12)
pad(4, "factory", "tank150", "Tank 150", 17e6, tank=150)
pad(4, "gear", "pack35", "Backpack 35", 20e6, pack=35)
pad(4, "board", "spinners", "Spinners", 24e6, mult=1.10)  # measured +10%
pad(4, "belt", "gate4", "Lava Gate x1.5", 28e6, gate=1.5)
pad(4, "gear", "boots3", "Lava Boots", 33e6, walk=25)
pad(4, "board", "row13", "Peg Row 13", 40e6, rows=13)
pad(4, "factory", "smelt5", "Magma Core", 48e6, smelt=0.6)
pad(4, "bins", "split11", "Bin Split 11", 57e6, binlv=4)
pad(4, "bins", "boost3", "Bin Boost 3", 68e6, binboost=1.75)
pad(4, "factory", "platform3", "Platform 200", 84e6, platform=200)
pad(4, "board", "bounce", "Bounce Pads", 110e6, rows_bonus=1.0)
pad(4, "factory", "autobelt", "Cliff Belt (auto drop)", 140e6, autobelt=True)
pad(4, "gear", "pack50", "Backpack 50", 180e6, pack=50)
pad(4, "board", "row14", "Peg Row 14", 240e6, rows=14)
pad(4, "gear", "pick6", "Diamond Pickaxe", 310e6, pick=6, swing=0.32)
pad(4, "area", "area4", "Spiral Ramp: Diamond Core", 400e6, area=4)
# Stage 5: Diamond Core (diamond). Rev 3.3: x1.5 (slows the run to ~120 min aimed; Diamond +22% to keep the proof).
pad(5, "board", "row15", "Peg Row 15", 1.5e9, rows=15)
pad(5, "gear", "pack70", "Backpack 70", 1.9e9, pack=70)
pad(5, "board", "splitters", "Splitters", 2.5e9, mult=1.54)  # measured x1.54
pad(5, "gear", "boots4", "Rocket Boots", 3.3e9, walk=28)
pad(5, "belt", "gate5", "Diamond Gate x2", 4.3e9, gate=2)
pad(5, "board", "row16", "Peg Row 16", 5.7e9, rows=16)
pad(5, "bins", "split13", "Bin Split 13", 7.3e9, binlv=5)
pad(5, "bins", "boost4", "Bin Boost 4", 9.6e9, binboost=2.0)
pad(5, "factory", "water", "Water Well", 12e9, elem="water")
pad(5, "area", "area5", "Elemental Altar", 16e9, area=5)
# Stage 6: Elemental (at the core; no rocks, the producers never run dry). Hand-priced, rev 3.3: $40B-$1T,
# every pad at most the Rebirth cost (a pad never costs more than rebirthing).
pad(6, "board", "portals", "Gold Portals", 40e9, mult=1.25)  # rev 2: Gold Portal x1.5 + centre-lane exit (estimate)
pad(6, "factory", "fire", "Fire Brazier", 70e9, elem="fire")
pad(6, "belt", "gate6", "Ember Gate x2", 120e9, gate=2)
pad(6, "bins", "split15", "Bin Split 15 (JACKPOT)", 200e9, binlv=6)
pad(6, "factory", "lightning", "Lightning Coil", 320e9, elem="lightning")
pad(6, "board", "comets", "Comet Pegs", 450e9, mult=1.22)  # measured x1.22
pad(6, "belt", "gate7", "Storm Gate x2", 600e9, gate=2)
pad(6, "factory", "void", "Void Rift", 750e9, elem="void")
pad(6, "bins", "boost5", "Bin Boost 5", 850e9, binboost=3.0)
pad(6, "board", "vortex", "Vortex", 950e9, mult=1.2)  # rev 2: held ball x2 + centre drop (estimate)
pad(6, "belt", "gate8", "Prism Gate x2.5", 1.0e12, gate=2.5)

BASE_PTS = 1.0


def income(p):
    return not (set(p["eff"]) & NON_INCOME)


class St:
    def __init__(s, areas=AREAS):
        s.t = 0.0
        s.money = 0.0
        s.earned = 0.0
        s.owned = set()
        s.pick, s.swing, s.pack, s.walk = 0, SWING, 3, 16.0
        s.tank_cap, s.smelt, s.mold = 0, None, 1
        s.gates = []
        s.rows, s.pegrate, s.pts, s.rows_bonus, s.ballmult = 3, 0.1, 0.0, 0.0, 1.0
        s.binlv, s.binboost = 0, 1
        s.areas, s.autobelt, s.elems = 1, False, []
        s.noelem = False
        s.noreward = False  # proof: no Goals / Daily cash
        s.aim = False  # the bot aims at the best lane (QA's model bot does; the Cliff Belt chute never aims)
        s.hist, s.stat, s.goal_i, s.quests_done = [], dict(pads=0, rocks=0, drops=0, areas=1, bestdrop=0, jackpots=0), {}, set()
        s.reward = 0.0  # Goals + Daily cash paid
        s.only = None  # proof: mine only this area
        s.rocks = {}
        for ai, (_, _, veins) in enumerate(areas):
            for tier, n, per in veins:
                s.rocks[(ai, tier)] = s.rocks.get((ai, tier), 0) + n * per
        s.tank, s.carry = [], []
        s.platform, s.balls = 0.0, 0.0
        s.log, s.net = [], 0
        s.mined = {}
        s.mined_at = {}  # area index -> rocks mined from area k-1 when gate k was bought

    def per_ball(s, aim=1.0):
        g = 1.0
        for x in s.gates:
            g *= x
        h = (s.rows + s.rows_bonus) * HITS_PER_ROW * (BASE_PTS + s.pts)
        return g * (1 + s.pegrate * h) * BIN_MEAN[s.binlv] * aim * s.binboost * s.ballmult


def apply(s, p):
    e = p["eff"]
    s.owned.add(p["id"])
    for k in ("pick", "swing", "pack", "walk", "mold", "rows", "pegrate", "binlv", "binboost", "rows_bonus", "ballmult"):
        if k in e:
            setattr(s, k, e[k])
    if "tank" in e:
        s.tank_cap = e["tank"]
    if "smelt" in e:
        s.smelt = e["smelt"]
    if "gate" in e:
        s.gates.append(e["gate"])
    if "mult" in e:
        s.ballmult *= e["mult"]
    if "area" in e:
        s.areas = e["area"] + 1
    if e.get("autobelt"):
        s.autobelt = True
    if "elem" in e:
        s.elems.append(e["elem"])


def visible(s):
    out = []
    for st in range(0, s.areas + 1):
        pads = [p for p in P if p["stage"] == st]
        if st >= 1 and any(q["stage"] == st - 1 and q["id"] not in s.owned for q in P):
            break
        for p in pads:
            if p["id"] in s.owned:
                continue
            if p["chain"] == "area":
                if all(q["id"] in s.owned for q in pads if q["chain"] != "area"):
                    out.append(p)
                continue
            first = next(q for q in pads if q["chain"] == p["chain"] and q["id"] not in s.owned)
            if first is p:
                out.append(p)
    return out


def credit(s, amt):
    s.money += amt
    s.earned += amt


def advance(s, dt):
    s.t += dt
    if s.smelt:
        while s.carry and len(s.tank) < s.tank_cap:
            s.tank.append(s.carry.pop())
        n = min(len(s.tank), int(dt / s.smelt))
        for _ in range(n):
            tier = s.tank.pop(0)
            s.platform += ROCK[tier][1] * s.mold
            s.balls += s.mold
    if s.noelem:
        return
    for el in s.elems:
        _, rate, val = ELEM[el]
        n = rate * dt
        if s.autobelt:
            credit(s, n * val * s.per_ball(UNAIMED))
        else:
            s.platform += n * val
            s.balls += n


def avg(s):
    return sum(s.hist) / len(s.hist) if s.hist else 0.0


def goal_pay(s, base):
    if GOAL_CAP is None:
        return base
    vis = visible(s)
    cheapest = min((p["cost"] for p in vis), default=REBIRTH)
    return min(base, GOAL_CAP * cheapest)


def rewards(s):
    """Pay every Goals step and Daily quest that is now complete (Kit Milestones / Daily: paid at once)."""
    if s.noreward:
        return
    for track, (steps, k) in GOALS.items():
        i = s.goal_i.get(track, 0)
        while i < len(steps) and s.stat[track] >= steps[i]:
            amt = max(GOAL_MIN, goal_pay(s, k * avg(s)))
            credit(s, amt)
            s.reward += amt
            i += 1
        s.goal_i[track] = i
    for q, target in DAILY_QUESTS.items():
        if q not in s.quests_done and s.stat[q] >= target:
            s.quests_done.add(q)
            amt = max(DAILY_Q_MIN, goal_pay(s, DAILY_SCALE * avg(s)))
            credit(s, amt)
            s.reward += amt


def drop(s):
    if s.balls < 1:
        return
    aim = UNAIMED
    if s.aim and not s.autobelt:
        aim = 1.0 if s.binlv < 6 else UNAIMED * AIM6
    pay = s.platform * s.per_ball(aim)
    credit(s, pay)
    s.hist = (s.hist + [pay])[-10:]
    s.stat["drops"] += 1
    s.stat["bestdrop"] = max(s.stat["bestdrop"], pay)
    if s.binlv == 6:
        s.stat["jackpots"] += CUP_RATE * s.balls
    s.platform, s.balls = 0.0, 0.0
    rewards(s)
    advance(s, DROP_TIME)


def best_area(s):
    best = None
    for (ai, tier), n in s.rocks.items():
        if n <= 0 or ai >= s.areas or ai > 4 or ROCK[tier][3] > s.pick:
            continue
        if s.only is not None and ai != s.only:
            continue
        key = (ROCK[tier][1], -AREAS[ai][1])
        if best is None or key > best[0]:
            best = (key, ai, tier)
    return best


def trip(s):
    b = best_area(s)
    if not b or s.carry:
        return False
    _, ai, tier = b
    take = min(s.pack, s.rocks[(ai, tier)])
    hits = ROCK[tier][2] * max(0.4, 1 - 0.15 * (s.pick - ROCK[tier][3]))
    per_vein = next(per for t, n, per in AREAS[ai][2] if t == tier)
    t = 2 * AREAS[ai][1] / s.walk + take * hits * s.swing + (take / per_vein) * VEIN_WALK + DEPOSIT_TIME
    s.rocks[(ai, tier)] -= take
    s.mined[ai] = s.mined.get(ai, 0) + take
    s.stat["rocks"] += take
    s.carry.extend([tier] * take)
    advance(s, t)
    return True


def choose(s, policy, rng):
    vis = visible(s)
    if policy == "worst":
        # every non-income pad of the current stage first (wait for it), then the cheapest income pad, then the gate
        cur = min((p["stage"] for p in vis), default=None)
        if cur is not None:
            todo = [p for p in P if p["stage"] == cur and p["id"] not in s.owned and not income(p)]
            if todo:
                vis = [p for p in vis if not income(p)]
    can = [p for p in vis if p["cost"] <= s.money]
    if not can:
        return None
    if policy == "careless":
        return rng.choice(can)
    return min(can, key=lambda p: p["cost"])


def buy_all(s, policy, rng):
    while True:
        p = choose(s, policy, rng)
        if p is None:
            return
        s.money -= p["cost"]
        apply(s, p)
        advance(s, PAD_TIME)
        p.setdefault("earned", {})[policy] = s.earned
        if p["chain"] == "area":
            s.mined_at[p["eff"]["area"]] = s.mined.get(p["eff"]["area"] - 1, 0)
        s.log.append((s.t, p))
        s.stat["pads"] += 1
        if p["chain"] == "area":
            s.stat["areas"] = p["eff"]["area"] + 1
        rewards(s)


def stuck(s):
    """The safety net's condition (GDD §6.3): nothing carried, smelting or on the platform, nothing mineable, no
    producer, no visible pad affordable."""
    if s.carry or s.tank or s.balls >= 1 or (s.elems and not s.noelem) or best_area(s):
        return False
    vis = visible(s)
    return bool(vis) and min(p["cost"] for p in vis) > s.money


def run(policy="model", seed=1, start=None, stop_stage=None, limit=5 * 3600, aim=False):
    """Play one first run. start/stop_stage: the proof's single-stage mode."""
    rng = random.Random(seed)
    s = start or St()
    s.aim = aim
    hit = {}
    if start is None:
        advance(s, 25)  # spawn, pick up the 3 starter balls, walk to the Drop Point
        credit(s, 30)  # the tutorial drop is guaranteed >= $30 (the server picks the seed)
        s.hist, s.stat["drops"], s.stat["bestdrop"] = [30], 1, 30
        if not s.noreward:
            credit(s, DAILY_STREAK[0])  # Daily streak day 1 at the first join (avg is ~0 then)
            s.reward += DAILY_STREAK[0]
    while s.t < limit:
        buy_all(s, policy, rng)
        for m in (1e3, 1e6, 1e9, 1e12):
            if m not in hit and s.earned >= m:
                hit[m] = s.t
        if stop_stage is not None and all(p["id"] in s.owned for p in P if p["stage"] == stop_stage):
            hit["done"] = s.t
            break
        if s.money >= REBIRTH and "area5" in s.owned:
            hit["rebirth"] = s.t
            break
        drop(s)
        if not trip(s):
            if s.tank or s.carry:
                advance(s, 5)
            elif s.elems and not s.noelem:
                advance(s, 20)
            elif stuck(s):
                s.net += 1  # last-resort safety net: 3 starter balls
                if stop_stage is not None:
                    break  # the proof fails: the bot ran dry
                s.platform += 3 * 10
                s.balls += 3
                advance(s, 60)
            else:
                advance(s, 5)
    return s, hit


def proof(margin=MARGIN):
    """Stage k: every earlier pad owned, $0, only area k's rocks / margin, no elementals, the worst-order bot."""
    rows = []
    for k in range(1, 6):
        s = St()
        for p in P:
            if p["stage"] < k:
                apply(s, p)
        s.areas = k
        s.only, s.noelem, s.noreward = k - 1, True, True
        total = sum(n * per for _, n, per in AREAS[k - 1][2])
        for (ai, tier) in list(s.rocks):
            if ai != k - 1:
                s.rocks[(ai, tier)] = 0
            else:
                s.rocks[(ai, tier)] = math.floor(s.rocks[(ai, tier)] / margin)
        r, hit = run("worst", start=s, stop_stage=k, limit=4 * 3600)
        rows.append((k, AREAS[k - 1][0], "done" in hit, r.mined.get(k - 1, 0), total, r.net, hit.get("done", r.t)))
    return rows


def stage_ok(k, counts):
    """True if the worst-order bot finishes stage k with exactly these rocks {tier: n} in area k (no margin)."""
    s = St()
    for p in P:
        if p["stage"] < k:
            apply(s, p)
    s.areas = k
    s.only, s.noelem, s.noreward = k - 1, True, True
    for key in list(s.rocks):
        s.rocks[key] = counts.get(key[1], 0) if key[0] == k - 1 else 0
    r, hit = run("worst", start=s, stop_stage=k, limit=6 * 3600)
    return "done" in hit and r.net == 0


def need():
    """The fewest rocks (the area's tier mix, scaled) with which the worst-order bot still finishes each stage."""
    out = []
    for k in range(1, 6):
        base = {t: n * per for t, n, per in AREAS[k - 1][2]}
        tot = sum(base.values())
        lo, hi = 0.0, 1.0
        while not stage_ok(k, {t: math.floor(v * hi) for t, v in base.items()}):
            lo, hi = hi, hi * 2
        for _ in range(20):
            mid = (lo + hi) / 2
            if stage_ok(k, {t: math.floor(v * mid) for t, v in base.items()}):
                hi = mid
            else:
                lo = mid
        out.append((k, AREAS[k - 1][0], math.ceil(tot * hi), {t: math.ceil(v * hi) for t, v in base.items()}))
    return out


def fmt(x):
    for v, suf in ((1e12, "T"), (1e9, "B"), (1e6, "M"), (1e3, "K")):
        if abs(x) >= v:
            return f"{x / v:.3g}{suf}"
    return f"{x:.0f}"


def summary(name, s, hit):
    unl = {p["eff"]["area"]: t for t, p in s.log if p["chain"] == "area"}
    m = lambda k: f"{hit[k] / 60:5.1f}" if k in hit else "  n/a"  # noqa: E731
    print(f"  {name:9s} $1K {m(1e3)}  $1M {m(1e6)}  $1B {m(1e9)}  $1T {m(1e12)}  REBIRTH {m('rebirth')} min   nets {s.net}"
          f"   areas {' '.join(f'{unl[a] / 60:.0f}' for a in sorted(unl))} min")


if __name__ == "__main__":
    print("Checkpoints (lifetime $ earned; REBIRTH = $1T in hand; area unlock minutes Quarry, Cave, Magma, Diamond, Altar):")
    runs = {}
    for name, pol, seeds, aim in (("model-aim", "model", [1], True), ("model", "model", [1], False),
                                  ("careless", "careless", [1, 2, 3, 4, 5], False), ("worst", "worst", [1], False)):
        for seed in seeds:
            s, hit = run(pol, seed, aim=aim)
            summary(name if len(seeds) == 1 else f"{name}{seed}", s, hit)
            if seed == 1:
                print(f"            Goals + Daily paid ${fmt(s.reward)} ({100 * s.reward / REBIRTH:.1f}% of $1T)")
            runs.setdefault(name, (s, hit))
    s, hit = runs["model"]
    gaps = [b[0] - a[0] for a, b in zip(s.log, s.log[1:])]
    print(f"Model: pads {len(s.log)}/{len(P)}, median gap {sorted(gaps)[len(gaps) // 2]:.0f} s, longest {max(gaps):.0f} s")
    print("Model lifetime at each unlock:", ", ".join(f"{p['name'].split(': ')[-1]} ${fmt(p['earned']['model'])}" for t, p in s.log if p["chain"] == "area"))
    for name in ("model-aim", "model", "worst"):
        r = runs[name][0]
        print(f"{name:5s}: rocks of area k mined by gate k+1:", ", ".join(
            f"{AREAS[a][0].split()[-1]} {r.mined_at.get(a + 1, r.mined.get(a, 0))}/{sum(n * p for _, n, p in AREAS[a][2])}"
            f" ({100 * r.mined_at.get(a + 1, r.mined.get(a, 0)) / sum(n * p for _, n, p in AREAS[a][2]):.0f}%)" for a in range(5)))
    print(f"No-softlock proof: worst-order bot, a stage's rocks / {MARGIN} alone, $0 start, no elementals, unaimed:")
    for k, name, ok, used, total, nets, t in proof():
        print(f"  stage {k} {name:13s} {'OK  ' if ok and nets == 0 else 'FAIL'} used {used} of {math.floor(total / MARGIN)}"
              f" (area {total}), {t / 60:.0f} min")
    if "--need" in sys.argv:
        for k, name, used, by in need():
            print(f"  need stage {k} {name:13s} {used} rocks {by}  -> x{MARGIN} = {math.ceil(used * MARGIN)}")
    if "--pads" in sys.argv:
        for t, p in s.log:
            print(f"  {t / 60:6.1f}m  s{p['stage']} {p['name']:30s} {fmt(p['cost'])}")
    if "--table" in sys.argv:
        for i, p in enumerate(P, 1):
            print(f"| {i} | {p['stage']} | {p['chain']} | {p['name']} | {fmt(p['cost'])} |")
