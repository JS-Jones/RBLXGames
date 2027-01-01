#!/usr/bin/env python3
"""The Studio physics check (src/shared/Sim/Proofs.luau), run in the offline MuJoCo mirror, with the same lines.

Usage: python3 games/009-cake-reach/tools/check.py [settle holds rug hook spear] [--human N] [--set Key=Value ...]
--human N repeats rug/hook/spear N times with aim error and speed changes (experiments.Hand) and prints the rates.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from experiments import Hand  # noqa: E402
from mirror import Mirror  # noqa: E402

V = lambda x, y, z=0.0: np.array([x, y, z], dtype=float)  # noqa: E731


def xy(p):
    return f"({p[0]:.1f}, {p[1]:.1f})"


class Check:
    def __init__(self, s: Mirror, h: Hand):
        self.s, self.h = s, h
        self.Z = s.cfg["PlaneZ"]

    def pl(self, p):
        p = np.array(p, dtype=float)
        p[2] = self.Z
        return p

    def part_pos(self, body, name, local=(0, 0, 0)):
        parts = self.s.bodies[body]["parts"]
        p = [q for q in parts if q["name"] == name][0]
        R0 = np.array(p["cf"][3:12]).reshape(3, 3)
        pb = np.array(p["cf"][:3]) + R0 @ np.array(local, float) - np.array(parts[0]["cf"][:3])
        return self.s.pos(body) + self.s.R(body) @ pb

    def within(self):
        return self.s.within()

    def tip_to(self, Pf, speed, timeout, tol=0.25, stop=None):
        s = self.s
        tip = s.fork_tip()
        if tip is None:
            return False
        start, t0, travel, corr = tip.copy(), s.t, 0.0, np.zeros(3)
        jit = self.h.rng.normal(0, 0.12, 3) * V(1, 1, 0) if self.h.human else np.zeros(3)
        if self.h.human:
            speed *= self.h.rng.uniform(0.7, 1.4)
        while s.t - t0 < timeout and s.held:
            P = self.pl(Pf()) + jit
            dist = float(np.linalg.norm(P - start))
            travel = min(dist, travel + speed * 4 * s.dt)
            want = start + (P - start) * (travel / dist if dist > 1e-3 else 1)
            s.set_tip_target(want + corr)
            s.step(4)
            tip = s.fork_tip()
            if tip is None:
                return False
            corr += np.clip(want - tip, -0.3, 0.3) * 0.1
            if travel >= dist and np.linalg.norm(P - tip) < tol:
                return True
            if stop and stop():
                return True
        s.target = s.hand_pos().copy()
        return False

    def go(self, p, speed=12, timeout=6):
        return self.h.go(self.pl(p), speed, timeout)

    def grab_fork(self, along):
        s = self.s
        p = self.part_pos("Fork", "Grip", (-1.1 + along, 0, 0))
        for k in range(41):
            q = self.part_pos("Fork", "Grip", (-1.1 + along + 0.2 * k, 0, 0))
            want = self.pl(q + V(0, 0.55))
            if np.linalg.norm(s.ik.clamp(want) - want) < 0.1:
                p = q
                break
        self.go(p + V(0, 2), 12, 4)
        s.move_to(self.pl(p + V(0, 0.55)), 5, 3)
        if not s.grab():
            return False, "nothing grabbed"
        if s.held != "Fork":
            w = s.held
            s.release()
            return False, f"grabbed the {w} instead"
        return True, ""

    def eat(self):
        s = self.s
        hp = s.hand_pos()
        s.move_to(self.pl(V(min(hp[0], 6.5), 6.2)), 8, 3)
        c = s.cake_pos()
        self.go(c + V(0.4, 1.4), 8, 5)
        c = s.cake_pos()
        s.move_to(self.pl(c + V(0.3, 0.35)), 3, 3)
        if not s.grab() or s.held != "Cake":
            return False, f"couldn't take the cake (took {s.held})"
        hp = s.hand_pos()
        s.move_to(self.pl(hp + V(0, 2)), 4, 3)
        t0, best = s.t, 99.0
        while s.t - t0 < 6 and s.state == "play":
            s.move_to(s.plane_mouth() + V(-0.4, 0.2), 5, 0.3)
            best = min(best, float(np.linalg.norm(s.cake_pos() - s.plane_mouth())))
        return s.state == "won", ("ate it" if s.state == "won" else f"cake came within {best:.2f} of the mouth, {s.state}")

    # ---- checks
    def settle(self):
        s = self.s
        c0 = s.cake_pos()
        s.run(5)
        m = float(np.linalg.norm(s.cake_pos() - c0))
        return s.state == "play" and m < 0.3 and not s.smashed, f"cake moved {m:.2f} in 5 s, {len(s.smashed)} smashes, {s.state}"

    def holds(self):
        s, notes, ok_all = self.s, [], True
        L = s.cfg["ForkLen"]
        for along in (1.0, L * 0.5, L - s.cfg["ForkHeadL"] - 0.3):
            ok, why = self.grab_fork(along)
            if ok:
                s.move_to(self.pl(s.hand_pos() + V(-0.5, 2.5)), 5, 3)
                s.run(0.6)
                notes.append(f"fork@{along:.1f} ok, tip {xy(s.fork_tip())}")
                s.move_to(self.pl(s.hand_pos() + V(0, -2.3)), 5, 3)
                s.release()
                s.run(0.5)
            else:
                ok_all = False
                notes.append(f"fork@{along:.1f} {why}")
        return ok_all, "; ".join(notes)

    def rug(self):
        s, lines = self.s, []
        for stroke in range(1, 5):
            edge = s.pos("Rug") + s.R("Rug") @ V(s.cfg["RugLen"] / 2 - 0.2, 0.1, 0)
            x = None
            for k in range(51):
                p = self.pl(V(edge[0] - 0.25 * k, 0.47))
                if np.linalg.norm(s.ik.clamp(p) - p) < 0.12:
                    x = p[0]
            if x is None:
                return False, "; ".join(lines + [f"rug end at x {edge[0]:.1f} out of reach"])
            self.go(V(x + 1, 2.5), 14, 4)
            s.move_to(self.pl(V(x, 0.3)), 6, 3)
            if not s.grab() or s.held not in ("Rug", "Table"):  # a table that has come over the rug's end will do
                w = s.held
                s.release()
                return False, "; ".join(lines + [f"s{stroke} no rug grab at x {x:.1f} (got {w})"])
            r0, t0, c0 = s.pos("Rug")[0], s.pos("Table")[0], s.cake_pos()[0]
            self.go(V(x + 4.2, 0.4), 3.5, 5)
            s.release()
            s.run(0.4)
            lines.append(f"s{stroke}@{x:.1f} rug +{s.pos('Rug')[0] - r0:.1f} table +{s.pos('Table')[0] - t0:.1f} cake +{s.cake_pos()[0] - c0:.1f}")
            if s.state != "play":
                return False, "; ".join(lines + ["lost"])
            if self.within():
                break
        if not self.within():
            return False, "; ".join(lines + [f"cake at x {s.cake_pos()[0]:.1f}"])
        ok, why = self.eat()
        return ok, "; ".join(lines + [why])

    def reach(self):
        """At spawn: how far past the near rail's inner face the tines get at rail height, and how close they come to
        the cake (decision 10: the rail only just, the cake not at all)."""
        s = self.s
        ok, why = self.grab_fork(1.5)
        if not ok:
            return False, "fork: " + why
        self.go(V(5.5, 5.6), 6, 4)
        cbest = 99.0
        c0 = s.cake_pos().copy()
        for target in (c0 + V(0.4, 0.2), c0 + V(0, 0.8), c0 + V(0.5, 0.6), c0 + V(0.6, -0.2)):
            self.tip_to(lambda: target, 3, 3)
            tip = s.fork_tip()
            if tip is None:
                return False, f"dropped the fork ({s.state})"
            cbest = min(cbest, float(np.linalg.norm(tip - s.cake_pos())))
        self.tip_to(lambda: V(-3, 5.5), 6, 3)
        near = self.part_pos("Table", "RailNear")
        inner = near[0] - s.cfg["RailThick"] / 2
        best = 99.0
        for y in (1.0, 0.5, 0.25):
            self.tip_to(lambda: V(inner - 1.5, y), 3, 3)
            tip = s.fork_tip()
            if tip is None:
                return False, f"dropped the fork ({s.state})"
            if tip[1] < 0.7:
                best = min(best, tip[0])
        past = inner - best
        ok = 0.15 <= past <= 1.2 and cbest > 2.0
        return ok, f"tines {past:.2f} past the rail's inner face at rail height; closest to the cake centre {cbest:.2f}"

    def hook_once(self, n):
        s = self.s
        near = lambda: self.part_pos("Table", "RailNear")  # noqa: E731
        ok, why = self.grab_fork(1.5)
        if not ok:
            return f"p{n} fork: {why}", False
        self.go(V(5.5, 5.6), 6, 4)
        x0, c0 = s.pos("Table")[0], s.cake_pos()[0]
        l0 = s.diag["latches"]
        inner = near()[0] - s.cfg["RailThick"] / 2
        self.tip_to(lambda: near() + V(0.6, 1.2), 5, 3)
        self.tip_to(lambda: near() + V(-0.7, 1.0), 2.5, 2.5)
        self.tip_to(lambda: V(near()[0] - 0.6, 0.25), 2.5, 2.5)
        tip = s.fork_tip()
        self.tip_to(lambda: V(near()[0] + 3.5, 0.3), 1.8, 8, 0.01, stop=self.within)
        caught = s.diag["latches"] > l0
        s.release()
        s.run(0.4)
        if caught:
            return (f"p{n} caught {s.diag['hold']:.1f}s, table +{s.pos('Table')[0] - x0:.1f} cake +{s.cake_pos()[0] - c0:.1f}, "
                    f"let go: {s.diag['release']}"), True
        tip = tip if tip is not None else V(0, 0)
        return f"p{n} no catch: tines got to {xy(tip)}, rail inner face x {inner:.1f}, table +{s.pos('Table')[0] - x0:.1f}", False

    def hook(self):
        s, lines = self.s, []
        for i in range(1, 5):
            note, _ = self.hook_once(i)
            lines.append(note)
            if s.state != "play":
                return False, "; ".join(lines + ["lost"])
            if self.within():
                break
        lines.append(f"jerk max {s.diag['jerk']:.0f}, tilt max {s.diag['tilt']:.0f} deg")
        if not self.within():
            return False, "; ".join(lines + [f"cake still at x {s.cake_pos()[0]:.1f}"])
        ok, why = self.eat()
        return ok, "; ".join(lines + [why])

    def cat(self):
        """Levels 7 and 10: the poke the sleeping cat until it has hopped out of the way, then the table."""
        s, lines = self.s, []
        ok, why = self.grab_fork(1.0)
        if not ok:
            return False, "fork: " + why
        self.go(V(5.5, 5.6), 6, 4)
        for i in range(8):
            if s.pos("Cat")[0] > s.cfg.get("CatClear", 3.0) or s.state != "play" or not s.held:
                break
            n0 = s.cat_hops
            self.tip_to(lambda: s.pos("Cat") + V(-0.2, 2.0), 7, 2)
            self.tip_to(lambda: s.pos("Cat") + V(-0.2, 0.2), 6, 1, stop=lambda: s.cat_hops > n0)
            self.tip_to(lambda: s.pos("Cat") + V(0, 2.4), 7, 0.6)
        s.release()
        s.run(0.5)
        lines.append(f"{s.cat_hops} pokes, cat at x {s.pos('Cat')[0]:.1f}, {s.state}")
        ok, why = self.hook()
        return ok, "; ".join(lines + [why])

    def express(self):
        """Level 8: wait over the near end of the track, poke the cake as the wagon comes in, lift it, bring it in."""
        s = self.s
        ok, why = self.grab_fork(1.0)
        if not ok:
            return False, "fork: " + why
        self.go(V(5.5, 5.8), 6, 4)
        near = s.cfg.get("TrainNear", -2.0)
        for _ in range(4):
            self.tip_to(lambda: V(near + 2.2, 2.0), 4, 4)
            s.wait_until(lambda: s.pos("Train")[0] > near - 0.6 or s.state != "play", 14)
            self.tip_to(lambda: s.cake_pos() + V(-0.5, 0.1), 14, 1)
            if s.spear_on:
                break
        if not s.spear_on:
            return False, f"no stick, fastest poke {s.diag['spear_along']:.1f}, {s.state}"
        self.tip_to(lambda: s.cake_pos() + V(0.5, 3.0), 2, 3)
        t0 = s.t
        while s.t - t0 < 12 and s.state == "play" and s.spear_on:
            self.tip_to(lambda: s.plane_mouth() + V(-1.5, 0.3), 3, 0.5)
        return s.state == "won", f"poke {s.diag['spear_along']:.1f}, {s.state}, spear {s.spear_on}"

    def swing(self):
        """Level 5: push the basket with the fork, let go, take the cake in the hand as it swings in."""
        s = self.s
        ok, why = self.grab_fork(1.0)
        if not ok:
            return False, "fork: " + why
        self.go(V(5.5, 5.0), 6, 4)
        b0 = s.pos("Basket").copy()
        self.tip_to(lambda: b0 + V(1.8, 0.4), 5, 4)
        self.tip_to(lambda: b0 + V(-3.0, 0.9), 6, 3)
        self.tip_to(lambda: V(4, 2.0), 30, 0.4)
        far = s.pos("Basket")[0]
        s.release()
        best = 99.0
        best_x = -99.0
        t0 = s.t
        while s.t - t0 < 8 and s.state == "play":
            c = s.cake_pos()
            best_x = max(best_x, c[0])
            s.move_to(s.ik.clamp(self.pl(c + V(0.2, 0.3))), 20, 0.05)
            d = float(np.linalg.norm(s.hand_pos() - s.cake_pos()))
            best = min(best, d)
            if d < 1.2 and s.grab():
                if s.held == "Cake":
                    break
                s.release()
        note = f"pushed to x {far:.1f}, cake swung to x {best_x:.1f}, hand got within {best:.1f}"
        if s.held != "Cake":
            return False, note + f", no cake, {s.state}"
        s.move_to(self.pl(s.hand_pos() + V(0, 1.5)), 5, 2)
        t0 = s.t
        while s.t - t0 < 6 and s.state == "play":
            s.move_to(s.plane_mouth() + V(-0.4, 0.2), 5, 0.3)
        return s.state == "won", note + f", {s.state}"

    def stage(self, dx):
        s = self.s
        for n in s.bodies:
            if s.bodies[n]["kind"] in ("Rug", "Table", "Plate", "Cake", "Crate", "Saucer", "Teacup", "Book"):
                qa, da = s.jadr(n)
                s.d.qpos[qa] += dx
                s.d.qvel[da:da + 3] = 0

    def spear(self):
        s = self.s
        ok, why = self.grab_fork(1.0)
        if not ok:
            return False, "fork: " + why
        self.go(V(5.5, 5.8), 6, 4)
        self.stage(4.5)
        s.run(0.8)
        self.tip_to(lambda: s.cake_pos() + V(1.6, 0.5), 3, 4)
        at = s.fork_tip()
        self.tip_to(lambda: s.cake_pos() + V(-0.5, 0.1), 14, 1)
        if not s.spear_on:
            return False, f"no stick: tip from {xy(at)} to cake {xy(s.cake_pos())}, fastest poke {s.diag['spear_along']:.1f}"
        self.tip_to(lambda: s.cake_pos() + V(0.5, 3.5), 2, 3)
        if not s.spear_on:
            return False, "fell off the fork while lifting"
        t0, best = s.t, 99.0
        while s.t - t0 < 12 and s.state == "play" and s.spear_on:
            self.tip_to(lambda: s.plane_mouth() + V(-1.5, 0.3), 3, 0.5)
            best = min(best, float(np.linalg.norm(s.cake_pos() - s.plane_mouth())))
        return s.state == "won", f"bite: {s.state}, closest {best:.2f}"


LEVEL = int(sys.argv[sys.argv.index("--level") + 1]) if "--level" in sys.argv else 1


def run(name, human=False, seed=0, over=None):
    scene = None
    if over:
        # geometry numbers rebuild the offline scene with them (as the client would)
        import scene_offline
        c = scene_offline.config()
        c.update(over)
        scene = {"bodies": scene_offline.build(c), "config": c, "offline": True}
    over = dict(over or {})
    if LEVEL in (9, 10):
        over.setdefault("Gust", 11.0)
    if LEVEL != 1:
        import scene_offline
        c = scene_offline.config()
        c.update(over or {})
        scene = {"bodies": scene_offline.build(c, LEVEL), "config": c, "offline": True}
    s = Mirror(scene=scene, cfg_over=over, seed=seed)
    s.run(1.0)
    h = Hand(s, human, np.random.default_rng(seed))
    c = Check(s, h)
    try:
        ok, note = getattr(c, name)()
    except Exception as e:  # pragma: no cover
        ok, note = False, f"error {e!r}"
    return ok, note, s


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    over = {}
    if "--set" in sys.argv:
        for kv in sys.argv[sys.argv.index("--set") + 1:]:
            if "=" in kv:
                k, v = kv.split("=")
                over[k] = float(v)
    names = [a for a in args if "=" not in a and not a[0].isdigit()] or ["settle", "holds", "rug", "hook", "spear"]
    nh = int(sys.argv[sys.argv.index("--human") + 1]) if "--human" in sys.argv else 0
    for n in names:
        ok, note, s = run(n, over=over)
        print(f"{'PASS' if ok else 'FAIL'} {n} ({s.t:.0f}s): {note}", flush=True)
        if nh and n in ("rug", "hook", "spear", "swing", "cat", "express"):
            wins = sum(run(n, True, 100 + i, over)[0] for i in range(nh))
            print(f"  human {wins}/{nh}", flush=True)


if __name__ == "__main__":
    main()
