--!strict
--[[
	Kit.Server.Lives: server-authoritative lives, keyed by UserId for the round (leave + rejoin keeps them).
	Lives.Start({ perRound = 3 })         perRound = 0 turns lives off (nobody is ever OUT)
	Lives.enabled(): boolean   Lives.perRound(): number
	Lives.enter(h)                        gives perRound lives the first time this round, else restores them
	Lives.lose(h, eventId?, amount?): (boolean, number)   once per eventId per round (no double counting);
	                                      only while entered and not OUT. 0 lives = OUT: sends KitEvent Out and fires
	                                      Hooks "Out" (which makes Rounds check the early end at once).
	Lives.add(h, n): number               (capped at perRound * 2)
	Lives.get(h): number   Lives.isOut(h): boolean   Lives.resetRound()   Lives.publish(h) (attributes only)
	Attributes KitLives, KitOut; leaderstat "Lives" when listed in the Score settings' leaderstats.
]]
local Handles = require(script.Parent.Handles)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Lives = {}

local A = Protocol.Attr
local E = Protocol.Events
local per = 3
local lives: { [number]: number } = {}
local out: { [number]: boolean } = {}
local seen: { [number]: { [string]: boolean } } = {}

function Lives.publish(h: Handle)
	local n = lives[h.id] or (if per > 0 then per else 0)
	Handles.setAttr(h, A.Lives, n)
	Handles.setAttr(h, A.Out, out[h.id] == true)
	Handles.setStat(h, "Lives", n)
end

function Lives.Start(settings: { perRound: number? }?)
	per = math.max(0, math.floor((settings and settings.perRound) or 3))
end

function Lives.enabled(): boolean
	return per > 0
end

function Lives.perRound(): number
	return per
end

function Lives.enter(h: Handle)
	if lives[h.id] == nil then
		lives[h.id] = per
		out[h.id] = false
		seen[h.id] = {}
	end
	Lives.publish(h)
end

function Lives.get(h: Handle): number
	return lives[h.id] or 0
end

function Lives.isOut(h: Handle): boolean
	return per > 0 and out[h.id] == true
end

function Lives.lose(h: Handle, eventId: string?, amount: number?): (boolean, number)
	local n = lives[h.id]
	if per <= 0 or n == nil or out[h.id] then
		return false, n or 0
	end
	local a = amount or 1
	if type(a) ~= "number" or a ~= a or a == math.huge or math.floor(a) < 1 then
		return false, n
	end
	a = math.floor(a)
	if eventId then
		local s = seen[h.id]
		if not s then
			s = {}
			seen[h.id] = s
		end
		if s[eventId] then
			return false, n
		end
		s[eventId] = true
	end
	n = math.max(0, n - a)
	lives[h.id] = n
	if n == 0 then
		out[h.id] = true
	end
	Lives.publish(h)
	Net.send(h, E.LifeLost, { lives = n })
	Hooks.fire("LifeLost", h, n)
	if n == 0 then
		Net.send(h, E.Out, {})
		Hooks.fire("Out", h)
	end
	return true, n
end

function Lives.add(h: Handle, n: number): number
	local cur = lives[h.id]
	if cur == nil or out[h.id] or type(n) ~= "number" or n ~= n then
		return cur or 0
	end
	cur = math.clamp(cur + math.floor(n), 0, per * 2)
	lives[h.id] = cur
	Lives.publish(h)
	return cur
end

function Lives.resetRound()
	table.clear(lives)
	table.clear(out)
	table.clear(seen)
	for _, h in Handles.all() do
		Lives.publish(h)
	end
end

return Lives
