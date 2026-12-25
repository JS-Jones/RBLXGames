"""Gullhaven painters (registered into kit.PAINTERS on import; kit.py itself is not edited) and the harbour palette.

  clap    painted clapboard: horizontal lap boards (local y) with a shadowed lip under each board, chipped paint
          showing grey wood near edges, salt-weathering low down. params: color, board (height), ground
  tin     corrugated tin sheet (local x across the ribs): rib shading, rust streaks running down (local -z = up-slope),
          sheet edge darker. params: color, rib
  shingle cedar shingles in rows (local x along the row, z down the slope): staggered cuts, weathered silver-teal
  rope    twisted rope strands along local axis `axis` (default the longest half axis)
  net     fishing net: diamond mesh of knotted cords over a darker gap colour
  quay    big rounded granite setts in straight courses (world xz, along local x), dark joints, salt stains
  water   shallow harbour water: lighter near s['shore'] distance field (painted on the mesh as world x), ripples, foam
"""
import numpy as np

import kit
from kit import PAL, C, fbm, h01, jitter, noise, smooth

PAL.update(tar=C(58, 48, 46), tarl=C(84, 70, 62), seateald=C(14, 126, 122), seatealp=C(150, 214, 206),
           clapw=C(246, 244, 236), clapy=C(250, 232, 176), clapb=C(196, 222, 236), clapt=C(170, 222, 214),
           rope=C(204, 170, 112), net=C(70, 120, 128), granite=C(170, 166, 172), shingle=C(150, 146, 140),
           rust=C(170, 96, 52), weed=C(84, 120, 64), shingleb=C(190, 182, 168), sandw=C(206, 186, 140))


def _uv(L, Ln):
    ax = np.abs(Ln).argmax(1)
    u = np.where(ax == 0, L[:, 2], L[:, 0])
    v = np.where(ax == 1, L[:, 2], L[:, 1])
    return u, v, ax


def p_clap(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    bh = s.get("board", 0.75)
    u, v, ax = _uv(L, Ln)
    vv = P[:, 1] / bh
    k = np.floor(vv)
    f = vv - k
    hj = h01(k.astype(np.int64), ax, seed=201)
    out = jitter(c[None] * np.ones((len(P), 1)), hj, 0.03)
    out *= (0.80 + 0.2 * smooth(0.0, 0.25, f))[:, None]          # the lip shadow under the board above
    out *= (1 + 0.04 * f)[:, None]
    grain = noise(np.stack([u * 0.6, vv * 9.0, k], 1), 1.0, 202) * 0.03
    out *= (1 + grain)[:, None]
    chip = (fbm(P, 0.3, 2, 203) > 0.42) & (f < 0.18)
    out[chip] = out[chip] * 0.55 + C(150, 140, 128) * 0.45
    top = Ln[:, 1] > 0.6
    out[top] = c * 0.9
    y0 = s.get("ground", 0.0)
    salt = 1 - smooth(0, 2.2, P[:, 1] - y0)
    out = out * (1 - 0.14 * salt)[:, None] + PAL["mud"][None] * (0.08 * salt)[:, None]
    return out


def p_tin(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    rib = s.get("rib", 0.55)
    x = L[:, 0] / rib
    sh = 0.86 + 0.14 * np.sin(x * 2 * np.pi)
    hj = h01(np.floor(L[:, 0] / s.get("sheet", 2.6)).astype(np.int64), np.full(len(L), s.get("row", 0)), seed=211)
    out = jitter(c[None] * np.ones((len(P), 1)), hj, 0.05) * sh[:, None]
    streak = np.clip(noise(np.stack([L[:, 0] * 3.0, L[:, 2] * 0.15, np.zeros(len(L))], 1), 1.0, 212) * 2 - 0.55, 0, 1)
    out = out * (1 - 0.35 * streak)[:, None] + PAL["rust"][None] * (0.35 * streak)[:, None]
    half = np.asarray(s.get("half", (1, 1, 1)))
    lip = smooth(0.75, 1.0, np.abs(L[:, 2]) / max(half[2], 1e-3))
    out *= (1 - 0.18 * lip)[:, None]
    out[Ln[:, 1] < -0.5] *= 0.55
    return out


def p_shingle(s, P, N, L, Ln):
    c = np.asarray(s["color"])
    w = s.get("tile", 0.8)
    x = L[:, 0] / w + s.get("offset", 0.0)
    ti = np.floor(x)
    fx = x - ti
    hj = h01(ti.astype(np.int64), np.full(len(L), s.get("row", 0)), np.full(len(L), s.get("side", 0)), seed=221)
    wid = 0.55 + 0.9 * h01(ti.astype(np.int64), np.full(len(L), s.get("row", 0)), seed=222)
    out = jitter(c[None] * np.ones((len(L), 1)), hj, 0.12)
    gap = smooth(0.0, 0.09 * wid, np.minimum(fx, 1 - fx))
    out *= (0.5 + 0.5 * gap)[:, None]
    half = np.asarray(s["half"])
    zrel = (L[:, 2] + half[2]) / (2 * half[2])
    out *= (1 - 0.25 * smooth(0.7, 1.0, zrel))[:, None]
    out *= (1 + 0.05 * noise(np.stack([L[:, 0] * 0.5, L[:, 2] * 6, ti], 1), 1.0, 223))[:, None]
    out[Ln[:, 1] < -0.5] *= 0.55
    if s.get("moss", 0) > 0:
        mz = smooth(0.45, 1.0, zrel) * np.clip(fbm(P, 1.1, 2, 224) * 0.5 + 0.5, 0, 1) * s["moss"]
        out = out * (1 - mz)[:, None] + PAL["weed"][None] * mz[:, None]
    return out


def p_rope(s, P, N, L, Ln):
    c = np.asarray(s.get("color", PAL["rope"]))
    half = np.asarray(s.get("half", (1, 0.1, 0.1)))
    a = s.get("axis", int(np.argmax(half)))
    o = [i for i in range(3) if i != a]
    ang = np.arctan2(L[:, o[0]], L[:, o[1]])
    t = L[:, a] / s.get("lay", 0.5) * 2 * np.pi + ang * 3
    out = c[None] * (0.78 + 0.22 * (0.5 + 0.5 * np.sin(t)))[:, None]
    return out * (1 + 0.05 * fbm(P, 0.4, 2, 231))[:, None]


def p_net(s, P, N, L, Ln):
    c = np.asarray(s.get("color", PAL["net"]))
    u, v, ax = _uv(L, Ln)
    m = s.get("mesh", 0.55)
    a, b = (u + v) / m, (u - v) / m
    da = np.abs(a - np.round(a))
    db = np.abs(b - np.round(b))
    cord = (np.minimum(da, db) < 0.13)
    knot = (da < 0.2) & (db < 0.2)
    gapc = np.asarray(s.get("gap", c * 0.45))
    out = np.where(cord[:, None], c[None] * 1.05, gapc[None])
    out[knot] = c * 0.8
    return out * (1 + 0.06 * fbm(P, 1.5, 2, 241))[:, None]


def p_quay(s, P, N, L, Ln):
    """Granite setts in courses along the piece's local x (top faces) / stone courses on the sides."""
    c = np.asarray(s.get("color", PAL["granite"]))
    top = Ln[:, 1] > 0.5
    u = L[:, 0]
    w = L[:, 2]
    ch = s.get("course", 1.3)
    bl = s.get("block", 2.1)
    side_v = P[:, 1]
    vv = np.where(top, w, side_v)
    uu = np.where(top | (np.abs(Ln[:, 2]) > 0.5), u, L[:, 2])
    row = np.floor(vv / ch)
    off = (row % 2) * 0.5 + h01(row.astype(np.int64), seed=251) * 0.3
    x = uu / bl + off
    ci = np.floor(x)
    fu, fv = x - ci, vv / ch - row
    edge = np.minimum(np.minimum(fu, 1 - fu) * bl, np.minimum(fv, 1 - fv) * ch)
    m = smooth(0.04, 0.2, edge)
    hj = h01(ci.astype(np.int64), row.astype(np.int64), seed=252)
    base = jitter(c[None] * np.ones((len(P), 1)), hj, 0.08) * (0.92 + 0.12 * np.clip(fv, 0, 1))[:, None]
    out = base * m[:, None] + (c * 0.55)[None] * (1 - m)[:, None]
    out *= (1 + 0.04 * fbm(P, 0.5, 2, 253))[:, None]
    if "wet" in s:            # side faces below the tide line: dark, weedy
        wet = 1 - smooth(s["wet"] - 0.4, s["wet"] + 0.4, P[:, 1])
        weed = PAL["weed"] * 0.8
        out = out * (1 - 0.45 * wet)[:, None] + weed[None] * (0.25 * wet * (fbm(P, 0.8, 2, 254) > 0))[:, None]
    return out


def p_water(s, P, N, L, Ln):
    """Shallow water overlay: s['shore'](P) -> distance from the shore (studs); foam at 0..3, light shallows."""
    d = s["shore"](P)
    deep = PAL["sea"] * 0.97
    shallow = C(110, 206, 214)
    t = smooth(0.0, s.get("fade", 26.0), d)
    out = shallow[None] * (1 - t)[:, None] + deep[None] * t[:, None]
    rip = np.sin(d * 0.9 + fbm(P, 6.0, 2, 261) * 4.0)
    out *= (1 + 0.04 * rip)[:, None]
    hl = (np.abs(np.sin(P[:, 0] * 0.21 + fbm(P, 4.0, 2, 262) * 6)) > 0.985) & (fbm(P, 9.0, 2, 263) > 0.1)
    out[hl] = out[hl] * 0.6 + PAL["foam"] * 0.4
    fo = 1 - smooth(0.8, 3.5, d + fbm(P, 2.0, 2, 264) * 1.4)
    band = (np.abs(d - 5.5 - fbm(P, 3.0, 2, 265) * 1.5) < 0.5) * 0.6
    f = np.clip(fo + band, 0, 1)
    return out * (1 - f)[:, None] + PAL["foam"][None] * f[:, None]


kit.PAINTERS.update(clap=p_clap, tin=p_tin, shingle=p_shingle, rope=p_rope, net=p_net, quay=p_quay, water=p_water)


def p_rstone(s, P, N, L, Ln):
    """Granite courses on a round wall (lathe round local +Y): u = arc length, v = y; tops plain."""
    c = np.asarray(s.get("color", PAL["granite"]))
    r = s.get("u_r", 6.0)
    u = np.arctan2(L[:, 0], L[:, 2]) * r
    v = L[:, 1]
    ch, bl = s.get("course", 1.2), s.get("block", 2.0)
    row = np.floor(v / ch)
    x = u / bl + (row % 2) * 0.5 + h01(row.astype(np.int64), seed=271) * 0.3
    ci = np.floor(x)
    fu, fv = x - ci, v / ch - row
    edge = np.minimum(np.minimum(fu, 1 - fu) * bl, np.minimum(fv, 1 - fv) * ch)
    m = smooth(0.04, 0.16, edge)
    hj = h01(ci.astype(np.int64), row.astype(np.int64), seed=272)
    base = jitter(c[None] * np.ones((len(P), 1)), hj, 0.08) * (0.93 + 0.1 * np.clip(fv, 0, 1))[:, None]
    out = base * m[:, None] + (c * 0.58)[None] * (1 - m)[:, None]
    lichen = (fbm(P, 0.35, 2, 273) > 0.55) & (hj > 0.6)
    out[lichen] = out[lichen] * 0.8 + np.array([0.62, 0.66, 0.36]) * 0.2
    flat = np.abs(Ln[:, 1]) > 0.7
    out[flat] = c * (0.95 + 0.05 * fbm(P[flat], 0.6, 2, 274))[:, None]
    return out


def p_band(s, P, N, L, Ln):
    """Painted lighthouse render in horizontal bands: s['bands'] = [(y_top, colour), ...] ascending (world y),
    soft weathering streaks running down from each band edge, faint render blotches."""
    y = P[:, 1]
    tops = np.array([b[0] for b in s["bands"]])
    cols = np.array([b[1] for b in s["bands"]])
    k = np.clip(np.searchsorted(tops, y), 0, len(tops) - 1)
    out = cols[k] * (1 + fbm(P, 2.4, 3, 281) * 0.04)[:, None]
    u = np.arctan2(L[:, 0], L[:, 2]) * s.get("u_r", 10.0)
    below = tops[np.clip(k - 1, 0, len(tops) - 1)]
    dist = np.where(k > 0, y - below, 99.0)
    streak = (noise(np.stack([u * 1.2, np.zeros(len(u)), np.zeros(len(u))], 1), 1.0, 282) > 0.25) & (dist < 2.0)
    out[streak] *= 0.93
    dirt = 1 - smooth(0, 2.0, y - s.get("ground", 0.0))
    return out * (1 - 0.1 * dirt)[:, None]


kit.PAINTERS.update(rstone=p_rstone, band=p_band)
