#!/usr/bin/env python3
"""Offline MuJoCo mirror of the Cake Too Far room (game 009), for the big physics questions.

Built only from tools/scene.json (exported from the real Session by tools/export_scene.py), in Roblox units and
axes (studs, Y up, gravity -Config.Gravity). It mirrors the client's rules closely, not exactly:
- hand: a free sphere pulled like AlignPosition (spring at HandResponse, capped at HandMaxSpeed and HandForce,
  carrying its own and any welded weight), kept upright like AlignOrientation (HandTorque)
- grab: Rigid = weld, Drag/Long = ball joint at the touched point; Long also steered along the arm, torque capped
  at LongTorque; held props stop colliding with the hand; a moving release throws (ThrowBoost)
- smash: velocity change >= SmashSpeed within the last 3 frames at 60 Hz (held piece exempt); spear: tines poking the cake
  along the fork at >= SpearSpeed weld it, torn off at tine acceleration >= SpearBreakAccel
- lose: the cake touches the floor or rug; win: the cake within MouthReach of the mouth (IK as in IK.luau)
Friction: MuJoCo takes the higher-priority geom's friction, so floor, rug and trolley get priorities and the
combined Roblox values for their usual partners. Variation scales (friction, mass, force) are constructor args.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import mujoco
import numpy as np

HERE = Path(__file__).resolve().parent
UP = np.array([0.0, 1.0, 0.0])


def unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


# ---------------------------------------------------------------- IK (a port of src/shared/Sim/IK.luau)
class IK:
    def __init__(self, c):
        self.hip = np.array([c["HipX"], c["HipY"], c["HipZ"]])
        self.torso = c["TorsoLen"]
        self.upper, self.fore = c["UpperArm"], c["ForeArm"]
        self.arm = (self.upper + self.fore) * c.get("ArmStretch", 1)
        self.side = c["ShoulderSide"]
        self.maxLean = math.radians(c["MaxLean"])
        self.belly = np.array([c["HipX"] - c["BellyForward"], c["HipY"] + c["BellyUp"], c["HipZ"]])
        self.pivot = np.array([c["HipX"] - c["LeanPivotForward"], c["LeanPivotY"], c["HipZ"]])
        self.mouth0 = np.array([c["HipX"] - c["MouthForward"], c["HipY"] + c["MouthUp"], c["HipZ"]])
        self.bellyR = c["BellyR"]
        self.handR = c["HandRadius"]
        self.slack = c["ReachSlack"]

    def lean(self, q, flat, a):
        v = q - self.pivot
        vu = v[1]
        vf = v.dot(flat)
        vp = v - UP * vu - flat * vf
        return self.pivot + (UP * math.cos(a) + flat * math.sin(a)) * vu + (flat * math.cos(a) - UP * math.sin(a)) * vf + vp

    @staticmethod
    def flat_of(to):
        f = np.array([to[0], 0.0, to[2]])
        return np.array([-1.0, 0, 0]) if np.linalg.norm(f) < 1e-4 else unit(f)

    def shoulder_at(self, flat, a):
        return self.lean(self.hip + np.array([0, self.torso, self.side]), flat, a)

    def lean_for(self, hand):
        to = hand - self.hip
        flat = self.flat_of(to)

        def need(a):
            return np.linalg.norm(hand - self.shoulder_at(flat, a)) - self.arm * 0.98

        if need(0) <= 0:
            a = 0.0
        elif need(self.maxLean) > 0:
            a = self.maxLean
        else:
            lo, hi = 0.0, self.maxLean
            for _ in range(14):
                mid = (lo + hi) / 2
                if need(mid) > 0:
                    lo = mid
                else:
                    hi = mid
            a = hi
        dist = np.linalg.norm(to)
        extra = min(max((dist - self.arm * 0.6) / self.arm, 0), 1) * math.radians(12)
        return min(self.maxLean, a + extra), flat

    def back(self, y):
        u = min(max((y - 0.7) / 1.7, 0), 1)
        return self.hip[0] - 2.2 + 2.2 * u * u * (3 - 2 * u)

    def clamp(self, t):
        t = np.array([min(t[0], self.back(t[1])), t[1], min(max(t[2], -4.3), 3.8)], dtype=float)
        for _ in range(2):
            a, f = self.lean_for(t)
            s = self.shoulder_at(f, a)
            off = t - s
            ml = self.arm * self.slack
            if np.linalg.norm(off) > ml:
                dz = min(max(off[2], -ml * 0.95), ml * 0.95)
                flat = np.array([off[0], off[1], 0.0])
                allowed = math.sqrt(max(0.0, ml * ml - dz * dz))
                if np.linalg.norm(flat) > 1e-4:
                    flat = unit(flat) * min(np.linalg.norm(flat), allowed)
                t = s + flat + np.array([0, 0, dz])
        if t[1] < self.handR + 0.02:
            t[1] = self.handR + 0.02
        limitX = self.back(t[1])
        minB = self.bellyR + self.handR + 0.05
        a, f = self.lean_for(t)
        belly = self.lean(self.belly, f, a)
        b = t - belly
        if np.linalg.norm(b) < minB:
            t = belly + (unit(b) if np.linalg.norm(b) > 1e-4 else np.array([-1.0, 0, 0])) * minB
        t[0] = min(t[0], limitX)
        dx, dz = t[0] - belly[0], t[2] - belly[2]
        rest = minB * minB - dx * dx - dz * dz
        if rest > 0 and abs(t[1] - belly[1]) < math.sqrt(rest):
            up = belly[1] + math.sqrt(rest)
            down = belly[1] - math.sqrt(rest)
            t[1] = down if (t[1] < belly[1] and down >= self.handR + 0.02) else up
        return t

    def mouth(self, hand, look):
        a, f = self.lean_for(hand)
        return self.lean(self.mouth0, f, a)

    def arm_pivot(self):
        return self.hip + np.array([0, self.torso + 0.4, self.side])


# ---------------------------------------------------------------- scene -> MJCF
def rb_quat(cf):
    R = np.array(cf[3:12], dtype=float)
    q = np.zeros(4)
    mujoco.mju_mat2Quat(q, R)
    return q, R.reshape(3, 3)


ROTY90 = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], dtype=float)  # maps local Z onto local X (cylinder axis)

PRIORITY = {"Floor": (3, 0.40), "Rug": (2, 0.56), "Castor": (4, 0.07)}  # floor~rug 0.40, rug~table feet 0.56 (Roblox weighted means)
TROLLEY_FRICTION = 0.62


def geom_xml(p, body_pos, gname, fric_scale, dens_scale, contype, conaff):
    q, R = rb_quat(p["cf"])
    pos = np.array(p["cf"][:3]) - body_pos
    sx, sy, sz = p["size"]
    shape = p["shape"]
    if shape == "Cylinder":
        R2 = R @ ROTY90
        q = np.zeros(4)
        mujoco.mju_mat2Quat(q, R2.flatten())
        typ, size = "cylinder", f"{min(sy, sz) / 2} {sx / 2}"
    elif shape == "Ball":
        typ, size = "sphere", f"{min(sx, sy, sz) / 2}"
    else:
        typ, size = "box", f"{sx / 2} {sy / 2} {sz / 2}"
    pri, fr = 0, p["friction"]
    if p["name"] in PRIORITY:
        pri, fr = PRIORITY[p["name"]]
    elif gname.startswith("Trolley"):
        pri, fr = 1, TROLLEY_FRICTION
    fr *= fric_scale
    dens = max(p["density"] * dens_scale, 1e-4)
    return (f'<geom name="{gname}" type="{typ}" size="{size}" pos="{pos[0]} {pos[1]} {pos[2]}" '
            f'quat="{q[0]} {q[1]} {q[2]} {q[3]}" density="{dens}" friction="{fr} 0.005 0.0001" priority="{pri}" '
            f'contype="{contype}" conaffinity="{conaff}" condim="3"/>')


class Mirror:
    def __init__(self, scene=None, friction=1.0, mass=1.0, force=1.0, cfg_over=None, seed=0):
        self.scene = scene or json.loads((HERE / "scene.json").read_text())
        self.cfg = dict(self.scene["config"])
        if cfg_over:
            self.cfg.update(cfg_over)
        self.plane = bool(self.cfg.get("PlaneLock"))
        self.cfg["HandForce"] *= force
        self.cfg["LongTorque"] *= force
        self.rng = np.random.default_rng(seed)
        self.ik = IK(self.cfg)
        if "TableFootFriction" in self.cfg and "GripReachMin" in self.cfg:
            # Roblox's weighted mean for the rug (0.75, weight 1) against the table's felt feet (weight 3)
            PRIORITY["Rug"] = (2, (self.cfg["TableFootFriction"] * 3 + 0.75) / 4)
        self._build(friction, mass)
        self.dt = self.m.opt.timestep
        self.t = 0.0
        self.target = self.hand_pos().copy()
        self.held = None
        self.held_mode = None
        self.held_eq = None
        self.long_sign = 1
        self.long_len = 0.0
        self.long_local = None
        self.state = "play"
        self.events = []
        self.spear_on = False
        self.spear_v = None
        self.touched = False
        self.frame_v = {}
        self.max_dv = {}
        self.smashed = []
        self.look = self.cake_pos()
        self.frame_ctr = 0
        self.slide_t = 0.0
        self.long_total = 0.0
        self.tip_body = np.zeros(3)
        self.axis_body = np.array([1.0, 0, 0])
        self.pull_from = None
        self.fast_for = 0.0
        self.wobble_t = -10.0
        self.flings = 0
        self.cat_t, self.cat_hops = -9.0, 0
        self.train_dir, self.train_wait = 1, 0.0
        self.latch = None  # (tine geom, local pt on tine body, rail geom, local pt on table body, length, t0, x0)
        self.last_tip = None
        self.rails_pass = False
        self.diag = {"jerk": 0.0, "hold": 0.0, "release": "", "moved": 0.0, "latches": 0, "tilt": 0.0, "spear_along": 0.0}
        self.cake_v = None
        self.hooked = None
        self.hooks = 0

    # --- build
    def _build(self, fric, mass):
        xml = [f'<mujoco><option timestep="{1 / 240}" gravity="0 {-self.cfg["Gravity"]} 0" integrator="implicitfast" cone="elliptic"/>',
               '<default><geom solref="0.004 1" solimp="0.95 0.99 0.001"/><equality solref="0.008 1"/></default>',
               "<worldbody>"]
        self.bodies = {}  # body name -> info
        counts = {}
        dyn = []
        for b in self.scene["bodies"]:
            k = b["name"]
            counts[k] = counts.get(k, 0) + 1
            name = k if counts[k] == 1 else f"{k}{counts[k]}"
            static = [p for p in b["parts"] if p["anchored"]]
            moving = [p for p in b["parts"] if not p["anchored"]]
            for i, p in enumerate(static):
                ct, ca = (1, 1) if k == "Chair" else (1, 3 | 4 | 64)
                xml.append(geom_xml(p, np.zeros(3), f"{name}_{p['name']}_{i}", fric, 1.0, ct, ca))
            if moving:
                dyn.append((name, b, moving))
        xml_b = []
        for name, b, moving in dyn:
            bp = np.array(moving[0]["cf"][:3])
            ct, ca = (2, 2) if name == "Hand" else (1, 3)
            gs = [geom_xml(p, bp, f"{name}_{p['name']}_{i}", fric, mass if name != "Hand" else 1.0, ct, ca) for i, p in enumerate(moving)]
            site = ""
            if b.get("rope"):
                r = b["rope"]
                sp = np.array(r["b"]) - bp
                site = f'<site name="{name}_ropeB" pos="{sp[0]} {sp[1]} {sp[2]}"/>'
                xml.append(f'<site name="{name}_ropeA" pos="{r["a"][0]} {r["a"][1]} {r["a"][2]}"/>')
            if self.plane:
                # the one play plane (Plane.luau): slide in x and y, turn about z only
                joints = (f'<joint name="{name}_j" type="slide" axis="1 0 0"/><joint name="{name}_jy" type="slide" axis="0 1 0"/>'
                          f'<joint name="{name}_jr" type="hinge" axis="0 0 1"/>')
            else:
                joints = f'<freejoint name="{name}_j"/>'
            xml_b.append(f'<body name="{name}" pos="{bp[0]} {bp[1]} {bp[2]}">{joints}{"".join(gs)}{site}</body>')
            self.bodies[name] = {"kind": b["kind"], "grab": b.get("grab"), "breakable": b.get("breakable"), "parts": moving, "rope": b.get("rope")}
        xml += xml_b
        xml.append("</worldbody><tendon>")
        for name, info in self.bodies.items():
            if info["rope"]:
                xml.append(f'<spatial name="{name}_rope" limited="true" range="0 {info["rope"]["length"]}" width="0.03"><site site="{name}_ropeA"/><site site="{name}_ropeB"/></spatial>')
        xml.append("</tendon><equality>")
        for name, info in self.bodies.items():
            if info["grab"]:
                xml.append(f'<weld name="w_{name}" body1="Hand" body2="{name}" active="false"/>')
                xml.append(f'<connect name="c_{name}" body1="Hand" body2="{name}" anchor="0 0 0" active="false"/>')
        if "Fork" in self.bodies and "Cake" in self.bodies:
            xml.append('<weld name="spear" body1="Fork" body2="Cake" active="false"/>')
        xml.append("</equality></mujoco>")
        self.xml = "\n".join(xml)
        self.m = mujoco.MjModel.from_xml_string(self.xml)
        self.d = mujoco.MjData(self.m)
        mujoco.mj_forward(self.m, self.d)
        self.bid = {n: mujoco.mj_name2id(self.m, mujoco.mjtObj.mjOBJ_BODY, n) for n in self.bodies}
        self.geoms_of = {n: [g for g in range(self.m.ngeom) if self.m.geom_bodyid[g] == self.bid[n]] for n in self.bodies}
        gname = lambda g: mujoco.mj_id2name(self.m, mujoco.mjtObj.mjOBJ_GEOM, g)
        self.floor_geoms = {g for g in range(self.m.ngeom) if gname(g).startswith("Room_Floor")} | set(self.geoms_of.get("Rug", []))
        self.cake_geoms = set(self.geoms_of["Cake"])
        self.tine_geoms = {g for g in self.geoms_of["Fork"] if "Tines" in gname(g)}
        self.hand_geom = self.geoms_of["Hand"][0]
        self.gname = gname
        self.new_rules = "GripReachMin" in self.cfg
        self.rails_pass = False
        self.held = None
        self._collide_bits()
        # rest frames of each body's first part (for the long axis)
        self.part0_R = {n: rb_quat(info["parts"][0]["cf"])[1] for n, info in self.bodies.items()}

    # --- state helpers
    def jadr(self, n):
        j = self.m.body_jntadr[self.bid[n]]
        return self.m.jnt_qposadr[j], self.m.jnt_dofadr[j]

    def pos(self, n):
        return self.d.xpos[self.bid[n]].copy()

    def com(self, n):
        return self.d.xipos[self.bid[n]].copy()

    def R(self, n):
        return self.d.xmat[self.bid[n]].reshape(3, 3).copy()

    def vel(self, n):
        v = np.zeros(6)
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, self.bid[n], v, 0)
        return v[3:].copy()

    def angvel(self, n):
        v = np.zeros(6)
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, self.bid[n], v, 0)
        return v[:3].copy()

    def set_vel(self, n, v):
        _, da = self.jadr(n)
        if self.plane:
            self.d.qvel[da:da + 2] = v[:2]
        else:
            self.d.qvel[da:da + 3] = v

    def hand_pos(self):
        return self.pos("Hand")

    def cake_pos(self):
        # the Cake part's centre (the body frame sits on it)
        return self.pos("Cake")

    def mouth(self):
        return self.ik.mouth(self.hand_pos(), self.look)

    def plane_mouth(self):
        m = self.mouth()
        if self.plane:
            m[2] = self.cfg["PlaneZ"]
        return m

    # --- the forgiving catch (a port of Session.StepHook): tines touching a rail or the lip from behind latch on
    # with a rope (pull only); it lets go on a push (slack), a lift, or a let-go. Moving away, tines pass rails.
    def fork_tip(self):
        if self.held != "Fork":
            return None
        return self.pos("Fork") + self.R("Fork") @ self.tip_body

    def _step_hook(self, fdt):
        if "Table" not in self.bodies:
            return None
        c = self.cfg
        holding = self.held == "Fork"
        tip = self.fork_tip()
        heading = 0
        if tip is not None and self.last_tip is not None:
            out = np.sign(tip[0] - self.ik.hip[0]) or -1.0
            vx = (tip[0] - self.last_tip[0]) / fdt * out
            heading = 1 if vx > 0.6 else (-1 if vx < -0.6 else 0)
        self.last_tip = tip
        if not holding:
            self.armed = True
        elif not getattr(self, "armed", True) and heading > 0:
            self.rearm = getattr(self, "rearm", 0.0) + fdt
            if self.rearm >= 0.15:
                self.armed = True
        passing = holding and heading > 0 and self.latch is None
        if passing != self.rails_pass:
            self.rails_pass = passing
            self._collide_bits()
        tb = self.bid["Table"]
        if self.latch:
            tg, tl, rg, rl, L, t0, x0 = self.latch
            a = self.d.geom_xpos[tg] + self.d.geom_xmat[tg].reshape(3, 3) @ tl
            b = self.pos("Table") + self.R("Table") @ rl
            gap = float(np.linalg.norm(a - b))
            rtop = self.d.geom_xpos[rg][1] + self.m.geom_size[rg][1]
            lifted = a[1] > rtop + c["CatchLift"]
            spent = abs(self.pos("Table")[0] - x0) >= c.get("PullStroke", 99)
            if not holding or lifted or spent or gap < L - c["CatchSlack"]:
                self.diag["release"] = "let go" if not holding else ("stroke done" if spent else ("lift" if lifted else "push"))
                self.diag["hold"] = self.t - t0
                self.diag["moved"] = self.pos("Table")[0] - x0
                if self.diag["moved"] >= 0.3:
                    self.pulls = getattr(self, "pulls", 0) + 1
                self.latch = None
                self.armed, self.rearm = False, 0.0
        hk = None
        if holding:
            for i in range(self.d.ncon):
                ct = self.d.contact[i]
                for g1, g2 in ((ct.geom1, ct.geom2), (ct.geom2, ct.geom1)):
                    nm = self.gname(g2)
                    if g1 in self.tine_geoms and nm.startswith("Table_") and ("Rail" in nm or "Lip" in nm):
                        rp = self.d.geom_xpos[g2]
                        tpos = self.d.geom_xpos[g1]
                        Rr = self.d.geom_xmat[g2].reshape(3, 3)
                        half = self.m.geom_size[g2]
                        thin = Rr[:, 0] if half[0] < half[2] else Rr[:, 2]
                        inward = thin if (self.pos("Table") - rp).dot(thin) >= 0 else -thin
                        if (tpos - rp).dot(inward) > 0:
                            hk = "rail" if "Rail" in nm else (hk or "lip")
                            if self.latch is None and heading <= 0 and getattr(self, "armed", True):
                                cp = np.array(ct.pos)
                                tl = self.d.geom_xmat[g1].reshape(3, 3).T @ (cp - tpos)
                                rl = self.R("Table").T @ (cp - self.pos("Table"))
                                self.latch = (g1, tl, g2, rl, 0.05, self.t, self.pos("Table")[0])
                                piv = self.ik.arm_pivot()
                                piv[2] = self.hand_pos()[2]
                                self.pull_from = float(np.linalg.norm(self.hand_pos() - piv))
                                self.diag["latches"] += 1
        if self.latch:
            hk = hk or "rail"
        return hk

    def _step_carry(self, fdt):
        """Session.StepCarry: things ride the table, train or rug they stand on."""
        c = self.cfg
        k = 1 - math.exp(-c["CarryGrip"] * fdt)
        done = set()  # each thing rides only what it stands on: the table before the rug under it
        for host in ("Table", "Train", "Rug"):
            if host not in self.bodies:
                continue
            hv, hp = self.vel(host)[0], self.pos(host)
            go = not (abs(hv) < 0.15 or abs(hv) > c["PullFlingSpeed"] * (1.7 if self.held == "Rug" else 1) or self.R(host)[1, 1] < 0.94)
            p0 = self.bodies[host]["parts"][0]["size"]
            top = hp[1] + p0[1] / 2
            for n, info in self.bodies.items():
                if info["kind"] not in ("Cake", "Plate", "Saucer", "Teacup") or n == self.held or n in done or not self._alive(n):
                    continue
                if n == "Cake" and self.spear_on:
                    continue
                q, v = self.pos(n), self.vel(n)
                if abs(q[0] - hp[0]) <= p0[0] / 2 and top - 0.1 < q[1] < top + 3.7:
                    done.add(n)
                    if not go or abs(v[1]) >= 2:
                        continue
                    v = v.copy()
                    v[0] += (hv - v[0]) * k
                    self.set_vel(n, v)

    def _step_yank(self, fdt):
        """Session.StepYank: a fast pull wobbles the cake, a hard yank flings it."""
        if "Table" not in self.bodies:
            return
        c = self.cfg
        if np.linalg.norm(self.cake_pos() - self.pos("Table")) > c["TableW"]:
            self.fast_for = 0.0
            return
        v = self.vel("Table")
        speed = float(np.hypot(v[0], v[1]))
        qa, da = self.jadr("Cake")
        if speed > c["PullWobbleSpeed"]:
            k = min(max((speed - c["PullWobbleSpeed"]) / max(c["PullFlingSpeed"] - c["PullWobbleSpeed"], 0.1), 0), 1)
            if self.plane:
                self.d.qvel[da + 2] = math.sin(self.t * 22) * (2 + 6 * k)
            self.wobble_t = self.t
        if speed > c["PullFlingSpeed"] * (1.7 if self.held == "Rug" else 1):
            self.fast_for += fdt
            if self.fast_for >= c["PullFlingTime"]:
                self.fast_for = 0.0
                back = -1 if v[0] >= 0 else 1
                self.set_vel("Cake", np.array([back * (2 + speed * 0.4), 9 + speed * 0.6, 0]))
                if self.plane:
                    self.d.qvel[da + 2] = back * 9
                self.flings += 1
                self.events.append(("fling", self.t))
        else:
            self.fast_for = 0.0

    def _latch_force(self):
        if not self.latch:
            return
        tg, tl, rg, rl, L, _, _ = self.latch
        a = self.d.geom_xpos[tg] + self.d.geom_xmat[tg].reshape(3, 3) @ tl
        b = self.pos("Table") + self.R("Table") @ rl
        dvec = b - a
        dist = float(np.linalg.norm(dvec))
        if dist <= L:
            return
        u = dvec / dist
        fb, tb = self.bid["Fork"], self.bid["Table"]
        va = np.zeros(6)
        vb = np.zeros(6)
        # rope: stiff spring plus damping along the rope, only when taut
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, fb, va, 0)
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, tb, vb, 0)
        rel = float((vb[3:] - va[3:]).dot(u))
        F = max(0.0, 6000 * (dist - L) + 60 * rel) * u
        for bid, pt, f in ((fb, a, F), (tb, b, -F)):
            self.d.xfrc_applied[bid, :3] += f
            self.d.xfrc_applied[bid, 3:] += np.cross(pt - self.d.xipos[bid], f)

    def mass(self, n):
        return float(self.m.body_mass[self.bid[n]])

    # --- control
    def set_target(self, p):
        self.target = self.ik.clamp(np.array(p, dtype=float))
        if self.plane:
            self.target[2] = self.cfg["PlaneZ"]

    def tip_len(self):
        """Distance from the hand to the held long object's far end along its axis (Rig.TipLength)."""
        return self.long_len

    def set_tip_target(self, p):
        """Aim mode for a held long object (as Rig.SetTipTarget): the cursor is where the TIP should go; the hand
        goes on the line from the shoulder pivot to it, the object's length short of it."""
        p = np.array(p, dtype=float)
        piv = self.ik.arm_pivot()
        piv[2] = p[2]
        d = p - piv
        dist = float(np.linalg.norm(d))
        u = d / max(dist, 1e-6)
        c = self.cfg
        if "GripReachMin" not in c:  # v169: no sliding grip
            r = max(dist - self.long_len, 0.8)
            self.set_target(piv + u * r)
            return
        rmin = c["GripReachMin"]
        far = self.ik.clamp(piv + u * 30)
        if self.plane:
            far[2] = c["PlaneZ"]
        rmax = max(rmin + 0.5, float(np.linalg.norm(far - piv)) - 0.3)
        step_dt = min(max(self.t - self.slide_t, 0), 0.1)
        self.slide_t = self.t
        pull_from = self.pull_from if self.latch else None
        if self.long_total > 0 and pull_from is None:
            want = self.long_len
            r = dist - self.long_len
            if r < rmin:
                want = dist - rmin
            elif r > rmax:
                want = dist - rmax
            want = min(max(want, c["ForkHeadL"] + 0.5), self.long_total - 0.2)
            stp = c["GripSlideSpeed"] * step_dt
            new = self.long_len + min(max(want - self.long_len, -stp), stp)
            if abs(new - self.long_len) > 1e-4:
                self.long_len = new
                # the grab point moves along the body's long axis, the tip stays put
                eid = self.held_eq
                self.m.eq_data[eid][3:6] = self.tip_body - self.axis_body * self.long_sign * new
        r = min(max(dist - self.long_len, 0.8), rmax)
        if pull_from is not None:
            r = max(r, pull_from - c.get("PullStroke", 3.0))
        self.set_target(piv + u * r)

    def _apply_controls(self):
        c = self.cfg
        h = self.bid["Hand"]
        self.d.xfrc_applied[:] = 0
        if "Train" in self.bodies:  # a motor with a limited pull: to and fro, a pause at each end
            x = self.pos("Train")[0]
            far, near = c.get("TrainFar", -7.5), c.get("TrainNear", -2.0)
            if self.train_wait > 0:
                self.train_wait -= self.dt
                want = 0.0
            else:
                want = self.train_dir * c.get("TrainSpeed", 1.5)
                if (self.train_dir > 0 and x >= near) or (self.train_dir < 0 and x <= far):
                    self.train_dir = -self.train_dir
                    self.train_wait = c.get("TrainPause", 1.5)
            m = self.mass("Train")
            f = m * (want - self.vel("Train")[0]) * 30
            lim = c.get("TrainForce", 250)
            self.d.xfrc_applied[self.bid["Train"], 0] += max(-lim, min(lim, f))
        if c.get("Gust") and "Table" in self.bodies:
            if self.t % c.get("GustEvery", 7) > c.get("GustEvery", 7) - c.get("GustLen", 1.5):
                self.d.xfrc_applied[self.bid["Table"], 0] -= self.mass("Table") * c["Gust"]
        R_ = c["HandResponse"]
        p = self.hand_pos()
        v = self.vel("Hand")
        e = self.target - p
        vdes = R_ * e
        sp = np.linalg.norm(vdes)
        if sp > c["HandMaxSpeed"]:
            vdes *= c["HandMaxSpeed"] / sp
        m = self.mass("Hand") + (self.mass(self.held) if self.held and self.held_mode == "Rigid" else 0)
        F = m * R_ * (vdes - v) + m * self.cfg["Gravity"] * UP
        fn = np.linalg.norm(F)
        if fn > c["HandForce"]:
            F *= c["HandForce"] / fn
        self.d.xfrc_applied[h, :3] = F
        # keep the hand upright (AlignOrientation, responsiveness 30)
        self._orient(h, np.eye(3), self.R("Hand"), 30, c["HandTorque"], extra=self.held if self.held_mode == "Rigid" else None)
        if self.new_rules:
            self._latch_force()
        if self.held and self.held_mode == "Long":
            if self.plane:
                # in the plane (Rig.frameAlong with a normal): long axis in the plane, depth axis kept on +-Z
                x = self.long_dir().copy()
                x[2] = 0
                x = unit(x) if np.linalg.norm(x) > 1e-4 else np.array([-1.0, 0, 0])
                zc = (self.R(self.held) @ self.long_local)[:, 2]
                n = np.array([0, 0, 1.0 if zc[2] >= 0 else -1.0])
                want = np.column_stack([x, unit(np.cross(n, x)), n])
            else:
                want = self._frame_along(self.long_dir())
            cur = self.R(self.held) @ self.long_local
            self._orient(self.bid[self.held], want, cur, c["LongResponse"], c["LongTorque"], about=self.hand_pos())

    def _arm_dir(self):
        hp = self.hand_pos()
        piv = self.ik.arm_pivot()
        piv[2] = hp[2]  # flat in depth, as Rig.ArmDir
        d = hp - piv
        return np.array([-1.0, 0, 0]) if np.linalg.norm(d) < 0.5 else unit(d)

    def long_dir(self):
        hp = self.hand_pos()
        piv = self.ik.arm_pivot()
        piv[2] = hp[2]
        dist = float(np.linalg.norm(hp - piv))
        d = self._arm_dir() * self.long_sign
        a = math.radians(self.cfg.get("LongDroop", 0)) * min(max((dist - 2) / 4.5, 0), 1)
        down = np.array([0, -1.0, 0])
        perp = down - d * down.dot(d)
        if np.linalg.norm(perp) < 1e-3 or a <= 0:
            return d
        return unit(d * math.cos(a) + unit(perp) * math.sin(a))

    @staticmethod
    def _frame_along(x):
        up = UP if abs(x.dot(UP)) <= 0.97 else np.array([0, 0, 1.0])
        z = unit(np.cross(x, up))
        y = unit(np.cross(z, x))
        return np.column_stack([x, y, z])

    def _orient(self, bid, want, cur, resp, maxT, extra=None, about=None):
        Rerr = want @ cur.T
        q = np.zeros(4)
        mujoco.mju_mat2Quat(q, Rerr.flatten())
        if q[0] < 0:
            q = -q
        ang = 2 * math.acos(min(1.0, q[0]))
        axis = unit(q[1:]) if ang > 1e-6 else np.zeros(3)
        vv = np.zeros(6)
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, bid, vv, 0)
        w = vv[:3]

        def tensor(b, about):
            Ri = self.d.ximat[b].reshape(3, 3)
            I = Ri @ np.diag(self.m.body_inertia[b]) @ Ri.T
            r = self.d.xipos[b] - about
            return I + float(self.m.body_mass[b]) * (float(r.dot(r)) * np.eye(3) - np.outer(r, r))

        piv = about if about is not None else self.d.xipos[bid]
        inert = tensor(bid, piv)
        if extra:
            inert = inert + tensor(self.bid[extra], piv)
        tau = inert @ (resp * (resp * ang * axis - w))
        tn = np.linalg.norm(tau)
        if tn > maxT:
            tau *= maxT / tn
        self.d.xfrc_applied[bid, 3:] += tau

    # --- grabbing
    def _set_hand_collide(self, n, on):
        self._collide_bits()

    def _collide_bits(self):
        """Who touches whom, as the client's NoCollisionConstraints and collision groups decide (contype/conaffinity
        bits: 1 props, 2 hand, 4 tines, 16 table rails and lip, 32 rug, 64 the rest of the fork)."""
        if not self.new_rules:
            for n in self.bodies:
                if n != "Hand":
                    for g in self.geoms_of[n]:
                        self.m.geom_conaffinity[g] = 1 if n == self.held else 3
            return
        fork_held = self.held == "Fork"
        ghost = getattr(self, "ghost", False)  # hooked: the fork and the hand pass the things on the table
        riders = ("Cake", "Plate", "Saucer", "Teacup", "Basket")
        for n in self.bodies:
            for g in self.geoms_of[n]:
                name = self.gname(g)
                hand_bit = 0 if (n == self.held) else 2
                if n == "Hand":
                    ct, ca = 2, 2
                elif n == "Fork":
                    if g in self.tine_geoms:
                        ct, ca = 4, 1 | hand_bit | (0 if self.rails_pass else 16)
                    else:
                        ct, ca = 64, 1 | hand_bit
                elif n == "Rug":
                    ct, ca = 32, 1 | 4 | 64  # the hand passes through the rug
                elif n == "Table" and ("Rail" in name or "Lip" in name):
                    ct, ca = 16, 1 | hand_bit | 64
                else:
                    ct, ca = 1, 1 | hand_bit | 32 | (4 if True else 0) | 64
                if n == "Fork" and not getattr(self, "fork_taken", False):
                    ct, ca = 0, 0  # in its stand
                if ghost:
                    if n in ("Fork", "Hand"):
                        ca &= ~1
                    elif self.bodies[n]["kind"] in riders:
                        ca &= ~(2 | 4 | 64)
                self.m.geom_contype[g], self.m.geom_conaffinity[g] = ct, ca

    def candidate(self):
        if self.held:
            return None, None, None
        best = (None, None, None)
        bd = self.cfg["GrabRadius"]
        bonus = self.cfg.get("LongGrabBonus", 0.0)
        ft = np.zeros(6)
        for n, info in self.bodies.items():
            if not info["grab"] or n == "Hand" or not self._alive(n):
                continue
            b = bonus if info["grab"] == "Long" else 0.0
            for g in self.geoms_of[n]:
                dist = mujoco.mj_geomDistance(self.m, self.d, self.hand_geom, g, bd + b + 0.01, ft) - b
                if dist <= bd:
                    bd = dist
                    best = (n, g, ft[3:6].copy())
        return best

    def grab(self):
        if self.held:
            return True
        n, g, pt = self.candidate()
        if not n:
            return False
        mode = self.bodies[n]["grab"]
        hb, ob = self.bid["Hand"], self.bid[n]
        hp, hR = self.hand_pos(), self.R("Hand")
        op, oR = self.pos(n), self.R(n)
        if mode == "Rigid":
            eid = mujoco.mj_name2id(self.m, mujoco.mjtObj.mjOBJ_EQUALITY, f"w_{n}")
            rel_p = hR.T @ (op - hp)
            rel_R = hR.T @ oR
            q = np.zeros(4)
            mujoco.mju_mat2Quat(q, rel_R.flatten())
            data = self.m.eq_data[eid]
            data[:] = 0
            data[0:3] = 0  # anchor on body2
            data[3:6] = rel_p
            data[6:10] = q
            data[10] = 1
        else:
            eid = mujoco.mj_name2id(self.m, mujoco.mjtObj.mjOBJ_EQUALITY, f"c_{n}")
            data = self.m.eq_data[eid]
            data[:] = 0
            data[0:3] = 0
            data[3:6] = oR.T @ (pt - op)
            if mode == "Long":
                # the long axis: the body's first part's X axis, in body coordinates (body frame = world at spawn)
                axis_body = self.part0_R[n][:, 0]
                # body orientation at spawn is identity, so body-local axis = spawn world axis
                frame0 = self._frame_along(axis_body)
                self.long_local = frame0
                cur_axis = oR @ axis_body
                mid = self.com(n)
                self.long_sign = 1 if n == "Fork" or cur_axis.dot(mid - pt) >= 0 else -1
                # the length from the grab point to the far end (the tip) along the axis
                ext, back = [], []
                for g in self.geoms_of[n]:
                    al = float((self.d.geom_xpos[g] - pt).dot(cur_axis * self.long_sign))
                    ext.append(al + float(np.max(self.m.geom_size[g])))
                    back.append(-al + float(np.max(self.m.geom_size[g])))
                self.long_len = max(ext)
                self.axis_body = axis_body
                grab_body = oR.T @ (pt - op)
                self.tip_body = grab_body + axis_body * self.long_sign * self.long_len
                self.long_total = (self.long_len + max(back)) if "GripReachMin" in self.cfg else 0.0
        self.d.eq_active[eid] = 1
        self.held, self.held_mode, self.held_eq = n, mode, eid
        self._set_hand_collide(n, False)
        self.touched = True
        if n == "Cake" and self.spear_on:
            self._unspear()
        return True

    def release(self):
        if not self.held:
            return
        n = self.held
        self.d.eq_active[self.held_eq] = 0
        self._set_hand_collide(n, True)
        if self.held_mode == "Rigid" and self._alive(n):
            v = self.vel("Hand")
            sp = float(np.linalg.norm(v))
            if sp >= self.cfg.get("ThrowMin", 0):
                v = v / max(sp, 1e-6) * min(sp * self.cfg["ThrowBoost"], self.cfg.get("ThrowMax", 1e9))
            self.set_vel(n, v)
        self.held = self.held_mode = self.held_eq = None

    def _alive(self, n):
        return n not in self.smashed

    # --- spear
    def _spear_check(self):
        if self.spear_on or self.state != "play":
            return
        for i in range(self.d.ncon):
            c = self.d.contact[i]
            g1, g2 = c.geom1, c.geom2
            if (g1 in self.tine_geoms and g2 in self.cake_geoms) or (g2 in self.tine_geoms and g1 in self.cake_geoms):
                tine = g1 if g1 in self.tine_geoms else g2
                v = np.zeros(6)
                mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_GEOM, tine, v, 0)
                vc = np.zeros(6)
                mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_BODY, self.bid["Cake"], vc, 0)
                axis = self.R("Fork") @ self.part0_R["Fork"][:, 0]
                along = abs((v[3:] - vc[3:]).dot(axis))
                self.diag["spear_along"] = max(self.diag.get("spear_along", 0.0), along)
                if along >= self.cfg["SpearSpeed"]:
                    eid = mujoco.mj_name2id(self.m, mujoco.mjtObj.mjOBJ_EQUALITY, "spear")
                    fR, fp = self.R("Fork"), self.pos("Fork")
                    cR, cp = self.R("Cake"), self.pos("Cake")
                    q = np.zeros(4)
                    mujoco.mju_mat2Quat(q, (fR.T @ cR).flatten())
                    data = self.m.eq_data[eid]
                    data[:] = 0
                    data[3:6] = fR.T @ (cp - fp)
                    data[6:10] = q
                    data[10] = 1
                    self.d.eq_active[eid] = 1
                    self.spear_on = True
                    self.spear_v = None
                    self.events.append(("spear", self.t))
                    return

    def _unspear(self):
        eid = mujoco.mj_name2id(self.m, mujoco.mjtObj.mjOBJ_EQUALITY, "spear")
        self.d.eq_active[eid] = 0
        self.spear_on = False
        self.events.append(("unspear", self.t))

    def tine_vel(self):
        g = next(iter(self.tine_geoms))
        v = np.zeros(6)
        mujoco.mj_objectVelocity(self.m, self.d, mujoco.mjtObj.mjOBJ_GEOM, g, v, 0)
        return v[3:].copy()

    # --- rules (60 Hz frames, like Heartbeat)
    def cake_on_floor(self):
        if self.cake_pos()[1] < -4:
            return True
        for i in range(self.d.ncon):
            c = self.d.contact[i]
            if (c.geom1 in self.cake_geoms and c.geom2 in self.floor_geoms) or (c.geom2 in self.cake_geoms and c.geom1 in self.floor_geoms):
                if c.dist < 0.02:
                    return True
        return False

    def _frame(self, fdt):
        c = self.cfg
        if self.held == "Fork" and not getattr(self, "fork_taken", False):
            self.fork_taken = True
            self.ghost_t = self.t + 0.6
            self._collide_bits()
        if getattr(self, "latch", None):
            self.ghost_t = self.t
        want = self.t - getattr(self, "ghost_t", -9) < c.get("GhostAfter", 0.5)
        if want != getattr(self, "ghost", False):
            self.ghost = want
            self._collide_bits()
        if "Cat" in self.bodies and self.held == "Fork" and self.t - self.cat_t > c.get("CatRest", 0.8):
            cg = set(self.geoms_of["Cat"])
            for i in range(self.d.ncon):
                ct = self.d.contact[i]
                if (ct.geom1 in self.tine_geoms and ct.geom2 in cg) or (ct.geom2 in self.tine_geoms and ct.geom1 in cg):
                    self.cat_t = self.t
                    self.cat_hops += 1
                    self.set_vel("Cat", np.array([c.get("CatHopX", 8), c.get("CatHopY", 13), 0]))
                    break
        # look at the hand while working, at the cake when resting
        hand = self.hand_pos()
        want = hand if (self.held or np.linalg.norm(hand - self.ik.hip) >= 3.6) else self.cake_pos()
        self.look = self.look + (want - self.look) * 0.15
        # smash watch
        for n, info in self.bodies.items():
            if info["breakable"] and self._alive(n):
                v = self.vel(n)
                hist = self.frame_v.get(n) or [v]
                # the impact over the last 3 frames (50 ms): a bounce can split it across frames
                dv = max(float(np.linalg.norm(v - o)) for o in hist)
                self.frame_v[n] = ([v] + hist)[:3]
                if self.t >= c["SmashGrace"] and n != self.held:
                    self.max_dv[n] = max(self.max_dv.get(n, 0.0), dv)
                    if dv >= c["SmashSpeed"]:
                        self._smash(n)
        # spear tear-off
        if self.spear_on:
            v = self.tine_vel()
            if self.spear_v is not None and np.linalg.norm(v - self.spear_v) / fdt >= c["SpearBreakAccel"]:
                self._unspear()
            self.spear_v = v
        hk = None
        if self.new_rules:
            hk = self._step_hook(fdt)
        elif self.held == "Fork":
            gname = self.gname
            for i in range(self.d.ncon):
                ct = self.d.contact[i]
                for a, b in ((ct.geom1, ct.geom2), (ct.geom2, ct.geom1)):
                    if a in self.tine_geoms and gname(b).startswith("Table_") and ("Rail" in gname(b) or "Lip" in gname(b)):
                        hk = "rail" if "Rail" in gname(b) else "lip"
        if self.new_rules and "PullFlingSpeed" in c and self.held != "Cake" and not self.spear_on:
            self._step_yank(fdt)
        if c.get("CarryGrip"):
            self._step_carry(fdt)
        # diagnostics (as Session.StepDiag)
        v = self.vel("Cake")
        if self.cake_v is not None:
            self.diag["jerk"] = max(self.diag["jerk"], float(np.linalg.norm(v - self.cake_v)) / fdt)
        self.cake_v = v
        up = self.R("Table" if "Table" in self.bodies else ("Basket" if "Basket" in self.bodies else ("Train" if "Train" in self.bodies else "Cake")))[:, 1]
        self.diag["tilt"] = max(self.diag["tilt"], math.degrees(math.acos(min(1.0, max(-1.0, up[1])))))
        if hk and not self.hooked:
            self.hooks += 1
            self.events.append(("hook", hk, self.t))
        self.hooked = hk
        if self.state == "play":
            if self.cake_on_floor():
                self.state = "lost"
                self.events.append(("lost", self.t))
                self.release()
            elif np.linalg.norm(self.cake_pos() - self.plane_mouth()) <= (self.cfg["MouthReachFork"] if self.spear_on else self.cfg["MouthReach"]):
                self.state = "won"
                self.events.append(("won", self.t))

    def _smash(self, n):
        if self.held == n:
            self.release()
        self.smashed.append(n)
        self.events.append(("smash", n, self.t))
        # park it out of the way (shards are not simulated)
        qa, da = self.jadr(n)
        if self.plane:
            self.d.qpos[qa:qa + 2] = [60 + 3 * len(self.smashed) - self.m.body_pos[self.bid[n]][0], 5]
            self.d.qvel[da:da + 3] = 0
        else:
            self.d.qpos[qa:qa + 3] = [60 + 3 * len(self.smashed), 5, 40]
            self.d.qvel[da:da + 6] = 0
        for g in self.geoms_of[n]:
            self.m.geom_contype[g] = 0
            self.m.geom_conaffinity[g] = 0

    def _holster(self):
        """The fork waits in its stand until it's taken."""
        if getattr(self, "fork_taken", False) or self.held == "Fork":
            return
        qa, da = self.jadr("Fork")
        self.d.qpos[qa:qa + 3] = 0
        self.d.qvel[da:da + 3] = 0

    def step(self, n=1):
        for _ in range(n):
            self._holster()
            self._apply_controls()
            mujoco.mj_step(self.m, self.d)
            self.t += self.dt
            self._spear_check()
            self.frame_ctr += 1
            if self.frame_ctr % 4 == 0:
                self._frame(4 * self.dt)

    def run(self, seconds):
        self.step(int(round(seconds / self.dt)))

    # --- the scripted hand (a port of Driver.luau)
    def move_to(self, pos, speed=12.0, timeout=8.0):
        t0 = self.t
        start = self.target.copy()
        pos = np.array(pos, dtype=float)
        dist = float(np.linalg.norm(pos - start))
        travel = 0.0
        while self.t - t0 < timeout:
            travel = min(dist, travel + speed * 4 * self.dt)
            raw = start + (pos - start) * (travel / dist if dist > 1e-3 else 1)
            self.set_target(raw)
            self.step(4)
            if travel >= dist and np.linalg.norm(self.hand_pos() - self.target) < 0.6:
                return True
        return False

    def wait_until(self, pred, timeout):
        t0 = self.t
        while self.t - t0 < timeout:
            if pred():
                return True
            self.step(4)
        return pred()

    def within(self):
        c = self.cake_pos()
        return float(np.linalg.norm(self.ik.clamp(c) - c)) < 0.8
