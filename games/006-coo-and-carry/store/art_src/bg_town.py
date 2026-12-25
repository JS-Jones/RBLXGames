import sys, os, time
sys.path.insert(0, "/home/user/RBLXGames/games/006-coo-and-carry/assets/crumbsby")
sys.path.insert(0, "/home/user/RBLXGames/games/006-coo-and-carry/assets")
import town_preview as T, preview
import numpy as np
t = time.time()
nodes = T.town_nodes()
print("nodes", len(nodes), time.time() - t)
shots = {
 "t1a": ((-110, 115, 1010), (10, 10, 830), 960, 540, 60),
 "t1b": ((80, 90, 1000), (-10, 15, 850), 960, 540, 62),
 "t1full": ((95, 90, 1005), (5, 15, 850), 1920, 1080, 62),
 "t3full": ((260, 330, 1240), (20, 0, 840), 1920, 1080, 58),
}
which = sys.argv[1:] or list(shots)
for k in which:
    eye, tgt, W, H, fov = shots[k]
    if k.endswith("_full"): pass
    im = preview.render(nodes, eye, tgt, W, H, fov, shadow_center=T.C + [0, 10, 0], shadow_ext=260, haze=0.0003)
    im.save(f"cache/{k}.png"); print(k, time.time() - t)
