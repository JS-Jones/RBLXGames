#!/usr/bin/env python3
"""Render a game's world to PNGs so the art director and creative director can see it.

Usage:
    python3 scripts/render_map.py <game> [--version N] [--slot N] [--out DIR]
    python3 scripts/render_map.py --from-json dump.json --out DIR      # re-render a saved dump offline (fast, free)
    --setup scene.luau   extra Luau run after World.Build() and before the dump, e.g. a game's store/scene.luau
              that places showcase models (client-rendered things like ghosts or player orbs) for review and store shots.
              It runs inside a pcall; its error, if any, is reported as info.setup.
    --shot name:ex,ey,ez:tx,ty,tz[:WxH]   extra perspective shot(s) from eye to target, e.g. for the icon:
              --shot icon:12,9,-14:0,5,0:1024x1024        (repeatable; works with --from-json)

On a headless Roblox server (Open Cloud Luau Execution) with the Saved version loaded, it:
  1. calls ServerScriptService.Server.World.Build() if workspace.World doesn't exist yet
  2. dumps every visible BasePart in workspace (CFrame, size, colour, material, shape, transparency)
Then it renders with PIL to <game>/reviews/renders/:
  top.png (plan view), side.png (looking north), iso.png (isometric, shaded faces),
  hero.png + hero_alt.png (1920x1080 perspective shots with sky, fog and Neon glow, for review and store
  thumbnails), and dump.json. Aim the hero shot with workspace.World:SetAttribute("HeroCamera", CFrame.lookAt(eye, target)).
Approximate: balls and cylinders are drawn as their bounding boxes in iso and side views, and as ellipses from the top.
"""

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from roblox_api import game_dir, run_luau, slot_for_tests

DUMP_LUAU = r"""
local HttpService = game:GetService("HttpService")
local SSS = game:GetService("ServerScriptService")
local info = {}
if not workspace:FindFirstChild("World") then
	local server = SSS:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	if mod then
		local ok, err = pcall(function() require(mod).Build() end)
		info.build = if ok then "built" else ("error: " .. tostring(err))
	else
		info.build = "no World module"
	end
else
	info.build = "already present"
end
--[[SETUP]]
task.wait(1)
local function r(n) return math.floor(n * 100 + 0.5) / 100 end
local parts = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d.Transparency < 0.97 then
		local c = { d.CFrame:GetComponents() }
		for i = 1, 12 do c[i] = r(c[i]) end
		local shape = d.ClassName
		if d:IsA("Part") then shape = d.Shape.Name end
		table.insert(parts, { c, { r(d.Size.X), r(d.Size.Y), r(d.Size.Z) }, d.Color:ToHex(), r(d.Transparency), d.Material.Name, shape })
		if #parts >= 20000 then break end
	end
end
info.count = #parts
local world = workspace:FindFirstChild("World")
local hero = world and world:GetAttribute("HeroCamera")
if typeof(hero) == "CFrame" then
	local c = { hero:GetComponents() }
	for i = 1, 12 do c[i] = r(c[i]) end
	info.heroCamera = c
end
local Lighting = game:GetService("Lighting")
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
info.lighting = {
	clockTime = Lighting.ClockTime,
	ambient = Lighting.OutdoorAmbient:ToHex(),
	atmosphere = if atmo then atmo.Color:ToHex() else nil,
	decay = if atmo then atmo.Decay:ToHex() else nil,
	haze = if atmo then atmo.Haze else 0,
}
return HttpService:JSONEncode({ info = info, parts = parts })
"""

UNIT_CORNERS = np.array([[sx, sy, sz] for sx in (-.5, .5) for sy in (-.5, .5) for sz in (-.5, .5)])
# Box faces as corner indices (matching UNIT_CORNERS order) with local normals.
FACES = [
    ((4, 5, 7, 6), (1, 0, 0)), ((0, 2, 3, 1), (-1, 0, 0)),
    ((2, 6, 7, 3), (0, 1, 0)), ((0, 1, 5, 4), (0, -1, 0)),
    ((1, 3, 7, 5), (0, 0, 1)), ((0, 4, 6, 2), (0, 0, -1)),
]
LIGHT = np.array([0.4, 0.8, 0.3]) / np.linalg.norm([0.4, 0.8, 0.3])
BG = (24, 26, 32, 255)


def parse(parts_raw):
    parts = []
    for c, size, hexcol, transp, material, shape in parts_raw:
        pos = np.array(c[0:3])
        rot = np.array(c[3:12]).reshape(3, 3)
        size = np.array(size)
        unit = UNIT_CORNERS.copy()
        faces = [(idx, rot @ np.array(n, dtype=float)) for idx, n in FACES]
        if shape in ("WedgePart", "Wedge"):
            # slope rises from the front (-Z) bottom edge to the back (+Z) top edge
            unit[2] = unit[0]
            unit[6] = unit[4]
            n = np.array([0.0, size[2], -size[1]])
            faces[2] = ((0, 4, 7, 3), rot @ (n / (np.linalg.norm(n) or 1)))
            del faces[5]
        elif shape in ("CornerWedgePart", "CornerWedge"):
            # approximate: one tall corner (+X, top, -Z), the other top corners drop to the base
            for i in (2, 3, 7):
                unit[i] = unit[i - 2]
            faces = [(idx, n) for idx, n in faces if idx != (2, 6, 7, 3)]
            faces.append(((0, 6, 5), rot @ np.array([-size[1] * size[2], size[0] * size[2], size[0] * size[1]]) / (np.linalg.norm([size[1] * size[2], size[0] * size[2], size[0] * size[1]]) or 1)))
            faces.append(((1, 6, 0), rot @ np.array([-size[1] * size[2], size[0] * size[2], 0.0]) / (np.linalg.norm([size[1] * size[2], size[0] * size[2]]) or 1)))
        corners = pos + (unit * size) @ rot.T
        col = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
        parts.append({"pos": pos, "rot": rot, "size": size, "corners": corners, "color": col,
                      "alpha": int(255 * (1 - transp)), "material": material, "shape": shape, "faces": faces})
    return parts


def shade(color, k, material):
    k = max(0.25, min(1.25, k))
    if material == "Neon":
        k = max(k, 1.15)
    return tuple(min(255, int(ch * k)) for ch in color)


def hull(points):
    pts = sorted(set(map(tuple, np.round(points, 2))))
    if len(pts) <= 2:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def fit(all2d, size=1600, pad=40):
    lo, hi = all2d.min(axis=0), all2d.max(axis=0)
    span = np.maximum(hi - lo, 1e-3)
    scale = (size - 2 * pad) / span.max()
    w = int(span[0] * scale + 2 * pad)
    h = int(span[1] * scale + 2 * pad)
    return lo, scale, (max(w, 64), max(h, 64)), pad


def render_ortho(parts, axes, depth_key, flip_y, out, ss=2):
    """axes: which world axes map to image x/y; depth_key: draw order (low first)."""
    pts = np.concatenate([p["corners"][:, axes] for p in parts])
    lo, scale, (w, h), pad = fit(pts)
    img = Image.new("RGBA", (w * ss, h * ss), BG)
    draw = ImageDraw.Draw(img, "RGBA")
    ys = np.concatenate([p["corners"][:, 1] for p in parts])
    ymin, ymax = ys.min(), max(ys.max(), ys.min() + 1)
    for p in sorted(parts, key=depth_key):
        p2 = (p["corners"][:, axes] - lo) * scale + pad
        if flip_y:
            p2[:, 1] = h - p2[:, 1]
        poly = [(x * ss, y * ss) for x, y in hull(p2)]
        if len(poly) < 3:
            continue
        top = p["corners"][:, 1].max()
        k = 0.65 + 0.5 * (top - ymin) / (ymax - ymin)
        fill = shade(p["color"], k, p["material"]) + (p["alpha"],)
        if p["shape"] == "Ball" and axes == [0, 2]:
            xs, yy = [q[0] for q in poly], [q[1] for q in poly]
            draw.ellipse([min(xs), min(yy), max(xs), max(yy)], fill=fill)
        else:
            draw.polygon(poly, fill=fill, outline=(0, 0, 0, 70))
    img.resize((w, h), Image.LANCZOS).save(out)


def render_iso(parts, out, ss=2):
    yaw, pitch = math.radians(45), math.radians(-35.264)  # negative = camera above, looking down
    ry = np.array([[math.cos(yaw), 0, math.sin(yaw)], [0, 1, 0], [-math.sin(yaw), 0, math.cos(yaw)]])
    rx = np.array([[1, 0, 0], [0, math.cos(pitch), -math.sin(pitch)], [0, math.sin(pitch), math.cos(pitch)]])
    view = rx @ ry  # world -> camera; camera looks along +z
    cam_dir = view.T @ np.array([0, 0, 1.0])  # view direction in world space
    allp = np.concatenate([p["corners"] for p in parts]) @ view.T
    lo, scale, (w, h), pad = fit(allp[:, :2])
    img = Image.new("RGBA", (w * ss, h * ss), BG)
    draw = ImageDraw.Draw(img, "RGBA")
    polys = []
    for p in parts:
        cam = p["corners"] @ view.T
        for idx, n in p["faces"]:
            if n @ cam_dir >= 0:  # facing away from the camera
                continue
            q = cam[list(idx)]
            depth = (q[:, 2].max(), q[:, 2].mean())  # farthest point first: big floors go under things
            xy = (q[:, :2] - lo) * scale + pad
            xy[:, 1] = h - xy[:, 1]
            k = 0.55 + 0.6 * max(0.0, float(n @ LIGHT))
            polys.append((depth, [(x * ss, y * ss) for x, y in xy], shade(p["color"], k, p["material"]) + (p["alpha"],)))
    for _, poly, fill in sorted(polys, key=lambda t: (-t[0][0], -t[0][1])):
        draw.polygon(poly, fill=fill, outline=(0, 0, 0, 60))
    img.resize((w, h), Image.LANCZOS).save(out)


def _hex(h, default):
    try:
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    except (TypeError, ValueError, IndexError):
        return default


def _clip_near(poly_cam, near):
    """Sutherland-Hodgman clip of a camera-space polygon against z >= near."""
    out = []
    n = len(poly_cam)
    for i in range(n):
        a, b = poly_cam[i], poly_cam[(i + 1) % n]
        ina, inb = a[2] >= near, b[2] >= near
        if ina:
            out.append(a)
        if ina != inb:
            t = (near - a[2]) / (b[2] - a[2])
            out.append(a + (b - a) * t)
    return out


def _raster_tri(P, Z, color, zb, cb, nb, alpha, neon):
    """Z-buffered flat triangle. P: 3x2 screen px, Z: 3 camera depths (all >= near)."""
    Hs, Ws = zb.shape
    x0, y0 = P[0]
    x1, y1 = P[1]
    x2, y2 = P[2]
    xmin, xmax = max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 1, Ws - 1)
    ymin, ymax = max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 1, Hs - 1)
    if xmin > xmax or ymin > ymax:
        return
    denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
    if abs(denom) < 1e-9:
        return
    X = np.arange(xmin, xmax + 1)[None, :] + 0.5
    Y = np.arange(ymin, ymax + 1)[:, None] + 0.5
    w0 = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / denom
    w1 = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / denom
    w2 = 1 - w0 - w1
    inside = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
    if not inside.any():
        return
    z = 1.0 / (w0 / Z[0] + w1 / Z[1] + w2 / Z[2])
    zr = zb[ymin:ymax + 1, xmin:xmax + 1]
    m = inside & (z < zr)
    if not m.any():
        return
    cr = cb[ymin:ymax + 1, xmin:xmax + 1]
    if alpha >= 0.999:
        zr[m] = z[m]
        cr[m] = color
        nb[ymin:ymax + 1, xmin:xmax + 1][m] = neon
    else:
        cr[m] = cr[m] * (1 - alpha) + np.asarray(color) * alpha


def render_persp(parts, out, info, view="hero", size=(1920, 1080), ss=2):
    """Perspective 'hero shot' for review and store thumbnails (z-buffered, flat-shaded, fog, Neon glow).
    Camera: World attribute HeroCamera (CFrame) if set, otherwise an elevated diagonal view of the scene.
    view='alt' looks from the opposite diagonal."""
    from PIL import ImageFilter

    W, H = size[0] * ss, size[1] * ss
    centers = np.array([p["pos"] for p in parts])
    lo, hi = np.percentile(centers, 5, axis=0), np.percentile(centers, 95, axis=0)
    target = (lo + hi) / 2
    span = max(float(np.max(hi - lo)), 40.0)
    hero = info.get("heroCamera")
    if hero and view == "hero":
        eye = np.array(hero[0:3], dtype=float)
        fwd = -np.array(hero[3:12], dtype=float).reshape(3, 3)[:, 2]  # CFrame LookVector = -Z column
    else:
        d = np.array([-0.8, 0.5, -0.8]) if view == "hero" else np.array([0.8, 0.45, 0.8])
        eye = target + d * span * 0.85
        fwd = target - eye
    fwd = fwd / np.linalg.norm(fwd)
    right = np.cross(fwd, [0, 1, 0])
    right = right / (np.linalg.norm(right) or 1)
    up = np.cross(right, fwd)
    fpx = (W / 2) / math.tan(math.radians(70) / 2)
    near, far = 0.5, span * 4

    light = info.get("lighting") or {}
    sky_top = np.array(_hex(light.get("decay"), (90, 140, 210)), dtype=float)
    sky_bot = np.array(_hex(light.get("atmosphere"), (190, 215, 240)), dtype=float)
    clock = light.get("clockTime", 14) or 14
    if clock < 6 or clock > 19:
        sky_top *= 0.35
        sky_bot *= 0.55
    grad = np.linspace(0, 1, H)[:, None, None]
    cb = np.repeat(sky_top[None, None, :] * (1 - grad) + sky_bot[None, None, :] * grad, W, axis=1)
    zb = np.full((H, W), np.inf)
    nb = np.zeros((H, W), dtype=bool)

    def to_cam(pts):
        v = pts - eye
        return np.stack([v @ right, v @ up, v @ fwd], axis=-1)

    def project(c):
        return (W / 2 + fpx * c[0] / c[2], H / 2 - fpx * c[1] / c[2])

    opaque, transparent = [], []
    for p in parts:
        (opaque if p["alpha"] >= 250 else transparent).append(p)
    transparent.sort(key=lambda p: -float(to_cam(p["pos"][None, :])[0][2]))

    for p in opaque + transparent:
        alpha = p["alpha"] / 255
        neon = p["material"] == "Neon"
        cam = to_cam(p["corners"])
        if cam[:, 2].max() < near:
            continue
        if p["shape"] == "Ball":
            c = to_cam(p["pos"][None, :])[0]
            r = float(p["size"].min()) / 2
            if c[2] - r < near:
                continue
            rpx = fpx * r / c[2]
            cx, cy = project(c)
            x0, x1 = max(int(cx - rpx), 0), min(int(cx + rpx) + 1, W - 1)
            y0, y1 = max(int(cy - rpx), 0), min(int(cy + rpx) + 1, H - 1)
            if x0 > x1 or y0 > y1:
                continue
            X = (np.arange(x0, x1 + 1)[None, :] + 0.5 - cx) / rpx
            Y = (np.arange(y0, y1 + 1)[:, None] + 0.5 - cy) / rpx
            d2 = X * X + Y * Y
            inside = d2 < 1
            nz = np.sqrt(np.clip(1 - d2, 0, 1))
            z = c[2] - r * nz
            nw = X[..., None] * right + (-Y)[..., None] * up + (-nz)[..., None] * fwd
            k = 0.55 + 0.6 * np.clip(nw @ LIGHT, 0, None)
            if neon:
                k = np.maximum(k, 1.15)
            col = np.clip(np.asarray(p["color"], dtype=float)[None, None, :] * k[..., None], 0, 255)
            zr = zb[y0:y1 + 1, x0:x1 + 1]
            m = inside & (z < zr)
            cr = cb[y0:y1 + 1, x0:x1 + 1]
            if alpha >= 0.999:
                zr[m] = z[m]
                cr[m] = col[m]
                nb[y0:y1 + 1, x0:x1 + 1][m] = neon
            else:
                cr[m] = cr[m] * (1 - alpha) + col[m] * alpha
            continue
        for idx, n in p["faces"]:
            face_world = p["corners"][list(idx)]
            if n @ (face_world.mean(axis=0) - eye) >= 0:
                continue
            clipped = _clip_near([c for c in cam[list(idx)]], near)
            if len(clipped) < 3:
                continue
            k = 0.55 + 0.6 * max(0.0, float(n @ LIGHT))
            col = shade(p["color"], k, p["material"])
            pts = [project(c) for c in clipped]
            for t in range(1, len(clipped) - 1):
                _raster_tri(np.array([pts[0], pts[t], pts[t + 1]]),
                            np.array([clipped[0][2], clipped[t][2], clipped[t + 1][2]]),
                            col, zb, cb, nb, alpha, neon)

    hit = np.isfinite(zb)
    fog = np.clip(np.where(hit, zb, 0) / far, 0, 1)[..., None] * 0.6
    cb = np.where(hit[..., None], cb * (1 - fog) + sky_bot[None, None, :] * fog, cb)
    img = Image.fromarray(np.clip(cb, 0, 255).astype(np.uint8), "RGB")
    if nb.any():
        glow_arr = np.where(nb[..., None], cb, 0).astype(np.uint8)
        glow = Image.fromarray(glow_arr, "RGB").filter(ImageFilter.GaussianBlur(14 * ss))
        img = Image.fromarray(np.clip(np.asarray(img, dtype=float) + np.asarray(glow, dtype=float) * 0.9, 0, 255).astype(np.uint8))
    img.resize(size, Image.LANCZOS).save(out)

def render_all(dump: dict, out_dir: Path, shots: list[str] | None = None):
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "dump.json").write_text(json.dumps(dump))
    parts = parse(dump["parts"])
    if not parts:
        print("No visible parts to render.")
        return 1
    render_ortho(parts, [0, 2], lambda p: p["corners"][:, 1].max(), False, out_dir / "top.png")
    render_ortho(parts, [0, 1], lambda p: -p["pos"][2], True, out_dir / "side.png")
    render_iso(parts, out_dir / "iso.png")
    info = dump.get("info", {})
    render_persp(parts, out_dir / "hero.png", info, "hero")
    render_persp(parts, out_dir / "hero_alt.png", info, "alt")
    for shot in shots or []:
        # name:ex,ey,ez:tx,ty,tz[:WxH]   e.g. icon:10,8,-12:0,5,0:1024x1024
        bits = shot.split(":")
        eye = [float(v) for v in bits[1].split(",")]
        tgt = [float(v) for v in bits[2].split(",")]
        size = tuple(int(v) for v in bits[3].split("x")) if len(bits) > 3 else (1920, 1080)
        f = np.array(tgt) - np.array(eye)
        f = f / np.linalg.norm(f)
        r = np.cross(f, [0, 1, 0]); r = r / (np.linalg.norm(r) or 1)
        u = np.cross(r, f)
        rot = np.stack([r, u, -f], axis=1)  # CFrame rotation columns: right, up, back
        shot_info = dict(info, heroCamera=eye + list(rot.reshape(-1)))
        render_persp(parts, out_dir / f"{bits[0]}.png", shot_info, "hero", size=size)
        print(f"  custom shot {bits[0]}.png")
    print(f"Rendered {len(parts)} parts to {out_dir}/: top.png, side.png, iso.png, hero.png, hero_alt.png")
    return 0


def main() -> int:
    argv = sys.argv[1:]
    opts = {}
    shots = []
    while "--shot" in argv:
        i = argv.index("--shot")
        shots.append(argv[i + 1])
        del argv[i:i + 2]
    for flag in ("--version", "--slot", "--out", "--from-json", "--setup"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = argv[i + 1]
            del argv[i:i + 2]
    if "--from-json" in opts:
        dump = json.loads(Path(opts["--from-json"]).read_text())
        return render_all(dump, Path(opts.get("--out", ".")), shots)
    if len(argv) != 1:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    slot = slot_for_tests(gdir.name, int(opts["--slot"]) if "--slot" in opts else None)
    version = int(opts["--version"]) if "--version" in opts else None
    print(f"Dumping world from place {slot['placeId']} version {version or 'latest'}...")
    script = DUMP_LUAU
    if "--setup" in opts:
        setup_src = "\n".join(l for l in Path(opts["--setup"]).read_text().splitlines() if not l.startswith("--!"))
        script = script.replace("--[[SETUP]]", "do\n\tlocal okSetup, errSetup = pcall(function()\n" + setup_src
                                + "\n\tend)\n\tinfo.setup = if okSetup then \"ok\" else (\"error: \" .. tostring(errSetup))\nend", 1)
        print(f"With setup script {opts['--setup']}")
    out = run_luau(slot, script, version)
    if out["state"] != "COMPLETE":
        for line in out["logs"]:
            print(line)
        print(f"Dump failed: {out['state']}: {out['error']}")
        return 1
    dump = json.loads(out["results"][0])
    print(f"World: {dump['info']}")
    return render_all(dump, Path(opts.get("--out", gdir / "reviews" / "renders")), shots)


if __name__ == "__main__":
    sys.exit(main())
