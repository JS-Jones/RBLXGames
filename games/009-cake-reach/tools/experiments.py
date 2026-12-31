#!/usr/bin/env python3
"""The big physics questions for Cake Too Far, asked of the offline MuJoCo mirror (tools/mirror.py).

Usage: python3 games/009-cake-reach/tools/experiments.py [settle|holds|wins|trolley|smash|all] [--n N]
Every question runs at nominal and with friction, mass and hand force each scaled by 0.75..1.25.
Scripted hands are ports of src/shared/Sim/Proofs.luau; "human" runs add aim error (sigma 0.25 studs per
waypoint), speed changes (x0.7..1.5) and short hesitations.
"""
from __future__ import annotations

import math
import sys

import numpy as np

sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parent))
from mirror import Mirror  # noqa: E402

V = lambda x, y, z: np.array([x, y, z], dtype=float)  # noqa: E731


class Hand:
    """A scripted player: waypoints with optional human error."""

    def __init__(self, s: Mirror, human=False, rng=None):
        self.s, self.human = s, human
        self.rng = rng or np.random.default_rng(0)

    def go(self, p, speed=12.0, timeout=6.0):
        p = np.array(p, dtype=float)
        if self.human:
            p = p + self.rng.normal(0, 0.25, 3)
            speed *= self.rng.uniform(0.7, 1.5)
            if self.rng.random() < 0.2:
                self.s.run(self.rng.uniform(0.1, 0.5))
        return self.s.move_to(p, speed, timeout)


def eat(h: Hand) -> bool:
    s = h.s
    hp = s.hand_pos()
    s.move_to(V(min(hp[0], 6.5), 6.2, hp[2]), 8, 3)  # lift clear of everything first
    c = s.cake_pos()
    h.go(c + V(0.4, 1.4, 0), 8, 5)
    c = s.cake_pos()
    s.move_to(c + V(0.3, 0.35, 0), 3, 3)
    if not s.grab():
        return False
    h.go(c + V(1.5, 1.5, 0), 5, 4)
    s.move_to(s.mouth() + V(-0.6, 0, 0), 5, 6)
    return s.wait_until(lambda: s.state == "won", 3)


def rug_edge(s: Mirror):
    # the farthest point of the rug the hand can reach (its near edge until that has passed the reach)
    # (on the camera-side strip beside the trolley, so the trolley can ride past the hand)
    edge = s.pos("Rug") + s.R("Rug") @ V(10.8 / 2 - 0.4, 0.1, 1.75)
    far = s.ik.clamp(V(-20, 0.3, edge[2]))
    return V(max(far[0] + 0.3, -20) if edge[0] > far[0] + 0.3 else edge[0], 0.2, edge[2])


def way_rug(h: Hand):
    s = h.s
    for stroke in range(1, 5):
        e = rug_edge(s)
        h.go(V(e[0] + 1, 2.5, e[2]), 14, 4)
        s.move_to(V(e[0], 0.3, e[2]), 6, 3)
        if not s.grab():
            return False, f"no rug grab (stroke {stroke})"
        h.go(V(e[0] + 4.2, 0.4, e[2]), 3.5, 5)
        s.release()
        s.run(0.4)
        if s.state != "play":
            return False, f"dropped on stroke {stroke}"
        if s.within():
            break
    if not s.within():
        return False, "cake still out of reach"
    return eat(h), "ate"


def grab_fork(h: Hand, along=0.6) -> bool:
    s = h.s
    g = [p for p in s.bodies["Fork"]["parts"] if p["name"] == "Grip"][0]
    # the grip's point `along` studs from its handle end, where it lies now
    p0 = np.array(g["cf"][:3])
    R0 = np.array(g["cf"][3:12]).reshape(3, 3)
    body0 = np.array(s.bodies["Fork"]["parts"][0]["cf"][:3])
    pt_body = (p0 + R0 @ V(-1.1 + along, 0, 0)) - body0
    p = s.pos("Fork") + s.R("Fork") @ pt_body
    h.go(p + V(0, 2.0, 0), 12, 4)
    s.move_to(p + V(0, 0.3, 0), 5, 3)
    return s.grab() and s.held == "Fork"


def way_hook(h: Hand):
    s = h.s
    if not grab_fork(h):
        return False, "no fork grab"
    handle = None
    for p in s.bodies["Trolley"]["parts"]:
        if p["name"] == "Handle":
            handle = p
    body0 = np.array(s.bodies["Trolley"]["parts"][0]["cf"][:3])
    hp_body = np.array(handle["cf"][:3]) - body0
    for attempt in range(4):
        hp = s.pos("Trolley") + s.R("Trolley") @ hp_body
        # raise the fork, carry the tines out past the handle, then drop them behind it
        h.go(V(5.5, 7.0, 0.4), 8, 4)
        h.go(V(hp[0] + 9.0, 7.2, 0.3), 6, 4)
        h.go(V(hp[0] + 8.6, 5.2, 0.3), 3, 4)
        h.go(V(min(hp[0] + 13.0, 6.5), 4.6, 0.4), 2.5, 6)
        if s.state != "play":
            return False, f"dropped (pull {attempt + 1})"
        if s.within():
            break
    s.release()
    s.run(0.6)
    if s.state != "play":
        return False, "dropped after the pull"
    if not s.within():
        return False, "cake still out of reach"
    return eat(h), "ate"


def way_spear(h: Hand):
    s = h.s
    if not grab_fork(h):
        return False, "no fork grab"
    c = s.cake_pos()
    h.go(V(5.5, 7, 0.4), 8, 4)
    h.go(V(3.2, c[1] + 1.6, c[2]), 6, 4)
    s.move_to(V(1.4, c[1] + 1.1, c[2]), 14, 2)
    if not s.spear_on:
        return False, "tines didn't stick"
    h.go(V(2.6, 5.2, 0.4), 3, 4)
    h.go(V(4.0, 6.5, 0.6), 3, 4)
    if not s.spear_on:
        return False, "fell off the fork while lifting"
    s.move_to(V(8.4, 8.6, 1.3), 45, 1)
    s.release()
    s.wait_until(lambda: s.state != "play", 4)
    return s.state == "won", f"flick: {s.state}"


WAYS = {"rug": way_rug, "hook": way_hook, "spear": way_spear}

VARIANTS = [(1, 1, 1), (0.75, 1, 1), (1.25, 1, 1), (1, 0.75, 1), (1, 1.25, 1), (1, 1, 0.75), (1, 1, 1.25)]


def run_way(name, fr=1, ms=1, hf=1, human=False, seed=0, cfg=None):
    s = Mirror(friction=fr, mass=ms, force=hf, cfg_over=cfg, seed=seed)
    s.run(1.0)
    h = Hand(s, human, np.random.default_rng(seed))
    try:
        ok, note = WAYS[name](h)
    except Exception as e:  # pragma: no cover
        ok, note = False, f"error {e}"
    return bool(ok), note, s


def q_wins(n=10, cfg=None):
    for name in WAYS:
        res = []
        for fr, ms, hf in VARIANTS:
            ok, note, _ = run_way(name, fr, ms, hf, False, 0, cfg)
            res.append(f"{fr}/{ms}/{hf}:{'W' if ok else 'x'}({note})")
        hum = [run_way(name, *VARIANTS[i % len(VARIANTS)], True, 100 + i, cfg) for i in range(n)]
        notes = {}
        for ok, note, _ in hum:
            notes[note] = notes.get(note, 0) + 1
        print(f"{name}: scripted [{'; '.join(res)}]")
        print(f"{name}: human {sum(1 for r in hum if r[0])}/{n} {notes}")


def q_settle():
    for fr, ms, hf in VARIANTS:
        s = Mirror(friction=fr, mass=ms, force=hf)
        c0 = s.cake_pos()
        s.run(30)
        print(f"settle f{fr} m{ms}: {s.state}, cake moved {np.linalg.norm(s.cake_pos() - c0):.3f}, on plate {abs(s.cake_pos()[1] - s.pos('Plate')[1] - 0.6) < 0.05}")


def q_holds():
    for fr, ms, hf in VARIANTS:
        out = []
        for target in ["Teacup2", "Book2", "Fork"]:
            s = Mirror(friction=fr, mass=ms, force=hf)
            s.run(1)
            h = Hand(s)
            if target == "Fork":
                ok = grab_fork(h)
            else:
                p = s.pos(target)
                h.go(p + V(0, 1.5, 0), 10, 4)
                s.move_to(p + V(0, 0.6, 0), 4, 3)
                ok = s.grab() and s.held == target
            if not ok:
                out.append(f"{target}: no grab")
                continue
            s.move_to(V(4.5, 5.0, 0.6), 6, 4)
            s.run(1.0)
            p0 = s.pos(target)
            sp, dr = 0.0, 0.0
            for _ in range(120):
                s.step(4)
                sp = max(sp, float(np.linalg.norm(s.vel(target))))
                dr = max(dr, float(np.linalg.norm(s.pos(target) - p0)))
            extra = ""
            if target == "Fork":
                ax = s.R("Fork") @ s.part0_R["Fork"][:, 0]
                extra = f" sag {math.degrees(math.acos(np.clip(ax.dot(s._arm_dir()), -1, 1))):.0f}deg"
            out.append(f"{target}: shake {sp:.3f}/s drift {dr:.3f}{extra}")
        print(f"holds f{fr} m{ms} h{hf}: " + "; ".join(out))


def q_trolley():
    # pull the rug at different speeds: does the trolley ride, slide or tip, and does the cake stay?
    for speed in [2, 3.5, 6, 10, 20, 45]:
        for fr in [0.75, 1, 1.25]:
            s = Mirror(friction=fr)
            s.run(1)
            e = rug_edge(s)
            s.move_to(V(e[0] + 1, 2.5, e[2]), 14, 4)
            s.move_to(V(e[0], 0.3, e[2]), 6, 3)
            s.grab()
            t0 = s.pos("Trolley")
            s.move_to(V(e[0] + 4.2, 0.4, e[2]), speed, 5)
            s.run(1.0)
            up = (s.R("Trolley") @ V(0, 1, 0))[1]
            rug = s.pos("Rug")[0] - (-2.4)
            print(f"rug pull {speed:>4}/s f{fr}: rug {rug:.2f}, trolley {s.pos('Trolley')[0] - t0[0]:.2f}, upright {up:.2f}, cake {s.state}")
    # fork hook pulls at different handle heights
    for dy in [-0.6, 0, 0.6]:
        for speed in [1.5, 2.5, 5, 10]:
            s = Mirror()
            s.run(1)
            h = Hand(s)
            grab_fork(h)
            hp = s.pos("Trolley") + V(-2.2, 0.55 + 0.2, 0)
            h.go(V(5.5, 7.0, 0.4), 8, 4)
            h.go(V(hp[0] + 9.0, 7.2, 0.3), 6, 4)
            h.go(V(hp[0] + 8.6, 5.2 + dy, 0.3), 3, 4)
            t0 = s.pos("Trolley")
            h.go(V(6.5, 4.6 + dy, 0.4), speed, 8)
            s.run(0.6)
            up = (s.R("Trolley") @ V(0, 1, 0))[1]
            print(f"hook pull dy{dy:+.1f} {speed:>4}/s: trolley {s.pos('Trolley')[0] - t0[0]:.2f}, upright {up:.2f}, cake {s.state}")


def q_smash():
    c = Mirror().cfg
    g = c["Gravity"]
    for hgt in [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]:
        s = Mirror()
        s.run(1.5)
        n = "Teacup2"
        p = s.pos(n)
        h = Hand(s)
        h.go(p + V(0, 1.5, 0), 10, 4)
        s.move_to(p + V(0, 0.6, 0), 4, 3)
        s.grab()
        # carry to an open patch of floor and drop from height
        s.move_to(V(5.0, hgt + 0.6, 0.6), 5, 5)
        s.run(0.8)
        bottom = s.pos(n)[1] - 0.31
        s.release()
        s.run(1.5)
        print(f"drop, cup bottom at {bottom:.2f}: max dv {s.max_dv.get(n, 0):.1f} (smash at {c['SmashSpeed']}), smashed {n in s.smashed}, theory {math.sqrt(2 * g * max(hgt, 0.01)):.1f}")
    for mode in ["gentle", "throw"]:
        s = Mirror()
        s.run(1.5)
        n = "Teacup2"
        p = s.pos(n)
        h = Hand(s)
        h.go(p + V(0, 1.5, 0), 10, 4)
        s.move_to(p + V(0, 0.6, 0), 4, 3)
        s.grab()
        if mode == "gentle":
            s.move_to(V(5.0, 2.0, 0.6), 5, 5)
            s.move_to(V(5.0, 0.62, 0.6), 2, 5)
            s.run(0.5)
            s.release()
            s.run(1)
        else:
            s.move_to(V(6.0, 5.0, 1.0), 6, 4)
            s.move_to(V(1.5, 6.0, 0.0), 45, 0.25)
            s.release()
            s.run(2)
        print(f"{mode}: max dv {s.max_dv.get(n, 0):.1f}, smashed {n in s.smashed}")


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    n = int(sys.argv[sys.argv.index("--n") + 1]) if "--n" in sys.argv else 10
    for q, f in [("settle", q_settle), ("holds", q_holds), ("wins", lambda: q_wins(n)), ("trolley", q_trolley), ("smash", q_smash)]:
        if which in (q, "all"):
            f()
