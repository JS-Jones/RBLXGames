#!/usr/bin/env python3
"""Renders the real, dressed World (game 008) offline with the mesh previews: dumps every visible part from a Saved
version on a headless server (names, CFrames, sizes, colours, MeshPart node names), then draws Parts as boxes and
MeshParts with our own baked nodes (assets/out/*_nodes.pkl). Owner: world-builder.

    python3 games/008-fork-duel/assets/world_render.py --version N [--from-json]
Writes reviews/renders/cafe.png (hero + overview), duel_view.png and world_dump.json.
"""
import json
import os
import pickle
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import common as C  # noqa: E402

sys.path.insert(0, os.path.join(C.ROOT, "scripts"))

DUMP = r"""
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local World = require(game.ServerScriptService.Server.World)
local Models = require(RS.Shared.Models)
local w = World.Build()
Models.Mesh.load("Cafe")
Models.Mesh.load("Fork")
Models.Mesh.load("Cake")
World.Dress()
-- a duel in progress on table 2 (and a cake on every table) for the shots
for i, t in World.Tables() do
	local o = (t.PrimaryPart :: BasePart).CFrame
	local cake = Models.Cake.build(({ "Strawberry", "Choc", "Lemon" })[(i - 1) % 3 + 1])
	cake:PivotTo(o * CFrame.new(0.4, 0, 0.8))
	cake.Parent = w
	for side = 1, 2 do
		local s = if side == 1 then -1 else 1
		local f = Models.Fork.build(side)
		local piv = o * CFrame.new(-s * 1.3, 1.7, s * 11)
		local tip = o * Vector3.new(-s * 0.2 + 0.4, 0.05, if side == 1 then -0.5 else 2.4)
		Models.Fork.pose(f, piv, tip, 0.3)
		f.Parent = w
	end
end
local function r(n) return math.floor(n * 1000 + 0.5) / 1000 end
local parts = {}
for _, d in w:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 0.97 then
		local c = { d.CFrame:GetComponents() }
		for i = 1, 12 do c[i] = r(c[i]) end
		local node = d:GetAttribute("Node") or d.Name
		table.insert(parts, { c, { r(d.Size.X), r(d.Size.Y), r(d.Size.Z) }, d.Color:ToHex(), r(d.Transparency),
			d.Material.Name, if d:IsA("Part") then d.Shape.Name else d.ClassName, d.Name, node })
	end
end
local hero = w:GetAttribute("HeroCamera")
local hc = nil
if typeof(hero) == "CFrame" then
	hc = { hero:GetComponents() }
end
local tabs = {}
for i, t in World.Tables() do
	tabs[i] = { (t.PrimaryPart :: BasePart).CFrame:GetComponents() }
end
return HttpService:JSONEncode({ parts = parts, hero = hc, tables = tabs })
"""


def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def load_nodes():
    out = {}
    for pack in ("fork", "cake", "cafe"):
        for nd in pickle.load(open(os.path.join(C.OUT, f"{pack}_nodes.pkl"), "rb")):
            out[(pack, nd["name"])] = nd
    return out


PACK_OF = {}
for n in ("Pommel", "Grip", "Trim", "Collar", "Seg1", "Seg2", "Seg3", "Joint1", "Joint2", "Head", "Gem"):
    PACK_OF[n] = "fork"
for n in ("Body", "Glaze", "Cream", "Fruit", "Glow", "SplatBody", "SplatCrumbs", "SplatCream", "SplatFruit"):
    PACK_OF[n] = "cake"
for n in ("Cloth", "TableRim", "TableBase", "Plate", "ChairFrame", "ChairCushion", "Shade", "Bulb", "Stand", "Dome", "Mug", "Jar"):
    PACK_OF[n] = "cafe"


def scene(dump, nodes):
    out = []
    for c, size, hexcol, transp, material, shape, name, node in dump["parts"]:
        pos = np.array(c[:3])
        R = np.array(c[3:12]).reshape(3, 3)
        col = hexrgb(hexcol)
        if shape == "MeshPart" and (PACK_OF.get(node), node) in nodes:
            nd = nodes[(PACK_OF[node], node)]
            lo, hi = nd["v"].min(0), nd["v"].max(0)
            centre, base = (lo + hi) / 2, np.maximum(hi - lo, 1e-6)
            sc = np.asarray(size) / base
            nd2 = dict(nd)
            nd2["v"] = (nd["v"] - centre)
            tint = col if (col < 0.99).any() else None
            inst = C.inst(nd2, R, pos, tint=tint, scale=sc)
            if material == "Neon":
                inst["emissive"] = 1.6
            if transp > 0.3:
                continue  # glass domes: skip in the preview
            out.append(inst)
        elif shape == "MeshPart":
            continue
        else:
            if transp > 0.5:
                continue
            em = 1.5 if material == "Neon" else 0.0
            b = C.box(name, (0, 0, 0), size, col, rough=0.7, emissive=em)
            b["v"] = b["v"] @ R.T + pos
            b["n"] = b["n"] @ R.T
            if name in ("Ceiling", "SkyPanel", "WallFront", "Glass"):
                b["shadow"] = False
            out.append(b)
    return out


def main():
    jpath = os.path.join(C.REN, "world_dump.json")
    if "--from-json" in sys.argv:
        dump = json.load(open(jpath))
    else:
        from roblox_api import run_luau, slot_for_tests
        ver = int(sys.argv[sys.argv.index("--version") + 1])
        res = run_luau(slot_for_tests("008-fork-duel", None), DUMP, ver)
        if res.get("error"):
            print(res)
            sys.exit(1)
        dump = json.loads(res["results"][0])
        json.dump(dump, open(jpath, "w"))
    nodes = load_nodes()
    sc = scene(dump, nodes)
    o = np.array(dump["tables"][1][:3])
    key = (0.55, 0.75, 0.35)
    tiles = []
    h = dump.get("hero")
    if h:
        eye = np.array(h[:3])
        fwd = -np.array(h[3:12]).reshape(3, 3)[:, 2]
        tiles.append(C.label(C.render(sc, eye, eye + fwd * 20, 1280, 720, 70, key=key, shadow_center=o, shadow_ext=60, ss=1), "Hero camera"))
    tiles.append(C.label(C.render(sc, (40, 24, -50), (0, 2, 0), 1280, 720, 70, key=key, shadow_center=(0, 0, 0), shadow_ext=70, ss=1), "Cafe overview"))
    C.sheet(tiles, 1, os.path.join(C.REN, "cafe.png"))
    duel = C.render(sc, o + [0, 10.5, -22], o + [0, 0, 0.5], 1280, 760, 60, key=key, shadow_center=o, shadow_ext=20, ss=1)
    C.label(duel, "Duel camera, table 2 (side 1)").save(os.path.join(C.REN, "duel_view.png"))
    print("-> reviews/renders/cafe.png, duel_view.png")


if __name__ == "__main__":
    main()
