--!strict
--[[
	Models/Geo rev 4: the world geometry every model builder reads (owner: world-builder). Thin wrapper over the
	frozen Shared/Layout (gameplay-engineer) and Models/Anchors, so the world never drifts from the sim.
	World space: +Z = south (the plaza), the machine faces +Z, the board plane is z = Geo.BoardZ.

	Geo.BoardZ, Geo.BackZ, Geo.GlassZ    board plane (-60) / back wall surface (-63) / glass inner surface (-57)
	Geo.HalfW (55), Geo.Top (272)        playfield half width / board top
	Geo.pegs(), Geo.kickers()            Layout.Pegs (148) / Layout.Kickers (24)
	Geo.bins(): { { i, x, mult } }       11 bins, left to right      Geo.dividers(): { number }
	Geo.deckY(k), Geo.ringY(k)           floor k's deck top / ring centre
	Geo.DeckZ0, Geo.DeckZ1, Geo.DeckZ    deck z range (-57..-49) and centre
	Geo.PileCenter, Geo.PileRadius, Geo.Booth, Geo.Anchors, Geo.Stairs
]]

local Shared = script.Parent.Parent

local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local Layout: any = require(Shared:WaitForChild("Layout") :: ModuleScript)
local Anchors = require(script.Parent.Anchors)

local Geo = {}

Geo.Layout = Layout
Geo.BoardZ = Layout.Board.Z :: number
Geo.BackZ = Layout.Board.ZBack :: number
Geo.GlassZ = Layout.Board.ZGlass :: number
Geo.HalfW = Layout.Board.XMax :: number
Geo.Top = Layout.Board.YMax :: number
Geo.PegDiameter = 1.6
Geo.FloorCount = Config.FloorCount :: number

function Geo.pegs(): { { id: number, x: number, y: number } }
	local out = {}
	for _, p in Layout.Pegs do
		table.insert(out, { id = p.id, x = p.x, y = p.y })
	end
	return out
end

function Geo.kickers(): { { id: number, ax: number, ay: number, bx: number, by: number, r: number } }
	local out = {}
	for _, k in Layout.Kickers do
		table.insert(out, { id = k.id, ax = k.ax, ay = k.ay, bx = k.bx, by = k.by, r = k.r })
	end
	return out
end

function Geo.bins(): { { i: number, x: number, mult: number } }
	local out = {}
	for _, b in Layout.Bins do
		table.insert(out, { i = b.index, x = b.x, mult = Config.Bins.Mult[b.index] })
	end
	return out
end

function Geo.dividers(): { number }
	local out = {}
	for _, w in Layout.Walls do
		if w.kind == "Divider" then
			table.insert(out, w.ax)
		end
	end
	return out
end

function Geo.deckY(k: number): number
	return Config.Floors[k].Y
end

function Geo.ringY(k: number): number
	return Layout.Rings[k].y
end

Geo.DeckZ0 = Geo.GlassZ -- -57
Geo.DeckZ1 = Geo.GlassZ + 8 -- -49
Geo.DeckZ = Layout.RailZ :: number -- -53

Geo.Anchors = Anchors
Geo.Stairs = Anchors.Stairs
Geo.PileCenter = Layout.Pile.Center :: Vector3
Geo.PileRadius = Layout.Pile.Radius :: number
Geo.Booth = Anchors.UpgradeBooth

return Geo
