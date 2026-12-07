--!strict
--[[
	UI.Format: pure text helpers for the UI (no services, no LocalPlayer; safe on a headless server).

	Format.commas(n): string                 -- 25000 -> "25,000" (rounded, negatives keep the sign)
	Format.name(name, max?): string          -- truncate to max (12) characters + "…" (story.md placement rules)
	Format.countdown(seconds): string        -- Content.Cycle.Countdown "M:SS" (never negative)
	Format.hoursMinutes(seconds): (h, m)     -- whole hours and minutes, never negative
	Format.fill(template, ...): string       -- string.format that never throws (returns the template on a bad arg)
	Format.odds(p): string                   -- probability -> commas(round(1 / p)) ("308")
	Format.plateWord(template, caps): string -- the tier word of Reveal.Nameplate ("EPIC!") without the name
]]

local Format = {}

function Format.commas(n: number): string
	if n ~= n then
		return "0"
	end
	local neg = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return if neg then "-" .. out else out
end

function Format.name(name: string, max: number?): string
	local limit = max or 12
	local len = utf8.len(name)
	if not len then
		-- invalid UTF-8: fall back to bytes
		if #name <= limit then
			return name
		end
		return string.sub(name, 1, limit) .. "…"
	end
	if len <= limit then
		return name
	end
	local cut = utf8.offset(name, limit + 1)
	if not cut then
		return name
	end
	return string.sub(name, 1, cut - 1) .. "…"
end

function Format.fill(template: string, ...: any): string
	local ok, result = pcall(string.format, template, ...)
	if ok then
		return result
	end
	return template
end

function Format.countdown(seconds: number, template: string?): string
	local s = math.max(0, math.ceil(seconds))
	if s ~= s then
		s = 0
	end
	return Format.fill(template or "%d:%02d", s // 60, s % 60)
end

function Format.hoursMinutes(seconds: number): (number, number)
	local s = math.max(0, math.floor(seconds))
	if s ~= s then
		return 0, 0
	end
	return s // 3600, (s % 3600) // 60
end

function Format.odds(p: number): string
	if p <= 0 or p ~= p then
		return "?"
	end
	return Format.commas(math.floor(1 / p + 0.5))
end

function Format.plateWord(template: string, caps: string): string
	local word = Format.fill(template, caps, "")
	word = string.gsub(word, "%s+$", "")
	return word
end

return Format
