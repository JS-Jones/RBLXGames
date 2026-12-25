import rr, numpy as np, pip
from PIL import Image
ss = 2
pip.F.POSES["StoreRead"] = dict(lean=-2, head=(-3, 0, 5), armL=None, armR=(0.75, 0.55, -0.45), face="Flat")
im = rr.with_mag(lambda: pip.F.person_tile(pip.P, list(pip.pn), pip.pup, "StoreRead", (0.8, 3.0, -12.5), (0.2, 2.6, 0), 900 * ss, 900 * ss, label=" ", fov=34))
rr.key(im, ss).save("cache/t2_pip.png")
body = (rr.roty(-55), np.zeros(3))
lst, P = rr.postie(["Fish", "Teacups"], [0, 6], [0, 20], wing=-20, wyaw=80, head=-12, body=body)
rr.shot(lst, (0, 4.5, -12), (0, 3.6, 0), 700, 700, 40, P, ss=ss, scale=0.6).save("cache/t2_pig.png")
