--!strict
--[[
	World/Haunts: ambient ghosts lurking on the cliff ledges, watching the table (owner: environment-artist).
	They say "ghost valley" at rest (round-1 F02). Low tiers only (Fog, Moss, Moon), body Transparency 0.7, Neon eyes,
	no Highlight, no collisions, all outside the playfield. Each Model is tagged "AmbientGhost" so the client can bob
	them (±0.5 stud, 3 s) and hide them during the Rex Rampage.

	Haunts.Build(world: Model): Model   -- workspace.World.Haunts
]]

local CollectionService = game:GetService("CollectionService")

local Util = require(script.Parent.Util)
local Valley = require(script.Parent.Valley)

local Theme = Util.Theme
local Layout = Util.Layout

local Haunts = {}

-- { builder, tier, side steps, step index, table y, along, scale }
local SPOTS = {
	{ "GhostRaptor", "Fog", "L", 2, 165, 0.5, 1.6 },
	{ "GhostTrike", "Moss", "L", 3, 292, 0.45, 1.5 },
	{ "GhostRaptor", "Moon", "R", 2, 205, 0.5, 1.6 },
	{ "GhostTrike", "Fog", "R", 3, 140, 0.4, 1.5 },
}

local BODY_ROLES = { Body = true, Belly = true, Shade = true, Limb = true, Crest = true, Mouth = true, Lid = true, Teeth = true }

function Haunts.Build(world: Model): Model
	local folder = Instance.new("Model")
	folder.Name = "Haunts"
	folder.Parent = world
	local models = Util.Models
	if not models then
		return folder
	end
	local look = Layout.toWorld(0, 150, 0)
	for i, s in SPOTS do
		local builder = models[s[1] :: string]
		local tier = Theme.Tiers[s[2] :: string]
		if not (builder and tier) then
			continue
		end
		local ok, m = pcall(builder)
		if not ok or typeof(m) ~= "Instance" or not m:IsA("Model") then
			continue
		end
		local g = m :: Model
		if models.ApplyGhostLook then
			pcall(models.ApplyGhostLook, g, tier)
		end
		for _, d in g:GetDescendants() do
			if d:IsA("Highlight") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				if d:GetAttribute("Role") == "Eye" then
					d.Material = Theme.Materials.Glow
					d.Transparency = 0
				elseif BODY_ROLES[d:GetAttribute("Role") :: string] then
					d.Transparency = math.max(d.Transparency, 0.7)
				end
			end
		end
		g.Name = "AmbientGhost" .. i
		g:ScaleTo(s[7] :: number)
		local steps = if s[3] == "L" then Valley.LEFT else Valley.RIGHT
		local base = Valley.ledgePoint(steps, s[4] :: number, s[5] :: number, s[6] :: number)
		-- the model pivot sits at the feet; face the table (models face -Z)
		local cf = CFrame.lookAt(base, Vector3.new(look.X, base.Y, look.Z))
		g:PivotTo(cf * CFrame.new(0, 0.2, 0))
		CollectionService:AddTag(g, "AmbientGhost")
		g:SetAttribute("BobAmplitude", 0.5)
		g:SetAttribute("BobPeriod", 3)
		g.Parent = folder
	end
	return folder
end

return Haunts
