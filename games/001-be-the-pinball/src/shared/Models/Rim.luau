--!strict
--[[
	Models/Rim: the Podium, the cliff boards and signs. WORLD-UPRIGHT, pivot at the base centre (y = 0),
	the front faces local +Z (down-table when placed unrotated on the Rim; if you aim with CFrame.lookAt(pos, target),
	multiply by CFrame.Angles(0, math.pi, 0)).

	Board(kind, width, height): Model   kind "Live" | "Top" | "Jackpot" | "Cycle"; width x height = the screen (`Face`).
	        7 parts. Tilted back 12 deg. `Face` (Bark) has its Front (NormalId.Front) toward +Z, the viewer: the UI adorns
	        its SurfaceGui there. Trim strips are Glow (Crown gold for the Jackpot). Primary = Frame.
	Sign(width, height, style, lines?): Model   style "Ranger" | "Stone" | "Marquee"; width x height = the text panel.
	        `Face` carries the text on its Front when `lines` ({ string }, e.g. Content.Signs.PipFeed) is given.
	        Lines starting with "- " (the Ranger Pip signature) are smaller and BoneShade (Ranger) .
	        Ranger: 2 Bark planks on 2 Bark posts, legs of max(2, 0.5 x height) under the panel (5 parts).
	        Stone: a Slate lintel on 2 StoneDark pillars (an arch, the opening 1.2 x height tall) + a StoneLight cap (4).
	        Marquee: a Bark board in a Bone frame with Glow text (2).
	Podium(): Model   19 parts, 54 W x ~29 H (with the arch) x 18 D. Named: Step1..3 (centre / left / right),
	        Attachments Anchor1..3 (in Step1..3) on the slab tops, LookVector +Z (toward the table).
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local P = Theme.Palette
local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local Rim = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local FLIP = CFrame.Angles(0, math.pi, 0)

function Rim.Board(kind: string, width: number, height: number): Model
	local m = Instance.new("Model")
	m.Name = "Board" .. kind
	local W, H = width + 4, height + 4
	local F = CFrame.Angles(rad(-12), 0, 0)
	local frame = add(m, "Frame", "Block", v(W, H, 2), F * CFrame.new(0, H / 2, 0), P.Stone, M.Stone)
	add(m, "Face", "Block", v(width, height, 0.4), F * CFrame.new(0, H / 2, 1.05) * FLIP, P.Bark)
	add(m, "Cap", "Block", v(W + 1, 1.2, 3), F * CFrame.new(0, H + 0.6, 0), P.Bone)
	local trim = if kind == "Jackpot" then C.Crown else P.Glow
	local t1 = add(m, "TrimBottom", "Block", v(width, 0.5, 0.3), F * CFrame.new(0, 1.0, 1.15), trim, M.Glow)
	local t2 = add(m, "TrimTop", "Block", v(width, 0.5, 0.3), F * CFrame.new(0, H - 1.0, 1.15), trim, M.Glow)
	t1.CastShadow = false
	t2.CastShadow = false
	local knob = math.clamp(H * 0.12, 2, 4)
	add(m, "KnobL", "Ball", Vector3.one * knob, F * CFrame.new(-W / 2, H + 1.2, 0), P.Bone)
	add(m, "KnobR", "Ball", Vector3.one * knob, F * CFrame.new(W / 2, H + 1.2, 0), P.Bone)
	m:SetAttribute("Kind", kind)
	return Util.finish(m, frame)
end

local function signLines(lines: { string }?, main: Color3, signature: Color3): { Util.Line }
	local out: { Util.Line } = {}
	for i, line in lines or {} do
		local sig = string.sub(line, 1, 2) == "- "
		table.insert(out, { text = line, color = if sig then signature else main, weight = if sig then 0.7 elseif i == 1 then 1.25 else 1 })
	end
	return out
end

function Rim.Sign(width: number, height: number, style: string, lines: { string }?): Model
	local m = Instance.new("Model")
	m.Name = "Sign" .. style
	local face: BasePart
	local primary: BasePart
	if style == "Stone" then
		local leg = height * 1.2
		local pw = math.max(width * 0.14, 2)
		add(m, "PillarL", "Block", v(pw, leg, 3), CFrame.new(-width / 2 + pw / 2, leg / 2, 0), C.StoneDark, M.Stone)
		add(m, "PillarR", "Block", v(pw, leg, 3), CFrame.new(width / 2 - pw / 2, leg / 2, 0), C.StoneDark, M.Stone)
		face = add(m, "Face", "Block", v(width, height, 2.4), CFrame.new(0, leg + height / 2, 0) * FLIP, P.Stone, M.Stone)
		add(m, "Cap", "Block", v(width + 2, 1.4, 3.2), CFrame.new(0, leg + height + 0.7, 0), C.StoneLight, M.Stone)
		primary = face
		if lines then
			Util.text(face, Enum.NormalId.Front, signLines(lines, P.Bone, P.Bone), { stroke = P.Bark })
		end
	elseif style == "Marquee" then
		primary = add(m, "Frame", "Block", v(width + 3, height + 3, 1), CFrame.new(0, (height + 3) / 2, -0.4), P.Bone)
		face = add(m, "Face", "Block", v(width, height, 1.4), CFrame.new(0, (height + 3) / 2, 0) * FLIP, P.Bark)
		if lines then
			Util.text(face, Enum.NormalId.Front, signLines(lines, P.Glow, P.Glow), { stroke = P.Bark, padding = 0.08 })
		end
	else
		local leg = math.max(2, height * 0.5)
		local px = width / 2 - math.min(1.2, width * 0.15)
		local post = math.clamp(width * 0.06, 0.6, 1.2)
		primary = add(m, "PostL", "Block", v(post, leg + height + 0.4, post), CFrame.new(-px, (leg + height + 0.4) / 2, 0), P.Bark)
		add(m, "PostR", "Block", v(post, leg + height + 0.4, post), CFrame.new(px, (leg + height + 0.4) / 2, 0), P.Bark)
		local ph = height / 2 - 0.1
		add(m, "PlankTop", "Block", v(width, ph, 0.6), CFrame.new(0, leg + height * 0.75, post / 2 + 0.3), P.Bark)
		add(m, "PlankBottom", "Block", v(width, ph, 0.6), CFrame.new(0, leg + height * 0.25, post / 2 + 0.3), P.Bark)
		face = add(m, "Face", "Block", v(width, height, 0.1), CFrame.new(0, leg + height / 2, post / 2 + 0.66) * FLIP, P.Bark)
		face.Transparency = 1
		if lines then
			Util.text(face, Enum.NormalId.Front, signLines(lines, P.Bone, C.BoneShade), { stroke = P.Bark })
		end
	end
	return Util.finish(m, primary)
end

function Rim.Podium(): Model
	local m = Instance.new("Model")
	m.Name = "Podium"
	local steps = {
		{ x = 0, h = 13, color = C.Gold },
		{ x = -17.5, h = 9, color = C.Silver },
		{ x = 17.5, h = 6, color = C.Bronze },
	}
	local first: BasePart? = nil
	for i, s in steps do
		local step = add(m, "Step" .. i, "Block", v(16, s.h, 14), CFrame.new(s.x, s.h / 2, 0), P.Stone, M.Stone)
		first = first or step
		add(m, "Slab" .. i, "Block", v(16.6, 1, 14.6), CFrame.new(s.x, s.h + 0.5, 0), P.Bone)
		local top = s.h + 1
		local anchor = Instance.new("Attachment")
		anchor.Name = "Anchor" .. i
		anchor.CFrame = step.CFrame:Inverse() * (CFrame.new(s.x, top, 0) * FLIP)
		anchor.Parent = step
		local strip = add(m, "Strip" .. i, "Block", v(12, 2.4, 0.3), CFrame.new(s.x, s.h - 2.2, 7.1) * FLIP, s.color, M.Glow)
		strip.CastShadow = false
		Util.text(strip, Enum.NormalId.Front, { { text = Content.Podium.Places[i], color = P.Bark } }, { stroke = s.color, padding = 0.04 })
	end
	-- the bone arch with the title
	add(m, "ArchL", "Block", v(2.4, 27, 2.4), CFrame.new(-25.5, 13.5, -5.5), P.Bone)
	add(m, "ArchR", "Block", v(2.4, 27, 2.4), CFrame.new(25.5, 13.5, -5.5), P.Bone)
	local bar = add(m, "Crossbar", "Block", v(56, 4.4, 2.6), CFrame.new(0, 28.6, -5.5) * FLIP, P.Bone)
	Util.text(bar, Enum.NormalId.Front, { { text = Content.Podium.Title, color = C.BoneDark } }, { stroke = P.Bone, padding = 0.05 })
	for i, sx in { -1, 1 } do
		add(m, "Brazier" .. i, "Block", v(1.6, 6, 1.6), CFrame.new(27.5 * sx, 3, 6), P.Bark)
		local flame = add(m, "Flame" .. i, "Ball", v(2.6, 2.6, 2.6), CFrame.new(27.5 * sx, 6.9, 6), P.Glow, M.Glow)
		local l = Instance.new("PointLight")
		l.Color = P.Glow
		l.Range = 14
		l.Brightness = 1.2
		l.Shadows = false
		l.Parent = flame
	end
	for i, s in steps do
		local lampPos = v(s.x, 26.2, -4.6)
		local spot = v(s.x, s.h + 1, 0)
		local lamp = add(m, "Lamp" .. i, "Block", v(1.6, 0.8, 1.6), CFrame.lookAt(lampPos, spot), C.Gold, M.Glow)
		lamp.CastShadow = false
		local sl = Instance.new("SpotLight")
		sl.Color = C.Gold
		sl.Angle = 30
		sl.Range = 32
		sl.Brightness = 2
		sl.Face = Enum.NormalId.Front
		sl.Shadows = false
		sl.Parent = lamp
	end
	return Util.finish(m, first :: BasePart)
end

return Rim
