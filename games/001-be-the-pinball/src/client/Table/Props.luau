--!strict
--[[
	Table/Props: the table's own-state visuals (design/contract.md 4.2 step 4, 7.6, 9). Owner: gameplay-engineer.
	- Bumper / Nest Skull KickRing + eyes and sling Bands flash white (Theme.Fx.HitFlash, HitFlashTime) on your own
	  hits and on remote orbs' flash flags (both arrive through Ctx.flash).
	- R-O-A-R lane plates: lit from Ctx.laneLit (your own state, set by LaneState / GameState); the skill-shot lane
	  blinks white while your ball sits in the plunger.
	- Kickbacks glow while armed (Tar while unarmed or silent, as in game 1).
	- The catapult paddle pulls back with the plunger charge; Chevron1..3 chase on launch.
	- The Nest Skull's eyes pulse cyan while your ball is tiny enough to enter.
	- The stone Rex skull's eyes flash on RampEnter / RampRun; the RampArrow chases during the ramp combo window.
	Every model is looked up in a task (workspace.World, 30 s timeout); missing pieces are skipped.

	Props.init()
	Props.update(dt)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Models = require(Shared:WaitForChild("Models"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local Props = {}

type Glow = { part: BasePart, color: Color3, current: Color3 }

local inited = false
local ready = false
local flashGroups: { [string]: { Glow } } = {} -- Ctx.flash key -> parts
local lanes: { Model? } = {}
local laneState: { string } = {}
local kickbacks: { [string]: Model } = {}
local kickState: { [string]: boolean } = {}
local plunger: Model? = nil
local pull = 0
local chevrons: { Glow } = {}
local nestEyes: { Glow } = {}
local gateEyes: { Glow } = {}
local rampArrow: { Glow } = {}
local gateFlashAt = -math.huge
local rampExitAt = -math.huge

local function glow(part: Instance?): Glow?
	if part and part:IsA("BasePart") then
		return { part = part, color = part.Color, current = part.Color }
	end
	return nil
end

local function setColor(g: Glow, c: Color3)
	if g.current ~= c then
		g.current = c
		g.part.Color = c
	end
end

local function collect(model: Instance?, names: { string }): { Glow }
	local out: { Glow } = {}
	if not model then
		return out
	end
	for _, n in names do
		local g = glow(model:FindFirstChild(n, true))
		if g then
			table.insert(out, g)
		end
	end
	return out
end

local function bind(world: Instance)
	local tbl = world:WaitForChild("Table", 10)
	if not tbl then
		Ctx.warnOnce("props:table", "workspace.World.Table not found; table props stay static")
		return
	end
	flashGroups.BumperL = collect(tbl:FindFirstChild("BumperL"), { "KickRing", "EyeL", "EyeR" })
	flashGroups.BumperR = collect(tbl:FindFirstChild("BumperR"), { "KickRing", "EyeL", "EyeR" })
	flashGroups.BumperC = collect(tbl:FindFirstChild("BumperC"), { "KickRing", "EyeL", "EyeR" })
	local nest = tbl:FindFirstChild("NestSkull")
	flashGroups.BumperNest = collect(nest, { "KickRing" })
	nestEyes = collect(nest, { "EyeL", "EyeR" })
	flashGroups.SlingL = collect(tbl:FindFirstChild("SlingL"), { "Band" })
	flashGroups.SlingR = collect(tbl:FindFirstChild("SlingR"), { "Band" })
	for i, lane in Ctx.sim.layout.lanes do
		local m = tbl:FindFirstChild("Lane" .. lane.id)
		lanes[i] = if m and m:IsA("Model") then m else nil
		laneState[i] = ""
	end
	for _, side in { "L", "R" } do
		local m = tbl:FindFirstChild("Kickback" .. side)
		if m and m:IsA("Model") then
			kickbacks[side] = m
		end
	end
	local p = tbl:FindFirstChild("Plunger")
	plunger = if p and p:IsA("Model") then p else nil
	chevrons = collect(p, { "Chevron1", "Chevron2", "Chevron3" })
	gateEyes = collect(tbl:FindFirstChild("RexSkullGate"), { "EyeL", "EyeR" })
	rampArrow = collect(tbl:FindFirstChild("RampArrow"), { "Chevron1", "Chevron2", "Chevron3" })
	ready = true
end

function Props.init()
	if inited then
		return
	end
	inited = true
	task.spawn(function()
		local world = Ctx.waitWorld(30)
		if world then
			local ok, err = pcall(bind, world)
			if not ok then
				Ctx.warnOnce("props:bind", "Props bind failed: " .. tostring(err))
			end
		else
			Ctx.warnOnce("props:world", "workspace.World did not appear in 30 s; table props stay static")
		end
	end)
	local bus = Ctx.bus
	if bus then
		bus.On("RampRun", function()
			gateFlashAt = os.clock()
		end)
		bus.On("RampExit", function()
			rampExitAt = os.clock()
		end)
		bus.On("GameStart", function()
			rampExitAt = -math.huge
		end)
	end
end

function Props.update(dt: number)
	if not ready then
		return
	end
	local now = os.clock()
	local sim = Ctx.sim
	local flashT = Theme.Fx.HitFlashTime
	local white = Theme.Fx.HitFlash

	-- hit flashes
	for key, group in flashGroups do
		local at = Ctx.flashAt[key]
		local on = at ~= nil and now - at < flashT
		for _, g in group do
			setColor(g, if on then white else g.color)
		end
	end

	-- lane plates
	local blinkOn = math.floor(now * 4) % 2 == 0
	for i, m in lanes do
		if not m then
			continue
		end
		local lit = Ctx.laneLit[i] == true
		local skill = Ctx.inGame and sim.state == "Plunger" and Ctx.skillLane == i
		local key = if skill then (if blinkOn then "W" else (if lit then "L" else "-")) elseif lit then "L" else "-"
		if laneState[i] ~= key then
			laneState[i] = key
			pcall(Models.SetLanePlate, m, key ~= "-", key == "W")
		end
	end

	-- kickbacks
	local armed = Ctx.inGame and Ctx.kickbackArmed and not Ctx.kickbackSilent
	for side, m in kickbacks do
		if kickState[side] ~= armed then
			kickState[side] = armed
			pcall(Models.SetKickback, m, armed)
		end
	end

	-- catapult pull and launch chase
	if plunger then
		local want = if sim.state == "Plunger" and sim.charging then sim.charge else 0
		local newPull = if want > pull then want else math.max(want, pull - dt * 8)
		if math.abs(newPull - pull) > 0.005 or (newPull == 0 and pull ~= 0) then
			pull = newPull
			pcall(Models.SetCatapult, plunger, pull)
		end
	end
	local launchAt = Ctx.flashAt.Launch
	local since = if launchAt then now - launchAt else math.huge
	for i, g in chevrons do
		local on = since < 0.45 and math.floor(since / 0.075) % 3 == (i - 1)
		setColor(g, if on then white else g.color)
	end

	-- Nest Skull eyes: pulse while tiny enough to enter
	local canEnter = Ctx.inGame and sim.rules.nestOpen and sim.radius <= Config.Nest.MaxRadiusToEnter + 1e-6
	for _, g in nestEyes do
		if canEnter then
			local w = 0.5 + 0.5 * math.sin(now * math.pi * 2 * 1.5)
			setColor(g, g.color:Lerp(Theme.Colors.Shrink, w))
		else
			setColor(g, g.color)
		end
	end

	-- the stone Rex skull's eyes flash on a ramp run
	local rampAt = Ctx.flashAt.Ramp
	local gateOn = (now - gateFlashAt < 0.6) or (rampAt ~= nil and now - rampAt < 0.6)
	for _, g in gateEyes do
		setColor(g, if gateOn and math.floor(now * 10) % 2 == 0 then white else g.color)
	end

	-- RampArrow chase during the combo window
	local combo = Ctx.inGame and now - rampExitAt < Config.Ramp.ComboWindow
	for i, g in rampArrow do
		if combo then
			local idx = math.floor(now * 6) % 3
			setColor(g, if idx == (3 - i) then white else g.color)
		else
			setColor(g, g.color)
		end
	end
end

return Props
