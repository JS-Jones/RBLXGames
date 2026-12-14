#!/usr/bin/env python3
"""Owner showcase (1920x1080): pigeons mid-DASH in front of the Snowball Turret on its field-centre tower, snowy
blue-sky backdrop, labels. Uses the cached nodes of pigeon/ and snowcone/ (run their build.py first).

    python3 games/004-bird-brain-heist/assets/showcase.py      ->  games/004-bird-brain-heist/assets/showcase.png
"""
import importlib.util
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshlib as M  # noqa: E402
from meshlib import K, rgb  # noqa: E402


def mod(name):
    spec = importlib.util.spec_from_file_location(f"b_{name}", os.path.join(HERE, name, "build.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


PG, SC = mod("pigeon"), mod("snowcone")
W, H = 1920, 1080
SCALE = 0.5                       # fit the renderer's shadow window
FONTS = ["/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]


def font(sz):
    for f in FONTS:
        if os.path.exists(f):
            return ImageFont.truetype(f, sz)
    return ImageFont.load_default()


def place(nodes, P, tag, Rw, tw, out_nodes, out_P):
    for nd in nodes:
        R, t = P[nd["name"]]
        nm = f"{tag}{nd['name']}"
        out_nodes.append(dict(nd, name=nm))
        out_P[nm] = (Rw @ R, Rw @ np.asarray(t) + tw)


def pine(name, base, h, out_nodes, out_P):
    g, sn = rgb(46, 98, 76), rgb(232, 240, 252)
    parts = [(K.lathe([(0, 0), (0.7, 0), (0.7, h * 0.25), (0, h * 0.25)], 8), rgb(108, 76, 52))]
    for i, (r, y0, y1) in enumerate(((h * 0.32, 0.2, 0.55), (h * 0.25, 0.42, 0.78), (h * 0.17, 0.64, 1.0))):
        parts.append((K.lathe([(0, y0 * h), (r, y0 * h), (r * 0.3, y1 * h), (0, y1 * h)], 10), g))
        parts.append((K.lathe([(r * 0.62, (y0 + (y1 - y0) * 0.38) * h), (r * 0.3, y1 * h - 0.02 * h), (0, y1 * h),
                               (0, (y0 + (y1 - y0) * 0.38) * h + 0.3)], 10), sn))
    for j, (p, c) in enumerate(parts):
        nm = f"{name}_{j}"
        out_nodes.append(SC.flat_node(nm, p, c))
        out_P[nm] = (np.eye(3), np.asarray(base, float))


def main():
    pn, sn = PG.load(), SC.load()
    nodes, P = [], {}
    # turret: yaw toward the flock, cannons up a little, eyes charged red
    tp = SC.pose(yaw=-24, pitch=14, recoil=0.0)
    place([M.as_render(nd) for nd in sn], tp, "T_", np.eye(3), np.zeros(3), nodes, P)
    for s, nm in ((-1, "EyeL"), (1, "EyeR")):
        nodes.append(M.ball_node("T_" + nm, SC.EYES[s], SC.EYE_D / 2, SC.RED, 1.3))
        P["T_" + nm] = tp["Dome"]
    for t in SC.tower_nodes(ground=True):
        nodes.append(t)
        P[t["name"]] = (np.eye(3), np.zeros(3))
    # pines on the field edges (far) + the magenta Goal nest dome on the horizon
    rng = np.random.default_rng(7)
    for i in range(16):
        a = rng.uniform(0.9, 2.6) * (1 if i % 2 else -1)
        d = rng.uniform(70, 120)
        pine(f"pine{i}", (np.sin(a) * d + 30, -SC.TOWER_H, np.cos(a) * d + 40), rng.uniform(14, 24), nodes, P)
    dome = M.sphere((70, -SC.TOWER_H, 110), 22, 32, 16)
    nodes.append(SC.flat_node("nest", dome, rgb(236, 64, 196), 0.35))
    P["nest"] = (np.eye(3), np.zeros(3))
    # the flock: three pigeons mid-DASH crossing in front of the turret (to camera-right), one gliding
    dash = PG.pose(wing_roll=-10, wing_yaw=82, head_pitch=8, tail_pitch=6,
                   body=M.about(M.rot((1, 0, 0), -12), (0, 2, 0)))
    glide = PG.pose(wing_roll=8)
    flap = PG.pose(wing_roll=55, tail_pitch=-10)
    flock = [("A_", dash, PG.SLATE, (-13.0, 1.0, -23.0), 118, 1.55),
             ("B_", dash, PG.SLATE, (-21.0, 4.5, -18.0), 112, 1.25),
             ("C_", glide, rgb(255, 198, 40), (-28.0, -2.5, -10.0), 100, 1.15),
             ("D_", flap, PG.SLATE, (-4.0, 8.5, -30.0), 128, 1.1)]
    for tag, pz, tint, pos, yaw, sc in flock:
        Rw = M.rot((0, 1, 0), yaw) * sc
        place([M.as_render(nd, tint) for nd in pn], pz, tag, Rw, np.asarray(pos), nodes, P)
    # snowballs in flight from the left cannon toward the flock
    for i, (pos, r) in enumerate((((-6.5, 3.2, -16.0), 0.9), ((-0.5, 4.6, -27.0), 0.7))):
        nm = f"ball{i}"
        nodes.append(M.ball_node(nm, pos, r, rgb(250, 252, 255), 0.15))
        P[nm] = (np.eye(3), np.zeros(3))

    eye, tgt = np.array([-40.0, 7.0, -58.0]), np.array([-4.0, 0.0, -6.0])
    fov = 40
    im = M.shot(nodes, P, eye, tgt, W, H, fov, "", scale=SCALE).convert("RGBA")

    # 2D juice: speed streaks behind the dashers, snowball trails, labels
    from render import look
    e, f, r, u = look(eye * SCALE, tgt * SCALE)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)

    def proj(p):
        d = np.asarray(p, float) * SCALE - e
        z = d @ f
        return np.array([W / 2 + fl * (d @ r) / z, H / 2 - fl * (d @ u) / z])

    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(fx)
    for tag, pz, tint, pos, yaw, sc in flock[:2]:
        fwd = M.rot((0, 1, 0), yaw) @ np.array([0, 0, -1.0])
        c = np.asarray(pos) + np.array([0, 2.2 * sc, 0])
        for k, off in enumerate((-0.9, -0.3, 0.3, 0.9)):
            side = np.cross(fwd, [0, 1, 0]) * off * sc
            a = proj(c + side - fwd * 2.8 * sc)
            b = proj(c + side - fwd * (7.5 + 2 * (k % 2)) * sc)
            dr.line([tuple(a), tuple(b)], fill=(255, 255, 255, 170), width=7 - k % 2 * 2)
    for pos in ((-6.5, 3.2, -16.0), (-0.5, 4.6, -27.0)):
        a, b = proj(pos), proj(np.asarray(pos) + np.array([3.2, 0.6, 7.5]))
        dr.line([tuple(a), tuple(b)], fill=(255, 44, 56, 150), width=9)
        dr.line([tuple(a), tuple(b)], fill=(255, 255, 255, 200), width=4)
    fx = fx.filter(ImageFilter.GaussianBlur(1.6))
    im = Image.alpha_composite(im, fx)

    d = ImageDraw.Draw(im)
    ink, stroke = (22, 26, 48), 6

    def label(xy, text, size, fill=(255, 255, 255), anchor="la"):
        d.text(xy, text, font=font(size), fill=fill, stroke_width=stroke, stroke_fill=ink, anchor=anchor)

    def callout(pt, box, text, sub, col):
        d.line([tuple(pt), box], fill=ink, width=8)
        d.line([tuple(pt), box], fill=col, width=4)
        d.ellipse([pt[0] - 9, pt[1] - 9, pt[0] + 9, pt[1] + 9], fill=col, outline=ink, width=3)
        label((box[0], box[1] - 6), text, 46, col, "ld")
        label((box[0], box[1] + 4), sub, 28, (255, 255, 255), "la")

    label((60, 50), "DON'T SHOOT THE PIGEONS!", 88, (255, 198, 40))
    label((64, 150), "Hero models: the Pigeon and the Snowball Turret (Snowman skin)", 34)
    a_head = proj(np.array(flock[0][3]) + np.array([0, 3.6 * 1.55, 0]))
    callout(a_head, (190, 880), "PIGEON - DASH!", "wings tucked, 0.3 s burst (every pigeon, from spawn)", (236, 64, 196))
    t_face = proj(np.array([0.0, 9.5, -6.0]))
    callout(t_face, (1180, 300), "SNOWBALL TURRET", "player-manned, twin snowball cannons, red eyes = shot ready",
            (255, 44, 56))
    c_pt = proj(np.array(flock[2][3]) + np.array([0, 2.6, 0]))
    callout(c_pt, (40, 640), "SKINS", "feather colour = one MeshPart.Color (gold shown)", (255, 198, 40))
    label((W - 40, H - 30), "original meshes, uploaded group-owned  |  pigeon 6.2k tris, turret 18.5k tris", 24,
          (220, 230, 250), "rd")
    out = os.path.join(HERE, "showcase.png")
    im.convert("RGB").save(out)
    print(out)


if __name__ == "__main__":
    main()
