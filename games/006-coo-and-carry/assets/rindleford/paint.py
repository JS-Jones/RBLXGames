"""Rindleford painters (registered into kit.PAINTERS on import; kit.py's own painters are untouched):
  rind     the waxy cheese-wheel rind (Cheese Mountain's side): streaky wax, crumbly broken patches that show the
           paste with pores, painted dark hole bowls (s['holes']: (n, 4) local x, y, z, r)
  wheel    the cut wheel / cut wedge (SDF meshes): rind on the curved side and a rind band round each face edge, Cheese
           paste on the faces and cut faces with pores; s: y0 (axis height), R (radius), axis 'z', band (rind width)
  drip     melted cheese: glossy lighter paste with a soft highlight
  mtn      the mountain base: meadow on shelves (flowers, sun patches), rock strata on cliffs, grassy ledges, scree
  alp      the plateau top / town ground: alpine meadow, worn paths (s['paths'] polylines, local xz), the plaza ring
  shingle  wooden roof shingles in rows (local frame like kit 'tile'), split ends, weathered grey on the lower rows
  log      round logs: long grain along local y (the log axis), end-grain rings on the caps
"""
import numpy as np

import kit
from kit import PAL, C, fbm, h01, jitter, noise, smooth
from meshlib import sdf

RIND = C(246, 178, 50)
RIND_D = C(208, 128, 34)
PASTE = C(255, 214, 92)
CHEESE = C(255, 206, 60)


def _pores(P, cell=1.7, seed=171, size=0.11):
    return sdf.cellular(np.asarray(P, np.float32), cell, seed).astype(np.float64) < size


def p_rind(s, P, N, L, Ln):
    up = np.clip(N[:, 1], -1, 1)
    streak = fbm(np.stack([np.arctan2(L[:, 0], L[:, 2]) * 60.0, L[:, 1] * 0.25, np.zeros(len(L))], 1), 1.0, 3, 172)
    out = RIND[None] * (1 + 0.07 * streak + 0.04 * fbm(P, 5.0, 2, 173))[:, None]
    # wax sheen: lighter on upper faces and in long vertical drips of wax
    out = out * (1 + 0.06 * np.clip(up, 0, 1))[:, None]
    # crumbly breaks: the rind has flaked off and the paste shows (pores, a dark rim round each break)
    m = fbm(P * np.array([1.0, 1.6, 1.0]), s.get("crumb_cell", 26.0), 3, 174)
    brk = smooth(s.get("crumb", 0.32), s.get("crumb", 0.32) + 0.06, m)
    rim = np.clip(1 - np.abs(m - s.get("crumb", 0.32) - 0.01) / 0.025, 0, 1) * 0.35
    paste = PASTE[None] * (1 + 0.05 * fbm(P, 3.0, 2, 175))[:, None]
    pore = _pores(P, 2.4, 176, 0.13)
    paste[pore] *= 0.78
    out = out * (1 - brk)[:, None] + paste * brk[:, None]
    out = out * (1 - rim)[:, None] + RIND_D[None] * rim[:, None]
    holes = s.get("holes")
    if holes is not None and len(holes):
        H = np.asarray(holes, np.float64)
        best = np.full(len(L), 9.0)
        for h in H:
            best = np.minimum(best, np.linalg.norm(L - h[:3], axis=1) / h[3])
        inside = best < 1.0
        out[inside] = (PASTE * 0.72)[None] * (0.8 + 0.25 * best[inside])[:, None]
        lip = (best >= 1.0) & (best < 1.15)
        out[lip] = out[lip] * 0.82
    return out


def p_wheel(s, P, N, L, Ln):
    y0, R = s["y0"], s["rad"]
    if s.get("axis", "z") == "z":
        rr = np.hypot(L[:, 0], L[:, 1] - y0)
        ax = np.abs(Ln[:, 2])
    else:                                     # lying wedge: axis along local y
        rr = np.hypot(L[:, 0], L[:, 2])
        ax = np.abs(Ln[:, 1])
    band = s.get("band", 4.5)
    side = (ax < 0.5) & (rr > R - 3.2)
    face_band = (ax >= 0.5) & (rr > R - band)
    paste = CHEESE[None] * (1 + 0.05 * fbm(P, 4.0, 2, 181) + 0.025 * fbm(P, 1.0, 2, 182))[:, None]
    cut = (ax < 0.5) & ~side                  # notch faces and hole walls: lighter, more pores
    paste[cut] = PASTE * (1 + 0.04 * fbm(P[cut], 3.0, 2, 183))[:, None]
    pore = _pores(P, 1.9, 184, 0.12)
    paste[pore] *= 0.82
    streak = fbm(np.stack([np.arctan2(L[:, 0], L[:, 1] - y0) * R, rr * 0.3, L[:, 2] * 0.2], 1), 1.0, 3, 185)
    rind = RIND[None] * (1 + 0.07 * streak)[:, None]
    m = (side | face_band).astype(float)
    # a thin darker line where the rind band meets the paste on the faces
    line = (ax >= 0.5) & (np.abs(rr - (R - band)) < 0.35)
    out = paste * (1 - m)[:, None] + rind * m[:, None]
    out[line] = out[line] * 0.86
    return out


def p_drip(s, P, N, L, Ln):
    c = np.asarray(s.get("color", C(255, 204, 64)))
    up = np.clip(N[:, 1], 0, 1)
    out = c[None] * (1 + 0.04 * fbm(P, 2.0, 2, 191))[:, None]
    hi = np.clip(1 - np.abs(N[:, 0] * 0.6 + N[:, 2] * 0.6 - 0.5), 0, 1) ** 4 * 0.12
    return out + (hi * 0.6 + 0.03 * up)[:, None]


def _meadow(P, seed=0):
    m = fbm(P, 22.0, 3, 201 + seed)
    out = PAL["meadow"][None] * (0.88 + 0.16 * m)[:, None]
    sun = np.clip(fbm(P, 60.0, 2, 202 + seed) * 2 - 0.25, 0, 1) * 0.3
    out = out * (1 - sun)[:, None] + C(170, 212, 96)[None] * sun[:, None]
    dark = np.clip(fbm(P, 9.0, 2, 203 + seed) * 2 - 0.4, 0, 1) * 0.18
    out = out * (1 - dark)[:, None] + PAL["hedge"][None] * dark[:, None]
    q = np.asarray(P, np.float32) * np.array([1, 0.2, 1], np.float32)
    fl = sdf.cellular(q, 1.6, 204 + seed).astype(np.float64) < 0.08
    pick = h01(np.floor(P[:, 0] / 1.6).astype(np.int64), np.floor(P[:, 2] / 1.6).astype(np.int64), seed=205 + seed)
    fc = np.array([PAL["white"], PAL["cheese"], PAL["lavender"], PAL["rose"]])[np.minimum((pick * 4).astype(int), 3)]
    patch = fbm(P, 30.0, 2, 206 + seed) > 0.0
    sel = fl & patch
    out[sel] = out[sel] * 0.25 + fc[sel] * 0.75
    return out


def _rock(P, N, seed=0):
    c = C(128, 118, 120)
    y = P[:, 1]
    band = fbm(np.stack([P[:, 0] * 0.04, y * 0.5, P[:, 2] * 0.04], 1), 1.0, 2, 211 + seed)
    k = np.floor(y / 4.5 + band * 0.9)
    hj = h01(k.astype(np.int64), seed=212 + seed)
    out = jitter(c[None] * np.ones((len(P), 1)), hj, 0.14)
    blk = sdf.cellular(np.asarray(P * np.array([1, 1.8, 1]), np.float32), 5.0, 217).astype(np.float64)
    out = out * (1.06 - 0.22 * np.clip(blk, 0, 1) ** 2)[:, None]
    warm = np.clip(fbm(P, 30.0, 2, 213), -1, 1) * 0.06
    out = out * (1 + warm)[:, None] + C(150, 128, 110)[None] * (0.12 * np.clip(warm * 4, 0, 1))[:, None]
    crack = np.abs(fbm(np.stack([P[:, 0] * 0.3, y * 0.04, P[:, 2] * 0.3], 1), 1.0, 2, 214)) < 0.025
    out[crack] *= 0.7
    ledge = np.clip((N[:, 1] - 0.3) / 0.4, 0, 1)
    out = out * (1 + 0.14 * ledge)[:, None]
    out *= (1 + 0.05 * fbm(P, 1.4, 2, 215))[:, None]
    lich = (fbm(P, 3.0, 2, 216) > 0.45)
    out[lich] = out[lich] * 0.82 + C(190, 196, 120) * 0.18
    return out


def p_mtn(s, P, N, L, Ln):
    up = N[:, 1]
    rock = _rock(P, N)
    grass = _meadow(P)
    g = smooth(0.62, 0.8, up + fbm(P, 6.0, 2, 221) * 0.18)
    # grassy tufts on ledges of the cliffs, scree (lighter grey) at cliff feet
    out = rock * (1 - g)[:, None] + grass * g[:, None]
    scree = (up > 0.5) & (up < 0.8)
    out[scree] = out[scree] * 0.6 + C(176, 170, 180) * 0.4
    return out


def p_alp(s, P, N, L, Ln):
    out = _meadow(P, 7)
    paths = s.get("paths") or []
    if paths:
        X, Z = L[:, 0], L[:, 2]
        d = np.full(len(L), 1e9)
        for pl in paths:
            pts = np.asarray(pl, float)
            w = 0.0
            if pts.shape[1] == 3:
                w = pts[0, 2]
                pts = pts[:, :2]
            for a, b in zip(pts[:-1], pts[1:]):
                ab = b - a
                t = np.clip(((X - a[0]) * ab[0] + (Z - a[1]) * ab[1]) / max(ab @ ab, 1e-9), 0, 1)
                dd = np.hypot(X - (a[0] + ab[0] * t), Z - (a[1] + ab[1] * t)) - w
                d = np.minimum(d, dd)
        rag = fbm(P, 1.8, 2, 231) * 0.8
        earth = C(196, 162, 116)[None] * (1 + 0.07 * fbm(P, 1.2, 2, 232))[:, None]
        m = 1 - smooth(2.4, 3.6, d + rag)
        edge = smooth(1.8, 2.8, d + rag) * (1 - smooth(2.8, 4.4, d + rag)) * 0.12
        out = out * (1 - edge)[:, None]
        out = out * (1 - m)[:, None] + earth * m[:, None]
        st = (1 - smooth(1.0, 1.8, d)) * (fbm(P, 0.9, 1, 233) > 0.3)
        out = out * (1 - 0.3 * st)[:, None] + PAL["drystone"][None] * (0.3 * st)[:, None]
    for (x, z, r) in s.get("shade", []):
        dd = np.hypot(L[:, 0] - x, L[:, 2] - z)
        out = out * (1 - 0.28 * (1 - smooth(r * 0.6, r * 1.15, dd)))[:, None]
    rr = np.hypot(L[:, 0], L[:, 2])
    wear = (1 - smooth(s.get("plaza", 66.0), s.get("plaza", 66.0) + 26, rr)) * 0.35
    out = out * (1 - wear)[:, None] + C(176, 186, 104)[None] * wear[:, None]
    return out


def p_shingle(s, P, N, L, Ln):
    """Shingles: rows along local z (down the slope), each shingle tw wide; split ends, value jitter, a dark lip."""
    c = np.asarray(s["color"])
    tw = s.get("tile", 1.2)
    x = L[:, 0] / tw + s.get("offset", 0.0)
    ti = np.floor(x)
    fx = x - ti
    hj = h01(ti.astype(np.int64), np.full(len(L), s.get("row", 0)), seed=241)
    w = h01(ti.astype(np.int64), np.full(len(L), s.get("row", 0)), seed=242)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.08)
    grain = noise(np.stack([L[:, 0] * 9.0, L[:, 2] * 0.8, ti], 1), 1.0, 243) * 0.06
    out = out * (1 + grain)[:, None]
    gap = smooth(0.0, 0.06, np.minimum(fx, 1 - fx))
    out = out * (0.72 + 0.28 * gap)[:, None]
    half = np.asarray(s.get("half", (1, 1, 1)))
    lipz = L[:, 2] / max(half[2], 1e-3)
    out = out * (1 - 0.28 * smooth(0.55, 1.0, lipz * s.get("side", 1)))[:, None]
    weather = (w > 0.82)
    out[weather] = out[weather] * 0.8 + C(160, 150, 140) * 0.2
    out[Ln[:, 1] < -0.5] *= 0.55
    if s.get("moss", 0) > 0:
        mz = np.clip(fbm(P, 1.2, 2, 244) * 0.5 + 0.5, 0, 1) * s["moss"]
        out = out * (1 - mz)[:, None] + PAL["leaf"][None] * mz[:, None]
    return out


def p_log(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    ang = np.arctan2(L[:, 0], L[:, 2])
    q = np.stack([L[:, 1] * 0.22, ang * 3.0, np.zeros(len(L))], 1)
    grain = fbm(q, 1.0, 3, 251) * 0.1 + noise(np.stack([L[:, 1] * 1.6, ang * 12.0, np.zeros(len(L))], 1), 1.0, 252) * 0.04
    hj = h01(np.full(len(L), int(abs(s["t"][0] * 7 + s["t"][1] * 13 + s["t"][2] * 3)) % 9973), seed=253)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.07) * (1 + grain)[:, None]
    cap = np.abs(Ln[:, 1]) > 0.7
    if cap.any():
        rr = np.hypot(L[cap, 0], L[cap, 2])
        ring = 0.5 + 0.5 * np.sin(rr * 9.0)
        out[cap] = (c * 1.18)[None] * (0.88 + 0.12 * ring)[:, None]
        out[cap & (np.hypot(L[:, 0], L[:, 2]) > s.get("lr", 0.6) * 0.82)] = c * 0.7
    return out


kit.PAINTERS.update(rind=p_rind, wheel=p_wheel, drip=p_drip, mtn=p_mtn, alp=p_alp, shingle=p_shingle, log=p_log)
