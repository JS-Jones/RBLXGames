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
        self.arm = self.upper + self.fore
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

    def clamp(self, t):
        t = np.array([min(t[0], self.hip[0] + 0.6), t[1], min(max(t[2], -4.3), 3.8)], dtype=float)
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
        limitX = self.hip[0] + 0.6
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

PRIORITY = {"Floor": (3, 0.40), "Rug": (2, 0.56)}  # floor~rug 0.40, rug~table feet 0.56 (Roblox weighted means)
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
        self.cfg["HandForce"] *= force
        self.cfg["LongTorque"] *= force
        self.rng = np.random.default_rng(seed)
        self.ik = IK(self.cfg)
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
                ct, ca = (1, 1) if k == "Chair" else (1, 3)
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
            xml_b.append(f'<body name="{name}" pos="{bp[0]} {bp[1]} {bp[2]}"><freejoint name="{name}_j"/>{"".join(gs)}{site}</body>')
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
        _, da = self.jadr(n)
        return self.d.qvel[da:da + 3].copy()

    def hand_pos(self):
        return self.pos("Hand")

    def cake_pos(self):
        # the Cake part's centre (the body frame sits on it)
        return self.pos("Cake")

    def mouth(self):
        return self.ik.mouth(self.hand_pos(), self.look)

    def mass(self, n):
        return float(self.m.body_mass[self.bid[n]])

    # --- control
    def set_target(self, p):
        self.target = self.ik.clamp(np.array(p, dtype=float))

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
        r = max(dist - self.long_len, 0.8)
        self.set_target(piv + (d / max(dist, 1e-6)) * r)

    def _apply_controls(self):
        c = self.cfg
        h = self.bid["Hand"]
        self.d.xfrc_applied[:] = 0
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
        if self.held and self.held_mode == "Long":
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
        dof = self.m.body_dofadr[bid]
        w_local = self.d.qvel[dof + 3:dof + 6]
        Rb = self.d.xmat[bid].reshape(3, 3)
        w = Rb @ w_local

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
        for g in self.geoms_of[n]:
            self.m.geom_conaffinity[g] = 3 if on else 1

    def candidate(self):
        if self.held:
            return None, None, None
        best = (None, None, None)
        bd = self.cfg["GrabRadius"]
        ft = np.zeros(6)
        for n, info in self.bodies.items():
            if not info["grab"] or n == "Hand" or not self._alive(n):
                continue
            for g in self.geoms_of[n]:
                dist = mujoco.mj_geomDistance(self.m, self.d, self.hand_geom, g, bd + 0.01, ft)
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
                self.long_sign = 1 if cur_axis.dot(mid - pt) >= 0 else -1
                # the length from the grab point to the far end (the tip) along the axis
                ext = []
                for g in self.geoms_of[n]:
                    ext.append(float((self.d.geom_xpos[g] - pt).dot(cur_axis * self.long_sign)) + float(np.max(self.m.geom_size[g])))
                self.long_len = max(ext)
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
            _, da = self.jadr(n)
            self.d.qvel[da:da + 3] = self.vel("Hand") * self.cfg["ThrowBoost"]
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
        if self.held == "Fork":
            gname = lambda g: mujoco.mj_id2name(self.m, mujoco.mjtObj.mjOBJ_GEOM, g)
            for i in range(self.d.ncon):
                ct = self.d.contact[i]
                for a, b in ((ct.geom1, ct.geom2), (ct.geom2, ct.geom1)):
                    if a in self.tine_geoms and gname(b).startswith("Table_") and ("Rail" in gname(b) or "Lip" in gname(b)):
                        hk = "rail" if "Rail" in gname(b) else "lip"
        if hk and not self.hooked:
            self.hooks += 1
            self.events.append(("hook", hk, self.t))
        self.hooked = hk
        if self.state == "play":
            if self.cake_on_floor():
                self.state = "lost"
                self.events.append(("lost", self.t))
                self.release()
            elif np.linalg.norm(self.cake_pos() - self.mouth()) <= c["MouthReach"]:
                self.state = "won"
                self.events.append(("won", self.t))

    def _smash(self, n):
        if self.held == n:
            self.release()
        self.smashed.append(n)
        self.events.append(("smash", n, self.t))
        # park it out of the way (shards are not simulated)
        qa, da = self.jadr(n)
        self.d.qpos[qa:qa + 3] = [60 + 3 * len(self.smashed), 5, 40]
        self.d.qvel[da:da + 6] = 0
        for g in self.geoms_of[n]:
            self.m.geom_contype[g] = 0
            self.m.geom_conaffinity[g] = 0

    def step(self, n=1):
        for _ in range(n):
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
