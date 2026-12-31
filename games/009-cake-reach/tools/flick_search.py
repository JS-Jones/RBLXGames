#!/usr/bin/env python3
"""Search the spear-and-flick trick shot in the mirror: after spearing and lifting the cake, the hand swings fast to an
end point and lets go. Prints the best end points and how close the cake flew to the mouth.
Usage: python3 games/009-cake-reach/tools/flick_search.py [--n 60]"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from experiments import Hand, V, grab_fork, tip_go  # noqa: E402
from mirror import Mirror  # noqa: E402


def flick(s, lift, end, speed, release_early, rng=None):
    h = Hand(s, rng is not None, rng)
    if not grab_fork(h, 3.5):
        return 99, "no grab"
    z0 = s.hand_pos()[2]
    h.go(V(6.0, 5.8, z0), 6, 4)
    h.go(V(6.0, 5.8, s.cake_pos()[2]), 3, 4)
    tip_go(h, lambda: s.cake_pos() + V(1.6, 0.5, 0), 3, 4)
    tip_go(h, lambda: s.cake_pos() + V(-0.5, 0.1, 0), 14, 1.0)
    if not s.spear_on:
        return 99, "no spear"
    tip_go(h, lambda: s.cake_pos() + V(lift[0], lift[1], 0), 2, 3)
    if not s.spear_on:
        return 99, "fell"
    t0 = s.t
    start = s.target.copy()
    dist = float(np.linalg.norm(end - start))
    tr = 0.0
    best = 99.0
    released = False
    while s.t - t0 < 3:
        tr = min(dist, tr + speed * 4 * s.dt)
        s.set_target(start + (end - start) * tr / dist)
        s.step(4)
        if not released and tr >= dist * release_early:
            s.release()
            released = True
        best = min(best, float(np.linalg.norm(s.cake_pos() - s.mouth())))
        if s.state != "play":
            break
    return best, s.state


def main():
    n = int(sys.argv[sys.argv.index("--n") + 1]) if "--n" in sys.argv else 60
    rng = np.random.default_rng(3)
    res = []
    for _ in range(n):
        lift = (float(rng.uniform(-0.5, 2.0)), float(rng.uniform(1.0, 4.0)))
        end = V(rng.uniform(5.5, 9.2), rng.uniform(4.5, 9.0), 0.4)
        speed = float(rng.uniform(15, 45))
        rel = float(rng.uniform(0.5, 1.0))
        s = Mirror()
        s.run(1.0)
        best, state = flick(s, lift, end, speed, rel)
        res.append((best, state, lift, list(np.round(end, 2)), round(speed, 1), round(rel, 2)))
    res.sort(key=lambda r: r[0])
    for r in res[:6]:
        print(r)


if __name__ == "__main__":
    main()
