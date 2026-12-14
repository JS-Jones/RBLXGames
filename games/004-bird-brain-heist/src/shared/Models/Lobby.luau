--!strict
--[[
	Models/Lobby: the lobby's "NEXT TURRET" board (owner: world-builder). The kit lobby itself is
	Lib.Kit.World.Lobby (World/Deck builds it).

	Lobby.board(): Model    anchored, 6 parts, 22 W x 15 H, pivot = base centre, the text faces local -Z (toward
		the viewer) (place it with CFrame.lookAt(pos, viewer)). Its "Face" part holds SurfaceGui
		"Board" > TextLabel "Text" (Lobby.setText).
	Lobby.setText(board, text)
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials

local Lobby = {}

function Lobby.board(): Model
	local m = Instance.new("Model")
	m.Name = "TurretBoard"
	local add = Util.add
	for _, x in { -10, 10 } do
		Util.solid(add(m, "Post", "Block", Vector3.new(1.2, 15, 1.2), CFrame.new(x, 7.5, 0.4), C.ArmyOlive))
	end
	local face = Util.solid(add(m, "Face", "Block", Vector3.new(20, 7, 0.6), CFrame.new(0, 10.5, 0), C.Panel))
	add(m, "Header", "Block", Vector3.new(21, 1.4, 0.8), CFrame.new(0, 14.6, 0), C.OliveDark)
	local trim = add(m, "Trim", "Block", Vector3.new(20.4, 0.4, 0.3), CFrame.new(0, 6.9, -0.3), C.BrainMagenta, M.Neon)
	trim.CastShadow = false
	local t = Util.text(face, Enum.NormalId.Front, Content.Lobby.Waiting, C.Text, { name = "Board" })
	t.Name = "Text"
	local tag = add(m, "Tag", "Block", Vector3.new(14, 3, 0.4), CFrame.new(0, 16.8, 0), C.OliveDark)
	Util.text(tag, Enum.NormalId.Front, Content.Signs.TurretQueue, C.Stencil, { name = "Tag", font = Theme.UI.FontBody })
	m.PrimaryPart = face
	face.PivotOffset = CFrame.new(0, -10.5, 0)
	return m
end

function Lobby.setText(board: Instance, text: string)
	local face = board:FindFirstChild("Face")
	local gui = face and face:FindFirstChild("Board")
	local t = gui and gui:FindFirstChild("Text")
	if t and t:IsA("TextLabel") then
		t.Text = text
	end
end

return Lobby
