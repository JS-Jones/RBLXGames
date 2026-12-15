#!/usr/bin/env python3
"""Product icons for game 004 (art-director): 512x512 PNGs in store/products/, named as store/products.json lists.
Built from our own hero meshes (assets/pigeon, assets/turret; rendered offline with meshlib) + PIL compositions.

    python3 games/004-bird-brain-heist/store/make_icons.py [only_name ...]
"""
import importlib.util
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(HERE)
ASSETS = os.path.join(GAME, "assets")
OUT = os.path.join(HERE, "products")
sys.path.insert(0, ASSETS)
import meshlib as M  # noqa: E402


def load_mod(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


PG = load_mod("pigeon_build", os.path.join(ASSETS, "pigeon", "build.py"))
TB = load_mod("turret_build", os.path.join(ASSETS, "turret", "build.py"))

S = 512
INK = (22, 26, 48)
GOLD = (255, 198, 40)
WHITE = (255, 255, 255)
MAGENTA = (236, 64, 196)
FONT = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
for cand in ("/usr/share/fonts/truetype/fredoka/FredokaOne-Regular.ttf", "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf"):
    if os.path.exists(cand):
        FONT = cand
        break


def c01(rgb):
    return np.array(rgb, np.float32) / 255.0


# ---------------- 3D cutouts ----------------
def ell_node(name, c, radii, color, emissive=0.0, R=None):
    p = M.sphere((0, 0, 0), 1.0, 20, 14)
    v = p.v * np.asarray(radii)
    n = p.v / np.asarray(radii)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    if R is not None:
        v, n = v @ R.T, n @ R.T
    v = v + np.asarray(c)
    return dict(name=name, v=v, f=p.f, n=n, tan=np.tile([1.0, 0, 0, 1], (len(v), 1)), uv=np.zeros((len(v), 2)) + 0.5,
                col=np.tile(c01(color), (4, 4, 1)), nrm=np.tile([0.5, 0.5, 1.0], (4, 4, 1)).astype(np.float32),
                mr=np.tile([1.0, 0.6, 0.0], (4, 4, 1)).astype(np.float32), emissive=emissive)


def cutout(nodes, poses, eye, tgt, size, fov, ss=2):
    W = H = size * ss
    raw = M.render(nodes, poses, eye, tgt, W, H, fov, floor=False, bg=False)
    hit = M._coverage(nodes, poses, eye, tgt, W, H, fov)
    rgba = np.dstack([raw[..., :3], (hit * 255).astype(np.uint8)])
    im = Image.fromarray(rgba, "RGBA")
    return im.resize((size, size), Image.LANCZOS)


PIG_NODES = None


def pigeon(tints, extra=(), pose=None, eye=(-9.5, 6.5, -10.5), tgt=(0, 2.6, 0.2), size=420, fov=34):
    """tints: node -> RGB (Body, Head, WingL, WingR, Tail); extra: (node_to_follow, ell_node) list."""
    global PIG_NODES
    if PIG_NODES is None:
        PIG_NODES = PG.load()
    P = pose or PG.pose(wing_roll=20)
    ns = [M.as_render(nd, c01(tints.get(nd["name"], (104, 116, 150)))) for nd in PIG_NODES]
    P = dict(P)
    for follow, nd in extra:
        ns.append(nd)
        P[nd["name"]] = P[follow]
    return cutout(ns, P, eye, tgt, size, fov)


def turret(recolor=None, size=440, eye=(-30, 13, -36), tgt=(0, 6.0, -3), fov=36, ready=True):
    nodes = TB.load()
    ns = []
    for nd in nodes:
        r = M.as_render(nd)
        if recolor:
            r["col"] = recolor(r["col"])
        ns.append(r)
    ns += TB.light_nodes(ready)
    return cutout(ns, TB.pose(28, 10, radar=30), eye, tgt, size, fov)


def chrome(col):
    g = col.mean(axis=2, keepdims=True)
    g = np.clip(0.55 + 1.1 * (g - 0.3), 0.08, 1.0)
    tint = c01((214, 222, 236))
    out = np.clip(g * tint, 0, 1)
    return out.astype(np.float32)


# ---------------- 2D helpers ----------------
def font(px):
    return ImageFont.truetype(FONT, px)


def background(top, bottom, rays=None, ray_alpha=40):
    im = Image.new("RGBA", (S, S))
    a = np.linspace(0, 1, S)[:, None, None]
    grad = np.array(top)[None, None] * (1 - a) + np.array(bottom)[None, None] * a
    im = Image.fromarray(np.dstack([np.repeat(grad, S, 1), np.full((S, S, 1), 255)]).astype(np.uint8), "RGBA")
    if rays:
        lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(lay)
        cx, cy = S / 2, S * 0.45
        for i in range(16):
            a0 = i * 2 * math.pi / 16
            a1 = a0 + math.pi / 16
            d.polygon([(cx, cy), (cx + 900 * math.cos(a0), cy + 900 * math.sin(a0)),
                       (cx + 900 * math.cos(a1), cy + 900 * math.sin(a1))], fill=rays + (ray_alpha,))
        im = Image.alpha_composite(im, lay)
    # soft vignette
    vig = Image.new("L", (S, S), 0)
    ImageDraw.Draw(vig).ellipse([-120, -120, S + 120, S + 120], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(70))
    dark = Image.new("RGBA", (S, S), (10, 12, 30, 255))
    im = Image.composite(im, Image.blend(im, dark, 0.45), vig)
    return im


def shadow_paste(base, im, xy, blur=10, alpha=110, off=(0, 10)):
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.putalpha(im.getchannel("A").point(lambda v: v * alpha // 255))
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    base.alpha_composite(sh, (xy[0] + off[0], xy[1] + off[1]))
    base.alpha_composite(im, xy)


def text(base, s, cx, cy, px, fill=WHITE, stroke=INK, sw=None, rot=0):
    f = font(px)
    sw = sw if sw is not None else max(4, px // 9)
    lay = Image.new("RGBA", (S * 2, S * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    d.text((S, S), s, font=f, fill=fill, stroke_width=sw, stroke_fill=stroke, anchor="mm")
    # drop shadow
    sh = Image.new("RGBA", lay.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((S, S + max(4, px // 14)), s, font=f, fill=INK + (255,), stroke_width=sw, stroke_fill=INK, anchor="mm")
    lay = Image.alpha_composite(sh, lay)
    if rot:
        lay = lay.rotate(rot, resample=Image.BICUBIC)
    base.alpha_composite(lay, (int(cx - S), int(cy - S)))


def frame(base, color):
    """Rounded inner border so every icon reads as one family."""
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    d.rounded_rectangle([10, 10, S - 11, S - 11], radius=56, outline=color + (255,), width=12)
    d.rounded_rectangle([3, 3, S - 4, S - 4], radius=62, outline=INK + (255,), width=6)
    base.alpha_composite(lay)


def crumb(d, cx, cy, r, rng, light=(255, 214, 110), dark=(196, 128, 40)):
    n = rng.randint(6, 9)
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n + rng.uniform(-0.25, 0.25)
        rr = r * rng.uniform(0.7, 1.05)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=dark, outline=INK, width=max(2, int(r / 6)))
    inner = [(cx + (x - cx) * 0.72 - r * 0.12, cy + (y - cy) * 0.72 - r * 0.14) for x, y in pts]
    d.polygon(inner, fill=light)
    d.ellipse([cx - r * 0.45, cy - r * 0.55, cx - r * 0.15, cy - r * 0.3], fill=(255, 240, 190))


def crumb_pile(base, cx, cy, w, h, count, seed=1, scale=1.0):
    rng = random.Random(seed)
    d = ImageDraw.Draw(base)
    pts = []
    for _ in range(count):
        u = rng.uniform(-1, 1)
        top = cy - h * (1 - u * u)
        y = rng.uniform(top, cy)
        pts.append((cx + u * w / 2, y))
    for x, y in sorted(pts, key=lambda p: p[1]):
        crumb(d, x, y, rng.uniform(16, 26) * scale, rng)


def bread_slice(size, rot=0):
    """A cartoon toast slice (our own drawing)."""
    w = size
    im = Image.new("RGBA", (w * 2, w * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ox, oy = w // 2, w // 2
    crust = (196, 120, 48)
    soft = (255, 226, 160)

    def shape(dd, inset, fill, outline=None, width=0):
        r = w * 0.3 - inset
        dd.ellipse([ox + inset, oy + inset, ox + inset + 2 * r, oy + inset + 2 * r], fill=fill, outline=outline, width=width)
        dd.ellipse([ox + w - inset - 2 * r, oy + inset, ox + w - inset, oy + inset + 2 * r], fill=fill, outline=outline, width=width)
        dd.rounded_rectangle([ox + inset + w * 0.04, oy + r * 0.9 + inset, ox + w - inset - w * 0.04, oy + w * 1.05 - inset],
                             radius=int(w * 0.1), fill=fill, outline=outline, width=width)
    shape(d, 0, INK)
    shape(d, w * 0.03, crust)
    shape(d, w * 0.1, soft)
    for _ in range(6):
        x = ox + random.uniform(0.25, 0.75) * w
        y = oy + random.uniform(0.35, 0.85) * w
        d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=(230, 190, 120))
    im = im.crop(im.getbbox())
    return im.rotate(rot, resample=Image.BICUBIC, expand=True)


def sparkle(d, cx, cy, r, color=WHITE):
    d.polygon([(cx, cy - r), (cx + r * 0.25, cy - r * 0.25), (cx + r, cy), (cx + r * 0.25, cy + r * 0.25),
               (cx, cy + r), (cx - r * 0.25, cy + r * 0.25), (cx - r, cy), (cx - r * 0.25, cy - r * 0.25)], fill=color)


# ---------------- icons ----------------
SKY_T, SKY_B = (70, 130, 230), (150, 200, 255)
HAT_C = np.array([0.0, 4.38, -1.47])
R_HAT = M.rot((1, 0, 0), -23)


def icon_vip():
    bg = background((120, 70, 10), (255, 186, 40), rays=(255, 240, 160), ray_alpha=55)
    beret = ell_node("Beret", HAT_C + np.array([0.15, 0.05, 0.05]), (1.25, 0.38, 1.25), GOLD, 0.7, R=R_HAT @ M.rot((0, 0, 1), -12))
    tassel = ell_node("Tassel", HAT_C + np.array([0.1, 0.48, 0.15]), (0.22, 0.22, 0.22), INK)
    badge = ell_node("Badge", HAT_C + np.array([0.0, 0.12, -1.12]), (0.3, 0.3, 0.1), INK, R=M.rot((1, 0, 0), 30))
    bird = pigeon({}, [("Head", beret), ("Head", tassel), ("Head", badge)], size=500, eye=(-9.0, 6.0, -11.0), tgt=(0, 2.9, 0.4), fov=30)
    shadow_paste(bg, bird, (6, -20))
    text(bg, "VIP", 256, 420, 150, fill=GOLD)
    frame(bg, GOLD)
    return bg


def icon_double():
    bg = background((40, 52, 120), (90, 150, 240), rays=(255, 255, 255), ray_alpha=30)
    crumb_pile(bg, 256, 470, 420, 120, 34, seed=4, scale=1.3)
    text(bg, "2x", 256, 215, 260, fill=GOLD, rot=6)
    d = ImageDraw.Draw(bg)
    for x, y, r in ((70, 90, 22), (440, 120, 28), (420, 330, 16), (95, 320, 18)):
        sparkle(d, x, y, r, (255, 246, 200))
    frame(bg, GOLD)
    return bg


def icon_exotic():
    bg = background((40, 20, 80), (230, 110, 60), rays=(255, 210, 140), ray_alpha=40)
    # Peacock (back, left), Robo (back, right), Phoenix (front)
    fan = ell_node("Fan", (0, 4.3, 3.3), (3.0, 2.5, 0.16), (60, 150, 90), 0.3, R=M.rot((1, 0, 0), -15))
    eyes = [ell_node(f"Eye{i}", (x, 3.6 + y, 3.3 - 0.27 * (3.6 + y - 4.3)), (0.42, 0.42, 0.3), (30, 96, 210), 0.5, R=M.rot((1, 0, 0), -15))
            for i, (x, y) in enumerate(((-2.0, 0.8), (-0.9, 1.9), (0.9, 1.9), (2.0, 0.8), (0, 1.0), (-1.1, -0.2), (1.1, -0.2)))]
    crest = [ell_node(f"Cr{i}", (x, 4.9, -1.4), (0.14, 0.14, 0.14), (30, 96, 210)) for i, x in enumerate((-0.3, 0, 0.3))]
    peacock = pigeon({"Body": (30, 96, 210), "Head": (30, 96, 210), "WingL": (40, 140, 120), "WingR": (40, 140, 120),
                      "Tail": (60, 150, 90)}, [("Body", fan)] + [("Body", e) for e in eyes] + [("Head", c) for c in crest],
                     size=300, eye=(-8, 5.5, -11.5), tgt=(0, 3.0, 0.8))
    ant = ell_node("Ant", (0, 5.2, -1.5), (0.08, 0.6, 0.08), (150, 160, 176))
    bulb = ell_node("Bulb", (0, 5.85, -1.5), (0.26, 0.26, 0.26), (120, 255, 170), 1.4)
    robo = pigeon({"Body": (214, 222, 232), "Head": (170, 180, 196), "WingL": (214, 222, 232), "WingR": (214, 222, 232),
                   "Tail": (150, 160, 176)}, [("Head", ant), ("Head", bulb)], size=300, eye=(9, 5.5, -11.5), tgt=(0, 3.0, 0.3))
    flames = [ell_node(f"Fl{i}", (x, 4.95, -1.35 + abs(x) * 0.3), (0.16, 0.6, 0.3), (255, 210, 70), 0.8,
                       R=M.rot((0, 0, 1), -x * 30)) for i, x in enumerate((-0.35, 0, 0.35))]
    tips = [ell_node(f"Tip{s}", (s * 3.5, 2.35, 0.75), (0.6, 0.2, 0.6), (255, 220, 90), 1.2) for s in (-1, 1)]
    plume = [ell_node(f"Pl{i}", (x, 2.1, 3.9), (0.25, 0.12, 0.9), (255, 196, 60), 0.6, R=M.rot((0, 1, 0), x * 25))
             for i, x in enumerate((-0.6, 0, 0.6))]
    phoenix = pigeon({"Body": (255, 128, 30), "Head": (255, 196, 60), "WingL": (255, 150, 40), "WingR": (255, 150, 40),
                      "Tail": (230, 80, 40)}, [("Head", f) for f in flames] + [("WingL", tips[0]), ("WingR", tips[1])]
                     + [("Tail", p) for p in plume], size=380, eye=(-9, 6.0, -11.0), tgt=(0, 2.9, 0.2))
    shadow_paste(bg, peacock, (-30, 40))
    shadow_paste(bg, robo, (240, 40))
    shadow_paste(bg, phoenix, (70, 135))
    text(bg, "EXOTIC", 256, 62, 74, fill=(255, 220, 120))
    frame(bg, (255, 150, 40))
    return bg


def icon_arsenal():
    bg = background((60, 40, 10), (255, 196, 60), rays=(255, 246, 200), ray_alpha=50)
    tur = turret(chrome, size=470)
    shadow_paste(bg, tur, (10, 30))
    d = ImageDraw.Draw(bg)
    rng = random.Random(7)
    pal = [(255, 140, 200), (140, 220, 255), (190, 150, 255), (255, 240, 160), WHITE]
    for _ in range(26):
        sparkle(d, rng.uniform(40, 470), rng.uniform(40, 470), rng.uniform(6, 18), rng.choice(pal))
    # glitter bomb ball
    gb = Image.new("RGBA", (170, 170), (0, 0, 0, 0))
    g = ImageDraw.Draw(gb)
    g.ellipse([8, 8, 162, 162], fill=INK)
    g.ellipse([16, 16, 154, 154], fill=(210, 214, 232))
    g.ellipse([30, 26, 92, 74], fill=WHITE)
    for _ in range(40):
        x, y = rng.uniform(30, 140), rng.uniform(30, 140)
        g.ellipse([x - 4, y - 4, x + 4, y + 4], fill=rng.choice(pal))
    shadow_paste(bg, gb, (330, 300))
    text(bg, "GOLD", 256, 70, 84, fill=GOLD)
    frame(bg, GOLD)
    return bg


def bag(w, h, color=(214, 178, 112), tie=(150, 100, 60)):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    body = [w * 0.5, h * 0.22]
    d.ellipse([w * 0.06, h * 0.25, w * 0.94, h * 0.99], fill=INK)
    d.ellipse([w * 0.09, h * 0.28, w * 0.91, h * 0.96], fill=color)
    d.ellipse([w * 0.18, h * 0.36, w * 0.45, h * 0.6], fill=tuple(min(255, c + 30) for c in color))
    d.polygon([(w * 0.3, h * 0.05), (w * 0.7, h * 0.05), (w * 0.58, h * 0.3), (w * 0.42, h * 0.3)], fill=INK)
    d.polygon([(w * 0.33, h * 0.08), (w * 0.67, h * 0.08), (w * 0.56, h * 0.28), (w * 0.44, h * 0.28)], fill=color)
    d.rounded_rectangle([w * 0.36, h * 0.24, w * 0.64, h * 0.33], radius=8, fill=tie, outline=INK, width=4)
    del body
    return im


def star(d, cx, cy, r, fill):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill)


def icon_crumbs(size_key):
    rng = random.Random(3)
    if size_key == "S":
        bg = background((40, 80, 160), (120, 190, 255))
        b = bag(260, 300)
        crumb_pile(b, 130, 110, 120, 50, 9, seed=2, scale=0.9)
        shadow_paste(bg, b, (126, 120))
        crumb_pile(bg, 256, 445, 300, 30, 10, seed=5)
        text(bg, "+750", 256, 75, 110, fill=GOLD)
    elif size_key == "M":
        bg = background((30, 60, 130), (90, 170, 250), rays=(255, 255, 255), ray_alpha=25)
        b = bag(380, 400, color=(120, 140, 80), tie=(66, 80, 40))
        bd = ImageDraw.Draw(b)
        star(bd, 190, 260, 60, (240, 236, 220))
        crumb_pile(b, 190, 120, 190, 70, 16, seed=9)
        shadow_paste(bg, b, (66, 100))
        crumb_pile(bg, 256, 470, 420, 40, 16, seed=6)
        text(bg, "+3,500", 256, 70, 96, fill=GOLD)
    else:
        bg = background((80, 40, 10), (255, 190, 60), rays=(255, 240, 170), ray_alpha=55)
        tr = Image.new("RGBA", (500, 330), (0, 0, 0, 0))
        d = ImageDraw.Draw(tr)
        olive, oliveD = (96, 112, 60), (66, 80, 40)
        # crumbs heaped in the bed (drawn first, the bed covers their bottoms)
        crumb_pile(tr, 300, 165, 330, 110, 28, seed=11, scale=1.15)
        d.rounded_rectangle([120, 150, 490, 250], radius=14, fill=olive, outline=INK, width=7)       # bed
        for x in (190, 270, 350, 430):
            d.line([(x, 158), (x, 242)], fill=oliveD, width=7)
        star(d, 305, 200, 30, (240, 236, 220))
        d.rounded_rectangle([10, 110, 140, 250], radius=22, fill=olive, outline=INK, width=7)         # cab
        d.rounded_rectangle([30, 126, 112, 182], radius=10, fill=(170, 210, 250), outline=INK, width=6)
        d.rectangle([0, 220, 495, 262], fill=oliveD, outline=INK, width=6)
        for x in (75, 330, 430):
            d.ellipse([x - 44, 222, x + 44, 310], fill=INK)
            d.ellipse([x - 28, 238, x + 28, 294], fill=(70, 80, 96))
            d.ellipse([x - 10, 256, x + 10, 276], fill=(200, 200, 210))
        shadow_paste(bg, tr, (6, 160))
        text(bg, "+12,000", 256, 80, 92, fill=GOLD)
        d2 = ImageDraw.Draw(bg)
        for _ in range(7):
            sparkle(d2, rng.uniform(60, 460), rng.uniform(140, 230), rng.uniform(8, 16), (255, 250, 220))
    frame(bg, GOLD)
    return bg


def icon_breadrain():
    bg = background((40, 60, 140), (110, 180, 255))
    random.seed(21)
    rng = random.Random(5)
    for i, (x, y, s, r) in enumerate(((60, 40, 96, -20), (210, 0, 110, 15), (370, 50, 100, -8), (120, 175, 84, 30),
                                       (330, 190, 90, -30), (455, 150, 72, 12), (20, 230, 70, 10))):
        sl = bread_slice(s, r)
        shadow_paste(bg, sl, (x, y), blur=6, alpha=80, off=(0, 6))
    d = ImageDraw.Draw(bg)
    for _ in range(14):
        x, y = rng.uniform(30, 480), rng.uniform(30, 300)
        d.line([(x, y), (x - 8, y + 26)], fill=(230, 240, 255), width=5)
    bird = pigeon({}, pose=PG.pose(wing_roll=55, tail_pitch=-10), size=290, eye=(-6, 3.5, -12), tgt=(0, 2.9, 0))
    shadow_paste(bg, bird, (20, 222))
    bird2 = pigeon({"Body": (246, 246, 240), "Head": (246, 246, 240), "WingL": (246, 246, 240), "WingR": (246, 246, 240),
                    "Tail": (246, 246, 240)}, pose=PG.pose(wing_roll=55, tail_pitch=-10), size=230, eye=(7, 3.5, -12), tgt=(0, 2.9, 0))
    shadow_paste(bg, bird2, (290, 270))
    text(bg, "x2", 300, 220, 170, fill=GOLD, rot=8)
    frame(bg, GOLD)
    return bg


def icon_rookie():
    bg = background((20, 90, 80), (110, 220, 170), rays=(255, 255, 255), ray_alpha=30)
    cap = ell_node("Cap", HAT_C + np.array([0, -0.05, 0.05]), (1.15, 0.55, 1.2), (122, 82, 52), 0.0, R=R_HAT)
    flaps = [ell_node(f"Flap{s}", HAT_C + np.array([s * 1.0, -0.65, 0.2]), (0.25, 0.5, 0.4), (122, 82, 52)) for s in (-1, 1)]
    gog = [ell_node(f"Gog{s}", HAT_C + np.array([s * 0.42, 0.05, -0.95]), (0.36, 0.36, 0.16), (255, 190, 90), 0.4,
                    R=M.rot((1, 0, 0), -30)) for s in (-1, 1)]
    beak = ell_node("Hook", (0, 3.15, -2.55), (0.42, 0.45, 0.5), (236, 222, 196))
    bird = pigeon({"Body": (34, 168, 96), "Head": (255, 220, 70), "WingL": (50, 110, 230), "WingR": (50, 110, 230),
                   "Tail": (50, 110, 230)}, [("Head", cap), ("Head", beak)] + [("Head", f) for f in flaps] + [("Head", g) for g in gog],
                  size=400, eye=(-9.0, 6.0, -11.0), tgt=(0, 2.9, 0.0))
    shadow_paste(bg, bird, (70, 40))
    crumb_pile(bg, 256, 470, 420, 40, 14, seed=8)
    # STARTER ribbon
    lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    d.polygon([(-20, 330), (S + 20, 300), (S + 20, 410), (-20, 440)], fill=INK)
    d.polygon([(-20, 340), (S + 20, 310), (S + 20, 400), (-20, 430)], fill=MAGENTA)
    bg.alpha_composite(lay)
    text(bg, "STARTER", 256, 370, 84, rot=3)
    frame(bg, MAGENTA)
    return bg


ICONS = {
    "pass_vip.png": icon_vip,
    "pass_double.png": icon_double,
    "pass_exotic.png": icon_exotic,
    "pass_arsenal.png": icon_arsenal,
    "dp_crumbs_s.png": lambda: icon_crumbs("S"),
    "dp_crumbs_m.png": lambda: icon_crumbs("M"),
    "dp_crumbs_l.png": lambda: icon_crumbs("L"),
    "dp_breadrain.png": icon_breadrain,
    "dp_rookie.png": icon_rookie,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    for name, fn in ICONS.items():
        if only and name not in only:
            continue
        im = fn().convert("RGB")
        assert im.size == (S, S)
        im.save(os.path.join(OUT, name))
        print("wrote", name, flush=True)
    # contact sheet at 100 px (readability check)
    names = list(ICONS)
    sheet = Image.new("RGB", (len(names) * 110 + 10, 120), (40, 40, 50))
    for i, n in enumerate(names):
        p = os.path.join(OUT, n)
        if os.path.exists(p):
            sheet.paste(Image.open(p).resize((100, 100), Image.LANCZOS), (10 + i * 110, 10))
    sheet.save(os.path.join(os.environ.get("ICON_SHEET_DIR", OUT), "_sheet_100px.png"))


if __name__ == "__main__":
    main()
