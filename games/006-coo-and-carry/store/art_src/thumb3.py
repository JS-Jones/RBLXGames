import numpy as np, fx, random, math
from PIL import Image, ImageDraw, ImageFilter
OUT = "/home/user/RBLXGames/games/006-coo-and-carry/store"
W, H = 1920, 1080
rnd = random.Random(7)
town = Image.open("cache/t3full.png").convert("RGBA")
town = fx.boost(town, 1.3, 1.08)
# crop/zoom so the town fills the gap
tw = town.crop((300, 150, 1700, 937)).resize((W, H), Image.LANCZOS)
bg = fx.vgrad(W, H, (36, 110, 225), (150, 205, 255))
# the world far below: the whole town render, hazed toward sky blue for depth
tw = Image.open("cache/t3full.png").convert("RGBA")
tw = fx.boost(tw, 1.35, 1.08).crop((160, 120, 1760, 1020)).resize((W, int(W * 900 / 1600)), Image.LANCZOS).crop((0, 0, W, H))
haze = Image.new("RGBA", (W, H), (200, 225, 255, 45)); tw.alpha_composite(haze)
bg.alpha_composite(tw, (0, 250))
# horizon cloud bank hides the edge of the world, sky above
for i, x in enumerate(range(-200, W + 200, 260)):
    c = fx.cloud3(520, 190, seed=10 + i, bot=(196, 208, 244))
    bg.alpha_composite(c, (x, 150 + (i % 2) * 40))
# big soft clouds between us and the towns (the middle stays open)
for (x, y, w, h, sd) in ((-160, 380, 760, 260, 1), (1380, 340, 720, 250, 2), (-260, 760, 1100, 380, 3), (1100, 780, 1100, 380, 4), (500, 930, 900, 300, 5), (1560, 560, 520, 220, 6)):
    bg.alpha_composite(fx.cloud3(w, h, seed=sd, bot=(186, 200, 242)), (x, y))



a = fx.boost(Image.open("cache/t3_a.png").convert("RGBA"), 1.25, 1.06).resize((860, 860), Image.LANCZOS)
b = fx.boost(Image.open("cache/t3_b.png").convert("RGBA"), 1.25, 1.06).resize((860, 860), Image.LANCZOS)
a = fx.shadow(fx.outline(a, 8), (14, 20), 14, 0.3)
b = fx.shadow(fx.outline(b, 8), (14, 20), 14, 0.3)
bg.alpha_composite(a, (300, 120))
bg.alpha_composite(b, (900, 40))
# the falling crate, glowing, between them
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(glow)
CX, CY = 940, 470
gd.ellipse([CX - 190, CY - 190, CX + 190, CY + 190], fill=(255, 236, 140, 200))
glow = glow.filter(ImageFilter.GaussianBlur(50)); bg.alpha_composite(glow)
fx.burst(bg, (CX, CY), 0, (255, 255, 255), 0)
cr = fx.boost(Image.open("cache/t3_crate.png").convert("RGBA"), 1.25).resize((300, 300), Image.LANCZOS).rotate(-12, resample=Image.BICUBIC, expand=True)
cr = fx.outline(cr, 7); cr = fx.outline(cr, 5, (255, 255, 255), 1.0)
bg.alpha_composite(cr, (CX - cr.size[0] // 2, CY - cr.size[1] // 2))
fx.arcs(bg, (CX, CY), 200, 200, 250, 12, n=2, gap=30)
fx.arcs(bg, (CX, CY), 190, 280, 330, 12, n=2, gap=30)
# white snatch glint by the rival's beak
d = ImageDraw.Draw(bg)
def star(c, r, col=(255, 255, 255)):
    pts = []
    for k in range(8):
        rr_ = r if k % 2 == 0 else r * 0.3
        ang = k * math.pi / 4
        pts.append((c[0] + rr_ * math.cos(ang), c[1] + rr_ * math.sin(ang)))
    d.polygon(pts, fill=col + (255,), outline=fx.INK + (255,))
star((1090, 380), 48)
star((690, 260), 36)
for (fx_, fy_, ang) in ((760, 260, 30), (1040, 220, -40), (1000, 760, 60), (300, 520, -20)):
    f = Image.new('RGBA', (90, 40), (0, 0, 0, 0)); fd = ImageDraw.Draw(f)
    fd.ellipse([4, 4, 86, 36], fill=(196, 200, 216, 255), outline=fx.INK + (255,), width=5); fd.line([(10, 20), (80, 20)], fill=(150, 150, 175, 255), width=3)
    f = f.rotate(ang, expand=True, resample=Image.BICUBIC); bg.alpha_composite(f, (fx_, fy_))
fx.text(bg, (50, 120), "SNATCH IT!", 160, fill=(255, 206, 60), stroke=fx.INK, sw=18, depth=12, anchor="lm", rot=4)
out = bg.convert("RGB"); out.save(OUT + "/thumb_3.png")
out.resize((480, 270), Image.LANCZOS).save("t3_small.png")
