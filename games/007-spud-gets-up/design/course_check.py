# Designer quick check (no line of sight; the real checks are Fork/Checks via tools/offline.py): python3 design/course_check.py
import json, math, sys, itertools
import os; D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "shared", "Course") + "/"
POGO = {"wood": 6.3, "fabric": 6.3, "soil": 6.3, "metal": 7.2, "glass": 7.4, "wet": 7.4, "rot": 6.3, "spring": 6.3}
files = ["prologue", "zone1", "zone2"]
data = {f: json.load(open(D + f + ".json")) for f in files}
polys = []; rests = {}
for f, d in data.items():
    for p in d["polys"]: polys.append(dict(p, file=f))
    for r in d["rests"]: rests[f + "." + r["id"]] = dict(r, file=f)
err, warn = [], []
def ccw(pts):
    a = sum(pts[i][0]*pts[(i+1)%len(pts)][1]-pts[(i+1)%len(pts)][0]*pts[i][1] for i in range(len(pts)))
    return pts if a >= 0 else pts[::-1]
for f, d in data.items():
    ids = set()
    for p in d["polys"]:
        if p["id"] in ids: err.append(f"{f}.{p['id']} duplicate")
        ids.add(p["id"])
for p in polys:
    v = ccw(p["points"]); m = len(v)
    for k in range(m):
        a, b, c = v[k], v[(k+1)%m], v[(k+2)%m]
        if (b[0]-a[0])*(c[1]-b[1])-(b[1]-a[1])*(c[0]-b[0]) <= 1e-9: err.append(f"{p['id']} not convex")
    mw = 1e9
    for k in range(m):
        a, b = v[k], v[(k+1)%m]; L = math.hypot(b[0]-a[0], b[1]-a[1]); nx, ny = (b[1]-a[1])/L, -(b[0]-a[0])/L
        mw = min(mw, max(-(nx*(q[0]-a[0])+ny*(q[1]-a[1])) for q in v))
    if mw < 1.5 - 1e-6: err.append(f"{p['id']} {mw:.2f} thick")
    p["v"] = v
def seg_d(px, py, a, b):
    ex, ey = b[0]-a[0], b[1]-a[1]; t = max(0, min(1, ((px-a[0])*ex+(py-a[1])*ey)/(ex*ex+ey*ey)))
    return math.hypot(px-a[0]-ex*t, py-a[1]-ey*t)
def inside(v, x, y):
    return all((v[(k+1)%len(v)][0]-v[k][0])*(y-v[k][1])-(v[(k+1)%len(v)][1]-v[k][1])*(x-v[k][0]) >= 0 for k in range(len(v)))
def pd(a, b):
    best = 1e9
    for (A, B) in ((a, b), (b, a)):
        for q in A:
            if inside(B, *q): return 0
            best = min(best, min(seg_d(q[0], q[1], B[k], B[(k+1)%len(B)]) for k in range(len(B))))
    return best
def bbox(p): xs = [q[0] for q in p["v"]]; ys = [q[1] for q in p["v"]]; return min(xs), max(xs), min(ys), max(ys)
for p, q in itertools.combinations(polys, 2):
    d = pd(p["v"], q["v"])
    if 1e-3 < d < 0.6: warn.append(f"crack {d:.2f} {p['id']}/{q['id']}")
    a, b = bbox(p), bbox(q)
    yo = min(a[3], b[3]) - max(a[2], b[2])
    if yo > 1.0:
        gap = max(b[0]-a[1], a[0]-b[1])
        if 2 <= gap <= 5: warn.append(f"wedge gap {gap:.2f} across between {p['id']} and {q['id']}")
# ceilings over rests
for rid, r in rests.items():
    for p in polys:
        x0, x1, y0, y1 = bbox(p)
        if x1 > r["x0"]+0.5 and x0 < r["x1"]-0.5 and y0 > r["y"]+0.01:
            if y0 - r["y"] < 7: warn.append(f"ceiling {y0-r['y']:.1f} over rest {rid} ({p['id']})")
# ladder check (port of Course.validate)
pts, blk = [], []
for p in polys:
    v = p["v"]; m = len(v)
    for k in range(m):
        a, b = v[k], v[(k+1)%m]; ex, ey = b[0]-a[0], b[1]-a[1]; L = math.hypot(ex, ey); ny = -ex/L
        n = max(1, int(L // 1.5))
        for s in range(n+1):
            x, y = a[0]+ex*s/n, a[1]+ey*s/n
            (blk if (p["class"] != "grip" or ny < -0.7) else pts).append((x, y, p["id"]))
pts.sort(key=lambda t: (t[1], t[0]))
free = [all((x-bx)**2+(y-by)**2 >= 81*0.25 for bx, by, _ in blk) for x, y, _ in pts]
low = [0]*len(pts); flagged = set()
for i, (x, y, pid) in enumerate(pts):
    low[i] = y if free[i] else 1e9
    if free[i]:
        for j in range(i):
            if free[j] and low[j] < low[i]:
                qx, qy, _ = pts[j]
                if y-qy > 0.5 and (x-qx)**2+(y-qy)**2 < 81: low[i] = low[j]
    if free[i] and y-low[i] > 15 and pid not in flagged:
        flagged.add(pid); err.append(f"LADDER {y-low[i]:.1f} up to {pid} ({x:.1f},{y:.1f})")
# reach: R1 next and R3 skips (rest-to-rest, ignores line of sight)
def surf_under(r):
    for p in polys:
        x0, x1, y0, y1 = bbox(p)
        if abs(y1 - r["y"]) < 0.01 and x0 <= (r["x0"]+r["x1"])/2 <= x1: return p["surface"]
    return "wood"
def full(rid, f): return rid if "." in rid else f + "." + rid
grip_pts = [(x, y, pid) for (x, y, pid), fr in zip(pts, [True]*len(pts))]
for rid, r in rests.items():
    f = r["file"]; nxt = {full(n, f) for n in r["next"]}
    sc = {full(s["to"], data[ff]["name"]) for ff in files for s in data[ff]["shortcuts"] if full(s["from"], ff) == rid}
    bx0, bx1 = r["x0"]+1.5, max(r["x0"]+1.5, r["x1"]-1.5)
    by0 = r["y"]+2.9; by1 = by0 + POGO.get(surf_under(r), 6.3)
    def dist(x, y, top):
        dx = max(bx0-x, 0, x-bx1); dy = max((by1 if top else by0)-y, 0, y-(by1 if top else by0)) if False else max(by0-y, 0, y-(by1 if top else by0))
        return math.hypot(dx, dy)
    for qid, q in rests.items():
        if qid == rid or q["y"] <= r["y"] + 0.5: continue
        # grip points on or just under q's top
        cand = [(x, y) for x, y, pid in pts if q["x0"]-1.6 <= x <= q["x1"]+1.6 and q["y"]-1.6 <= y <= q["y"]+0.01]
        if not cand: continue
        dmin_plain = min(math.hypot(max(bx0-x, 0, x-bx1), max(by0-y, 0, y-by0)) for x, y in cand)
        dmin_pogo = min(dist(x, y, True) for x, y in cand)
        if qid in nxt:
            if dmin_plain > 9 and dmin_pogo > 9: warn.append(f"R1? next {qid} from {rid}: needs a fling ({dmin_plain:.1f} plain)")
        elif qid not in sc and dmin_pogo <= 9:
            err.append(f"SKIP? {rid} -> {qid} ({'plain' if dmin_plain <= 9 else 'pogo'} {min(dmin_plain, dmin_pogo):.1f})")
for e in err: print("ERROR", e)
for w in warn: print("warn ", w)
print(f"{len(polys)} polys, {len(rests)} rests, {len(err)} errors, {len(warn)} warnings")
