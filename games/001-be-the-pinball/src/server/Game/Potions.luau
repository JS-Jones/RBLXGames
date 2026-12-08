--!strict
-- Potions: flasks on the pedestals, sizes and their timers, GIANT shoves (GDD 11.1-11.2; design/contract.md 5.3).
-- Flasks are shown to clients through the GameState attributes Potion_<pedestal> ("", "Grow" or "Shrink").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local RateLimit = require(script.Parent.RateLimit)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Potions = {}

local PC = Config.Potion
local S = Track.State

type Pad = { kind: string?, respawnAt: number }
local pads: { [string]: Pad } = {}
local rampageOn = false

local function setAttr(id: string, kind: string?)
	local gs = Sys.gameState
	if gs then
		gs:SetAttribute("Potion_" .. id, kind or "")
	end
end

local function active(id: string): boolean
	local p = Geo.pedestals[id]
	if not p then
		return false
	end
	if p.when == "Always" then
		return true
	elseif p.when == "Crowd" then
		return Registry.nonAfkCount() >= PC.P3MinPlayers
	end
	return false -- Rampage pads are handled by setRampageFlasks
end

local function place(id: string, kind: string)
	local pad = pads[id]
	pad.kind = kind
	setAttr(id, kind)
	Net.broadcast("PotionSpawn", { pedestal = id, kind = kind })
end

local function clearPad(id: string)
	local pad = pads[id]
	if pad.kind then
		pad.kind = nil
		setAttr(id, nil)
	end
end

function Potions.radiusOf(ps: PState): number
	if ps.size == "Giant" then
		-- rev 4: the egg's MegaGrow is 2.2x (8.8), a GROW flask 1.8x
		local mega = (Config.Ball :: any).MegaGiantRadius
		return if ps.mega and mega then mega else Config.Ball.GiantRadius
	elseif ps.size == "Shrink" then
		return Config.Ball.ShrinkRadius
	end
	return Config.Ball.Radius
end

function Potions.applySize(ps: PState, kind: "Grow" | "Shrink" | "MegaGrow", duration: number?)
	local now = Clock.now()
	local size: Registry.SizeName = if kind == "Shrink" then "Shrink" else "Giant"
	local dur = duration or (if kind == "Grow" then PC.GrowTime elseif kind == "Shrink" then PC.ShrinkTime else PC.MegaGrowTime)
	ps.prevRadius = Potions.radiusOf(ps)
	ps.sizeChangedAt = now
	ps.size = size
	ps.mega = kind == "MegaGrow"
	ps.sizeEndsAt = now + dur
	ps.sizeWarned = false
	Registry.setAttr(ps, "Size", size)
	Registry.setAttr(ps, "SizeEndsAt", ps.sizeEndsAt)
	local name = if kind == "Grow" then "PotionGrow" elseif kind == "Shrink" then "PotionShrink" else "PotionMegaGrow"
	Net.broadcast(name, { player = ps.id, duration = dur, endsAt = ps.sizeEndsAt })
	if Sys.Daily then
		Sys.Daily.count(ps, "POTIONS_4", 1)
	end
end

local function endSize(ps: PState)
	ps.prevRadius = Potions.radiusOf(ps)
	ps.sizeChangedAt = Clock.now()
	ps.size = "Normal"
	ps.sizeEndsAt = 0
	Registry.setAttr(ps, "Size", "Normal")
	Registry.setAttr(ps, "SizeEndsAt", 0)
	Net.broadcast("SizeEnd", { player = ps.id })
end

function Potions.tryTouch(ps: PState, pedestal: string, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local pad = pads[pedestal]
	local p = Geo.pedestals[pedestal]
	if not pad or not p or not pad.kind then
		return false, "Gone"
	end
	local d = math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
	if d > Track.claimRadius(ps) + PC.TouchRadius + 6 then
		return false, "Far"
	end
	local kind = pad.kind :: string
	clearPad(pedestal)
	if string.sub(pedestal, 1, 2) ~= "RP" then
		pad.respawnAt = Clock.now() + PC.RespawnTime
	end
	Potions.applySize(ps, if kind == "Shrink" then "Shrink" else "Grow")
	return true, nil
end

-- A GIANT ball touching another ball: a crown steal if the target holds the crown, otherwise a shove.
function Potions.tryGiantTouch(ps: PState, targetSlot: number, x: number, y: number, _t: number): (boolean, string?)
	if ps.size ~= "Giant" then
		return false, "Size"
	end
	local target = Registry.bySlot(targetSlot)
	if not target or target == ps then
		return false, "Target"
	end
	local ts = Track.inPlay(target)
	if not ts then
		return false, "State"
	end
	local rOther = Track.radius(target)
	local dx, dy = ts.x - x, ts.y - y
	local d = math.sqrt(dx * dx + dy * dy)
	if d > Potions.radiusOf(ps) + rOther + 10 then
		return false, "Far"
	end
	if not RateLimit.window(ps, "Giant" .. tostring(target.id), 1, PC.ShoveCooldown) then
		return false, "Rate"
	end
	if Sys.Crown and Sys.Crown.holder() == target then
		local ok = Sys.Crown.trySteal(ps, target)
		if ok then
			return true, nil
		end
	end
	local nx, ny = if d > 1e-3 then dx / d else 0, if d > 1e-3 then dy / d else 1
	ny = math.max(ny, PC.ShoveMinDirY)
	local m = math.sqrt(nx * nx + ny * ny)
	nx, ny = nx / m, ny / m
	Track.allowJump(target, 0.6)
	Net.send(target, "Impulse", { vx = nx * PC.ShoveSpeed, vy = ny * PC.ShoveSpeed, mode = "add", reason = "Shove" })
	Net.send(ps, "GiantShove", { giant = ps.id, target = target.id })
	Net.send(target, "Shoved", { giant = ps.id, target = target.id })
	return true, nil
end

function Potions.setRampageFlasks(on: boolean)
	rampageOn = on
	for _, id in Geo.pedestalOrder do
		local p = Geo.pedestals[id]
		if p and p.when == "Rampage" then
			if on then
				place(id, "Grow")
			else
				clearPad(id)
			end
		end
	end
end

local function paused(ps: PState): boolean
	if ps.nest or Clock.now() < ps.heldUntil then
		return true
	end
	local s = Track.latest(ps)
	return s ~= nil and (s.state == S.Ramp or s.state == S.Tunnel or s.state == S.Nest or s.state == S.Held)
end

function Potions.step(dt: number)
	local now = Clock.now()
	-- rev 4: at most MaxOnTable shared flasks out at once (Rampage pads excluded); a due pad waits
	local out = 0
	for _, id in Geo.pedestalOrder do
		local pad = pads[id]
		if pad and pad.kind and Geo.pedestals[id].when ~= "Rampage" then
			out += 1
		end
	end
	for _, id in Geo.pedestalOrder do
		local pad = pads[id]
		if pad and Geo.pedestals[id].when ~= "Rampage" then
			if active(id) then
				if not pad.kind and now >= pad.respawnAt and out < (PC.MaxOnTable or math.huge) then
					out += 1
					place(id, if Sys.rng:NextNumber() < PC.GrowWeight then "Grow" else "Shrink")
				end
			elseif pad.kind then
				clearPad(id)
			end
		end
	end
	for _, ps in Registry.all() do
		if ps.size ~= "Normal" then
			local wasPaused = ps.sizePaused
			ps.sizePaused = paused(ps)
			if ps.sizePaused then
				ps.sizeEndsAt += dt
			end
			if wasPaused ~= ps.sizePaused or math.abs((ps.attrs.SizeEndsAt or 0) - ps.sizeEndsAt) > 0.5 then
				Registry.setAttr(ps, "SizeEndsAt", ps.sizeEndsAt)
			end
			local left = ps.sizeEndsAt - now
			if not ps.sizeWarned and left <= PC.WarningTime and left > 0 then
				ps.sizeWarned = true
				Net.send(ps, "SizeWarning", {})
			end
			if left <= 0 then
				endSize(ps)
			end
		end
	end
end

function Potions.reset()
	rampageOn = false
	local now = Clock.now()
	for _, id in Geo.pedestalOrder do
		pads[id] = { kind = nil, respawnAt = now + PC.FirstSpawnDelay }
		setAttr(id, nil)
	end
end

function Potions.isRampage(): boolean
	return rampageOn
end

return Potions
