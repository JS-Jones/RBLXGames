--!strict
--[[
	Kit.Server.RateLimit: per-handle token buckets and cooldowns on Kit.Server.Clock.
	RateLimit.allow(id, key, perSec, burst?): boolean    burst defaults to max(1, perSec); a full bucket to start
	RateLimit.cooldown(id, key, seconds): (boolean, number)   ok + the server time it's ready again
	RateLimit.readyAt(id, key): number                   0 if never used
	RateLimit.clear(id) / RateLimit.reset()
]]
local Clock = require(script.Parent.Clock)

local RateLimit = {}

type Bucket = { tokens: number, t: number }
local buckets: { [number]: { [string]: Bucket } } = {}
local cooldowns: { [number]: { [string]: number } } = {}

function RateLimit.allow(id: number, key: string, perSec: number, burst: number?): boolean
	local cap = burst or math.max(1, perSec)
	local now = Clock.now()
	local per = buckets[id]
	if not per then
		per = {}
		buckets[id] = per
	end
	local b = per[key]
	if not b then
		b = { tokens = cap, t = now }
		per[key] = b
	end
	b.tokens = math.min(cap, b.tokens + math.max(0, now - b.t) * perSec)
	b.t = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

function RateLimit.readyAt(id: number, key: string): number
	local per = cooldowns[id]
	return if per then per[key] or 0 else 0
end

function RateLimit.cooldown(id: number, key: string, seconds: number): (boolean, number)
	local now = Clock.now()
	local per = cooldowns[id]
	if not per then
		per = {}
		cooldowns[id] = per
	end
	local ready = per[key] or 0
	if now < ready then
		return false, ready
	end
	per[key] = now + seconds
	return true, now + seconds
end

function RateLimit.clear(id: number)
	buckets[id] = nil
	cooldowns[id] = nil
end

function RateLimit.reset()
	table.clear(buckets)
	table.clear(cooldowns)
end

return RateLimit
