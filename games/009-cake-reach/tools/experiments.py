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
    """Take the cake (lift clear first), raise it straight up, then bring it to the mouth (which moves as he leans)."""
    s = h.s
    hp = s.hand_pos()
    s.move_to(V(min(hp[0], 6.5), 6.2, hp[2]), 8, 3)
    c = s.cake_pos()
    h.go(c + V(0.4, 1.4, 0), 8, 5)
    c = s.cake_pos()
    s.move_to(c + V(0.3, 0.35, 0), 3, 3)
    if not s.grab():
        return False
    hp = s.hand_pos()
    s.move_to(V(hp[0], hp[1] + 2.0, hp[2]), 4, 3)
    t0 = s.t
    while s.t - t0 < 6 and s.state == "play":
        s.move_to(s.mouth() + V(-0.4, 0.2, 0), 5, 0.3)
    return s.state == "won"


def rug_edge(s: Mirror):
    # the farthest point of the rug the hand can reach (its near edge until that has passed the reach)
    # (on the camera-side strip beside the trolley, so the trolley can ride past the hand)
    edge = s.pos("Rug") + s.R("Rug") @ V(10.8 / 2 - 0.4, 0.1, 1.3)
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
    return body_point(s, "Fork", "Shaft", (s.cfg["ForkLen"] - (2.2 + s.cfg["ForkLen"] - s.cfg["ForkHeadL"]) / 2, 0, 0))


def aim_tip(h: Hand, P, speed=3.0, timeout=5.0, tol=0.25, stop=None):
    """Steer the hand so the fork's tip goes to P, correcting by eye (feedback on the real tip)."""
    s = h.s
    live = P if callable(P) else None
    noise = h.rng.normal(0, 0.15, 3) if h.human else np.zeros(3)
    if h.human:
        speed *= h.rng.uniform(0.7, 1.4)
    P = (np.array(live(), dtype=float) if live else np.array(P, dtype=float)) + noise
    aim = P.copy()
    t0 = s.t
    start = fork_tip(s)
    dist = float(np.linalg.norm(P - start))
    travel = 0.0
    while s.t - t0 < timeout:
        travel = min(dist, travel + speed * 4 * s.dt)
        if live:
            P = np.array(live(), dtype=float) + noise
        want = start + (P - start) * (travel / dist if dist > 1e-3 else 1)
        tip = fork_tip(s)
        L = float(np.linalg.norm(tip - s.hand_pos()))
        goal = want + (aim - P)
        s.set_target(hand_for_tip(s, goal, L))
        s.step(4)
        err = want - fork_tip(s)
        aim += np.clip(err, -0.4, 0.4) * 0.12  # correct by eye
        off = aim - P
        if np.linalg.norm(off) > 2.0:
            aim = P + off * (2.0 / np.linalg.norm(off))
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
    for r in np.linspace(1.5, 8.5, 15):
        for ang in np.linspace(-0.9, 0.9, 19):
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


def hook_pull(h: Hand, along: float, low=True):
    """Low: tines over the near low rail and down onto the rug inside it, then draw the table in (the turned-up tips
    catch the rail). Lip: tines up under the near edge of the top, behind the apron."""
    s = h.s
    if not grab_fork(h, along):
        return False
    near = lambda: body_point(s, "Table", "RailNear")  # noqa: E731
    lip = lambda: body_point(s, "Table", "LipNear")  # noqa: E731
    z0 = s.hand_pos()[2]
    h.go(V(6.0, 5.8, z0), 6, 4)  # lift the fork off the floor in its own plane
    h.go(V(6.0, 5.8, near()[2]), 3, 4)  # bring it forward
    n = near()
    if low:
        aim_tip(h, lambda: near() + V(0.6, 1.0, 0), 3, 4, 0.35)
        aim_tip(h, lambda: near() + V(-0.7, 0.9, 0), 1.5, 3, 0.3)
        aim_tip(h, lambda: V(near()[0] - 0.7, 0.3, near()[2]), 1.5, 3, 0.25)
        ty, off = 0.3, -0.7
    else:
        lp = lip()
        aim_tip(h, V(lp[0] + 0.8, lp[1] - 0.4, lp[2]), 3, 4, 0.35)
        aim_tip(h, V(lp[0] - 0.4, lp[1] - 0.3, lp[2]), 1.5, 3, 0.25)
        ty, off = lp[1] - 0.3, -0.4
    s.events.append(("hookset", s.t, s.hooked))
    t0 = s.t
    while s.t - t0 < 8 and s.state == "play":
        n = near() if low else lip()
        aim_tip(h, V(n[0] + off + 0.9, ty, n[2]), 1.5, 0.3, 0.05)
        if s.within() and s.cake_pos()[0] > 1.6:
            break
        if np.linalg.norm(s.hand_pos() - s.ik.arm_pivot()) < 2.6:
            break  # the arm is all the way in
    s.release()
    s.run(0.6)
    return True


def tip_go(h: Hand, Pf, speed, timeout, tol=0.25):
    """Steer the held fork's tip to Pf() (a live point) in aim mode, the way the client does (Rig.SetTipTarget),
    with a person's by-eye correction for sag."""
    s = h.s
    jitter = h.rng.normal(0, 0.15, 3) * V(1, 1, 0) if h.human else np.zeros(3)
    if h.human:
        speed *= h.rng.uniform(0.7, 1.4)
    t0 = s.t
    start = fork_tip(s)
    P = np.array(Pf(), dtype=float) + jitter
    dist = float(np.linalg.norm(P - start))
    tr = 0.0
    corr = np.zeros(3)
    while s.t - t0 < timeout and s.held:
        P = np.array(Pf(), dtype=float) + jitter
        tr = min(dist, tr + speed * 4 * s.dt)
        want = start + (P - start) * (tr / dist if dist > 1e-3 else 1)
        s.set_tip_target(want + corr)
        s.step(4)
        corr += np.clip(want - fork_tip(s), -0.3, 0.3) * 0.1
        if tr >= dist and np.linalg.norm(fork_tip(s) - P) < tol:
            return True
    return False


def hook_once(h: Hand, low=True):
    """Tines over the near low rail, all the way in, down onto the rug, then draw the table in (the tine tips catch
    the rail's inside face). Lip: tines up under the near edge of the top, behind the apron."""
    s = h.s
    near = lambda: body_point(s, "Table", "RailNear" if low else "LipNear")  # noqa: E731
    # the closer the table, the shorter the grip (a long fork can't put its tip near the body)
    along = min(max(3.5 + (near()[0] + 1.5), 3.5), 6.5)
    if not grab_fork(h, along):
        return -9
    z0 = s.hand_pos()[2]
    h.go(V(6.0, 5.8, z0), 6, 4)
    zt = near()[2]
    h.go(V(6.0, 5.8, zt), 3, 4)
    x0 = s.pos("Table")[0]
    if low:
        tip_go(h, lambda: near() + V(0.5, 1.2, 0), 3, 4)
        tip_go(h, lambda: near() + V(-1.8, 1.0, 0), 1.5, 4)
        tip_go(h, lambda: V(near()[0] - 1.8, 0.25, zt), 1.5, 4)
        tip_go(h, lambda: V(near()[0] + 0.3, 0.25, zt), 1.5, 8)
    else:
        tip_go(h, lambda: near() + V(0.6, -0.6, 0), 3, 4)
        tip_go(h, lambda: near() + V(-0.7, -0.5, 0), 1.5, 4)
        tip_go(h, lambda: near() + V(-0.7, 0.1, 0), 1.0, 3)
        tip_go(h, lambda: near() + V(0.3, 0.1, 0), 1.5, 8)
    s.release()
    s.run(0.5)
    return s.pos("Table")[0] - x0


def way_hook(h: Hand, low=True):
    s = h.s
    for i in range(5):
        hook_once(h, low)
        if s.state != "play":
            return False, f"dropped (pull {i + 1})"
        if s.within():
            break
    if not s.within():
        return False, f"cake still out of reach (table at {s.pos('Table')[0]:.1f})"
    return eat(h), f"ate after {i + 1} pulls"


def way_lip(h: Hand):
    return way_hook(h, low=False)


def way_spear(h: Hand):
    """Spear the cake with a quick poke, lift it, and flick it off the tines at the face."""
    s = h.s
    if not grab_fork(h, 3.5):
        return False, "no fork grab"
    z0 = s.hand_pos()[2]
    h.go(V(6.0, 5.8, z0), 6, 4)
    c = s.cake_pos()
    h.go(V(6.0, 5.8, c[2]), 3, 4)
    tip_go(h, lambda: s.cake_pos() + V(1.6, 0.5, 0), 3, 4)
    tip_go(h, lambda: s.cake_pos() + V(-0.5, 0.1, 0), 14, 1.0)
    if not s.spear_on:
        return False, "tines didn't stick"
    tip_go(h, lambda: s.cake_pos() + V(0.5, 2.0, 0), 2, 3)
    if not s.spear_on:
        return False, "fell off the fork while lifting"
    s.move_to(V(8.4, 8.6, 1.3), 45, 1)
    s.release()
    s.wait_until(lambda: s.state != "play", 4)
    return s.state == "won", f"flick: {s.state}"


WAYS = {"rug": way_rug, "hook": way_hook, "lip": way_lip, "spear": way_spear}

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
    for name in (sys.argv[sys.argv.index("--ways") + 1].split(",") if "--ways" in sys.argv else WAYS):
        res = []
        for fr, ms, hf in VARIANTS:
            ok, note, _ = run_way(name, fr, ms, hf, False, 0, cfg)
            res.append(f"{fr}/{ms}/{hf}:{'W' if ok else 'x'}({note})")
        hum = [run_way(name, *VARIANTS[i % len(VARIANTS)], True, 100 + i, cfg) for i in range(n)]
        notes = {}
        for ok, note, _ in hum:
            notes[note] = notes.get(note, 0) + 1
        print(f"{name}: scripted [{'; '.join(res)}]", flush=True)
        print(f"{name}: human {sum(1 for r in hum if r[0])}/{n} {notes}", flush=True)


def q_settle():
    for fr, ms, hf in VARIANTS:
        s = Mirror(friction=fr, mass=ms, force=hf)
        c0 = s.cake_pos()
        s.run(30)
        print(f"settle f{fr} m{ms}: {s.state}, cake moved {np.linalg.norm(s.cake_pos() - c0):.3f}, on plate {abs(s.cake_pos()[1] - s.pos('Plate')[1] - 0.6) < 0.05}")


def q_holds():
    for fr, ms, hf in VARIANTS:
        out = []
        for target in ["Teacup2", "Book3", "Fork"]:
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
            t0 = s.pos("Table")
            s.move_to(V(e[0] + 4.2, 0.4, e[2]), speed, 5)
            s.run(1.0)
            up = (s.R("Table") @ V(0, 1, 0))[1]
            rug = s.pos("Rug")[0] - (-2.4)
            print(f"rug pull {speed:>4}/s f{fr}: rug {rug:.2f}, trolley {s.pos('Table')[0] - t0[0]:.2f}, upright {up:.2f}, cake {s.state}")
    # pulling the table toward the chair at the low rail vs at the lip, at different strengths (a steady pull
    # applied at that point for 1.5 s): does it slide, tip, or stay, and does the cake stay on?
    import mujoco
    for where, part in (("low rail", "RailNear"), ("lip", "LipNear")):
        for f in (0.5, 1.0, 1.5, 2.5):
            for fr in (0.75, 1, 1.25):
                s = Mirror(friction=fr)
                s.run(1)
                tb = s.bid["Table"]
                m = s.mass("Table") + s.mass("Plate") + s.mass("Cake")
                t0 = s.pos("Table").copy()
                F = V(f * 0.56 * m * s.cfg["Gravity"], 0, 0)  # in units of the slide threshold on the rug
                for _ in range(int(1.5 / s.dt)):
                    s._apply_controls()
                    p = body_point(s, "Table", part)
                    s.d.xfrc_applied[tb, :3] += F
                    s.d.xfrc_applied[tb, 3:] += np.cross(p - s.d.xipos[tb], F)
                    mujoco.mj_step(s.m, s.d)
                    s.t += s.dt
                    s.frame_ctr += 1
                    if s.frame_ctr % 4 == 0:
                        s._frame(4 * s.dt)
                s.run(1.0)
                up = (s.R("Table") @ V(0, 1, 0))[1]
                print(f"pull at {where} x{f} f{fr}: moved {s.pos('Table')[0] - t0[0]:.2f}, upright {up:.2f}, cake {s.state}", flush=True)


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
