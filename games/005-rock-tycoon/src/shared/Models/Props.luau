--!strict
--[[
	Models/Props: plot props for the late game (owner: world-builder; GDD §10, §18).
	Local models: base y 0, FRONT = local -Z (World pivots them with CFrame.lookAt toward the player).

	Props.pebble(opts?): Model "Pebble"   Old Pebble, the boxy prospector statue (Block body, Ball head, Wedge hat
	        brim + crown, a beard, a Cylinder pickaxe on his shoulder) on a Marble plinth, holding the GOALS board:
	        "Board" (Board colour, Gold trim) with SurfaceGui "Gui" (Content.Signs.GoalsBoard) on its Front and a
	        ProximityPrompt "KitPrompt" (KitAction = "Goals"). ~5 x 9 x 3 statue + a 9 x 6 board. Parts: 14.
	Props.boardWall(opts?): Model "BoardWall"   the leaderboard wall: Marble frame (posts + cap) with a Gold trim,
	        the blank "BoardFace" part (26 x 13, KitBoardFace = true; Kit BoardWall draws on its Front) and a title
	        plate (Content.Signs.BoardWall). Parts: 8.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Content: any = require(script.Parent.Parent:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local UP = CFrame.Angles(0, 0, math.pi / 2)

local Props = {}

function Props.pebble(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Pebble"
	local stone = C.CliffLight
	-- the statue stands at local x -5, the board at x +2 (he holds its left edge)
	local plinth = Mk.block(m, "Plinth", Vector3.new(5, 1, 4), CFrame.new(-5, 0.5, 0), C.Marble, M.Marble)
	Mk.block(m, "Legs", Vector3.new(2.6, 2.4, 1.6), CFrame.new(-5, 2.2, 0), C.CliffDark, M.Rock)
	Mk.block(m, "Body", Vector3.new(3.2, 3, 2), CFrame.new(-5, 4.9, 0), stone, M.Rock)
	Mk.block(m, "Belt", Vector3.new(3.3, 0.5, 2.1), CFrame.new(-5, 3.6, 0), C.Wood, M.Default)
	Mk.ball(m, "Head", 2.4, CFrame.new(-5, 7.5, 0), stone, M.Rock)
	Mk.wedge(m, "Beard", Vector3.new(1.8, 1.4, 0.6), CFrame.new(-5, 6.8, -1.05) * CFrame.Angles(math.pi, 0, 0), C.Snow, M.Default)
	Mk.cyl(m, "Brim", 0.3, 3.8, CFrame.new(-5, 8.5, 0) * UP, C.Wood, M.Default)
	Mk.wedge(m, "Hat", Vector3.new(2.2, 1.4, 2.2), CFrame.new(-5, 9.35, 0), C.Wood, M.Default)
	Mk.block(m, "Arm", Vector3.new(4.2, 0.8, 0.8), CFrame.new(-2.6, 5.6, -0.4), stone, M.Rock)
	-- the pickaxe on his right shoulder
	Mk.cyl(m, "Handle", 4.4, 0.4, CFrame.new(-6.8, 7.4, 0.6) * CFrame.Angles(0, 0, math.rad(60)), C.Wood, M.Default)
	Mk.wedge(m, "PickHead", Vector3.new(0.5, 0.8, 2.6), CFrame.new(-8, 9.3, 0.6) * CFrame.Angles(0, math.pi / 2, 0), C.Steel, M.Metal)
	-- the GOALS board on a post
	Mk.block(m, "Post", Vector3.new(0.6, 5, 0.6), CFrame.new(2, 2.5, 0.3), C.Wood, M.Default)
	local board = Mk.block(m, "Board", Vector3.new(9, 5.4, 0.4), CFrame.new(2, 7.4, 0), C.Board, M.Default)
	Mk.block(m, "Trim", Vector3.new(9.4, 5.8, 0.2), CFrame.new(2, 7.4, 0.25), C.Gold, M.Default)
	Mk.surface(board, Enum.NormalId.Front, string.split(Content.Signs.GoalsBoard, "\n"), { C.Gold, C.Text })
	local name = Mk.block(m, "NamePlate", Vector3.new(4.2, 0.9, 0.2), CFrame.new(-5, 0.6, -2.1), C.Board, M.Default, false)
	Mk.surface(name, Enum.NormalId.Front, { (string.split(Content.Signs.Pebble, "\n"))[1] }, { C.Gold })
	local p = Instance.new("ProximityPrompt")
	p.Name = "KitPrompt"
	p.ActionText = Content.Prompts.Goals
	p.ObjectText = (string.split(Content.Signs.GoalsBoard, "\n"))[1]
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p:SetAttribute("KitAction", "Goals")
	p.Parent = board
	m:SetAttribute("KitAction", "Goals")
	Mk.pivotAt(m, plinth, CFrame.new())
	return Mk.finish(m, plinth, opts)
end

function Props.boardWall(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "BoardWall"
	local W, H = 26, 13
	local first: BasePart? = nil
	for _, s in { -1, 1 } do
		local p = Mk.block(m, "Pillar", Vector3.new(1.6, H + 4, 1.6), CFrame.new(s * (W / 2 + 0.8), (H + 4) / 2, 0), C.Marble, M.Marble)
		first = first or p
	end
	Mk.block(m, "Back", Vector3.new(W, H + 2, 0.6), CFrame.new(0, (H + 2) / 2 + 1, 0.5), C.Board, M.Default)
	local face = Mk.block(m, "BoardFace", Vector3.new(W, H, 0.4), CFrame.new(0, H / 2 + 1.5, 0), C.Board, M.Default)
	face:SetAttribute("KitBoardFace", true)
	Mk.block(m, "Cap", Vector3.new(W + 4, 1, 2), CFrame.new(0, H + 4.5, 0), C.Marble, M.Marble)
	Mk.block(m, "Trim", Vector3.new(W + 4.2, 0.3, 2.2), CFrame.new(0, H + 5.15, 0), C.Gold, M.Default)
	local title = Mk.block(m, "Title", Vector3.new(14, 2.2, 0.3), CFrame.new(0, H + 2.6, -0.4), C.Board, M.Default)
	Mk.surface(title, Enum.NormalId.Front, { Content.Signs.BoardWall }, { C.Gold })
	Mk.block(m, "Kick", Vector3.new(W + 3, 1.2, 1.6), CFrame.new(0, 0.6, 0), C.MarbleAlt, M.Marble)
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

return Props
