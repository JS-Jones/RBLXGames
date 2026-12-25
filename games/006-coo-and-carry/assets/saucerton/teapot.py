"""The Grand Teapot (Saucerton's landmark, style.md: "a giant pink teapot house with a spout and handle"), 5 nodes:
  Body     the pot (Ø 60): a glazed Rose belly with white polka dots and a gold band, two storeys of windows, an arched
           front door with steps, flower boxes; Madame Brew's 6 x 7 window opening at y 38 on the balcony side
  Lid      the lid with its knob and a dangling tea-bag tag (code may turn it)
  Spout    the curved spout (left-front, rising over the goods pile)
  Handle   the big loop handle (right-back, away from the plaza), clear of the balcony
  Balcony  Madame Brew's balcony (floor just under her sill, railings with a gap at the front for the delivery, a
           striped awning ABOVE her window)
Frame: origin = the teapot's base centre (Layout.Towns.Saucerton.landmark), front = -Z (faces the plaza).
Madame Brew's spot = landmark * rotY(120) * (0, 38, -30.5), facing out: the body's radius at y 38 is 30.5.
"""
import numpy as np

import arch as A
import kit
from kit import PAL, rotY

BAL_ANG = 120.0            # balcony yaw (Layout: landmark * CFrame.Angles(0, rad(120), 0))
BAL_N = rotY(BAL_ANG) @ np.array([0, 0, -1.0])       # outward direction of Madame Brew's window
BODY = [(0, 0), (22.0, 0), (23.5, 0.8), (23.0, 1.8), (27.0, 4.5), (31.0, 10.0), (33.0, 18.0), (33.2, 24.0), (32.4, 31.0),
        (30.5, 38.0), (29.2, 42.0), (27.4, 45.5), (25.6, 47.5), (25.0, 48.6), (0, 48.6)]
ROSE = PAL["rose"]
WHITE = kit.C(252, 248, 242)


def ang_of(v):
    return float(np.degrees(np.arctan2(v[0], -v[2])))


BAL_A = ang_of(BAL_N)      # the balcony's angle in arch.on_round terms (-120: left-back)
SPOUT_N = np.array([np.sin(np.radians(-65)), 0.0, -np.cos(np.radians(-65))])   # left-front (on_round -65), over the pile


def body(T):
    nd = kit.Node("Body")
    nd.lathe(BODY, 40, "porcelain", None, (0, 0, 0), color=ROSE, round=True, dots=(5.2, 1.05, WHITE), angle=35, ground=0.0)
    # a gold band and a white glazed foot ring
    nd.lathe([(32.95, 19.0), (33.7, 19.0), (33.75, 21.4), (33.0, 21.4), (32.95, 19.0)], 40, "porcelain", None, (0, 0, 0), color=PAL["gold"],
             round=True, angle=40)
    nd.lathe([(23.6, 0.0), (24.4, 0.0), (24.0, 1.9), (23.2, 1.9), (23.6, 0.0)], 40, "porcelain", None, (0, 0, 0), color=WHITE, round=True)
    nd.lathe([(25.0, 46.8), (26.4, 46.8), (26.6, 48.0), (25.2, 48.8), (25.0, 46.8)], 40, "porcelain", None, (0, 0, 0), color=PAL["gold"],
             round=True)
    # front door (arched, with steps) and the ground storey windows; upper storey windows; dormer portholes high up
    # porch: a white glazed vestibule with steps and a little striped canopy
    nd.box((0, 5.0, -30.6), (4.4, 5.0, 3.4), "porcelain", None, 0.4, color=WHITE)
    nd.box((0, 0.3, -35.2), (5.2, 0.3, 1.6), "stone", None, 0.1, color=PAL["drystone"], course=0.6, block=1.6)
    A.door(nd, (0, 0.6, -34.0), (0, 0, -1.0), 4.4, 7.6, color=T["doors"][0], surround=WHITE, step=False)
    for k in range(5):
        x0 = -5.0 + k * 2.0
        col = ROSE if k % 2 == 0 else PAL["cream"]
        nd.hullp(np.array([[x0, 10.6, -33.6], [x0 + 2.0, 10.6, -33.6], [x0, 9.4, -36.6], [x0 + 2.0, 9.4, -36.6],
                           [x0, 10.9, -33.6], [x0 + 2.0, 10.9, -33.6], [x0, 9.7, -36.6], [x0 + 2.0, 9.7, -36.6]]), "flat", color=col)
    for ang in (-40, 40, 92, 150, -150, -95):
        r = A.lathe_r(BODY[4:8], 11.5)
        O, n = A.on_round(r - 0.45, ang, 9.0)
        A.window(nd, O, n, 4.2, 4.6, shutter=T["shutter"], flowers=T["flowers"], mull=(1, 1), sill="wood", sill_col=WHITE)
    for ang in (-22, 22, 70, 165, -165, -100):
        if abs(((ang - BAL_A + 180) % 360) - 180) < 30:
            continue
        r = A.lathe_r(BODY[6:10], 27.5)
        O, n = A.on_round(r - 0.3, ang, 25.0)
        A.window(nd, O, n, 3.8, 4.6, shutter=None, flowers=T["flowers"] if ang in (-22, 22) else None, mull=(1, 1), sill="wood",
                 sill_col=WHITE)
    for ang in (0, 90, 180, -90, 45, -135):
        if abs(((ang - BAL_A + 180) % 360) - 180) < 30:
            continue
        r = A.lathe_r(BODY[9:12], 40.6)
        O, n = A.on_round(r + 0.1, ang, 40.6)
        A.porthole(nd, O, n, 1.25, sill=False, seg=12)
    # Madame Brew's opening on the balcony side: a dark 6 x 7 panel at y 38..45 on the wall, nothing else on it
    O = BAL_N * 30.35 + np.array([0, 41.5, 0])
    R = kit.wall(BAL_N)
    nd.box(O, (3.0, 3.5, 0.5), "flat", R, 0.0, color=kit.C(40, 36, 52), edges=False)
    return nd


def lid(T):
    nd = kit.Node("Lid")
    nd.lathe([(0, 48.2), (26.0, 48.2), (26.4, 49.0), (24.8, 50.2), (21.0, 52.6), (15.0, 55.4), (8.0, 57.0), (6.0, 57.4), (0, 57.4)], 36,
             "porcelain", None, (0, 0, 0), color=WHITE, round=True, band=(50.0, 53.6, ROSE), angle=35)
    nd.lathe([(0, 57.0), (3.8, 57.0), (3.0, 58.6), (2.6, 59.6), (4.4, 61.2), (4.6, 63.0), (3.6, 64.8), (1.8, 65.6), (0, 65.8)], 16,
             "porcelain", None, (0, 0, 0), color=ROSE, round=True, rim=(61.8, PAL["gold"]), rim_w=0.4)
    # the tea-bag tag: a string from under the lid rim down the side to a paper tag
    a = np.array([-17.0, 51.5, 17.0]) / 24.0 * 25.3
    a[1] = 49.6
    b = a + np.array([-2.4, -12.0, 2.4])
    nd.seg(a, b, 0.4, "flat", bevel=0.0, color=kit.C(236, 228, 210))
    R = kit.wall(np.array([-0.7071, 0, 0.7071]))
    nd.box(b + R @ np.array([0, -1.8, 0.2]), (1.9, 1.8, 0.15), "cloth", R, 0.05, color=PAL["white"], color2=ROSE, axis=1, stripe=0.9)
    return nd


def spout(T):
    """Spout from the right-back belly, curving up and out (in the plane of SP_N)."""
    nd = kit.Node("Spout")
    sn = SPOUT_N
    up = np.array([0, 1.0, 0])
    pts = []
    for t in np.linspace(0, 1, 9):
        d = 26.0 + t * 28.0
        h = 12.0 + 34.0 * t ** 1.6
        pts.append(sn * d + up * h)
    rads = np.linspace(8.4, 3.4, 9)
    side = np.cross(sn, up)
    for k in range(8):
        a, b = pts[k], pts[k + 1]
        d = b - a
        L = np.linalg.norm(d)
        x = d / L
        z = side
        y = np.cross(z, x)
        Rm = np.stack([y, x, z], 1)               # local +Y along the spout
        prof = [(0, -0.2), (rads[k], -0.2), (rads[k + 1], L + 0.2), (0, L + 0.2)]
        nd.lathe(prof, 18, "porcelain", Rm, a, color=ROSE, dots=(3.0, 0.5, WHITE), angle=60)
    tip = pts[-1]
    x = (pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2])
    y = np.cross(side, x)
    Rm = np.stack([y, x, side], 1)
    nd.lathe([(2.6, -0.4), (4.2, 0.0), (4.4, 0.9), (3.8, 1.1), (2.6, 0.7), (2.6, -0.4)], 18, "porcelain", Rm, tip, color=PAL["gold"])
    return nd


def handle(T):
    """The loop handle on the left-front side (clear of the balcony), a fat C from y 14 to y 42."""
    nd = kit.Node("Handle")
    hn = -SPOUT_N                                   # opposite the spout: right-back (on_round angle 115)
    up = np.array([0, 1.0, 0])
    side = np.cross(hn, up)
    c = hn * 30.0 + up * 28.0
    pts = [c + hn * (11.0 * np.sin(t)) + up * (-14.5 * np.cos(t)) for t in np.linspace(0.0, np.pi, 13)]
    pts[0] = pts[0] - hn * 1.0
    pts[-1] = pts[-1] - hn * 1.5
    for a, b in zip(pts[:-1], pts[1:]):
        d = b - a
        L = np.linalg.norm(d)
        x = d / L
        y = np.cross(side, x)
        Rm = np.stack([y, x, side], 1)
        nd.lathe([(0, -0.9), (2.7, -0.9), (2.7, L + 0.9), (0, L + 0.9)], 12, "porcelain", Rm, a, color=ROSE, angle=70)
    nd.ball(pts[6] + hn * 0.6 + up * 1.0, 2.0, "porcelain", seg=10, rings=6, color=PAL["gold"])
    return nd


def balcony(T):
    """Madame Brew's balcony: floor top at y 36.9 (just under her sill at 38), 7 deep, railings at the sides and two
    short front stubs (a 7-stud gap in front of the window for the delivery), an awning above (y 46.5+)."""
    nd = kit.Node("Balcony")
    R = kit.wall(BAL_N)
    base = BAL_N * 30.2

    def W(x, y, z):
        return base + R @ np.array([x, y, z])
    nd.box(W(0, 36.4, 3.2), (6.6, 0.5, 3.6), "wood", R, 0.15, color=WHITE, painted=True, grain=0, plank=0.7)
    for x in (-5.2, -1.8, 1.8, 5.2):
        nd.hullp(np.array([W(x + dx, 36.0, z) for dx in (-0.45, 0.45) for z in (0.0, 1.2)] + [W(x, 31.5, 0.0)]), "porcelain",
                 color=WHITE)
    for sx in (-1, 1):
        x = sx * 6.3
        nd.box(W(x, 38.2, 3.2), (0.3, 1.3, 3.4), "wood", R, 0.05, color=WHITE, painted=True, grain=2)
        nd.box(W(x, 39.6, 3.2), (0.42, 0.22, 3.6), "wood", R, 0.06, color=PAL["gold"], grain=2)
        for k in range(4):
            nd.cyl(W(x, 36.9, 0.8 + k * 1.6), 0.18, 2.6, "metal", None, 6, 0.0, color=WHITE)
        nd.box(W(sx * 5.1, 38.2, 6.6), (1.5, 1.3, 0.3), "wood", R, 0.05, color=WHITE, painted=True, grain=0)
        nd.box(W(sx * 5.1, 39.6, 6.6), (1.7, 0.22, 0.42), "wood", R, 0.06, color=PAL["gold"], grain=0)
        A.flower_mound(nd, W(sx * 5.0, 40.3, 6.4), (1.4, 0.6, 0.5), T["flowers"], seed=7 + sx)
    # striped awning above the window (top y 49), scalloped edge, clear of the 6 x 7 opening (y 38..45)
    for k in range(6):
        x0 = -6.0 + k * 2.0
        col = ROSE if k % 2 == 0 else PAL["cream"]
        nd.hullp(np.array([W(x0, 48.8, 0.2), W(x0 + 2.0, 48.8, 0.2), W(x0, 46.8, 4.2), W(x0 + 2.0, 46.8, 4.2),
                           W(x0, 49.1, 0.2), W(x0 + 2.0, 49.1, 0.2), W(x0, 47.1, 4.2), W(x0 + 2.0, 47.1, 4.2)]), "flat", color=col)
        nd.hullp(np.array([W(x0 + 0.05, 46.8, 4.2), W(x0 + 1.95, 46.8, 4.2), W(x0 + 1.0, 45.9, 4.3), W(x0 + 0.05, 47.1, 4.3),
                           W(x0 + 1.95, 47.1, 4.3)]), "flat", color=col)
    return nd


NODES = {
    "Body": (body, dict(res=2048, maxd=8, lean=False, wobble=0.0)),
    "Lid": (lid, dict(res=1024, maxd=6, lean=False, wobble=0.0, ground=None)),
    "Spout": (spout, dict(res=1024, maxd=6, lean=False, wobble=0.0)),
    "Handle": (handle, dict(res=512, maxd=6, lean=False, wobble=0.0)),
    "Balcony": (balcony, dict(res=512, maxd=4, lean=False, wobble=0.0)),
}
