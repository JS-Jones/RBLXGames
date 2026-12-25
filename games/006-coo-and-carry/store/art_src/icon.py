import numpy as np, rr, fx, os, sys
from PIL import Image, ImageDraw, ImageFilter
OUT = "/home/user/RBLXGames/games/006-coo-and-carry/store"; os.makedirs(OUT, exist_ok=True)
S = 1024
fast = "--fast" in sys.argv
ss = 1 if fast else 2

def layer_pigeon():
    goods = ["Fish", "Crusts", "Teacups", "Cheese", "Fish", "Seeds", "Teacups", "Crusts", "Cheese"]
    tilts = [0, 3, 4, 5, 6, 7, 8, 10, 12]
    yaws = [0, 12, -8, 18, 0, -14, 10, 24, -5]
    lst, P = rr.postie(goods, tilts, yaws, wing=75, head=-6)
    return rr.shot(lst, (-2.6, 3.5, -6.0), (-0.9, 5.6, 0), S, S, 68, P, ss=ss, scale=0.6)

def layer_hawk(W=560):
    body = rr.M.about(rr.rotx(-24) @ rr.rotz(30), (0, 2.5, 0))
    lst, P = rr.bird("hawk", wing=30, yaw=35, head=-6, body=body)
    return rr.shot(lst, (-5, 2.5, -14), (0, 2.8, 0), W, W, 44, P, ss=ss, scale=0.55)

def cache(name, fn):
    p = f"cache/{name}{'_fast' if fast else ''}.png"
    if os.path.exists(p) and "--rerender" not in sys.argv: return Image.open(p).convert("RGBA")
    im = fn(); im.save(p); return im

pig = cache("icon_pig", layer_pigeon)
hawk = cache("icon_hawk", layer_hawk)
k = S / pig.size[0]
if pig.size[0] != S: pig = pig.resize((S, S), Image.LANCZOS)
if hawk.size[0] != 560: hawk = hawk.resize((560, 560), Image.LANCZOS)

bg = fx.radial(S, S, (560, 520), (255, 226, 90), (240, 84, 30), 0.85)
fx.burst(bg, (560, 520), 18, (255, 236, 150), 70, rot=0.1)
# vignette
vg = fx.radial(S, S, (512, 512), (0, 0, 0), (90, 20, 0), 1.8); vg.putalpha(0)
bg.alpha_composite(vg)

pig = fx.boost(pig, 1.25, 1.06)
hawk = fx.boost(hawk, 1.2, 1.05)
hk = fx.outline(hawk, 7, fx.INK)
hk = fx.outline(hk, 5, (255, 255, 255), soft=1.0)
bg.alpha_composite(hk, (500, -40))
# speed streaks behind the hawk
fx.speedlines(bg, 0, (0, 0, 1, 1), 0)
pg = fx.outline(pig, 9, fx.INK)
pg = fx.shadow(pg, (10, 14), 12, 0.35)
bg.alpha_composite(pg, (85, 10))
# wobble arcs by the top of the tower + sweat drops
d = ImageDraw.Draw(bg)
fx.arcs(bg, (620, 150), 120, 190, 250, 15, n=2, gap=30)
fx.drop(bg, (110, 560), 26)
fx.drop(bg, (750, 560), 22)
bg.convert("RGB").save(OUT + "/icon_1024.png") if False else None
icon = bg.convert("RGB").resize((512, 512), Image.LANCZOS)
icon.save(OUT + "/icon.png")
icon.resize((64, 64), Image.LANCZOS).resize((256, 256), Image.NEAREST).save("icon64.png")
