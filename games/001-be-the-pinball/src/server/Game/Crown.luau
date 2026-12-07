--!strict
-- Crown: the cycle leader's crown and the Crown Steal (GDD 12.4; design/contract.md 5.3).
-- Exists only with >= 2 non-AFK players. Eligible: game 2+, not AFK, a game running, >= MinPoints cycle points.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Crown = {}
local CR = Config.Crown

local holderPs: PState? = nil
local heldSince = 0
local evalAt = 0
local changes = 0

local function eligible(ps: PState): boolean
	return not ps.afk
		and not ps.removed
		and ps.run ~= nil
		and not (ps.run :: Registry.GameRun).game1
		and (ps.data.gamesPlayed or 0) >= CR.MinGamesPlayed
		and ps.cyclePoints >= CR.MinPoints
end

function Crown.holder(): PState?
	return holderPs
end

function Crown.changes(): number
	return changes
end

local function setHolder(ps: PState?)
	local old = holderPs
	if old == ps then
		return
	end
	holderPs = ps
	heldSince = Clock.now()
	changes += 1
	local gs = Sys.gameState
	if gs then
		gs:SetAttribute("CrownHolder", if ps then ps.id else 0)
	end
	if old and not old.removed then
		Net.broadcast("CrownLost", { holder = old.id })
	end
	if ps then
		if old == nil then
			Net.broadcast("CrownAppear", { holder = ps.id })
		end
		Net.broadcast("CrownGain", { holder = ps.id })
	end
end

function Crown.evaluate(force: boolean?)
	if Registry.nonAfkCount() < CR.MinPlayers then
		setHolder(nil)
		return
	end
	local best: PState? = nil
	for _, ps in Registry.all() do
		if eligible(ps) and (best == nil or ps.cyclePoints > best.cyclePoints) then
			best = ps
		end
	end
	local cur = holderPs
	if cur and eligible(cur) and best ~= cur then
		-- A normal pass needs the holder to have held it >= MinHold (no flicker).
		if not force and Clock.now() - heldSince < CR.MinHold then
			return
		end
		if best and best.cyclePoints <= cur.cyclePoints then
			return
		end
	end
	setHolder(best)
end

function Crown.step(_dt: number)
	local now = Clock.now()
	if now < evalAt then
		return
	end
	evalAt = now + CR.EvalInterval
	Crown.evaluate(false)
end

function Crown.trySteal(thief: PState, victim: PState): (boolean, number)
	local now = Clock.now()
	if victim ~= holderPs or thief == victim or thief.size ~= "Giant" then
		return false, 0
	end
	if thief.attrs.Game1 == true or not thief.run then
		return false, 0
	end
	if now < victim.shieldUntil then
		return false, 0
	end
	if now < (thief.thiefCooldown[victim.id] or 0) then
		return false, 0
	end
	local amount = math.min(victim.cyclePoints, math.max(CR.StealMin, math.floor(victim.cyclePoints * CR.StealPct)))
	thief.thiefCooldown[victim.id] = now + CR.SameThiefCooldown
	Score.addCycle(victim, -amount)
	Score.addCycle(thief, amount)
	Score.add(thief, CR.StealBonusPoints, "CrownSteal", { noMult = true, noSurge = true })
	victim.shieldUntil = now + CR.Shield
	Registry.setAttr(victim, "ShieldUntil", victim.shieldUntil)
	thief.data.stats.crownSteals = (thief.data.stats.crownSteals or 0) + 1
	-- Push both balls apart.
	local a, b = Track.latest(thief), Track.latest(victim)
	if a and b then
		local dx, dy = b.x - a.x, b.y - a.y
		local d = math.sqrt(dx * dx + dy * dy)
		local nx, ny = if d > 1e-3 then dx / d else 0, if d > 1e-3 then dy / d else 1
		Track.allowJump(thief, 0.6)
		Track.allowJump(victim, 0.6)
		Net.send(victim, "Impulse", { vx = nx * CR.PushApart, vy = math.max(ny, -0.2) * CR.PushApart, mode = "add", reason = "CrownSteal" })
		Net.send(thief, "Impulse", { vx = -nx * CR.PushApart, vy = math.max(-ny, -0.2) * CR.PushApart, mode = "add", reason = "CrownSteal" })
	end
	Net.broadcast("CrownSteal", { thief = thief.id, victim = victim.id, amount = amount })
	Net.broadcast("CrownShield", { victim = victim.id, untilT = victim.shieldUntil })
	Net.broadcastNotGame1("ServerBanner", { kind = "CrownSteal", playerName = thief.name, amount = amount })
	Crown.evaluate(true)
	return true, amount
end

function Crown.onLeave(ps: PState)
	if holderPs == ps then
		holderPs = nil
		local gs = Sys.gameState
		if gs then
			gs:SetAttribute("CrownHolder", 0)
		end
		Net.broadcast("CrownLost", { holder = ps.id })
		Crown.evaluate(true)
	end
end

function Crown.reset()
	holderPs = nil
	heldSince = 0
	evalAt = 0
	changes = 0
end

return Crown
