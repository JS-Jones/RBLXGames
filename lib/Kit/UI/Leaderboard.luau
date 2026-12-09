--!strict
--[[
	Lib.Kit.UI.Leaderboard: the live round board (KitState.Board) on the HUD, plus a SurfaceGui board for the lobby
	(KitState.Top, the all-time top 10, on the BoardWall's "BoardFace" part). Client only; read only.

	Leaderboard.Start(ctx, settings?)
		settings = {
			rows = 5              live rows (3 on phone-sized screens); the player's own row is added if outside
			phases = { Playing = true, Results = true }   when the live board shows (only if it has rows)
			surface = true        build the lobby SurfaceGui on the first BasePart named "BoardFace" (or attribute
			                      KitBoardFace) that appears in workspace, or on `face`
			face = BasePart?      surfaceSource = "Top" | "Board" ("Top")     surfaceRows = 10
		}
	Leaderboard.Surface(part, settings?): SurfaceGui   a board on any part's Front face (PlayerGui, Adornee = part)
		settings = { source = "Top" | "Board", rows = 10, title = string? }
	Leaderboard.frame: Frame?   the live board frame
]]

local Players = game:GetService("Players")

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

local Leaderboard = {}
Leaderboard.frame = nil :: Frame?

type Map = { [string]: any }

local DEFAULTS = {
	rows = 5,
	phases = { Playing = true, Results = true },
	surface = true,
	face = nil,
	surfaceSource = "Top",
	surfaceRows = 10,
}

local ctx: Map = {}

local function rankColor(rank: number): Color3
	local C = ctx.theme.Colors
	return if rank == 1 then C.Gold elseif rank == 2 then C.Silver elseif rank == 3 then C.Bronze else C.TextDim
end

-- fills `holder` (with a UIListLayout) with rows; rowHeight in px or scale
local function paint(holder: Frame, rows: { Map }, rowSize: UDim2, maxText: number)
	local C = ctx.theme.Colors
	for _, ch in holder:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	for i, r in rows do
		local rank = tonumber(r.rank) or i
		local row = Instance.new("Frame")
		row.Name = "Row" .. i
		row.LayoutOrder = i
		row.Size = rowSize
		row.BorderSizePixel = 0
		row.BackgroundColor3 = if r.you then C.Accent else C.PanelDark
		row.BackgroundTransparency = if r.you then 0.55 else 0.4
		HudKit.corner(row, 6)
		row.Parent = holder
		local dim = r.out == true
		Widgets.text(row, "#" .. tostring(rank), {
			Position = UDim2.fromScale(0.02, 0.1),
			Size = UDim2.fromScale(0.18, 0.8),
			TextColor3 = rankColor(rank),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { max = maxText })
		Widgets.text(row, Format.name(tostring(r.name or ""), 14), {
			Position = UDim2.fromScale(0.2, 0.1),
			Size = UDim2.fromScale(0.5, 0.8),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if dim then C.TextDim else C.Text,
			TextTransparency = if dim then 0.3 else 0,
		}, { body = true, max = maxText })
		Widgets.text(row, if dim then ctx.content.Board.Out .. " " .. Format.short(r.score) else Format.short(r.score), {
			Position = UDim2.fromScale(0.7, 0.1),
			Size = UDim2.fromScale(0.28, 0.8),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = if dim then C.Bad else C.Text,
		}, { max = maxText })
	end
end

function Leaderboard.Surface(part: BasePart, s: Map?): SurfaceGui
	local o = s or {}
	local C = ctx.theme.Colors
	local words = ctx.content
	local source = o.source or "Top"
	local maxRows = o.rows or 10
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local sg = Instance.new("SurfaceGui")
	sg.Name = "KitBoardSurface"
	sg.Adornee = part
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = pg

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C.PanelDark
	bg.BorderSizePixel = 0
	bg.Parent = sg
	HudKit.stroke(bg, C.Accent, 10, 0)
	Widgets.text(bg, o.title or (if source == "Top" then words.Board.Top else words.Board.Title), {
		Position = UDim2.fromScale(0.05, 0.02),
		Size = UDim2.fromScale(0.9, 0.13),
		TextColor3 = C.Accent,
	}, { max = 200, stroke = 4 })
	local holder = Instance.new("Frame")
	holder.Name = "Rows"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.05, 0.17)
	holder.Size = UDim2.fromScale(0.9, 0.8)
	holder.Parent = bg
	HudKit.list(holder, 6)
	local empty = Widgets.text(bg, words.Board.Empty, {
		Position = UDim2.fromScale(0.1, 0.45),
		Size = UDim2.fromScale(0.8, 0.12),
		TextColor3 = C.TextDim,
	}, { body = true, max = 120 })

	local function refresh(rows: { Map })
		local view = Format.boardView(rows, nil, maxRows)
		empty.Visible = #view == 0
		paint(holder, view, UDim2.new(1, 0, 1 / maxRows, -6), 120)
	end
	local client = ctx.client
	if source == "Board" then
		client.onBoard(refresh)
		refresh(client.board())
	else
		client.onTop(refresh)
		refresh(client.top())
	end
	return sg
end

local function findFace(): BasePart?
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and (d:GetAttribute("KitBoardFace") == true or d.Name == "BoardFace") then
			return d
		end
	end
	return nil
end

function Leaderboard.Start(c: Map, s: Map?)
	ctx = c
	local settings = Format.merge(DEFAULTS, s)
	local client = ctx.client
	local P = client.Protocol
	local C = ctx.theme.Colors
	local gui: ScreenGui = ctx.hudScreen
	local maxRows = if Widgets.small() then math.min(settings.rows, 3) else settings.rows

	local frame = Widgets.panel(gui, {
		Name = "KitBoard",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 124),
		Size = UDim2.fromOffset(170, 30 + (maxRows + 1) * 26),
		Visible = false,
	}, true)
	frame.BackgroundTransparency = 0.3
	Leaderboard.frame = frame
	Widgets.text(frame, ctx.content.Board.Title, {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 22),
		TextColor3 = C.Accent,
	}, { max = 18 })
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(6, 30)
	holder.Size = UDim2.new(1, -12, 1, -34)
	holder.Parent = frame
	HudKit.list(holder, 2)

	local function refresh()
		local rows = client.board()
		local show = settings.phases[client.phase()] == true and #rows > 0
		frame.Visible = show
		if show then
			local view = Format.boardView(rows, Players.LocalPlayer.UserId, maxRows)
			paint(holder, view, UDim2.new(1, 0, 0, 24), 18)
		end
	end
	client.onBoard(refresh)
	workspace:GetAttributeChangedSignal(P.Attr.Phase):Connect(refresh)
	refresh()

	if settings.surface ~= false then
		local function attach(part: BasePart)
			Leaderboard.Surface(part, { source = settings.surfaceSource, rows = settings.surfaceRows })
		end
		local face = settings.face or findFace()
		if face then
			attach(face)
		else
			local conn: RBXScriptConnection? = nil
			conn = workspace.DescendantAdded:Connect(function(d: Instance)
				if d:IsA("BasePart") and (d.Name == "BoardFace" or d:GetAttribute("KitBoardFace") == true) then
					if conn then
						conn:Disconnect()
						conn = nil
					end
					attach(d)
				end
			end)
		end
	end
end

return Leaderboard
