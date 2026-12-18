--!strict
--[[
	World/Areas: the mining areas, their gates, trails, zones and veins (owner: world-builder; contract §2.5, §2.7, §7).

	AreasWorld.build(root)        World.Areas.<id> (edge, quarry, cave, magma, diamond; core = the plot zone) with
	        Ground, Gate (all but edge), Trail, Arch (trailhead arch; Sign.Gui Line2 = live "rocks left"), Landmark and
	        Zone (invisible ZoneVolume, attribute Zone = the Theme.Zones key); attributes Open, Walk, RocksLeft,
	        RocksMax. World.Veins with Vein_<id> for every Anchors.Veins entry (attributes VeinId, Area, Tier, Rocks,
	        Max), each turned to show its ore to the trail.
	AreasWorld.refreshCount(root, area)   recounts the area's rocks (setVein calls it).
	AreasWorld.open(root, area, animate)    the gate boulders tumble outward and fade (animate) or vanish; the
	        area model gets attribute Open = true.
	AreasWorld.close(root, area)  rebuilds a closed gate (rebirth).
	AreasWorld.setVein(root, id, left)
	Area pads -> areas: Anchors.PadArea (area1 quarry, area2 cave, area3 magma, area4 diamond; area5 = elemental, no ground).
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

local GROUNDS: { [string]: string } = { edge = "edge", quarry = "quarry", cave = "cave", magma = "magma", diamond = "core" }
local ORDER = { "edge", "quarry", "cave", "magma", "diamond" }

-- the trailhead arch sign: area name over the live rocks-left count (sum of the area's vein Rocks attributes)
function AreasWorld.refreshCount(root: Instance, area: string)
	local areas = root:FindFirstChild("Areas")
	local m = areas and areas:FindFirstChild(area)
	local archM = m and m:FindFirstChild("Arch")
	local sign = archM and archM:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("Gui")
	local line = gui and gui:FindFirstChild("Line2")
	local veins = root:FindFirstChild("Veins")
	if not (line and line:IsA("TextLabel") and veins and m) then
		return
	end
	local left, max = 0, 0
	for _, e in (Anchors.Veins[area] or {}) do
		local v = veins:FindFirstChild("Vein_" .. e.id)
		if v then
			left += tonumber(v:GetAttribute("Rocks")) or 0
			max += tonumber(v:GetAttribute("Max")) or 0
		end
	end
	local short = Content.Areas[area] and Content.Areas[area].Short or area
	line.Text = if left > 0 then string.upper(string.format(Content.Hud.AreaRocks, short, left)) else Content.Signs.Stump
	m:SetAttribute("RocksLeft", left)
	m:SetAttribute("RocksMax", max)
end

-- the point a vein turns its ore face toward: the nearest point of the area's trail (or the trailhead)
local function faceTarget(area: string, pos: Vector3): Vector3
	local a = Anchors.Areas[area]
	local pts = (a and a.trail) or {}
	local best, bestD = (a and a.trailhead) or pos + Vector3.new(0, 0, 10), math.huge
	for i = 2, #pts do
		local p0, p1 = pts[i - 1], pts[i]
		local seg = p1 - p0
		local t = if seg.Magnitude > 0 then math.clamp((pos - p0):Dot(seg) / seg:Dot(seg), 0, 1) else 0
		local q = p0 + seg * t
		local d = (Vector3.new(q.X, 0, q.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
		if d < bestD then
			best, bestD = q, d
		end
	end
	return best
end

function AreasWorld.build(root: Instance)
	local areas = folder(root, "Areas")
	-- core zone
	local core = folder(areas, "core")
	zone(core, "Core", Anchors.Core.zone.cf, Anchors.Core.zone.size)
	for _, id in ORDER do
		local a = Anchors.Areas[id]
		local m = folder(areas, id)
		local ground = (Models.Area :: any)[GROUNDS[id]]({ anchored = true })
		ground.Name = "Ground"
		ground.Parent = m
		local lm = ground:FindFirstChild("Landmark")
		if lm then
			lm.Parent = m
		end
		local accent = Theme.Areas[a.theme].Accent
		local trail = Models.Area.trail(a.trail, accent, { anchored = true })
		trail.Parent = m
		local archM = Models.Area.arch(a.theme, Content.Areas[id] and Content.Areas[id].Name or id, { anchored = true })
		archM:PivotTo(a.arch)
		archM.Parent = m
		zone(m, a.theme, a.zone.cf, a.zone.size)
		buildGate(m, id)
		m:SetAttribute("Open", a.gate == nil)
		m:SetAttribute("Walk", math.floor(a.walk + 0.5))
	end
	-- veins: loose clusters, each turned (with a little random yaw) to show its ore to the trail
	local veins = folder(root, "Veins")
	for area, list in Anchors.Veins do
		local cfg = Cfg.veins(area)
		local rng = Random.new(#area * 97)
		for i, e in list do
			local c = cfg[i] or { tier = "stone", rocks = 3 }
			local size = if e.big then "big" elseif area == "edge" then "small" else "medium"
			local v = Models.Mine.vein(c.tier, { size = size, seed = i * 31 + #area, rocks = c.rocks, anchored = true })
			v.Name = "Vein_" .. e.id
			local target = faceTarget(area, e.pos)
			local flat = Vector3.new(target.X, e.pos.Y, target.Z)
			local look = if (flat - e.pos).Magnitude > 0.5 then CFrame.lookAt(e.pos, flat) else CFrame.new(e.pos)
			v:PivotTo(look * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0))
			v:SetAttribute("VeinId", e.id)
			v:SetAttribute("Area", area)
			v.Parent = veins
		end
	end
	for _, id in ORDER do
		AreasWorld.refreshCount(root, id)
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
		local area = v:GetAttribute("Area")
		if type(area) == "string" then
			AreasWorld.refreshCount(root, area)
		end
	end
end

return AreasWorld
