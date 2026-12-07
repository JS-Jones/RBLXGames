--!strict
--[[
	UI.Boards: the cliff board displays (contract 4.5 and 9; story.md "Cliff boards"). One SurfaceGui per board in
	PlayerGui, adorned to workspace.World.Boards.<Board>.Face on NormalId.Front. Client-rendered so game-1 viewers never
	see the jackpot (their Jackpot board shows the marquee instead) or the Rampage phase name.
	  BoardLive    "THIS CYCLE": players by cycle points, with their bests (Player attributes CyclePoints, Best)
	  BoardGlobal  "ALL-TIME TOP 10" from GameState.GlobalTop (JSON), "Be the first!" when empty
	  BoardJackpot "REX JACKPOT" from GameState.Jackpot (1 Hz), "x2 DURING RAMPAGE!" during Rampage
	  BoardCycle   "HAUNT CYCLE": phase, countdown and your next medal

	Boards.Start()
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Format = require(script.Parent.Format)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Boards = {}

-- SurfaceGui pixels per stud, per board. TextScaled caps at 100 px, so the Jackpot board uses a low density to get
-- digits about 10 studs tall (style.md); the others keep their rows crisp.
local PPS: { [string]: number } = { BoardLive = 12, BoardGlobal = 12, BoardJackpot = 7, BoardCycle = 10 }

type Board = { gui: SurfaceGui, root: Frame }
local boards: { [string]: Board } = {}

local function makeGui(face: BasePart, name: string, pps: number): Board
	local pg = Ctx.Player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Adornee = face
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = true
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	Kit.pad(root, 8)
	gui.Parent = pg
	return { gui = gui, root = root }
end

local function clear(b: Board)
	for _, ch in b.root:GetChildren() do
		if not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
end

local function title(b: Board, text: string, scaleH: number, color: Color3?)
	Kit.text(b.root, text, { Size = UDim2.fromScale(1, scaleH) }, { size = 200, color = color or C.Accent, stroke = 4 })
end

local function rowsFrame(b: Board, top: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(0, top)
	f.Size = UDim2.fromScale(1, 1 - top)
	f.Parent = b.root
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 2)
	l.Parent = f
	return f
end

local function row(parent: Instance, order: number, cells: { string }, widths: { number }, color: Color3, h: number)
	local r = Instance.new("Frame")
	r.BackgroundTransparency = 1
	r.LayoutOrder = order
	r.Size = UDim2.new(1, 0, h, -2)
	r.Parent = parent
	local x = 0
	for i, text in cells do
		Kit.text(r, text, {
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.fromScale(widths[i], 1),
			TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		}, { size = 60, color = color })
		x += widths[i]
	end
end

---------------------------------------------------------------------------------------------------------------------
local function renderLive()
	local b = boards.BoardLive
	if not b then
		return
	end
	clear(b)
	local L = Content.Boards.Live
	title(b, L.Title, 0.16)
	local list = rowsFrame(b, 0.18)
	local widths = { 0.5, 0.25, 0.25 }
	row(list, 0, { L.Name, L.Cycle, L.Best }, widths, C.TextDim, 0.1)
	local entries = {}
	for _, plr in Players:GetPlayers() do
		local cp = plr:GetAttribute("CyclePoints")
		local best = plr:GetAttribute("Best")
		table.insert(entries, {
			plr = plr,
			cycle = if type(cp) == "number" then cp else 0,
			best = if type(best) == "number" then best else 0,
		})
	end
	table.sort(entries, function(a, c)
		if a.cycle ~= c.cycle then
			return a.cycle > c.cycle
		end
		return a.best > c.best
	end)
	for i, e in entries do
		if i > 8 then
			break
		end
		local me = e.plr == Ctx.Player
		row(list, i, {
			Format.name(e.plr.DisplayName),
			Format.commas(e.cycle),
			Format.commas(e.best),
		}, widths, if me then C.Accent else C.Text, 0.1)
	end
end

local function renderGlobal()
	local b = boards.BoardGlobal
	if not b then
		return
	end
	clear(b)
	local G = Content.Boards.Global
	title(b, G.Title, 0.16)
	local raw = Ctx.gameState("GlobalTop")
	local list: { any } = {}
	if type(raw) == "string" and raw ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(decoded) == "table" then
			list = decoded
		end
	end
	if #list == 0 then
		Kit.text(b.root, if raw == nil then Content.Boards.Loading else G.Empty, {
			Position = UDim2.fromScale(0, 0.4),
			Size = UDim2.fromScale(1, 0.2),
		}, { size = 120, color = C.TextDim })
		return
	end
	local rows = rowsFrame(b, 0.18)
	for i, e in list do
		if i > 10 or type(e) ~= "table" then
			break
		end
		local me = Ctx.isMe(e.userId)
		row(rows, i, {
			Format.fill(G.Rank, i) .. "  " .. Format.name(tostring(e.name or "?")),
			Format.commas(if type(e.score) == "number" then e.score else 0),
		}, { 0.62, 0.38 }, if me then C.Accent elseif i == 1 then C.Gold else C.Text, 0.082)
	end
end

local lastJackpotKey = ""
local function renderJackpot()
	local b = boards.BoardJackpot
	if not b then
		return
	end
	local game1 = Ctx.isGame1()
	local jp = Ctx.gameState("Jackpot")
	local rampage = Ctx.gameState("CyclePhase") == "Rampage"
	local key = tostring(game1) .. tostring(jp) .. tostring(rampage)
	if key == lastJackpotKey then
		return
	end
	lastJackpotKey = key
	clear(b)
	if game1 then
		-- game-1 viewers never see the jackpot: the marquee instead
		local m = Content.Signs.Marquee
		Kit.text(b.root, m[1], { Size = UDim2.fromScale(1, 0.62) }, { size = 400, color = C.Accent, stroke = 6 })
		Kit.text(b.root, m[2] or "", { Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38) }, {
			size = 300,
			color = Theme.Colors.RexBody,
			stroke = 5,
		})
		return
	end
	local J = Content.Boards.Jackpot
	title(b, J.Title, 0.22, C.Crown)
	Kit.text(b.root, Format.commas(if type(jp) == "number" then jp else 0), {
		Position = UDim2.fromScale(0, 0.22),
		Size = UDim2.fromScale(1, 0.52),
	}, { size = 400, color = C.Crown, stroke = 6 })
	Kit.text(b.root, if rampage then J.Rampage else J.Hint, {
		Position = UDim2.fromScale(0, 0.76),
		Size = UDim2.fromScale(1, 0.24),
	}, { size = 200, color = if rampage then C.Danger else C.Text })
end

local cycleLabel: TextLabel? = nil
local function renderCycle()
	local b = boards.BoardCycle
	if not b then
		return
	end
	local phase = Ctx.gameState("CyclePhase")
	local endsAt = Ctx.gameState("PhaseEndsAt")
	local left = if type(endsAt) == "number" then math.max(0, endsAt - Ctx.serverNow()) else 0
	local parts = { Content.Boards.Cycle.Title }
	if type(phase) == "string" and not (phase == "Rampage" and Ctx.isGame1()) then
		local name = (Content.Cycle.Phases :: any)[phase]
		if name then
			table.insert(parts, name)
		end
	end
	table.insert(parts, Format.countdown(left, Content.Cycle.Countdown))
	if not Ctx.isGame1() then
		table.insert(parts, Format.fill(Content.Boards.Cycle.NextMedal, Hud.nextMedalText()))
	end
	local color = (UI.PhaseColors :: any)[phase] or C.Accent
	local label = cycleLabel
	if not label or not label.Parent then
		label = Kit.text(b.root, "", { Size = UDim2.fromScale(1, 1) }, { size = 200, stroke = 4 })
		cycleLabel = label
	end
	local l = label :: TextLabel
	l.Text = table.concat(parts, "  ·  ")
	l.TextColor3 = color
end

---------------------------------------------------------------------------------------------------------------------
local function attach(): boolean
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Boards")
	if not folder then
		return false
	end
	for _, name in { "BoardLive", "BoardGlobal", "BoardJackpot", "BoardCycle" } do
		local m = folder:FindFirstChild(name)
		local face = m and m:FindFirstChild("Face", true)
		if face and face:IsA("BasePart") then
			boards[name] = makeGui(face, "BTP_" .. name, PPS[name] or 12)
		end
	end
	return next(boards) ~= nil
end

function Boards.Start()
	task.spawn(function()
		local tries = 0
		while not attach() do
			tries += 1
			if tries == 6 then
				Ctx.warnOnce("boards", "workspace.World.Boards not found yet; retrying")
			end
			task.wait(5)
		end
		local function safe(fn: () -> ())
			local ok, err = pcall(fn)
			if not ok then
				Ctx.warnOnce("boards:render", tostring(err))
			end
		end
		safe(renderGlobal)
		local globalConn: RBXScriptConnection? = nil
		Ctx.Player:GetAttributeChangedSignal("Game1"):Connect(function()
			lastJackpotKey = ""
			safe(renderJackpot)
			safe(renderCycle)
		end)
		local tick = 0
		while true do
			safe(renderJackpot)
			safe(renderCycle)
			if tick % 2 == 0 then
				safe(renderLive)
			end
			local gs = Ctx.gameStateFolder()
			if gs and not globalConn then
				globalConn = gs:GetAttributeChangedSignal("GlobalTop"):Connect(function()
					safe(renderGlobal)
				end)
				safe(renderGlobal)
			end
			tick += 1
			task.wait(1)
		end
	end)
end

return Boards
