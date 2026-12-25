import numpy as np, fx
from PIL import Image, ImageDraw, ImageFilter, ImageOps
OUT = "/home/user/RBLXGames/games/006-coo-and-carry/store"
W, H = 1920, 1080
bg = ImageOps.mirror(Image.open("cache/t1full.png").convert("RGB")).convert("RGBA")
bg = fx.boost(bg, 1.2, 1.04)
a = np.asarray(bg).astype(np.float32)
yy = np.arange(H)[:, None] * np.ones((1, W))
r, g, b = a[..., 0], a[..., 1], a[..., 2]
sky = ((b > r + 40) & (b > g + 10) & (yy < 300)).astype(np.float32)
sky = np.asarray(Image.fromarray((sky * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32)[..., None] / 255
ga = np.asarray(fx.vgrad(W, H, (38, 116, 228), (160, 214, 255))).astype(np.float32)
a = a * (1 - sky * 0.85) + ga * sky * 0.85
# soften the far flat ground: a pale haze band fading down from the horizon
t = np.clip((yy - 200) / 230, 0, 1)
band = (np.exp(-((yy - 235) / 90) ** 2) * 0.45)[..., None] * (1 - sky)
a = a * (1 - band) + np.array([226, 240, 255, 255.0]) * band
bg = Image.fromarray(a.astype(np.uint8))
# small puffy clouds in the sky (ours, soft)
for i, (x, y, w, h) in enumerate([]):
    bg.alpha_composite(fx.cloud(w, h, seed=i + 4).filter(ImageFilter.GaussianBlur(1)), (x, y))

fx.speedlines(bg, 30, (700, 0, 1900, 800), 145, alpha=105, seed=3, lw=(4, 9), ln=(140, 320))

pig = fx.boost(Image.open("cache/t1_pig.png").convert("RGBA"), 1.25, 1.06).resize((980, 980), Image.LANCZOS)
pig = fx.outline(pig, 8); pig = fx.shadow(pig, (16, 22), 16, 0.35)

hawk = fx.boost(Image.open("cache/t1_hawk.png").convert("RGBA"), 1.2, 1.05).resize((640, 640), Image.LANCZOS)
hawk = fx.outline(hawk, 6); hawk = fx.outline(hawk, 4, (255, 255, 255), 1.0)
bg.alpha_composite(fx.shadow(hawk, (14, 20), 14, 0.3), (1300, 60))

px, py = 300, 150
bg.alpha_composite(pig, (px, py))
# tumbling crates off the top of the tower, toward the hawk
for gd, (x, y, s, rot) in (("Cheese", (1010, 140, 200, 18)), ("Teacups", (1170, 420, 150, -25))):
    c = fx.boost(Image.open(f"cache/crate_{gd}.png").convert("RGBA"), 1.2).resize((s, s), Image.LANCZOS).rotate(rot, resample=Image.BICUBIC, expand=True)
    c = fx.outline(c, 6)
    bg.alpha_composite(fx.shadow(c, (8, 12), 8, 0.3), (x, y))
fx.arcs(bg, (1110, 250), 135, 290, 350, 12, n=2, gap=28)
fx.arcs(bg, (1250, 505), 100, 280, 340, 11, n=2, gap=24)
fx.drop(bg, (440, 690), 26)
fx.drop(bg, (800, 660), 20)

f = fx.font(190)
x0, y0 = 60, 140
layer = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
parts = [("COO ", (255, 246, 222)), ("&", (232, 44, 62)), (" CARRY", (255, 206, 60))]
x = x0
for tx, col in parts:
    for k in range(14, 0, -1):
        d.text((x, y0 + k), tx, font=f, fill=fx.INK, stroke_width=20, stroke_fill=fx.INK, anchor="lm")
    d.text((x, y0), tx, font=f, fill=col, stroke_width=18, stroke_fill=fx.INK, anchor="lm")
    x += d.textlength(tx, font=f)
layer = layer.rotate(4, center=(x0, y0), resample=Image.BICUBIC)
bg.alpha_composite(fx.shadow(layer, (0, 12), 14, 0.35))
out = bg.convert("RGB"); out.save(OUT + "/thumb_1.png")
out.resize((480, 270), Image.LANCZOS).save("t1_small.png")
