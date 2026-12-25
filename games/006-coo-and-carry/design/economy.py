#!/usr/bin/env python3
"""Coo & Carry economy bot (game-designer, Phase 2). Mirrors design/gdd.md sections 3-12 (the tunables in section 18).

Run: python3 games/006-coo-and-carry/design/economy.py [--seeds N]
Prints:
  A. earnings per minute per Satchel tier (trader, Wings I, low sky, solo + 3 NPC Postbirds) -> each tier must beat the last
  A2. letters-first and mixed vs trader per tier
  B. low sky vs high sky at three dodge skills -> the low sky must pay (>= 85 % of high at average skill)
  C. trader vs letters-first vs mixed, full progression, solo -> within 20 %
  D. pacing: minutes to each upgrade (median over seeds)
  E. a busy server (8 players) -> per-player earnings stay positive, markets don't flatline
Everything is expected-value flight math on the real map distances; no Roblox physics.
"""
import argparse
import math
import random
import statistics

# ---------------------------------------------------------------- map (gdd section 3)
TOWNS = {  # name: (x, z, makes, wants, safe roof radius)   (+Z = south; art-director layout, style.md)
    "Crumbsby": (0, 850, "Crusts", ("Seeds", "Cheese"), 220),
    "Millwhistle": (-1000, 250, "Seeds", ("Crusts", "Fish"), 220),
    "Gullhaven": (1000, 250, "Fish", ("Seeds", "Teacups"), 220),
    "Saucerton": (600, -850, "Teacups", ("Fish", "Cheese"), 220),
    "Rindleford": (-650, -800, "Cheese", ("Crusts", "Teacups"), 300),
}
ROOST = (320, 1050)
MAKER = {v[2]: k for k, v in TOWNS.items()}

# recipients: id, town, studs from the town centre (outliers sit outside town)
RECIPIENTS = [
    ("GrannyPip", "Crumbsby", 90), ("BakerCrumble", "Crumbsby", 60), ("PostmasterGus", "Crumbsby", 40),
    ("Barnaby", "Millwhistle", 80), ("FarmerOats", "Millwhistle", 260), ("BakerDough", "Millwhistle", 60),
    ("CaptainFlounder", "Gullhaven", 150), ("KeeperWick", "Gullhaven", 280),
    ("Bess", "Saucerton", 60), ("MadameBrew", "Saucerton", 70),
    ("MayorBrie", "Rindleford", 70), ("ShepherdFennel", "Rindleford", 240),
]

# ---------------------------------------------------------------- goods and market (gdd section 5)
GOODS = {  # buy base B at the maker, sell base V at a wanting town, weight per crate, pile max, bubble max (crates)
    "Crusts": dict(B=5, V=9, w=1, pmax=120, wmax=90),
    "Seeds": dict(B=5, V=9, w=1, pmax=120, wmax=90),
    "Fish": dict(B=6, V=10, w=1, pmax=110, wmax=80),
    "Teacups": dict(B=7, V=12, w=1, pmax=100, wmax=75),
    "Cheese": dict(B=12, V=20, w=2, pmax=60, wmax=45),
}
FAR_PREMIUM = 1.35       # the far buyer (the diagonal town, 1,400 studs) pays x1.35 base


def want_v(town, g):
    maker = MAKER[g]
    far = dist(tpos(maker), tpos(town)) > 1500
    return GOODS[g]["V"] * (FAR_PREMIUM if far else 1.0)


PILE_REFILL_S = 180      # an empty pile regrows to max in 180 s (linear)
BUBBLE_REFILL_S = 150    # an empty bubble regrows to max in 150 s
CAP_PER_MIN = 30         # one player moves a shared pile/bubble by at most 30 crates per 60 s; the rest is personal
PERSONAL_S = 60          # personal (over-cap) impact sticks to you for 60 s
FLASH_GAP = (90, 120)
FLASH_LEN = 60
FLASH_MULT = 2.0
FLASH_CAP_W = 20         # flash price applies to your first 20 weight per flash
FLASH_NOTICE = 0.6       # bots only chase 60 % of reachable flashes (real players miss some)
BIG_GAP = 480
BIG_LEN = 180
BIG_MULT = 2.0
BIG_FIRST = 1.5


def buy_mult(level, mx):
    return 1.5 - 0.7 * level / mx


def sell_mult(level, mx):
    return 0.5 + 0.7 * level / mx


# ---------------------------------------------------------------- flight (gdd section 4)
BASE_SPEED = 55          # studs/s, empty, Wings I (004 was 42 in a 600-stud arena)
FILL_SLOW = 0.35         # full satchel = x0.65
RIBBON_MULT = 2.0        # tailwind ribbon lane speed (decision 12: the high sky must clearly beat the low)
RIBBON_COVER = 0.75      # ribbons cover the middle 75 % of each route
THERMAL_SAVE = 0.0       # s: thermals are 4B (decision 19); M1 climbs on stamina only
HIGH_FACTOR = 1 / ((1 - RIBBON_COVER) + RIBBON_COVER / RIBBON_MULT)
HIGH_OVERHEAD = 2.5      # s: climb above the Cloud Line and dive back
LOW_FACTOR = 0.97        # washing lines + smoke puffs
LOW_OVERHEAD = 1.0
HIGH_SHARE = 0.75        # share of a high-sky flight outside Safe Roofs (hawk/snatch exposure)
TOWN_TIME = 4.0          # s: perch at the stall, one tap BUY, take off
CRATE_BUY_S = 0.08
CRATE_SELL_S = 0.12      # the chute pays crate by crate
BOARD_TIME = 2.0
WINDOW_TIME = 2.0        # perch on the sill; the reading never locks you
SHOP_TIME = 3.0          # s at a Post Office counter

SATCHEL = [  # capacity (weight), cost to buy this tier
    (6, 0), (10, 300), (15, 1000), (22, 2800), (32, 7500), (45, 20000)]
WINGS = [  # speed mult, cost
    (1.00, 0), (1.08, 1200), (1.16, 4000), (1.24, 11000), (1.32, 28000)]
ROOST_TIERS = [("Twig", 0), ("Nest", 800), ("Loft", 3500), ("Dovecote", 12000)]
LOFT_LETTER_MULT = 1.15

# ---------------------------------------------------------------- hawks (gdd section 9)
HAWK_GAP = 40.0          # s of high-sky time between dives on an empty bird
HAWK_LOAD = 30.0         # +100 % dive rate per 30 weight carried
SNATCH_GAP = 120.0       # ASSUMPTION (multiplayer): one snatch attempt per 120 s of exposed high-sky time
CATCH_BACK = 0.4         # chance the victim re-catches a knocked crate
FLEDGE_SAFE_S = 180      # no dives on a new player in their first 3 min

# ---------------------------------------------------------------- letters (gdd section 7)
POSTAGE_BASE, POSTAGE_PER = 2, 1 / 80      # postage = 2 + distance / 80
RANK_STEP = 0.25         # Post Rank: postage and tips x (1 + 0.25 per Satchel tier above I)
TIP_SHARE = 0.6                             # tip within par
PAR_BASE = 12.0
PAR_FILL = 0.6           # par assumes a 60 %-full bird in the low sky
PARCEL_P = 1 / 3
PARCEL_LOCAL = 0.8       # parcel good = the board town's good
PARCEL_SHARE = 0.5       # parcel qty = 50 % of capacity
PARCEL_MULT = 1.5
ARC_LETTERS = 20         # M1: 5 arcs, 20 letters in total (4 each on average)
ARC_TIP_MULT = 2.0
ARC_FINALE = 100
REPLY_P = 0.5
ONWAY_W = 0.75           # Post Boards favour recipients in a town that wants the board town's good


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def tpos(t):
    return (TOWNS[t][0], TOWNS[t][1])


class Market:
    def __init__(self):
        self.pile = {t: GOODS[v[2]]["pmax"] for t, v in TOWNS.items()}
        self.bub = {(t, g): GOODS[g]["wmax"] for t, v in TOWNS.items() for g in v[3]}
        self.t = 0.0
        self.personal = {}  # (player, key) -> list of (expiry, crates) over the cap
        self.applied = {}   # (player, key) -> list of (time, crates) applied to shared

    def advance(self, t):
        dt = max(0.0, t - self.t)
        for town in self.pile:
            g = TOWNS[town][2]
            self.pile[town] = min(GOODS[g]["pmax"], self.pile[town] + GOODS[g]["pmax"] * dt / PILE_REFILL_S)
        for k in self.bub:
            g = k[1]
            self.bub[k] = min(GOODS[g]["wmax"], self.bub[k] + GOODS[g]["wmax"] * dt / BUBBLE_REFILL_S)
        self.t = max(self.t, t)

    def _pers(self, pid, key):
        lst = [(e, n) for e, n in self.personal.get((pid, key), []) if e > self.t]
        self.personal[(pid, key)] = lst
        return sum(n for _, n in lst)

    def _room(self, pid, key):
        lst = [(s, n) for s, n in self.applied.get((pid, key), []) if s > self.t - 60]
        self.applied[(pid, key)] = lst
        return max(0, CAP_PER_MIN - sum(n for _, n in lst))

    def quote_buy(self, pid, town, n):
        g = TOWNS[town][2]
        G = GOODS[g]
        lvl = self.pile[town] - self._pers(pid, ("p", town))
        cost, k = 0.0, 0
        while k < n and lvl >= 1:
            cost += max(1, round(G["B"] * buy_mult(lvl, G["pmax"])))
            lvl -= 1
            k += 1
        return k, cost

    def buy(self, pid, town, n):
        k, cost = self.quote_buy(pid, town, n)
        key = ("p", town)
        room = self._room(pid, key)
        shared = min(k, room)
        self.pile[town] -= shared
        self.applied.setdefault((pid, key), []).append((self.t, shared))
        if k > shared:
            self.personal.setdefault((pid, key), []).append((self.t + PERSONAL_S, k - shared))
        return k, cost

    def quote_sell(self, pid, town, g, n, flash=None, flash_used=0):
        G = GOODS[g]
        lvl = self.bub[(town, g)] - self._pers(pid, ("b", town, g))
        pay = 0.0
        fw = flash_used
        for _ in range(n):
            p = want_v(town, g) * sell_mult(max(0.0, lvl), G["wmax"])
            if flash == (town, g) and fw + G["w"] <= FLASH_CAP_W:
                p *= FLASH_MULT
                fw += G["w"]
            pay += max(1, round(p))
            lvl -= 1
        return pay

    def sell(self, pid, town, g, n, flash=None, flash_used=0, count_only=False):
        pay = 0 if count_only else self.quote_sell(pid, town, g, n, flash, flash_used)
        key = ("b", town, g)
        room = self._room(pid, key)
        shared = min(n, room)
        self.bub[(town, g)] = max(0.0, self.bub[(town, g)] - shared)
        self.applied.setdefault((pid, key), []).append((self.t, shared))
        if n > shared:
            self.personal.setdefault((pid, key), []).append((self.t + PERSONAL_S, n - shared))
        return pay


class Server:
    def __init__(self, rng):
        self.rng = rng
        self.m = Market()
        self.flash = None
        self.flash_end = -1
        self.noticed = False
        self.next_flash = rng.uniform(*FLASH_GAP)
        self.big = None          # (town, good, start, end, need, delivered, first_done)
        self.next_big = BIG_GAP
        self.pairs = [(t, g) for t, v in TOWNS.items() for g in v[3]]

    def tick(self, t, nplayers):
        self.m.advance(t)
        while t >= self.next_flash:
            last = self.flash
            self.flash = self.rng.choice([p for p in self.pairs if p != last])
            self.flash_end = self.next_flash + FLASH_LEN
            self.noticed = self.rng.random() < FLASH_NOTICE
            self.next_flash += self.rng.uniform(*FLASH_GAP)
        if self.flash and t > self.flash_end:
            self.flash = None
        if t >= self.next_big:
            town, g = self.rng.choice(self.pairs)
            need = 12 + 6 * min(8, max(1, nplayers))
            self.big = dict(town=town, good=g, end=self.next_big + BIG_LEN, need=need, got=0, first=False)
            self.next_big += BIG_GAP
        if self.big and t > self.big["end"]:
            self.big = None


class Bot:
    def __init__(self, pid, kind, rng, sky="low", skill=0.5, sat=0, wings=0, upgrades=True, npc=False):
        self.pid, self.kind, self.rng, self.sky, self.skill = pid, kind, rng, sky, skill
        self.auto = sky == "auto"
        self.pvp = False
        self.stats = {"trips": 0, "dives": 0, "losstrips": 0, "snatched": 0}
        self.sat, self.wings, self.roost = sat, wings, 0
        self.coins, self.earned = 0.0, 0.0
        self.t = 0.0
        self.town = "Crumbsby"
        self.at_roost = False
        self.upgrades = upgrades
        self.npc = npc
        self.tube = []            # letters: dict(to_town, off, postage, par_d, parcel=(g,qty,price) or None, arc)
        self.arc_left = ARC_LETTERS
        self.log = {}
        self.flash_used = {}
        self.letter_coins = 0.0
        self.count = {"letters": 0, "units": 0, "dodges": 0, "orders": 0, "arcs": 0, "full": 0}
        self.trade_coins = 0.0
        if not npc:   # tutorial: Pip's letter, then the reply to Barnaby (Millwhistle) is already in the tube
            self.t = 30.0
            self.add(15, "letter")
            self.tube.append(self.make_letter("Crumbsby", ("Barnaby", "Millwhistle", 80), parcel=None, arc=True))
            self.arc_left -= 2

    # ---- helpers
    def cap(self):
        return SATCHEL[self.sat][0]

    def tubes(self):
        return 3 if self.sat >= 4 else 2 if self.sat >= 2 else 1   # tube slots: III adds a 2nd, V a 3rd

    def wmult(self):
        return WINGS[self.wings][0]

    def add(self, c, src):
        self.coins += c
        self.earned += c
        if src == "letter":
            self.letter_coins += c
        else:
            self.trade_coins += c

    def fly(self, d, fill, sky=None):
        sky = sky or self.sky
        v = BASE_SPEED * self.wmult() * (1 - FILL_SLOW * fill)
        if sky == "high":
            return d / (v * HIGH_FACTOR) + HIGH_OVERHEAD - THERMAL_SAVE
        return d / (v * LOW_FACTOR) + LOW_OVERHEAD

    def hawk_loss(self, flight_t, crates, w):
        if self.sky != "high" or crates <= 0 or self.t < FLEDGE_SAFE_S:
            return 0
        exp = flight_t * HIGH_SHARE * (1 + crates * w / HAWK_LOAD) / HAWK_GAP
        lost = 0
        n = poisson(self.rng, exp)
        self.stats["trips"] += 1
        self.stats["dives"] += n
        if self.pvp:  # ASSUMPTION: 1 snatch attempt per 120 s of exposed high-sky time; it lands unless the target
            for _ in range(poisson(self.rng, flight_t * HIGH_SHARE / SNATCH_GAP)):  # dashes (chance = dodge skill)
                if self.rng.random() >= self.skill and self.rng.random() >= CATCH_BACK:
                    lost += min(crates - lost, max(1, 3 // w))
                    self.stats["snatched"] += 1
        for _ in range(n):
            if self.rng.random() < self.skill:
                self.add(5, "trade")  # DODGE! +5
                self.count["dodges"] += 1
                continue
            left_w = (crates - lost) * w
            pops = 2 if left_w >= 24 else 1          # a hit pops 1 tower crate (2 when the tower shows 8+)
            for _ in range(pops):
                units = min(crates - lost, max(1, 3 // w))  # one tower crate = up to 3 weight of goods
                if self.rng.random() >= CATCH_BACK:
                    lost += units
            if lost >= crates:
                break
        if lost:
            self.stats["losstrips"] += 1
        return lost

    def make_letter(self, board_town, rec, parcel, arc):
        name, town, off = rec
        d = dist(tpos(board_town), tpos(town)) + off
        postage = POSTAGE_BASE + d * POSTAGE_PER
        par = PAR_BASE + d / (BASE_SPEED * self.wmult() * (1 - FILL_SLOW * PAR_FILL))
        return dict(to=town, off=off, d=d, postage=postage, par=par, parcel=parcel, arc=arc)

    def offers(self, srv, town):
        g = TOWNS[town][2]
        wanting = [t for t, v in TOWNS.items() if g in v[3]]
        out = []
        for _ in range(3):
            pool = [r for r in RECIPIENTS if r[1] != town]
            if self.rng.random() < ONWAY_W:
                pool = [r for r in pool if r[1] in wanting]
            rec = self.rng.choice(pool)
            parcel = None
            if self.rng.random() < PARCEL_P:
                pg = g if self.rng.random() < PARCEL_LOCAL else self.rng.choice([x for x in GOODS if x != g])
                qty = max(2, round(PARCEL_SHARE * self.cap() / GOODS[pg]["w"]))
                best = max(want_v(t, pg) * sell_mult(srv.m.bub[(t, pg)], GOODS[pg]["wmax"])
                           for t, v in TOWNS.items() if pg in v[3])
                parcel = (pg, qty, round(PARCEL_MULT * best))
            arc = self.arc_left > 0 and self.rng.random() < 0.25
            out.append(self.make_letter(town, rec, parcel, arc))
        return out

    def deliver(self, L, arrive_t, srv, carrying):
        self.count["letters"] += 1
        if L["arc"] and (self.arc_left - 1) % 4 == 0:
            self.count["arcs"] += 1
        if L["to"] == getattr(self, "sell_town", None):
            self.count["full"] += 1
        mult = LOFT_LETTER_MULT if self.roost >= 2 else 1.0
        pay = L["postage"]
        if arrive_t <= L["par"]:
            pay += L["postage"] * TIP_SHARE * (ARC_TIP_MULT if L["arc"] else 1)
        if L["arc"]:
            self.arc_left -= 1
            if self.arc_left % 4 == 0:
                pay += ARC_FINALE
        pay *= mult * (1 + RANK_STEP * self.sat)
        self.add(pay, "letter")
        if L["parcel"] and carrying.get(L["parcel"][0], 0) >= L["parcel"][1]:
            g, q, p = L["parcel"]
            carrying[g] -= q
            self.add(q * p, "letter")
            srv.m.sell(self.pid, L["to"], g, q, count_only=True) if (L["to"], g) in srv.m.bub else None
        if self.kind == "trader":
            return
        if self.rng.random() < (1.0 if L["arc"] and self.arc_left % 4 else REPLY_P):
            pool = [r for r in RECIPIENTS if r[1] != L["to"]]
            gw = TOWNS[L["to"]][2]
            if self.rng.random() < ONWAY_W:
                pool = [r for r in pool if gw in TOWNS[r[1]][3]]
            self.tube.append(self.make_letter(L["to"], self.rng.choice(pool), None, L["arc"] and self.arc_left % 4 != 0))

    # ---- value estimates
    def trade_option(self, srv, frm, buy_town, sell_town, start_pos=None):
        g = TOWNS[buy_town][2]
        G = GOODS[g]
        n = self.cap() // G["w"]
        k, cost = srv.m.quote_buy(self.pid, buy_town, n)
        pre = 0.0 if start_pos is None else self.fly(dist(start_pos, tpos(buy_town)), 0)
        eta = self.t + pre + TOWN_TIME + self.fly(dist(tpos(buy_town), tpos(sell_town)), 1)
        flash = srv.flash if (srv.flash_end > eta and srv.noticed) else None
        pay = srv.m.quote_sell(self.pid, sell_town, g, k, flash, self.flash_used.get(srv.flash_end, 0))
        big = srv.big
        pre = 0.0 if start_pos is None else self.fly(dist(start_pos, tpos(buy_town)), 0)
        if big and big["town"] == sell_town and big["good"] == g:
            pay = max(pay, k * want_v(sell_town, g) * BIG_MULT)
        t = pre + TOWN_TIME + k * CRATE_BUY_S + self.fly(dist(tpos(buy_town), tpos(sell_town)), k * G["w"] / self.cap()) \
            + TOWN_TIME + k * CRATE_SELL_S
        exp_loss = 0.0
        if self.sky == "high":
            ft = self.fly(dist(tpos(buy_town), tpos(sell_town)), 1)
            exp_loss = ft * HIGH_SHARE * (1 + n * G["w"] / HAWK_LOAD) / HAWK_GAP * (1 - self.skill) * 4 * (1 - CATCH_BACK) * (pay / max(1, k))
        return (pay - cost - exp_loss) / t, k, pay - cost

    # ---- one decision
    def step(self, srv, players):
        srv.tick(self.t, players)
        if self.auto:
            self.sky = "high" if self.sat >= 2 else "low"
        if self.upgrades and not self.npc:
            self.maybe_upgrade()
        here = None if self.at_roost else self.town
        start = ROOST if self.at_roost else tpos(self.town)
        if self.kind == "letters":
            return self.letters_trip(srv, here, start)
        return self.trade_trip(srv, here, start)

    def maybe_upgrade(self):
        seq = PLAN
        for kind, tier in seq:
            have = {"S": self.sat, "W": self.wings, "R": self.roost}[kind]
            if have >= tier:
                continue
            cost = {"S": SATCHEL, "W": WINGS, "R": ROOST_TIERS}[kind][tier][1]
            if self.coins >= cost:  # every town's Post Office counter sells upgrades (no HOME needed)
                self.coins -= cost
                if kind == "S":
                    self.sat = tier
                elif kind == "W":
                    self.wings = tier
                else:
                    self.roost = tier
                self.log[f"{kind}{tier + 1}"] = self.t / 60
                self.t += SHOP_TIME
            return

    def trade_trip(self, srv, here, start):
        best = None
        for bt in TOWNS:
            g = TOWNS[bt][2]
            for st in TOWNS:
                if g not in TOWNS[st][3]:
                    continue
                pre = None if bt == here else start
                val, k, prof = self.trade_option(srv, here, bt, st, pre)
                if best is None or val > best[0]:
                    best = (val, bt, st, k)
        _, bt, st, _ = best
        if bt != here:  # reposition empty (mixed bots may carry a letter that goes there)
            ft = self.fly(dist(start, tpos(bt)), 0)
            self.t += ft
            self.mixed_deliver(srv, bt, ft)
        self.at_roost = False
        self.town = bt
        srv.tick(self.t, 1)
        if self.kind == "mixed":
            self.mixed_take(srv, bt, st)
        g = TOWNS[bt][2]
        G = GOODS[g]
        k, cost = srv.m.buy(self.pid, bt, self.cap() // G["w"])
        self.add(-cost, "trade")
        self.t += TOWN_TIME + k * CRATE_BUY_S
        fill = k * G["w"] / self.cap()
        ft = self.fly(dist(tpos(bt), tpos(st)), fill)
        lost = self.hawk_loss(ft, k, G["w"])
        k -= lost
        self.t += ft
        srv.tick(self.t, 1)
        carrying = {g: k}
        self.sell_town = st
        self.mixed_deliver(srv, st, ft, carrying)
        k = carrying[g]
        self.sell_at(srv, st, g, k)
        self.town = st

    def sell_at(self, srv, st, g, k):
        G = GOODS[g]
        big = srv.big
        if big and big["town"] == st and big["good"] == g and k > 0:
            pay = k * want_v(st, g) * BIG_MULT * (BIG_FIRST if not big["first"] else 1)
            big["first"] = True
            big["got"] += k
            self.count["orders"] += 1
            if self.roost >= 3:
                pay *= 1.1
            self.add(pay, "trade")
        elif k > 0:
            fu = self.flash_used.get(srv.flash_end, 0)
            pay = srv.m.sell(self.pid, st, g, k, srv.flash, fu)
            if srv.flash and srv.flash[0] == st and srv.flash[1] == g:
                self.flash_used[srv.flash_end] = fu + k * G["w"]
            self.add(pay, "trade")
        self.count["units"] += max(0, k)
        self.t += TOWN_TIME + k * CRATE_SELL_S

    def mixed_take(self, srv, bt, st):
        if self.kind != "mixed":
            return
        for L in self.offers(srv, bt):
            if len(self.tube) >= self.tubes():
                break
            if L["to"] == st and L["parcel"] is None:
                self.tube.append(L)
                self.t += BOARD_TIME * 0.5

    def mixed_deliver(self, srv, town, ft, carrying=None):
        keep = []
        for L in self.tube:
            if L["to"] == town:
                self.t += WINDOW_TIME + L["off"] / 60
                self.deliver(L, ft + WINDOW_TIME, srv, carrying or {})
            else:
                L["age"] = L.get("age", 0) + 1
                if self.kind == "letters" or L["age"] <= 2:
                    keep.append(L)
        self.tube = keep[: self.tubes()]

    def letters_trip(self, srv, here, start):
        if here is None:  # at the roost: Nest perk gives a Home Letter, else fly to the nearest town board
            if self.roost >= 1:
                self.tube.append(self.make_letter("Crumbsby", self.rng.choice(RECIPIENTS[3:]), None, False))
            if not self.tube:
                self.t += self.fly(dist(start, tpos("Crumbsby")), 0)
                self.town, self.at_roost = "Crumbsby", False
                return
            L = self.tube[0]
            ft = self.fly(dist(start, tpos(L["to"])) + L["off"], 0)
            self.t += ft
            self.at_roost = False
            self.town = L["to"]
            self.mixed_deliver(srv, L["to"], ft)
            return
        town = here
        g = TOWNS[town][2]
        G = GOODS[g]
        # fill the tube from the board (best value per stud), parcel goods only if made here
        if len(self.tube) < self.tubes():
            offs = self.offers(srv, town)
            self.t += BOARD_TIME
            dest0 = self.tube[0]["to"] if self.tube else None

            def lval(L):
                v = L["postage"] * (1 + TIP_SHARE) * (ARC_TIP_MULT if L["arc"] else 1) * (1 + RANK_STEP * self.sat)
                if L["parcel"]:
                    pg, q, p = L["parcel"]
                    v += q * (p - GOODS[pg]["B"]) if pg == g else -999
                if g in TOWNS[L["to"]][3]:
                    v += (self.cap() // G["w"]) * G["V"] * 0.45
                if dest0 and L["to"] == dest0:
                    v *= 1.6
                return v / L["d"]
            offs.sort(key=lval, reverse=True)
            for L in offs:
                if len(self.tube) >= self.tubes():
                    break
                if L["parcel"] and L["parcel"][0] != g:
                    L["parcel"] = None  # taken as a plain letter (no goods brought)
                self.tube.append(L)
        dest = self.tube[0]["to"]
        same = [L for L in self.tube if L["to"] == dest]
        need = sum(L["parcel"][1] for L in same if L["parcel"])
        n = 0
        if need or g in TOWNS[dest][3]:
            n = self.cap() // G["w"] if g in TOWNS[dest][3] else min(need, self.cap() // G["w"])
        k, cost = srv.m.buy(self.pid, town, n) if n else (0, 0)
        self.add(-cost, "trade")
        self.t += TOWN_TIME + k * CRATE_BUY_S
        d = dist(tpos(town), tpos(dest))
        ft = self.fly(d, k * G["w"] / self.cap())
        lost = self.hawk_loss(ft, k, G["w"])
        k -= lost
        self.t += ft
        srv.tick(self.t, 1)
        carrying = {g: k}
        self.mixed_deliver(srv, dest, ft, carrying)
        k = carrying[g]
        if k > 0 and (dest, g) in srv.m.bub:
            self.sell_at(srv, dest, g, k)
        elif k > 0:
            self.t += 0  # leftovers ride along (rare); they are sold at the next wanting town in practice
            self.add(k * G["B"], "trade")
        self.town = dest


PLAN = [("S", 1), ("S", 2), ("W", 1), ("S", 3), ("R", 1), ("W", 2), ("S", 4), ("R", 2), ("W", 3), ("S", 5), ("R", 3), ("W", 4)]


def poisson(rng, lam):
    L, k, p = math.exp(-lam), 0, 1.0
    while True:
        p *= rng.random()
        if p <= L:
            return k
        k += 1


def run(bots, minutes, seed, npc=3):
    rng = random.Random(seed)
    srv = Server(rng)
    allb = list(bots) + [Bot(100 + i, "trader", rng, sat=2, upgrades=False, npc=True) for i in range(npc)]
    for i, b in enumerate(allb):
        b.rng = random.Random(seed * 97 + i)
        if b.npc:
            b.town = list(TOWNS)[i % 5]
    players = len(bots)
    end = minutes * 60
    marks = {}
    while True:
        b = min(allb, key=lambda x: x.t)
        if b.t >= end:
            break
        if b.npc:
            b.t += 10  # NPC Postbirds pause at each stall
        b.step(srv, players)
        if b.npc and b.t < end:
            b.coins = 0
    return bots, srv


def epm(bot, t0, t1, seed, **kw):
    return bot


def fixed_rate(kind, sat, wings, sky, skill, seed, minutes=20, npc=3, pvp=False, stats=None):
    b = Bot(1, kind, None, sky=sky, skill=skill, sat=sat, wings=wings, upgrades=False)
    b.pvp = pvp
    b.t, b.earned, b.coins = 0.0, 0.0, 0.0
    b.tube = []
    b.arc_left = 0
    b.t = FLEDGE_SAFE_S + 1  # hawks active
    start_e = 0.0
    run([b], minutes + 3, seed, npc)
    if stats is not None:
        for k, v in b.stats.items():
            stats[k] = stats.get(k, 0) + v
    return (b.earned - start_e) / (b.t / 60 - 3)


def med(xs):
    return statistics.median(xs)


# ---------------------------------------------------------------- wave 2 (design/wave2.md): jobs, daily, looks
JOBS = {  # stat: [(target, coins, look or None)]   Postmaster's Jobs (Kit Milestones)
    "letters": [(5, 50, None), (25, 150, "cap:PilotCap"), (75, 400, None), (200, 1000, "satchel:MailSack")],
    "units": [(50, 50, None), (300, 150, "paint:SkyBlue"), (1500, 400, None), (5000, 1000, "trail:GoldenComet")],
    "dodges": [(5, 75, None), (25, 250, "trail:JetStream"), (100, 750, None)],
    "arcs": [(1, 100, None), (3, 300, "skin:Dove"), (6, 600, None), (9, 1250, "cap:RoyalCrown")],
    "orders": [(1, 75, None), (5, 250, "paint:Stripes"), (20, 750, None)],
    "full": [(5, 100, None), (25, 300, "satchel:Tartan"), (100, 750, None)],
}
DAILY_STREAK = [50, 75, 100, 150, 200, 300, 600]
DAILY_CHALLENGES = [("letters", 6, 100), ("units", 80, 100), ("dodges", 3, 100)]  # day 1's three, as the bot sees them
LOOK_PRICES = [400] * 12 + [1500] * 11 + [5000] * 8 + [15000] * 5   # the shop, cheapest first (wave2.md section 2)
SHOP_SHARE = 0.35        # a looks-buyer buys the next look when it costs <= 35 % of the next upgrade ...
LOOK_EVERY = 15.0        # ... and nothing new arrived in the last 15 min (a real player's pace, not a spree)


class Bot2(Bot):
    def __init__(self, *a, jobs=True, shop=False, **k):
        super().__init__(*a, **k)
        self.jobs, self.shop = jobs, shop
        self.done = set()
        self.looks = []          # (minute, source)
        self.extra = 0.0
        self.look_i = 0
        if jobs:
            self.bonus(DAILY_STREAK[0])

    def bonus(self, c):
        self.coins += c
        self.earned += c
        self.extra += c

    def step(self, srv, players):
        super().step(srv, players)
        if not self.jobs:
            return
        for stat, tiers in JOBS.items():
            for i, (target, coins, look) in enumerate(tiers):
                if (stat, i) not in self.done and self.count[stat] >= target:
                    self.done.add((stat, i))
                    self.bonus(coins)
                    if look:
                        self.looks.append((self.t / 60, "job"))
        if self.t < 24 * 3600:
            for stat, target, coins in DAILY_CHALLENGES:
                if ("d", stat) not in self.done and self.count[stat] >= target:
                    self.done.add(("d", stat))
                    self.bonus(coins)

    def maybe_upgrade(self):
        if self.shop and self.look_i < len(LOOK_PRICES):
            nxt = None
            for kind, tier in PLAN:
                have = {"S": self.sat, "W": self.wings, "R": self.roost}[kind]
                if have < tier:
                    nxt = {"S": SATCHEL, "W": WINGS, "R": ROOST_TIERS}[kind][tier][1]
                    break
            price = LOOK_PRICES[self.look_i]
            last = self.looks[-1][0] if self.looks else -99
            if self.coins >= price and (nxt is None or price <= SHOP_SHARE * nxt) and self.t / 60 - last >= LOOK_EVERY:
                self.coins -= price
                self.look_i += 1
                self.looks.append((self.t / 60, "shop"))
                self.t += SHOP_TIME
                return
        super().maybe_upgrade()


def wave2_report(seeds):
    print("\nF. Wave 2: Postmaster's Jobs + Daily (day 1) + buying looks, 180 min solo, auto sky, 50 % dodge")
    keys = ["S3", "S4", "S5", "W3", "S6"]
    for kind in ("trader", "mixed"):
        rows = {}
        for label, jobs, shop in (("base", False, False), ("jobs+daily", True, False), ("jobs+daily+looks", True, True)):
            logs, shares, counts, gaps = [], [], [], []
            for x in seeds:
                b = Bot2(1, kind, None, sky="auto", skill=0.5, jobs=jobs, shop=shop)
                run([b], 180, x)
                logs.append(b.log)
                shares.append(b.extra / max(1, b.earned))
                times = sorted(t for t, _ in b.looks if t <= 180)
                counts.append(len(times))
                pts = [0.0] + times + [180.0]
                gaps.append(max(pts[i + 1] - pts[i] for i in range(len(pts) - 1)))
            rows[label] = logs
            cols = []
            for key in keys:
                v = [l[key] for l in logs if key in l]
                cols.append(f"{key} {med(v):5.1f}" if len(v) * 2 > len(logs) else f"{key}  >180")
            extra = f"  bonus share {med(shares) * 100:3.0f} %" if jobs else ""
            looks = f"  looks {med(counts):.0f}, longest gap {med(gaps):.0f} min" if jobs else ""
            print(f"   {kind:>7} {label:>16}: {' | '.join(cols)}{extra}{looks}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", type=int, default=8)  # deterministic: same seeds, same output
    a = ap.parse_args()
    S = range(1, a.seeds + 1)

    print("Coo & Carry economy bot (solo server + 3 NPC Postbirds unless noted)\n")
    print("A. Earnings per minute by Satchel tier (trader, Wings I, 20 min each)")
    prev = 0
    for s in range(6):
        low = med([fixed_rate("trader", s, 0, "low", 0.5, x) for x in S])
        high = med([fixed_rate("trader", s, 0, "high", 0.5, x) for x in S])
        flag = "OK" if low > prev * 1.08 else "FLAT"
        print(f"   Satchel {'I II III IV V VI'.split()[s]:>3} ({SATCHEL[s][0]:>2} wt): low {low:6.0f}/min  high {high:6.0f}/min  {flag} (+{(low / prev - 1) * 100 if prev else 0:4.0f} %)")
        prev = low

    print("\nA2. Same tiers, letters-first and mixed vs trader (Wings I, low sky; Satchel III+ has 2 tube slots, V+ has 3)")
    for s in range(6):
        tr = med([fixed_rate("trader", s, 0, "low", 0.5, x) for x in S])
        le = med([fixed_rate("letters", s, 0, "low", 0.5, x) for x in S])
        mx = med([fixed_rate("mixed", s, 0, "low", 0.5, x) for x in S])
        print(f"   Satchel {'I II III IV V VI'.split()[s]:>3}: trader {tr:4.0f}  letters {le:4.0f} ({le / tr * 100:3.0f} %)  mixed {mx:4.0f} ({mx / tr * 100:3.0f} %)")

    print(f"\nB. Low sky vs high sky (trader, Satchel IV, Wings II), by dodge skill; high sky x{HIGH_FACTOR:.2f},"
          f" hawks + estimated snatches (1 try / {SNATCH_GAP:.0f} s exposed, lands unless dodged)")
    for skill, name in ((0.25, "new"), (0.5, "average"), (0.75, "skilled")):
        st = {}
        low = med([fixed_rate("trader", 3, 1, "low", skill, x) for x in S])
        high = med([fixed_rate("trader", 3, 1, "high", skill, x, pvp=True, stats=st) for x in S])
        hs = med([fixed_rate("trader", 3, 1, "high", skill, x) for x in S])
        print(f"   {name:>8} dodger ({int(skill * 100)} %): low {low:5.0f}  high {high:5.0f} (solo, no snatch {hs:4.0f})"
              f"  low/high = {low / high * 100:4.0f} %   dives/trip {st['dives'] / st['trips']:.2f}"
              f"  trips losing a crate {st['losstrips'] / st['trips'] * 100:3.0f} %")

    print("\nC. Full progression, 90 min solo, average dodge, mixed sky (low until Satchel III, then high)")
    res = {}
    for kind in ("trader", "letters", "mixed"):
        tot, lshare, logs = [], [], []
        for x in S:
            b = Bot(1, kind, None, sky="auto", skill=0.5)
            run([b], 90, x)
            tot.append(b.earned / 90)
            lshare.append(b.letter_coins / max(1, b.earned))
            logs.append(b.log)
        res[kind] = (med(tot), med(lshare), logs)
        print(f"   {kind:>8}: {med(tot):5.0f} coins/min over 90 min   letter share {med(lshare) * 100:3.0f} %")
    tr = res["trader"][0]
    for k in ("letters", "mixed"):
        print(f"   {k} / trader = {res[k][0] / tr * 100:4.0f} %")

    print("\nD. Pacing: minutes to each upgrade (median, 240 min runs, trader | letters | mixed)")
    long_logs = {}
    for kind in ("trader", "letters", "mixed"):
        logs = []
        for x in list(S)[:6]:
            b = Bot(1, kind, None, sky="auto", skill=0.5)
            run([b], 240, x)
            logs.append(b.log)
        long_logs[kind] = logs
    names = {"S2": "Satchel II", "S3": "Satchel III", "W2": "Wings II", "S4": "Satchel IV", "R2": "Nest",
             "W3": "Wings III", "S5": "Satchel V", "R3": "Loft", "W4": "Wings IV", "S6": "Satchel VI",
             "R4": "Dovecote", "W5": "Wings V"}
    for key, nm in names.items():
        cols = []
        for kind in ("trader", "letters", "mixed"):
            v = [l[key] for l in long_logs[kind] if key in l]
            cols.append(f"{med(v):6.1f}" if len(v) >= 3 else "   >240")
        print(f"   {nm:>11}: {' | '.join(cols)}")

    print("\nE. Busy server: 8 players (3 trader, 3 mixed, 2 letters) at Satchel IV / Wings II, 30 min, 1 NPC")
    for x in list(S)[:4]:
        bots = []
        for i, kind in enumerate(["trader"] * 3 + ["mixed"] * 3 + ["letters"] * 2):
            b = Bot(i + 1, kind, None, sky="high" if i % 2 else "low", skill=0.5, sat=3, wings=1, upgrades=False)
            bots.append(b)
        run(bots, 30, x, npc=1)
        rates = [b.earned / 30 for b in bots]
        if x == 1:
            print(f"   per player coins/min: min {min(rates):.0f}  median {med(rates):.0f}  max {max(rates):.0f}"
                  f"   (solo Satchel IV low: {fixed_rate('trader', 3, 1, 'low', 0.5, 1):.0f})")


if __name__ == "__main__":
    main()
    wave2_report(range(1, 6))
