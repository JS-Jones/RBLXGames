#!/usr/bin/env python3
"""Render a game's world to PNGs so the art director and creative director can see it.

Usage:
    python3 scripts/render_map.py <game> [--version N] [--slot N] [--out DIR]
    python3 scripts/render_map.py --from-json dump.json --out DIR      # re-render a saved dump offline

On a headless Roblox server (Open Cloud Luau Execution) with the Saved version loaded, it:
  1. calls ServerScriptService.Server.World.Build() if workspace.World doesn't exist yet
  2. dumps every visible BasePart in workspace (CFrame, size, colour, material, shape, transparency)
Then it renders with PIL to <game>/reviews/renders/:
  top.png (plan view), side.png (looking north), iso.png (isometric, shaded faces), and dump.json.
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
        corners = pos + (UNIT_CORNERS * size) @ rot.T
        col = tuple(int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
        parts.append({"pos": pos, "rot": rot, "size": size, "corners": corners, "color": col,
                      "alpha": int(255 * (1 - transp)), "material": material, "shape": shape})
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
        for idx, n_local in FACES:
            n = p["rot"] @ np.array(n_local, dtype=float)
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


def render_all(dump: dict, out_dir: Path):
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "dump.json").write_text(json.dumps(dump))
    parts = parse(dump["parts"])
    if not parts:
        print("No visible parts to render.")
        return 1
    render_ortho(parts, [0, 2], lambda p: p["corners"][:, 1].max(), False, out_dir / "top.png")
    render_ortho(parts, [0, 1], lambda p: -p["pos"][2], True, out_dir / "side.png")
    render_iso(parts, out_dir / "iso.png")
    print(f"Rendered {len(parts)} parts to {out_dir}/top.png, side.png, iso.png")
    return 0


def main() -> int:
    argv = sys.argv[1:]
    opts = {}
    for flag in ("--version", "--slot", "--out", "--from-json"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = argv[i + 1]
            del argv[i:i + 2]
    if "--from-json" in opts:
        dump = json.loads(Path(opts["--from-json"]).read_text())
        return render_all(dump, Path(opts.get("--out", ".")))
    if len(argv) != 1:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    slot = slot_for_tests(gdir.name, int(opts["--slot"]) if "--slot" in opts else None)
    version = int(opts["--version"]) if "--version" in opts else None
    print(f"Dumping world from place {slot['placeId']} version {version or 'latest'}...")
    out = run_luau(slot, DUMP_LUAU, version)
    if out["state"] != "COMPLETE":
        for line in out["logs"]:
            print(line)
        print(f"Dump failed: {out['state']}: {out['error']}")
        return 1
    dump = json.loads(out["results"][0])
    print(f"World: {dump['info']}")
    return render_all(dump, Path(opts.get("--out", gdir / "reviews" / "renders")))


if __name__ == "__main__":
    sys.exit(main())
