--!strict
--[[
	Lib.Kit.UI.BoardWall (Kit v2): a leaderboard wall with several all-time top-10 columns on one part (the kit
	Lobby's BoardWall.BoardFace, or any part). Columns read ReplicatedStorage.KitState: "Top" (the kit Score top)
	and "Board_<id>" (Kit.Server.Boards). Your own row is highlighted. Generalised from game 002's WorldBoards.

	BoardWall.Surface(face: BasePart, columns, theme?, settings?): SurfaceGui   (PlayerGui, Adornee = face, Front)
		columns = { { source = "Top" | "Board_<id>", title, format = fn(score) -> string? } }   (1..4 columns)
		settings = { rows = 10, empty = "No scores yet", pixelsPerStud = 40 }
	Client only. Updates live when the KitState values change.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(script.Parent.Format)
local KitTheme = require(script.Parent.Parent.Shared.Theme)

type Map = { [string]: any }

local BoardWall = {}

local function decode(v: StringValue?): { Map }
	if not v or v.Value == "" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v.Value)
	return if ok and type(t) == "table" then t else {}
end

function BoardWall.Surface(face: BasePart, columns: { Map }, t: Map?, settings: Map?): SurfaceGui
	local theme = KitTheme.merge(t)
	local C = theme.Colors
	local S = settings or {}
	local rows = S.rows or 10
	local gui = Instance.new("SurfaceGui")
	gui.Name = "KitBoardWall"
	gui.Adornee = face
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = S.pixelsPerStud or 40
	gui.ResetOnSpawn = false
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C.PanelDark
	bg.Parent = gui
	local n = math.max(1, #columns)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local state = ReplicatedStorage:WaitForChild("KitState", 30)
	for i, col in columns do
		local f = Instance.new("Frame")
		f.Name = "Col" .. i
		f.BackgroundTransparency = 1
		f.Position = UDim2.fromScale((i - 1) / n + 0.01, 0.02)
		f.Size = UDim2.fromScale(1 / n - 0.02, 0.96)
		f.Parent = bg
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.1)
		title.Font = theme.Font
		title.TextScaled = true
		title.TextColor3 = C.Gold
		title.Text = col.title or col.source
		title.Parent = f
		local list = Instance.new("Frame")
		list.Name = "Rows"
		list.BackgroundTransparency = 1
		list.Position = UDim2.fromScale(0, 0.12)
		list.Size = UDim2.fromScale(1, 0.88)
		list.Parent = f
		local function paint()
			list:ClearAllChildren()
			local value = state and state:FindFirstChild(col.source)
			local data = decode(if value and value:IsA("StringValue") then value else nil)
			if #data == 0 then
				local e = Instance.new("TextLabel")
				e.BackgroundTransparency = 1
				e.Size = UDim2.fromScale(1, 0.1)
				e.Font = theme.FontBody
				e.TextScaled = true
				e.TextColor3 = C.TextDim
				e.Text = S.empty or "No scores yet"
				e.Parent = list
				return
			end
			for r = 1, math.min(rows, #data) do
				local row = data[r]
				local you = tonumber(row.id) == me
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = if you then 0.5 else 1
				l.BackgroundColor3 = C.Accent
				l.Position = UDim2.fromScale(0, (r - 1) / rows)
				l.Size = UDim2.fromScale(1, 1 / rows - 0.005)
				l.Font = theme.FontBody
				l.TextScaled = true
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.TextColor3 = if r == 1 then C.Gold elseif r == 2 then C.Silver elseif r == 3 then C.Bronze else C.Text
				local okF, sc = pcall(col.format or Format.short, row.score)
				l.Text = string.format("#%d %s  %s", r, Format.name(tostring(row.name or ""), 14), if okF then tostring(sc) else tostring(row.score))
				l.Parent = list
			end
		end
		paint()
		if state then
			local function hook(v: Instance)
				if v.Name == col.source and v:IsA("StringValue") then
					v.Changed:Connect(paint)
					paint()
				end
			end
			for _, v in state:GetChildren() do
				hook(v)
			end
			state.ChildAdded:Connect(hook)
		end
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

return BoardWall
