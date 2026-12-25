import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
INK = (44, 36, 60)
CREAM = (250, 240, 218)
BLACK = "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf"

def font(sz, path=BLACK): return ImageFont.truetype(path, sz)

def outline(im, px, color=INK, soft=1.2):
    a = im.split()[3]
    big = a.filter(ImageFilter.MaxFilter(px * 2 + 1)) if px <= 12 else _dilate(a, px)
    if soft: big = big.filter(ImageFilter.GaussianBlur(soft))
    o = Image.new("RGBA", im.size, color + (0,)); o.putalpha(big)
    o.alpha_composite(im); return o

def _dilate(a, px):
    arr = np.asarray(a) > 20
    from scipy import ndimage
    yy, xx = np.ogrid[-px:px + 1, -px:px + 1]
    st = xx * xx + yy * yy <= px * px
    return Image.fromarray((ndimage.binary_dilation(arr, st) * 255).astype(np.uint8))

def shadow(im, off=(8, 10), blur=10, alpha=0.35, color=(20, 16, 40)):
    a = im.split()[3].point(lambda v: int(v * alpha))
    s = Image.new("RGBA", im.size, color + (0,)); s.putalpha(a)
    s = s.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0)); out.alpha_composite(s, off); out.alpha_composite(im); return out

def radial(W, H, c, inner, outer, power=1.0):
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt((xx - c[0]) ** 2 + (yy - c[1]) ** 2) / math.hypot(max(c[0], W - c[0]), max(c[1], H - c[1]))
    d = np.clip(d, 0, 1) ** power
    a = np.array(inner)[None, None] * (1 - d[..., None]) + np.array(outer)[None, None] * d[..., None]
    return Image.fromarray(a.astype(np.uint8)).convert("RGBA")

def burst(img, c, n, color, alpha, rot=0):
    W, H = img.size
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
    R = math.hypot(W, H)
    for i in range(n):
        a0 = rot + i * 2 * math.pi / n; a1 = a0 + math.pi / n
        d.polygon([c, (c[0] + R * math.cos(a0), c[1] + R * math.sin(a0)), (c[0] + R * math.cos(a1), c[1] + R * math.sin(a1))], fill=color + (alpha,))
    img.alpha_composite(ov)

def vgrad(W, H, top, bot):
    t = np.linspace(0, 1, H)[:, None, None]
    a = np.array(top)[None, None] * (1 - t) + np.array(bot)[None, None] * t
    return Image.fromarray(np.repeat(a, W, 1).astype(np.uint8)).convert("RGBA")

def cloud(w, h, seed=0, col=(255, 255, 255), shade=(200, 214, 240)):
    """puffy cartoon cloud, flat-ish bottom, soft blue underside"""
    rnd = random.Random(seed)
    S = 2
    im = Image.new("L", (w * S, h * S), 0); d = ImageDraw.Draw(im)
    n = 6
    for i in range(n):
        x = (0.12 + 0.76 * i / (n - 1)) * w * S
        r = (0.16 + 0.14 * math.sin(math.pi * i / (n - 1)) + rnd.uniform(-0.03, 0.04)) * w * S * 0.75
        y = h * S * 0.62 - r * 0.55
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    d.rounded_rectangle([0.06 * w * S, 0.42 * h * S, 0.94 * w * S, 0.8 * h * S], radius=int(0.18 * h * S), fill=255)
    mask = im.resize((w, h), Image.LANCZOS)
    m = np.asarray(mask).astype(np.float32) / 255
    yy = np.linspace(0, 1, h)[:, None]
    t = np.clip((yy - 0.35) / 0.45, 0, 1)[..., None]
    rgb = np.array(col)[None, None] * (1 - t) + np.array(shade)[None, None] * t
    rgb = np.broadcast_to(rgb, (h, w, 3))
    out = np.dstack([rgb, m * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")

def text(img, xy, s, sz, fill=(255, 255, 255), stroke=INK, sw=None, anchor="mm", depth=0, depth_col=None, fnt=None, rot=0):
    f = fnt or font(sz)
    sw = sw if sw is not None else max(2, sz // 9)
    W, H = img.size
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
    dc = depth_col or stroke
    for k in range(depth, 0, -1):
        d.text((xy[0], xy[1] + k), s, font=f, fill=dc, stroke_width=sw, stroke_fill=dc, anchor=anchor)
    d.text(xy, s, font=f, fill=fill, stroke_width=sw, stroke_fill=stroke, anchor=anchor)
    if rot:
        layer = layer.rotate(rot, center=xy, resample=Image.BICUBIC)
    img.alpha_composite(layer)

def boost(im, sat=1.15, con=1.05):
    from PIL import ImageEnhance
    a = im.split()[3] if im.mode == "RGBA" else None
    rgb = ImageEnhance.Color(im.convert("RGB")).enhance(sat)
    rgb = ImageEnhance.Contrast(rgb).enhance(con)
    if a is not None: rgb = rgb.convert("RGBA"); rgb.putalpha(a)
    return rgb

def arcs(img, c, r, a0, a1, w, col=(255, 255, 255), n=1, gap=14):
    d = ImageDraw.Draw(img)
    for i in range(n):
        rr = r + i * gap
        d.arc([c[0] - rr, c[1] - rr, c[0] + rr, c[1] + rr], a0, a1, fill=col + (255,), width=w)

def drop(img, c, s, col=(120, 200, 255)):
    """sweat drop pointing up"""
    d = ImageDraw.Draw(img)
    x, y = c
    d.ellipse([x - s, y - s * 0.2, x + s, y + s * 1.8], fill=INK + (255,))
    d.polygon([(x - s, y + s * 0.7), (x + s, y + s * 0.7), (x, y - s * 1.6)], fill=INK + (255,))
    s2 = s * 0.7
    d.ellipse([x - s2, y + s * 0.05, x + s2, y + s * 0.05 + s2 * 2.3], fill=col + (255,))
    d.polygon([(x - s2, y + s * 0.85), (x + s2, y + s * 0.85), (x, y - s * 1.15)], fill=col + (255,))
    d.ellipse([x - s2 * 0.45, y + s * 0.6, x - s2 * 0.05, y + s * 1.1], fill=(255, 255, 255, 255))

def speedlines(img, n, box, ang, col=(255, 255, 255), alpha=150, seed=1, lw=(4, 10), ln=(80, 260)):
    rnd = random.Random(seed)
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
    ca, sa = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    for _ in range(n):
        x = rnd.uniform(box[0], box[2]); y = rnd.uniform(box[1], box[3]); L = rnd.uniform(*ln); w = rnd.uniform(*lw)
        d.line([(x, y), (x + ca * L, y + sa * L)], fill=col + (alpha,), width=int(w))
    img.alpha_composite(ov)

_puff_cache = {}
def puff(r, top=(255, 255, 255), bot=(170, 192, 236), rim=(140, 162, 214)):
    key = (r, top, bot)
    if key in _puff_cache: return _puff_cache[key]
    S = 2 * r + 4
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = cy = S / 2
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / r
    a = np.clip((1 - d) * r / 1.5, 0, 1)
    t = np.clip((yy - (cy - r)) / (2 * r), 0, 1)
    t = np.clip((t - 0.3) / 0.7, 0, 1) ** 1.0
    rgb = np.array(top)[None, None] * (1 - t[..., None]) + np.array(bot)[None, None] * t[..., None]
    # rim shade toward the lower edge
    rimw = np.clip((d - 0.7) / 0.3, 0, 1) * np.clip((yy - cy + 0.3 * r) / r, 0, 1)
    rgb = rgb * (1 - rimw[..., None] * 0.6) + np.array(rim)[None, None] * rimw[..., None] * 0.6
    im = Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")
    _puff_cache[key] = im
    return im

_sh_cache = {}
def _shadow_puff(r):
    if r in _sh_cache: return _sh_cache[r]
    pad = int(r * 0.25) + 8
    S = 2 * r + 2 * pad
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).ellipse([pad - r * 0.08, pad - r * 0.08, S - pad + r * 0.08, S - pad + r * 0.08], fill=80)
    m = m.filter(ImageFilter.GaussianBlur(max(2, r * 0.15)))
    im = Image.new("RGBA", (S, S), (120, 146, 210, 0)); im.putalpha(m)
    _sh_cache[r] = im
    return im

def puffs(img, items, shade=True):
    """items: (x, y, r); drawn back to front by y"""
    for x, y, r in sorted(items, key=lambda q: q[1]):
        if shade:
            sh = _shadow_puff(int(r))
            img.alpha_composite(sh, (int(x - sh.size[0] / 2), int(y - sh.size[1] / 2 - r * 0.04)))
        p = puff(int(r))
        img.alpha_composite(p, (int(x - p.size[0] / 2), int(y - p.size[1] / 2)))

def cloud2(img, cx, cy, w, h, seed=0, rscale=1.0):
    rnd = random.Random(seed)
    items = []
    n = max(5, int(w / 40))
    for i in range(n):
        t = i / (n - 1)
        x = cx - w / 2 + w * t + rnd.uniform(-10, 10)
        bump = math.sin(math.pi * t)
        r = (h * 0.35 + h * 0.4 * bump * rnd.uniform(0.7, 1.1)) * rscale
        y = cy + h * 0.25 - r * 0.6
        items.append((x, y, r))
    for i in range(n):
        x = cx - w / 2 + w * (i + 0.5) / n
        items.append((x, cy + h * 0.2, h * 0.3 * rscale))
    puffs(img, items)

def cloud3(w, h, seed=0, top=(255, 255, 255), bot=(176, 190, 236), lobes=None):
    """one soft cartoon cloud: union-of-lobes silhouette, shaded from a blurred mask (lit from above)"""
    from scipy import ndimage
    rnd = random.Random(seed)
    S = 2
    m = Image.new("L", (w * S, h * S), 0); d = ImageDraw.Draw(m)
    n = lobes or max(4, int(w / max(h, 1) * 2.2))
    base = h * S * 0.78
    for i in range(n):
        t = (i + 0.5) / n
        bump = math.sin(math.pi * t) ** 0.7
        r = h * S * (0.2 + 0.28 * bump) * rnd.uniform(0.85, 1.15)
        x = w * S * (0.08 + 0.84 * t) + rnd.uniform(-0.03, 0.03) * w * S
        y = base - r * rnd.uniform(0.7, 1.0)
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    d.rounded_rectangle([w * S * 0.05, base - h * S * 0.28, w * S * 0.95, base], radius=int(h * S * 0.14), fill=255)
    mask = np.asarray(m.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    B = ndimage.gaussian_filter(mask, max(2, h * 0.07))
    gy = np.zeros_like(B); gy[1:-1] = B[2:] - B[:-2]
    gx = np.zeros_like(B); gx[:, 1:-1] = B[:, 2:] - B[:, :-2]
    lit = np.clip(0.55 + gy * h * 0.9 + gx * h * 0.25, 0, 1)
    yy = np.linspace(0, 1, h)[:, None]
    shade = np.clip(0.75 * lit + 0.25 * (1 - yy) + 0.0, 0, 1)
    shade = np.clip((shade - 0.22) / 0.45, 0, 1) ** 0.8
    rgb = np.array(bot)[None, None] * (1 - shade[..., None]) + np.array(top)[None, None] * shade[..., None]
    return Image.fromarray(np.dstack([rgb, mask * 255]).astype(np.uint8), "RGBA")
