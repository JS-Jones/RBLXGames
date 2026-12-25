"""RGBA renders of meshlib nodes (magenta key, supersampled)."""
import numpy as np
from PIL import Image
import nodes as N
import kit
M = kit.M
MAG = np.array([1.0, 0.0, 1.0])

def key(im, ss):
    a = np.asarray(im.convert("RGB")).astype(np.int16)
    bg = (a[..., 0] >= 250) & (a[..., 1] <= 5) & (a[..., 2] >= 250)
    rgba = np.dstack([a.astype(np.uint8), np.where(bg, 0, 255).astype(np.uint8)])
    out = Image.fromarray(rgba, "RGBA")
    if ss > 1:
        # premultiply for clean downsampling
        p = rgba.astype(np.float32); p[..., :3] *= p[..., 3:4] / 255
        W, H = out.size
        pi = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8), "RGBA").resize((W // ss, H // ss), Image.LANCZOS)
        q = np.asarray(pi).astype(np.float32); al = np.maximum(q[..., 3:4], 1)
        q[..., :3] = np.clip(q[..., :3] * 255 / al, 0, 255)
        out = Image.fromarray(q.astype(np.uint8), "RGBA")
    return out

def with_mag(fn):
    old = (M.SKY_TOP, M.SKY_LOW)
    M.SKY_TOP = MAG.copy(); M.SKY_LOW = MAG.copy()
    try:
        return fn()
    finally:
        M.SKY_TOP, M.SKY_LOW = old

def shot(nodes, eye, tgt, W, H, fov, poses=None, colors=None, scale=1.0, ss=2):
    im = with_mag(lambda: kit.shot(nodes, eye, tgt, W * ss, H * ss, fov, "", poses, scale=scale, colors=colors))
    return key(im, ss)

def rotx(d): return M.rot((1, 0, 0), d)
def roty(d): return M.rot((0, 1, 0), d)
def rotz(d): return M.rot((0, 0, 1), d)

def bird(kind, wing=0.0, yaw=0.0, head=0.0, tail=0.0, body=None, prefix=""):
    """nodes list + poses for pigeon or hawk; wing roll degrees (positive = up?), body = (R, t)."""
    nd = N.pigeon() if kind == "pigeon" else N.hawk()
    if kind == "pigeon":
        piv = N.PIG_PIV
    else:
        import json
        piv = {k: np.array(v) for k, v in json.load(open(N.A + "/hawk/out/pivots.json"))["pivots"].items()}
    Rb, tb = body if body else (np.eye(3), np.zeros(3))
    P = {}
    def chain(R, t): return Rb @ R, Rb @ t + tb
    P[prefix + "Body"] = (Rb, tb)
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        R = M.rot((0, 1, 0), -yaw * s) @ M.rot((0, 0, 1), wing * s)
        P[prefix + nm] = chain(*M.about(R, piv[nm]))
    P[prefix + "Head"] = chain(*M.about(M.rot((1, 0, 0), head), piv["Head"]))
    P[prefix + "Tail"] = chain(*M.about(M.rot((1, 0, 0), tail), piv["Tail"]))
    lst = [dict(v, name=prefix + k) for k, v in nd.items()]
    return lst, P

SEAL = np.array([220, 38, 56]) / 255
BRASS = np.array([210, 162, 60]) / 255

def tower(goods, tilts, yaws=None, base=(0.0, 4.55, 0.55), prefix="C", detach=None, tiltx=None):
    """crate nodes + local poses; tilts: per-crate relative roll (deg, about z); returns lst, P (local, unposed)."""
    g = N.gear()
    yaws = yaws or [0] * len(goods)
    lst, P = [], {}
    R = np.eye(3); c = np.array(base, float); prevR = np.eye(3)
    for i, gd in enumerate(goods):
        Ri = prevR @ rotz(tilts[i]) @ rotx((tiltx or [0] * len(goods))[i]) @ roty(yaws[i] - (yaws[i - 1] if i else 0))
        if i:
            c = c + prevR @ np.array([0, 0.6, 0]) + Ri @ np.array([0, 0.6, 0])
        nm = f"{prefix}{i}"
        lst.append(dict(g["Crate" + gd], name=nm))
        P[nm] = (Ri, c.copy())
        prevR = Ri
    return lst, P

def compose(P, Rb, tb):
    return {k: (Rb @ R, Rb @ t + tb) for k, (R, t) in P.items()}

def postie(goods, tilts, yaws=None, wing=30, head=0, tail=0, body=None, prefix="", cap=True, tiltx=None, wyaw=0):
    Rb, tb = body if body else (np.eye(3), np.zeros(3))
    lst, P = bird("pigeon", wing=wing, yaw=wyaw, head=head, tail=tail, body=(Rb, tb), prefix=prefix)
    g = N.gear()
    if cap:
        Rh, th = P[prefix + "Head"]
        Rc = rotx(23)
        lst.append(dict(g["Cap"], name=prefix + "Cap")); P[prefix + "Cap"] = (Rh @ Rc, Rh @ np.array([0, 4.38, -1.47]) + th)
    lst.append(dict(g["Satchel"], name=prefix + "Satchel")); P[prefix + "Satchel"] = (Rb, tb)
    if goods:
        cl, cp = tower(goods, tilts, yaws, prefix=prefix + "C", tiltx=tiltx)
        lst += cl; P.update(compose(cp, Rb, tb))
    return lst, P
