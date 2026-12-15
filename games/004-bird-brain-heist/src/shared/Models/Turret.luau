--!strict
--[[
	Models/Turret: the military sentry (owner: world-builder). Owner-approved mesh 104936623661598
	(assets/turret/out/pivots.json is the truth for node names and pivots; the old contract names Dome/Nose/Beret/EyeL/EyeR
	are retired).

	Turret.build(opts?): Model    the MESH if loaded (Mesh.get("Turret")), else Turret.fallback. Never yields.
		opts { skin: string? (Looks.Turrets key, default "Sentry"), scale: number?, anchored: boolean? (true = Base anchored, the rest jointed), cframe: CFrame?,
		mesh: boolean? (false = always the fallback) }
		Skins: the skin's own mesh (MeshIds.Turrets[skin] = Models.Mesh "Turret_<skin>") when loaded, else the default
		mesh, else the fallback tinted with Looks.Turrets[skin].tint. Material / Reflectance / sparkle per skin.
		Attribute "Skin" = the skin key, "SkinSource" = "mesh" | "default" | "tint".
	Turret.fallback(opts?): Model 13 parts, same nodes/pivots
	Turret.pose(model, yawDeg, pitchDeg, recoil?)   yaw 0 = facing the model's -Z, + = turn left (CCW from above);
		pitch + = up (clamped -10..70); recoil = studs the Barrel slides back (0..1). Sets Motor6D.Transform
		(client-local, like an animation).
	Turret.aim(model, dir: Vector3, recoil?)        same, from a world direction
	Turret.spinRadar(model, deg)                    the little radar dish (idle 90 deg/s)
	Turret.setLight(root: Instance, state: "ready" | "reload" | "fire")
		recolours EVERY descendant part named "StatusLight" / "SightLens" / "TowerLight" under root (call it on
		World.Tower to drive the housing beacon, the sight lens and the tower light together): ready = LaserRed Neon +
		PointLight on, reload = Coal + light off, fire = white flash (the caller returns to reload after 0.15 s).

	Layout (both versions): origin = deck base centre (the tower platform top), facing -Z. PrimaryPart "Base".
	Motor6Ds: Base."Yaw" -> Ring (pivot 0, 1.8, 0); Ring."HeadJoint" -> Head (static); Head."Pitch" -> Mount
	(pivot 0, 6.2, -4.3, axis X); Mount."Recoil" -> Barrel (slide +Z); Head."RadarSpin" -> Radar (-2, 10.7, 2.9).
	Code parts: "StatusLight" Ball 1.2 (Neon) at (0, 10.7, 3.0) welded to Head (a beacon on the roof);
	"SightLens" Cylinder 0.7 at (1.95, 8.4, -5.5) welded to Mount. Attachment "Muzzle" in Barrel at (0, 6.2, -17.3)
	(shot spawn at pitch 0, rest recoil). The mesh import is X-mirrored (attribute MirrorX): the radar pivot and the
	SightLens use -X then. Every part non-collide, non-query, Massless. Attribute "Source".
	Barrel pitch pivot = the "aim pivot": World.Tower.Pivot sits exactly there (y 40).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Mesh = require(script.Parent.Mesh)
local Looks = require(script.Parent.Looks)

local Turret = {}

export type Opts = { skin: string?, scale: number?, anchored: boolean?, cframe: CFrame?, mesh: boolean? }

local function skinOf(o: Opts): string
	local k = o.skin
	return if k and (Looks.Turrets :: any)[k] then k else "Sentry"
end

-- material, reflectance, radar tint and sparkle of a skin (after the parts exist, before scaling)
local function finishSkin(m: Model, key: string, meshTextured: boolean)
	local lk = (Looks.Turrets :: any)[key]
	m:SetAttribute("Skin", key)
	if key == "Sentry" then
		return
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Base" and p.Name ~= "StatusLight" and p.Name ~= "SightLens" then
			if lk.material then
				p.Material = lk.material
				p.Reflectance = lk.reflectance or 0
			end
			if not meshTextured and (p.Name == "Head" or p.Name == "Brow" or p.Name == "Ring" or p.Name == "Trim") then
				p.Color = if p.Name == "Ring" or p.Name == "Trim" then lk.tint:Lerp(Color3.new(0, 0, 0), 0.25) else lk.tint
			end
		end
	end
	local radar = m:FindFirstChild("Radar")
	if lk.radar and radar and radar:IsA("BasePart") and not radar:IsA("MeshPart") then
		radar.Color = lk.radar
	end
	local head = m:FindFirstChild("Head")
	if lk.sparkle and head then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Sparkle"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(lk.sparkle)
		e.Rate = 4
		e.Lifetime = NumberRange.new(0.8)
		e.Size = NumberSequence.new(0.8, 0)
		e.SpreadAngle = Vector2.new(180, 180)
		e.LightEmission = 0.6
		e.Parent = head
	end
end

local rad = math.rad
local S = Theme.Turret.Skins.Sentry
local L = Theme.Turret.StatusLight

Turret.AimPivot = Vector3.new(0, 6.2, -4.3)
Turret.MuzzleLocal = Vector3.new(0, 6.2, -17.3)

local function codeParts(m: Model, sx: number)
	local head = m:FindFirstChild("Head") :: BasePart
	local mount = m:FindFirstChild("Mount") :: BasePart
	local barrel = m:FindFirstChild("Barrel") :: BasePart
	local light = Util.add(m, "StatusLight", "Ball", Vector3.one * L.Diameter, CFrame.new(0, 10.7, 3.0), L.Reloading, L.Material)
	local lens = Util.add(m, "SightLens", "Cylinder", Vector3.new(0.12, 0.7, 0.7), Util.zcyl(1.95 * sx, 8.4, -5.5), L.Reloading, L.Material)
	for _, pr in { { head, light }, { mount, lens } } do
		local w = Instance.new("WeldConstraint")
		w.Part0 = pr[1]
		w.Part1 = pr[2]
		w.Parent = pr[2]
		local pl = Instance.new("PointLight")
		pl.Color = L.Ready
		pl.Range = if pr[2] == light then 14 else 6
		pl.Brightness = 2
		pl.Shadows = false
		pl.Enabled = false
		pl.Parent = pr[2]
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Parent = barrel
	muzzle.WorldPosition = Turret.MuzzleLocal
end

local function rig(m: Model, o: Opts): Model
	local sx = if m:GetAttribute("MirrorX") == true then -1 else 1
	local base = m:FindFirstChild("Base") :: BasePart
	local ring = m:FindFirstChild("Ring") :: BasePart
	local head = m:FindFirstChild("Head") :: BasePart
	local mount = m:FindFirstChild("Mount") :: BasePart
	local barrel = m:FindFirstChild("Barrel") :: BasePart
	local radar = m:FindFirstChild("Radar") :: BasePart
	Util.motor(base, ring, CFrame.new(0, 1.8, 0), "Yaw")
	Util.motor(ring, head, CFrame.new(0, 3.0, 0), "HeadJoint")
	Util.motor(head, mount, CFrame.new(Turret.AimPivot), "Pitch")
	Util.motor(mount, barrel, CFrame.new(Turret.AimPivot), "Recoil")
	Util.motor(head, radar, CFrame.new(-2.0 * sx, 10.7, 2.9), "RadarSpin")
	codeParts(m, sx)
	finishSkin(m, skinOf(o), m:GetAttribute("SkinSource") == "mesh")
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.Anchored = false
		end
	end
	m.PrimaryPart = base
	base.PivotOffset = base.CFrame:Inverse()
	if o.scale and o.scale ~= 1 then
		m:ScaleTo(o.scale)
	end
	base.Anchored = o.anchored == true
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

function Turret.fallback(opts: Opts?): Model
	local o = opts or {}
	local m = Instance.new("Model")
	m.Name = "Turret"
	local add = Util.add
	add(m, "Base", "Cylinder", Vector3.new(2.4, 15.4, 15.4), Util.vcyl(0, 1.2, 0), S.Base, Theme.Materials.Metal)
	add(m, "Ring", "Cylinder", Vector3.new(2.6, 11.4, 11.4), Util.vcyl(0, 1.9, 0), S.Trim)
	local head = add(m, "Head", "Block", Vector3.new(9, 6.4, 9.6), CFrame.new(0, 6.6, 0.4), S.Housing)
	local mount = add(m, "Mount", "Block", Vector3.new(6, 4.9, 4.5), CFrame.new(0, 6.45, -4.35), S.Mount, Theme.Materials.Metal)
	local barrel = add(m, "Barrel", "Cylinder", Vector3.new(12.6, 2.6, 2.6), Util.zcyl(0, 6.2, -10.9), S.Barrels, Theme.Materials.Metal)
	add(m, "Radar", "Block", Vector3.new(2.6, 2.2, 0.5), CFrame.new(-2.0, 10.9, 2.7), S.Stencil)
	local details: { { any } } = {
		{ head, add(m, "Trim", "Block", Vector3.new(9.4, 0.8, 10.0), CFrame.new(0, 4.2, 0.4), S.Trim) },
		{ head, add(m, "Brow", "Wedge", Vector3.new(9, 1.6, 2.4), CFrame.new(0, 10.6, -3.0), S.Housing) },
		{ head, add(m, "Pedestal", "Cylinder", Vector3.new(0.6, 1.6, 1.6), Util.vcyl(0, 10.0, 3.0), S.Trim) },
		{ mount, add(m, "SightHood", "Block", Vector3.new(1.3, 1.3, 1.8), CFrame.new(1.95, 8.4, -4.6), S.SightHood) },
		{ barrel, add(m, "Brake", "Cylinder", Vector3.new(2.2, 3.4, 3.4), Util.zcyl(0, 6.2, -16.3), S.Trim) },
	}
	for _, pr in details do
		local w = Instance.new("WeldConstraint")
		w.Part0 = pr[1]
		w.Part1 = pr[2]
		w.Parent = pr[2]
	end
	-- white stencil star + number on both housing sides
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		Util.text(head, face, "★ 04", S.Stencil, { name = "Stencil" .. face.Name, stroke = false })
	end
	m:SetAttribute("Source", "fallback")
	m:SetAttribute("SkinSource", "tint")
	return rig(m, o)
end

function Turret.build(opts: Opts?): Model
	local o = opts or {}
	local skin = skinOf(o)
	local own = if o.mesh == false or skin == "Sentry" then nil else Mesh.get("Turret_" .. skin)
	local src = own or (if o.mesh == false then nil else Mesh.get("Turret"))
	if not src then
		return Turret.fallback(o)
	end
	local m = Instance.new("Model")
	m.Name = "Turret"
	for _, p in src:GetChildren() do
		if p:IsA("BasePart") then
			local c = p:Clone()
			for _, j in c:GetChildren() do
				if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
					j:Destroy()
				end
			end
			c.Parent = m
		end
	end
	m:SetAttribute("Source", "mesh")
	m:SetAttribute("SkinSource", if own or skin == "Sentry" then "mesh" else "default")
	m:SetAttribute("MirrorX", src:GetAttribute("MirrorX") == true)
	return rig(m, o)
end

local function motor(model: Model, parent: string, name: string): Motor6D?
	local p = model:FindFirstChild(parent)
	local j = p and p:FindFirstChild(name)
	return if j and j:IsA("Motor6D") then j else nil
end

function Turret.pose(model: Model, yawDeg: number, pitchDeg: number, recoil: number?)
	local yaw = motor(model, "Base", "Yaw")
	if yaw then
		yaw.Transform = CFrame.Angles(0, rad(yawDeg), 0)
	end
	local pitch = motor(model, "Head", "Pitch")
	if pitch then
		local t = Theme.Turret.Turn
		pitch.Transform = CFrame.Angles(rad(math.clamp(pitchDeg, t.PitchMin, t.PitchMax)), 0, 0)
	end
	local rec = motor(model, "Mount", "Recoil")
	if rec then
		rec.Transform = CFrame.new(0, 0, math.clamp(recoil or 0, 0, 1))
	end
end

function Turret.aim(model: Model, dir: Vector3, recoil: number?)
	if dir.Magnitude < 1e-4 then
		return
	end
	local d = model:GetPivot():VectorToObjectSpace(dir.Unit)
	local yaw = math.deg(math.atan2(-d.X, -d.Z))
	local pitch = math.deg(math.asin(math.clamp(d.Y, -1, 1)))
	Turret.pose(model, yaw, pitch, recoil)
end

function Turret.spinRadar(model: Model, deg: number)
	local j = motor(model, "Head", "RadarSpin")
	if j then
		j.Transform = CFrame.Angles(0, rad(deg), 0)
	end
end

local LIGHT_NAMES = { StatusLight = true, SightLens = true, TowerLight = true }

function Turret.setLight(root: Instance, state: string)
	local color = if state == "ready" then L.Ready elseif state == "fire" then L.Fire else L.Reloading
	local on = state ~= "reload"
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and LIGHT_NAMES[d.Name] then
			d.Color = color
			local pl = d:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Enabled = on
				pl.Color = color
			end
		end
	end
end

return Turret
