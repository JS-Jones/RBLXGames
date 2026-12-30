# Course data generator (game-designer): python3 design/course_gen.py writes src/shared/Course/{prologue,zone1,zone2}.json from the GDD numbers.
import json, math, sys, os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "shared", "Course")
RH = 2.9
CLS = {"wood":"grip","soil":"grip","fabric":"grip","glass":"slip","metal":"slip","wet":"slip","rot":"rot","spring":"spring","cake":"slip"}

class Z:
    def __init__(s, name, title):
        s.d = {"name": name, "title": title, "chair": None, "aim": [3, 1.5], "polys": [], "rests": [], "shortcuts": [],
               "falls": [], "notes": [], "crumbs": [], "obstacles": []}
    def box(s, id, x0, x1, y0, y1, surf, route=False, tag=None, look=None):
        s.poly(id, [[x0,y0],[x1,y0],[x1,y1],[x0,y1]], surf, route, tag, look)
    def poly(s, id, pts, surf, route=False, tag=None, look=None):
        p = {"id": id, "class": CLS[surf], "surface": surf, "points": [[round(a,3), round(b,3)] for a,b in pts]}
        if route: p["route"] = True
        if tag: p["tag"] = tag
        if look: p["look"] = look
        s.d["polys"].append(p)
    def rod(s, id, a, b, surf, route=False, tag=None, look=None, w=1.6):
        dx, dy = b[0]-a[0], b[1]-a[1]; L = math.hypot(dx, dy); nx, ny = -dy/L*w/2, dx/L*w/2
        s.poly(id, [[a[0]-nx,a[1]-ny],[b[0]-nx,b[1]-ny],[b[0]+nx,b[1]+ny],[a[0]+nx,a[1]+ny]], surf, route, tag, look)
    def rest(s, id, x0, x1, y, nxt=(), catcher=False, obstacle=None):
        r = {"id": id, "x0": x0, "x1": x1, "y": y, "next": list(nxt)}
        if catcher: r["catcher"] = True
        if obstacle: r["obstacle"] = obstacle
        s.d["rests"].append(r)
    def rmap(s): return {r["id"]: r for r in s.d["rests"]}
    def obstacle(s, id, start, goal, path, mode=None, aim=(3, 1.5), chairx=None, chairy=None, eaten=None):
        R = s.allrests
        a, g = R[start], R[goal]
        cx = chairx if chairx is not None else (a["x0"] + a["x1"]) / 2
        o = {"id": id, "start": start, "goal": goal, "chair": [cx, chairy if chairy is not None else a["y"] + RH], "aim": list(aim),
             "goal_box": None, "path": path}
        o["goal"] = [g["x0"] + 1.4, g["y"] + RH - 0.5, g["x1"] - 1.4, g["y"] + RH + 1.0]
        del o["goal_box"]
        if mode: o["mode"] = mode
        if eaten: o["eaten"] = eaten
        s.d["obstacles"].append(o)
    def write(s):
        with open(os.path.join(OUT, s.d["name"] + ".json"), "w") as f:
            f.write(dump(s.d))

def dump(d):
    # one poly / rest / entry per line, readable diffs
    lines = ["{"]
    keys = list(d.keys())
    for i, k in enumerate(keys):
        v = d[k]; end = "," if i < len(keys) - 1 else ""
        if isinstance(v, list) and v and isinstance(v[0], dict):
            lines.append(f'  "{k}": [')
            for j, e in enumerate(v):
                lines.append("    " + json.dumps(e) + ("," if j < len(v) - 1 else ""))
            lines.append("  ]" + end)
        else:
            lines.append(f'  "{k}": {json.dumps(v)}{end}')
    lines.append("}")
    return "\n".join(lines) + "\n"

# ---------------------------------------------------------------- prologue (gdd 5)
P = Z("prologue", "Kitchen (the cake prologue)")
P.d["chair"] = [-45, RH]
P.d["cakes"] = [
    {"x": -39, "y": 3.1, "kind": "sponge", "gens": "first"},
    {"x": -39, "y": 3.1, "kind": "grey", "gens": "later"},
    {"x": -2.7, "y": 4.55, "kind": "choc", "gens": "first"},
    {"x": 1.3, "y": 8.55, "kind": "roll", "gens": "first"},
    {"x": 30.8, "y": 8.05, "kind": "cupcake", "gens": "first"},
    {"x": 55.0, "y": 9.55, "kind": "mouldy", "gens": "first"},
]
P.box("wallL", -64, -62, -2, 22, "metal", look="paint")
P.box("ceilKitchen", -64, 8, 20, 22, "metal", look="paint")
P.box("floorL", -62, -30, -2, 0, "wood", route=True, look="boards")
P.box("tiles", -30, -24, -2, 0, "glass", look="glaze")
P.box("floorR", -24, 70, -2, 0, "wood", route=True, look="boards")
P.box("coffeeTable", -43.4, -36, 0, 2.6, "wood", route=True, tag="c1", look="table")
P.box("table", -20, -8, 5.5, 7, "wood", route=True, tag="c2", look="table")
P.box("step1", -4, 0, 0, 4, "wood", route=True, tag="c3", look="stool")
P.box("step2", 0, 6, 0, 8, "wood", route=True, tag="c3", look="stool")
P.box("pit", 6, 16, 0, 1.5, "metal", tag="c4", look="dishrack")
P.box("counterBody", 16, 56, 0, 4.5, "metal", look="paint")
P.box("counterTrim", 16, 26, 4.5, 6, "metal", tag="c4", look="trim")
P.box("counterTop", 26, 56, 4.5, 6, "wood", route=True, look="butcherblock")
P.box("breadBoard", 30, 36, 6, 7.5, "wood", tag="c4", look="breadboard")
P.box("fridge", 56, 70, 0, 8, "metal", look="fridge")
P.poly("fridgeTop", [[56, 8], [70, 8], [70, 15], [56, 9.5]], "metal", tag="1-9", look="fridgedome")
P.box("butterShelf", 54, 56, 7.5, 9, "wood", tag="c5", look="buttershelf")
P.box("wallRk", 70, 72, -2, 15, "metal", look="paint")
P.rest("hearth", -62, -43.4, 0, ["coffee"], catcher=True, obstacle="c1")
P.rest("coffee", -43.4, -36, 2.6, ["floor"])
P.rest("floor", -36, -4, 0, ["step1", "coffee"], catcher=True, obstacle="c2")
P.rest("step1", -4, 0, 4, ["step2"], obstacle="c3")
P.rest("step2", 0, 6, 8, ["counter"], obstacle="c4")
P.rest("pit", 6, 16, 1.5, ["step2"], catcher=True)
P.rest("counter", 16, 56, 6, ["zone1.S1"], catcher=True)
P.d["shortcuts"] = [
    {"from": "floor", "to": "step2", "how": "hook the top step from the floor (cake 3 is then eaten on the way back)"},
    {"from": "pit", "to": "step1", "how": "climb out of the pit over the top step"},
    {"from": "pit", "to": "counter", "how": "pogo off the metal rack onto the trim (4.5 up): intended alternative to the cake 4 fling"},
]
P.d["falls"] = [
    {"obstacle": "c4", "from": {"x": 10, "y": 11, "ax": 0, "ay": -3}, "lands": "pit", "max": 8},
    {"obstacle": "1-9", "from": {"x": 63, "y": 18, "ax": 0, "ay": -3}, "lands": "counter", "max": 12},
]
P.d["notes"] = [
    {"id": "P1", "x": -40, "y": 6, "kind": "prologue"},
    {"id": "P2", "x": -14, "y": 10, "kind": "prologue"},
    {"id": "P3", "x": -1, "y": 12, "kind": "prologue"},
    {"id": "P4", "x": 31, "y": 11, "kind": "prologue"},
    {"id": "P5", "x": 62, "y": 7, "kind": "prologue"},
    {"id": "R_Hearth", "x": -48, "y": 6, "kind": "rebirth"},
]

# ---------------------------------------------------------------- zone 1 (gdd 7)
# Re-laid in B0 (decision 16) from the measured hop table (gdd 7, "Hop table"): ordinary hops rise 4-5.5 across a
# gap of 0-6, so the same objects come as more, smaller ledges. Order, looks, signature falls and story spots kept.
A = Z("zone1", "Kitchen Heights")
A.box("wallL1", 8, 10, 20, 173, "metal", look="paint")
A.box("wallR1", 70, 72, 15, 173, "metal", look="paint")
# 1-1 spice shelves: glossy oilcloth slabs, wood end caps, glass jars; alternating sides, 4 up, gap 2
def shelf(z, n, x0, x1, top, jar=None, tag=None, wl=1.5, wr=1.5):
    z.box(n + "capL", x0, x0 + wl, top - 1.5, top, "wood", True, tag, "shelfcap")
    z.box(n + "slab", x0 + wl, x1 - wr, top - 1.5, top, "glass", False, tag, "oilcloth")
    z.box(n + "capR", x1 - wr, x1, top - 1.5, top, "wood", True, tag, "shelfcap")
    if jar: z.box(n + "jar", jar[0], jar[1], top, top + 2, "glass", False, tag, "spicejar")
# alternating sides, 4.5 up, 1.5 apart (gaps of 2-5 wedge the chair: gdd F6 and the hop table)
SPICE = [("S1", 30, 40, 12.5, (36, 38)), ("S2", 18.5, 28.5, 17, (20.5, 22.5)), ("S3", 30, 40, 21.5, (36, 38)), ("S4", 18.5, 28.5, 26, None), ("S5", 30, 40, 30.5, None)]
for n, x0, x1, top, jr in SPICE:
    shelf(A, n, x0, x1, top, jr, "1-1" if n != "S5" else "1-2")
# 1-2 mug tree on S5: a stout wooden trunk with a crown you can stand on, a glazed mug hanging off it
A.box("mugPost", 36.5, 39.5, 30.5, 33.5, "wood", True, "1-2", "mugtree")
A.box("mugTop", 36, 40.5, 33.5, 35, "wood", True, "1-2", "mugtree")
A.box("mugB", 39.5, 40.5, 31, 32.5, "glass", False, "1-2", "mug")
# 1-3 cupboard C1 (glossy, wood trim and top) with a corner rack of little wood shelves on its right side
C1 = 53
A.box("C1body", 10, 28.5, C1 - 10, C1 - 1.5, "metal", False, "1-3", "cupboard")
A.box("C1bottom", 10, 27, C1 - 11.5, C1 - 10, "metal", False, "1-3", "cupboard")
A.box("C1trim", 27, 28.5, C1 - 11.5, C1 - 10, "wood", True, "1-3", "trim")
A.box("C1top", 10, 28.5, C1 - 1.5, C1, "wood", True, "1-3", "cupboardtop")
CR = [("CR1", 30, 34.5, 39.5), ("CR2", 36, 40.5, 44), ("CR3", 30, 34.5, 48.5)]
for n, x0, x1, top in CR:
    A.box(n, x0, x1, top - 1.5, top, "wood", True, "1-3", "cornershelf")
# 1-4 utensil rails: metal rails from the walls with wide wooden utensil heads, alternating 4.5 up, 1.5 apart; rolling pin; hood shelf
RAILS = [("U1", "L", C1 + 4.5, "spoon"), ("U2", "R", C1 + 9, "spatula"), ("U3", "L", C1 + 13.5, "ladle"), ("U4", "R", C1 + 18, "tongs"), ("U5", "L", C1 + 22.5, "ladle"), ("U6", "R", C1 + 27, "spatula")]
for n, side, top, look in RAILS:
    if side == "L":
        A.box(n + "rail", 10, 15, top - 1.5, top, "metal", False, "1-4", "rail")
        A.box(n + look, 15, 18, top - 1.5, top, "wood", True, "1-4", look)
    else:
        A.box(n + look, 19.5, 22.5, top - 1.5, top, "wood", True, "1-4", look)
        A.box(n + "rail", 22.5, 30, top - 1.5, top, "metal", False, "1-4", "rail")
PIN, HOOD, CLOCK = C1 + 31.5, C1 + 36, C1 + 39
A.box("U7pin", 10, 18, PIN - 1.5, PIN, "wood", True, "1-4", "rollingpin")
A.box("hoodShelf", 19.5, 36.5, HOOD - 1.5, HOOD, "wood", True, "1-4", "hoodshelf")
A.box("plateRack", 31, 44, 66.5, 68, "metal", False, "1-5", "platerack")
# 1-5 pan rail (an optional hang over the hood shelf) and clock shelf
A.box("panRail", 26, 33, HOOD + 10, HOOD + 11.5, "wood", True, "1-5", "rail")
A.box("panA", 28, 29.5, HOOD + 8.5, HOOD + 10, "metal", False, "1-5", "pan")
A.box("panB", 31, 32.5, HOOD + 8.5, HOOD + 10, "metal", False, "1-5", "pan")
A.box("clockShelf", 38, 48, CLOCK - 1.5, CLOCK, "wood", True, "1-5", "clockshelf")
# 1-6 calendar board: the cork block, wooden clips on its face and recipe-card ledges to its left (zig-zag, 4.5 up)
A.box("cork", 44, 48, CLOCK, 130, "wood", True, "1-6", "cork")
CAL = [("Cal%d" % (i + 1), (34, 38.5) if i % 2 == 0 else (40, 44), CLOCK + 4.5 * (i + 1)) for i in range(7)]
CAL = [(n, x[0], x[1], t) for n, x, t in CAL]
for n, x0, x1, top in CAL:
    A.box(n, x0, x1, top - 1.5, top, "wood", True, "1-6", "calendarclip" if x0 >= 40 else "recipeledge")
A.box("frame1", 48, 49.5, CLOCK + 13, CLOCK + 16, "glass", False, "1-6", "frame")
A.box("frame2", 48, 49.5, CLOCK + 22, CLOCK + 25, "glass", False, "1-6", "frame")
HIGH = CAL[-1][3] + 4.5
A.box("highShelf", 24, 32.5, HIGH - 1.5, HIGH, "wood", True, "1-7", "shelf")
# 1-7 drawer (fling left from the high shelf; the shaft wall stops an overshoot)
A.box("drawerFloor", 10, 18, HIGH, HIGH + 1.5, "wood", True, "1-7", "drawer")
# 1-8 cookbooks stacked up from the drawer, alternating 4.5 up, 1.5 apart; glossy jackets by the wall
D = HIGH + 1.5
BOOKS = [("B%d" % (i + 1), 10, 14, D + 4.5 * (i + 1)) if i % 2 == 0 else ("B%d" % (i + 1), 15.5, 21, D + 4.5 * (i + 1)) for i in range(6)]
BOOKS.append(("B7", 22.5, 28, D + 31.5))
for n, x0, x1, top in BOOKS:
    if x0 == 10 and n != "B1":
        A.box(n + "jacket", 10, 11.5, top - 1.5, top, "glass", False, "1-8", "dustjacket")
        A.box(n, 11.5, x1, top - 1.5, top, "fabric", True, "1-8", "book")
    else:
        A.box(n, x0, x1, top - 1.5, top, "fabric", True, "1-8", "book")
# 1-9 over-fridge knobs under the pantry floor slab (metal underside; the pantry floor is zone 2's top layer)
for i, kx in enumerate([30, 39, 48, 57]):
    A.box(f"K{i+1}", kx, kx + 1.5, 167, 170, "wood", True, "1-9", "pegknob")
A.box("slabUnder", 20, 60.5, 170, 171.5, "metal", False, "1-9", "ceiling")
A.box("hatchLip", 60.5, 62, 170, 173, "wood", True, "1-9", "hatchlip")
# rests (top surfaces); catchers = designed landings. The route is each rest's next[1].
chain = [(n, x0, x1, top) for n, x0, x1, top, _ in SPICE] + [("mugTop", 36, 40.5, 35)] + CR + [("C1top", 10, 28.5, C1)]
chain += [(n, 10, 18, t) if sd == "L" else (n, 19.5, 30, t) for n, sd, t, _ in RAILS] + [("U7", 10, 18, PIN), ("hoodShelf", 19.5, 36.5, HOOD), ("clockShelf", 38, 44, CLOCK)]
chain += CAL + [("highShelf", 24, 32.5, HIGH), ("drawer", 10, 18, D)] + BOOKS
OBST = {"S1": "1-1", "S2": "1-1", "S3": "1-1", "S4": "1-1", "S5": "1-2", "mugTop": "1-2", "CR1": "1-3", "CR2": "1-3", "CR3": "1-3", "C1top": "1-4",
        "hoodShelf": "1-5", "clockShelf": "1-6", "highShelf": "1-7", "drawer": "1-8", "B7": "1-9"}
CATCH = {"C1top", "U7", "hoodShelf", "clockShelf", "highShelf", "drawer", "S5"}
for i, (n, x0, x1, top) in enumerate(chain):
    nxt = [chain[i + 1][0]] if i + 1 < len(chain) else ["zone2.pantryFloor"]
    ob = OBST.get(n) or ("1-4" if n.startswith("U") else "1-6" if n.startswith("Cal") else "1-8" if n.startswith("B") else None)
    A.rest(n, x0, x1, top, nxt, catcher=n in CATCH, obstacle=ob)
A.rest("corkTop", 44, 48, 130, ["highShelf"])
A.rest("plateRack", 31, 44, 68, [], catcher=True)
A.d["shortcuts"] = [
    {"from": "prologue.counter", "to": "S2", "how": "pogo past S1"},
    {"from": "S1", "to": "S3", "how": "pogo off the glossy top"},
    {"from": "S2", "to": "S4", "how": "pogo off the glossy top"},
    {"from": "S3", "to": "S5", "how": "pogo off the glossy top"},
    {"from": "plateRack", "to": "U4", "how": "recovery: pogo from the metal rack to the tongs"},
    {"from": "plateRack", "to": "U6", "how": "recovery: a big pogo from the metal rack"},
    {"from": "hoodShelf", "to": "clockShelf", "how": "a short fling across the pans instead of the Pan Rail"},
] + [{"from": a, "to": b, "how": "pogo off the metal rail, past a rung"} for a, b in (("U1", "U3"), ("U2", "U4"), ("U3", "U5"), ("U4", "U6"), ("U5", "U7"), ("U6", "hoodShelf"))] + [
    {"from": a, "to": b, "how": "skip a clip"} for a, b in (("clockShelf", "Cal2"), ("Cal1", "Cal3"), ("Cal2", "Cal4"), ("Cal3", "Cal5"), ("Cal4", "corkTop"))] + [
    {"from": a, "to": b, "how": "pogo past a book"} for a, b in (("drawer", "B2"), ("B1", "B3"), ("B2", "B4"), ("B3", "B5"))]
A.d["falls"] = [
    {"obstacle": "1-1", "from": {"x": 22, "y": 21, "ax": 0, "ay": -3}, "lands": "prologue.counter", "max": 24},
    {"obstacle": "1-3", "from": {"x": 31, "y": 55, "ax": 3, "ay": 0}, "lands": "S5", "max": 30},
    {"obstacle": "1-4", "from": {"x": 26, "y": 79, "ax": 0, "ay": 3}, "lands": "U2", "max": 40},
    {"obstacle": "1-5", "from": {"x": 34, "y": 98, "ax": 0, "ay": 4}, "lands": "plateRack", "max": 28},
    {"obstacle": "1-6", "from": {"x": 38, "y": 129, "ax": 2, "ay": 0}, "lands": "clockShelf", "max": 58},
    {"obstacle": "1-7", "from": {"x": 22, "y": 132, "ax": -3, "ay": 0}, "lands": "U7", "max": 42},
    {"obstacle": "1-8", "from": {"x": 30, "y": 158, "ax": 0, "ay": 3}, "lands": "B4", "max": 60},
    {"obstacle": "1-9", "from": {"x": 58, "y": 160, "ax": 0, "ay": 6}, "lands": "prologue.counter", "max": 160},
]
A.d["notes"] = [
    {"id": "N1_1", "x": 35, "y": 9, "kind": "pinned"},
    {"id": "N1_2", "x": 40, "y": 37, "kind": "pinned"},
    {"id": "N1_3", "x": 52, "y": 116, "kind": "pinned"},
    {"id": "N1_4", "x": 30, "y": 135, "kind": "pinned"},
    {"id": "N1_5", "x": 64, "y": 166, "kind": "pinned"},
    {"id": "R_Calendar", "x": 52, "y": 108, "kind": "rebirth"},
]
A.d["crumbs"] = [
    {"id": "G1a", "x": 12, "y": 63.5},
    {"id": "G1b", "x": 47, "y": 102.5},
    {"id": "G1c", "x": 66, "y": 175},
]

# ---------------------------------------------------------------- zone 2 (gdd 7)
B = Z("zone2", "The Pantry")
B.box("wallL2", 8, 10, 173, 312, "metal", look="paint")
B.box("wallR2", 70, 72, 173, 312, "metal", look="paint")
B.box("floorTiles", 20, 32, 171.5, 173, "glass", False, "2-1", "glaze")
B.box("floorWood", 32, 60.5, 171.5, 173, "wood", True, "2-1", "boards")
# 2-2 tin steps: 4 up each, tops 8+ wide, rising left from the hatch (a 4.5-stud landing window by the hatch)
B.box("T1", 48, 56, 173, 177, "metal", False, "2-2", "tin")
B.box("T2", 40, 48, 173, 181, "metal", False, "2-2", "tin")
B.box("T3", 32, 40, 173, 185, "metal", False, "2-2", "tin")
B.box("T4", 20, 32, 173, 189, "metal", False, "2-2", "tin")
B.box("jarShelf", 34, 70, 195.5, 197, "wood", True, "2-3", "shelf")
def jar(z, n, x0, x1, base, top, tag, look):
    z.box(n + "glass", x0, x1, base, top - 1.5, "glass", False, tag, look)
    z.box(n + "lid", x0, x1, top - 1.5, top, "wood", True, tag, "corklid")
jar(B, "J1", 44, 48, 197, 202, "2-3", "jar")
jar(B, "J2", 53.5, 57.5, 197, 207, "2-3", "jar")
jar(B, "J3", 64.5, 68.5, 197, 212, "2-3", "jar")
# 2-4 long shelf: metal underside, wood top with a treacle drip; a glossy biscuit tin on its right end (gap 9 to J3)
B.box("longUnder", 33.5, 49.5, 214, 215.5, "metal", False, "2-4", "shelfunder")
B.box("longA", 33.5, 38, 215.5, 217, "wood", True, "2-4", "shelf")
B.box("treacle", 38, 41, 215.5, 217, "wet", False, "2-5", "treacle")
B.box("longB", 41, 49.5, 215.5, 217, "wood", True, "2-4", "shelf")
B.box("biscuitTin", 49.5, 55.5, 214, 219, "metal", False, "2-4", "biscuittin")
# 2-5 bottles: glass, cork stoppers (too narrow to sit on)
for n, x0, top in (("Bt1", 48, 225), ("Bt2", 34, 228.5), ("Bt3", 41, 232.5)):
    B.box(n + "glass", x0, x0 + 1.5, 217, top - 1.5, "glass", False, "2-5", "bottle")
    B.box(n + "cork", x0, x0 + 1.5, top - 1.5, top, "wood", True, "2-5", "stopper")
B.box("upperShelf", 22, 46, 239.5, 241, "wood", True, "2-6", "shelf")
# 2-6 the Jam Jar Stack, leaning left over the drop column (x 10..22)
stack = [(22, 248), (19, 255), (16, 262), (19, 269), (15.5, 276), (11.5, 283)]
base = 241
for i, (x0, top) in enumerate(stack):
    jar(B, f"Jam{i+1}", x0, x0 + 4, base, top, "2-6", "cakesjar" if i == 2 else "jamjar")
    base = top
B.box("breadBin", 10, 17, 290, 291.5, "wood", True, "2-7", "breadbin")
B.rod("broom", (22.5, 293.5), (27, 298.5), "wood", True, "2-7", "broom")
# laundry floor slab with the vent hole x 30..40 (M1 test summit on top, x 44..58)
B.box("ceilA", 10, 28.5, 305, 306.5, "metal", False, "2-7", "ceiling")
B.box("floorA3", 10, 28.5, 306.5, 308, "metal", False, "2-7", "boards")
B.box("ventLip", 28.5, 30, 305, 308, "wood", True, "2-7", "ventframe")
B.box("ceilB", 40, 70, 305, 306.5, "metal", False, "2-7", "ceiling")
B.box("floorB3", 40, 70, 306.5, 308, "wood", True, "2-7", "boards")
B.rest("pantryFloor", 56, 62, 173, ["T1"], catcher=True, obstacle="2-2")
B.rest("T1", 48, 56, 177, ["T2"], obstacle="2-2")
B.rest("T2", 40, 48, 181, ["T3"], obstacle="2-2")
B.rest("T3", 32, 40, 185, ["T4", "jarShelf"], obstacle="2-2")
B.rest("T4", 20, 32, 189, ["jarShelf"], catcher=True, obstacle="2-3")
B.rest("jarShelf", 34, 44, 197, ["J1"], catcher=True, obstacle="2-3")
B.rest("jarShelfMid", 48, 53.5, 197, ["J1", "J2"], catcher=True)
B.rest("jarShelfEnd", 57.5, 64.5, 197, ["J2", "J3"], catcher=True)
B.rest("J1", 44, 48, 202, ["J2"], obstacle="2-3")
B.rest("J2", 53.5, 57.5, 207, ["J3"], obstacle="2-3")
B.rest("J3", 64.5, 68.5, 212, ["longShelf"], obstacle="2-4")
B.rest("longShelf", 33.5, 49.5, 217, ["upperShelf"], catcher=True, obstacle="2-5")
B.rest("upperShelf", 26, 46, 241, ["Jam1", "Jam2"], catcher=True, obstacle="2-6")
for i, (x0, top) in enumerate(stack):
    nx = stack[i + 1][0] if i + 1 < len(stack) else None
    lo, hi = x0, x0 + 4
    if nx is not None:  # the part of the lid not covered by the next jar
        lo, hi = (x0, nx) if nx > x0 else (nx + 4, x0 + 4)
    B.rest(f"Jam{i+1}", lo, hi, top, [f"Jam{i+2}"] if i + 1 < len(stack) else ["breadBin"], obstacle="2-6")
B.rest("breadBin", 10, 17, 291.5, ["laundry"], obstacle="2-7")
B.rest("laundry", 40, 70, 308, [], catcher=True)
B.rest("laundryL", 10, 28.5, 308, [], catcher=True)
B.d["shortcuts"] = [
    {"from": "T2", "to": "jarShelf", "how": "pogo to the shelf lip (16 up)"},
    {"from": "T3", "to": "jarShelf", "how": "pogo to the shelf lip (12 up)"},
    {"from": "T1", "to": "jarShelf", "how": "expert: a near-perfect pogo (20 up)"},
    {"from": "jarShelf", "to": "J3", "how": "pogo past J1 and J2"},
    {"from": "jarShelfMid", "to": "J3", "how": "pogo past J2"},
    {"from": "T2", "to": "jarShelfMid", "how": "pogo onto the shelf (16 up)"},
    {"from": "T1", "to": "jarShelfMid", "how": "expert: a near-perfect pogo (20 up)"},
    {"from": "T1", "to": "jarShelfEnd", "how": "expert: a near-perfect pogo (20 up)"},
    {"from": "T2", "to": "jarShelfEnd", "how": "pogo onto the shelf (16 up)"},
    {"from": "T3", "to": "J1", "how": "pogo past the shelf onto the first lid"},
    {"from": "T4", "to": "J1", "how": "pogo past the shelf onto the first lid"},
    {"from": "Jam6", "to": "breadBin", "how": "pogo from the top lid"},
    {"from": "Jam5", "to": "breadBin", "how": "a perfect pogo past the top lid"},
    {"from": "T3", "to": "jarShelfMid", "how": "pogo onto the shelf past its lip"},
    {"from": "upperShelf", "to": "Jam3", "how": "pogo past the first two lids (18 up)"},
] + [{"from": f"Jam{i}", "to": f"Jam{i+2}", "how": "pogo to the lid two above (12 up)"} for i in range(1, 5)] + [{"from": f"Jam{i}", "to": f"Jam{i+3}", "how": "a perfect pogo up the stack (18 up)"} for i in range(1, 4)] + [{"from": "Jam4", "to": "breadBin", "how": "a perfect pogo"}]
B.d["falls"] = [
    {"obstacle": "2-2", "from": {"x": 44, "y": 186, "ax": 0, "ay": -3}, "lands": "pantryFloor", "max": 19},
    {"obstacle": "2-3", "from": {"x": 55.5, "y": 210, "ax": 0, "ay": 3}, "lands": "jarShelfMid", "max": 24},
    {"obstacle": "2-4", "from": {"x": 60, "y": 216, "ax": -3, "ay": 0}, "lands": "jarShelfEnd", "max": 22},
    {"obstacle": "2-5", "from": {"x": 38, "y": 224, "ax": 0, "ay": 3}, "lands": "longShelf", "max": 24},
    {"obstacle": "2-6", "from": {"x": 18, "y": 264, "ax": 0, "ay": 3}, "lands": "zone1.B3", "max": 200},
    {"obstacle": "2-7", "from": {"x": 20, "y": 296, "ax": 3, "ay": 0}, "lands": "breadBin", "max": 20},
]
B.d["notes"] = [
    {"id": "N2_1", "x": 59, "y": 178, "kind": "pinned"},
    {"id": "N2_2", "x": 26, "y": 193, "kind": "pinned"},
    {"id": "N2_3", "x": 14, "y": 262, "kind": "pinned"},
    {"id": "N2_4", "x": 40, "y": 245, "kind": "pinned"},
    {"id": "N2_5", "x": 13, "y": 295, "kind": "pinned"},
    {"id": "R_JamStack", "x": 30, "y": 246, "kind": "rebirth"},
]
B.d["crumbs"] = [
    {"id": "G2a", "x": 21.5, "y": 191},
    {"id": "G2b", "x": 32, "y": 243},
    {"id": "G2c", "x": 11.5, "y": 280},
]

# obstacles (bot sections): start rest -> goal rest
allr = {}
for z in (P, A, B):
    for r in z.d["rests"]:
        allr[r["id"]] = r; allr[z.d["name"] + "." + r["id"]] = r
for z in (P, A, B): z.allrests = allr
P.obstacle("c1", "hearth", "coffee", [[-45, 2.9], [-39, 3.1]], mode="pinned", chairx=-45)
P.obstacle("c2", "coffee", "floor", [[-39, 5.5], [-30, 2.9], [-6, 2.9]], eaten=[1])
P.obstacle("c3", "floor", "step2", [[-6, 2.9], [-2, 6.9], [2, 10.9]], chairx=-6, eaten=[1, 2])
P.obstacle("c4", "step2", "counter", [[2, 10.9], [10, 13], [20, 8.9]], chairx=2, eaten=[1, 2, 3])
P.obstacle("c5", "counter", "counter", [[20, 8.9], [52, 8.9]], chairx=20, eaten=[1, 2, 3, 4])
def chainpath(z, start, goal):
    R = z.allrests; r = R[start]; pts = []
    for _ in range(60):
        pts.append([(r["x0"] + r["x1"]) / 2, r["y"] + RH])
        if r["id"] == goal.split(".")[-1] or not r["next"]: break
        r = R[r["next"][0]]
    return pts
for oid, st, gl in (("1-1", "prologue.counter", "S5"), ("1-2", "S5", "CR1"), ("1-3", "CR1", "C1top"), ("1-4", "C1top", "hoodShelf"), ("1-5", "hoodShelf", "clockShelf"),
                    ("1-6", "clockShelf", "highShelf"), ("1-7", "highShelf", "drawer"), ("1-8", "drawer", "B7")):
    A.obstacle(oid, st, gl, chainpath(A, st, gl), chairx=33 if oid == "1-1" else None)
A.obstacle("1-9", "B7", "zone2.pantryFloor", [[26, 163.9], [31, 163], [40, 163], [49, 163], [58, 163], [64, 172], [58, 175.9]], chairx=26)
B.obstacle("2-2", "pantryFloor", "T4", [[59, 175.9], [52, 179.9], [44, 183.9], [36, 187.9], [28, 191.9]], chairx=59)
B.obstacle("2-3", "T4", "J3", [[28, 191.9], [38, 199.9], [46, 204.9], [55.5, 209.9], [66.5, 214.9]], chairx=28)
B.obstacle("2-4", "J3", "longShelf", [[66.5, 214.9], [58, 222], [45, 219.9]], chairx=66.5)
B.obstacle("2-5", "longShelf", "upperShelf", [[45, 219.9], [45, 218], [36, 224], [42, 228], [40, 243.9]], chairx=45)
B.obstacle("2-6", "upperShelf", "Jam6", [[28, 243.9], [24.5, 250.9], [21.5, 257.9], [17.5, 264.9], [21, 271.9], [17.25, 278.9], [13.5, 285.9]], chairx=28)
B.obstacle("2-7", "Jam6", "laundry", [[13.5, 285.9], [13, 294.4], [25, 296], [29, 303], [35, 310], [46, 310.9]], chairx=13.5)
for z in (P, A, B):
    if z.d["chair"] is None:
        r = z.d["rests"][0]; z.d["chair"] = [(r["x0"] + r["x1"]) / 2, r["y"] + RH]
    if z is not P: z.d.pop("cakes", None)
    z.write()
print("written")
