#!/usr/bin/env python3
"""Rock Tycoon economy model (game-designer). Run: python3 games/005-rock-tycoon/design/economy.py [--pads]

Simulates a reasonable first-run player (greedy: buys the cheapest visible pad it can afford, mines the best area it
can, carries balls to the Drop Point) and prints the checkpoint times. It also proves, stage by stage, that the next
area is affordable from that stage's rocks ALONE at the multipliers owned when the stage starts (no softlock).
Every number here is mirrored in design/gdd.md (balance table, button table) and goes into src/shared/Config.luau.
Expected board numbers (hits per row, bin means) are estimates: QA re-measures them on the real drop sim and tunes.
"""
import sys

# ---------------------------------------------------------------- rocks and areas
# tier: (name, base $ per ball, hits to break one rock with a tier-matched pick, pick tier needed)
ROCK = {
    "stone": ("Stone", 4, 3, 1),
    "iron": ("Iron", 40, 4, 2),
    "gold": ("Gold", 600, 5, 3),
    "crystal": ("Crystal", 6_000, 6, 4),
    "magma": ("Magma", 120_000, 7, 5),
    "diamond": ("Diamond", 2_500_000, 8, 6),
}
# area: (name, studs from the tank to the area's centre, [(rock, veins, rocks per vein)])
AREAS = [
    ("Home Edge", 35, [("stone", 15, 3)]),
    ("Quarry Ledge", 120, [("stone", 6, 3), ("iron", 24, 5)]),
    ("Crystal Cave", 220, [("gold", 18, 6), ("crystal", 14, 6)]),
    ("Magma Vent", 330, [("magma", 30, 8)]),
    ("Diamond Depths", 450, [("diamond", 30, 10)]),
]
# elemental producers (at the core): name -> (balls per second, base $ per ball)
ELEM = {
    "water": ("Water Well", 0.5, 4e7),
    "fire": ("Fire Pit", 0.5, 4e8),
    "storm": ("Storm Coil", 0.5, 4e9),
    "void": ("Void Rift", 0.5, 4e10),
}
BIN_MEAN = [1.5, 2.0, 2.8, 4.0, 5.5, 7.5, 10.0]  # mean bin value by split level (3, 5, 7, 9, 11, 13, 15 bins)
BINS = {
    3: [1, 2, 1],
    5: [1, 2, 4, 2, 1],
    7: [1, 2, 3, 8, 3, 2, 1],
    9: [1, 2, 3, 5, 15, 5, 3, 2, 1],
    11: [1, 2, 3, 4, 8, 25, 8, 4, 3, 2, 1],
    13: [1, 2, 3, 4, 6, 12, 50, 12, 6, 4, 3, 2, 1],
    15: [1, 2, 3, 4, 5, 8, 20, 100, 20, 8, 5, 4, 3, 2, 1],
}
HITS_PER_ROW = 0.8
SWING = 0.45  # s per pickaxe swing at base
DROP_TIME = 9.0  # s: platform -> Drop Point, pour, watch the fall (credit at the slam)
DEPOSIT_TIME = 2.0
PAD_TIME = 2.0  # walk onto a pad

# ---------------------------------------------------------------- pads (stage, chain, id, name, cost, effect)
# chain order = the order pads appear in; the area gate appears after every other pad of its stage is bought.
P = []


def pad(stage, chain, pid, name, cost, **eff):
    P.append(dict(stage=stage, chain=chain, id=pid, name=name, cost=cost, eff=eff))


RATIO = 1.4  # stage rocks at stage-start multipliers must pay 1.4x the stage's pads (the no-softlock margin)
STEP = 1.28  # price ratio between consecutive pads of a stage


# Stage 0: the opening (paid by the 3 starter balls, guaranteed >= $36)
pad(0, "gear", "pick1", "Wooden Pickaxe", 5, pick=1)
pad(0, "factory", "tank", "Rock Tank", 10, tank=10)
pad(0, "factory", "furnace", "Furnace + Conveyor", 15, smelt=3.0)
# Stage 1: Home Edge (stone)
pad(1, "factory", "gate1", "Rinse Gate x1.5", 15, gate=1.5)
pad(1, "gear", "pack5", "Backpack (5)", 20, pack=5)
pad(1, "board", "row4", "Peg Row 4", 25, rows=4)
pad(1, "board", "pegv1", "Peg Value +", 30, pegrate=0.2)
pad(1, "factory", "smelt2", "Furnace Fan", 35, smelt=2.0)
pad(1, "board", "split5", "Bin Split (5 bins)", 45, binlv=1)
pad(1, "board", "row5", "Peg Row 5", 55, rows=5)
pad(1, "factory", "gate2", "Polish Gate x2", 70, gate=2)
pad(1, "gear", "pick2", "Iron Pickaxe", 40, pick=2, swing=0.45)
pad(1, "area", "area1", "Quarry Ledge (bridge)", 60, area=1)
# Stage 2: Quarry Ledge (iron)
pad(2, "gear", "pack10", "Backpack (10)", 120, pack=10)
pad(2, "board", "row6", "Peg Row 6", 180, rows=6)
pad(2, "factory", "tank25", "Bigger Tank (25)", 250, tank=25)
pad(2, "board", "bumpers", "Bumpers", 350, pts=0.3)
pad(2, "factory", "gate3", "Heat Gate x2", 500, gate=2)
pad(2, "gear", "boots1", "Trail Boots (19)", 600, walk=19)
pad(2, "board", "row7", "Peg Row 7", 800, rows=7)
pad(2, "board", "split7", "Bin Split (7 bins)", 1_100, binlv=2)
pad(2, "factory", "smelt3", "Bellows (1.5 s)", 1_500, smelt=1.5)
pad(2, "board", "pegv2", "Peg Value ++", 2_000, pegrate=0.35)
pad(2, "board", "row8", "Peg Row 8", 2_600, rows=8)
pad(2, "board", "boost1", "Bin Boost x2", 3_400, binboost=2)
pad(2, "factory", "gate4", "Shine Gate x2", 4_500, gate=2)
pad(2, "gear", "pack20", "Backpack (20)", 5_500, pack=20)
pad(2, "gear", "pick3", "Golden Pickaxe", 7_000, pick=3, swing=0.4)
pad(2, "area", "area2", "Crystal Cave (tunnel)", 9_000, area=2)
# Stage 3: Crystal Cave (gold, crystal)
pad(3, "board", "row9", "Peg Row 9", 14_000, rows=9)
pad(3, "factory", "tank60", "Bigger Tank (60)", 20_000, tank=60)
pad(3, "board", "goldpegs", "Gold Pegs", 30_000, pts=0.6)
pad(3, "factory", "gate5", "Crystal Gate x3", 45_000, gate=3)
pad(3, "board", "split9", "Bin Split (9 bins)", 65_000, binlv=3)
pad(3, "gear", "pick4", "Crystal Pickaxe", 90_000, pick=4, swing=0.38)
pad(3, "factory", "mold2", "Twin Mold (2 balls/rock)", 130_000, mold=2)
pad(3, "board", "row10", "Peg Row 10", 180_000, rows=10)
pad(3, "gear", "boots2", "Cave Boots (22)", 250_000, walk=22)
pad(3, "board", "pegv3", "Peg Value +++", 350_000, pegrate=0.6)
pad(3, "board", "spinners", "Spinners", 500_000, pts=0.15)
pad(3, "factory", "smelt4", "Blast Furnace (1 s)", 700_000, smelt=1.0)
pad(3, "board", "row11", "Peg Row 11", 1_000_000, rows=11)
pad(3, "board", "boost2", "Bin Boost x2", 1_400_000, binboost=4)
pad(3, "gear", "pack40", "Backpack (40)", 2_000_000, pack=40)
pad(3, "factory", "gate6", "Gem Gate x3", 2_800_000, gate=3)
pad(3, "gear", "pick5", "Magma Pickaxe", 4_000_000, pick=5, swing=0.35)
pad(3, "area", "area3", "Magma Vent (lift)", 6_000_000, area=3)
# Stage 4: Magma Vent (magma)
pad(4, "board", "row12", "Peg Row 12", 9e6, rows=12)
pad(4, "factory", "tank150", "Bigger Tank (150)", 1.3e7, tank=150)
pad(4, "board", "split11", "Bin Split (11 bins)", 2e7, binlv=4)
pad(4, "board", "pads", "Bounce Pads", 3e7, rows_bonus=1.0)
pad(4, "factory", "gate7", "Lava Gate x4", 4.5e7, gate=4)
pad(4, "board", "row13", "Peg Row 13", 7e7, rows=13)
pad(4, "gear", "boots3", "Lava Boots (25)", 1e8, walk=25)
pad(4, "board", "splitters", "Splitters", 1.5e8, ballmult=1.3)
pad(4, "factory", "smelt5", "Magma Core (0.6 s)", 2.2e8, smelt=0.6)
pad(4, "board", "pegv4", "Peg Value ++++", 3.2e8, pegrate=1.0)
pad(4, "factory", "platform", "Big Platform (500)", 4.5e8)
pad(4, "board", "row14", "Peg Row 14", 6.5e8, rows=14)
pad(4, "factory", "autobelt", "Cliff Belt (auto drop)", 1e9, autobelt=True)
pad(4, "board", "boost3", "Bin Boost x2", 1.4e9, binboost=8)
pad(4, "gear", "pack80", "Backpack (80)", 2e9, pack=80)
pad(4, "board", "split13", "Bin Split (13 bins)", 2.8e9, binlv=5)
pad(4, "gear", "pick6", "Diamond Pickaxe", 4e9, pick=6, swing=0.32)
pad(4, "area", "area4", "Diamond Depths (rail)", 6e9, area=4)
# Stage 5: Diamond Depths (diamond)
pad(5, "board", "row15", "Peg Row 15", 9e9, rows=15)
pad(5, "factory", "gate8", "Diamond Gate x5", 1.3e10, gate=5)
pad(5, "board", "portals", "Portals", 2e10, pts=0.3)
pad(5, "factory", "mold3", "Triple Mold (3 balls/rock)", 3e10, mold=3)
pad(5, "board", "row16", "Peg Row 16", 4.5e10, rows=16)
pad(5, "gear", "boots4", "Rocket Boots (28)", 6.5e10, walk=28)
pad(5, "board", "comets", "Comet Pegs", 9e10, ballmult=1.3 * 1.2)
pad(5, "board", "split15", "Bin Split (15 bins, JACKPOT)", 1.3e11, binlv=6)
pad(5, "board", "pegv5", "Peg Value +++++", 1.8e11, pegrate=1.5)
pad(5, "factory", "water", "Water Well", 2.5e11, elem="water")
pad(5, "area", "area5", "Elemental Altar", 3.2e11, area=5)
# Stage 6: Elemental (at the core; no rocks)
pad(6, "factory", "fire", "Fire Pit", 4e11, elem="fire")
pad(6, "board", "vortex", "Vortex", 5.5e11, pts=0.4)
pad(6, "factory", "storm", "Storm Coil", 7.5e11, elem="storm")
pad(6, "board", "boost4", "Bin Boost x2", 1e12, binboost=16)
pad(6, "factory", "void", "Void Rift", 1.4e12, elem="void")
pad(6, "factory", "gate9", "Prism Gate x2", 2e12, gate=2)
REBIRTH = 1e12  # the Rebirth pad needs $1T in hand (Water Well onward is optional for it)

BASE_PTS = 1.0


class St:
    def __init__(s):
        s.t = 0.0
        s.money = 0.0
        s.earned = 0.0
        s.owned = set()
        s.pick = 0
        s.swing = SWING
        s.pack = 3
        s.walk = 16.0
        s.tank_cap = 0
        s.smelt = None
        s.mold = 1
        s.gates = []
        s.rows = 3
        s.pegrate = 0.1
        s.pts = 0.0
        s.rows_bonus = 0.0
        s.ballmult = 1.0
        s.binlv = 0
        s.binboost = 1
        s.areas = 1
        s.autobelt = False
        s.elems = []
        s.rocks = {}  # (area, tier) -> rocks left
        for ai, (_, _, veins) in enumerate(AREAS):
            for tier, n, per in veins:
                s.rocks[(ai, tier)] = s.rocks.get((ai, tier), 0) + n * per
        s.tank = []  # list of tiers
        s.platform = 0.0  # $ of base value waiting (count tracked separately)
        s.balls = 0
        s.log = []
        s.net = 0

    def gate_mult(s):
        m = 1.0
        for g in s.gates:
            m *= g
        return m

    def per_ball(s):
        h = (s.rows + s.rows_bonus) * HITS_PER_ROW * (BASE_PTS + s.pts)
        return s.gate_mult() * (1 + s.pegrate * h) * BIN_MEAN[s.binlv] * s.binboost * s.ballmult


def apply(s, p):
    e = p["eff"]
    s.owned.add(p["id"])
    if "pick" in e:
        s.pick = e["pick"]
    if "swing" in e:
        s.swing = e["swing"]
    for k in ("pack", "walk", "mold", "rows", "pegrate", "binlv", "binboost", "rows_bonus", "ballmult"):
        if k in e:
            setattr(s, k, e[k])
    if "tank" in e:
        s.tank_cap = e["tank"]
    if "smelt" in e:
        s.smelt = e["smelt"]
    if "gate" in e:
        s.gates.append(e["gate"])
    if "pts" in e:
        s.pts += e["pts"]
    if "area" in e:
        s.areas = e["area"] + 1
    if "autobelt" in e:
        s.autobelt = True
    if "elem" in e:
        s.elems.append(e["elem"])


def visible(s):
    out = []
    stage_max = s.areas  # stage k pads visible once area k-1 is open (stage 0/1 from the start)
    for st in range(0, stage_max + 1):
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
            # one pad per chain at a time
            first = next(q for q in pads if q["chain"] == p["chain"] and q["id"] not in s.owned)
            if first is p:
                out.append(p)
    return out


def advance(s, dt):
    """Time passes: the furnace smelts the tank, elementals make balls (auto belt drops them)."""
    s.t += dt
    if s.smelt and s.tank:
        n = min(len(s.tank), int(dt / s.smelt) + (1 if dt > 0 else 0))
        for _ in range(n):
            tier = s.tank.pop(0)
            s.platform += ROCK[tier][1] * s.mold
            s.balls += s.mold
    for el in s.elems:
        _, rate, val = ELEM[el]
        n = rate * dt
        if s.autobelt:
            credit(s, n * val * s.per_ball())
        else:
            s.platform += n * val
            s.balls += n


def credit(s, amt):
    s.money += amt
    s.earned += amt


def drop(s):
    if s.balls <= 0:
        return
    credit(s, s.platform * s.per_ball())
    s.platform = 0.0
    s.balls = 0
    advance(s, DROP_TIME)


def best_area(s):
    best = None
    for (ai, tier), n in s.rocks.items():
        if n <= 0 or ai >= s.areas or ai > 4 or ROCK[tier][3] > s.pick:
            continue
        key = (ROCK[tier][1], -AREAS[ai][1])
        if best is None or key > best[0]:
            best = (key, ai, tier)
    return best


def trip(s):
    b = best_area(s)
    if not b:
        return False
    _, ai, tier = b
    space = s.tank_cap - len(s.tank)
    take = min(s.pack, s.rocks[(ai, tier)])
    if space <= 0:
        return False
    hits = ROCK[tier][2] * max(0.4, 1 - 0.15 * (s.pick - ROCK[tier][3]))
    veins_visited = max(1, take / 6)
    t = 2 * AREAS[ai][1] / s.walk + take * hits * s.swing + veins_visited * 2 + DEPOSIT_TIME
    s.rocks[(ai, tier)] -= take
    advance(s, t)
    s.tank.extend([tier] * take)  # extra beyond the tank space waits in the backpack (smelted next pass)
    return True


def buy_all(s):
    bought = True
    while bought:
        bought = False
        vis = sorted(visible(s), key=lambda p: p["cost"])
        for p in vis:
            if p["cost"] <= s.money:
                s.money -= p["cost"]
                apply(s, p)
                advance(s, PAD_TIME)
                s.log.append((s.t, p))
                bought = True
                break


def run(verbose=False):
    s = St()
    marks = [1e3, 1e6, 1e9, 1e12]
    hit = {}
    # opening: 3 starter balls, guaranteed $36
    advance(s, 20)
    credit(s, 36)
    s.net = 0
    while s.t < 4 * 3600:
        buy_all(s)
        for m in marks:
            if m not in hit and s.earned >= m:
                hit[m] = s.t
        if s.money >= REBIRTH and "water" in s.owned:
            hit["rebirth"] = s.t
            break
        drop(s)
        if not trip(s):
            if s.tank:
                advance(s, 5)
            elif s.elems:
                advance(s, 20)
            else:
                vis = visible(s)
                if vis and min(p["cost"] for p in vis) > s.money and s.balls == 0:
                    s.net += 1  # safety net: 3 starter stone balls
                    s.platform += 3 * ROCK["stone"][1]
                    s.balls += 3
                advance(s, 5)
    return s, hit


def budget():
    """Stage k's rocks alone, at the multipliers owned when stage k starts, must pay for every stage-k pad
    (including the next area gate and the pickaxe it needs) with 20% to spare. Prospector-free, unaimed."""
    rows = []
    s = St()
    for p in P:
        if p["stage"] == 0:
            apply(s, p)
    for k in range(1, 6):
        mult = s.per_ball() / BIN_MEAN[s.binlv] * (BIN_MEAN[s.binlv] * 0.8)  # unaimed drops: 80% of the mean
        val = sum(ROCK[t][1] * n * per for t, n, per in AREAS[k - 1][2]) * s.mold * mult
        cost = sum(p["cost"] for p in P if p["stage"] == k)
        rows.append((k, AREAS[k - 1][0], val, cost, val / cost))
        for p in P:
            if p["stage"] == k:
                apply(s, p)
    return rows


def fmt(x):
    for v, suf in ((1e12, "T"), (1e9, "B"), (1e6, "M"), (1e3, "K")):
        if abs(x) >= v:
            return f"{x / v:.3g}{suf}"
    return f"{x:.0f}"


if __name__ == "__main__":
    s, hit = run()
    print("Checkpoints (lifetime $ earned; rebirth = $1T in hand with the Water Well built):")
    for m in (1e3, 1e6, 1e9, 1e12):
        print(f"  ${fmt(m):>5}: {hit.get(m, float('nan')) / 60:6.1f} min")
    print(f"  REBIRTH: {hit.get('rebirth', float('nan')) / 60:6.1f} min   safety-net refills: {s.net}")
    print("Area unlocks:", ", ".join(f"{p['name'].split(' (')[0]} {t / 60:.1f}m" for t, p in s.log if p["chain"] == "area"))
    gaps = [b[0] - a[0] for a, b in zip(s.log, s.log[1:])]
    print(f"Pads bought: {len(s.log)} of {len(P)}; median gap {sorted(gaps)[len(gaps) // 2]:.0f} s, longest {max(gaps):.0f} s")
    print("Rocks left unmined:", {f"{AREAS[a][0]}/{t}": n for (a, t), n in s.rocks.items() if n > 0} or "none")
    print("No-softlock budget (stage rocks at stage-start multipliers, unaimed, vs every pad of the stage):")
    for k, name, val, cost, r in budget():
        print(f"  stage {k} {name:15s} rocks pay {fmt(val):>7} vs pads {fmt(cost):>7}  ratio {r:4.1f} {'OK' if r >= 1.2 else 'FAIL'}")
    if "--pads" in sys.argv:
        for t, p in s.log:
            print(f"  {t / 60:6.1f}m  s{p['stage']} {p['name']:32s} {fmt(p['cost'])}")
