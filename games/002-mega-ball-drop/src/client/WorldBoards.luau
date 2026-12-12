--!strict
--[[
	WorldBoards (client): the plaza leaderboard wall (build rating gap 4). Three all-time top 10 columns on the
	kit BoardWall's BoardFace (about 24 x 13 studs, Front face), drawn as a PlayerGui SurfaceGui:
	- BIGGEST DROPS   the kit's Score top (KitClient.top / onTop)                 score = Tickets (short)
	- TICKETS         ReplicatedStorage.GameBoards.Tickets (JSON { id, name, score, rank })  score = balance (short)
	- SUPERSIZE       ReplicatedStorage.GameBoards.Supersize                         score = level -> "S3"
	Your own row is highlighted gold. Empty columns show the kit's "no scores yet" line.

	WorldBoards.Surface(face: BasePart): SurfaceGui
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local KitClient = require(KitUI:WaitForChild("Client")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local C = Theme.Colors
local LocalPlayer = Players.LocalPlayer

local WorldBoards = {}

local ROWS = 10
local TITLES = {
	Drops = Content.Signs.BoardTitle,
	Tickets = (Content.Signs :: any).BoardTickets or string.upper(Content.Kit.Currency), -- owner: Tickets replaces Highest Floor
	Supersize = Content.Signs.BoardSupersize,
}
local ACCENT = { Drops = C.Gold, Tickets = C.Mint, Supersize = C.Pink }

local function sorted(rows: { any }): { any }
	local out = {}
	for _, r in rows do
		if type(r) == "table" and tonumber(r.score) then
			table.insert(out, r)
		end
	end
	table.sort(out, function(a, b)
		local ra, rb = tonumber(a.rank), tonumber(b.rank)
		if ra and rb and ra ~= rb then
			return ra < rb
		end
		return (tonumber(a.score) or 0) > (tonumber(b.score) or 0)
	end)
	return out
end

local function scoreText(kind: string, score: number): (string, Color3)
	if kind == "Floor" then
		local k = math.clamp(math.floor(score), 1, Ctx.floors())
		return string.upper(Ctx.floorName(k)), Ctx.gem(k)
	elseif kind == "Supersize" then
		local tiers = Theme.Ball.Tiers
		return FallMath.fill(Content.Hud.SupersizeBadge, math.floor(score)), tiers[math.clamp(math.floor(score) + 1, 1, #tiers)] or C.Gold
	end
	return Format.short(score), C.Gold
end

local function column(parent: Instance, kind: string, order: number): ({ any }) -> ()
	local col = Instance.new("Frame")
	col.Name = kind
	col.LayoutOrder = order
	col.Size = UDim2.new(1 / 3, -14, 1, 0)
	col.BackgroundColor3 = UI.PanelColor
	col.BorderSizePixel = 0
	HudKit.corner(col, 18)
	HudKit.stroke(col, ACCENT[kind], 6, 0)
	col.Parent = parent
	Widgets.text(col, TITLES[kind], {
		Position = UDim2.fromScale(0.04, 0.02),
		Size = UDim2.fromScale(0.92, 0.12),
		TextColor3 = ACCENT[kind],
	}, { max = 70, stroke = 3 }).Font = UI.Font
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.04, 0.16)
	holder.Size = UDim2.fromScale(0.92, 0.82)
	holder.Parent = col
	HudKit.list(holder, 4)
	local empty = Widgets.text(col, (Ctx.kit and Ctx.kit.content and Ctx.kit.content.Board and Ctx.kit.content.Board.Empty) or "", {
		Position = UDim2.fromScale(0.08, 0.45),
		Size = UDim2.fromScale(0.84, 0.1),
		TextColor3 = C.Metal,
	}, { body = true, max = 40 })
	return function(rows: { any })
		for _, ch in holder:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local list = sorted(rows)
		empty.Visible = #list == 0
		for i, r in list do
			if i > ROWS then
				break
			end
			local mine = tonumber(r.id) == LocalPlayer.UserId
			local row = Instance.new("Frame")
			row.LayoutOrder = i
			row.Size = UDim2.new(1, 0, 1 / ROWS, -4)
			row.BackgroundColor3 = if mine then C.Gold else C.Backboard
			row.BackgroundTransparency = if mine then 0.2 else 0.4
			row.BorderSizePixel = 0
			HudKit.corner(row, 8)
			row.Parent = holder
			local fg = if mine then UI.TextStroke else C.Flash
			Widgets.text(row, tostring(i), {
				Size = UDim2.fromScale(0.12, 1),
				TextColor3 = if i <= 3 then C.Gold else fg,
			}, { max = 40, stroke = 0 }).Font = UI.Font
			Widgets.text(row, Format.name(tostring(r.name or ""), 14), {
				Position = UDim2.fromScale(0.13, 0),
				Size = UDim2.fromScale(0.5, 1),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = fg,
			}, { body = true, max = 34, stroke = 0 })
			local txt, color = scoreText(kind, tonumber(r.score) or 0)
			Widgets.text(row, txt, {
				Position = UDim2.fromScale(0.62, 0),
				Size = UDim2.fromScale(0.37, 1),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = if mine then UI.TextStroke else color,
			}, { max = 36, stroke = 0 }).Font = UI.Font
		end
	end
end

local function bindGameBoard(name: string, set: ({ any }) -> ())
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("GameBoards", 60)
		local v = folder and folder:WaitForChild(name, 60)
		if not v or not v:IsA("StringValue") then
			return
		end
		local sv = v :: StringValue
		local function update()
			local ok, data = pcall(HttpService.JSONDecode, HttpService, sv.Value)
			set(if ok and type(data) == "table" then data else {})
		end
		sv.Changed:Connect(update)
		update()
	end)
end

function WorldBoards.Surface(face: BasePart): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Name = "MBDBoards"
	sg.Adornee = face
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C.Backboard
	bg.BorderSizePixel = 0
	bg.Parent = sg
	local pad = Instance.new("UIPadding")
	for _, k in { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" } do
		(pad :: any)[k] = UDim.new(0, 14)
	end
	pad.Parent = bg
	local l = HudKit.list(bg, 14, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local drops = column(bg, "Drops", 1)
	local tickets = column(bg, "Tickets", 2)
	local super = column(bg, "Supersize", 3)
	KitClient.onTop(drops)
	drops(KitClient.top())
	bindGameBoard("Tickets", tickets) -- gameplay-engineer: ReplicatedStorage.GameBoards.Tickets (current balance)
	bindGameBoard("Supersize", super)
	sg.Parent = LocalPlayer:WaitForChild("PlayerGui")
	return sg
end

return WorldBoards
