import os, sys, pickle, numpy as np, rr, kit, nodes as N
from PIL import Image
FD = os.path.join(N.A, "folk")
F = N.mod(os.path.join(FD, "build.py"), "folk006")
P = F.MAKERS["GrannyPip"]()
pn = pickle.load(open(os.path.join(FD, "out", "nodes", "GrannyPip.pkl"), "rb"))
pup = pickle.load(open(os.path.join(FD, "out", "nodes", "Pupils.pkl"), "rb"))
for ln in F.lid_nodes(): F.LIDS[ln["name"]] = ln
F.POSES["StoreRead"] = dict(lean=-3, head=(-4, -6, 4), armL=None, armR=(-0.15, 0.75, -0.9), face="Flat")

def baked(lst, Pz):
    out = []
    for nd in lst:
        R, t = Pz.get(nd["name"], (np.eye(3), np.zeros(3)))
        out.append(kit.moved(nd, t, R))
    return out

def scene(pig_x=-3.3, pig_z=-1.0, yaw=60, eye=(-1.5, 3.2, -13), tgt=(-1.2, 2.3, 0), W=600, H=500, fov=34, ss=1, wing=-55, head=0):
    body = (rr.roty(yaw), np.array([pig_x, -0.15, pig_z]))
    lst, Pz = rr.postie(["Fish", "Teacups"], [0, 6], [0, 20], wing=wing, head=head, body=body)
    pig = baked(lst, Pz)
    # person_tile renders sky; swap in magenta, then key
    im = rr.with_mag(lambda: F.person_tile(P, list(pn) + pig, pup, "StoreRead", eye, tgt, W * ss, H * ss, label=" ", fov=fov))
    return rr.key(im, ss)

if __name__ == "__main__":
    tiles = []
    for yaw in (60, -60):
        im = scene(yaw=yaw)
        bg = Image.new("RGBA", im.size, (90, 60, 150, 255)); bg.alpha_composite(im); tiles.append(bg)
    c = Image.new("RGB", (1200, 500)); [c.paste(t, (i * 600, 0)) for i, t in enumerate(tiles)]; c.save("t_pip.png")
