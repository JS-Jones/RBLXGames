--!strict
--[[
	World/Areas: the mining areas, their gates, trails, zones and veins (owner: world-builder; contract §2.5, §2.7, §7).

	AreasWorld.build(root)        World.Areas.<id> (edge, quarry, cave, core) with Ground, Gate (quarry, cave),
	        Trail, Landmark and Zone (invisible ZoneVolume, attribute Zone = the Theme.Zones key); World.Veins with
	        Vein_<id> for every Anchors.Veins entry (attributes VeinId, Area, Tier, Rocks, Max).
	AreasWorld.open(root, area, animate)    the gate boulders tumble outward and fade (animate) or vanish; the
	        area model gets attribute Open = true.
	AreasWorld.close(root, area)  rebuilds a closed gate (rebirth).
	AreasWorld.setVein(root, id, left)
	Area pads -> areas: Anchors.PadArea (area1 quarry, area2 cave; M2: magma, diamond, elemental).
]]

local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Shared = RS:WaitForChild("Shared")
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Anchors: any = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Cfg = require(script.Parent.Cfg)

local AreasWorld = {}

local TRAILS: { [string]: { Vector3 } } = {
	edge = { Vector3.new(80, 250, -104), Vector3.new(100, 250, -90), Vector3.new(116, 250, -77) },
	quarry = { Vector3.new(-66, 250, -80), Vector3.new(-90, 250, -80), Vector3.new(-126, 232, -80), Vector3.new(-134, 232, -74) },
	cave = { Vector3.new(-128, 232, -86), Vector3.new(-150, 232, -94), Vector3.new(-164, 226, -94), Vector3.new(-172, 226, -104), Vector3.new(-172, 226, -112) },
}

local function zone(parent: Instance, name: string, cf: CFrame, size: Vector3)
	local z = Instance.new("Part")
	z.Name = "Zone"
	z.Anchored = true
	z.CanCollide = false
	z.CanQuery = false
	z.CanTouch = false
	z.Transparency = 1
	z.CastShadow = false
	z.Size = size
	z.CFrame = cf
	z:SetAttribute("Zone", name)
	z.Parent = parent
end

local function folder(parent: Instance, name: string): Model
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Model") then
		return f
	end
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function gateText(area: string): string
	local name = Content.Areas[area] and string.upper(Content.Areas[area].Name) or string.upper(area)
	local padId = nil
	for id, a in Anchors.PadArea do
		if a == area then
			padId = id
		end
	end
	local price = padId and Cfg.padPrice(padId)
	if price then
		return name .. "\n" .. string.format(Content.Areas.Locked, string.sub(Models.Mk.money(price), 2))
	end
	return name
end

local function buildGate(areaModel: Model, area: string)
	local a = Anchors.Areas[area]
	if not a or not a.gate then
		return
	end
	local old = areaModel:FindFirstChild("Gate")
	if old then
		old:Destroy()
	end
	local g = Models.Area.gate(Anchors.Areas[area].theme, gateText(area), { anchored = true })
	g:PivotTo(a.gate)
	g.Parent = areaModel
	areaModel:SetAttribute("Open", false)
end

function AreasWorld.build(root: Instance)
	local areas = folder(root, "Areas")
	-- core zone
	local core = folder(areas, "core")
	zone(core, "Core", Anchors.Core.zone.cf, Anchors.Core.zone.size)
	for _, id in { "edge", "quarry", "cave" } do
		local a = Anchors.Areas[id]
		local m = folder(areas, id)
		local ground = if id == "edge" then Models.Area.edge({ anchored = true }) elseif id == "quarry" then Models.Area.quarry({ anchored = true }) else Models.Area.cave({ anchored = true })
		ground.Name = "Ground"
		ground.Parent = m
		local lm = ground:FindFirstChild("Landmark")
		if lm then
			lm.Parent = m
		end
		local accent = Theme.Areas[a.theme].Accent
		local trail = Models.Area.trail(TRAILS[id], accent, { anchored = true })
		trail.Parent = m
		zone(m, a.theme, a.zone.cf, a.zone.size)
		buildGate(m, id)
		m:SetAttribute("Open", a.gate == nil)
		m:SetAttribute("Walk", math.floor(a.walk + 0.5))
	end
	-- veins
	local veins = folder(root, "Veins")
	for area, list in Anchors.Veins do
		local cfg = Cfg.veins(area)
		for i, e in list do
			local c = cfg[i] or { tier = "stone", rocks = 3 }
			local size = if e.big then "big" elseif area == "edge" then "small" else "medium"
			local v = Models.Mine.vein(c.tier, { size = size, seed = i * 31 + #area, rocks = c.rocks, anchored = true })
			v.Name = "Vein_" .. e.id
			v:PivotTo(CFrame.new(e.pos))
			v:SetAttribute("VeinId", e.id)
			v:SetAttribute("Area", area)
			v.Parent = veins
		end
	end
end

function AreasWorld.open(root: Instance, area: string, animate: boolean)
	local areas = root:FindFirstChild("Areas")
	local m = areas and areas:FindFirstChild(area)
	if not m then
		return
	end
	m:SetAttribute("Open", true)
	local gate = m:FindFirstChild("Gate")
	if not gate then
		return
	end
	if not animate then
		gate:Destroy()
		return
	end
	local centre = (gate :: Model):GetPivot().Position
	local fade = TweenInfo.new(Theme.AreaGate.TumbleTime + 0.4)
	for _, p in gate:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.Anchored = false
			local out = p.Position - centre
			local dir = Vector3.new(out.X, 0, out.Z)
			dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, 1)
			p.AssemblyLinearVelocity = dir * 18 + Vector3.new(0, 22, 0)
			p.AssemblyAngularVelocity = Vector3.new(math.random() * 6 - 3, math.random() * 6 - 3, math.random() * 6 - 3)
			TweenService:Create(p, fade, { Transparency = 1 }):Play()
		end
	end
	gate.Name = "GateTumbling"
	Debris:AddItem(gate, Theme.AreaGate.TumbleTime + 0.6)
end

function AreasWorld.close(root: Instance, area: string)
	local areas = root:FindFirstChild("Areas")
	local m = areas and areas:FindFirstChild(area)
	if m and m:IsA("Model") then
		local tumbling = m:FindFirstChild("GateTumbling")
		if tumbling then
			tumbling:Destroy()
		end
		buildGate(m, area)
	end
end

function AreasWorld.setVein(root: Instance, id: string, left: number)
	local veins = root:FindFirstChild("Veins")
	local v = veins and veins:FindFirstChild("Vein_" .. id)
	if v and v:IsA("Model") then
		Models.Mine.setLeft(v, left)
	end
end

return AreasWorld
