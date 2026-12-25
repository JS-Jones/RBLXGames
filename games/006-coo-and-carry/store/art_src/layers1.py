import rr, numpy as np, sys
from PIL import Image
ss = 2
goods = ["Crusts", "Teacups", "Cheese", "Fish", "Seeds", "Crusts"]
tilts = [0, 2, -3, 3, -4, 4]
tx = [50, 12, 12, 12, 12, 12]
yaws = [0, 10, -12, 15, -5, 20]
body = rr.M.about(rr.rotx(-38) @ rr.rotz(10), (0, 3, 0))
lst, P = rr.postie(goods, tilts, yaws, wing=40, head=20, body=body, tiltx=tx, wyaw=30)
rr.shot(lst, (-10, 4, -6), (0, 5, 1), 1000, 1000, 55, P, ss=ss, scale=0.6).save("cache/t1_pig.png")
body = rr.M.about(rr.rotx(-20) @ rr.rotz(30), (0, 2.5, 0))
lst, P = rr.bird("hawk", wing=28, yaw=35, head=-6, body=body)
rr.shot(lst, (-5, 2.5, -14), (0, 2.8, 0), 700, 700, 46, P, ss=ss, scale=0.55).save("cache/t1_hawk.png")
g = rr.N.gear()
for i, (gd, R) in enumerate([("Cheese", rr.rotx(30) @ rr.rotz(25) @ rr.roty(35)), ("Fish", rr.rotx(-20) @ rr.rotz(-35) @ rr.roty(20)), ("Teacups", rr.rotx(15) @ rr.rotz(50) @ rr.roty(-30))]):
    nm = "K"
    rr.shot([dict(g["Crate" + gd], name=nm)], (-2, 2.5, -5), (0, 0, 0), 300, 300, 38, {nm: (R, np.zeros(3))}, ss=ss).save(f"cache/crate_{gd}.png")
