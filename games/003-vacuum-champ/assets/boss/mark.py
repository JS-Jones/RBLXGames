"""Our own face mark: 4 bold tapered tribal-style blade strokes over his LEFT brow and temple (his left = -x).
Coordinates: head-local face units, (0, 0) between the eyes, y up. Not a trace of any real tattoo."""
import numpy as np


def spiral(cx, cy, r0, r1, a0, a1, n=40):
    t = np.linspace(0, 1, n); a = np.radians(a0 + (a1 - a0) * t); r = r0 + (r1 - r0) * t
    return np.stack([cx + r * np.cos(a), cy + r * np.sin(a)], 1)
def line(pts, n=30):
    from scipy.interpolate import splprep, splev
    pts = np.array(pts, float); tck, _ = splprep(pts.T, s=0, k=min(3, len(pts) - 1)); return np.stack(splev(np.linspace(0, 1, n), tck), 1)
# his-left = -x. Strokes: (points, w0, wmid, w1) widths along the stroke (taper both ends: blade strokes)
MARK = [
  # 1 main blade: from the brow tail, up the temple, rolling into a spiral
  (np.vstack([line([(-1.38, 0.42), (-1.62, 0.95), (-1.55, 1.45), (-1.15, 1.72)], 20)[:-1], spiral(-1.12, 1.28, 0.44, 0.1, 85, -230, 40)]), 0.05, 0.15, 0.02),
  # 2 brow hook: rides the top of the brow and hooks up into the spiral's centre
  (line([(-0.42, 0.5), (-0.8, 0.62), (-1.05, 0.82), (-1.0, 1.05), (-0.86, 1.1)], 30), 0.03, 0.11, 0.02),
  # 3 temple flame: sweeps up and back toward the ear
  (line([(-1.55, 0.3), (-1.95, 0.55), (-2.15, 1.05), (-2.05, 1.45)], 28), 0.04, 0.1, 0.015),
  # 4 counter-curl at the outer eye corner
  (np.vstack([line([(-1.15, 0.2), (-1.55, 0.13), (-1.8, -0.1)], 12)[:-1], spiral(-1.62, -0.28, 0.24, 0.08, 135, -120, 18)]), 0.03, 0.08, 0.015),
]
def mark_dist(x, y):
    best = np.full(x.shape, 9.0)
    for pts, w0, wm, w1 in MARK:
        seg = np.diff(pts, axis=0); ln = np.linalg.norm(seg, axis=1); tot = ln.sum(); acc = 0
        for (ax, ay), (dx, dy), l in zip(pts[:-1], seg, ln):
            t = np.clip(((x - ax) * dx + (y - ay) * dy) / (l * l), 0, 1)
            d = np.hypot(x - ax - t * dx, y - ay - t * dy)
            s = (acc + t * l) / tot
            w = np.where(s < 0.3, w0 + (wm - w0) * np.sin(s / 0.3 * np.pi / 2), wm + (w1 - wm) * np.clip((s - 0.3) / 0.7, 0, 1) ** 0.8)
            best = np.minimum(best, d - w); acc += l
    return best
