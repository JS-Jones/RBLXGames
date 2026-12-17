--!strict
--[[
	Elements (client, Rock Tycoon; forked from 002's Elements + Machine peg/bin code): the cliff board's live feedback.
	Adopts the world-builder's board (contract §7): Board.Pegs.Peg_<id> (attributes PegId, Row, Element; element looks
	are children) and Board.Bins.Bin_<i> / Board.BinLabels.Value_<i>.

	Elements.Start()
	Elements.pegPos(id): Vector3?          the peg's front face (pop-ups / sparks)
	Elements.flashPeg(id, color?): Vector3?  002's peg flash (white Neon, 0.08 s hold, 0.25 s fade)
	Elements.hit(ev, kind, own)            element hit effects (Bumper pop, Gold coin burst, Spinner boost, Bounce squash,
	                                       Comet "x1.5", Portal "WARP!", Vortex spin-up); the plink is Drop's
	Elements.binPos(i): Vector3            Elements.binText(i): string   ("x4", the label on the slab)
	Elements.binCount(): number            workspace.Bins (3 at the start)
	Elements.flashBin(i, color?)           the slab flashes and its label pops
	Spinners (Element "Spinner") turn 180 deg/s, Vortex arms 270 deg/s (30 Hz, one BulkMoveTo).
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local TE = Theme.Elements or {}

local Elements = {}

local pegs: { [number]: BasePart } = {}
local pegBase: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
local pegTweens: { [BasePart]: Tween } = {}
type Spin = { part: BasePart, base: CFrame, rate: number, angle: number, boostUntil: number }
local spins: { Spin } = {}
local spinOf: { [number]: Spin } = {}

local function indexPeg(p: Instance)
	if not p:IsA("BasePart") then
		return
	end
	local id = p:GetAttribute("PegId")
	if type(id) ~= "number" then
		id = tonumber(string.match(p.Name, "^Peg_(%d+)$"))
	end
	if type(id) ~= "number" then
		return
	end
	pegs[id] = p
	pegBase[p] = nil
	local el = p:GetAttribute("Element")
	local old = spinOf[id]
	if old then
		local i = table.find(spins, old)
		if i then
			table.remove(spins, i)
		end
		spinOf[id] = nil
	end
	if el == "Spinner" or el == "Vortex" then
		local rate = if el == "Spinner" then ((TE.Spinner and TE.Spinner.DegPerSec) or 180) else ((TE.Vortex and TE.Vortex.DegPerSec) or 270)
		local s: Spin = { part = p, base = p.CFrame, rate = math.rad(rate), angle = 0, boostUntil = 0 }
		table.insert(spins, s)
		spinOf[id] = s
	end
end

local function pegsFolder(): Instance?
	return Ctx.find("Board.Pegs")
end

function Elements.pegPos(id: number): Vector3?
	local p = pegs[id]
	if p then
		return Vector3.new(p.Position.X, p.Position.Y, Ctx.FrontZ)
	end
	return nil
end

function Elements.flashPeg(id: number, color: Color3?): Vector3?
	local p = pegs[id]
	if not p or p.Transparency >= 1 then
		return Elements.pegPos(id)
	end
	local base = pegBase[p]
	if not base then
		base = { color = p.Color, material = p.Material }
		pegBase[p] = base
	end
	local old = pegTweens[p]
	if old then
		old:Cancel()
	end
	local f = Theme.Fall.PegFlash
	p.Color = color or f.Color
	p.Material = Enum.Material.Neon
	local tw = TweenService:Create(p, TweenInfo.new(f.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, f.Hold), { Color = base.color })
	pegTweens[p] = tw
	tw.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			p.Material = base.material
			pegTweens[p] = nil
		end
	end)
	tw:Play()
	return Elements.pegPos(id)
end

-- Bins ----------------------------------------------------------------------------------------------------------------
function Elements.binCount(): number
	local n = workspace:GetAttribute("Bins")
	return if type(n) == "number" and n >= 1 then n else 3
end

local function binPart(i: number): BasePart?
	local p = Ctx.find("Board.Bins.Bin_" .. i)
	return if p and p:IsA("BasePart") then p else nil
end

local function binLabel(i: number): TextLabel?
	local m = Ctx.find("Board.BinLabels.Value_" .. i)
	if not m then
		return nil
	end
	if m:IsA("TextLabel") then
		return m
	end
	local l = m:FindFirstChildWhichIsA("TextLabel", true)
	return l
end

function Elements.binPos(i: number): Vector3
	local p = binPart(i)
	if p then
		return Vector3.new(p.Position.X, 4, Ctx.FrontZ)
	end
	local n = Elements.binCount()
	local w = 120 / n
	return Vector3.new(-60 + (i - 0.5) * w, 4, Ctx.FrontZ)
end

function Elements.binValue(i: number): number?
	local s = Ctx.state
	local d = type(s) == "table" and s.derived
	local vals = type(d) == "table" and d.binValues
	if type(vals) == "table" and type(vals[i]) == "number" then
		local boost = tonumber(workspace:GetAttribute("BinBoost")) or tonumber(d.binBoost) or 1
		return vals[i] * boost
	end
	local F = Ctx.Formula
	if F and type(F.binValues) == "function" then
		local ok, list = pcall(F.binValues, Elements.binCount())
		if ok and type(list) == "table" and type(list[i]) == "number" then
			return list[i] * (tonumber(workspace:GetAttribute("BinBoost")) or 1)
		end
	end
	return nil
end

function Elements.binText(i: number): string
	local v = Elements.binValue(i)
	if v then
		return FallMath.fill(Content.Fall.Bin, FallMath.mult(v))
	end
	local l = binLabel(i)
	return if l then l.Text else ""
end

function Elements.flashBin(i: number, color: Color3?)
	local n = Elements.binCount()
	local c = color or Theme.BinColor(i, n)
	local p = binPart(i)
	if p and not p:GetAttribute("RTFlash") then
		p:SetAttribute("RTFlash", true)
		local base, mat = p.Color, p.Material
		p.Color = Theme.BinLook.FlashColor or C.Gold
		p.Material = Enum.Material.Neon
		task.delay(Theme.BinLook.FlashTime or 0.4, function()
			p.Color = base
			p.Material = mat
			p:SetAttribute("RTFlash", nil)
		end)
	end
	local l = binLabel(i)
	if l then
		local sc = l:FindFirstChildOfClass("UIScale")
		if not sc then
			sc = Instance.new("UIScale")
			sc.Parent = l
		end
		local s = sc :: UIScale
		s.Scale = Theme.BinLook.Pop or 1.4
		TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	-- a short light column of the bin's colour
	local pos = Elements.binPos(i)
	local w = math.max(4, 120 / n - 1)
	local col = Instance.new("Part")
	col.Name = "BinBeam"
	col.Anchored = true
	col.CanCollide = false
	col.CanQuery = false
	col.CanTouch = false
	col.CastShadow = false
	col.Material = Enum.Material.Neon
	col.Color = c
	col.Transparency = 0.45
	col.Size = Vector3.new(w, 10, 1)
	col.CFrame = CFrame.new(pos.X, 8, Ctx.BoardZ - 2)
	col.Parent = workspace
	TweenService:Create(col, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Size = Vector3.new(w * 0.6, 26, 1), CFrame = CFrame.new(pos.X, 16, Ctx.BoardZ - 2), Transparency = 1 }):Play()
	Debris:AddItem(col, 0.5)
end

-- Element hits --------------------------------------------------------------------------------------------------------
local function mk(size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = workspace
	return p
end

local function flashAll(p: BasePart, color: Color3, seconds: number)
	local list: { BasePart } = { p }
	for _, d in p:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	for _, q in list do
		if q:GetAttribute("RTFlash") or q.Transparency >= 1 then
			continue
		end
		q:SetAttribute("RTFlash", true)
		local base, mat = q.Color, q.Material
		q.Color = color
		q.Material = Enum.Material.Neon
		task.delay(seconds, function()
			q.Color = base
			q.Material = mat
			q:SetAttribute("RTFlash", nil)
		end)
	end
end

local function pop(part: BasePart, scale: number, seconds: number)
	if part:GetAttribute("RTPop") then
		return
	end
	part:SetAttribute("RTPop", true)
	local size = part.Size
	part.Size = size * scale
	local tw = TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Size = size })
	tw.Completed:Once(function()
		part:SetAttribute("RTPop", nil)
	end)
	tw:Play()
end

local function puff(pos: Vector3, color: Color3, size: number)
	local p = mk(Vector3.one * size, CFrame.new(pos), color)
	p.Shape = Enum.PartType.Ball
	p.Transparency = 0.1
	TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = Vector3.one * size * 2.4, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.35)
end

local function popText(pos: Vector3, text: string, color: Color3)
	pcall(Feedback.float, pos + Vector3.new(0, 2, 2), text, color)
end

function Elements.hit(ev: any, kind: number, own: boolean)
	local p = pegs[ev.id]
	local pos = Elements.pegPos(ev.id) or Vector3.new(ev.x, ev.y, Ctx.FrontZ)
	local ptsText = "+" .. tostring(FallMath.pts(kind))
	if kind == 13 then -- Bumper
		if p then
			flashAll(p, C.Flash, 0.08)
			pop(p, (TE.Bumper and TE.Bumper.Pop) or 1.15, 0.12)
		end
		if own then
			Audio.play("Whump", 1.3, 0.35)
			popText(pos, ptsText, (TE.Bumper and TE.Bumper.Body) or C.BinRed)
		end
	elseif kind == 14 then -- Spinner
		if p then
			flashAll(p, C.Gold, 0.1)
		end
		local s = spinOf[ev.id]
		if s then
			s.boostUntil = os.clock() + 0.4
		end
		if own then
			Audio.play("Click", 1.4, 0.3)
		end
	elseif kind == 15 then -- Bounce Pad
		if p then
			flashAll(p, C.Flash, 0.12)
			pop(p, 0.8, 0.15)
		end
		if own then
			Audio.play("Whump", 1.6, 0.3)
		end
	elseif kind == 21 then -- Gold Peg
		if p then
			flashAll(p, C.Flash, 0.08)
		end
		if own then
			for i = 1, 4 do
				local a = i * math.pi / 2 + math.random()
				local coin = mk(Vector3.new(0.5, 0.5, 0.15), CFrame.new(pos), C.Gold)
				TweenService:Create(coin, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2.5, math.sin(a) * 2.5 + 1.5, 0)) * CFrame.Angles(0, 0, a), Transparency = 1 }):Play()
				Debris:AddItem(coin, 0.45)
			end
			Audio.play("Bell", 1.2, 0.35)
			popText(pos, ptsText, C.Gold)
		end
	elseif kind == 18 then -- Comet Peg
		local tail = (TE.CometPeg and TE.CometPeg.Tail) or C.Gate
		if p then
			flashAll(p, tail, 0.12)
		end
		if own then
			popText(pos, Content.Fall.Comet, tail)
			Audio.play("Shimmer", 1.2, 0.4)
		end
	elseif kind == 16 then -- Splitter
		if p then
			flashAll(p, C.Flash, 0.1)
		end
		if own then
			puff(pos + Vector3.new(-1, 0, 0), C.Flash, 1.2)
			puff(pos + Vector3.new(1, 0, 0), C.Flash, 1.2)
			Audio.play("Sparkle", 1.3, 0.4)
			popText(pos, Content.Fall.Split, (TE.Splitter and TE.Splitter.Body) or C.Gate)
		end
	elseif kind == 17 then -- Portal (ev = the exit)
		local exitPos = Vector3.new(ev.x, ev.y, Ctx.FrontZ)
		puff(exitPos, (TE.Portal and TE.Portal.Exit) or C.Gate, 2)
		if own then
			Audio.play("Whoosh", 1.4, 0.4)
			popText(exitPos, Content.Fall.Warp, (TE.Portal and TE.Portal.Entry) or C.Ember)
		end
	elseif kind == 19 then -- Vortex in
		local s = spinOf[ev.id]
		if s then
			s.boostUntil = os.clock() + Ctx.cfg("Elements.Vortex.Hold", 0.8)
		end
		if own then
			Audio.play("Riser", 1.6, 0.35)
			popText(pos, ptsText, (TE.Vortex and TE.Vortex.Arms) or C.Gate)
		end
	end
end

-- Spin loop (30 Hz) ---------------------------------------------------------------------------------------------------
local acc = 0
local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}
local function step(dt: number)
	acc += dt
	if acc < 1 / 30 or #spins == 0 then
		return
	end
	local d = acc
	acc = 0
	table.clear(moveParts)
	table.clear(moveCFs)
	local now = os.clock()
	for _, s in spins do
		if not s.part.Parent or s.part.Transparency >= 1 then
			continue
		end
		local k = if now < s.boostUntil then 3 else 1
		s.angle = (s.angle + s.rate * k * d) % (math.pi * 2)
		table.insert(moveParts, s.part)
		table.insert(moveCFs, s.base * CFrame.Angles(0, 0, s.angle))
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function watch(folder: Instance)
	for _, c in folder:GetChildren() do
		indexPeg(c)
		c:GetAttributeChangedSignal("Element"):Connect(function()
			indexPeg(c)
		end)
	end
	folder.ChildAdded:Connect(function(c)
		indexPeg(c)
		c:GetAttributeChangedSignal("Element"):Connect(function()
			indexPeg(c)
		end)
	end)
end

function Elements.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local board = world and world:WaitForChild("Board", 60)
		local folder = board and board:WaitForChild("Pegs", 60)
		if folder then
			watch(folder)
		end
	end)
	-- a new board (rows / types) may move element looks: re-index on BoardChanged
	Ctx.on("GE:BoardChanged", function()
		local f = pegsFolder()
		if f then
			for _, c in f:GetChildren() do
				indexPeg(c)
			end
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return Elements
