import rr, numpy as np
ss = 2
# hero: facing right, wings up, reaching for the crate, tower wobbling
body = (rr.roty(42) @ rr.rotz(-8), np.zeros(3))
body = (body[0] @ rr.rotx(10), body[1])
lst, P = rr.postie(["Crusts", "Fish", "Cheese", "Teacups"], [0, -6, -8, -10], [0, 15, -10, 20], wing=60, head=-5, body=body)
rr.shot(lst, (0, 5, -14), (0, 4.6, 0), 900, 900, 45, P, ss=ss, scale=0.6).save("cache/t3_a.png")
# rival: facing left, lunging (nose down), wings swept back
body = (rr.roty(-45) @ rr.rotx(-25) @ rr.rotz(6), np.zeros(3))
lst, P = rr.postie(["Seeds", "Teacups"], [0, 8], [0, -15], wing=35, wyaw=45, head=15, body=body)
rr.shot(lst, (0, 5, -13), (0, 4.0, 0), 900, 900, 45, P, ss=ss, scale=0.6).save("cache/t3_b.png")
g = rr.N.gear()
rr.shot([dict(g["CrateCheese"], name="K")], (-2, 2.2, -5), (0, 0, 0), 400, 400, 38, {"K": (rr.rotx(25) @ rr.rotz(-30) @ rr.roty(40), np.zeros(3))}, ss=ss).save("cache/t3_crate.png")
