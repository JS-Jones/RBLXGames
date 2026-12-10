--!strict
--[[
	Elements (client): the 8 board elements (GDD rev 8 §8; style.md "Board elements"; contract §1.1, Wire rev 5).
	- Looks: the world-builder's elements (Models/Elements: Machine.Pegs.Peg_<id> with attribute Element, decorations
	  as children; PortalExit_<id> with PortalOf) are ADOPTED and animated. Any element slot the world still shows as a
	  plain peg (or nothing) gets a client stand-in in its style colours, and that plain peg (also cleared Vortex slots)
	  is hidden on this client, so the board always shows what the sim plays.
	- Motion: Spinner bars turn 180°/s, Vortex arms 270°/s, Portal discs swirl (one BulkMoveTo, 30 Hz).
	- Hits (Balls signals): Bumper pop + Neon flash; Spinner tips flash; Bounce Pad squash; Gold Peg coin burst "+5";
	  Splitter two white puffs "SPLIT!"; Portal a white flash at the entry AND the exit "WARP!"; Comet Peg "x1.5"; Vortex
	  spins up for the 0.8 s hold "+10" (the spiral itself is drawn by Fall/Balls). Your own balls get the full effect
	  and sound; others' get the flash only (a busy server stays readable and cheap).

	Elements.Start()     Elements.pts(slotId): number   (the slot's points, for the tally)
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Balls = require(script.Parent.Fall.Balls)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local TE = Theme.Elements or {}
local Layout = Ctx.Layout

local Elements = {}

type Spin = { parts: { BasePart }, offs: { CFrame }, center: CFrame, rate: number, angle: number, boostUntil: number }
type Rec = { slot: any, el: string, body: BasePart?, flash: { BasePart }, model: Instance?, spin: Spin? }

local recs: { [number]: Rec } = {}
local exits: { [number]: BasePart } = {} -- portal entry slot id -> the exit ring's disc
local spins: { Spin } = {}
local folder: Folder? = nil
local Z = Ctx.BoardZ
local FRONT = 3 -- the board elements are 6 deep, centred on the board plane

local function mk(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

-- a cylinder whose axis points out of the board (toward the camera)
local function disc(name: string, d: number, depth: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
	return mk(name, Vector3.new(depth, d, d), CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0), color, material, Enum.PartType.Cylinder)
end

local function ringOf(name: string, x: number, y: number, radius: number, color: Color3, n: number): { BasePart }
	local out = {}
	for i = 1, n do
		local a0 = (i - 1) / n * math.pi * 2
		local a1 = i / n * math.pi * 2
		local p0 = Vector3.new(math.cos(a0) * radius, math.sin(a0) * radius, 0)
		local p1 = Vector3.new(math.cos(a1) * radius, math.sin(a1) * radius, 0)
		local mid = (p0 + p1) / 2
		local seg = mk(name, Vector3.new((p1 - p0).Magnitude + 0.3, 0.4, 1), CFrame.new(x + mid.X, y + mid.Y, Z + FRONT - 0.2) * CFrame.Angles(0, 0, math.atan2(p1.Y - p0.Y, p1.X - p0.X)), color, Enum.Material.Neon)
		table.insert(out, seg)
	end
	return out
end

local function addSpin(parts: { BasePart }, cx: number, cy: number, rate: number)
	local center = CFrame.new(cx, cy, Z)
	local offs = {}
	for i, p in parts do
		offs[i] = center:ToObjectSpace(p.CFrame)
	end
	local s: Spin = { parts = parts, offs = offs, center = center, rate = rate, angle = 0, boostUntil = 0 }
	table.insert(spins, s)
	return s
end

-- Builders (style.md "Board elements"; visual size follows the collider radius so balls never look like they sink in)
local function build(slot: any): Rec
	local el: string = slot.el
	local x, y = slot.x, slot.y
	local r = slot.r or 0.8
	local rec: Rec = { slot = slot, el = el, body = nil, flash = {}, model = nil, spin = nil }
	if el == "Bumper" then
		local B = TE.Bumper or {}
		local body = disc("Bumper", r * 2, 6, x, y, Z, B.Body or C.Pink)
		local ring = disc("BumperRing", r * 2 + 0.8, 0.8, x, y, Z + FRONT, B.Ring or C.Flash, Enum.Material.Neon)
		disc("BumperCap", 1.2, 0.4, x, y, Z + FRONT + 0.5, B.Ring or C.Flash)
		rec.body = body
		rec.flash = { body, ring }
	elseif el == "Spinner" then
		local S = TE.Spinner or {}
		local half = (Ctx.Config.Elements and Ctx.Config.Elements.Spinner and Ctx.Config.Elements.Spinner.Half) or 2
		local bar = mk("SpinnerBar", Vector3.new(half * 2 + r * 2, 0.8, 1), CFrame.new(x, y, Z + FRONT - 0.5), S.Bar or C.Gold)
		local t1 = mk("SpinnerTip", Vector3.new(0.7, 0.9, 1.1), CFrame.new(x - half - r + 0.3, y, Z + FRONT - 0.45), S.Tips or C.Flash, Enum.Material.Neon)
		local t2 = mk("SpinnerTip", Vector3.new(0.7, 0.9, 1.1), CFrame.new(x + half + r - 0.3, y, Z + FRONT - 0.45), S.Tips or C.Flash, Enum.Material.Neon)
		mk("SpinnerPin", Vector3.one * 1.4, CFrame.new(x, y, Z + FRONT - 0.2), S.Pin or C.Backboard, nil, Enum.PartType.Ball)
		-- the static collider, drawn as a slim dark rod behind the pinwheel
		mk("SpinnerRod", Vector3.new(half * 2, r * 2, 5), CFrame.new(x, y, Z), S.Pin or C.Backboard)
		rec.body = bar
		rec.flash = { t1, t2 }
		rec.spin = addSpin({ bar, t1, t2 }, x, y, math.rad(S.DegPerSec or 180) * (slot.dir or 1))
	elseif el == "BouncePad" then
		local P = TE.BouncePad or {}
		local a = Vector3.new(slot.ax or x - 1.5, slot.ay or y, Z)
		local b = Vector3.new(slot.bx or x + 1.5, slot.by or y, Z)
		local d = b - a
		local cf = CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
		local body = mk("BouncePad", Vector3.new(d.Magnitude + r * 2, r * 2, 6), cf, P.Body or C.Mint)
		local strip = mk("PadStrip", Vector3.new(d.Magnitude + r * 2, 0.25, 6.05), cf * CFrame.new(0, r + 0.1, 0), P.Strip or C.Flash, Enum.Material.Neon)
		for _, sx in { -0.35, 0.35 } do
			mk("PadSpring", Vector3.new(1.2, 0.3, 0.3), cf * CFrame.new(sx * d.Magnitude, -r - 0.5, FRONT - 0.5) * CFrame.Angles(0, 0, math.pi / 2), P.Spring or C.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		rec.body = body
		rec.flash = { strip }
	elseif el == "GoldPeg" then
		local G = TE.GoldPeg or {}
		local body = disc("GoldPeg", r * 2, 6, x, y, Z, G.Body or C.Gold, Enum.Material.Neon)
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = G.Body or C.Gold
		sp.Parent = body
		rec.body = body
		rec.flash = { body }
	elseif el == "Splitter" then
		local S = TE.Splitter or {}
		local side = r * 2 / math.sqrt(2)
		local body = mk("Splitter", Vector3.new(side, side, 6), CFrame.new(x, y, Z) * CFrame.Angles(0, 0, math.pi / 4), S.Body or C.Peg, Enum.Material.Neon)
		local g = S.Glyph or C.Flash
		mk("SplitterGlyph", Vector3.new(0.18, r * 0.9, 0.2), CFrame.new(x, y - r * 0.25, Z + FRONT + 0.05), g, Enum.Material.Neon)
		mk("SplitterGlyph", Vector3.new(0.18, r * 0.8, 0.2), CFrame.new(x - r * 0.2, y + r * 0.3, Z + FRONT + 0.05) * CFrame.Angles(0, 0, 0.6), g, Enum.Material.Neon)
		mk("SplitterGlyph", Vector3.new(0.18, r * 0.8, 0.2), CFrame.new(x + r * 0.2, y + r * 0.3, Z + FRONT + 0.05) * CFrame.Angles(0, 0, -0.6), g, Enum.Material.Neon)
		rec.body = body
		rec.flash = { body }
	elseif el == "Portal" then
		local P = TE.Portal or {}
		local d1 = disc("PortalDisc", r * 2, 0.4, x, y, Z + FRONT - 0.6, P.Disc or C.Backboard)
		local ring = ringOf("PortalRing", x, y, r, P.Entry or C.Stairs, 8)
		rec.body = d1
		rec.flash = ring
		local swirl = { d1 }
		for _, p in ring do
			table.insert(swirl, p)
		end
		rec.spin = addSpin(swirl, x, y, math.rad(200))
		local ex = slot.exit
		if type(ex) == "table" then
			local d2 = disc("PortalExitDisc", r * 2, 0.4, ex.x, ex.y, Z + FRONT - 0.6, P.Disc or C.Backboard)
			local ring2 = ringOf("PortalExitRing", ex.x, ex.y, r, P.Exit or C.Peg, 8)
			local swirl2 = { d2 }
			for _, p in ring2 do
				table.insert(swirl2, p)
			end
			addSpin(swirl2, ex.x, ex.y, math.rad(-200))
			exits[slot.id] = d2
		end
	elseif el == "CometPeg" then
		local Cm = TE.CometPeg or {}
		local col = Cm.Body or C.Flash
		local a = mk("CometArm", Vector3.new(r * 2.6, 0.6, 6), CFrame.new(x, y, Z) * CFrame.Angles(0, 0, math.pi / 4), col, Enum.Material.Neon)
		local b = mk("CometArm", Vector3.new(r * 2.6, 0.6, 6), CFrame.new(x, y, Z) * CFrame.Angles(0, 0, -math.pi / 4), col, Enum.Material.Neon)
		local core = mk("CometCore", Vector3.one * (r * 1.6), CFrame.new(x, y, Z + FRONT - 0.6), col, Enum.Material.Neon, Enum.PartType.Ball)
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(Cm.Tail or C.Peg)
		e.Rate = 6
		e.Lifetime = NumberRange.new(0.8)
		e.Speed = NumberRange.new(2)
		e.EmissionDirection = Enum.NormalId.Top
		e.Size = NumberSequence.new(0.5, 0)
		e.LightEmission = 1
		e.Parent = core
		rec.body = core
		rec.flash = { a, b, core }
	elseif el == "Vortex" then
		local V = TE.Vortex or {}
		local d = disc("VortexDisc", r * 2 + 2, 0.6, x, y, Z + FRONT - 0.8, V.Disc or C.Violet)
		local arms = {}
		for i = 0, 2 do
			local a = i * math.pi * 2 / 3
			local arm = mk("VortexArm", Vector3.new(r * 1.3, 0.45, 0.4), CFrame.new(x, y, Z + FRONT - 0.3) * CFrame.Angles(0, 0, a) * CFrame.new(r * 0.65, 0, 0) * CFrame.Angles(0, 0, 0.5), V.Arms or C.Violet, Enum.Material.Neon)
			table.insert(arms, arm)
		end
		local core = mk("VortexCore", Vector3.one * 1.2, CFrame.new(x, y, Z + FRONT - 0.1), V.Core or C.Flash, Enum.Material.Neon, Enum.PartType.Ball)
		rec.body = d
		rec.flash = { core }
		rec.spin = addSpin(arms, x, y, math.rad(V.DegPerSec or 270))
	end
	return rec
end

function Elements.pts(id: number): number
	local rec = recs[id]
	if rec and type(rec.slot.pts) == "number" then
		return rec.slot.pts
	end
	local byId = Layout.PegById
	local s = type(byId) == "table" and byId[id]
	return if type(s) == "table" and type(s.pts) == "number" then s.pts else 1
end

-- Hit effects -----------------------------------------------------------------------------------------------------------
local function flashParts(list: { BasePart }, color: Color3?, seconds: number)
	for _, p in list do
		if p:GetAttribute("Flashing") then
			continue
		end
		p:SetAttribute("Flashing", true)
		local base, mat = p.Color, p.Material
		p.Color = color or C.Flash
		p.Material = Enum.Material.Neon
		task.delay(seconds, function()
			p.Color = base
			p.Material = mat
			p:SetAttribute("Flashing", nil)
		end)
	end
end

local function pop(part: BasePart?, scale: number, seconds: number)
	if not part or part:GetAttribute("Popping") then
		return
	end
	part:SetAttribute("Popping", true)
	local size = part.Size
	part.Size = Vector3.new(size.X, size.Y * scale, size.Z * scale)
	if not (part:IsA("Part") and (part :: Part).Shape == Enum.PartType.Cylinder) then
		part.Size = Vector3.new(size.X * scale, size.Y * scale, size.Z)
	end
	local tw = TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Back), { Size = size })
	tw.Completed:Once(function()
		part:SetAttribute("Popping", nil)
	end)
	tw:Play()
end

local function puff(pos: Vector3, color: Color3, size: number)
	local p = mk("Puff", Vector3.one * size, CFrame.new(pos), color, Enum.Material.Neon, Enum.PartType.Ball)
	p.Transparency = 0.1
	TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = Vector3.one * size * 2.4, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.35)
end

local function popText(pos: Vector3, text: string, color: Color3)
	pcall(Feedback.float, pos + Vector3.new(0, 2, 4), text, color)
end

local function ptsText(id: number): string
	return string.format(Content.Elements.Pop, tostring(Elements.pts(id)))
end

local function onElement(_b: any, ev: any, own: boolean, kind: number)
	local rec = recs[ev.id]
	if not rec then
		return
	end
	local pos = Vector3.new(rec.slot.x, rec.slot.y, Z + FRONT + 1)
	if kind == 13 then -- Bumper
		flashParts(rec.flash, C.Flash, 0.08)
		if own then
			pop(rec.body, (TE.Bumper and TE.Bumper.Pop) or 1.15, 0.1)
			Audio.play("Whump", 1.3, 0.35)
			popText(pos, ptsText(ev.id), C.Flash)
		end
	elseif kind == 14 then -- Spinner
		flashParts(rec.flash, C.Gold, 0.1)
		if rec.spin then
			rec.spin.boostUntil = os.clock() + 0.4
		end
		if own then
			Audio.play("Click", 1.4, 0.3)
		end
	elseif kind == 15 then -- Bounce Pad
		flashParts(rec.flash, C.Flash, 0.12)
		if own then
			local body = rec.body
			if body and not body:GetAttribute("Popping") then
				body:SetAttribute("Popping", true)
				local size = body.Size
				body.Size = Vector3.new(size.X, size.Y * ((TE.BouncePad and TE.BouncePad.Squash) or 0.7), size.Z)
				local tw = TweenService:Create(body, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Size = size })
				tw.Completed:Once(function()
					body:SetAttribute("Popping", nil)
				end)
				tw:Play()
			end
			Audio.play("JumpPad", 1.2, 0.35)
		end
	elseif kind == 21 then -- Gold Peg
		flashParts(rec.flash, C.Flash, 0.08)
		if own then
			for i = 1, 4 do
				local a = i * math.pi / 2 + math.random()
				local coin = mk("Coin", Vector3.new(0.5, 0.5, 0.15), CFrame.new(pos), C.Gold, Enum.Material.Neon)
				TweenService:Create(coin, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2.5, math.sin(a) * 2.5 + 1.5, 0)) * CFrame.Angles(0, 0, a), Transparency = 1 }):Play()
				Debris:AddItem(coin, 0.45)
			end
			Audio.play("Bell", 1.2, 0.35)
			popText(pos, ptsText(ev.id), C.Gold)
		end
	elseif kind == 18 then -- Comet Peg
		flashParts(rec.flash, (TE.CometPeg and TE.CometPeg.Tail) or C.Peg, 0.12)
		if own then
			local mult = (Ctx.Config.Elements and Ctx.Config.Elements.CometPeg and Ctx.Config.Elements.CometPeg.Mult) or 1.5
			popText(pos, string.format(Content.Hud.Weight, tostring(mult)), (TE.CometPeg and TE.CometPeg.Tail) or C.Peg)
			Audio.play("Shimmer", 1.2, 0.4)
		end
	end
end

local function onSplit(_b: any, ev: any, own: boolean)
	local rec = recs[ev.id]
	local pos = if rec then Vector3.new(rec.slot.x, rec.slot.y, Z + FRONT + 1) else Vector3.new(ev.x, ev.y, Z + FRONT + 1)
	if rec then
		flashParts(rec.flash, C.Flash, 0.1)
	end
	if own then
		puff(pos + Vector3.new(-1, 0, 0), C.Flash, 1.2)
		puff(pos + Vector3.new(1, 0, 0), C.Flash, 1.2)
		Audio.play("Sparkle", 1.3, 0.4)
		popText(pos, Content.Elements.Split, (TE.Splitter and TE.Splitter.Body) or C.Peg)
	end
end

local function onPortal(_b: any, ev: any, own: boolean, fromX: number, fromY: number)
	-- a white flash at both ends
	puff(Vector3.new(fromX, fromY, Z + FRONT + 0.5), C.Flash, 1.6)
	puff(Vector3.new(ev.x, ev.y, Z + FRONT + 0.5), C.Flash, 1.6)
	if own then
		Audio.play("Whoosh", 1.4, 0.4)
		popText(Vector3.new(ev.x, ev.y, Z + FRONT + 1), Content.Elements.Warp, (TE.Portal and TE.Portal.Exit) or C.Peg)
	end
end

local function onVortexIn(_b: any, ev: any, own: boolean)
	local rec = recs[ev.id]
	if not rec then
		-- the VortexIn id may be the vortex slot or 0: find the vortex
		for _, r in recs do
			if r.el == "Vortex" then
				rec = r
				break
			end
		end
	end
	if rec and rec.spin then
		rec.spin.boostUntil = os.clock() + Ctx.cfg("Elements.Vortex.Hold", 0.8)
	end
	if rec then
		flashParts(rec.flash, C.Violet, 0.8)
	end
	if own and rec then
		Audio.play("Whoosh", 0.7, 0.5)
		popText(Vector3.new(rec.slot.x, rec.slot.y, Z + FRONT + 1), string.format(Content.Elements.Pop, tostring(Elements.pts(rec.slot.id))), C.Violet)
	end
end

-- Spinning ----------------------------------------------------------------------------------------------------------------
local spinParts: { BasePart } = {}
local spinCFs: { CFrame } = {}
local spinAcc = 0

local function step(dt: number)
	spinAcc += dt
	if spinAcc < 1 / 30 then
		return
	end
	local d = spinAcc
	spinAcc = 0
	local now = os.clock()
	local i = 0
	for _, s in spins do
		local rate = if now < s.boostUntil then s.rate * 2.5 else s.rate
		s.angle = (s.angle + rate * d) % (math.pi * 2)
		local rot = s.center * CFrame.Angles(0, 0, s.angle)
		for j, p in s.parts do
			i += 1
			spinParts[i] = p
			spinCFs[i] = rot * s.offs[j]
		end
	end
	if i > 0 then
		workspace:BulkMoveTo(spinParts, spinCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Hide the world's plain pegs where an element (or nothing) sits.
local function hidePegs(pegsModel: Instance)
	local byId = Layout.PegById
	if type(byId) ~= "table" then
		return
	end
	for _, ch in pegsModel:GetChildren() do
		if ch:IsA("BasePart") and ch:GetAttribute("Element") == nil then
			local id = ch:GetAttribute("PegId")
			local slot = type(id) == "number" and byId[id]
			if type(slot) == "table" and ((slot.el ~= nil and slot.el ~= "Peg") or slot.gone) then
				ch.Transparency = 1
			end
		end
	end
end

function Elements.Start()
	local f = Instance.new("Folder")
	f.Name = "MBDElements"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local machine = world and world:WaitForChild("Machine", 30)
		local pegsModel = machine and machine:WaitForChild("Pegs", 20)
		local adopted: { [number]: Instance } = {}
		for _, holder in { pegsModel, machine and machine:FindFirstChild("Elements") } do
			if not holder then
				continue
			end
			for _, ch in holder:GetChildren() do
				local id = ch:GetAttribute("PegId")
				local el = ch:GetAttribute("Element")
				if type(id) == "number" and type(el) == "string" and el ~= "Peg" then
					adopted[id] = ch
				end
				-- portal exits swirl too
				local of = ch:GetAttribute("PortalOf")
				if ch:IsA("BasePart") and type(of) == "number" then
					local parts = { ch :: BasePart }
					for _, d in ch:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(parts, d)
						end
					end
					addSpin(parts, ch.Position.X, ch.Position.Y, math.rad(-(tonumber(ch:GetAttribute("Spin")) or 120)))
					exits[of] = ch
				end
			end
		end
		for el, list in (Layout.Elements or {}) :: { [string]: { any } } do
			for _, slot in list do
				if slot.gone then
					continue
				end
				local m = adopted[slot.id]
				if m then
					local parts: { BasePart } = {}
					if m:IsA("BasePart") then
						table.insert(parts, m)
					end
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(parts, d)
						end
					end
					local rec: Rec = { slot = slot, el = el, body = parts[1], flash = parts, model = m, spin = nil }
					local spin = tonumber(m:GetAttribute("Spin"))
					if spin or el == "Spinner" or el == "Vortex" or el == "Portal" then
						local deg = spin or (if el == "Vortex" then 270 elseif el == "Portal" then 120 else 180)
						rec.spin = addSpin(parts, slot.x, slot.y, math.rad(deg) * (if el == "Spinner" then (slot.dir or 1) else 1))
					end
					recs[slot.id] = rec
				else
					recs[slot.id] = build(slot)
				end
			end
		end
		if pegsModel then
			hidePegs(pegsModel)
		end
	end)
	Balls.on("Element", onElement)
	Balls.on("Splitter", onSplit)
	Balls.on("Portal", onPortal)
	Balls.on("VortexIn", onVortexIn)
	RunService.Heartbeat:Connect(step)
end

return Elements
