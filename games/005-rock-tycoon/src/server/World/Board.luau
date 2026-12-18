--!strict
--[[
	World/Board: the cliff board's pegs, kickers and bins (owner: world-builder; contract §2.3, §7).

	BoardWorld.build(root): Model            Models.Board.build + every peg slot of all 16 rows (contract grid:
	        odd rows 11 pegs x -50..50, even rows 10 pegs x -45..45, id = row * 100 + col) as plain Pegs, rows > 3
	        hidden; default side kickers on even rows; bins 3 (x1 x2 x1).
	BoardWorld.setBoard(board, layout?, rows) the layout (Shared/Layout.build) decides each slot's element and the
	        kickers: layout.Pegs = { { id, x, y, row, el, ax, ay, bx, by, dir? } } (el "PortalExit" = the portal exit
	        takes that slot), layout.Kickers = { { id, ax, ay, bx, by, r } } (positions refreshed from it). A slot whose element changed is rebuilt in place;
	        rows <= `rows` are shown, the rest hidden (Transparency 1; parts stay, one per slot).
	BoardWorld.setBins(board, n, values, boost)   rebuilds Board.Bins and Board.BinLabels
	BoardWorld.stepCup(board, t)   Board.Cup (15 bins: the drifting x100 cup, Bins.jackpot) to Layout.cupX(t)
	Board.PortalExit               the Gold Portal exit at layout.PortalExit (setBoard; removed when portals are off)
	BoardWorld.setSockets(board, rows)   Board.Sockets: 10-11 ghost rings + a "ROW n $X" tag on row rows+1 (hidden at 16)
]]

local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Anchors: any = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local function cfg(): any
	local mod = Shared:FindFirstChild("Config")
	local ok, c = pcall(require, mod :: ModuleScript)
	return if ok and type(c) == "table" then c else {}
end
local function cupConfig(): any
	local c = cfg()
	return type(c.Bins) == "table" and c.Bins.Cup or nil
end
local function layoutMod(): any
	local mod = Shared:FindFirstChild("Layout")
	local ok, l = pcall(require, mod :: ModuleScript)
	return if ok then l else nil
end
local ROW_TAG: string = Content.Signs.RowTag or "ROW %d  %s" -- %d = row, %s = price
local Cfg = require(script.Parent.Cfg)

local BoardWorld = {}

local function defaultSlots(): { any }
	local out = {}
	for k = 1, Anchors.Board.Rows do
		local y = Anchors.rowY(k)
		local odd = k % 2 == 1
		local n = if odd then 11 else 10
		for col = 1, n do
			local x = if odd then -50 + (col - 1) * 10 else -45 + (col - 1) * 10
			table.insert(out, { id = k * 100 + col, x = x, y = y, row = k, el = "Peg" })
		end
	end
	return out
end

local function defaultKickers(): { any }
	local out = {}
	for k = 2, Anchors.Board.Rows, 2 do
		local y = Anchors.rowY(k)
		table.insert(out, { id = 9000 + 2 * k - 1, ax = -60, ay = y + 3, bx = -52, by = y - 1, r = 0.6, row = k })
		table.insert(out, { id = 9000 + 2 * k, ax = 60, ay = y + 3, bx = 52, by = y - 1, r = 0.6, row = k })
	end
	return out
end

local function rowOfY(y: number): number
	local k = math.floor((Anchors.Board.Row1Y - y) / Anchors.Board.RowStep + 0.5) + 1
	return math.clamp(k, 1, Anchors.Board.Rows)
end

local function remember(part: BasePart)
	for _, p in part:GetDescendants() do
		if p:IsA("BasePart") then
			p:SetAttribute("T0", p.Transparency)
		end
	end
	part:SetAttribute("T0", part.Transparency)
end

local function show(part: BasePart, on: boolean)
	local list: { Instance } = part:GetDescendants()
	table.insert(list, part)
	for _, p in list do
		if p:IsA("BasePart") then
			local t0 = p:GetAttribute("T0")
			p.Transparency = if on then (if type(t0) == "number" then t0 else 0) else 1
		elseif p:IsA("Light") or p:IsA("ParticleEmitter") or p:IsA("Sparkles") then
			(p :: any).Enabled = on
		end
	end
	part:SetAttribute("Shown", on)
end

local function buildPeg(pegs: Instance, slot: any): BasePart
	local el = slot.el or slot.kind or slot.element or "Peg"
	local part = Models.Board.peg(el, slot, pegs)
	part.Anchored = true
	for _, d in part:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	remember(part)
	return part
end

local function buildKickers(board: Model, list: { any })
	local folder = board:FindFirstChild("Kickers") :: Model
	folder:ClearAllChildren()
	for _, k in list do
		local part = Models.Board.kicker(k, folder)
		part:SetAttribute("Row", k.row or rowOfY(math.max(k.ay, k.by)))
		remember(part)
	end
end

function BoardWorld.build(root: Instance): Model
	local board = Models.Board.build({ anchored = true })
	local pegs = board:FindFirstChild("Pegs") :: Model
	for _, slot in defaultSlots() do
		buildPeg(pegs, slot)
	end
	buildKickers(board, defaultKickers())
	-- ghost sockets for the next unbought row (flush rings, non-colliding, never peg-shaped) + a "ROW n $X" tag
	local sockets = board:FindFirstChild("Sockets") :: Model
	for i = 1, 11 do
		local p = Models.Board.socket(sockets, i)
		if i == 1 then
			local bb = Models.Mk.board(p, "Tag", Vector3.new(-8, 0, 0), Vector2.new(10, 2.4), 160)
			Models.Mk.text(bb, "Text", "", Theme.Colors.Gold, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		end
	end
	board.Parent = root
	BoardWorld.setBoard(board, nil, 3)
	BoardWorld.setBins(board, 3, { 1, 2, 1 }, 1)
	return board
end

function BoardWorld.setBoard(board: Model, layout: any, rows: number)
	local pegs = board:FindFirstChild("Pegs") :: Model
	local slots = if type(layout) == "table" then (layout.Pegs or layout.slots or layout.pegs) else nil
	if type(slots) == "table" then
		for _, slot in slots do
			if type(slot) == "table" and slot.id ~= nil then
				local el = slot.el or slot.kind or slot.element or "Peg"
				local name = "Peg_" .. tostring(slot.id)
				local old = pegs:FindFirstChild(name)
				if not old or old:GetAttribute("Element") ~= el then
					if old then
						old:Destroy()
					end
					if el == "PortalExit" then
						-- the exit replaces this slot's peg (one part per slot)
						local e = Models.Elements.buildPortalExit(pegs, { id = slot.id, exit = { x = slot.x, y = slot.y } })
						e.Name = name
						e:SetAttribute("PegId", slot.id)
						e:SetAttribute("Row", slot.row or rowOfY(slot.y))
						e:SetAttribute("Element", "PortalExit")
						remember(e)
					else
						buildPeg(pegs, slot)
					end
				end
			end
		end
	end
	local kick = if type(layout) == "table" then (layout.Kickers or layout.kickers) else nil
	if type(kick) == "table" then
		-- the layout only lists built rows: keep the full set (hidden rows) and take positions from it
		local merged = defaultKickers()
		local byId = {}
		for _, k in kick do
			byId[k.id] = k
		end
		for i, k in merged do
			local lk = byId[k.id]
			if lk then
				merged[i] = { id = lk.id, ax = lk.ax, ay = lk.ay, bx = lk.bx, by = lk.by, r = lk.r, row = k.row }
			end
		end
		buildKickers(board, merged)
	end
	for _, folderName in { "Pegs", "Kickers" } do
		local f = board:FindFirstChild(folderName)
		if f then
			for _, p in f:GetChildren() do
				if p:IsA("BasePart") then
					local row = p:GetAttribute("Row")
					show(p, type(row) == "number" and row <= rows)
				end
			end
		end
	end
	board:SetAttribute("Rows", rows)
	BoardWorld.setSockets(board, rows)
	BoardWorld.setPortalExit(board, layout)
end

function BoardWorld.setSockets(board: Model, rows: number)
	local sockets = board:FindFirstChild("Sockets")
	if not sockets then
		return
	end
	local k = rows + 1
	local visible = k <= Anchors.Board.Rows
	local odd = k % 2 == 1
	local n = if odd then 11 else 10
	local y = Anchors.rowY(math.min(k, Anchors.Board.Rows))
	for i = 1, 11 do
		local p = sockets:FindFirstChild("Socket_" .. i)
		if p and p:IsA("BasePart") then
			local on = visible and i <= n
			local x = if odd then -50 + (i - 1) * 10 else -45 + (i - 1) * 10
			p.CFrame = CFrame.new(x, if on then y else -40, Anchors.Board.Panel + 0.1) * CFrame.Angles(0, math.pi / 2, 0)
			p.Transparency = if on then 0.55 else 1
			local tag = p:FindFirstChild("Tag")
			if tag and tag:IsA("BillboardGui") then
				tag.Enabled = on
				local label = tag:FindFirstChild("Text")
				local price = Cfg.padPrice("row" .. k)
				if label and label:IsA("TextLabel") then
					label.Text = string.format(ROW_TAG, k, if price then Models.Mk.money(price) else "")
				end
			end
		end
	end
	sockets:SetAttribute("Row", if visible then k else 0)
end

function BoardWorld.setBins(board: Model, n: number, values: { number }, boost: number?)
	for _, name in { "Bins", "BinLabels" } do
		local old = board:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local bins = Models.Bins.build(n, values, boost, { anchored = true })
	bins.Parent = board
	local labels = Models.Bins.labels(n, values, boost, { anchored = true })
	labels.Parent = board
	board:SetAttribute("Bins", n)
	board:SetAttribute("BinBoost", boost or 1)
	-- the drifting x100 cup (contract §2.3 rev 2): its own model at Layout.cupX(server time)
	local old = board:FindFirstChild("Cup")
	if old then
		old:Destroy()
	end
	local cup = cupConfig()
	if cup and n >= cup.From then
		local m = Models.Bins.jackpot(cfg().Bins.Jackpot or 100, { anchored = true, width = cup.Opening + 1.6 })
		m.Name = "Cup"
		m:SetAttribute("Drift", true)
		m:SetAttribute("XMin", cup.XMin)
		m:SetAttribute("XMax", cup.XMax)
		m:SetAttribute("Speed", cup.Speed)
		m.Parent = board
		BoardWorld.stepCup(board, workspace:GetServerTimeNow())
	end
end

-- moves Board.Cup to Layout.cupX(t) (the World ticks it at 10 Hz; clients may smooth it from Drift/XMin/XMax/Speed)
function BoardWorld.stepCup(board: Model, t: number)
	local cup = board:FindFirstChild("Cup")
	local L = layoutMod()
	if cup and cup:IsA("Model") and L and type(L.cupX) == "function" then
		cup:PivotTo(CFrame.new(L.cupX(t), 0, 0))
	end
end

-- the Gold Portal exit (layout.PortalExit = { x, y } while portals are on): Board.PortalExit, outside Pegs
function BoardWorld.setPortalExit(board: Model, layout: any)
	local ex = if type(layout) == "table" then layout.PortalExit else nil
	local old = board:FindFirstChild("PortalExit")
	if old and type(ex) == "table" and old:GetAttribute("X") == ex.x and old:GetAttribute("Y") == ex.y then
		return
	end
	if old then
		old:Destroy()
	end
	if type(ex) == "table" and type(ex.x) == "number" and type(ex.y) == "number" then
		local holder = Instance.new("Model")
		local e = Models.Elements.buildPortalExit(holder, { id = 0, exit = { x = ex.x, y = ex.y } })
		e.Name = "PortalExit"
		e:SetAttribute("X", ex.x)
		e:SetAttribute("Y", ex.y)
		e:SetAttribute("Element", "PortalExit")
		for _, d in e:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		e.Anchored = true
		e.Parent = board
		holder:Destroy()
	end
end

return BoardWorld
