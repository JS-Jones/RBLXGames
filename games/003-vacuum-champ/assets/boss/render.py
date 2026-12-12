"""Offline preview renderer for the baked boss: visibility buffer + per-pixel PBR-ish shading with the baked colour,
normal and roughness/metalness maps, a shadow-mapped warm key light, a sunset rim light, a fake room environment for
the metals, and the 50% transparent bin. Roblox will not look identical; this is for honest proportion/texture checks."""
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
    """Warm den at sunset: bright window band behind-right, warm ceiling, dark wood floor."""
    y = d[:, 1:2]
    sky = np.array([0.8, 0.66, 0.55]) * (0.6 + 0.4 * np.clip(y, 0, 1))
    floor = np.array([0.16, 0.09, 0.06])
    c = np.where(y > 0, sky, floor + (sky - floor) * np.clip(1 + y * 4, 0, 1))
    win = np.exp(-((y[:, 0] - 0.15) / 0.18) ** 2) * np.clip(d[:, 0] * 0.7 + d[:, 2] * 0.7, 0, 1) ** 2
    return c + win[:, None] * np.array([2.2, 1.35, 0.6])


def transform(node, M):
    R, t = M
    v = node["v"] @ R.T + t
    n = node["n"] @ R.T
    tg = node["tan"][:, :3] @ R.T
    return v, n, tg


def render(nodes, poses, eye, tgt, W, H, fov, floor=True, bg=True):
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    key = np.array([-0.55, 0.62, -0.56])
    key /= np.linalg.norm(key)
    rimd = np.array([0.7, 0.35, 0.62])
    rimd /= np.linalg.norm(rimd)
    geo = []
    for nd in nodes:
        if nd.get("hidden"):
            continue
        v, n, tg = transform(nd, poses[nd["name"]])
        geo.append((nd, v, n, tg))
    if floor:
        s = 60
        fv = np.array([[-s, 0, -s], [s, 0, -s], [s, 0, s], [-s, 0, s]], float)
        geo.append(({"name": "_floor", "f": np.array([[0, 2, 1], [0, 3, 2]]), "uv": np.zeros((4, 2)), "tan": np.zeros((4, 4))},
                    fv, np.tile([0, 1.0, 0], (4, 1)), np.tile([1.0, 0, 0], (4, 1))))

    # shadow map (orthographic from the key light)
    lr = np.cross(key, [0, 0, 1.0])
    lr /= np.linalg.norm(lr)
    lu = np.cross(lr, key)
    SM, ext = 1400, 26.0

    def lproj(v):
        c = v - np.array([0, 8, -3])
        return np.stack([(c @ lr / ext * 0.5 + 0.5) * SM, (0.5 - c @ lu / ext * 0.5) * SM, -(c @ key)], 1)
    Ps = [lproj(v)[nd["f"]] for nd, v, n, tg in geo if nd["name"] not in ("_floor", "Bin")]
    _, _, szb = rasterize(np.concatenate(Ps), SM, SM)
    szb = szb.reshape(SM, SM)

    def proj(v):
        d = v - e
        zc = d @ f
        return np.stack([W / 2 + fl * (d @ r) / zc, H / 2 - fl * (d @ u) / zc, zc], 1)

    opaque = [(i, g) for i, g in enumerate(geo) if g[0]["name"] != "Bin"]
    trans = [(i, g) for i, g in enumerate(geo) if g[0]["name"] == "Bin"]

    def vis(items, zbuf=None):
        P, owner, base = [], [], []
        for i, (nd, v, n, tg) in items:
            pp = proj(v)[nd["f"]]
            pp[(pp[:, :, 2] < 0.1).any(1)] = np.nan
            P.append(pp)
            owner.append(np.full(len(nd["f"]), i))
            base.append(np.arange(len(nd["f"])))
        ids, bar, zb = rasterize(np.concatenate(P), W, H, zbuf)
        return ids, bar, zb, np.concatenate(owner), np.concatenate(base)

    def shade(ids, bar, owner, base):
        out = np.zeros((W * H, 3))
        pix = np.flatnonzero(ids >= 0)
        oi = owner[ids[pix]]
        ti = base[ids[pix]]
        for i in np.unique(oi):
            nd, v, n, tg = geo[i]
            sel = oi == i
            px = pix[sel]
            tri = nd["f"][ti[sel]]
            b = bar[px][:, :, None].astype(float)
            P = (v[tri] * b).sum(1)
            N = (n[tri] * b).sum(1)
            N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            V = e - P
            V /= np.linalg.norm(V, axis=1, keepdims=True)
            if nd["name"] == "_floor":
                q = P[:, [0, 2]]
                pat = (np.sin(q[:, 0] * 1.3) * np.sin(q[:, 1] * 1.3) > 0.2) * 0.05
                alb = np.array([0.42, 0.2, 0.15]) * (1 - pat)[:, None] * np.clip(1.25 - np.linalg.norm(q - [0, -2], axis=1) / 40, 0.4, 1)[:, None]
                rough = np.full(len(P), 0.9)
                metal = np.zeros(len(P))
                emis = 0
            else:
                uv = (nd["uv"][tri] * b).sum(1)
                T = (tg[tri] * b).sum(1)
                T -= N * np.einsum("ij,ij->i", T, N)[:, None]
                T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
                w = np.sign(nd["tan"][tri[:, 0], 3])
                Bt = np.cross(N, T) * w[:, None]
                alb = sample(nd["col"], uv) ** 2.2
                nm = sample(nd["nrm"], uv) * 2 - 1
                N = nm[:, 0:1] * T + nm[:, 1:2] * Bt + nm[:, 2:3] * N
                N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
                mr = sample(nd["mr"], uv)
                rough, metal = mr[:, 1], mr[:, 2]
                emis = nd.get("emissive", 0)
            sp = lproj(P)
            sx = np.clip(sp[:, 0].astype(int), 0, SM - 1)
            sy = np.clip(sp[:, 1].astype(int), 0, SM - 1)
            sh = np.ones(len(P))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    sh -= (sp[:, 2] - 0.06 > szb[np.clip(sy + dy, 0, SM - 1), np.clip(sx + dx, 0, SM - 1)]) / 9
            NL = np.einsum("ij,j->i", N, key)
            skin = nd.get("skin", False)
            if skin:
                wrap = np.clip((NL + 0.35) / 1.35, 0, 1)
                dif = wrap[:, None] * np.array([1.0, 0.85, 0.72]) + (wrap * (1 - np.clip(NL, 0, 1)) * 0.3)[:, None] * np.array([0.5, 0.12, 0.04])
            else:
                dif = np.clip(NL, 0, 1)[:, None] * np.array([1.0, 0.85, 0.72])
            Lc = np.array([2.1, 1.85, 1.6])
            hemi = np.array([0.22, 0.19, 0.2]) + (N[:, 1:2] * 0.5 + 0.5) * np.array([0.12, 0.09, 0.07])
            Hh = key + V
            Hh /= np.linalg.norm(Hh, axis=1, keepdims=True)
            a2 = np.maximum(rough, 0.05) ** 4
            NH = np.clip(np.einsum("ij,ij->i", N, Hh), 0, 1)
            D = a2 / (np.pi * (NH * NH * (a2 - 1) + 1) ** 2)
            F0 = 0.04 * (1 - metal[:, None]) + alb * metal[:, None]
            NV = np.clip(np.einsum("ij,ij->i", N, V), 1e-3, 1)
            Fr = F0 + (1 - F0) * ((1 - NV) ** 5)[:, None]
            spec = Fr * (D * np.clip(NL, 0, 1) / (4 * NV + 1e-3))[:, None] * 0.25
            R = 2 * NV[:, None] * N - V
            envc = env(R)
            envc = envc + (np.array([0.4, 0.3, 0.24]) - envc) * rough[:, None] ** 0.7
            col = alb * (1 - metal[:, None]) * (dif * Lc * sh[:, None] + hemi) + spec * Lc * sh[:, None] + Fr * envc * 0.8
            rimL = np.clip(np.einsum("ij,j->i", N, rimd), 0, 1) * (1 - NV) ** 1.5
            col += (rimL[:, None] * np.array([1.6, 0.8, 0.35])) * (alb * 0.7 + 0.08)
            if emis:
                col = alb * emis
            out[px] = col
        return out

    ids, bar, zb, owner, base = vis(opaque)
    img = shade(ids, bar, owner, base)
    hit = ids >= 0
    if trans:
        tid, tbar, tzb, towner, tbase = vis(trans, zb)
        tcol = shade(tid, tbar, towner, tbase)
        m = tid >= 0
        img[m] = img[m] * 0.72 + tcol[m] * 0.28
        hit |= m
    if bg:
        yy = np.repeat(np.linspace(0, 1, H), W)
        back = (1 - yy)[:, None] * np.array([0.78, 0.5, 0.3]) + yy[:, None] * np.array([0.22, 0.12, 0.08])
        img[~hit] = back[~hit]
    img = img.reshape(H, W, 3)
    img = img * 0.9
    img = (img * (2.51 * img + 0.03)) / (img * (2.43 * img + 0.59) + 0.14)       # ACES-ish
    return (np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
