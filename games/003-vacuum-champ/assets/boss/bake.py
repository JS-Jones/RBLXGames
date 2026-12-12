"""Texture baking: rasterise a node's UV layout, rebuild each texel's 3D position / normal / tangent, then paint
colour, roughness, metalness and a tangent-space normal map (OpenGL green-up) as functions of 3D position."""
import io

import numpy as np
from PIL import Image
from scipy import ndimage

import anatomy as A
import sdf
from meshkit import (SKIN, GUNMETAL, SATIN, CHROME, COPPER, CHARCOAL, RED, BLACK, RUBBER, BINCLEAR, DUST, GLOVE,
                     BRUSH, GRIP, VENT, LACE, CUFF)
from raster import rasterize
from hardware import B0, B1, BAX
from mark import mark_dist


def rgb(*c):
    return np.array(c, np.float32) / 255.0


HW = {  # mat: (colour, metalness, roughness)
    GUNMETAL: (rgb(74, 76, 84), 0.55, 0.38), SATIN: (rgb(104, 106, 114), 0.55, 0.3), CHROME: (rgb(205, 210, 218), 1.0, 0.1),
    COPPER: (rgb(190, 104, 56), 1.0, 0.3), CHARCOAL: (rgb(40, 40, 44), 0.0, 0.42), GRIP: (rgb(32, 32, 36), 0.0, 0.62),
    RED: (rgb(220, 36, 40), 0.0, 0.3), BLACK: (rgb(14, 14, 16), 0.0, 0.6), RUBBER: (rgb(40, 38, 40), 0.0, 0.85),
    BINCLEAR: (rgb(220, 240, 245), 0.0, 0.05), VENT: (rgb(74, 76, 84), 0.55, 0.38), BRUSH: (rgb(30, 28, 30), 0.0, 0.25),
    GLOVE: (rgb(220, 36, 40), 0.0, 0.35), DUST: (rgb(128, 124, 118), 0.0, 0.95),
}
SKIN_BASE, SKIN_TOP, SKIN_CREASE = rgb(140, 84, 54), rgb(166, 110, 80), rgb(84, 46, 32)
SSS, VEIN = rgb(150, 70, 48), rgb(120, 82, 60)


class Ctx:
    """Shared fields: the skin SDF, the AO occluder (skin + coarse hardware), projected vein paths."""

    def __init__(self):
        self.tree = A.skin_tree()
        self.skin = lambda p: sdf.evaluate(self.tree, p)
        occ = [self.tree]
        L = sdf.Leaf
        occ += [L(lambda p: sdf.cyl(p, B0, B1, 3.7), (B0 + B1) / 2, 4.8),
                L(lambda p: sdf.cyl(p, (0, 12.4, -1.9), (0, 12.4, 7.2), 3.1), (0, 12.4, 2.6), 5.6),
                L(lambda p: sdf.cyl(p, B0 + BAX * 6.15, B0 + BAX * 7.36, 3.8), B0 + BAX * 6.8, 4.0),
                L(lambda p: sdf.rbox(p, (0, 1.38, -12.8), (6.2, 1.0, 0.95), 0.42), (0, 1.4, -12.8), 6.4),
                L(lambda p: sdf.cyl(p, (-5.85, 1.2, -14.25), (5.85, 1.2, -14.25), 1.08), (0, 1.2, -14.25), 6.0),
                L(lambda p: sdf.cyl(p, (0, 3.6, -13.42), (0, 8.9, -13.0), 0.62), (0, 6.2, -13.2), 3.0),
                L(lambda p: sdf.cyl(p, (0, 8.55, -12.98), (0, 11.75, -12.75), 0.98), (0, 10.1, -12.9), 2.0)]
        for s in (-1, 1):
            occ.append(L(lambda p, s=s: sdf.cyl(p, (s * 3.5, 2.4, 7.5), (s * 6.1, 2.4, 7.5), 2.42), (s * 4.8, 2.4, 7.5), 3.0))
        self.occ_tree = sdf.Union(occ, 0)
        self.occ = lambda p: sdf.evaluate(self.occ_tree, p, band=1.2)
        self.veins = A.project_paths(A.vein_paths(), self.skin)


def png(a):
    b = io.BytesIO()
    Image.fromarray(a).save(b, "PNG", optimize=True)
    return b.getvalue()


def texels(part, res):
    P = np.zeros((len(part.f), 3, 3))
    P[:, :, :2] = part.uv[part.f] * res
    ids, bar, _ = rasterize(P, res, res)
    cov = np.flatnonzero(ids >= 0)
    t = ids[cov]
    b = bar[cov].astype(np.float64)
    tri = part.f[t]

    def interp(a):
        return (a[tri] * b[:, :, None]).sum(1)
    pos = interp(part.v)
    n = interp(part.n)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    tg = interp(part.tan[:, :3])
    tg -= n * np.einsum("ij,ij->i", tg, n)[:, None]
    tg /= np.maximum(np.linalg.norm(tg, axis=1, keepdims=True), 1e-9)
    w = np.sign(part.tan[tri[:, 0], 3])
    bt = np.cross(n, tg) * w[:, None]
    brush = interp(part.brush)
    brush /= np.maximum(np.linalg.norm(brush, axis=1, keepdims=True), 1e-9)
    return dict(cov=cov, pos=pos.astype(np.float32), n=n, t=tg, b=bt, mat=part.mat[t], brush=brush)


def ao(ctx, p, n, dists=(0.12, 0.3, 0.6, 1.1)):
    acc = np.zeros(len(p))
    for i, d in enumerate(dists):
        v = ctx.occ((p + n * d).astype(np.float32))
        acc += np.clip((d - v) / d, 0, 1) * (0.5 ** i)
    return np.clip(1 - acc * 0.55, 0, 1)


def height_grad(fn, p, T, Bt, h=0.008):
    gT = (fn(p + T * h) - fn(p - T * h)) / (2 * h)
    gB = (fn(p + Bt * h) - fn(p - Bt * h)) / (2 * h)
    return gT, gB


# ---------------- skin ----------------
def skin_detail(ctx, head):
    def D(p):
        p = p.astype(np.float32)
        h = A.vein_field(p, ctx.veins) + A.striation_field(p) - A.pores(p)
        if head:
            h = h - A.face_folds(p)
        return h
    return D


def paint_skin(ctx, X, head=False):
    p, n = X["pos"], X["n"]
    N = len(p)
    gS = sdf.grad(ctx.skin, p, 0.015)
    nh = gS / np.maximum(np.linalg.norm(gS, axis=1, keepdims=True), 1e-9)
    nh = np.where((np.einsum("ij,ij->i", nh, n) > 0.2)[:, None], nh, n)
    h = 0.1
    lap = -6 * ctx.skin(p)
    for i in range(3):
        e = np.zeros(3, np.float32)
        e[i] = h
        lap += ctx.skin(p + e) + ctx.skin(p - e)
    curv = np.clip(lap / (h * h) * 0.12, -1.5, 1.5)
    occl = ao(ctx, p, nh)
    mott = sdf.fbm(p, 0.7, 3, 21)
    fine = sdf.vnoise(p, 0.08, 4)
    col = np.tile(SKIN_BASE, (N, 1))
    col = col + (SKIN_TOP - col) * np.clip(curv * 0.45, 0, 0.55)[:, None]
    col = col + (SKIN_CREASE - col) * np.clip(-curv * 0.55, 0, 0.7)[:, None]
    col = col * (1 + 0.07 * mott + 0.03 * fine)[:, None]
    veins = A.vein_field(p, ctx.veins)
    vm = np.clip(veins / 0.03, 0, 1)
    col = col + (VEIN - col) * (0.3 * vm)[:, None]
    pr = A.pores(p) / 0.0011
    col = col * (1 - 0.06 * pr)[:, None]
    # warm "subsurface" in the creases, then cavity AO
    col = col + (SSS - col) * (np.clip(1 - occl, 0, 1) * 0.6)[:, None]
    col = col * (0.42 + 0.58 * occl)[:, None]
    sweat = np.clip(0.35 + 0.65 * nh[:, 1], 0, 1) * np.clip(0.55 + curv * 0.5, 0, 1)
    rough = 0.6 - 0.3 * sweat + 0.1 * pr
    metal = np.zeros(N)
    # knuckles, elbows and wrist creases a touch darker
    for s in (-1, 1):
        for c, r in (((s * 4.55, 2.95, -13.25), 0.75), ((s * 5.0, 7.35, -9.75), 0.55)):
            m = np.clip(1 - sdf.L(p - np.array(c, np.float32)) / r, 0, 1)
            col = col * (1 - 0.18 * m)[:, None]
    if head:
        col, rough, metal = paint_face(p, col, rough, metal)
    D = skin_detail(ctx, head)
    gT, gB = height_grad(D, p, X["t"], X["b"])
    # Micro detail only (veins, pores, folds, striations) as height-gradient tilts: robust to the tangent basis
    # Roblox rebuilds (MikkTSpace); the large forms live in the 7-18k triangle geometry, not in the map.
    ts = np.stack([-gT, -gB, np.ones(N)], 1)
    lum = (col * [0.3, 0.59, 0.11]).sum(1, keepdims=True)
    col = lum + (col - lum) * 0.88
    return col, rough, metal, ts


def paint_face(p, col, rough, metal):
    q = A.head_local(p)
    # lips
    lm = np.clip(1.2 - np.sqrt((q[:, 0] / 0.64) ** 2 + ((q[:, 1] + 1.34) / 0.3) ** 2), 0, 1) * (q[:, 2] < -1.85)
    col = col + (rgb(104, 56, 44) - col) * (np.clip(lm * 3, 0, 1) * 0.9)[:, None]
    ml = np.clip(1 - np.abs(q[:, 1] + 1.35 + 0.08 * (q[:, 0] / 0.62) ** 2) / 0.05, 0, 1) * (np.abs(q[:, 0]) < 0.66) * (q[:, 2] < -1.9)
    col = col * (1 - 0.65 * ml)[:, None]
    rough = rough + (0.45 - rough) * np.clip(lm * 3, 0, 1)
    # brows: a faint darker stipple on the ridge
    bm = (np.abs(q[:, 1] - 0.45 - 0.08 * (np.abs(q[:, 0]) - 0.7) ** 2 * -1) < 0.12) & (np.abs(q[:, 0]) > 0.15) & \
         (np.abs(q[:, 0]) < 1.35) & (q[:, 2] < -1.5)
    col[bm] *= 0.93
    # the face mark (our own drawing), cylindrically projected round the head, his LEFT side only
    xm = 2.0 * np.arctan2(q[:, 0], -q[:, 2])
    md = mark_dist(xm, q[:, 1])
    texel = 0.012
    a = np.clip(0.5 - md / texel, 0, 1) * (q[:, 2] < 0.8) * (q[:, 0] < 0.05) * 0.9
    col = col + (rgb(32, 24, 24) - col) * a[:, None]
    # eyes
    for ec in A.eye_centres():
        d = p - ec
        r = np.linalg.norm(d, axis=1)
        on = r < 0.27 * A.HS.min() + 0.03
        v = d / np.maximum(r[:, None], 1e-9)
        c = -v[:, 2]
        white = rgb(160, 140, 124) * (0.78 + 0.22 * c[:, None])
        e = np.where((c > np.cos(0.43))[:, None], rgb(46, 28, 20), white)
        e = np.where((c > np.cos(0.17))[:, None], rgb(10, 7, 6), e)
        catch = (v[:, 1] - 0.16) ** 2 + (v[:, 0] + 0.12) ** 2 < 0.004
        e = np.where(catch[:, None], rgb(240, 226, 205), e)
        col = np.where(on[:, None], e, col)
        rough = np.where(on, 0.08, rough)
    # gold tooth
    td = sdf.rbox(q.astype(np.float32), A.TOOTH_LOCAL, A.TOOTH_HALF, 0.025)
    gold = td < 0.02
    col[gold] = rgb(255, 196, 56)
    rough[gold] = 0.2
    metal[gold] = 1.0
    hl = gold & (q[:, 1] > -1.31) & (q[:, 0] < -0.26)
    col[hl] = rgb(255, 240, 200)
    return col, rough, metal


# ---------------- hardware ----------------
def brushed(p, d, seed=1):
    q = p - d * np.einsum("ij,ij->i", p, d)[:, None] * 0.97
    return sdf.vnoise(q.astype(np.float32), 0.02, seed) * 0.6 + sdf.vnoise(q.astype(np.float32), 0.006, seed + 3) * 0.4


def hw_height(mat, brushdir):
    def D(p):
        p = p.astype(np.float32)
        h = np.zeros(len(p), np.float32)
        m = (mat == GUNMETAL) | (mat == SATIN) | (mat == VENT)
        if m.any():
            h[m] = brushed(p[m], brushdir[m]) * 0.0012
        m = mat == GRIP
        if m.any():
            q = p[m]
            a = q[:, 2] * 22 + np.arctan2(q[:, 1] - 19.0, q[:, 0]) * 7
            b = q[:, 2] * 22 - np.arctan2(q[:, 1] - 19.0, q[:, 0]) * 7
            h[m] = (np.abs(np.sin(a)) + np.abs(np.sin(b))) * 0.006
        m = mat == RUBBER
        if m.any():
            q = p[m]
            ang = np.arctan2(q[:, 1] - 2.4, q[:, 2] - 7.5) * 2.42
            xc = np.abs(np.abs(q[:, 0]) - 4.8)
            s = (ang + xc * 0.55) / 0.5
            groove = np.clip(np.abs(s - np.round(s)) * 4 - 0.6, 0, 1)
            r = np.hypot(q[:, 1] - 2.4, q[:, 2] - 7.5)
            h[m] = groove * 0.03 * (r > 2.3)
        m = mat == VENT
        if m.any():
            q = p[m]
            r = np.hypot(q[:, 0], q[:, 1] - 12.4)
            a = np.arctan2(q[:, 1] - 12.4, q[:, 0])
            slot = ((a * 18 / (2 * np.pi)) % 1 < 0.45) & (r > 0.85) & (r < 2.45) & (q[:, 2] > 7.05)
            h[m] = h[m] - slot * 0.05
        m = mat == BRUSH
        if m.any():
            q = p[m]
            a = np.arctan2(q[:, 1] - 1.2, q[:, 2] + 14.25)
            h[m] = np.abs(np.sin(a * 60 + q[:, 0] * 3)) * 0.004
        m = mat == GLOVE
        if m.any():
            h[m] = -np.clip(1 - sdf.cellular(p[m], 0.05, 5) / 0.5, 0, 1) * 0.002
        m = mat == DUST
        if m.any():
            h[m] = sdf.fbm(p[m], 0.12, 3, 8) * 0.03
        return h
    return D


def paint_hw(ctx, X, gloves=None):
    p, n, mat = X["pos"], X["n"], X["mat"]
    N = len(p)
    col = np.zeros((N, 3), np.float32)
    metal = np.zeros(N)
    rough = np.zeros(N)
    for k, (c, me, ro) in HW.items():
        m = mat == k
        col[m] = c
        metal[m] = me
        rough[m] = ro
    br = brushed(p, X["brush"])
    m = np.isin(mat, [GUNMETAL, SATIN, VENT])
    col[m] *= (1 + 0.06 * br[m])[:, None]
    rough[m] += 0.05 * br[m]
    # vent slots, hub, gold star stamp, LED sockets, bin rims, brush stripes, dust, gloves
    m = mat == VENT
    if m.any():
        q = p[m]
        r = np.hypot(q[:, 0], q[:, 1] - 12.4)
        a = np.arctan2(q[:, 1] - 12.4, q[:, 0])
        slot = ((a * 18 / (2 * np.pi)) % 1 < 0.45) & (r > 0.85) & (r < 2.45) & (q[:, 2] > 7.05)
        c = col[m]
        c[slot] = rgb(12, 12, 14)
        c[(r < 0.8) & (q[:, 2] > 7.05)] = HW[CHROME][0]
        col[m] = c
        mm = metal[m]
        mm[r < 0.8] = 1
        metal[m] = mm
    m = (mat == GUNMETAL) & (np.abs(p[:, 0]) > 2.9) & (np.abs(p[:, 2] - 3.2) < 0.6) & (np.abs(p[:, 1] - 12.4) < 0.6)
    if m.any():
        q = p[m]
        a = np.arctan2(q[:, 1] - 12.4, q[:, 2] - 3.2)
        r = np.hypot(q[:, 1] - 12.4, q[:, 2] - 3.2)
        star = r < 0.42 * (0.5 + 0.5 * np.abs(np.cos(2.5 * a)) ** 3)
        c = col[m]
        c[star] = rgb(230, 180, 60)
        col[m] = c
        rr = rough[m]
        rr[star] = 0.25
        rough[m] = rr
    m = (mat == GUNMETAL) & (p[:, 2] < -15.3) & (p[:, 1] < 0.75)
    for xc in (-3.2, 0.0, 3.2):
        s = m & (np.abs(p[:, 0] - xc) < 0.44) & (np.abs(p[:, 1] - 0.42) < 0.2)
        col[s] = rgb(14, 14, 16)
        metal[s] = 0
        rough[s] = 0.4
    m = mat == BINCLEAR
    if m.any():
        h = (p[m] - B0) @ BAX
        c = col[m]
        c[(h > 5.95) | (h < 0.35)] = rgb(245, 248, 250)
        col[m] = c
    m = mat == BRUSH
    if m.any():
        q = p[m]
        a = np.arctan2(q[:, 1] - 1.2, q[:, 2] + 14.25)
        s = (a / (2 * np.pi) + q[:, 0] / 4.2) % 0.5
        band = s < 0.11
        c = col[m] * (1 + 0.25 * sdf.vnoise(q, 0.03, 2))[:, None]
        c[band] = HW[COPPER][0]
        col[m] = c
        mm = metal[m]
        mm[band] = 0.6
        metal[m] = mm
    m = mat == DUST
    if m.any():
        q = p[m]
        f = sdf.fbm(q, 0.25, 4, 30)
        lint = np.abs(sdf.vnoise(q * [1, 3, 1], 0.08, 31)) < 0.04
        c = rgb(128, 124, 118) * (1 + 0.22 * f)[:, None]
        c[lint] = rgb(82, 78, 74)
        fl = sdf.vnoise(q, 0.05, 40)
        c[fl > 0.93] = rgb(200, 50, 40)
        c[fl < -0.93] = rgb(225, 180, 60)
        col[m] = c
    m = mat == GLOVE
    if m.any() and gloves is not None:
        s = gloves
        W = A.WR(s).astype(np.float64)
        up = (A.EL(s) - A.WR(s)).astype(np.float64)
        up /= np.linalg.norm(up)
        q = p[m].astype(np.float64)
        t = (q - W) @ up
        c = col[m]
        rr = rough[m]
        band = (t > 1.3) & (t < 1.72)
        c[band] = rgb(24, 22, 24)
        back = q[:, 2] - W[2] > 0.35
        lace = back & (t > 0.25) & (t < 1.25) & (np.abs(((q[:, 0] - W[0]) * 2.2 + t * 3.2) % 1.0 - 0.5) < 0.09) & \
            (np.abs(q[:, 0] - W[0]) < 0.45)
        lace |= back & (t > 0.25) & (t < 1.25) & (np.abs(((q[:, 0] - W[0]) * 2.2 - t * 3.2) % 1.0 - 0.5) < 0.09) & \
            (np.abs(q[:, 0] - W[0]) < 0.45)
        c[lace] = rgb(236, 226, 200)
        rr[lace] = 0.7
        col[m] = c
        rough[m] = rr
    occl = ao(ctx, p, n)
    gl = mat == GLOVE
    col = col * (0.5 + 0.5 * occl)[:, None]
    col[gl] = col[gl] + (rgb(150, 20, 24) - col[gl]) * np.clip(1 - occl[gl], 0, 1)[:, None] * 0.6
    D = hw_height(mat, X["brush"])
    gT, gB = height_grad(D, p, X["t"], X["b"])
    ts = np.stack([-gT, -gB, np.ones(N)], 1)
    return col, rough, metal, ts


def finish(X, res, col, rough, metal, ts):
    cov = X["cov"]
    mask = np.zeros(res * res, bool)
    mask[cov] = True
    mask = mask.reshape(res, res)
    _, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)

    def img(vals, ch):
        a = np.zeros((res * res, ch), np.float32)
        a[cov] = vals.reshape(len(cov), ch)
        a = a.reshape(res, res, ch)
        return a[iy, ix]
    ts = ts / np.maximum(np.linalg.norm(ts, axis=1, keepdims=True), 1e-9)
    c = np.clip(img(col, 3), 0, 1)
    nm = img(ts * 0.5 + 0.5, 3)
    mr = np.zeros((res, res, 3), np.float32)
    mr[..., 0] = 1.0
    mr[..., 1] = np.clip(img(rough, 1)[..., 0], 0.03, 1)
    mr[..., 2] = np.clip(img(metal, 1)[..., 0], 0, 1)
    to8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
    return to8(c), to8(nm), to8(mr)


def bake(ctx, part, res, kind, glove_side=None):
    X = texels(part, res)
    if kind in ("skin", "head"):
        col, rough, metal, ts = paint_skin(ctx, X, head=kind == "head")
        hw = X["mat"] != SKIN
        if hw.any():   # leg fenders / knee cups inside a skin node
            Y = {k: (v[hw] if k != "cov" else v[hw]) for k, v in X.items()}
            c2, r2, m2, t2 = paint_hw(ctx, Y)
            col[hw], rough[hw], metal[hw], ts[hw] = c2, r2, m2, t2
    else:
        col, rough, metal, ts = paint_hw(ctx, X, glove_side)
    return finish(X, res, col, rough, metal, ts)
