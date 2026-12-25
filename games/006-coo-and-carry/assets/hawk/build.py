#!/usr/bin/env python3
"""The hawk (game 006): a cheeky comic-villain hawk, never scary. Owner: world-builder.

Same 5 nodes and pivot scheme as the 004 pigeon (Body, Head, WingL, WingR, Tail; Roblox frame, +Y up, facing -Z,
origin = ground under the body), so Models.Pigeon-style poses drive it. Wingspan 16 (2.2 x pigeon), <= 10k tris.
The whole model is shifted so the Body node's bounding-box centre is exactly (0, 2.2, 0) (Models/Mesh Expected.Hawk).
Pivots after the shift are written to out/pivots.json and to the HAWKDATA block in src/shared/Models/Hawk.luau.

    python3 games/006-coo-and-carry/assets/hawk/build.py
"""
import json
import os
import re
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "wb"))
import kit  # noqa: E402
from kit import sdf, rgb, Shape  # noqa: E402

OUT = os.path.join(HERE, "out")
REN = os.path.abspath(os.path.join(HERE, "..", "..", "reviews", "renders"))
LUAU = os.path.abspath(os.path.join(HERE, "..", "..", "src", "shared", "Models", "Hawk.luau"))

BROWN, BROWN_D = rgb(122, 78, 48), rgb(86, 52, 32)
CREAM, BEAK, INK = rgb(236, 214, 170), rgb(255, 180, 40), rgb(44, 36, 60)
YELLOW, WHITE = rgb(255, 206, 60), rgb(250, 250, 246)

H = np.array([0.0, 3.95, -2.55])
NECK = np.array([0.0, 3.25, -1.85])
SH = {-1: np.array([-1.55, 3.05, -0.45]), 1: np.array([1.55, 3.05, -0.45])}
TAILP = np.array([0.0, 2.55, 2.55])
EYEC = {s: H + np.array([0.52 * s, 0.2, -0.95]) for s in (-1, 1)}
EYE_R = 0.4


def V(*a):
    return np.array(a, np.float64)


# ---------------------------------------------------------------- body
def body_shape():
    s = Shape()

    def plumage(p, n, cc):
        out = cc.copy()
        # cream chest with brown chevron bars; brown back
        chest = (p[:, 2] < 0.2) & (n[:, 1] < 0.55) & (p[:, 1] < 3.2)
        t = np.clip((0.6 - p[:, 2]) / 1.2, 0, 1) * np.clip((3.3 - p[:, 1]) / 0.6, 0, 1)
        base = BROWN * (1 - t[:, None]) + CREAM * t[:, None]
        bars = (np.sin((p[:, 1] - np.abs(p[:, 0]) * 0.45) * 7.5) > 0.55) & chest & (t > 0.6)
        base[bars] = base[bars] * 0.55 + BROWN * 0.45
        # scalloped feather edges on the back
        back = t < 0.3
        cel = sdf.cellular(p.astype(np.float32) * np.array([1.0, 1.6, 1.0], np.float32), 0.45, 3)
        base[back] = base[back] * (0.86 + 0.14 * np.clip(cel[back], 0, 1))[:, None]
        out[:] = base
        return out
    s.add(lambda p: sdf.ell(p, (0, 2.45, 0.35), (1.85, 1.55, 2.7)), BROWN, pat=plumage)
    s.add(lambda p: sdf.ell(p, (0, 2.3, -1.15), (1.7, 1.55, 1.55)), CREAM, k=0.6, pat=plumage)
    s.add(lambda p: sdf.ell(p, (0, 3.05, -1.6), (1.05, 0.9, 0.9)), BROWN, k=0.45, pat=plumage)     # neck root
    for x in (-1, 1):   # feathered "trousers" + yellow talons tucked under
        s.add(lambda p, x=x: sdf.ell(p, (0.65 * x, 1.15, -0.35), (0.55, 0.6, 0.6)), CREAM * 0.92, k=0.3)
        s.add(lambda p, x=x: sdf.cap(p, (0.65 * x, 0.85, -0.45), (0.65 * x, 0.35, -0.55), 0.17), YELLOW, k=0.05)
        for dx, dz in ((-0.22, -0.4), (0.0, -0.5), (0.22, -0.4)):
            s.add(lambda p, x=x, dx=dx, dz=dz: sdf.cap(p, (0.65 * x, 0.35, -0.55), (0.65 * x + dx, 0.12, -0.55 + dz), 0.1, 0.05), YELLOW, k=0.04)
            s.add(lambda p, x=x, dx=dx, dz=dz: sdf.sph(p, (0.65 * x + dx * 1.15, 0.1, -0.55 + dz * 1.2), 0.07), INK, k=0.02)
    return s


# ---------------------------------------------------------------- head
def head_shape():
    s = Shape()

    def skin(p, n, cc):
        out = cc.copy()
        # cream cheeks and throat under a brown cap; dark "moustache" stripe below the eye (falcon-ish, comic)
        rel = p - H
        cream = (rel[:, 1] < -0.15) | ((rel[:, 2] < -0.6) & (rel[:, 1] < 0.1))
        out[cream] = CREAM
        stripe = (np.abs(np.abs(rel[:, 0]) - 0.78) < 0.13) & (rel[:, 1] < 0.0) & (rel[:, 1] > -0.75) & (rel[:, 2] < -0.3)
        out[stripe] = BROWN_D
        return out
    s.add(lambda p: sdf.ell(p, H, (1.3, 1.18, 1.35)), BROWN, pat=skin)
    s.add(lambda p: sdf.cap(p, NECK + V(0, -0.2, 0.1), H + V(0, -0.25, 0.25), 0.9), BROWN, k=0.4, pat=skin)
    for x in (-1, 1):
        s.add(lambda p, x=x: sdf.sph(p, EYEC[x], EYE_R), WHITE, k=0.05)
        # the heavy villain brow: a thick Ink ridge sloping down to the beak
        s.add(lambda p, x=x: sdf.cap(p, H + V(1.05 * x, 0.92, -0.72), H + V(0.12 * x, 0.55, -1.32), 0.24, 0.2), INK, k=0.12)
    # back-of-head tuft
    for a, b in ((V(0, 0.9, 0.7), V(0, 1.15, 1.6)), (V(-0.35, 0.8, 0.75), V(-0.6, 0.95, 1.5)), (V(0.35, 0.8, 0.75), V(0.6, 0.95, 1.5))):
        s.add(lambda p, a=a, b=b: sdf.cap(p, H + a, H + b, 0.25, 0.06), BROWN_D, k=0.15)
    # big hooked beak
    s.add(lambda p: sdf.ell(p, H + V(0, -0.2, -1.15), (0.55, 0.5, 0.55)), BEAK, k=0.15)
    s.add(lambda p: sdf.cap(p, H + V(0, -0.05, -1.45), H + V(0, -0.3, -2.15), 0.38, 0.24), BEAK, k=0.12)
    s.add(lambda p: sdf.cap(p, H + V(0, -0.3, -2.15), H + V(0, -0.88, -2.1), 0.24, 0.06), BEAK * 0.8, k=0.1)
    s.add(lambda p: sdf.ell(p, H + V(0, -0.62, -1.45), (0.36, 0.14, 0.42)), BEAK * 0.85, k=0.08)       # lower mandible
    return s


def head_paint(s):
    def fn(p, n, m):
        col, a = s.paint(p, n, m, 0.5, 0.03)
        for x in (-1, 1):
            c = EYEC[x]
            g = kit.sdf.nrm((0.18 * -x, -0.05, -1)).astype(np.float64)      # pupils look a touch inward: cheeky
            v = (p - c)
            d = np.linalg.norm(v, axis=1)
            on = np.abs(d - EYE_R) < 0.08
            vv = v[on] / np.maximum(d[on, None], 1e-6)
            ang = vv @ g
            ec = np.tile(WHITE, (int(on.sum()), 1))
            ec[ang > np.cos(np.radians(42))] = YELLOW
            ec[ang > np.cos(np.radians(26))] = INK * 0.55
            glint = (ang > np.cos(np.radians(24))) & (np.abs(vv[:, 1] - g[1] - 0.17) < 0.07) & (np.abs(vv[:, 0] - g[0] + 0.1 * x) < 0.07)
            ec[glint] = WHITE
            # heavy upper lid (scheming, half-closed under the brow)
            lid = vv[:, 1] > 0.32
            ec[lid] = BROWN * 0.95
            lidline = np.abs(vv[:, 1] - 0.32) < 0.05
            ec[lidline] = INK * 0.8
            rim = ang < np.cos(np.radians(80))
            ec[rim] = ec[rim] * 0.85
            idx = np.flatnonzero(on)
            col[idx] = ec
        # beak: darker hooked tip, light ridge
        rel = p - H
        tip = (rel[:, 2] < -1.95) & (rel[:, 1] < -0.2)
        col[tip] = col[tip] * 0.7 + INK * 0.3
        return col, a
    return fn


# ---------------------------------------------------------------- wings (author the left wing at -X, mirror)
def wing_shape(s_):
    def q(p):
        r = p.copy()
        r[:, 0] *= -s_
        return r
    sh = Shape()

    def feathers(p, n, cc):
        r = q(p)
        x = -r[:, 0]
        out = cc.copy()
        top = n[:, 1] > -0.15
        under = ~top
        out[under] = CREAM * 0.95
        ub = under & (np.sin(x * 4.5) > 0.6)
        out[ub] = out[ub] * 0.8
        # coverts scallops on top, dark primaries at the tips
        cel = sdf.cellular(r.astype(np.float32) * np.array([0.7, 1.0, 1.4], np.float32), 0.5, 5)
        out[top] = out[top] * (0.84 + 0.16 * np.clip(cel[top], 0, 1))[:, None]
        tipw = np.clip((x - 5.4) / 1.0, 0, 1)
        out = out * (1 - tipw[:, None]) + INK * 1.2 * tipw[:, None]
        edge = top & (r[:, 2] > 0.55) & (x > 2.0) & (x < 5.5)
        out[edge] = out[edge] * 0.75
        return out

    def body(p):
        r = q(p)
        d = sdf.ell(r, (-2.6, 3.05, -0.2), (1.35, 0.3, 1.35))
        d = sdf.smin(d, sdf.ell(r, (-4.6, 3.1, 0.0), (1.4, 0.24, 1.2)), 0.5)
        d = sdf.smin(d, sdf.cap(r, (-1.4, 3.05, -0.55), (-2.4, 3.05, -0.75), 0.42, 0.3), 0.3)
        for x0 in (-2.2, -3.0, -3.8, -4.6):           # secondaries: scalloped trailing edge
            d = sdf.smin(d, sdf.cap(r, (x0, 3.05, 0.0), (x0 - 0.1, 3.0, 1.35), 0.32, 0.22), 0.2)
        for tip in ((-7.95, 3.15, 0.0), (-7.6, 3.12, 0.75), (-7.0, 3.08, 1.3), (-6.3, 3.05, 1.65)):   # pointed primaries
            d = sdf.smin(d, sdf.cap(r, (-5.0, 3.1, -0.1), tip, 0.3, 0.1), 0.2)
        return d
    sh.add(body, BROWN, pat=feathers)
    return sh


# ---------------------------------------------------------------- tail
def tail_shape():
    s = Shape()

    def bands(p, n, cc):
        r = np.linalg.norm((p - TAILP)[:, [0, 2]], axis=1)
        out = cc.copy()
        b = (np.sin(r * 4.2) > 0.7) & (r > 1.2)
        out[b] = BROWN_D * 0.8
        out[r > 2.55] = CREAM
        return out
    s.add(lambda p: sdf.ell(p, (0, 2.5, 3.0), (0.85, 0.3, 0.9)), BROWN, pat=bands)
    for tx, tz in ((-1.8, 4.9), (-1.0, 5.25), (0.0, 5.4), (1.0, 5.25), (1.8, 4.9)):
        s.add(lambda p, tx=tx, tz=tz: sdf.cap(p, (tx * 0.15, 2.5, 2.8), (tx, 2.4, tz), 0.3, 0.42), BROWN, k=0.25, pat=bands)
    return s


def main():
    os.makedirs(OUT, exist_ok=True)
    nodes = []
    nodes.append(kit.node("Body", body_shape(), (-2.2, -0.1, -3.0), (2.2, 4.3, 3.4), 0.04, 2700, 512, smooth=5))
    hs = head_shape()
    nodes.append(kit.node("Head", hs, H + V(-1.8, -1.9, -2.6), H + V(1.8, 1.7, 2.0), 0.03, 3100, 512, smooth=4, paint=head_paint(hs)))
    nodes.append(kit.node("WingL", wing_shape(-1), (-8.4, 2.4, -1.5), (-1.0, 3.7, 2.2), 0.035, 1500, 512, smooth=3))
    nodes.append(kit.node("WingR", wing_shape(1), (1.0, 2.4, -1.5), (8.4, 3.7, 2.2), 0.035, 1500, 512, smooth=3))
    nodes.append(kit.node("Tail", tail_shape(), (-2.0, 1.8, 2.0), (2.0, 3.0, 6.7), 0.035, 900, 256, smooth=3))
    # shift so the Body bbox centre is exactly (0, 2.2, 0)
    lo, hi = nodes[0]["v"].min(0), nodes[0]["v"].max(0)
    shift = np.array([0, 2.2, 0]) - (lo + hi) / 2
    shift[0] = 0
    for nd in nodes:
        nd["v"] = nd["v"] + shift
    piv = {"Head": NECK + shift, "WingL": SH[-1] + shift, "WingR": SH[1] + shift, "Tail": TAILP + shift}
    tips = {"WingL": V(-7.9, 3.15, 0.2) + shift, "WingR": V(7.9, 3.15, 0.2) + shift}
    tris = kit.export(nodes, os.path.join(OUT, "hawk.glb"))
    info = kit.bbox(nodes)
    json.dump({"nodes": info, "pivots": {k: v.round(3).tolist() for k, v in piv.items()},
               "tips": {k: v.round(3).tolist() for k, v in tips.items()}}, open(os.path.join(OUT, "pivots.json"), "w"), indent=1)
    print(f"hawk.glb: {tris} tris", {k: v["tris"] for k, v in info.items()}, "body centre", info["Body"]["centre"])
    write_luau(piv, tips)
    previews(nodes, {k: v for k, v in piv.items()})


def write_luau(piv, tips):
    if not os.path.exists(LUAU):
        return
    f = lambda v: f"Vector3.new({v[0]:.3f}, {v[1]:.3f}, {v[2]:.3f})"  # noqa: E731
    blk = "\n".join(["-- BEGIN HAWKDATA (generated by assets/hawk/build.py; do not edit by hand)", "local PIVOTS = {"]
                    + [f"\t{k} = {f(v)}," for k, v in piv.items()] + ["}", "local TIPS = {"]
                    + [f"\t{k} = {f(v)}," for k, v in tips.items()] + ["}", "-- END HAWKDATA"])
    src = open(LUAU).read()
    new, n = re.subn(r"-- BEGIN HAWKDATA.*?-- END HAWKDATA", lambda m: blk, src, flags=re.S)
    if n:
        open(LUAU, "w").write(new)
        print("  HAWKDATA written")


def pose(piv, roll=0.0, yaw=0.0, head=0.0, tail=0.0, body=None):
    Rb, tb = body if body else (np.eye(3), np.zeros(3))
    P = {"Body": (Rb, tb)}

    def chain(R, t):
        return Rb @ R, Rb @ t + tb
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        R = kit.M.rot((0, 1, 0), -yaw * s) @ kit.M.rot((0, 0, 1), roll * s)
        P[nm] = chain(*kit.M.about(R, piv[nm]))
    P["Head"] = chain(*kit.M.about(kit.M.rot((1, 0, 0), head), piv["Head"]))
    P["Tail"] = chain(*kit.M.about(kit.M.rot((1, 0, 0), tail), piv["Tail"]))
    return P


def previews(nodes, piv):
    os.makedirs(REN, exist_ok=True)
    tiles = []
    sc = 0.55   # the renderer's shadow window is 26 studs: shrink the scene uniformly
    for P, eye, tgt, lab in ((pose(piv, 6), (-15, 12, -16), (0, 2.6, 0.5), "hawk: glide (iso)"),
                             (pose(piv, 6), (3, 4.4, -15), (0, 3.4, 0), "front: the villain brow"),
                             (pose(piv, 6), (-17, 3.4, -0.5), (0, 2.8, 0.8), "side"),
                             (pose(piv, 18, 50, -10, body=kit.M.about(kit.M.rot((1, 0, 0), -35), (0, 2.5, 0))), (-15, 9, -14), (0, 2.5, 0), "dive")):
        im = kit.shot(nodes, eye, tgt, 800, 600, 40, lab, P, scale=sc)
        tiles.append(kit.M.with_inset(im, 64, 3))
    kit.sheet(tiles, 2, os.path.join(REN, "hawk_v2.png"))
    print("preview -> reviews/renders/hawk_v2.png")


if __name__ == "__main__":
    main()
