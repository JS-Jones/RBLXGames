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


def body_point(s: Mirror, body: str, part: str, local=(0.0, 0.0, 0.0)):
    """A point on a part (in that part's spawn axes), where it is now."""
    parts = s.bodies[body]["parts"]
    p = [q for q in parts if q["name"] == part][0]
    R0 = np.array(p["cf"][3:12]).reshape(3, 3)
    pb = np.array(p["cf"][:3]) + R0 @ np.array(local) - np.array(parts[0]["cf"][:3])
    return s.pos(body) + s.R(body) @ pb


def fork_tip(s: Mirror):
    return body_point(s, "Fork", "Shaft", (11.2 - 5.9, 0, 0))


def aim_tip(h: Hand, P, speed=3.0, timeout=5.0, tol=0.25, stop=None):
    """Steer the hand so the fork's tip goes to P, correcting by eye (feedback on the real tip)."""
    s = h.s
    P = np.array(P, dtype=float)
    if h.human:
        P = P + h.rng.normal(0, 0.15, 3)
        speed *= h.rng.uniform(0.7, 1.4)
    aim = P.copy()
    t0 = s.t
    start = fork_tip(s)
    dist = float(np.linalg.norm(P - start))
    travel = 0.0
    while s.t - t0 < timeout:
        travel = min(dist, travel + speed * 4 * s.dt)
        want = start + (P - start) * (travel / dist if dist > 1e-3 else 1)
        tip = fork_tip(s)
        L = float(np.linalg.norm(tip - s.hand_pos()))
        goal = want + (aim - P)
        s.set_target(hand_for_tip(s, goal, L))
        s.step(4)
        err = want - fork_tip(s)
        aim += np.clip(err, -0.5, 0.5) * 0.02
        if travel >= dist and np.linalg.norm(P - fork_tip(s)) < tol:
            return True
        if stop and stop():
            return True
    return False


def hand_for_tip(s: Mirror, tip, L):
    """Search the hand position whose steered fork direction puts the tip at `tip` (a person aims by eye)."""
    best, bd = None, 1e9
    piv = s.ik.arm_pivot()
    piv[2] = tip[2]
    import math as _m
    for r in np.linspace(2.2, 7.0, 25):
        for ang in np.linspace(-0.9, 0.9, 37):
            d0 = V(-_m.cos(ang), _m.sin(ang), 0)
            hand = s.ik.clamp(piv + d0 * r)
            hand[2] = tip[2]
            dist = float(np.linalg.norm(hand - piv))
            dd = unit3(hand - piv) * s.long_sign
            a = _m.radians(s.cfg.get("LongDroop", 0)) * min(max((dist - 2) / 4.5, 0), 1)
            down = V(0, -1, 0)
            perp = down - dd * down.dot(dd)
            if np.linalg.norm(perp) > 1e-3 and a > 0:
                dd = unit3(dd * _m.cos(a) + unit3(perp) * _m.sin(a))
            pred = hand + dd * L + V(0, -0.04 * L, 0)  # plus a little sag
            e = float(np.linalg.norm(pred - tip))
            # keep the shaft clear of the cake (a person sees it and lifts)
            c = s.cake_pos()
            if (pred[0] - c[0]) * (hand[0] - c[0]) < 0:
                ty = hand[1] + (pred[1] - hand[1]) * (hand[0] - c[0]) / (hand[0] - pred[0])
                e += 4 * max(0.0, c[1] + 1.15 - ty)
            if e < bd:
                bd, best = e, hand
    return best


def unit3(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def hook_pull(h: Hand, along: float):
    """Fork over the cake, tines down behind the trolley's tall push handle, draw it in."""
    s = h.s
    if not grab_fork(h, along):
        return False
    bar = lambda: body_point(s, "Trolley", "Handle")  # noqa: E731
    z0 = s.hand_pos()[2]
    h.go(V(6.0, 5.8, z0), 6, 4)  # lift the fork off the floor in its own plane (behind the trolley)
    h.go(V(6.0, 5.8, bar()[2]), 3, 4)  # then bring it forward above the cake, under the lamp
    b = bar()
    aim_tip(h, V(b[0] - 0.5, b[1] + 0.7, b[2]), 3, 5, 0.3)
    b = bar()
    aim_tip(h, V(b[0] - 0.45, b[1] - 0.3, b[2]), 1.2, 3, 0.25)
    t0 = s.t
    while s.t - t0 < 12 and s.state == "play":
        b = bar()
        aim_tip(h, V(b[0] + 1.0, b[1] - 0.3, b[2]), 1.4, 0.4, 0.05)
        if s.within() and s.cake_pos()[0] > 1.8:
            break
        if np.linalg.norm(s.hand_pos() - s.ik.arm_pivot()) < 3.0:
            break  # the arm is all the way in
    s.release()
    s.run(0.8)
    return True


def way_hook(h: Hand):
    """Hook the towel rail and draw the trolley in; drop the fork, grip it shorter, hook and pull again."""
    s = h.s
    for i, along in enumerate([0.6, 3.6, 3.6]):
        if not hook_pull(h, along):
            return False, f"no fork grab (pull {i + 1})"
        if s.state != "play":
            return False, f"dropped (pull {i + 1})"
        if s.within():
            break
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
