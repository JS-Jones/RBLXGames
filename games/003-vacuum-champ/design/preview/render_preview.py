"""Tiny numpy z-buffer renderer for the SDF preview. python3 render_preview.py crawl.pkl punch.pkl out.png face.pkl"""
import sys, pickle
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from nozzle_sdf import COL

SPEC = {'skin': (0.55, 22), 'gun': (0.7, 40), 'chrome': (0.9, 60), 'copper': (0.8, 40), 'glove': (0.5, 20),
        'bin': (1.0, 80), 'red': (0.6, 30), 'white': (0.4, 30), 'tooth': (1.0, 40)}

def vnormals(v, t):
    n = np.zeros_like(v); fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3): np.add.at(n, t[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

def raster(P, S, W, H, img, zb, blend=None):
    mn = np.floor(P[:, :, :2].min(1)).astype(int); mx = np.ceil(P[:, :, :2].max(1)).astype(int)
    K = int(np.clip((mx - mn).max(), 1, 20)); ok = (P[:, :, 2].min(1) > 0.1) & ((mx - mn).max(1) <= K)
    P, S, mn = P[ok], S[ok], mn[ok]
    a, b, c = P[:, 0], P[:, 1], P[:, 2]
    den = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
    den = np.where(np.abs(den) < 1e-12, 1e-12, den)
    for ox in range(K + 1):
        for oy in range(K + 1):
            px = mn[:, 0] + ox + 0.5; py = mn[:, 1] + oy + 0.5
            w0 = ((b[:, 1] - c[:, 1]) * (px - c[:, 0]) + (c[:, 0] - b[:, 0]) * (py - c[:, 1])) / den
            w1 = ((c[:, 1] - a[:, 1]) * (px - c[:, 0]) + (a[:, 0] - c[:, 0]) * (py - c[:, 1])) / den
            w2 = 1 - w0 - w1
            ins = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4) & (px >= 0) & (px < W) & (py >= 0) & (py < H)
            if not ins.any(): continue
            z = (w0 * a[:, 2] + w1 * b[:, 2] + w2 * c[:, 2])[ins]
            idx = (py.astype(int) * W + px.astype(int))[ins]
            col = (w0[:, None] * S[:, 0] + w1[:, None] * S[:, 1] + w2[:, None] * S[:, 2])[ins]
            o = np.lexsort((z, idx)); idx, z, col = idx[o], z[o], col[o]
            f = np.r_[True, idx[1:] != idx[:-1]]; idx, z, col = idx[f], z[f], col[f]
            bt = z < zb[idx]
            if blend is None:
                zb[idx[bt]] = z[bt]; img.reshape(-1, 3)[idx[bt]] = col[bt]
            else:  # one transparent layer over the opaque image
                blend[0][idx[bt]] = np.minimum(blend[0][idx[bt]], z[bt]); blend[1][idx[bt]] = col[bt]

def render(meshes, eye, tgt, W, H, fov):
    e = np.array(eye, float); f = np.array(tgt, float) - e; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); fl = 0.5 * H / np.tan(np.radians(fov) / 2)
    yy = np.linspace(0, 1, H)[:, None, None]
    img = (1 - yy) * np.array([0.93, 0.62, 0.36]) + yy * np.array([0.30, 0.17, 0.12]); img = img * np.ones((H, W, 3))
    zb = np.full(H * W, np.inf); tz = np.full(H * W, np.inf); tc = np.zeros((H * W, 3))
    key = np.array([0.75, 0.45, 0.5]); key /= np.linalg.norm(key)          # warm low sunset key from the window side
    fill = np.array([-0.6, 0.5, -0.6]); fill /= np.linalg.norm(fill)
    for k, (v, t) in meshes.items():
        n = vnormals(v, t); c = np.array(COL.get(k, (1, 0, 1)))
        d = v - e; zc = d @ f; sx = W / 2 + fl * (d @ r) / zc; sy = H / 2 - fl * (d @ u) / zc
        vd = -d / np.linalg.norm(d, axis=1, keepdims=True)
        diff = np.clip(n @ key, 0, 1)[:, None] * np.array([1.15, 0.82, 0.55]) + np.clip(n @ fill, 0, 1)[:, None] * np.array([0.35, 0.33, 0.38])
        if k == 'skin':  # cheap subsurface: wrap lighting + warm terminator
            w = np.clip((n @ key + 0.35) / 1.35, 0, 1)
            diff = diff * 0.75 + (w * (1 - np.clip(n @ key, 0, 1)))[:, None] * np.array([0.45, 0.12, 0.04])
        hv = key + vd; hv /= np.linalg.norm(hv, axis=1, keepdims=True)
        ks, pw = SPEC.get(k, (0.25, 20))
        spec = ks * np.clip((n * hv).sum(1), 0, 1) ** pw
        rim = np.clip(1 - np.abs((n * vd).sum(1)), 0, 1) ** 3 * np.clip(-(vd @ key) + 0.3, 0, 1)
        amb = 0.22 * np.array([0.85, 0.72, 0.7])
        sh = c * (amb + diff) + spec[:, None] * np.array([1, 0.88, 0.7]) + rim[:, None] * np.array([1, 0.55, 0.25]) * 0.5
        if k == 'led': sh = np.ones_like(sh) * 1.4
        if k == 'chrome': sh = sh + 0.1 * np.clip(n[:, 1:2], 0, 1) * np.array([1, 0.85, 0.7])
        P = np.stack([sx, sy, zc], 1)[t]; S = np.clip(sh, 0, 1.5)[t]
        if k == 'bin': raster(P, S, W, H, img, zb, (tz, tc))
        else: raster(P, S, W, H, img, zb)
    m = tz < zb; flat = img.reshape(-1, 3); flat[m] = flat[m] * 0.6 + tc[m] * 0.4
    return (np.clip(img, 0, 1) ** (1 / 1.1) * 255).astype(np.uint8)

if __name__ == '__main__':
    crawl = pickle.load(open(sys.argv[1], 'rb')); punch = pickle.load(open(sys.argv[2], 'rb')); face = pickle.load(open(sys.argv[4], 'rb'))
    try: fnt = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 22)
    except Exception: fnt = None
    views = [(crawl, (-30, 12, -33), (0, 9.0, -2), 36, 'Crawl, 3/4 front (the reference camera); blue = 5-stud player', (1100, 900)),
             (face, (-5.5, 15.4, -26), (-0.3, 14.9, -12.5), 26, 'Face: our own sculpt + mark over his LEFT brow', (700, 900)),
             (punch, (-44, 15, -12), (0, 15, 3), 44, 'Rear-up punch: gloves on, ~26 studs = 5x player', (1800, 760))]
    ims = []
    for mm, e, t, fov, lab, (W, H) in views:
        im = Image.fromarray(render(mm, e, t, W, H, fov)); d = ImageDraw.Draw(im)
        d.text((16, 14), lab, fill=(255, 255, 255), font=fnt, stroke_width=2, stroke_fill=(40, 20, 10)); ims.append(im)
    canvas = Image.new('RGB', (1800, 1660)); canvas.paste(ims[0], (0, 0)); canvas.paste(ims[1], (1100, 0)); canvas.paste(ims[2], (0, 900))
    canvas.save(sys.argv[3])
