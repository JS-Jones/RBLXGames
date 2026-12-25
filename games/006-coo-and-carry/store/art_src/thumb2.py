import numpy as np, fx, random, math
from PIL import Image, ImageDraw, ImageFilter
OUT = "/home/user/RBLXGames/games/006-coo-and-carry/store"
W, H = 1920, 1080
INK = fx.INK
CREAM = (250, 240, 218); TIMBER = (120, 82, 54); TOAST = (245, 140, 44); NAVY = (40, 52, 96)
rnd = random.Random(2)
# wall: cream plaster with soft noise + timber frame
wall = np.zeros((H, W, 3), np.float32) + np.array(CREAM, np.float32)
noise = np.asarray(Image.effect_noise((W // 4, H // 4), 40).resize((W, H), Image.BICUBIC)).astype(np.float32)
wall *= (0.94 + 0.06 * (noise / 255))[..., None]
bg = Image.fromarray(wall.astype(np.uint8)).convert("RGBA")
d = ImageDraw.Draw(bg)
WX0, WX1, WY0, WY1 = 300, 1240, 150, 930     # window opening
def beam(poly, col=TIMBER):
    d.polygon(poly, fill=col + (255,), outline=INK + (255,), width=6)
# timber frame (behind the window)
beam([(0, 40), (W, 40), (W, 100), (0, 100)])
beam([(0, 1000), (W, 1000), (W, 1080), (0, 1080)])
beam([(130, 100), (190, 100), (190, 1000), (130, 1000)])
beam([(1600, 100), (1660, 100), (1660, 1000), (1600, 1000)])
beam([(1660, 100), (1720, 100), (1900, 1000), (1840, 1000)])
beam([(190, 560), (250, 560), (250, 620), (190, 620)])
# roof eave at the very top
d.rectangle([0, 0, W, 40], fill=(232, 120, 40, 255))
for x in range(0, W, 90):
    d.rounded_rectangle([x, -30, x + 86, 40], radius=20, fill=(246, 150, 52, 255), outline=(200, 96, 30, 255), width=4)
# window interior: dark, warm lamp glow
inter = fx.radial(WX1 - WX0, WY1 - WY0, ((WX1 - WX0) * 0.45, (WY1 - WY0) * 0.45), (92, 88, 140), (34, 40, 78), 1.0)
bg.alpha_composite(inter, (WX0, WY0))
d.rectangle([WX0 - 34, WY0 - 34, WX1 + 34, WY0], fill=TIMBER + (255,), outline=INK + (255,), width=6)
d.rectangle([WX0 - 34, WY0 - 34, WX0, WY1], fill=TIMBER + (255,), outline=INK + (255,), width=6)
d.rectangle([WX1, WY0 - 34, WX1 + 34, WY1], fill=TIMBER + (255,), outline=INK + (255,), width=6)
# open shutters (in perspective, swung out)
def shutter(x_hinge, side):
    w = 230
    xo = x_hinge + side * w
    pts = [(x_hinge, WY0 - 30), (xo, WY0 - 70), (xo, WY1 + 40), (x_hinge, WY1 + 10)]
    d.polygon(pts, fill=TOAST + (255,), outline=INK + (255,), width=7)
    for k in range(1, 4):
        t = k / 4
        xa = x_hinge + side * w * t
        d.line([(xa, WY0 - 30 - 40 * t), (xa, WY1 + 10 + 30 * t)], fill=(200, 100, 30, 255), width=5)
    # Z brace
    d.line([(x_hinge + side * 20, WY0 + 60), (xo - side * 20, WY0 + 30)], fill=(200, 100, 30, 255), width=12)
    d.line([(x_hinge + side * 20, WY1 - 60), (xo - side * 20, WY1 - 50)], fill=(200, 100, 30, 255), width=12)
shutter(WX0 - 34, -1)
shutter(WX1 + 34, 1)

pip = fx.boost(Image.open("cache/t2_pip.png").convert("RGBA"), 1.15, 1.04)
pip = pip.resize((1000, 1000), Image.LANCZOS)
# crop the figure at the sill line
pip = fx.outline(pip, 7)
px, py = 300, WY1 - 900
bg.alpha_composite(pip, (px, py))

# the letter in her hand (over the knitting)
let = Image.new("RGBA", (300, 230), (0, 0, 0, 0)); ld = ImageDraw.Draw(let)
ld.rounded_rectangle([8, 8, 292, 222], radius=14, fill=(255, 250, 236, 255), outline=INK + (255,), width=8)
for k in range(4):
    ld.line([(40, 60 + k * 36), (250 - (60 if k == 3 else 0), 60 + k * 36)], fill=(120, 110, 140, 255), width=9)
ld.ellipse([210, 150, 270, 210], fill=(220, 38, 56, 255), outline=INK + (255,), width=6)
let = let.rotate(14, resample=Image.BICUBIC, expand=True)
bg.alpha_composite(fx.shadow(let, (8, 10), 8, 0.3), (310, 265))

# sill + flower box
d = ImageDraw.Draw(bg)
d.rounded_rectangle([WX0 - 80, WY1 - 10, WX1 + 80, WY1 + 50], radius=10, fill=(150, 100, 62, 255), outline=INK + (255,), width=7)
d.rectangle([WX0 + 40, WY1 + 50, WX1 - 40, WY1 + 150], fill=(118, 80, 50, 255), outline=INK + (255,), width=7)
for i in range(24):
    x = WX0 + 70 + i * ((WX1 - WX0 - 140) / 23); y = WY1 + 46 + rnd.uniform(-6, 6)
    d.ellipse([x - 26, y - 26, x + 26, y + 18], fill=(70, 160, 76, 255), outline=INK + (255,), width=4)
for i in range(12):
    x = WX0 + 90 + i * ((WX1 - WX0 - 180) / 11); y = WY1 + 34 + rnd.uniform(-6, 6)
    col = [(246, 110, 170), (255, 206, 60), (255, 255, 255)][i % 3]
    d.ellipse([x - 17, y - 17, x + 17, y + 17], fill=col + (255,), outline=INK + (255,), width=4)
    d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 196, 40, 255))

pig = fx.boost(Image.open("cache/t2_pig.png").convert("RGBA"), 1.2, 1.05).resize((640, 640), Image.LANCZOS)
pig = fx.outline(pig, 7)
bg.alpha_composite(fx.shadow(pig, (10, 8), 10, 0.3), (900, WY1 - 555))

# gold coins popping
for i, (x, y, r) in enumerate([(1500, 640, 36), (1580, 530, 30), (1460, 520, 26), (1600, 720, 32)]):
    d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 196, 40, 255), outline=INK + (255,), width=6)
    d.ellipse([x - r * 0.55, y - r * 0.55, x + r * 0.55, y + r * 0.55], outline=(224, 150, 20, 255), width=5)
    d.ellipse([x - r * 0.6, y - r * 0.75, x - r * 0.2, y - r * 0.35], fill=(255, 240, 180, 255))

# speech bubble from Pip
bub = Image.new("RGBA", (W, H), (0, 0, 0, 0)); bd = ImageDraw.Draw(bub)
bx0, by0, bx1, by1 = 1000, 120, 1860, 440
bd.polygon([(1090, 380), (1180, 400), (940, 520)], fill=INK + (255,))
bd.rounded_rectangle([bx0 - 8, by0 - 8, bx1 + 8, by1 + 8], radius=110, fill=INK + (255,))
bd.polygon([(1102, 372), (1172, 392), (962, 500)], fill=(255, 255, 255, 255))
bd.rounded_rectangle([bx0 + 4, by0 + 4, bx1 - 4, by1 - 4], radius=100, fill=(255, 255, 255, 255))
bg.alpha_composite(fx.shadow(bub, (12, 16), 12, 0.3))
fx.text(bg, ((bx0 + bx1) // 2, (by0 + by1) // 2 - 6), "...He has not.", 128, fill=INK, stroke=INK, sw=2)
out = bg.convert("RGB"); out.save(OUT + "/thumb_2.png")
out.resize((480, 270), Image.LANCZOS).save("t2_small.png")
