--!strict
--[[
	UI.Ambient: the client loop for the ambient ghosts on the cliff ledges (environment-artist, round-1 F02).
	Every model tagged `AmbientGhost` bobs up and down around its base pivot (attributes BobAmplitude, default 0.5
	studs, and BobPeriod, default 3 s) and is hidden during the Rex Rampage (LocalTransparencyModifier, lights off).
	Client-only visuals; the server's models are never changed for other players.

	Chase lamps (parts tagged `ChaseLamp`, attributes Group / Order / BaseTransparency, World/Lamps): a bright pulse
	runs along each Group by Order (~1 lamp per 0.06 s, looping); for 1.5 s after a Launch or a ramp make
	(RampEnter / RampRun) it runs faster with a longer, brighter tail.
	Attract trail: while your ball isn't in play (hub, intro, plunger), every ~8 s a faint line of 6 ghost footprints
	walks across the ghost zone and fades (it shows the twist before the launch). Never during play.
	One Heartbeat loop for everything; Transparency is written only when it changes.

	Ambient.Start()
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local Ambient = {}

local TAG = "AmbientGhost"

type Entry = { model: Model, base: CFrame, amp: number, period: number, phase: number }
local entries: { [Model]: Entry } = {}
local hidden = false

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

local function setHidden(model: Model, hide: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Beam") then
			local key = "BTP_WasEnabled"
			if hide then
				if d:GetAttribute(key) == nil then
					d:SetAttribute(key, (d :: any).Enabled)
				end
				(d :: any).Enabled = false
			else
				local was = d:GetAttribute(key)
				if was ~= nil then
					(d :: any).Enabled = was == true
					d:SetAttribute(key, nil)
				end
			end
		end
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or entries[inst] then
		return
	end
	local model = inst :: Model
	entries[model] = {
		model = model,
		base = model:GetPivot(),
		amp = num(model:GetAttribute("BobAmplitude"), 0.5),
		period = math.max(0.5, num(model:GetAttribute("BobPeriod"), 3)),
		phase = math.random() * math.pi * 2, -- out of step, so they don't bob as one
	}
	if hidden then
		setHidden(model, true)
	end
end

local function remove(inst: Instance)
	if inst:IsA("Model") then
		entries[inst] = nil
	end
end

local function update()
	local rampage = Ctx.gameState("CyclePhase") == "Rampage"
	if rampage ~= hidden then
		hidden = rampage
		for model in entries do
			setHidden(model, rampage)
		end
	end
	if hidden then
		return
	end
	local t = os.clock()
	for model, e in entries do
		if model.Parent then
			local y = e.amp * math.sin(t * math.pi * 2 / e.period + e.phase)
			model:PivotTo(e.base + Vector3.new(0, y, 0))
		else
			entries[model] = nil
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Chase lamps
---------------------------------------------------------------------------------------------------------------------
local LAMP_TAG = "ChaseLamp"
local STEP = 0.06
local BOOST_STEP = 0.035
local BOOST_TIME = 1.5
local GAP = 3 -- dark steps between loops

type Lamp = { part: BasePart, order: number, base: number, shown: number }
type Group = { lamps: { Lamp }, maxOrder: number }
local groups: { [string]: Group } = {}
local lampOf: { [BasePart]: boolean } = {}
local boostUntil = 0

local function addLamp(inst: Instance)
	if not inst:IsA("BasePart") or lampOf[inst] then
		return
	end
	local name = inst:GetAttribute("Group")
	local order = inst:GetAttribute("Order")
	if type(name) ~= "string" or type(order) ~= "number" then
		return
	end
	lampOf[inst] = true
	local g = groups[name]
	if not g then
		g = { lamps = {}, maxOrder = 0 }
		groups[name] = g
	end
	local base = num(inst:GetAttribute("BaseTransparency"), inst.Transparency)
	table.insert(g.lamps, { part = inst, order = order, base = base, shown = inst.Transparency })
	g.maxOrder = math.max(g.maxOrder, order)
end

local function removeLamp(inst: Instance)
	if not inst:IsA("BasePart") or not lampOf[inst] then
		return
	end
	lampOf[inst] = nil
	for _, g in groups do
		for i = #g.lamps, 1, -1 do
			if g.lamps[i].part == inst then
				table.remove(g.lamps, i)
			end
		end
	end
end

local function updateLamps(t: number)
	local boost = t < boostUntil
	local step = if boost then BOOST_STEP else STEP
	local tail = if boost then 3 else 1
	for _, g in groups do
		local cycle = g.maxOrder + GAP
		local head = math.floor(t / step) % cycle + 1
		for _, l in g.lamps do
			local behind = head - l.order
			local want = l.base
			if behind == 0 then
				want = 0
			elseif behind > 0 and behind <= tail then
				want = if boost then 0.1 * behind else l.base * 0.5
			end
			if want ~= l.shown then
				l.shown = want
				l.part.Transparency = want
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Attract-mode footprint trail
---------------------------------------------------------------------------------------------------------------------
local TRAIL_EVERY = 8
local TRAIL_PRINTS = 6
local trailPool: { Model } = {}
local trailFolder: Folder? = nil
local nextTrailAt = 0
local layoutMod: any = nil

local function inPlay(): boolean
	local ball = Ctx.tableCall("GetBall")
	if type(ball) ~= "table" or ball.inGame ~= true then
		return false
	end
	return ball.state ~= "Plunger" and ball.state ~= "Off"
end

local function printModel(i: number): Model?
	local m = trailPool[i]
	if m and m.Parent then
		return m
	end
	local models = Shared:FindFirstChild("Models")
	if not models then
		return nil
	end
	local okM, Models = pcall(require, models)
	if not okM or type(Models) ~= "table" or type((Models :: any).Footprint) ~= "function" then
		return nil
	end
	local okF, made = pcall((Models :: any).Footprint, Theme.Footprint.Plain)
	if not okF or typeof(made) ~= "Instance" or not made:IsA("Model") then
		return nil
	end
	local model = made :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Transparency = 1
		end
	end
	if not trailFolder or not trailFolder.Parent then
		local fx = Workspace:FindFirstChild("ClientFX")
		if not fx then
			return nil
		end
		local f = Instance.new("Folder")
		f.Name = "AttractTrail"
		f.Parent = fx
		trailFolder = f
	end
	model.Parent = trailFolder
	trailPool[i] = model
	return model
end

local function fadePrint(model: Model, delay: number)
	local far = Theme.Footprint.FarTransparency
	task.delay(delay, function()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 1
				TweenService:Create(d, TweenInfo.new(0.35), { Transparency = far }):Play()
			end
		end
		task.delay(1.6, function()
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(1.2), { Transparency = 1 }):Play()
				end
			end
		end)
	end)
end

local function spawnTrail()
	if not layoutMod then
		local m = Shared:FindFirstChild("Layout")
		local ok, L = pcall(require, m :: any)
		if not ok or type(L) ~= "table" then
			return
		end
		layoutMod = L
	end
	-- the ghost zone: mid-table, crossing from one side toward the other at a slant
	local dir = if math.random() < 0.5 then 1 else -1
	local x0 = -dir * (50 + math.random() * 20)
	local y0 = 130 + math.random() * 90
	local heading = math.rad((if dir > 0 then 0 else 180) + (math.random() * 40 - 20))
	local dx, dy = math.cos(heading), math.sin(heading)
	for i = 1, TRAIL_PRINTS do
		local model = printModel(i)
		if not model then
			return
		end
		local d = (i - 1) * 9
		local side = if i % 2 == 0 then 1.6 else -1.6
		local x = x0 + dx * d - dy * side
		local y = y0 + dy * d + dx * side
		local ok = pcall(function()
			local cf = layoutMod.toWorldCFrame(x, y, 0.06, math.deg(heading)) * CFrame.Angles(0, -math.pi / 2, 0)
			model:PivotTo(cf)
		end)
		if ok then
			fadePrint(model, (i - 1) * 0.28)
		end
	end
end

local function updateTrail(t: number)
	if inPlay() then
		nextTrailAt = t + 2 -- the first trail after the ball leaves play comes quickly
		return
	end
	if t >= nextTrailAt then
		nextTrailAt = t + TRAIL_EVERY
		spawnTrail()
	end
end

function Ambient.Start()
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, inst in CollectionService:GetTagged(LAMP_TAG) do
		addLamp(inst)
	end
	CollectionService:GetInstanceAddedSignal(LAMP_TAG):Connect(addLamp)
	CollectionService:GetInstanceRemovedSignal(LAMP_TAG):Connect(removeLamp)
	local function boost()
		boostUntil = os.clock() + BOOST_TIME
	end
	Ctx.on("Launch", boost)
	Ctx.on("RampEnter", boost)
	Ctx.on("RampRun", boost)
	nextTrailAt = os.clock() + 3
	local trailClock = 0
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		local ok, err = pcall(update)
		if not ok then
			Ctx.warnOnce("ambient", "ambient ghosts: " .. tostring(err))
		end
		ok, err = pcall(updateLamps, t)
		if not ok then
			Ctx.warnOnce("lamps", "chase lamps: " .. tostring(err))
		end
		trailClock += dt
		if trailClock >= 0.5 then
			trailClock = 0
			ok, err = pcall(updateTrail, t)
			if not ok then
				Ctx.warnOnce("trail", "attract trail: " .. tostring(err))
			end
		end
	end)
end

return Ambient
