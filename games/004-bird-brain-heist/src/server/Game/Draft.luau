--!strict
--[[
	Game/Draft: the card draft, server side (contract §7.3, GDD §8). Stacks live in server memory per match.

	Draft.begin(flock)         a new match: clears stacks (small-flock free shields are added by Draft.join)
	Draft.join(h)              a pigeon enters the match: stacks = Cards.startStacks(flock), derived applied
	Draft.open(round, endsAt)  offers to every pigeon in the nest + the turret (own GameEvent draft)
	Draft.pick(h, id): (ok, why?)   the DraftPick remote path
	Draft.allPicked(): boolean Draft.close()  auto-picks for non-pickers (picked { auto = true })
	Draft.reveal(): { turret: string?, flock: { [id]: number } }   this round's picks
	Draft.stacks(h): stacks    Draft.offer(h): { string }    Draft.give(h, id, n)    Draft.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage.Shared.Cards)

local Ctx = require(script.Parent.Ctx)

local Draft = {}

local stacks: { [number]: Cards.Stacks } = {}
local offers: { [number]: { string } } = {}
local picked: { [number]: string | boolean } = {}
local flock = 3
local roundPicks: { [number]: string } = {}

local function sideOf(h: any): string
	return if Ctx.M.turret == h then "turret" else "pigeon"
end

local function apply(h: any)
	local side = sideOf(h)
	local d = Cards.derive(side, stacks[h.id] or {}, flock)
	local HttpService = game:GetService("HttpService")
	local json = HttpService:JSONEncode(stacks[h.id] or {})
	if side == "turret" then
		Ctx.S.Turret.applyDerived(d)
		Ctx.wattr("TurretCards", json)
	else
		Ctx.S.Pigeons.applyDerived(h, d)
		Ctx.attr(h, "Cards", json)
	end
end

function Draft.reset()
	table.clear(stacks)
	table.clear(offers)
	table.clear(picked)
	table.clear(roundPicks)
end

function Draft.begin(n: number)
	Draft.reset()
	flock = n
end

function Draft.join(h: any)
	stacks[h.id] = if sideOf(h) == "turret" then {} else Cards.startStacks(flock)
	apply(h)
end

function Draft.stacks(h: any): Cards.Stacks
	return stacks[h.id] or {}
end

function Draft.offer(h: any): { string }
	return offers[h.id] or {}
end

function Draft.give(h: any, id: string, n: number?)
	local s = stacks[h.id] or {}
	for _ = 1, n or 1 do
		s = Cards.add(s, id)
	end
	stacks[h.id] = s
	apply(h)
end

function Draft.open(round: number, endsAt: number)
	table.clear(offers)
	table.clear(picked)
	table.clear(roundPicks)
	local P = Ctx.S.Pigeons
	local list = {}
	for _, h in Ctx.handles() do
		if Ctx.M.turret == h or P.state(h) == "nest" then
			table.insert(list, h)
		end
	end
	for _, h in list do
		local side = sideOf(h)
		local s = if side == "turret" then round - 1 else P.rec(h).crossings
		local st = stacks[h.id] or {}
		stacks[h.id] = st
		local offer = Cards.offer(Ctx.rng, side, st, s, flock, Cards.offerSize(side, flock), 1)
		offers[h.id] = offer
		if #offer == 0 then
			picked[h.id] = true -- nothing left to offer: skip
		end
		Ctx.emit(h, "draft", { round = round, endsAt = endsAt, offer = offer, stacks = table.clone(st), side = side })
	end
end

function Draft.pick(h: any, id: string): (boolean, string?)
	if Ctx.M.phase ~= "Draft" then
		return false, "phase"
	end
	local offer = offers[h.id]
	if not offer or not table.find(offer, id) then
		return false, "offer"
	end
	if picked[h.id] then
		return false, "picked"
	end
	picked[h.id] = id
	roundPicks[h.id] = id
	stacks[h.id] = Cards.add(stacks[h.id] or {}, id)
	apply(h)
	Ctx.emit(h, "picked", { id = id, auto = false })
	return true, nil
end

function Draft.allPicked(): boolean
	for id in offers do
		if not picked[id] then
			return false
		end
	end
	return true
end

function Draft.close()
	for hid, offer in offers do
		if not picked[hid] and #offer > 0 then
			local h = nil
			for _, x in Ctx.handles() do
				if x.id == hid then
					h = x
				end
			end
			if h then
				local id = offer[Ctx.rng:NextInteger(1, #offer)]
				picked[hid] = id
				roundPicks[hid] = id
				stacks[hid] = Cards.add(stacks[hid] or {}, id)
				apply(h)
				Ctx.emit(h, "picked", { id = id, auto = true })
			end
		end
	end
end

function Draft.reveal(): { turret: string?, flock: { [string]: number } }
	local out = { turret = nil :: string?, flock = {} :: { [string]: number } }
	local t = Ctx.M.turret
	for hid, id in roundPicks do
		if t and t.id == hid then
			out.turret = id
		else
			out.flock[id] = (out.flock[id] or 0) + 1
		end
	end
	return out
end

return Draft
