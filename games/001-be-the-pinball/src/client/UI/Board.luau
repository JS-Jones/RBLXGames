--!strict
--[[
	UI.Board: the live round mini-board (GDD 26.5; contract 16.5), the 6th always-on HUD item.
	From `RoundBoard {top = {{userId, name, points, balls, out}}}` (2 Hz while Playing, best first): the top 3 plus
	you (with your rank) if you're lower. The leader gets a crown badge; Out players read Round.Board.Out. Top left,
	under the AFK tag, compact (it never reaches the table's centre).

	Board.Start()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Format = require(script.Parent.Format)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Board = {}

local ROW_H = 24
local WIDTH = 210
local MAX_ROWS = 4

type Row = { frame: Frame, crown: Frame, rank: TextLabel, name: TextLabel, value: TextLabel }

local screen: ScreenGui
local panel: Frame
local rows: { Row } = {}
local lastAt = -math.huge

local function makeRow(i: number): Row
	local f = Instance.new("Frame")
	f.Name = "Row" .. i
	f.BackgroundTransparency = 1
	f.LayoutOrder = i + 1
	f.Size = UDim2.new(1, 0, 0, ROW_H)
	f.Parent = panel
	local crown = Instance.new("Frame")
	crown.Name = "Crown"
	crown.AnchorPoint = Vector2.new(0, 0.5)
	crown.Position = UDim2.new(0, 2, 0.5, 0)
	crown.Size = UDim2.fromOffset(12, 12)
	crown.Rotation = 45
	crown.BackgroundColor3 = C.Crown
	crown.BorderSizePixel = 0
	crown.Visible = false
	Kit.stroke(crown, C.TextStroke, 1, 0)
	crown.Parent = f
	local rank = Kit.text(f, "", {
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(0, 22, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = 16, body = true, color = C.TextDim })
	local name = Kit.text(f, "", {
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -120, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = 16, body = true })
	local value = Kit.text(f, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.new(0, 80, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, { size = 16, body = true })
	return { frame = f, crown = crown, rank = rank, name = name, value = value }
end

local function render(top: { any })
	-- top 3, then you if you're further down
	local shown: { { entry: any, rank: number } } = {}
	local mine = 0
	for i, e in top do
		if type(e) == "table" then
			if i <= 3 then
				table.insert(shown, { entry = e, rank = i })
			end
			if Ctx.isMe(e.userId) then
				mine = i
			end
		end
	end
	if mine > 3 then
		table.insert(shown, { entry = top[mine], rank = mine })
	end
	for i = 1, MAX_ROWS do
		local r = rows[i]
		local s = shown[i]
		r.frame.Visible = s ~= nil
		if s then
			local e = s.entry
			local me = Ctx.isMe(e.userId)
			r.crown.Visible = s.rank == 1
			r.rank.Text = tostring(s.rank)
			r.name.Text = Format.name(tostring(e.name or "?"), 12)
			r.name.TextColor3 = if me then C.Accent elseif s.rank == 1 then C.Crown else C.Text
			local value = Format.commas(if type(e.points) == "number" then e.points else 0)
			if e.out == true then
				value = Content.Round.Board.Out .. " " .. value
			end
			r.value.Text = value
			r.value.TextColor3 = if e.out == true then C.TextDim else C.Text
		end
	end
	panel.Size = UDim2.fromOffset(WIDTH, ROW_H * (#shown + 1) + 10)
end

local function updateVisible()
	local playing = Ctx.gameState("RoundState") == "Playing" or Ctx.gameState("RoundState") == "Play"
	panel.Visible = playing and os.clock() - lastAt < 3 and not Ctx.hubVisible and not Ctx.panelOpen
end

function Board.Start()
	screen = Kit.screen("BTP_Board", 5, false)
	panel = Kit.panel(screen, {
		Name = "RoundBoard",
		Position = UDim2.fromOffset(UI.Padding.Screen, 46),
		Size = UDim2.fromOffset(WIDTH, ROW_H * 2),
		Visible = false,
	})
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = panel
	Kit.list(panel, 0, false)
	Kit.text(panel, Content.Round.Board.Title, {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, ROW_H - 4),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { size = 14, color = C.TextDim })
	for i = 1, MAX_ROWS do
		rows[i] = makeRow(i)
	end
	Ctx.on("RoundBoard", function(p)
		if type(p.top) == "table" then
			lastAt = os.clock()
			render(p.top)
			updateVisible()
		end
	end)
	task.spawn(function()
		while screen.Parent do
			pcall(updateVisible)
			task.wait(0.5)
		end
	end)
end

return Board
