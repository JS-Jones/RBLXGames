--!strict
--[[
	Models/Traps: the team-win pieces (GDD 9) and size-gate signs. Owner: world-builder.
	Every builder: pivot = base centre at y = 0, facing -Z; opts { scale?, anchored? (default false), cframe? }.
	The setters move parts from their stored "Rest" CFrames, so they need ANCHORED models (the world builds them so).

	SpringGlove(opts?): Model "SpringGlove"   9 parts: Base, Mount, Shaft, Coil1..3, Cuff, Glove, Thumb. The champ's old
		GOLD trophy glove on a spring; it fires along -Z (8 studs, into its strike zone). Rest glove centre z = -2.5.
	SpringGloveRig.SetArmed(m, on)   armed: pulled back 2 studs, coils squeezed, glove Neon gold + a light
	SpringGloveRig.Fire(m, t)        t = seconds since the fire: 0.12 s BOING out 8 studs, then a damped wobble back
	SpringGloveRig.SetDented(m)      grey, squashed, never re-arms (resets with SetDented(m, false))
	StrikeZone(opts?): Model "ZoneRing"   9 parts: pad "Zone" (12 x 0.2 x 12, PrimaryPart), 4 Brass posts, 4 ropes
	StrikeZoneRig.SetState(container, state)   state "idle" | "armed" | "dented" | "fired" (Theme.Zone); container =
		the ZoneRing model or any ancestor (e.g. Den.Gloves.Glove1): it restyles every ZonePad / ZoneRope inside
	Crank(height, opts?): Model "Crank"   5 parts: Post, Wheel, Handle, Ring (gold Neon progress), CrankPoint (base disc)
	CrankRig.SetProgress(m, p)   0..1: the ring brightens and grows, the wheel and handle turn
	GapSign(size, opts?): Model "GapSign"   2 parts: Post + Plaque (stick figure + "SMALL / fits here")
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local MT = Theme.Materials
local Z = Theme.Zone
local add = Util.add
local at = Util.at
local v = Vector3.new
local rad = math.rad

local Traps = {}

---------------------------------------------------------------------------------------------------------------------
-- Spring Glove
---------------------------------------------------------------------------------------------------------------------
local GLOVE_REST = -2.5
local GLOVE_ARMED = -0.5
local GLOVE_FIRED = -10.5
local MOUNT_FRONT = 5

local function coilZ(i: number, cuffBack: number): number
	return MOUNT_FRONT - (MOUNT_FRONT - cuffBack) * (i / 3.6)
end

function Traps.SpringGlove(opts: Util.Opts?): Model
	local m = Instance.new("Model")
	m.Name = "SpringGlove"
	local base = Util.solid(add(m, "Base", "Block", v(6, 3, 6), at(0, 1.5, 3), Z.Base, MT.Wood, "GloveBase"))
	Util.solid(add(m, "Mount", "Block", v(5, 6, 1), at(0, 6, 5.5), Z.Posts, MT.Metal, "GloveMount"))
	add(m, "Shaft", "Block", v(1.2, 1.2, 5), at(0, 6, 2.5), Z.Posts, MT.Metal, "GloveShaft")
	for i = 1, 3 do
		add(m, "Coil" .. i, "Cylinder", v(0.6, 4, 4), Util.zcyl(0, 6, coilZ(i, GLOVE_REST + 3.4)), Z.Spring, MT.Metal, "GloveCoil")
	end
	add(m, "Cuff", "Cylinder", v(1.6, 3.8, 3.8), Util.zcyl(0, 6, GLOVE_REST + 2.6), C.Cream, MT.Default, "GloveCuff")
	local glove = add(m, "Glove", "Ball", v(6, 6, 6), at(0, 6, GLOVE_REST), Z.Glove, MT.Metal, "TrophyGlove")
	add(m, "Thumb", "Ball", v(2.4, 2.4, 2.4), at(2.3, 7.4, GLOVE_REST + 1), Z.Glove, MT.Metal, "TrophyGlove")
	local l = Instance.new("PointLight")
	l.Name = "Armed"
	l.Enabled = false
	l.Color = Theme.Lights.ZoneArmed.Color
	l.Brightness = Theme.Lights.ZoneArmed.Brightness
	l.Range = Theme.Lights.ZoneArmed.Range
	l.Parent = glove
	Util.finish(m, base, opts)
	Util.storeRest(m)
	return m
end

-- put the glove (and the parts riding with it) at design z = gz; the coils spread between the mount and the cuff
local function gloveAt(m: Model, gz: number)
	local d = gz - GLOVE_REST
	local cuffBack = gz + 3.4
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "TrophyGlove" or role == "GloveCuff" or role == "GloveShaft" then
				Util.placeRest(m, p, CFrame.new(0, 0, d))
			elseif role == "GloveCoil" then
				local i = tonumber(string.sub(p.Name, 5)) or 1
				Util.placeRest(m, p, CFrame.new(0, 0, coilZ(i, cuffBack) - coilZ(i, GLOVE_REST + 3.4)))
			end
		end
	end
end

local GloveRig = {}

function GloveRig.SetArmed(m: Model, on: boolean)
	if m:GetAttribute("Dented") == true then
		return
	end
	gloveAt(m, if on then GLOVE_ARMED else GLOVE_REST)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Role") == "TrophyGlove" then
			p.Material = if on then MT.Neon else MT.Metal
			p.Color = Z.Glove
		elseif p:IsA("PointLight") and p.Name == "Armed" then
			p.Enabled = on
		end
	end
end

function GloveRig.Fire(m: Model, t: number)
	local gz
	if t < 0.12 then
		gz = GLOVE_ARMED + (GLOVE_FIRED - GLOVE_ARMED) * (t / 0.12)
	else
		local k = t - 0.12
		gz = GLOVE_REST + (GLOVE_FIRED - GLOVE_REST) * math.exp(-k * 3) * math.cos(k * 14)
	end
	gloveAt(m, gz)
	for _, p in m:GetDescendants() do
		if p:IsA("PointLight") and p.Name == "Armed" then
			p.Enabled = false
		elseif p:IsA("BasePart") and p:GetAttribute("Role") == "TrophyGlove" and m:GetAttribute("Dented") ~= true then
			p.Material = MT.Metal
		end
	end
end

function GloveRig.SetDented(m: Model, on: boolean?)
	local dented = on ~= false
	m:SetAttribute("Dented", dented)
	gloveAt(m, GLOVE_REST)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Role") == "TrophyGlove" then
			p.Color = if dented then Z.GloveDented else Z.Glove
			p.Material = MT.Metal
			if p.Name == "Glove" then
				Util.placeRest(m, p, if dented then CFrame.new(0, -0.6, 0) * CFrame.Angles(rad(-12), 0, rad(10)) else nil)
			end
		elseif p:IsA("PointLight") and p.Name == "Armed" then
			p.Enabled = false
		end
	end
end

Traps.SpringGloveRig = GloveRig

---------------------------------------------------------------------------------------------------------------------
-- Strike zone (rope ring on the floor)
---------------------------------------------------------------------------------------------------------------------
function Traps.StrikeZone(opts: Util.Opts?): Model
	local m = Instance.new("Model")
	m.Name = "ZoneRing"
	local S = Z.Size
	local h = S / 2
	local pad = add(m, "Zone", "Block", v(S, 0.2, S), at(0, 0.1, 0), Z.Unarmed.Pad, Z.Unarmed.PadMaterial, "ZonePad")
	pad.Transparency = Z.Unarmed.PadTransparency
	pad.CastShadow = false
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		add(m, "Post", "Cylinder", v(2.5, 0.8, 0.8), Util.vcyl(c[1] * h, 1.25, c[2] * h), Z.Posts, MT.Metal, "ZonePost")
	end
	for _, e in { { 0, -h, S, 0.3 }, { 0, h, S, 0.3 }, { -h, 0, 0.3, S }, { h, 0, 0.3, S } } do
		local r = add(m, "Rope", "Block", v(e[3], 0.3, e[4]), at(e[1], 2, e[2]), Z.Unarmed.Rope, MT.Fabric, "ZoneRope")
		r.CastShadow = false
	end
	Util.finish(m, pad, opts)
	return m
end

local ZoneRig = {}

function ZoneRig.SetState(container: Instance, state: string)
	local look = if state == "armed" or state == "Armed"
		then Z.Armed
		elseif state == "dented" or state == "Dented" then Z.Dented
		else Z.Unarmed
	local fired = state == "fired" or state == "Fired"
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "ZonePad" then
				p.Color = if fired then Z.Fired.Flash else look.Pad
				p.Material = if fired then MT.Neon else look.PadMaterial
				p.Transparency = if fired then 0.2 else look.PadTransparency
			elseif role == "ZoneRope" then
				p.Color = look.Rope
				p.Material = if look == Z.Armed then MT.Neon else MT.Fabric
			end
		elseif p:IsA("PointLight") and p.Name == "ZoneGlow" then
			p.Enabled = look == Z.Armed
		end
	end
end

Traps.StrikeZoneRig = ZoneRig

---------------------------------------------------------------------------------------------------------------------
-- Crank (hold ACTION here)
---------------------------------------------------------------------------------------------------------------------
function Traps.Crank(height: number?, opts: Util.Opts?): Model
	local K = Theme.Crank
	local h = height or 4
	local m = Instance.new("Model")
	m.Name = "Crank"
	m:SetAttribute("Height", h)
	local point = add(m, "CrankPoint", "Cylinder", v(0.3, 4.4, 4.4), Util.vcyl(0, 0.15, 0), C.ChampGold, MT.Metal, "CrankBase")
	local ring = add(m, "Ring", "Cylinder", v(0.25, 5.4, 5.4), Util.vcyl(0, 0.2, 0), K.Ring, K.RingMaterial, "CrankRing")
	ring.Transparency = K.RingIdleTransparency
	Util.solid(add(m, "Post", "Cylinder", v(h, 1.2, 1.2), Util.vcyl(0, h / 2, 0), K.Body, MT.Metal, "CrankPost"))
	add(m, "Wheel", "Cylinder", v(0.5, 2.6, 2.6), CFrame.new(0.7, h - 0.4, 0), K.Body, MT.Metal, "CrankWheel")
	add(m, "Handle", "Block", v(1.4, 0.5, 0.5), at(1.5, h - 0.4, -0.9), K.Handle, MT.Default, "CrankHandle")
	Util.finish(m, point, opts)
	Util.storeRest(m)
	return m
end

local CrankRig = {}

function CrankRig.SetProgress(m: Model, p: number)
	local K = Theme.Crank
	local x = math.clamp(p, 0, 1)
	local h = (m:GetAttribute("Height") :: number?) or 4
	local turn = CFrame.new(0, h - 0.4, 0) * CFrame.Angles(rad(x * 1440), 0, 0) * CFrame.new(0, -(h - 0.4), 0)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local role = d:GetAttribute("Role")
			if role == "CrankWheel" or role == "CrankHandle" then
				Util.placeRest(m, d, turn)
			elseif role == "CrankRing" then
				d.Transparency = K.RingIdleTransparency * (1 - x)
				local s = m:GetScale()
				d.Size = v(0.25, 5.4 + 1.6 * x, 5.4 + 1.6 * x) * s
				Util.placeRest(m, d)
			end
		end
	end
end

Traps.CrankRig = CrankRig

---------------------------------------------------------------------------------------------------------------------
-- Gap sign (size icon)
---------------------------------------------------------------------------------------------------------------------
function Traps.GapSign(size: string?, opts: Util.Opts?): Model
	local which = if size == "Tiny" then "Tiny" else "Small"
	local m = Instance.new("Model")
	m.Name = "GapSign"
	m:SetAttribute("Gate", which)
	local post = add(m, "Post", "Block", v(0.4, 2.2, 0.4), at(0, 1.1, 0.1), C.Walnut, MT.Wood, "SignPost")
	local plaque = add(m, "Plaque", "Block", v(3, 2.2, 0.3), at(0, 3, 0), C.Cream, MT.Default, "SignPlaque")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Icon"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = plaque
	Util.frame(gui, { 0.5, 0.5 }, { 0.96, 0.94 }, C.ChampGold, { round = 0.12 })
	Util.frame(gui, { 0.5, 0.5 }, { 0.9, 0.86 }, C.Cream, { round = 0.1, z = 2 })
	-- the stick figure (head, body, legs), small for Small, tiny for Tiny
	local k = if which == "Tiny" then 0.55 else 0.8
	local fx, fy = 0.2, 0.62
	Util.frame(gui, { fx, fy - 0.34 * k }, { 0.12 * k, 0.16 * k }, C.Ink, { round = 1, z = 3 })
	Util.frame(gui, { fx, fy - 0.08 * k }, { 0.04, 0.34 * k }, C.Ink, { z = 3 })
	Util.frame(gui, { fx - 0.03 * k, fy + 0.2 * k }, { 0.035, 0.24 * k }, C.Ink, { z = 3, rot = 20 })
	Util.frame(gui, { fx + 0.03 * k, fy + 0.2 * k }, { 0.035, 0.24 * k }, C.Ink, { z = 3, rot = -20 })
	local t = Instance.new("TextLabel")
	t.Name = "SignText"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.6, 0.8)
	t.Position = UDim2.fromScale(0.34, 0.1)
	t.ZIndex = 4
	t.Font = Theme.UI.FontLabel
	t.TextScaled = true
	t.TextColor3 = C.Ink
	t.Text = if which == "Tiny" then Content.Signs.GapTiny else Content.Signs.GapSmall
	t.Parent = gui
	Util.finish(m, post, opts)
	return m
end

return Traps
