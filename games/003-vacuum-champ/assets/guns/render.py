"""Offline preview renderer for the baked guns (adapted from assets/boss/render.py): visibility buffer, per-pixel
shading with the baked colour / normal / roughness-metalness maps, a warm key, a cool fill, a sunset rim and a studio
environment for the metals. Glow nodes render as flat emissive. Roblox will not look identical: this checks shape,
proportion, materials and texture detail honestly before upload."""
import numpy as np

from raster import rasterize


def look(eye, tgt):
    e = np.asarray(eye, float)
    f = np.asarray(tgt, float) - e
    f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0])
    r /= np.linalg.norm(r)
    u = np.cross(r, f)
    return e, f, r, u


def sample(img, uv):
    h, w = img.shape[:2]
    x = np.clip(uv[:, 0] * w - 0.5, 0, w - 1.001)
    y = np.clip(uv[:, 1] * h - 0.5, 0, h - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    a = img[y0, x0] * (1 - fx) + img[y0, x0 + 1] * fx
    b = img[y0 + 1, x0] * (1 - fx) + img[y0 + 1, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def env(d):
    """Warm den studio: two soft boxes (warm window, cool ceiling), dark floor."""
    y = d[:, 1:2]
    base = np.array([0.30, 0.24, 0.21]) * (0.5 + 0.5 * np.clip(y, 0, 1)) + np.array([0.06, 0.04, 0.03])
    floor = np.array([0.08, 0.05, 0.04])
    c = np.where(y > 0, base, floor + (base - floor) * np.clip(1 + y * 3, 0, 1))
    win = np.exp(-((y[:, 0] - 0.25) / 0.2) ** 2) * np.clip(-d[:, 0] * 0.8 + 0.2, 0, 1) ** 3
    top = np.exp(-((y[:, 0] - 0.95) / 0.12) ** 2)
    return c + win[:, None] * np.array([2.6, 1.7, 0.9]) + top[:, None] * np.array([1.2, 1.25, 1.35])


def render(baked, eye, tgt, W, H, fov, glow_col=(1.0, 0.85, 0.55), glow_alpha=1.0, bg=True):
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    key = np.array([-0.5, 0.7, -0.35]); key /= np.linalg.norm(key)
    fill = np.array([0.6, 0.3, 0.5]); fill /= np.linalg.norm(fill)
    rimd = np.array([0.3, 0.4, 0.9]); rimd /= np.linalg.norm(rimd)
    cimg, nimg, mimg = (a.astype(np.float32) / 255 for a in baked["atlas"])
    geo = [(nd, False) for nd in baked["nodes"]]
    if glow_alpha > 0:
        geo += [(nd, True) for nd in baked["glow"] if nd["name"] != "Muzzle"]

    def proj(v):
        d = v - e
        zc = d @ f
        return np.stack([W / 2 + fl * (d @ r) / zc, H / 2 - fl * (d @ u) / zc, zc], 1)
    P, owner, base = [], [], []
    for i, (nd, _) in enumerate(geo):
        pp = proj(nd["v"])[nd["f"]]
        P.append(pp)
        owner.append(np.full(len(nd["f"]), i))
        base.append(np.arange(len(nd["f"])))
    ids, bar, zb = rasterize(np.concatenate(P), W, H)
    owner, base = np.concatenate(owner), np.concatenate(base)
    out = np.zeros((W * H, 3))
    pix = np.flatnonzero(ids >= 0)
    oi, ti = owner[ids[pix]], base[ids[pix]]
    for i in np.unique(oi):
        nd, isglow = geo[i]
        sel = oi == i
        px = pix[sel]
        tri = nd["f"][ti[sel]]
        b = bar[px][:, :, None].astype(float)
        Pp = (nd["v"][tri] * b).sum(1)
        N = (nd["n"][tri] * b).sum(1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        V = e - Pp
        V /= np.linalg.norm(V, axis=1, keepdims=True)
        if isglow:
            g = np.array(glow_col) * (1.4 + 0.4 * np.clip(N @ (-f), 0, 1))[:, None]
            out[px] = g
            continue
        uv = (nd["uv"][tri] * b).sum(1)
        T = (nd["tan"][tri, :3] * b).sum(1)
        T -= N * np.einsum("ij,ij->i", T, N)[:, None]
        T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        Bt = np.cross(N, T) * np.sign(nd["tan"][tri[:, 0], 3])[:, None]
        alb = sample(cimg, uv) ** 2.2
        nm = sample(nimg, uv) * 2 - 1
        N = nm[:, 0:1] * T + nm[:, 1:2] * Bt + nm[:, 2:3] * N
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        mr = sample(mimg, uv)
        rough, metal = mr[:, 1], mr[:, 2]
        NV = np.clip(np.einsum("ij,ij->i", N, V), 1e-3, 1)
        F0 = 0.04 * (1 - metal[:, None]) + alb * metal[:, None]
        Fr = F0 + (1 - F0) * ((1 - NV) ** 5)[:, None] * (1 - rough[:, None]) ** 2
        col = np.zeros_like(alb)
        for L, Lc in ((key, np.array([2.4, 1.95, 1.5])), (fill, np.array([0.35, 0.42, 0.55])), (rimd, np.array([1.3, 0.8, 0.45]))):
            NL = np.clip(N @ L, 0, 1)
            Hh = L + V
            Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
            a2 = np.maximum(rough, 0.06) ** 4
            NH = np.clip(np.einsum("ij,ij->i", N, Hh), 0, 1)
            D = a2 / (np.pi * (NH * NH * (a2 - 1) + 1) ** 2)
            spec = Fr * (D * NL / (4 * NV + 1e-3))[:, None] * 0.6
            col += (alb * (1 - metal[:, None]) * NL[:, None] / np.pi * 2.2 + spec) * Lc
        R = 2 * NV[:, None] * N - V
        envc = env(R)
        envc = envc + (np.array([0.32, 0.27, 0.24]) - envc) * rough[:, None] ** 0.6
        hemi = np.array([0.16, 0.14, 0.14]) + (N[:, 1:2] * 0.5 + 0.5) * np.array([0.14, 0.12, 0.1])
        col += alb * (1 - metal[:, None]) * hemi + Fr * envc * 0.9
        out[px] = col
    hit = ids >= 0
    if bg:
        yy = np.repeat(np.linspace(0, 1, H), W)
        xx = np.tile(np.linspace(-1, 1, W), H)
        vign = 1 - 0.35 * (xx ** 2)
        back = ((1 - yy)[:, None] * np.array([0.20, 0.13, 0.11]) + yy[:, None] * np.array([0.06, 0.045, 0.045])) * vign[:, None]
        out[~hit] = back[~hit]
    img = out.reshape(H, W, 3) * 0.95
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)
    return (np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8), hit.reshape(H, W)


def supersample(baked, eye, tgt, W, H, fov, ss=2, **kw):
    from PIL import Image
    img, _ = render(baked, eye, tgt, W * ss, H * ss, fov, **kw)
    return np.asarray(Image.fromarray(img).resize((W, H), Image.LANCZOS))
