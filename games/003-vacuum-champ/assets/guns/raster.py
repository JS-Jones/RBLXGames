"""(Copied from assets/boss/raster.py.) Vectorised triangle rasteriser: a visibility buffer (triangle id + barycentrics + depth) for numpy.

rasterize(P, W, H) with P = (m, 3, 3) screen-space triangles (x, y in pixels, z = depth; smaller is nearer).
Returns ids (H*W,) int (-1 = empty), b (H*W, 3) barycentrics, z (H*W,).
"""
import numpy as np


def _emit(px, py, a, b, c, den, tid, W, H):
    w0 = ((b[:, 1] - c[:, 1]) * (px - c[:, 0]) + (c[:, 0] - b[:, 0]) * (py - c[:, 1])) / den
    w1 = ((c[:, 1] - a[:, 1]) * (px - c[:, 0]) + (a[:, 0] - c[:, 0]) * (py - c[:, 1])) / den
    w2 = 1 - w0 - w1
    eps = -1e-5
    ins = (w0 >= eps) & (w1 >= eps) & (w2 >= eps) & (px >= 0) & (px < W) & (py >= 0) & (py < H)
    return ins, w0, w1, w2


def rasterize(P, W, H, zbuf=None):
    P = np.asarray(P, np.float64)
    ids = np.full(W * H, -1, np.int64)
    bar = np.zeros((W * H, 3), np.float32)
    zb = np.full(W * H, np.inf) if zbuf is None else zbuf.copy()
    if not len(P):
        return ids, bar, zb
    a, b, c = P[:, 0], P[:, 1], P[:, 2]
    den = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
    ok = (np.abs(den) > 1e-12) & np.isfinite(P).all((1, 2))
    mn = np.floor(P[:, :, :2].min(1)).astype(np.int64)
    mx = np.floor(P[:, :, :2].max(1)).astype(np.int64)
    mn = np.maximum(mn, 0)
    mx = np.minimum(mx, [W - 1, H - 1])
    ok &= (mx >= mn).all(1)
    size = (mx - mn).max(1) + 1
    tid_all = np.arange(len(P))
    cand_idx, cand_z, cand_t, cand_w = [], [], [], []

    def collect(sel, px, py):
        ins, w0, w1, w2 = _emit(px, py, a[sel], b[sel], c[sel], den[sel], sel, W, H)
        if not ins.any():
            return
        z = w0 * a[sel, 2] + w1 * b[sel, 2] + w2 * c[sel, 2]
        cand_idx.append((py.astype(np.int64) * W + px.astype(np.int64))[ins])
        cand_z.append(z[ins])
        cand_t.append(sel[ins])
        cand_w.append(np.stack([w0, w1, w2], 1)[ins])

    small = ok & (size <= 24)
    for K in (2, 4, 8, 16, 24):
        sel = tid_all[small & (size <= K) & (size > K // 2 if K > 2 else True)]
        if not len(sel):
            continue
        for ox in range(K):
            for oy in range(K):
                collect(sel, mn[sel, 0] + ox + 0.5, mn[sel, 1] + oy + 0.5)
    for t in tid_all[ok & (size > 24)]:
        xs = np.arange(mn[t, 0], mx[t, 0] + 1) + 0.5
        ys = np.arange(mn[t, 1], mx[t, 1] + 1) + 0.5
        X, Y = np.meshgrid(xs, ys)
        X, Y = X.ravel(), Y.ravel()
        sel = np.full(len(X), t)
        collect(sel, X, Y)
    if not cand_idx:
        return ids, bar, zb
    idx = np.concatenate(cand_idx)
    z = np.concatenate(cand_z)
    tt = np.concatenate(cand_t)
    ww = np.concatenate(cand_w)
    o = np.lexsort((z, idx))
    idx, z, tt, ww = idx[o], z[o], tt[o], ww[o]
    first = np.r_[True, idx[1:] != idx[:-1]]
    idx, z, tt, ww = idx[first], z[first], tt[first], ww[first]
    win = z < zb[idx]
    idx, z, tt, ww = idx[win], z[win], tt[win], ww[win]
    zb[idx] = z
    ids[idx] = tt
    bar[idx] = ww
    return ids, bar, zb
