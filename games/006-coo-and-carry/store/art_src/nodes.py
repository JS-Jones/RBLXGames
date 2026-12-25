"""Build and cache character nodes for store art (no exports, no src writes)."""
import importlib.util, os, pickle, sys, time
import numpy as np
A = "/home/user/RBLXGames/games/006-coo-and-carry/assets"
sys.path.insert(0, A); sys.path.insert(0, os.path.join(A, "wb"))
import kit
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cache"); os.makedirs(CACHE, exist_ok=True)

def mod(path, name):
    spec = importlib.util.spec_from_file_location(name, path); m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m); return m

def cached(name, fn):
    p = os.path.join(CACHE, name + ".pkl")
    if os.path.exists(p): return pickle.load(open(p, "rb"))
    t = time.time(); v = fn(); pickle.dump(v, open(p, "wb")); print(name, "built", round(time.time() - t, 1), "s"); return v

def gear():
    def b():
        g = mod(os.path.join(A, "gear", "build.py"), "gear006")
        out = {}
        cs = g.cap_shape(); out["Cap"] = kit.node("Cap", cs, (-1.1, -0.2, -1.6), (1.1, 1.0, 1.15), 0.025, 1400, 256, smooth=3, paint=g.cap_paint(cs))
        ss = g.satchel_shape(); out["Satchel"] = kit.node("Satchel", ss, (-1.6, 1.2, -2.3), (1.6, 4.0, 1.6), 0.03, 1400, 256, smooth=3, paint=g.satchel_paint(ss))
        for good in g.GOODS:
            s = g.crate_shape(g.GOODS[good][0])
            out["Crate" + good] = kit.node("Crate" + good, s, (-0.9, -0.7, -0.9), (0.9, 0.7, 0.9), 0.02, 300, 512, smooth=1, paint=g.crate_paint(s, good), padding=12)
        return out
    return cached("gear", b)

def pigeon():
    d = os.path.join(A, "wb", "cache", "pigeon")
    return {n: pickle.load(open(os.path.join(d, n + ".pkl"), "rb")) for n in ("Body", "Head", "WingL", "WingR", "Tail")}

PIG_PIV = {"Head": np.array([0.0, 2.75, -1.1]), "WingL": np.array([-1.0, 2.3, -0.5]), "WingR": np.array([1.0, 2.3, -0.5]), "Tail": np.array([0.0, 2.1, 1.75])}

def hawk():
    def b():
        h = mod(os.path.join(A, "hawk", "build.py"), "hawk006")
        V = h.V
        nodes = {}
        nodes["Body"] = kit.node("Body", h.body_shape(), (-2.2, -0.1, -3.0), (2.2, 4.3, 3.4), 0.04, 2700, 512, smooth=5)
        hs = h.head_shape(); H = h.H
        nodes["Head"] = kit.node("Head", hs, H + V(-1.8, -1.9, -2.6), H + V(1.8, 1.7, 2.0), 0.03, 3100, 512, smooth=4, paint=h.head_paint(hs))
        nodes["WingL"] = kit.node("WingL", h.wing_shape(-1), (-8.4, 2.4, -1.5), (-1.0, 3.7, 2.2), 0.035, 1500, 512, smooth=3)
        nodes["WingR"] = kit.node("WingR", h.wing_shape(1), (1.0, 2.4, -1.5), (8.4, 3.7, 2.2), 0.035, 1500, 512, smooth=3)
        nodes["Tail"] = kit.node("Tail", h.tail_shape(), (-2.0, 1.8, 2.0), (2.0, 3.0, 6.7), 0.035, 900, 256, smooth=3)
        lo, hi = nodes["Body"]["v"].min(0), nodes["Body"]["v"].max(0)
        shift = np.array([0, 2.2, 0]) - (lo + hi) / 2; shift[0] = 0
        for nd in nodes.values(): nd["v"] = nd["v"] + shift
        return nodes
    return cached("hawk", b)

if __name__ == "__main__":
    gear(); hawk(); print(list(pigeon()))
