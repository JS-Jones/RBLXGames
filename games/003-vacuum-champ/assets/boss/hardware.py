"""Hard-surface boss parts (lathe / sweep / rounded box) and the two small SDF parts (dust, gloves).
Crawl-pose world coordinates (studs, +Y up, facing -Z). Every function returns a meshkit.Part."""
import numpy as np

import meshkit as K
import sdf
from anatomy import WR, EL, AXLE, INLET
from meshkit import GUNMETAL, SATIN, CHROME, COPPER, CHARCOAL, RED, RUBBER, BINCLEAR, BRUSH, GRIP, VENT, GLOVE

B0 = np.array([0, 5.6, -3.0])
B1 = np.array([0, 12.0, -4.3])
BAX = (B1 - B0) / np.linalg.norm(B1 - B0)


def on_axis(h):
    return B0 + BAX * h


def bevel_cyl(r, h0, h1, b=0.06, cap0=True, cap1=True):
    """(radius, height) profile of a closed cylinder with small bevels."""
    p = []
    if cap0:
        p += [(0, h0), (r - b, h0)]
    p += [(r - b * 0.3, h0 + b * 0.3), (r, h0 + b), (r, h1 - b), (r - b * 0.3, h1 - b * 0.3)]
    if cap1:
        p += [(r - b, h1), (0, h1)]
    return p


def tilt_axis(base_axis, outward, deg):
    out = np.asarray(outward, float)
    out = out - base_axis * (out @ base_axis)
    n = np.linalg.norm(out)
    if n < 1e-9:
        return base_axis
    return base_axis * np.cos(np.radians(deg)) + out / n * np.sin(np.radians(deg))


def cone(origin, axis, r0, r1, h, seg=28):
    """A cyclone cone: a cup that widens upward, a copper band, and a domed top."""
    parts = [K.lathe([(0, 0), (r0 - 0.05, 0), (r0, 0.05), (r0 + (r1 - r0) * 0.45, h * 0.45), (r1, h * 0.7)],
                     seg, origin, axis, SATIN),
             K.lathe([(r1, h * 0.7), (r1 + 0.04, h * 0.71), (r1 + 0.04, h * 0.79), (r1, h * 0.8)], seg, origin, axis, COPPER),
             K.lathe([(r1, h * 0.8), (r1, h * 0.86), (r1 * 0.93, h * 0.93), (r1 * 0.72, h * 0.985), (r1 * 0.4, h * 1.0),
                      (0, h * 1.0)], seg, origin, axis, SATIN)]
    return parts


def vac_body():
    P = []
    # copper bin ring and the cone plate, on the tilted cyclone axis
    P.append(K.lathe(bevel_cyl(3.86, 6.15, 6.62, 0.08), 72, B0, BAX, COPPER))
    P.append(K.lathe([(0, 6.6), (3.55, 6.6), (3.72, 6.66), (3.78, 6.8), (3.78, 7.12), (3.6, 7.3), (3.2, 7.36), (0, 7.36)],
                     72, B0, BAX, GUNMETAL))
    # 9 outer cones (ring r 2.75) tilted 9 deg outward, 4 inner cones standing taller
    e1, e2, _ = sdf.frame(BAX, (0, 0, 1))
    for i in range(9):
        a = 2 * np.pi * i / 9 + 0.2
        dirv = np.cos(a) * e1 + np.sin(a) * e2
        P += cone(on_axis(7.2) + dirv * 2.72, tilt_axis(BAX, dirv, 9), 0.5, 0.8, 2.05)
    for i in range(4):
        a = 2 * np.pi * i / 4 + 0.6
        dirv = np.cos(a) * e1 + np.sin(a) * e2
        P += cone(on_axis(7.2) + dirv * 1.05, tilt_axis(BAX, dirv, 4), 0.48, 0.66, 2.75)
    # motor cylinder at the hips (axis +Z), copper rear ring, vented end cap with a hub
    mo = np.array([0, 12.4, 0.0])
    P.append(K.lathe([(0, -1.9), (2.7, -1.9), (2.95, -1.75), (3.1, -1.4), (3.1, 6.3), (3.02, 6.38), (0, 6.38)],
                     72, mo, (0, 0, 1), GUNMETAL))
    P.append(K.lathe(bevel_cyl(3.26, 6.32, 7.02, 0.07, False, False) + [(3.1, 7.02), (3.1, 6.32)], 72, mo, (0, 0, 1), COPPER))
    P.append(K.lathe([(3.1, 6.38), (3.12, 7.0), (3.0, 7.12), (2.72, 7.18), (2.62, 7.1), (0.75, 7.1), (0.72, 7.3),
                      (0.55, 7.42), (0, 7.45)], 72, mo, (0, 0, 1), VENT))
    # looped handle (charcoal plastic, knurled grip) and the red trigger
    path = [(0, 12.9, -2.35), (0, 14.6, -2.15), (0, 16.8, -1.95), (0, 18.4, -1.55), (0, 18.95, -0.6), (0, 19.0, 1.2),
            (0, 18.95, 3.0), (0, 18.45, 4.0), (0, 16.8, 4.45), (0, 15.2, 4.6), (0, 14.9, 4.62)]

    def rad(t):
        return 0.62 + 0.1 * np.exp(-((t - 0.5) / 0.16) ** 2)
    h = K.sweep(path, rad, seg=28, samples=110, mat=CHARCOAL)
    c = h.v[h.f].mean(1)
    h.mat = np.where((c[:, 1] > 18.45) & (c[:, 2] > -0.75) & (c[:, 2] < 3.25), GRIP, CHARCOAL).astype(np.int32)
    P.append(h)
    P.append(K.rbox((0, 17.95, -0.55), (0.2, 0.55, 0.34), 0.12, 5, RED, (0, 1, 0), sdf.rot((1, 0, 0), -12)))
    # a small collar where the handle's front post meets the plate
    P.append(K.lathe(bevel_cyl(0.82, 0, 0.5, 0.06), 32, (0, 12.85, -2.35), (0, 1, 0.08), COPPER))
    return K.merge(P)


def bin_shell():
    prof = [(0, -0.18), (3.15, -0.18), (3.55, -0.08), (3.7, 0.2), (3.7, 6.28), (3.56, 6.28), (3.56, 0.32), (3.25, 0.03),
            (0, 0.03)]
    return K.merge([K.lathe(prof, 80, B0, BAX, BINCLEAR)])


def dust_fn(p):
    lumps = sdf.fbm(p, 0.9, 3, 11) * 0.35 + sdf.vnoise(p, 0.25, 5) * 0.06
    inner = sdf.cyl(p, B0 + BAX * 0.05, B1, 3.46)
    top = p[:, 1] - (9.35 + lumps)
    return np.maximum(np.maximum(inner, top), -sdf.cyl(p, B0, B1, 1.5)).astype(np.float32)


def dust():
    v, f = K.from_sdf(dust_fn, (-3.7, 5.3, -7.6), (3.7, 10.0, 1.0), 0.07, K.DUST)
    v, f = K.clean_organic(v, f, 3000, smooth=4)
    d = K.Part(v, f, K.DUST, (0, 1, 0))
    d.n = K.vertex_normals(d.v, d.f)
    shroud = K.lathe(bevel_cyl(1.5, 0.02, 6.55, 0.05), 40, B0, BAX, CHROME)
    return K.merge([d, shroud])


def wand():
    P = []
    c0, c1 = np.array([0, 8.55, -12.98]), INLET + np.array([0, 0.05, 0])
    ax = (c1 - c0) / np.linalg.norm(c1 - c0)
    L = np.linalg.norm(c1 - c0)
    prof = [(0, -0.05), (0.88, -0.05)]
    for i in range(9):
        h0 = 0.12 + i * (L - 0.5) / 9
        w = (L - 0.5) / 9
        prof += [(0.9, h0), (1.03, h0 + w * 0.2), (1.06, h0 + w * 0.5), (1.03, h0 + w * 0.8), (0.9, h0 + w)]
    prof += [(0.95, L - 0.3), (1.14, L - 0.22), (1.16, L), (0, L)]
    P.append(K.lathe(prof, 48, c0, ax, GUNMETAL))
    w0, w1 = np.array([0, 8.9, -13.0]), np.array([0, 6.3, -13.22])
    P.append(K.lathe(bevel_cyl(0.6, 0, np.linalg.norm(w1 - w0) + 0.1, 0.04), 40, w0, w1 - w0, CHROME))
    l0, l1 = np.array([0, 6.45, -13.21]), np.array([0, 3.75, -13.42])
    lax = (l1 - l0) / np.linalg.norm(l1 - l0)
    P.append(K.lathe([(0, 0), (0.62, 0), (0.7, 0.08), (0.72, 0.25), (0.72, 2.45), (0.78, 2.55), (0.8, 2.7), (0, 2.72)],
                     40, l0, lax, GUNMETAL))
    btn = K.lathe([(0, 0), (0.3, 0), (0.3, 0.06), (0.26, 0.13), (0.15, 0.18), (0, 0.19)], 24, (0, 0, 0), (0, 0, -1), RED)
    btn.v = btn.v * [1, 1.7, 1] + [0, 5.35, -13.95 + 0.12]
    P.append(btn)
    # swivel neck into the floor head
    P.append(K.lathe([(0, 0), (0.82, 0), (0.86, 0.1), (0.86, 1.1), (0.95, 1.22), (0.98, 1.5), (0, 1.5)], 40,
                     (0, 2.3, -13.45), (0, 1, 0.05), GUNMETAL))
    # floor head: rear body, brush roll, end caps, the front lip with the LED sockets
    P.append(K.rbox((0, 1.38, -12.8), (6.2, 1.0, 0.95), 0.42, 8, GUNMETAL, (1, 0, 0)))
    P.append(K.rbox((0, 2.25, -12.65), (5.6, 0.18, 0.7), 0.12, 6, CHARCOAL, (1, 0, 0)))
    P.append(K.lathe(bevel_cyl(1.08, 0, 11.7, 0.08), 56, (-5.85, 1.2, -14.25), (1, 0, 0), BRUSH))
    for s in (-1, 1):
        P.append(K.lathe(bevel_cyl(1.26, 0, 0.42, 0.08), 48, (s * 5.84, 1.2, -14.25), (s, 0, 0), GUNMETAL))
        P.append(K.lathe([(0, 0.42), (0.85, 0.42), (0.8, 0.48), (0, 0.5)], 40, (s * 5.84, 1.2, -14.25), (s, 0, 0), CHROME))
    P.append(K.rbox((0, 0.36, -14.88), (6.2, 0.34, 0.56), 0.15, 8, GUNMETAL, (1, 0, 0)))
    return K.merge(P)


def wheels():
    P = []
    ay, az = AXLE[1], AXLE[2]
    for s in (-1, 1):
        o = (s * 3.5, ay, az)
        a = (s, 0, 0)
        tyre = [(1.72, 0.0), (2.2, 0.0), (2.36, 0.1), (2.42, 0.38), (2.42, 2.22), (2.36, 2.5), (2.2, 2.6), (1.72, 2.6),
                (1.72, 0.0)]
        P.append(K.lathe(tyre, 72, o, a, RUBBER))
        P.append(K.lathe([(0, 0.12), (1.74, 0.12), (1.74, 2.48), (0, 2.48)], 48, o, a, GUNMETAL))
        P.append(K.lathe([(1.48, 2.46), (1.96, 2.46), (1.98, 2.6), (1.88, 2.72), (1.55, 2.74), (1.48, 2.66), (1.48, 2.46)],
                         64, o, a, COPPER))
        P.append(K.lathe([(0, 2.46), (1.5, 2.46), (1.47, 2.62), (1.25, 2.78), (0.62, 2.88), (0, 2.9)], 56, o, a, CHROME))
    return K.merge(P)


def leg_hardware():
    """Wheel fenders and knee cups: the thighs kneel into these (part of the Legs node, they don't spin)."""
    P = []
    ay, az = AXLE[1], AXLE[2]
    for s in (-1, 1):
        x0, x1 = s * 3.32, s * 6.28
        xc, hw = (x0 + x1) / 2, abs(x1 - x0) / 2
        th = np.radians(np.linspace(28, 152, 26))
        path = [(xc, ay + 2.86 * np.sin(t), az + 2.86 * np.cos(t)) for t in th]
        prof = []
        for cx, cy, a0 in ((hw - 0.1, 0.06, -90), (hw - 0.1, -0.06, 0), (-hw + 0.1, -0.06, 90), (-hw + 0.1, 0.06, 180)):
            for a in np.radians(np.linspace(a0, a0 + 90, 4)):
                prof.append((cx + 0.1 * np.cos(a), cy + 0.1 * np.sin(a)))
        prof = np.array(prof)[:, ::-1] * [1, 1]    # (radial, across x)
        P.append(K.sweep(path, 1.0, samples=40, mat=GUNMETAL, profile=_fender_profile(hw)[:, ::-1]))
        P.append(K.lathe([(0, 0), (1.3, 0), (1.48, 0.08), (1.55, 0.3), (1.55, 0.62), (1.42, 0.78), (1.2, 0.82), (0, 0.6)],
                         48, (s * 4.8, 4.85, 7.45), (0, 1, 0), GUNMETAL))
        P.append(K.lathe(bevel_cyl(1.6, 0.2, 0.42, 0.05, False, False) + [(1.5, 0.42), (1.5, 0.2)], 48,
                         (s * 4.8, 4.85, 7.45), (0, 1, 0), COPPER))
    return K.merge(P)


def _fender_profile(hw, th=0.16, r=0.08):
    """Rounded-rect cross-section (first coord = along the frame normal, second = across): thickness x width."""
    pts = []
    for cx, cy, a0 in ((th - r, hw - r, 0), (-th + r, hw - r, 90), (-th + r, -hw + r, 180), (th - r, -hw + r, 270)):
        for a in np.radians(np.linspace(a0, a0 + 90, 4)):
            pts.append((cx + r * np.cos(a), cy + r * np.sin(a)))
    return np.array(pts)


def glove_fn(s):
    W = WR(s).astype(np.float64)
    up = (EL(s) - WR(s)).astype(np.float64)
    up /= np.linalg.norm(up)
    G = np.array([s * 4.55, 2.95, -12.8])

    def f(p):
        d = sdf.smin(sdf.ell(p, G, (1.42, 1.22, 1.72)),
                     sdf.ell(p, G + [0, 0.32, -0.55], (1.32, 1.0, 1.2)), 0.3)                 # knuckle roll
        d = sdf.smin(d, sdf.mus(p, G + [-s * 1.05, 0.1, 0.55], G + [-s * 1.25, 0.25, -0.75], 0.52, 0.55, (0, 1, 0)), 0.25)  # thumb
        cuff = sdf.cap(p, W + up * 0.2 + [0, 0, -0.15], W + up * 1.75, 1.0, 0.94)
        d = sdf.smin(d, cuff, 0.3)
        return d.astype(np.float32)
    return f


def glove(s):
    G = np.array([s * 4.55, 2.95, -12.8])
    v, f = K.from_sdf(glove_fn(s), G - [2.2, 1.6, 2.1], G + [2.2, 3.6, 2.4], 0.045, GLOVE)
    v, f = K.clean_organic(v, f, 4000, smooth=6)
    g = K.Part(v, f, GLOVE, (0, 1, 0))
    g.n = K.vertex_normals(g.v, g.f)
    return g
