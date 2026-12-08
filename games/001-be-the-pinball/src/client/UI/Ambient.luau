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
	Neon signs (World/NeonSigns, World/Lobby; GDD 26.9), per viewer:
	  - RoarSign panels: lit lane = full Neon; unlit letters blink at 0.5 Hz (T 0.2 <-> 0.7); 6 Hz flash for 1.5 s on
	    RoarComplete.
	  - JackpotSign: JackpotText shows GameState.Jackpot; its "Glow" parts pulse gold at 1 Hz while any player is GIANT.
	  - RampSign: RampText reads Signs.RampArrow; for Ramp.ComboWindow s after your RampRun it reads Signs.RampCombo and
	    its "Glow" parts flash at 3 Hz.
	  - CountdownSign: CountdownText mirrors the round clock (Round.NextRound / Round.Live / Cycle.Phases.Results).
	One Heartbeat loop for everything; Transparency and Text are written only when they change.

	Ambient.Start()
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))
local Format = require(script.Parent.Format)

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

---------------------------------------------------------------------------------------------------------------------
-- Neon signs
---------------------------------------------------------------------------------------------------------------------
type Neon = { part: BasePart, base: number, shown: number }
local roarPanels: { { part: BasePart, index: number, base: number, shown: number } } = {}
local jackpotGlows: { Neon } = {}
local rampGlows: { Neon } = {}
local jackpotText: TextLabel? = nil
local rampText: TextLabel? = nil
local countdownText: TextLabel? = nil
local lit = { false, false, false, false }
local roarFlashUntil = 0
local comboUntil = 0
local anyGiant = false
local slowAt = 0

local function setT(n: { part: BasePart, shown: number }, t: number)
	t = math.floor(t * 20 + 0.5) / 20
	if t ~= n.shown then
		n.shown = t
		n.part.Transparency = t
	end
end

local function setText(label: TextLabel?, text: string)
	if label and label.Text ~= text then
		label.Text = text
	end
end

local function findLabel(root: Instance, name: string): TextLabel?
	local l = root:FindFirstChild(name, true)
	return if l and l:IsA("TextLabel") then l else nil
end

local function glowsOf(root: Instance, into: { Neon })
	for _, d in root:GetDescendants() do
		if d.Name == "Glow" and d:IsA("BasePart") then
			table.insert(into, { part = d, base = d.Transparency, shown = d.Transparency })
		end
	end
end

local function addRoar(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local idx = inst:GetAttribute("Index")
	if type(idx) ~= "number" then
		return
	end
	table.insert(roarPanels, {
		part = inst,
		index = idx,
		base = num(inst:GetAttribute("BaseTransparency"), 0.7),
		shown = inst.Transparency,
	})
end

local function bindSigns()
	for _, inst in CollectionService:GetTagged("RoarSign") do
		addRoar(inst)
	end
	CollectionService:GetInstanceAddedSignal("RoarSign"):Connect(addRoar)
	local function bindJackpot(m: Instance)
		jackpotText = findLabel(m, "JackpotText")
		table.clear(jackpotGlows)
		glowsOf(m, jackpotGlows)
	end
	local function bindRamp(m: Instance)
		rampText = findLabel(m, "RampText")
		table.clear(rampGlows)
		glowsOf(m, rampGlows)
	end
	local function bindCountdown(m: Instance)
		countdownText = findLabel(m, "CountdownText")
	end
	for tag, fn in { JackpotSign = bindJackpot, RampSign = bindRamp, CountdownSign = bindCountdown } do
		for _, inst in CollectionService:GetTagged(tag) do
			fn(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
	end
end

local function roundState(): string
	local st = Ctx.gameState("RoundState")
	if st == "Lobby" then
		return "Intermission"
	elseif st == "Play" then
		return "Playing"
	end
	return if type(st) == "string" then st else ""
end

-- the slow parts (text, any-GIANT scan) at 4 Hz
local function updateSlow()
	anyGiant = false
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Size") == "Giant" then
			anyGiant = true
			break
		end
	end
	local jp = Ctx.gameState("Jackpot")
	setText(jackpotText, Format.commas(if type(jp) == "number" then jp else 0))
	local combo = os.clock() < comboUntil
	setText(
		rampText,
		if combo
			then Format.fill(Content.Signs.RampCombo, Format.commas(Config.Ramp.ComboPoints))
			else Format.fill(Content.Signs.RampArrow, Format.commas(Config.Ramp.Points))
	)
	local endsAt = Ctx.gameState("RoundEndsAt")
	local st = roundState()
	if countdownText and type(endsAt) == "number" and st ~= "" then
		local mmss = Format.countdown(math.max(0, endsAt - Ctx.serverNow()), Content.Cycle.Countdown)
		local text = if st == "Intermission"
			then Format.fill(Content.Round.NextRound, mmss)
			elseif st == "Results" then (Content.Cycle :: any).Phases.Results
			else Format.fill(Content.Round.Live, mmss)
		setText(countdownText, text)
	end
end

local function updateSigns(t: number)
	if t >= slowAt then
		slowAt = t + 0.25
		updateSlow()
	end
	-- R-O-A-R
	local flash = t < roarFlashUntil
	local flashOn = (t * 6) % 1 < 0.5
	local blink = 0.45 + 0.25 * math.cos(t * math.pi) -- 0.5 Hz: 0.2 <-> 0.7
	for _, p in roarPanels do
		local want
		if flash then
			want = if flashOn then 0 else p.base
		elseif lit[p.index] then
			want = 0
		else
			want = blink
		end
		setT(p, want)
	end
	-- jackpot: 1 Hz gold pulse while anyone is GIANT
	for _, g in jackpotGlows do
		setT(g, if anyGiant then 0.35 + 0.35 * math.cos(t * math.pi * 2) else g.base)
	end
	-- ramp: 3 Hz flash while a combo is lit
	local combo = t < comboUntil
	local rampOn = (t * 3) % 1 < 0.5
	for _, g in rampGlows do
		setT(g, if combo then (if rampOn then 0 else 0.8) else g.base)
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
	bindSigns()
	Ctx.on("LaneState", function(p)
		if type(p.lit) == "table" then
			for i = 1, 4 do
				lit[i] = p.lit[i] == true
			end
		end
	end)
	Ctx.on("LaneLit", function(p)
		local i = p.letterIndex
		if type(i) == "number" and i >= 1 and i <= 4 then
			lit[i] = true
		end
	end)
	Ctx.on("RoarComplete", function()
		roarFlashUntil = os.clock() + 1.5
		lit = { false, false, false, false }
	end)
	local function clearLanes()
		lit = { false, false, false, false }
	end
	Ctx.on("GameStart", clearLanes)
	Ctx.on("GameOver", clearLanes)
	Ctx.on("RampRun", function()
		comboUntil = os.clock() + Config.Ramp.ComboWindow
	end)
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
		ok, err = pcall(updateSigns, t)
		if not ok then
			Ctx.warnOnce("signs", "neon signs: " .. tostring(err))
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
