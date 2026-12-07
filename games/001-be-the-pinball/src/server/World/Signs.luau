--!strict
--[[
	World/Signs: world signs with Content.Signs text (owner: environment-artist).

	Signs.make(parent, name, key, width, height, style, baseCFrame, viewer?): Model
		Builds Models.Sign(width, height, style) (or a Theme-coloured fallback), places its base centre at baseCFrame
		(world-upright) and writes Content.Signs[key] on the face that looks most toward `viewer` (a world point).
		style: "Ranger" | "Stone" | "Marquee".
	Signs.text(model, key, viewer, style)  writes Content.Signs[key] onto an existing model's face
]]

local Util = require(script.Parent.Util)

local Theme = Util.Theme
local Content = Util.Content
local C = Theme.Colors
local M = Theme.Materials

local Signs = {}

local FACE_NAMES = { "Face", "Board", "Panel", "Plank", "Slab", "Text" }

local function facePart(model: Instance): BasePart?
	for _, name in FACE_NAMES do
		local p = model:FindFirstChild(name, true)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return Util.largestPart(model)
end

local function fallback(width: number, height: number, style: string): Model
	local m = Instance.new("Model")
	m.Name = "Sign"
	if style == "Ranger" then
		local postH = height + 3
		for _, s in { -1, 1 } do
			Util.part(m, {
				Name = "Post",
				Size = Vector3.new(1.2, postH, 1.2),
				CFrame = CFrame.new(s * (width / 2 - 1), postH / 2, 0.6),
				Color = C.Bark,
				Material = M.Bone,
			})
		end
		local face = Util.part(m, {
			Name = "Face",
			Size = Vector3.new(width, height, 0.8),
			CFrame = CFrame.new(0, 3 + height / 2, 0),
			Color = C.Bark,
			Material = M.Bone,
		})
		m.PrimaryPart = face
	elseif style == "Marquee" then
		local face = Util.part(m, {
			Name = "Face",
			Size = Vector3.new(width, height, 1.5),
			CFrame = CFrame.new(0, height / 2 + 1, 0),
			Color = C.Bark,
			Material = M.Bone,
		})
		Util.part(m, {
			Name = "Frame",
			Size = Vector3.new(width + 3, height + 3, 1),
			CFrame = CFrame.new(0, height / 2 + 1, 0.8),
			Color = C.Bone,
			Material = M.Bone,
		})
		m.PrimaryPart = face
	else
		local face = Util.part(m, {
			Name = "Face",
			Size = Vector3.new(width, height, 2.5),
			CFrame = CFrame.new(0, height / 2, 0),
			Color = C.Stone,
			Material = M.Stone,
		})
		m.PrimaryPart = face
	end
	m.WorldPivot = CFrame.new()
	return m
end

function Signs.text(model: Instance, key: string, viewer: Vector3, style: string)
	local lines = Content.Signs[key]
	local face = facePart(model)
	if not face or type(lines) ~= "table" then
		return
	end
	local labelStyle: Util.LabelStyle = {}
	if style == "Marquee" then
		labelStyle.Color = C.Glow
		labelStyle.SubColor = C.Bone
		labelStyle.Glow = true
	elseif style == "Stone" then
		labelStyle.Color = C.Bone
		labelStyle.SubColor = C.BoneShade
	end
	Util.labelFace(face, Util.faceToward(face, viewer), lines, labelStyle)
end

function Signs.make(
	parent: Instance,
	name: string,
	key: string,
	width: number,
	height: number,
	style: string,
	base: CFrame,
	viewer: Vector3?
): Model
	-- `base` looks at the viewer (its -Z); sign models face local +Z, so turn them around
	local lines = Content.Signs[key]
	local m = Util.model("Sign", width, height, style, lines)
	local built = m ~= nil
	if not m then
		m = fallback(width, height, style)
	end
	assert(m, "sign")
	m.Name = name
	Util.placeLocal(m, if built then base * CFrame.Angles(0, math.pi, 0) else base)
	m.Parent = parent
	if not m:FindFirstChildWhichIsA("SurfaceGui", true) then
		Signs.text(m, key, viewer or (base * Vector3.new(0, height / 2, -30)), style)
	end
	return m
end

return Signs
