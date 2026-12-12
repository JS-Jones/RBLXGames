"""K.O. Nozzle v2 silhouette study (owner close-up reference). Roblox frame: +Y up, faces -Z, studs.
Usage: python3 nozzle_sdf.py RES POSE OUT.pkl [x0,x1,y0,y1,z0,z1 crop]   (POSE = crawl | punch)
Each key in the output is one material group: (verts, tris). Primitive numbers here feed style.md."""
import sys, pickle
import numpy as np
from skimage.measure import marching_cubes

def L(v): return np.sqrt((v * v).sum(-1))
def sph(p, c, r): return L(p - np.array(c, float)) - r
def ell(p, c, r):
    q = (p - np.array(c, float)) / np.array(r, float); k0 = L(q); k1 = L(q / np.array(r, float))
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def cap(p, a, b, r, r2=None):
    a = np.array(a, float); b = np.array(b, float); pa = p - a; ba = b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1); rr = r if r2 is None else r + (r2 - r) * h
    return L(pa - h[..., None] * ba) - rr
def cyl(p, a, b, r):
    a = np.array(a, float); b = np.array(b, float); ba = b - a; pa = p - a
    baba = ba @ ba; paba = pa @ ba
    x = L(pa * baba - ba * paba[..., None]) - r * baba
    y = np.abs(paba - baba * 0.5) - baba * 0.5
    x2, y2 = x * x, y * y * baba
    d = np.where(np.maximum(x, y) < 0, -np.minimum(x2, y2), np.where(x > 0, x2, 0) + np.where(y > 0, y2, 0))
    return np.sign(d) * np.sqrt(np.abs(d)) / baba
def rbox(p, c, b, r):
    q = np.abs(p - np.array(c, float)) - np.array(b, float) + r
    return L(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def U(ds, k):
    d = ds[0]
    for x in ds[1:]: d = smin(d, x, k)
    return d
def rotx(p, piv, deg):
    """Rotate points about the X axis through piv (right-hand rule; + takes -Z toward +Y = nose up)."""
    a = np.radians(deg); q = p - np.array(piv, float)
    y = q[..., 1] * np.cos(a) - q[..., 2] * np.sin(a); z = q[..., 1] * np.sin(a) + q[..., 2] * np.cos(a)
    return np.stack([q[..., 0], y, z], -1) + np.array(piv, float)
def roty(p, piv, deg):
    a = np.radians(deg); q = p - np.array(piv, float)
    x = q[..., 0] * np.cos(a) + q[..., 2] * np.sin(a); z = -q[..., 0] * np.sin(a) + q[..., 2] * np.cos(a)
    return np.stack([x, q[..., 1], z], -1) + np.array(piv, float)

# ---- pivots (crawl pose) ----
AXLE = (0, 2.4, 7.5)
NECK = (0, 12.4, -10.4)
HEADC = np.array([0, 15.0, -12.5])
HS = 1.12  # head scale: head width ~1/3 of the shoulder span
HIP = (0, 9.8, 4.4)
def SH(s): return (s * 5.0, 11.9, -9.7)
def EL(s): return (s * 4.95, 7.2, -10.6)
def WR(s): return (s * 4.6, 3.1, -11.6)

def polyline_dist(x, y, pts, w0, w1):
    pts = np.array(pts, float); seg = pts[1:] - pts[:-1]; ln = np.sqrt((seg ** 2).sum(1)); tot = ln.sum()
    best = np.full(x.shape, 9.0); acc = 0
    for (ax, ay), (dx, dy), l in zip(pts[:-1], seg, ln):
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (l * l), 0, 1)
        d = np.sqrt((x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2)
        w = w0 + (w1 - w0) * (acc + t * l) / tot
        best = np.minimum(best, d - w); acc += l
    return best

def _spiral(cx, cy, r0, r1, a0, a1, n=24):
    t = np.linspace(0, 1, n); a = np.radians(a0 + (a1 - a0) * t); r = r0 + (r1 - r0) * t
    return list(zip(cx + r * np.cos(a), cy + r * np.sin(a)))

# Our own tribal-curl face mark (head-local face plane: x across, his left = -x; y up; 0,0 = between the eyes).
# Each stroke: (points, width at start, width at end); strokes start bold at the brow and taper to points.
MARK = [
    (_spiral(-1.2, 1.0, 0.62, 0.18, -95, 250), 0.11, 0.025),            # main curl: up from the brow tail, spiralling in
    (_spiral(-0.85, 0.15, 0.5, 0.58, 20, 125, 14) + _spiral(-1.0, 1.0, 0.3, 0.12, 280, 130, 10)[1:], 0.09, 0.02),  # inner hook over the brow
    (_spiral(-2.35, 0.2, 0.75, 0.6, 10, 75, 12), 0.085, 0.015),         # temple flame, sweeping up and back
    (_spiral(-1.9, -0.55, 0.45, 0.35, 150, 95, 8), 0.06, 0.015),        # small counter-curl at the outer eye corner
]

def head(p):
    """Head in local coords (centre HEADC). Returns (skin sdf, mark sdf, eye-white, iris, tooth)."""
    q = (p - HEADC) / HS
    h = [ell(q, (0, 0.3, 0.1), (1.95, 2.15, 2.15)),            # shaved dome
         ell(q, (0, -0.8, -0.75), (1.72, 1.6, 1.45)),          # face mass
         rbox(q, (0, -1.7, -0.6), (1.62, 0.85, 1.35), 0.7),    # square jaw
         ell(q, (0, 0.4, -1.9), (1.45, 0.3, 0.4)),           # heavy brow ridge
         ell(q, (-0.58, 0.3, -2.02), (0.62, 0.28, 0.32)), ell(q, (0.58, 0.3, -2.02), (0.62, 0.28, 0.32)),  # scowl knots
         cap(q, (0, 0.0, -2.05), (0, -0.6, -2.32), 0.22),      # nose bridge
         ell(q, (0, -0.78, -2.28), (0.66, 0.36, 0.36)),        # broad nose
         ell(q, (-0.42, -0.84, -2.12), (0.3, 0.27, 0.28)), ell(q, (0.42, -0.84, -2.12), (0.3, 0.27, 0.28)),  # wings
         ell(q, (0, -1.27, -2.04), (0.74, 0.19, 0.27)),        # upper lip
         ell(q, (0, -1.54, -1.98), (0.68, 0.2, 0.27)),         # lower lip
         rbox(q, (0, -2.12, -1.7), (0.7, 0.42, 0.42), 0.36),   # square chin
         ell(q, (-1.12, -0.32, -1.6), (0.45, 0.32, 0.36)), ell(q, (1.12, -0.32, -1.6), (0.45, 0.32, 0.36)),  # cheekbones
         ell(q, (-1.93, -0.2, 0.05), (0.2, 0.48, 0.32)), ell(q, (1.93, -0.2, 0.05), (0.2, 0.48, 0.32))]      # ears
    d = U(h, 0.22)
    sockets = np.minimum(ell(q, (-0.7, 0.02, -2.02), (0.42, 0.19, 0.3)), ell(q, (0.7, 0.02, -2.02), (0.42, 0.19, 0.3)))
    d = np.maximum(d, -sockets)
    d = np.maximum(d, -cap(q, (-0.66, -1.41, -2.32), (0.66, -1.41, -2.32), 0.045))   # mouth line
    d = np.maximum(d, -np.minimum(ell(q, (-0.3, -0.95, -2.3), (0.13, 0.08, 0.1)), ell(q, (0.3, -0.95, -2.3), (0.13, 0.08, 0.1))))
    white = np.minimum(ell(q, (-0.7, -0.01, -1.82), (0.27, 0.095, 0.17)), ell(q, (0.7, -0.01, -1.82), (0.27, 0.095, 0.17)))
    iris = np.minimum(sph(q, (-0.68, 0.0, -1.93), 0.1), sph(q, (0.68, 0.0, -1.93), 0.1))
    tooth = rbox(q, (-0.24, -1.41, -2.27), (0.12, 0.11, 0.06), 0.03)
    m2 = np.min([polyline_dist(q[..., 0], q[..., 1], pts, a, b) for pts, a, b in MARK], 0)
    mark = np.maximum(np.maximum(np.maximum(-d - 0.02, d - 0.035), m2), q[..., 2] + 0.3)
    return d * HS, mark * HS, white * HS, iris * HS, tooth * HS

def arm(p, s, gloved):
    S, E, W = SH(s), EL(s), WR(s)
    a = [ell(p, (s * 5.35, 11.6, -9.7), (2.05, 2.0, 2.1)),               # deltoid cap
         cap(p, S, E, 1.7, 1.35),                                       # upper arm
         ell(p, (s * 4.85, 9.4, -11.05), (1.3, 2.0, 1.15)),             # biceps (front)
         ell(p, (s * 5.55, 9.6, -9.0), (1.25, 2.3, 1.3)),               # triceps long head (back)
         ell(p, (s * 5.95, 10.2, -9.6), (0.9, 1.6, 1.0)),               # triceps lateral head
         cap(p, E, W, 1.45, 0.95),                                      # forearm
         ell(p, (s * 4.65, 6.2, -11.25), (1.25, 1.8, 1.15)),            # flexors
         ell(p, (s * 5.45, 6.8, -10.75), (1.0, 1.7, 1.0))]              # brachioradialis
    for k, (y0, y1, dx) in enumerate(((6.9, 3.6, -0.5), (6.2, 3.4, 0.1), (5.6, 3.8, 0.55))):  # forearm veins
        x = s * (4.7 + dx); a.append(cap(p, (x, y0, -11.0 - 0.25 * k + 0.6), (x * 0.99, y1, -11.65 - 0.1 * k + 0.6), 0.09))
    if not gloved:
        a += [ell(p, (s * 4.5, 2.65, -12.45), (1.0, 0.4, 1.3)),          # flat hand
              cap(p, (s * 4.5, 2.6, -12.7), (s * 4.5, 2.55, -13.6), 0.32), # fingers
              cap(p, (s * 3.65, 2.7, -12.1), (s * 3.45, 2.6, -12.9), 0.26)]  # thumb
    return U(a[:8], 0.5) if gloved else smin(U(a[:8], 0.5), U(a[8:], 0.15), 0.15)

def glove(p, s):
    W = np.array(WR(s)); c = W + np.array([s * -0.1, -0.5, -1.0])
    g = [ell(p, c, (1.45, 1.25, 1.75)), ell(p, c + np.array([s * -1.15, 0.25, 0.35]), (0.55, 0.55, 0.85)),
         cap(p, W + np.array([0, 0.2, 0.2]), W + np.array([0, -0.2, -0.3]), 1.2)]
    return U(g, 0.25)

def body(p):
    S = []
    for s in (-1, 1):
        S += [ell(p, (s * 2.2, 10.0, -10.6), (2.3, 1.6, 1.15)),     # pecs
              ell(p, (s * 2.3, 12.8, -9.5), (2.3, 1.3, 2.0)),       # traps
              ell(p, (s * 3.4, 10.0, -7.7), (2.0, 2.2, 2.0)),       # lats / shoulder blades
              ell(p, (s * 3.3, 8.4, -6.4), (1.6, 1.8, 1.6))]        # serratus / obliques
    S += [ell(p, (0, 10.3, -9.4), (4.0, 2.3, 1.9)),                  # chest
          cap(p, (0, 11.8, -10.0), (0, 13.6, -11.8), 1.75)]          # thick neck
    return U(S, 0.7)

def legs(p):
    S = []
    for s in (-1, 1):
        S += [ell(p, (s * 3.0, 9.8, 4.6), (2.5, 2.6, 2.5)),          # glutes round the motor
              cap(p, (s * 3.3, 9.6, 4.6), (s * 4.3, 3.9, 7.0), 2.5, 1.8),  # thighs
              ell(p, (s * 4.05, 7.2, 4.6), (1.9, 2.6, 1.8)),         # quads
              ell(p, (s * 3.75, 7.5, 6.6), (1.7, 2.3, 1.7)),         # hamstrings
              cap(p, (s * 4.3, 3.9, 7.0), (s * 4.5, 2.9, 7.5), 1.6)]  # knee onto the hub
    return U(S, 0.7)

def vac(p, P):
    """Vacuum parts. P = dict of node transforms already applied by caller."""
    out = {}
    B0, B1 = (0, 5.6, -3.0), (0, 12.0, -4.3)                         # clear bin axis (tilted forward)
    out['bin'] = cyl(p, B0, B1, 3.7)
    out['dust'] = np.maximum(cyl(p, B0, B1, 3.5), p[..., 1] - 9.4)
    out['chrome'] = cyl(p, B0, (0, 12.2, -4.35), 1.5)               # inner shroud
    cones = [cyl(p, (0, 12.3, -4.4), (0, 13.0, -4.45), 3.75)]          # cone base plate
    for i, a in enumerate(np.linspace(0, 2 * np.pi, 10)[:-1]):
        c = (np.cos(a) * 2.75, 12.9, -4.45 + np.sin(a) * 2.75)
        cones.append(cap(p, c, (c[0], 15.0, c[2]), 0.85, 0.45))
    for a in np.linspace(0, 2 * np.pi, 5)[:-1]:
        c = (np.cos(a + 0.4) * 1.05, 12.9, -4.45 + np.sin(a + 0.4) * 1.05)
        cones.append(cap(p, c, (c[0], 15.7, c[2]), 0.68, 0.4))
    out['gun'] = U(cones, 0.08)
    out['copper'] = np.minimum(cyl(p, (0, 11.9, -4.25), (0, 12.35, -4.4), 3.85),          # bin ring
                               cyl(p, (0, 12.4, 6.4), (0, 12.4, 7.1), 3.25))              # motor ring
    motor = cyl(p, (0, 12.4, -1.5), (0, 12.4, 6.5), 3.1)
    handle = U([cap(p, (0, 15.2, -2.0), (0, 18.6, -1.6), 0.6), cap(p, (0, 18.9, -1.2), (0, 18.9, 3.6), 0.7),
                cap(p, (0, 18.6, 4.0), (0, 15.2, 4.6), 0.6)], 0.35)
    collar = cyl(p, (0, 8.6, -12.75), (0, 11.9, -12.4), 0.92 + 0.12 * np.sign(np.sin(p[..., 1] * 9)))
    out['gun'] = np.minimum.reduce([out['gun'], motor, handle, collar])
    out['vent'] = cyl(p, (0, 12.4, 7.0), (0, 12.4, 7.3), 2.65)
    out['vent'] = np.maximum(out['vent'], -(np.abs(np.sin(np.arctan2(p[..., 1] - 12.4, p[..., 0]) * 9)) - 0.5) * 0.3)
    out['red'] = np.minimum(rbox(p, (0, 18.05, -0.9), (0.22, 0.5, 0.32), 0.1),
                            ell(p, (0, 5.4, -13.95), (0.3, 0.55, 0.22)))
    out['wand'] = cyl(p, (0, 8.8, -12.8), (0, 3.2, -13.4), 0.62)
    return out

def floorhead(p):
    out = {}
    out['gun'] = np.minimum.reduce([rbox(p, (0, 1.35, -12.8), (6.2, 1.0, 0.95), 0.45),
                                   cyl(p, (0, 3.6, -13.35), (0, 2.3, -13.4), 0.82),
                                   cyl(p, (-6.25, 1.2, -14.25), (-5.85, 1.2, -14.25), 1.25),
                                   cyl(p, (5.85, 1.2, -14.25), (6.25, 1.2, -14.25), 1.25),
                                   rbox(p, (0, 0.35, -14.9), (6.2, 0.33, 0.55), 0.15)])
    roll = cyl(p, (-5.85, 1.2, -14.25), (5.85, 1.2, -14.25), 1.08)
    stripe = np.sin(np.arctan2(p[..., 1] - 1.2, p[..., 2] + 14.25) * 2 + p[..., 0] * 1.3) > 0.45
    out['brushA'] = np.where(stripe, 9.0, roll)
    out['brushB'] = np.where(stripe, roll, 9.0)
    out['led'] = np.min([rbox(p, (x, 0.42, -15.42), (0.38, 0.16, 0.08), 0.06) for x in (-3.2, 0, 3.2)], 0)
    return out

def wheels(p):
    out = {'gun': np.min([cyl(p, (s * 3.5, 2.4, 7.5), (s * 6.1, 2.4, 7.5), 2.4) for s in (-1, 1)], 0),
           'copper': np.min([cyl(p, (s * 6.0, 2.4, 7.5), (s * 6.25, 2.4, 7.5), 2.05) for s in (-1, 1)], 0),
           'chrome': np.min([cyl(p, (s * 6.1, 2.4, 7.5), (s * 6.35, 2.4, 7.5), 1.45) for s in (-1, 1)], 0)}
    return out

POSES = {
    'crawl': dict(legs=0, hip=0, neck=0, sh=(0, 0), el=(0, 0), wand=0, gloves=False),
    # rear-up punch: thighs to vertical on the axle (+23), torso up on the hip (+45: total 68),
    # right arm in the peek-a-boo guard, left arm (his lead) jabbing straight at the camera side
    'punch': dict(legs=23, hip=45, neck=-55, sh=(-65, 22), el=(150, 0), wand=-68, gloves=True),
}

def evaluate(p, pose):
    P = POSES[pose]
    out = {}
    def put(k, v): out[k] = np.minimum(out[k], v) if k in out else v
    for k, v in wheels(p).items(): put(k, v)
    pl_ = rotx(p, AXLE, -P['legs'])                      # legs space (thighs pivot on the wheel axle)
    pb = rotx(pl_, HIP, -P['hip'])                       # torso space (pivots on the hip)
    sk = smin(body(pb), legs(pl_), 0.6)
    ph = rotx(pb, NECK, -P['neck'])
    hs, mark, white, iris, tooth = head(ph)
    sk = smin(sk, hs, 0.45)
    for i, s in enumerate((1, -1)):                      # index 0 = right arm (+X), 1 = left arm (-X)
        pa = rotx(pb, SH(s), -P['sh'][i])
        pe = rotx(pa, EL(s), -P['el'][i])
        cut = (pa - np.array(EL(s)))[..., 1]
        a_ = np.where(cut > 0, arm(pa, s, P['gloves']), arm(pe, s, P['gloves']))
        sk = smin(sk, a_, 0.5)
        if P['gloves']: put('glove', glove(pe, s))
    v = vac(pb, P)
    pw = rotx(pb, (0, 11.9, -12.4), -P['wand'])
    vw = vac(pw, P)
    v['chrome'] = np.minimum(v['chrome'], vw['wand']); del v['wand']
    v['red'] = np.minimum(rbox(pb, (0, 18.05, -0.9), (0.22, 0.5, 0.32), 0.1), ell(pw, (0, 5.4, -13.95), (0.3, 0.55, 0.22)))
    for k, x in v.items(): put(k, x)
    for k, x in floorhead(pw).items(): put(k, x)
    sk = np.maximum(sk, -cyl(pb, (0, 5.6, -3.0), (0, 12.0, -4.3), 3.6))   # bin window through the skin
    put('skin', sk); put('mark', mark); put('white', white); put('iris', iris); put('tooth', tooth)
    pl = [rbox(p, (-12, 3.9, -14), (1, 1, 0.5), 0.05), rbox(p, (-12, 5.6, -14), (0.65, 0.65, 0.65), 0.05),
          rbox(p, (-12.5, 1.0, -14), (0.5, 1, 0.5), 0.05), rbox(p, (-11.5, 1.0, -14), (0.5, 1, 0.5), 0.05),
          rbox(p, (-13.5, 3.9, -14), (0.5, 1, 0.5), 0.05), rbox(p, (-10.5, 3.9, -14), (0.5, 1, 0.5), 0.05)]
    put('pl', np.min(pl, 0))
    return out

COL = {'skin': (0.55, 0.33, 0.21), 'glove': (0.86, 0.14, 0.16), 'bin': (0.80, 0.90, 0.92), 'dust': (0.55, 0.53, 0.5),
       'gun': (0.29, 0.30, 0.33), 'chrome': (0.80, 0.82, 0.86), 'copper': (0.75, 0.41, 0.22), 'red': (0.86, 0.14, 0.16),
       'vent': (0.12, 0.12, 0.13), 'brushA': (0.75, 0.41, 0.22), 'brushB': (0.14, 0.13, 0.14), 'led': (1, 0.97, 0.88),
       'mark': (0.12, 0.08, 0.07), 'white': (0.62, 0.55, 0.5), 'iris': (0.12, 0.07, 0.05), 'tooth': (1.0, 0.77, 0.22),
       'pl': (0.25, 0.55, 0.95)}

def build(res, pose, crop=None):
    tall = pose != 'crawl'
    xs = np.arange(-14.5, 8, res); ys = np.arange(-0.3, 31 if tall else 20.5, res); zs = np.arange(-17, 20 if tall else 11, res)
    if crop:  # (x0, x1, y0, y1, z0, z1): a fine grid round the head for close-ups
        xs, ys, zs = np.arange(crop[0], crop[1], res), np.arange(crop[2], crop[3], res), np.arange(crop[4], crop[5], res)
    Y, Z = np.meshgrid(ys, zs, indexing='ij'); fields = {}
    for i, x in enumerate(xs):
        o = evaluate(np.stack([np.full_like(Y, x), Y, Z], -1), pose)
        for k, v in o.items():
            fields.setdefault(k, np.zeros((len(xs), len(ys), len(zs)), np.float32))[i] = v
    meshes = {}
    for k, f in fields.items():
        if f.min() > 0: continue
        v, t, _, _ = marching_cubes(f, 0, spacing=(res, res, res))
        meshes[k] = (v + [xs[0], ys[0], zs[0]], t[:, ::-1])
    return meshes

if __name__ == '__main__':
    crop = [float(x) for x in sys.argv[4].split(',')] if len(sys.argv) > 4 else None
    m = build(float(sys.argv[1]), sys.argv[2], crop)
    v = np.vstack([v for k, (v, t) in m.items() if k != 'pl'])
    print(sys.argv[2], 'bbox', v.min(0).round(1), v.max(0).round(1), 'tris', sum(len(t) for _, t in m.values()))
    pickle.dump(m, open(sys.argv[3], 'wb'))
