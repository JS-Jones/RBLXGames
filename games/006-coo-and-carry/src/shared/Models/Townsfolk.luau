--!strict
--[[
	Models/Townsfolk: recipients and their spots (owner: world-builder; style.md "The 12 recipients").
	M1/W1 builds the spots; the 12 figures (Townsfolk.build(id), <= 14 parts) arrive in W3.

	Townsfolk.spot(kind, town, opts?): Model   <= 4 parts. kind "window": a Cream sill ("Sill", PrimaryPart), 2 hinged
		shutters "ShutterL" / "ShutterR" in the town colour (closed over the window; attribute "Hinge" = the hinge
		x offset, the client swings them open 0.3 s), a Bark flower box with a flower strip. Pivot = the sill top centre
		in the wall plane, LookVector = out of the window (Layout.Recipients[id].spot). The window opening is 6 wide x 7
		tall above the sill; the shutters close it from outside (z = -0.4).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Town = require(script.Parent.Town)

local Townsfolk = {}

local F = Theme.Folk.Spot

function Townsfolk.spot(kind: string, town: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local m = Instance.new("Model")
	m.Name = "Spot"
	m:SetAttribute("Kind", kind)
	local sill = Util.add(m, "Sill", "Block", Vector3.new(7.4, 0.8, 1.8), CFrame.new(0, -0.4, -0.6), F.Sill)
	local roof = Town.Roof(town)
	for _, s in { -1, 1 } do
		local sh = Util.add(m, if s < 0 then "ShutterL" else "ShutterR", "Block", Vector3.new(3, 7, 0.4), CFrame.new(s * 1.5, 3.5, -0.4), roof)
		sh:SetAttribute("Hinge", s * 3)
	end
	Util.add(m, "FlowerBox", "Block", Vector3.new(6.4, 1.4, 1.4), CFrame.new(0, -1.5, -1.4), F.FlowerBox, Theme.Materials.Wood)
	return Util.finish(m, sill, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

return Townsfolk
