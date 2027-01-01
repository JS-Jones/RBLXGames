#!/usr/bin/env python3
"""Clip test for Mortimer's poses (game 009). Owner: world-builder.

For every posed node it measures the deepest point inside the chair, the floor, the table, and (for the flippers,
tusks, moustache, chin, hat, legs) inside his own body and jumper (exact SDFs), and the flippers inside his legs.
Joint overlaps that are by design are skipped: the head and the upper flipper roots grow out of the body; the shin
turns inside the thigh at the knee.
    from walrus import cliptest; cliptest.report(pose, chair=(R, t), table=(R, t))
Returns {pair: min signed distance} (negative = penetration, studs).
"""
import numpy as np

import common as C
from common import F32
from walrus import build as B
from walrus import pose as PZ
from chair import build as CH
from table import build as TB

TOL = 0.015
SELF = ("LowerR", "LowerL", "TipR", "TipL", "UpperR", "UpperL", "TuskR", "TuskL", "Moustache", "Hat", "Bobble",
        "ThighR", "ThighL", "ShinR", "ShinL")
ARMS = ("LowerR", "LowerL", "TipR", "TipL", "UpperR", "UpperL")


def legs_sdf(pts, v):
    """Distance from world points to both posed legs."""
    d = np.full(len(v), 9.0)
    for s, tag in ((1, "R"), (-1, "L")):
        d = np.minimum(d, B.thigh_sdf(to_local(pts["root"], v).astype(F32), s))
        d = np.minimum(d, B.shin_sdf(to_local(pts["shin" + tag], v).astype(F32), s))
    return d


def inv(Mx):
    R, t = Mx
    return R.T, -R.T @ t


def to_local(Mx, v):
    R, t = inv(Mx)
    return v @ R.T + t


def visible_mask(nodes, name, nd):
    """Vertices that may never be inside the body (the by-design joints are left out)."""
    bv = nodes[name]["v"] if name in nodes else nd["v"]
    if name.startswith("Upper"):
        s = 1 if name.endswith("R") else -1
        return bv[:, 0] * s - B.SH[s][0] * s > 1.7     # past the stump that grows out of the body
    if name.startswith("Tusk"):
        s = 1 if name.endswith("R") else -1
        return np.linalg.norm(bv - B.TUSK_ROOT[s], axis=1) > 0.55
    if name == "Moustache":
        # the front of the pad and the drooping tails; not its root on the muzzle or its back tucked under the chin
        return (bv[:, 2] < -1.85) | ((bv[:, 1] < 6.3) & (bv[:, 2] < -1.68))
    return np.ones(len(bv), bool)


def report(nodes, P, table=None, fork=None, verbose=True):
    insts, pts = PZ.compose(nodes, P)
    chair = pts["chair"]
    hip = pts["hip"]
    out = {}
    for nd in insts + (fork or []):
        name, v = nd["name"], nd["v"]
        lc = to_local(chair, v).astype(F32)
        d = CH.chair_sdf(lc)
        out[f"{name}/chair"] = float(d.min())
        out[f"{name}/floor"] = float(v[:, 1].min())
        if table is not None:
            out[f"{name}/table"] = float(TB.table_sdf(to_local(table, v).astype(F32)).min())
        if name in SELF:
            lb = to_local(hip, v)
            keep = visible_mask(nodes, name, nd)
            if keep.any():
                q = lb[keep].astype(F32)
                out[f"{name}/body"] = float(np.minimum(B.body_sdf(q), B.jumper_sdf(q)).min())
        if name in ARMS or name.startswith("Tusk") or name == "Moustache" or name.startswith("Tines"):
            out[f"{name}/legs"] = float(legs_sdf(pts, v).min())
        if name.startswith("Shin"):
            other = "R" if name.endswith("L") else "L"
            s2 = 1 if other == "R" else -1
            out[f"{name}/shin{other}"] = float(B.shin_sdf(to_local(pts["shin" + other], v).astype(F32), s2).min())
    bad = {k: v for k, v in out.items() if v < -TOL}
    if verbose:
        worst = sorted(out.items(), key=lambda kv: kv[1])[:6]
        print("  worst:", ", ".join(f"{k} {v:+.3f}" for k, v in worst))
        print("  CLIPS:" if bad else "  no clipping", ", ".join(f"{k} {v:+.3f}" for k, v in bad.items()))
    return out, bad
