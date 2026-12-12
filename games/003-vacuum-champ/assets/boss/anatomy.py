"""K.O. Nozzle skin: realistic bodybuilder anatomy as an SDF tree (crawl pose, Roblox frame, studs).

Proportions: a human head (4.6 tall, 3.4 wide, about 1/3.8 of the 13-stud shoulder span), straight push-up arms with
3-head deltoids, a horseshoe triceps, biceps and brachialis, a forearm with flexors / extensors / brachioradialis and
flat hands on the floor head, huge traps and lats, and kneeling thighs (quads, hamstrings, glutes) on wheel fenders.
"""
import numpy as np

import sdf
from sdf import V, Leaf, Union, Cut, F, nrm

# ---------------- pivots (crawl pose) ----------------
AXLE = V(0, 2.4, 7.5)
HIP = V(0, 9.8, 4.4)
NECK = V(0, 12.4, -10.4)      # = BossRig.Joints (gameplay) pivots
HEADC = V(0, 14.6, -13.0)
HS = V(0.88, 0.94, 0.94)          # head-local unit -> studs
INLET = V(0, 11.9, -12.4)


def SH(s): return V(5.0 * s, 11.9, -9.7)
def EL(s): return V(4.95 * s, 7.2, -10.6)
def WR(s): return V(4.6 * s, 3.05, -11.75)
def TIP(s): return V(4.5 * s, 2.55, -14.4)


# ---------------- primitive leaves ----------------
def E(c, r):
    c, r = V(c), V(r)
    return Leaf(lambda p: sdf.ell(p, c, r), c, float(r.max()))


def M(a, b, r1, r2, up=(0, 0, -1), bulge=0.0):
    a, b = V(a), V(b)
    hl = float(np.linalg.norm(b - a)) / 2
    return Leaf(lambda p: sdf.mus(p, a, b, r1, r2, up, bulge), (a + b) / 2, max(hl * (1 + abs(bulge)), r1, r2))


def C(a, b, r, r2=None):
    a, b = V(a), V(b)
    return Leaf(lambda p: sdf.cap(p, a, b, r, r2), (a + b) / 2, float(np.linalg.norm(b - a)) / 2 + max(r, r2 or 0))


def B(c, b, r):
    c, b = V(c), V(b)
    return Leaf(lambda p: sdf.rbox(p, c, b, r), c, float(np.linalg.norm(b)))


def S_(c, r):
    c = V(c)
    return Leaf(lambda p: sdf.sph(p, c, r), c, r)


# ---------------- head (head-local units, mapped by HS) ----------------
def _hl(fn_leaf):
    """Wrap a head-local leaf so it evaluates in world space."""
    def f(p):
        return fn_leaf.fn((p - HEADC) / HS) * F(HS.min())
    return Leaf(f, HEADC + fn_leaf.c * HS, fn_leaf.r * float(HS.max()))


def _mirror(fn, *args):
    out = []
    for s in (-1, 1):
        out.append(fn(s, *args))
    return out


def head_local_tree():
    lb = 0.03  # his left brow (-x) sits a touch higher
    masses = Union([
        E((0, 0.3, 0.18), (1.88, 2.0, 2.14)),                        # cranium
        E((0, -0.55, -0.85), (1.62, 1.55, 1.35)),                   # face mass
        B((0, -1.5, -0.45), (1.5, 0.72, 1.3), 0.55),                # jaw block
        E((0, -1.18, -1.62), (1.02, 0.62, 0.62)),                   # muzzle (maxilla / teeth)
        C((0, -1.6, 0.5), (0, -3.6, 1.55), 1.5),                    # neck stub (tucked into the torso)
    ], 0.3)
    feats = []
    for s in (-1, 1):
        dy = lb if s < 0 else 0.0
        feats += [
            M((s * 0.15, 0.36 + dy, -2.02), (s * 1.3, 0.5 + dy, -1.55), 0.26, 0.3, (0, 1, 0)),     # brow ridge
            E((s * 0.42, 0.24 + dy, -2.06), (0.36, 0.2, 0.22)),                                    # scowl knot (inner brow pulled down)
            M((s * 0.82, -0.32, -1.88), (s * 1.75, -0.05, -0.75), 0.3, 0.32, (0, 1, 0)),           # cheekbone arch
            E((s * 0.82, -0.92, -1.72), (0.42, 0.45, 0.36)),                                       # cheek pad (nasolabial)
            E((s * 1.42, -1.0, -0.72), (0.38, 0.72, 0.6)),                                         # masseter
            E((s * 1.92, -0.12, 0.12), (0.17, 0.5, 0.32)),                                         # ear
            E((s * 0.62, -1.98, -1.48), (0.42, 0.36, 0.38)),                                       # jaw corner of the chin
        ]
    feats += [
        C((0, 0.12, -2.05), (0, -0.52, -2.3), 0.17, 0.21),          # nose bridge
        E((0, -0.72, -2.33), (0.4, 0.3, 0.3)),                      # nose ball
        E((-0.36, -0.8, -2.15), (0.27, 0.24, 0.26)), E((0.36, -0.8, -2.15), (0.27, 0.24, 0.26)),   # broad wings
        E((0, -1.2, -2.16), (0.62, 0.17, 0.24)),                    # upper lip
        E((0, -1.5, -2.1), (0.56, 0.18, 0.24)),                     # lower lip
        B((0, -2.02, -1.55), (0.6, 0.36, 0.4), 0.3),                # square chin
    ]
    face = Union([masses, Union(feats, 0.14)], 0.16)
    cuts = Union([
        E((-0.68, 0.0 + lb, -2.0), (0.46, 0.2, 0.36)), E((0.68, 0.0, -2.0), (0.46, 0.2, 0.36)),         # orbits (narrow: a squint)
        E((-0.26, -0.92, -2.3), (0.12, 0.07, 0.11)), E((0.26, -0.92, -2.3), (0.12, 0.07, 0.11)),         # nostrils
        E((0, -1.35, -2.34), (0.6, 0.035, 0.2)), C((-0.6, -1.37, -2.28), (-0.66, -1.4, -2.2), 0.03), C((0.6, -1.37, -2.28), (0.66, -1.4, -2.2), 0.03),  # mouth slit
        E((-2.06, -0.1, 0.12), (0.05, 0.22, 0.13)), E((2.06, -0.1, 0.12), (0.05, 0.22, 0.13)),           # ear bowls (shallow)
    ], 0)
    face = Cut(face, cuts, 0.07)
    temples = Union([E((-1.8, 0.45, -1.1), (0.22, 0.45, 0.5)), E((1.8, 0.45, -1.1), (0.22, 0.45, 0.5))], 0)
    face = Cut(face, temples, 0.3)
    eyes = Union([S_((-0.68, -0.02 + lb, -1.73), 0.27), S_((0.68, -0.02, -1.73), 0.27)], 0)
    lids = []
    for s, dy in ((-1, lb), (1, 0.0)):
        c = V(s * 0.68, -0.02 + dy, -1.73)
        # upper lid: a shell over the eyeball, its edge level across the top of the iris (hard stare)
        lids.append(Leaf(lambda p, c=c: np.maximum(np.maximum(sdf.sph(p, c, 0.315), -sdf.sph(p, c, 0.2)),
                                                    -(p[:, 1] - (c[1] + 0.055))), c, 0.33))
        lids.append(Leaf(lambda p, c=c: np.maximum(np.maximum(sdf.sph(p, c, 0.3), -sdf.sph(p, c, 0.2)),
                                                    (p[:, 1] - (c[1] - 0.12))), c, 0.33))
    tooth = B(TOOTH_LOCAL, TOOTH_HALF, 0.025)
    return Union([Union([face, Union(lids, 0)], 0.03), eyes, tooth], 0)


def eye_centres():
    return [HEADC + V(s * 0.68, -0.02 + (0.03 if s < 0 else 0), -1.73) * HS for s in (-1, 1)]


TOOTH_LOCAL = V(-0.22, -1.31, -2.2)
TOOTH_HALF = V(0.09, 0.08, 0.07)


def head_tree():
    t = head_local_tree()

    def f(p):
        q = (p - HEADC) / HS
        lo, hi = q.min(0), q.max(0)
        v = sdf._ev(t, q, (lo + hi) / 2, float(np.linalg.norm(hi - lo)) / 2, 0.45)
        return (np.full(len(p), sdf.FAR, F) if v is None else v) * F(HS.min())
    return Leaf(f, HEADC + t.c * HS, t.r * float(HS.max()))


# ---------------- torso ----------------
def torso_tree():
    parts = [
        E((0, 10.4, -8.3), (3.3, 2.3, 3.6)),                         # ribcage
        E((0, 11.9, -5.6), (3.1, 1.3, 2.4)),                         # upper back under the cone plate
        C((0, 11.7, -9.9), (0, 13.8, -12.0), 1.62),                  # thick neck
    ]
    for s in (-1, 1):
        parts += [
            M((s * 0.6, 9.3, -10.7), (s * 4.2, 10.7, -10.6), 0.8, 1.2, (0, -1, -0.4), -0.15),      # pec (flat slab, not a ball)
            M((s * 0.7, 13.8, -10.3), (s * 4.7, 12.8, -9.4), 1.05, 1.25, (0, 1, 0.2), -0.25),      # upper trap (shelf)
            M((s * 0.8, 14.7, -11.1), (s * 3.7, 13.1, -9.6), 0.95, 1.1, (0, 1, 0.3)),               # trap slope up the neck
            M((s * 0.6, 13.0, -8.4), (s * 3.6, 12.5, -6.6), 0.8, 1.1, (0, 1, 0)),                   # mid trap
            E((s * 2.55, 12.45, -6.9), (1.55, 0.72, 1.75)),                                         # shoulder blade
            M((s * 4.0, 10.8, -9.0), (s * 2.9, 10.7, -4.6), 1.0, 1.15, (s, -0.2, 0), -0.3),         # lat
            M((s * 1.25, 14.2, -11.9), (s * 0.4, 11.4, -12.1), 0.42, 0.4, (0, 0, -1)),              # neck cord (SCM)
        ]
        for i in range(3):                                                                           # serratus fingers
            parts.append(E((s * 3.45, 9.35 - 0.25 * i, -9.7 + 0.75 * i), (0.5, 0.42, 0.34)))
    return Union(parts, 0.45)


# ---------------- arms ----------------
def upper_arm_tree(s):
    S0, E0 = SH(s), EL(s)
    return Union([
        C(S0, E0 + V(0, 0.3, 0), 1.15, 0.85),                                                   # humerus core
        E((s * 5.3, 12.35, -9.8), (1.35, 1.12, 1.4)),                                           # deltoid cap
        M((s * 5.85, 12.9, -9.8), (s * 5.6, 9.4, -10.15), 1.02, 1.1, (s, 0, 0), -0.2),          # lateral deltoid
        M((s * 4.35, 12.85, -11.05), (s * 5.3, 9.7, -10.8), 1.0, 1.0, (0, 0, -1), -0.2),        # anterior deltoid
        M((s * 4.75, 12.9, -8.55), (s * 5.45, 9.8, -9.8), 0.95, 0.95, (0, 0, 1), -0.2),         # posterior deltoid
        M((s * 4.8, 10.7, -11.0), (s * 4.75, 7.9, -11.35), 0.95, 0.85, (0, 0, -1), 0.1),        # biceps
        M((s * 4.55, 11.7, -8.85), (s * 4.8, 7.95, -9.55), 1.05, 0.9, (0, 0, 1), -0.15),        # triceps long head
        M((s * 5.75, 11.5, -9.3), (s * 5.4, 8.3, -9.8), 0.95, 0.85, (s, 0, 0.5), -0.2),         # triceps lateral head
        M((s * 5.65, 9.6, -10.65), (s * 5.3, 7.4, -10.95), 0.62, 0.6, (s, 0, 0)),               # brachialis
        S_((s * 5.0, 7.35, -9.75), 0.48),                                                       # olecranon (elbow point)
        S_((s * 5.72, 7.55, -10.45), 0.36), S_((s * 4.3, 7.45, -10.45), 0.38),                  # epicondyles
    ], 0.38)


def forearm_tree(s):
    E0, W0 = EL(s), WR(s)
    hand = [
        B((s * 4.5, 2.66, -12.55), (0.78, 0.2, 0.78), 0.19),                                     # palm on the floor head
        E((s * 4.55, 2.8, -12.0), (0.72, 0.34, 0.5)),                                            # heel of the hand
    ]
    for i, (dx, ln) in enumerate(((-0.52, 1.25), (-0.17, 1.45), (0.18, 1.38), (0.52, 1.05))):     # index .. pinky (thumb inward)
        x = s * (4.55 + dx)
        kz = -13.25
        hand += [S_((x, 2.83, kz), 0.24),                                                        # knuckle
                 C((x, 2.78, kz), (x * 1.0, 2.6, kz - ln * 0.62), 0.21, 0.2),                    # proximal finger
                 C((x, 2.6, kz - ln * 0.62), (x, 2.48, kz - ln), 0.2, 0.17)]                    # distal finger over the cover
    hand += [C((s * 3.95, 2.82, -12.15), (s * 3.55, 2.62, -12.95), 0.27, 0.23),                  # thumb
             C((s * 3.55, 2.62, -12.95), (s * 3.42, 2.55, -13.45), 0.22, 0.19)]
    arm = Union([
        C(E0 + V(0, 0.2, 0), W0, 0.82, 0.5),                                                     # forearm core
        M((s * 5.75, 8.7, -10.95), (s * 4.25, 3.4, -12.0), 0.78, 0.72, (s, 0, -1), -0.4),         # brachioradialis
        M((s * 5.6, 7.1, -10.95), (s * 4.95, 3.3, -12.05), 0.72, 0.62, (s, 0, -1), -0.3),         # extensors
        M((s * 4.35, 7.3, -10.15), (s * 4.45, 3.3, -11.3), 0.88, 0.78, (-s, 0, 1), -0.35),        # flexors
        S_((s * 5.0, 7.35, -9.75), 0.42),                                                        # elbow point (overlap)
        E(W0 + V(0, 0.05, 0), (0.7, 0.42, 0.5)),                                                 # wrist
    ], 0.36)
    return Union([arm, Union(hand, 0.12)], 0.22)


# ---------------- legs ----------------
def legs_tree():
    parts = []
    for s in (-1, 1):
        K = V(s * 4.8, 5.15, 7.45)
        parts += [
            E((s * 2.9, 9.9, 4.4), (2.3, 2.5, 2.7)),                                           # hip / glute mass
            E((s * 2.6, 10.6, 6.1), (2.1, 1.9, 1.9)),                                          # glute
            C((s * 3.4, 9.3, 4.6), K + V(0, 0.4, -0.1), 1.95, 1.3),                              # femur core
            M((s * 3.55, 9.9, 2.6), (s * 4.55, 5.9, 6.2), 1.25, 1.15, (0, 0, -1), -0.1),        # rectus femoris
            M((s * 4.75, 9.4, 3.9), (s * 5.45, 5.6, 6.9), 1.35, 1.15, (s, 0, -0.3), -0.2),      # vastus lateralis
            M((s * 3.3, 7.6, 5.2), (s * 4.1, 5.3, 6.6), 1.05, 1.0, (-s, 0, -0.3), 0.35),        # vastus medialis
            M((s * 3.4, 9.7, 6.2), (s * 4.6, 5.9, 8.7), 1.25, 1.2, (0, 0, 1), -0.1),            # hamstrings
            M((s * 2.3, 9.2, 5.1), (s * 3.7, 5.8, 6.9), 0.95, 0.9, (-s, 0, 0)),                  # adductors
            E(K, (1.2, 0.85, 1.25)),                                                            # knee on the fender
            E(K + V(0, 0.25, -1.05), (0.65, 0.6, 0.35)),                                        # kneecap
        ]
    return Union(parts, 0.45)


# ---------------- whole skin ----------------
BIN_A, BIN_B = V(0, 5.6, -3.0), V(0, 12.0, -4.3)


def skin_tree():
    body = Union([torso_tree(), legs_tree()], 0.5)
    arms = [upper_arm_tree(s) for s in (-1, 1)] + [forearm_tree(s) for s in (-1, 1)]
    sk = Union([Union([body, arms[0], arms[1]], 0.45), arms[2], arms[3]], 0.3)
    sk = Union([sk, head_tree()], 0.35)
    window = Leaf(lambda p: sdf.cyl(p, BIN_A, BIN_B, 3.62), (BIN_A + BIN_B) / 2, 4.6)
    return Cut(sk, window, 0.12)


# ---------------- node regions (negative inside) ----------------
OV = 0.5


def _arm_up(s):
    return nrm(SH(s) - EL(s))


def r_head(p):
    n = nrm(HEADC - NECK)
    cut = NECK + n * 1.85
    return np.maximum(-sdf.plane(p, cut, n), sdf.sph(p, HEADC, 4.3))


def r_upper(p, s):
    return np.maximum.reduce([4.15 - s * p[:, 0], -sdf.plane(p, EL(s), _arm_up(s)),
                              sdf.cap(p, SH(s) + V(0, 1.2, 0), EL(s), 2.9)])


def r_fore(p, s):
    return np.maximum(sdf.plane(p, EL(s), _arm_up(s)), sdf.cap(p, EL(s), TIP(s), 2.6))


def r_legs(p):
    return 0.6 - p[:, 2]


def r_torso(p):
    return np.maximum.reduce([-r_head(p), -r_upper(p, -1), -r_upper(p, 1), -r_fore(p, -1), -r_fore(p, 1), -r_legs(p)])


REGIONS = {
    "Torso": r_torso, "Head": r_head, "Legs": r_legs,
    "UpperArmL": lambda p: r_upper(p, -1), "UpperArmR": lambda p: r_upper(p, 1),
    "ForearmL": lambda p: r_fore(p, -1), "ForearmR": lambda p: r_fore(p, 1),
}
PARENTS = {"Torso", "UpperArmL", "UpperArmR"}   # get a small inset near their boundary so children overlay cleanly
BBOX = {  # (lo, hi) crop for each skin node
    "Head": ((-2.6, 11.4, -15.6), (2.6, 17.5, -9.9)),
    "Torso": ((-5.6, 6.6, -13.6), (5.6, 15.4, 1.3)),
    "Legs": ((-7.0, 3.6, -0.2), (7.0, 13.2, 10.2)),
    "UpperArmL": ((-7.6, 6.2, -12.9), (-3.2, 14.6, -7.2)), "UpperArmR": ((3.2, 6.2, -12.9), (7.6, 14.6, -7.2)),
    "ForearmL": ((-7.0, 2.0, -15.0), (-2.8, 8.6, -9.0)), "ForearmR": ((2.8, 2.0, -15.0), (7.0, 8.6, -9.0)),
}


def node_field(tree, name):
    reg = REGIONS[name]

    def f(p):
        s = sdf.evaluate(tree, p)
        r = reg(p)
        if name in PARENTS:
            s = s + F(0.012) * np.clip((r + OV + 0.3) / 0.3, 0, 1)
        return np.maximum(s, r - OV)
    return f


# ---------------- detail layer (normal map / paint only) ----------------
def _random_vein(rng, a, b, side_axis, r0, n=14, wander=0.35):
    """A wandering polyline from a toward b; side_axis = the direction it drifts sideways in."""
    t = np.linspace(0, 1, n)
    off = np.cumsum(rng.normal(0, wander / np.sqrt(n), n))
    off -= off[0]
    pts = a[None] + (b - a)[None] * t[:, None] + side_axis[None] * off[:, None]
    return pts.astype(F), np.linspace(r0, r0 * 0.55, n).astype(F)


def vein_paths(seed=7):
    """Rough vein polylines (projected onto the skin later). Returns [(pts (n,3), radius (n,))]."""
    rng = np.random.default_rng(seed)
    out = []
    for s in (-1, 1):
        E0, W0 = EL(s), WR(s)
        fwd = V(0, 0, -1)
        side = V(s, 0, 0)
        # forearm: 3 main veins up the front/outer face, each with a branch
        for k, (dx, dz) in enumerate(((-0.55, -0.55), (0.05, -0.85), (0.6, -0.4))):
            a = W0 + V(s * dx * 0.7, 0.25, dz - 0.05)
            b = E0 + V(s * dx, -0.2, dz - 0.35)
            pts, r = _random_vein(rng, a, b, side, 0.085)
            out.append((pts, r))
            j = rng.integers(4, 9)
            bb = pts[j] + V(s * rng.uniform(-0.9, 0.9), rng.uniform(1.0, 1.8), rng.uniform(-0.3, 0.3))
            out.append(_random_vein(rng, pts[j], bb, fwd, 0.06, 8, 0.2))
        # back of the forearm (flexor side)
        out.append(_random_vein(rng, W0 + V(0, 0.3, 0.45), E0 + V(-s * 0.5, -0.4, 0.6), side, 0.07))
        # biceps (cephalic) and the front of the deltoid
        out.append(_random_vein(rng, EL(s) + V(0, 0.5, -0.95), SH(s) + V(-s * 0.1, -1.2, -1.35), side, 0.08, 12, 0.25))
        out.append(_random_vein(rng, SH(s) + V(-s * 0.2, -0.9, -1.4), SH(s) + V(-s * 1.0, 0.6, -1.3), V(0, 1, 0), 0.06, 8, 0.2))
        # hand backs
        out.append(_random_vein(rng, WR(s) + V(0, -0.2, -0.4), V(s * 4.5, 2.95, -13.0), side, 0.05, 8, 0.15))
        # neck sides
        out.append(_random_vein(rng, V(s * 1.5, 13.8, -11.3), V(s * 1.2, 12.0, -10.9), V(0, 0, 1), 0.07, 10, 0.2))
        # thigh front (subtle)
        out.append(_random_vein(rng, V(s * 3.9, 9.0, 3.0), V(s * 4.6, 6.0, 5.8), side, 0.06, 10, 0.25))
    # his left temple (-x)
    out.append(_random_vein(rng, HEADC + V(-1.5, -0.1, -0.4), HEADC + V(-1.35, 1.4, -0.1), V(0, 0, 1), 0.05, 9, 0.15))
    return out


def project_paths(paths, field, iters=4):
    """Snap vein points onto the skin: p <- p - f(p) * grad f(p)."""
    out = []
    for pts, r in paths:
        q = pts.copy()
        for _ in range(iters):
            d = field(q)
            g = sdf.grad(field, q, 0.02)
            g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
            q = q - (d + r * 0.3)[:, None] * g      # sit slightly inside so the vein bulges r * 0.7
        out.append((q.astype(F), r))
    return out


def vein_field(p, paths):
    """Height (studs) the veins raise the skin by at p, plus a 0..1 mask."""
    h = np.zeros(len(p), F)
    for pts, r in paths:
        lo, hi = pts.min(0) - 0.4, pts.max(0) + 0.4
        sel = np.flatnonzero(((p >= lo) & (p <= hi)).all(1))
        if not len(sel):
            continue
        q = p[sel]
        best = np.full(len(q), 9.0, F)
        rad = np.zeros(len(q), F)
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            t = sdf.seg_t(q, a, b)
            d = sdf.L(q - (a + (b - a) * t[:, None]))
            rr = r[i] + (r[i + 1] - r[i]) * t
            m = d < best
            best = np.where(m, d, best)
            rad = np.where(m, rr, rad)
        x = np.clip(1 - (best / np.maximum(rad * 1.6, 1e-4)) ** 2, 0, 1)
        h[sel] = np.maximum(h[sel], rad * 0.75 * x * x)
    return h


def head_local(p):
    return (p - HEADC) / HS


def face_folds(p):
    """Head creases subtracted (studs): forehead lines, the scowl furrows, crow's feet, nasolabial folds."""
    q = head_local(p)
    d = np.full(len(p), 9.0, F)
    lines = []
    for y in (0.95, 1.22):
        lines.append(((-0.85, y, -1.9), (0.85, y + 0.04, -1.9), 0.05))
    for s in (-1, 1):
        lines += [((s * 0.12, 0.62, -2.08), (s * 0.08, 0.28, -2.15), 0.03),
                  ((s * 1.08, 0.05, -1.75), (s * 1.28, 0.2, -1.55), 0.022),
                  ((s * 1.08, -0.08, -1.75), (s * 1.3, -0.22, -1.5), 0.022),
                  ((s * 0.52, -0.72, -2.08), (s * 0.72, -1.38, -1.98), 0.09)]
    out = np.zeros(len(p), F)
    for a, b, r in lines:
        a = np.array(a, F)
        b = np.array(b, F)
        # project the line onto the face along z: compare in x,y and ignore depth (front-facing only)
        t = sdf.seg_t(q * [1, 1, 0], a * [1, 1, 0], b * [1, 1, 0])
        dd = sdf.L((q - (a + (b - a) * t[:, None])) * [1, 1, 0])
        front = q[:, 2] < -1.2
        out = np.maximum(out, np.where(front, np.clip(1 - dd / r, 0, 1) ** 2, 0) * r * 0.35)
    return out * float(HS.min())


def striation_field(p):
    """Muscle fibre ridges on the deltoids and pecs (studs)."""
    h = np.zeros(len(p), F)
    for s in (-1, 1):
        ax = _arm_up(s)
        rel = p - SH(s)
        e1, e2, _ = sdf.frame(ax, (0, 0, -1))
        ang = np.arctan2(rel @ e2, rel @ e1)
        m = np.clip(1 - sdf.ell(p, (s * 5.3, 11.4, -9.8), (2.2, 2.4, 2.1)) / 0.4, 0, 1) * np.clip((p[:, 1] - 9.4) / 1.0, 0, 1)
        h += m * 0.009 * np.sin(ang * 1.6 / 0.12 * 1.0)
        # pecs: fibres run from the sternum to the arm, ridges across them
        mp = np.clip(1 - sdf.ell(p, (s * 2.2, 9.9, -10.9), (2.3, 1.4, 1.3)) / 0.35, 0, 1)
        h += mp * 0.007 * np.sin((p[:, 1] * 0.9 - s * p[:, 0] * 0.35) * 2 * np.pi / 0.13)
    return h.astype(F)


def pores(p):
    c = sdf.cellular(p, 0.032, 3)
    amp = 0.0011 * (0.6 + 0.4 * sdf.vnoise(p, 0.3, 12))       # fine, faint, uneven: no visible lattice
    return (np.clip(1 - c / 0.4, 0, 1) ** 2 * amp).astype(F)
