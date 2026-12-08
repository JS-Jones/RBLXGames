--!strict
--[[
	World/NeonSigns: the table's live Neon signs (GDD 26.9; owner: environment-artist). Built at their UNLIT resting
	look; the client animates them.

	- R-O-A-R: 4 letter panels (8 x 8) hanging from a bone gantry above the top lanes. Each Neon panel Part is named
	  "RoarSign<i>" and tagged "RoarSign", with attributes Letter ("R"/"O"/"A"/"R"), Index (1..4, left to right) and
	  LaneId (Layout lane id: R1, O, A, R2). The letter is a SurfaceGui TextLabel "LetterText" on the panel's Front.
	  Resting: Glow Neon at Transparency 0.7.
	- REX JACKPOT: Model "JackpotSign" (tagged "JackpotSign") on the rock the stone Rex skull gate juts from. Its board
	  carries a SurfaceGui with TextLabel "JackpotText" (Front); its Neon frame Parts are named "Glow" (Crown gold).
	- RAMP: Model "RampSign" (tagged "RampSign") across the ramp channel walls, with TextLabel "RampText" (Front) and
	  a Neon "Arrow" (2 Parts named "Glow") pointing up into the channel. Text keys: Content.Signs.RampArrow /
	  RampCombo (the client formats them); the jackpot title is Content.Signs.JackpotSign.

	All anchored, no collisions; posts stand on collider lines (lane guides, ramp walls), boards hang above h 26.

	NeonSigns.Build(tbl: Model): Model   -- workspace.World.Table.NeonSigns
	NeonSigns.label(part, name, text, color, face?): TextLabel
]]

local CollectionService = game:GetService("CollectionService")

local Util = require(script.Parent.Util)

local Theme = Util.Theme
local Layout = Util.Layout
local Content = Util.Content
local C = Theme.Colors
local M = Theme.Materials

local NeonSigns = {}

function NeonSigns.label(part: BasePart, name: string, text: string, color: Color3, face: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = name .. "Gui"
	gui.Face = face or Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.86)
	t.Position = UDim2.fromScale(0.04, 0.07)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeColor3 = C.Bark
	t.TextStrokeTransparency = 0
	t.Parent = gui
	return t
end

-- World CFrame at table (x, y, h), world-upright, turned to face `viewer` horizontally, then tilted back `tiltDeg`.
local function facing(x: number, y: number, h: number, viewer: Vector3, tiltDeg: number): CFrame
	local p = Layout.toWorld(x, y, h)
	return CFrame.lookAt(p, Vector3.new(viewer.X, p.Y, viewer.Z)) * CFrame.Angles(math.rad(tiltDeg), 0, 0)
end

local function post(parent: Instance, x: number, y: number, h1: number, w: number)
	Util.tpart(parent, x - w / 2, x + w / 2, y - w / 2, y + w / 2, 0, h1, C.BoneShade, M.Bone, "Post")
end

function NeonSigns.Build(tbl: Model): Model
	local folder = Instance.new("Model")
	folder.Name = "NeonSigns"
	folder.Parent = tbl
	local viewer = Layout.toWorld(0, -60, 70) -- the play cameras look up-table from about here
	local L = Layout.Default

	-- R-O-A-R gantry: posts on the outer lane guides, a bone crossbar, four hanging panels
	local GY = 292
	post(folder, -48, GY, 37, 1.4)
	post(folder, 48, GY, 37, 1.4)
	Util.tpart(folder, -50, 50, GY - 0.7, GY + 0.7, 35.5, 37.2, C.Bone, M.Bone, "Crossbar")
	local letters = (Content.Signs and Content.Signs.RoarLanes) or { "R", "O", "A", "R" }
	for i, lane in L.lanes do
		local cf = facing(lane.cx, GY, 30.5, viewer, 10)
		Util.part(folder, {
			Name = "RoarBack" .. i,
			Size = Vector3.new(8.8, 8.8, 0.5),
			CFrame = cf * CFrame.new(0, 0, 0.45),
			Color = C.Bark,
			Material = M.Bone,
		})
		local panel = Util.part(folder, {
			Name = "RoarSign" .. i,
			Size = Vector3.new(8, 8, 0.3),
			CFrame = cf,
			Color = C.Glow,
			Material = M.Glow,
			Transparency = 0.7,
			CastShadow = false,
		})
		-- hangers from the crossbar
		for _, s in { -1, 1 } do
			Util.part(folder, {
				Name = "Hanger",
				Size = Vector3.new(0.3, 1.8, 0.3),
				CFrame = cf * CFrame.new(s * 3, 5.2, 0.3),
				Color = C.BoneShade,
				Material = M.Bone,
			})
		end
		local letter = letters[i] or lane.id:sub(1, 1)
		NeonSigns.label(panel, "LetterText", letter, C.Bark)
		panel:SetAttribute("Letter", letter)
		panel:SetAttribute("Index", i)
		panel:SetAttribute("LaneId", lane.id)
		panel:SetAttribute("BaseTransparency", 0.7)
		CollectionService:AddTag(panel, "RoarSign")
	end

	-- REX JACKPOT: on the skull rock's cap (table x -114..-89, y 241..272, cap top h 33), facing the play cameras
	do
		local m = Instance.new("Model")
		m.Name = "JackpotSign"
		local cf = facing(-101.5, 257, 39, viewer, 8)
		local board = Util.part(m, {
			Name = "Board",
			Size = Vector3.new(23, 9, 0.8),
			CFrame = cf,
			Color = C.Bark,
			Material = M.Bone,
		})
		for _, sy in { -1, 1 } do
			Util.part(m, {
				Name = "Glow",
				Size = Vector3.new(23.6, 0.6, 0.5),
				CFrame = cf * CFrame.new(0, sy * 4.8, -0.2),
				Color = C.Crown,
				Material = M.Glow,
				CastShadow = false,
			})
		end
		for _, sx in { -1, 1 } do
			Util.part(m, {
				Name = "Glow",
				Size = Vector3.new(0.6, 10.2, 0.5),
				CFrame = cf * CFrame.new(sx * 11.8, 0, -0.2),
				Color = C.Crown,
				Material = M.Glow,
				CastShadow = false,
			})
			Util.part(m, {
				Name = "Leg",
				Size = Vector3.new(1.2, 7, 1.2),
				CFrame = cf * CFrame.new(sx * 9, -7.5, 0.6),
				Color = C.StoneDark,
				Material = M.Stone,
			})
		end
		local title = Content.Signs.JackpotSign
		NeonSigns.label(board, "JackpotText", title, C.Crown)
		m.PrimaryPart = board
		CollectionService:AddTag(m, "JackpotSign")
		m.Parent = folder
	end

	-- RAMP: across the channel walls (x -74 and -58), high over the floor, with an arrow pointing up the channel
	do
		local m = Instance.new("Model")
		m.Name = "RampSign"
		local ch = L.rampChannel
		local y = 178
		post(m, ch.x0, y, 33, 1.2)
		post(m, ch.x1, y, 33, 1.2)
		local cx = (ch.x0 + ch.x1) / 2
		local cf = facing(cx, y, 29, viewer, 10)
		local board = Util.part(m, {
			Name = "Board",
			Size = Vector3.new(ch.x1 - ch.x0 + 1, 5, 0.7),
			CFrame = cf,
			Color = C.Bark,
			Material = M.Bone,
		})
		-- resting text "RAMP 2,500" (GDD 26.9); the client swaps in Content.Signs.RampCombo while a combo is lit
		local text = string.format(Content.Signs.RampArrow, "2,500")
		NeonSigns.label(board, "RampText", text, C.Glow)
		-- the arrow: a Neon chevron standing on the board, pointing up
		for _, s in { -1, 1 } do
			Util.part(m, {
				Name = "Glow",
				Size = Vector3.new(4.4, 0.9, 0.4),
				CFrame = cf * CFrame.new(s * 1.55, 4.2, -0.1) * CFrame.Angles(0, 0, math.rad(-s * 40)),
				Color = C.Glow,
				Material = M.Glow,
				Transparency = 0.3,
				CastShadow = false,
			})
		end
		m.PrimaryPart = board
		CollectionService:AddTag(m, "RampSign")
		m.Parent = folder
	end

	return folder
end

return NeonSigns
