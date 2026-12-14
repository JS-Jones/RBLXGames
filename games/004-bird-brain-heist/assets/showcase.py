#!/usr/bin/env python3
"""Owner showcase (1920x1080): pigeons mid-DASH in front of the Turret on its field-centre tower, sunny
military-base backdrop (grass, concrete pads, crates, round trees), labels. Uses the cached nodes of pigeon/ and
turret/ (run their build.py first).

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


PG, SC = mod("pigeon"), mod("turret")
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


def tree(name, base, h, out_nodes, out_P):
    """Round cartoon tree: trunk + 2 overlapping canopy balls."""
    parts = [(K.lathe([(0, 0), (0.8, 0), (0.6, h * 0.45), (0, h * 0.45)], 8), rgb(108, 76, 52)),
             (M.sphere((0, h * 0.62, 0), h * 0.3, 14, 10), rgb(70, 150, 70)),
             (M.sphere((h * 0.12, h * 0.8, h * 0.05), h * 0.22, 14, 10), rgb(96, 176, 84))]
    for j, (p, c) in enumerate(parts):
        nm = f"{name}_{j}"
        out_nodes.append(SC.flat_node(nm, p, c))
        out_P[nm] = (np.eye(3), np.asarray(base, float))


def crates(name, base, rng, out_nodes, out_P):
    for j in range(3):
        c = np.array([rng.uniform(-3, 3), 1.6 + (3.2 if j == 2 else 0), rng.uniform(-3, 3) if j < 2 else 0])
        if j == 2:
            c[0] = 0
        nm = f"{name}_{j}"
        out_nodes.append(SC.flat_node(nm, K.rbox(c, (1.6, 1.6, 1.6), 0.2, 2, 0, (0, 1, 0)), rgb(104, 124, 72)))
        out_P[nm] = (np.eye(3), np.asarray(base, float))


def main():
    pn, sn = PG.load(), SC.load()
    nodes, P = [], {}
    # turret: swung toward the flock, barrel up a little, shot READY (red status light + sight lens)
    tp = SC.pose(yaw=24, pitch=8, recoil=0.0, radar=40)
    place([M.as_render(nd) for nd in sn] + SC.light_nodes(True), tp, "T_", np.eye(3), np.zeros(3), nodes, P)
    for t in SC.tower_nodes(ground=True):
        nodes.append(t)
        P[t["name"]] = (np.eye(3), np.zeros(3))
    # round trees and olive crate stacks around the base + the magenta Goal nest dome on the horizon
    rng = np.random.default_rng(7)
    for i in range(14):
        a = rng.uniform(0.9, 2.6) * (1 if i % 2 else -1)
        d = rng.uniform(60, 120)
        tree(f"tree{i}", (np.sin(a) * d + 30, -SC.TOWER_H, np.cos(a) * d + 40), rng.uniform(14, 22), nodes, P)
    for i, (x, z) in enumerate(((-30, 20), (26, 34), (-18, 60))):
        crates(f"crate{i}", (x, -SC.TOWER_H, z), rng, nodes, P)
    dome = M.sphere((-95, -SC.TOWER_H, 120), 24, 32, 16)
    nodes.append(SC.flat_node("nest", dome, rgb(236, 64, 196), 0.35))
    P["nest"] = (np.eye(3), np.zeros(3))
    eye, tgt = np.array([-34.0, 5.0, -46.0]), np.array([-3.0, 1.5, -4.0])
    fov = 38
    from render import look
    e, f, r, u = look(eye, tgt)
    fl = 0.5 * H / np.tan(np.radians(fov) / 2)

    def unproj(sx, sy, depth):
        return e + f * depth + r * (sx - W / 2) / fl * depth - u * (sy - H / 2) / fl * depth

    def proj(p):
        d = np.asarray(p, float) - e
        z = d @ f
        return np.array([W / 2 + fl * (d @ r) / z, H / 2 - fl * (d @ u) / z])

    head = r - f * 0.25                     # heading: screen-right, slightly toward the camera
    head /= np.linalg.norm(head)
    yaw = np.degrees(np.arctan2(-head[0], -head[2]))
    dash = PG.pose(wing_roll=-10, wing_yaw=82, head_pitch=8, tail_pitch=6,
                   body=M.about(M.rot((1, 0, 0), -12), (0, 2, 0)))
    glide = PG.pose(wing_roll=8)
    flap = PG.pose(wing_roll=55, tail_pitch=-10)
    flock = [("A_", dash, PG.SLATE, unproj(560, 700, 26), yaw, 1.0),
             ("B_", dash, PG.SLATE, unproj(330, 470, 36), yaw + 8, 1.0),
             ("C_", glide, rgb(255, 198, 40), unproj(1560, 760, 30), yaw - 15, 1.0),
             ("D_", flap, PG.SLATE, unproj(1480, 330, 52), yaw - 25, 1.0)]
    for tag, pz, tint, pos, yw, sc in flock:
        Rw = M.rot((0, 1, 0), yw) * sc
        place([M.as_render(nd, tint) for nd in pn], pz, tag, Rw, pos - np.array([0, 2.2, 0]), nodes, P)
    Rm, tm = tp["Barrel"]                   # a paint shell from the cannon, just missing pigeon B
    muzzle = Rm @ np.array([0.0, SC.MP[1], -SC.BRAKE[1] - 0.5]) + tm
    aim = flock[1][3] + head * 3.0 + np.array([0, 2.0, 0])   # just over pigeon B's head
    balls = [muzzle + (aim - muzzle) * 0.55]
    for i, pos in enumerate(balls):
        nm = f"ball{i}"
        nodes.append(M.ball_node(nm, pos, 1.0, SC.SHELL, 0.6))
        P[nm] = (np.eye(3), np.zeros(3))

    im = M.shot(nodes, P, eye, tgt, W, H, fov, "", scale=SCALE).convert("RGBA")

    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))     # 2D juice: speed streaks, the snowball's trail
    dr = ImageDraw.Draw(fx)
    for tag, pz, tint, pos, yw, sc in flock[:2]:
        fwd = M.rot((0, 1, 0), yw) @ np.array([0, 0, -1.0])
        side_v = np.cross(fwd, [0, 1, 0])
        for k, (off, up) in enumerate(((-1.0, 0.2), (-0.4, 1.0), (0.4, -0.3), (1.0, 0.6), (0.0, -0.9))):
            c = pos + side_v * off + np.array([0, up, 0])
            a = proj(c - fwd * 3.2)
            b = proj(c - fwd * (8.5 + 2.5 * (k % 2)))
            dr.line([tuple(a), tuple(b)], fill=(255, 255, 255, 190), width=8 - 2 * (k % 2))
    for pos in balls:
        dv = (aim - muzzle) / np.linalg.norm(aim - muzzle)
        a, b = proj(pos - dv * 1.0), proj(muzzle + (pos - muzzle) * 0.35)
        dr.line([tuple(a), tuple(b)], fill=(255, 44, 56, 140), width=14)
        dr.line([tuple(a), tuple(b)], fill=(255, 255, 255, 220), width=6)
    fx = fx.filter(ImageFilter.GaussianBlur(1.4))
    im = Image.alpha_composite(im, fx)
    db = ImageDraw.Draw(im)
    for pos in balls:                                   # crisp toon paint shell (ink rim, shade, highlight)
        c = proj(pos)
        rad = fl * 1.0 / ((pos - e) @ f)
        db.ellipse([c[0] - rad - 4, c[1] - rad - 4, c[0] + rad + 4, c[1] + rad + 4], fill=(22, 26, 48))
        db.ellipse([c[0] - rad, c[1] - rad, c[0] + rad, c[1] + rad], fill=(214, 92, 20))
        db.ellipse([c[0] - rad * 0.92, c[1] - rad * 0.95, c[0] + rad * 0.8, c[1] + rad * 0.7], fill=(255, 132, 36))
        db.ellipse([c[0] - rad * 0.5, c[1] - rad * 0.6, c[0] - rad * 0.1, c[1] - rad * 0.25], fill=(255, 236, 200))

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

    label((56, 40), "DON'T SHOOT THE PIGEONS!", 84, (255, 198, 40))
    label((60, 135), "The hero models: the Pigeon and the Turret", 34)
    pa = proj(flock[0][3] + np.array([0, -2.6, 0]))
    label((pa[0] - 40, pa[1] + 20), "PIGEON: DASH!", 50, (236, 64, 196))
    label((pa[0] - 40, pa[1] + 78), "wings tucked, 0.3 s burst, every pigeon from spawn", 28)
    tx, ty = 1235, 480
    label((tx, ty), "THE TURRET", 50, (255, 92, 100))
    label((tx, ty + 58), "player-manned sentry, fires toy paint shells", 28)
    label((tx, ty + 96), "red status light + sight lens = shot ready", 28)
    pc = proj(flock[2][3] + np.array([0, -2.6, 0]))
    label((pc[0], pc[1] + 20), "GOLD SKIN", 40, (255, 198, 40), "ma")
    label((W - 30, H - 24), "original meshes, group-owned  |  pigeon 6.2k tris  |  turret 10.4k tris", 24,
          (236, 242, 255), "rd")
    out = os.path.join(HERE, "showcase.png")
    im.convert("RGB").save(out)
    print(out)


if __name__ == "__main__":
    main()
