--!strict
-- Nest: the eye tunnels and the Egg Nest (GDD 11.3; design/contract.md 5.3, 8.6). The client runs the 3.3 s
-- sequence; the server validates the entry, rolls the 3 rewards and pays each egg.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Nest = {}

local CRACK_WINDOW = 4 -- an egg may be cracked up to this long after the validated EyeEnter (GDD 19)
local AUTO_EXIT = 10 -- the server closes a visit the client never exited

-- Pure: three weighted rolls.
function Nest.rollRewards(rng: Random): { string }
	local list = Config.Eggs.Rewards
	local total = 0
	for _, r in list do
		total += r.weight
	end
	local out = {}
	for i = 1, 3 do
		local x = rng:NextNumber() * total
		local pick = list[#list].id
		for _, r in list do
			x -= r.weight
			if x < 0 then
				pick = r.id
				break
			end
		end
		out[i] = pick
	end
	return out
end

function Nest.tryEnter(ps: PState, eye: number, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" or ps.nest then
		return false, "State"
	end
	if ps.size ~= "Shrink" then
		return false, "Size"
	end
	if Clock.now() < ps.nestCooldownUntil then
		return false, "Cooldown"
	end
	local e = Geo.eyes[eye]
	if not e or (Vector2.new(x, y) - e).Magnitude > 6 then
		return false, "Far"
	end
	ps.nest = { enteredAt = Clock.now(), rewards = Nest.rollRewards(Sys.rng), cracked = { false, false, false }, megaPending = false }
	Track.allowJump(ps, AUTO_EXIT)
	Net.send(ps, "NestEnter", {})
	return true, nil
end

local function crack(ps: PState, i: number)
	local visit = ps.nest
	local run = ps.run
	if not visit or not run then
		return
	end
	visit.cracked[i] = true
	run.eggsCracked += 1
	Score.add(ps, Config.Eggs.Points, "Egg")
	local reward = visit.rewards[i]
	local payload: { [string]: any } = { index = i, reward = reward }
	local overflow = Config.Eggs.OverflowFossils
	if reward == "Fossils" then
		local amount = Config.Eggs.Rewards[1].amount or overflow
		Sys.Economy.credit(ps, amount, "Eggs")
		payload.amount = amount
	elseif reward == "Lantern" then
		local spilled = Sys.Lantern.give(ps, 1, "Eggs")
		if spilled > 0 then
			payload.reward = "Fossils"
			payload.overflow = "Lantern"
			payload.amount = overflow
		end
	elseif reward == "MegaGrow" then
		visit.megaPending = true
	elseif reward == "ExtraBall" then
		if not Sys.TableRules.addExtraBall(ps) then
			Sys.Economy.credit(ps, overflow, "Eggs")
			payload.reward = "Fossils"
			payload.overflow = "ExtraBall"
			payload.amount = overflow
		end
	end
	Net.send(ps, "EggCrack", payload)
	if Sys.Daily then
		Sys.Daily.count(ps, "EGGS_2", 1)
	end
end

function Nest.tryCrack(ps: PState, i: number): (boolean, string?)
	local visit = ps.nest
	if not visit or Clock.now() - visit.enteredAt > CRACK_WINDOW then
		return false, "State"
	end
	if visit.cracked[i] then
		return false, "Done"
	end
	crack(ps, i)
	return true, nil
end

local function exit(ps: PState)
	local visit = ps.nest
	if not visit then
		return
	end
	for i = 1, 3 do
		if not visit.cracked[i] then
			crack(ps, i)
		end
	end
	ps.nest = nil
	ps.nestCooldownUntil = Clock.now() + Config.Nest.Cooldown
	Track.allowJump(ps, 1)
	if visit.megaPending and ps.run then
		Sys.Potions.applySize(ps, "MegaGrow")
	end
end

function Nest.tryExit(ps: PState): (boolean, string?)
	local visit = ps.nest
	if not visit then
		return false, "State"
	end
	if Clock.now() - visit.enteredAt < 1.0 then
		return false, "Early"
	end
	exit(ps)
	return true, nil
end

function Nest.step(_dt: number)
	local now = Clock.now()
	for _, ps in Registry.all() do
		local visit = ps.nest
		if visit and now - visit.enteredAt > AUTO_EXIT then
			exit(ps)
		end
	end
end

return Nest
