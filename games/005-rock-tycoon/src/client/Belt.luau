--!strict
--[[
	Belt (client, Rock Tycoon): the furnace -> conveyor -> gates part of the factory, drawn from pure belt time
	(contract §2.4; no physics, nothing replicated per ball).
	- Balls: GameEvent BeltAdd { id, kind, tau, v } adds a pooled ball (the kind's Theme.Balls look; a fresh ball glows
	  ember-warm for Theme.Ball.Smelted.Glow s); its position every frame is Motion.beltPos(min(L, speed x (tau - tauE)))
	  with tau = Motion.beltTau(workspace attributes, now), so a stopped belt freezes every ball in place.
	  BeltTake { ids } removes them (they reached the platform). At most 150 drawn.
	- Gates: BeltGate { id, gate, v } flashes that gate (Factory.Gates.Gate_<i>) and the ball white, pops "x1.5" and
	  plays a rising tick (one semitone per gate).
	- Furnace: Smelted { kind, n } flashes the mouth (Theme.Factory.Furnace.SmeltFlash) with a puff and the Smelt sound.
	- BuiltAt: a factory model with a recent BuiltAt attribute gets a white pop when it appears (the server builds it).

	Belt.Start()
	Belt.count(): number          balls on the belt now (the guide's "more balls are coming" check)
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors

local Belt = {}

local MAX = 150
local SIZE = ((Theme.Ball and Theme.Ball.Diameter) or 5) * 0.6

type Item = { id: any, kind: string, tau: number, part: BasePart, born: number }
local items: { [any]: Item } = {}
local count = 0
local pool: { BasePart } = {}
local folder: Folder? = nil

local function makePart(): BasePart
	local p = Instance.new("Part")
	p.Name = "BeltBall"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * SIZE
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function take(): BasePart
	return table.remove(pool) or makePart()
end

local function release(it: Item)
	local p = it.part
	p.CFrame = CFrame.new(0, -500, 0)
	for _, d in p:GetChildren() do
		d:Destroy()
	end
	table.insert(pool, p)
end

local function style(it: Item)
	local look = Ctx.ballLook(it.kind)
	local p = it.part
	p.Color = Theme.Ball.Smelted and Theme.Ball.Smelted.Color or (look.Color or C.Marble)
	p.Material = Enum.Material.Neon
	p.Reflectance = look.Reflectance or 0
	local glow = (Theme.Ball.Smelted and Theme.Ball.Smelted.Glow) or 0.8
	task.delay(glow * 0.3, function()
		if items[it.id] == it then
			TweenService:Create(p, TweenInfo.new(glow * 0.7), { Color = look.Color or C.Marble }):Play()
			task.delay(glow * 0.7, function()
				if items[it.id] == it then
					p.Material = look.Material or Enum.Material.SmoothPlastic
				end
			end)
		end
	end)
	-- elemental balls (water drips, fire embers, lightning sparks, void glow) show it on the belt too
	if type(look.Emit) == "table" then
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(look.Emit.color or look.Color)
		e.Rate = math.max(2, (look.Emit.rate or 5) * 0.6)
		e.Lifetime = NumberRange.new(look.Emit.life or 0.4)
		e.Speed = NumberRange.new(0.5, 1.5)
		e.Acceleration = Vector3.new(0, look.Emit.rise or 0, 0)
		e.Size = NumberSequence.new(0.4, 0)
		e.LightEmission = 0.8
		e.Parent = p
	end
	if type(look.Light) == "table" then
		local l = Instance.new("PointLight")
		l.Color = look.Light.color or look.Color
		l.Range = math.min(6, look.Light.range or 5)
		l.Brightness = 0.8
		l.Parent = p
	end
end

local function tauNow(): number
	local M = Ctx.Motion
	if M and type(M.beltTau) == "function" then
		local ok, v = pcall(M.beltTau, workspace:GetAttributes(), Ctx.now())
		if ok and type(v) == "number" then
			return v
		end
	end
	local at = tonumber(workspace:GetAttribute("BeltTauAt")) or 0
	local since = tonumber(workspace:GetAttribute("BeltSince")) or Ctx.now()
	return at + (if workspace:GetAttribute("BeltRunning") == true then Ctx.now() - since else 0)
end

local function beltLength(): number
	local L = Ctx.lay("Belt.Length", nil)
	return if type(L) == "number" then L else 110
end

local function posAt(s: number): Vector3?
	local M = Ctx.Motion
	if M and type(M.beltPos) == "function" then
		local ok, v = pcall(M.beltPos, s)
		if ok and typeof(v) == "Vector3" then
			return v
		end
	end
	return nil
end

local ELEM_SOUND: { [string]: string } = { water = "ElemWater", fire = "ElemFire", lightning = "ElemSpark", void = "ElemVoid" }
local elemLast: { [string]: number } = {}

-- BeltHum: a Looped 3D Sound on the belt while it runs (volume 0.12)
local hum: Sound? = nil
local function humStep()
	local ids = Ctx.AudioIds
	local id = type(ids) == "table" and type(ids.Sfx) == "table" and ids.Sfx.BeltHum
	if type(id) ~= "number" or id <= 0 then
		return
	end
	local belt = Ctx.find("Factory.Belt")
	local part = belt and (if belt:IsA("BasePart") then belt else belt:FindFirstChildWhichIsA("BasePart", true))
	if not part then
		if hum then
			hum:Stop()
		end
		return
	end
	local s = hum
	if not s or s.Parent ~= part then
		if s then
			s:Destroy()
		end
		local ns = Instance.new("Sound")
		ns.Name = "RTBeltHum"
		ns.SoundId = "rbxassetid://" .. tostring(id)
		ns.Looped = true
		ns.Volume = 0.12
		ns.RollOffMode = Enum.RollOffMode.InverseTapered
		ns.RollOffMinDistance = 20
		ns.RollOffMaxDistance = 120
		ns.Parent = part
		hum = ns
		s = ns
	end
	local snd = s :: Sound
	local running = workspace:GetAttribute("BeltRunning") == true
	if running and not snd.IsPlaying then
		snd:Play()
	elseif not running and snd.IsPlaying then
		snd:Stop()
	end
end

local function add(p: any)
	if type(p) ~= "table" or p.id == nil or count >= MAX or items[p.id] then
		return
	end
	local it: Item = { id = p.id, kind = Ctx.ballKind(p.kind), tau = tonumber(p.tau) or tauNow(), part = take(), born = os.clock() }
	items[p.id] = it
	count += 1
	style(it)
	-- an elemental producer made this ball: its quiet cue (max 1 per 0.5 s per element)
	local cue = ELEM_SOUND[it.kind]
	if cue and os.clock() - (elemLast[cue] or 0) >= 0.5 then
		elemLast[cue] = os.clock()
		Audio.play(cue, 0.95 + math.random() * 0.1, 0.25)
	end
end

local function remove(id: any)
	local it = items[id]
	if it then
		items[id] = nil
		count -= 1
		release(it)
	end
end

local function gatePart(i: number): Instance?
	return Ctx.find("Factory.Gates.Gate_" .. i)
end

local function flash(inst: Instance?, color: Color3, seconds: number)
	if not inst then
		return
	end
	local list = if inst:IsA("BasePart") then { inst } else {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(list, d)
		end
	end
	for _, q in list do
		if q:GetAttribute("RTFlash") then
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

local function onGate(p: any)
	if type(p) ~= "table" then
		return
	end
	local gi = tonumber(p.gate) or 1
	local g = gatePart(gi)
	local color = Theme.Gates[gi] or C.Gate
	flash(g, Theme.GatePassFlash.Color, Theme.GatePassFlash.Time)
	local it = items[p.id]
	local pos = if it then it.part.Position else Ctx.posOf(g)
	if it then
		local q = it.part
		local base = q.Color
		q.Color = color
		TweenService:Create(q, TweenInfo.new(0.3), { Color = base }):Play()
		q.Size = Vector3.one * SIZE * 1.4
		TweenService:Create(q, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = Vector3.one * SIZE }):Play()
	end
	local mult = (Ctx.Config.Gates and Ctx.Config.Gates[gi]) or 1.5
	if type(mult) == "table" then
		mult = mult.mult or mult.Mult or 1.5
	end
	if pos then
		pcall(Feedback.float, pos + Vector3.new(0, 3, 0), FallMath.fill(Content.Mining.GatePass, FallMath.mult(tonumber(mult) or 1.5)), color)
	end
	Audio.play(if Audio.has("Gate") then "Gate" else "Chime", 2 ^ ((gi - 1) / 12), 0.35)
end

local function onSmelted(p: any)
	local mouth = Ctx.find("Factory.Furnace.Mouth")
	local F = Theme.Factory.Furnace
	flash(mouth, F.SmeltFlash, 0.25)
	local pos = Ctx.posOf(mouth)
	if pos then
		local puff = Instance.new("Part")
		puff.Shape = Enum.PartType.Ball
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.CanTouch = false
		puff.Material = Enum.Material.Neon
		puff.Color = F.Mouth
		puff.Transparency = 0.2
		puff.Size = Vector3.one * 2
		puff.CFrame = CFrame.new(pos)
		puff.Parent = workspace
		TweenService:Create(puff, TweenInfo.new(0.35), { Size = Vector3.one * 5, Transparency = 1 }):Play()
		Debris:AddItem(puff, 0.4)
	end
	Audio.play(if Audio.has("Smelt") then "Smelt" else "Glug", 0.9, 0.5)
	if type(p) == "table" and type(p.kind) == "string" and pos then
		pcall(Feedback.float, pos + Vector3.new(0, 4, 0), FallMath.fill(Content.Mining.Smelted, { tonumber(p.n) or 1, Ctx.ballName(p.kind) }), Theme.Factory.Furnace.SmeltFlash)
	end
end

local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}
local function step()
	if count == 0 then
		return
	end
	local tau = tauNow()
	local speed = Ctx.cfg("Belt.Speed", 8)
	local L = beltLength()
	table.clear(moveParts)
	table.clear(moveCFs)
	for _, it in items do
		local s = math.clamp(speed * (tau - it.tau), 0, L)
		local pos = posAt(s)
		if pos then
			table.insert(moveParts, it.part)
			table.insert(moveCFs, CFrame.new(pos + Vector3.new(0, SIZE * 0.5, 0)) * CFrame.Angles(0, 0, -s / (SIZE * 0.5)))
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Build-in pop for factory pieces the server just built (BuiltAt within 3 s)
local function watchBuilt()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if not world then
			return
		end
		world.DescendantAdded:Connect(function(d)
			if not d:IsA("Model") then
				return
			end
			task.defer(function()
				local at = d:GetAttribute("BuiltAt")
				if type(at) == "number" and Ctx.now() - at < 3 then
					Audio.play(if Audio.has("PadBuy") then "PadBuy" else "Unlock", 1, 0.6)
					local h = Instance.new("Highlight")
					h.FillColor = C.Flash
					h.FillTransparency = 0.3
					h.OutlineColor = C.Gold
					h.Adornee = d
					h.Parent = d
					TweenService:Create(h, TweenInfo.new(0.8), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
					Debris:AddItem(h, 0.9)
				end
			end)
		end)
	end)
end

function Belt.count(): number
	return count
end

function Belt.Start()
	local f = Instance.new("Folder")
	f.Name = "RTClientBelt"
	f.Parent = workspace
	folder = f
	Ctx.on("GE:BeltAdd", add)
	Ctx.on("GE:BeltGate", onGate)
	Ctx.on("GE:BeltTake", function(p: any)
		if type(p) == "table" and type(p.ids) == "table" then
			for _, id in p.ids do
				remove(id)
			end
		end
	end)
	Ctx.on("GE:Smelted", onSmelted)
	task.spawn(function()
		while true do
			local ok, err = pcall(humStep)
			if not ok then
				Ctx.report("Belt.hum", err)
				return
			end
			task.wait(1)
		end
	end)
	-- a rebirth / rejoin: the server re-pushes State; if the tank and belt are empty, clear stale belt balls
	Ctx.on("GE:Rebirth", function()
		for id in items do
			remove(id)
		end
	end)
	watchBuilt()
	RunService.RenderStepped:Connect(step)
end

return Belt
