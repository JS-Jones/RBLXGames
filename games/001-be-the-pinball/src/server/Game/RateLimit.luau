--!strict
-- RateLimit: per-player token buckets and sliding windows (design/contract.md 5.3, 6.1).
--   RateLimit.allow(ps, key, perSecond, burst?)   token bucket (burst defaults to max(1, perSecond))
--   RateLimit.window(ps, key, max, seconds)       at most `max` accepted calls in any `seconds` window
local Clock = require(script.Parent.Clock)

local RateLimit = {}

type Bucket = { tokens: number, at: number }
local buckets: { [any]: { [string]: Bucket } } = setmetatable({}, { __mode = "k" }) :: any
local windows: { [any]: { [string]: { number } } } = setmetatable({}, { __mode = "k" }) :: any

function RateLimit.allow(ps: any, key: string, perSecond: number, burst: number?): boolean
	local now = Clock.now()
	local cap = burst or math.max(1, perSecond)
	local per = buckets[ps]
	if not per then
		per = {}
		buckets[ps] = per
	end
	local b = per[key]
	if not b then
		b = { tokens = cap, at = now }
		per[key] = b
	end
	b.tokens = math.min(cap, b.tokens + (now - b.at) * perSecond)
	b.at = now
	if b.tokens >= 1 - 1e-9 then
		b.tokens -= 1
		return true
	end
	return false
end

function RateLimit.window(ps: any, key: string, max: number, seconds: number): boolean
	local now = Clock.now()
	local per = windows[ps]
	if not per then
		per = {}
		windows[ps] = per
	end
	local list = per[key]
	if not list then
		list = {}
		per[key] = list
	end
	while #list > 0 and now - list[1] >= seconds do
		table.remove(list, 1)
	end
	if #list >= max then
		return false
	end
	table.insert(list, now)
	return true
end

function RateLimit.clear(ps: any)
	buckets[ps] = nil
	windows[ps] = nil
end

function RateLimit.reset()
	table.clear(buckets)
	table.clear(windows)
end

return RateLimit
