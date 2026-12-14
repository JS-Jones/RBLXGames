--!strict
--[[
	Game/Seat: who mans the turret next (contract §6.1, core = Rules.pickTurret). Server memory by UserId (survives
	rejoin): turns, last turn time. Fewest turns -> longest since the last turn -> random; never the same player twice
	in a row when anyone else is eligible; players flagged AFK last match are skipped while others are eligible.

	Seat.update(handles)      during the kit Lobby/Countdown: workspace TurretNext (UserId, 0 = waiting) + own youTurret
	Seat.pick(handles): h?    the pick now (the forced one first, see Seat.force)
	Seat.commit(h)            the match started with h in the seat: turns += 1, last = h
	Seat.force(h?)            tests: the next pick       Seat.flagAfk(h)     Seat.reset()
]]
local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules)

local Ctx = require(script.Parent.Ctx)

local Seat = {}

local turns: { [number]: number } = {}
local lastAt: { [number]: number } = {}
local rolls: { [number]: number } = {}
local afk: { [number]: boolean } = {}
local lastId: number? = nil
local forced: any = nil
local announced: number? = nil

function Seat.force(h: any?)
	forced = h
end

function Seat.flagAfk(h: any)
	afk[h.id] = true
end

function Seat.reset()
	table.clear(turns)
	table.clear(lastAt)
	table.clear(rolls)
	table.clear(afk)
	lastId = nil
	forced = nil
	announced = nil
end

function Seat.pick(list: { any }): any?
	if forced and forced.present and table.find(list, forced) then
		return forced
	end
	local cands = {}
	local byId = {}
	local anyActive = false
	for _, h in list do
		if not afk[h.id] then
			anyActive = true
		end
	end
	for _, h in list do
		if h.present and (not afk[h.id] or not anyActive) then
			if not rolls[h.id] then
				rolls[h.id] = Ctx.rng:NextNumber()
			end
			table.insert(cands, { id = h.id, turns = turns[h.id] or 0, lastAt = lastAt[h.id] or 0, roll = rolls[h.id] })
			byId[h.id] = h
		end
	end
	local id = Rules.pickTurret(cands, lastId)
	return if id then byId[id] else nil
end

function Seat.update(list: { any })
	local h = Seat.pick(list)
	local id = if h then h.id else 0
	Ctx.wattr("TurretNext", id)
	if h and announced ~= id then
		announced = id
		Ctx.emit(h, "youTurret")
	end
end

function Seat.commit(h: any)
	turns[h.id] = (turns[h.id] or 0) + 1
	lastAt[h.id] = Ctx.now()
	lastId = h.id
	afk[h.id] = nil
	rolls = {}
	forced = nil
	announced = nil
end

return Seat
