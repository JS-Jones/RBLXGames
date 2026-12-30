"""Fork shape library for game 008: three design directions (sketch.py renders them), the chosen one is polished in
build.py. Frames (studs, Roblox axes):
  HEAD frame: origin = the tine TIP, the fork points along -Z, so the head occupies z in [0, FRONT]; tines spread
              along X (flat, read from above); +Y up.
  ROOT frame: origin = the PIVOT (the hand); the grip and pommel lie behind it (+Z), the shaft runs along -Z.
Numbers shared with src/shared/Models/Fork.luau (Fork.Spec): FRONT 2.75, TINE_LEN 1.35, PALM_BACK 2.0, HEAD_W 2.2,
GRIP_BACK 2.1, COLLAR_Z -0.25, SEG_R (0.34, 0.29, 0.245).
"""
import numpy as np

import common as C
from common import sdf

F32 = np.float32
FRONT, TINE_LEN, PALM_BACK, HEAD_W = 2.75, 1.35, 2.0, 2.2
GRIP_BACK, COLLAR_Z = 2.1, -0.25
SEG_R = (0.34, 0.29, 0.245)
NECK_R = SEG_R[2]


def _xyz(p):
    return p[:, 0].astype(np.float64), p[:, 1].astype(np.float64), p[:, 2].astype(np.float64)


def seg2(x, z, ax, az, bx, bz, r0, r1):
    dx, dz = bx - ax, bz - az
    t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
    return np.hypot(x - ax - t * dx, z - az - t * dz) - (r0 + (r1 - r0) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def extrude(d2, y, yc, half, r=0.05):
    """2D outline d2 (<0 inside) extruded to |y - yc| <= half with rounded edges r."""
    dy = np.abs(y - yc) - half + r
    dd = d2 + r
    return np.hypot(np.maximum(dd, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dd, dy), 0) - r


# ---------------------------------------------------------------- A: classic silver (refined dinner fork)
def head_A(p, tines=(-0.8, -0.27, 0.27, 0.8), tine_r=(0.15, 0.13), splay=0.04, curl=0.28, slot=0.11):
    x, y, z = _xyz(p)
    # palm half-width: shoulders at the tine roots, concave sweep into the neck
    t = np.clip((z - (TINE_LEN - 0.05)) / (FRONT - TINE_LEN - 0.1), 0, 1)
    hw = NECK_R * 0.95 + (HEAD_W / 2 - NECK_R * 0.95) * (1 - t) ** 1.7
    palm = np.maximum(np.abs(x) - hw, np.maximum(TINE_LEN - 0.25 - z, z - FRONT))
    # rounded shoulders
    palm = smax(palm, np.hypot(np.maximum(np.abs(x) - (HEAD_W / 2 - 0.35), 0), np.maximum(TINE_LEN + 0.12 - z, 0)) - 0.35, 0.02)
    d2 = palm
    for xc in tines:
        xr = xc * (1 + splay)
        d2 = smin(d2, seg2(x, z, xr, 0.13, xc, TINE_LEN + 0.05, tine_r[1], tine_r[0]), 0.05)
    for a, b in zip(tines[:-1], tines[1:]):
        xm = (a + b) / 2
        d2 = smax(d2, -seg2(x, z, xm * (1 + splay), -0.5, xm, TINE_LEN - 0.12, slot, slot), 0.04)
    # side profile: tines curl down toward the tip, the palm dishes gently
    zt = np.clip((TINE_LEN - z) / TINE_LEN, 0, 1)
    yc = -curl * zt ** 2 + 0.05 * np.exp(-((z - 1.7) / 0.5) ** 2) * (1 - (x / 1.1) ** 2)
    half = 0.07 + 0.05 * smoothstep_np(0.2, 1.8, z)
    d = extrude(d2, y, yc, half, 0.05)
    # neck: blend into a round rod
    rod = sdf_cap_z(x, y, z, PALM_BACK - 0.1, FRONT + 0.05, NECK_R * 0.8, NECK_R)
    d = smin(d, rod, 0.18)
    return d.astype(F32)


def smoothstep_np(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def sdf_cap_z(x, y, z, z0, z1, r0, r1):
    t = np.clip((z - z0) / (z1 - z0), 0, 1)
    return np.hypot(x, np.hypot(y, z - (z0 + (z1 - z0) * t)) * 0 + 0) * 0 + (np.hypot(np.hypot(x, y), z - (z0 + (z1 - z0) * t)) - (r0 + (r1 - r0) * t))


def grip_A(p):
    """Fiddle-back silver handle: a flattened paddle widening toward the end, with a teardrop finial."""
    x, y, z = _xyz(p)
    t = np.clip(z / GRIP_BACK, 0, 1)
    hw = 0.33 + 0.25 * t ** 1.5
    hh = 0.3 - 0.06 * t
    body = np.hypot(np.maximum(np.abs(x) - (hw - 0.15), 0), np.maximum(np.abs(y) - (hh - 0.15), 0)) - 0.15
    body = np.maximum(body, np.maximum(-z + 0.05, z - GRIP_BACK - 0.1))
    tear = np.hypot(np.hypot(x / 1.0, y / 0.75), z - (GRIP_BACK + 0.3)) - 0.6
    return smin(body, tear, 0.2).astype(F32)


# ---------------------------------------------------------------- B: chunky toy
def head_B(p):
    x, y, z = _xyz(p)
    tines = (-0.75, -0.25, 0.25, 0.75)
    t = np.clip((z - TINE_LEN) / (FRONT - TINE_LEN), 0, 1)
    hw = NECK_R + (HEAD_W / 2 - NECK_R) * (1 - t) ** 1.2
    palm = np.maximum(np.abs(x) - hw, np.maximum(TINE_LEN - 0.3 - z, z - FRONT))
    d2 = palm
    for xc in tines:
        d2 = smin(d2, seg2(x, z, xc, 0.22, xc, TINE_LEN, 0.21, 0.2), 0.08)
    zt = np.clip((TINE_LEN - z) / TINE_LEN, 0, 1)
    yc = -0.12 * zt ** 2
    d = extrude(d2, y, yc, 0.16, 0.12)
    for xc in tines:
        ball = np.hypot(np.hypot(x - xc, y - yc), z - 0.22) - 0.24
        d = np.minimum(d, ball)
    rod = sdf_cap_z(x, y, z, PALM_BACK - 0.2, FRONT + 0.05, NECK_R * 1.3, NECK_R)
    d = smin(d, rod, 0.2)
    bulb = np.hypot(np.hypot(x, y), z - (FRONT - 0.35)) - 0.42
    return smin(d, bulb, 0.12).astype(F32)


def grip_B(p):
    x, y, z = _xyz(p)
    r = np.hypot(x, y)
    rr = 0.42 + 0.04 * np.sin(z * 9) ** 8
    body = np.maximum(r - rr, np.maximum(-z, z - GRIP_BACK))
    ball = np.hypot(r, z - (GRIP_BACK + 0.45)) - 0.62
    return smin(body, ball, 0.12).astype(F32)


# ---------------------------------------------------------------- C: trident sport
def head_C(p):
    x, y, z = _xyz(p)
    tines = (-0.86, -0.29, 0.29, 0.86)
    t = np.clip((z - TINE_LEN) / (FRONT - TINE_LEN), 0, 1)
    hw = NECK_R + (HEAD_W / 2 + 0.05 - NECK_R) * (1 - t) ** 2.2
    palm = np.maximum(np.abs(x) - hw, np.maximum(TINE_LEN - 0.2 - z, z - FRONT))
    d2 = palm
    for xc in tines:
        outer = abs(xc) > 0.5
        xt = xc * (1.12 if outer else 1.0)
        d2 = smin(d2, seg2(x, z, xt, 0.05, xc, TINE_LEN + 0.1, 0.05, 0.17), 0.03)
    zt = np.clip((TINE_LEN - z) / TINE_LEN, 0, 1)
    yc = -0.18 * zt ** 1.5
    spine = 0.06 * np.exp(-(x / 0.18) ** 2) * smoothstep_np(0.6, 1.6, z)
    d = extrude(d2, y - spine * 0.5, yc, 0.08 + spine, 0.03)
    rod = sdf_cap_z(x, y, z, PALM_BACK - 0.1, FRONT + 0.05, NECK_R * 0.85, NECK_R)
    return smin(d, rod, 0.12).astype(F32)


def grip_C(p):
    x, y, z = _xyz(p)
    r = np.hypot(x * 1.05, y * 0.95)
    groove = 0.035 * np.clip(np.sin((z - 0.2) * 7.5), 0, 1) * (z < 1.6)
    rr = 0.4 - groove + 0.06 * smoothstep_np(1.5, 2.1, z)
    body = np.maximum(r - rr, np.maximum(-z, z - GRIP_BACK))
    cap = np.maximum(np.hypot(x, y) - 0.55, np.abs(z - (GRIP_BACK + 0.12)) - 0.14) - 0.04
    return smin(body, cap, 0.06).astype(F32)


DESIGNS = {
    "A": ("Classic silver", head_A, grip_A),
    "B": ("Chunky toy", head_B, grip_B),
    "C": ("Trident sport", head_C, grip_C),
}
