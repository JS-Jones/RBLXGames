--!strict
--[[
	Lines: which subtitle Mortimer says, and when he keeps quiet (ui-engineer). PURE: no services, no Instances.
	Comic timing over frequency: each category has a chance, a cooldown and a mood, and ordinary lines wait for a
	stretch of silence after the last one. About half of all events get no line.

	Lines.new(lines, rng): Picker          lines = Content.Lines (+ Moments under "Moment"), rng = Random
	picker:want(cat, now, force?): (string?, string)   the line to say now (nil = stay quiet) and its mood.
	                                       force = true skips the chance and the cooldown (not the silence gap).
	picker:pick(cat): string?              next line of a category from a shuffled bag; never the same line twice in
	                                       a row, and a line only comes back after the rest of its category
	picker:spoke(now, dur)                 the line started now and lasts dur (the silence gap counts from its end)
	Lines.Rules[cat] = { chance, cooldown, mood, priority? }   priority lines ignore the silence gap
]]

local Lines = {}
Lines.__index = Lines

Lines.Gap = 3.0 -- seconds of silence after a line before an ordinary one

Lines.Rules = {
	FirstGrab = { chance = 1.0, cooldown = 0, mood = "Smug" },
	Hooked = { chance = 0.4, cooldown = 18, mood = "Smug" },
	LongDrag = { chance = 0.5, cooldown = 25, mood = "Grumpy" },
	Fling = { chance = 0.5, cooldown = 12, mood = "Puzzled" },
	NearMiss = { chance = 0.75, cooldown = 10, mood = "Puzzled" },
	Missed = { chance = 1.0, cooldown = 0, mood = "Smug", priority = true },
	Fell = { chance = 1, cooldown = 0, mood = "Smug", priority = true },
	Upright = { chance = 0.35, cooldown = 10, mood = "Grumpy" },
	Saved = { chance = 0.5, cooldown = 8, mood = "Puzzled" },
	Bonk = { chance = 0.6, cooldown = 9, mood = "Grumpy" },
	Arrived = { chance = 1, cooldown = 0, mood = "Smug", priority = true },
	Caught = { chance = 0.8, cooldown = 2, mood = "Happy" },
	Dropped = { chance = 0.7, cooldown = 3, mood = "Grumpy" },
	Cast = { chance = 0.35, cooldown = 20, mood = "Smug" },
	Missed2 = { chance = 0.5, cooldown = 7, mood = "Grumpy" },
	Snap = { chance = 0.8, cooldown = 6, mood = "Grumpy" },
	Decoy = { chance = 1, cooldown = 6, mood = "Puzzled" },
	Reeled = { chance = 0.8, cooldown = 3, mood = "Smug" },
	Light = { chance = 1, cooldown = 0, mood = "Grumpy" },
	CatNap = { chance = 0.9, cooldown = 8, mood = "Grumpy" },
	CatStare = { chance = 1, cooldown = 0, mood = "Puzzled" },
	CatStuck = { chance = 0.6, cooldown = 14, mood = "Puzzled" },
	CatBonk = { chance = 0.7, cooldown = 8, mood = "Puzzled" },
	ToyIn = { chance = 0.7, cooldown = 3, mood = "Happy" },
	TinySock = { chance = 1, cooldown = 6, mood = "Puzzled" },
	Puff = { chance = 0.3, cooldown = 16, mood = "Happy" },
	Bump = { chance = 0.6, cooldown = 7, mood = "Grumpy" },
	Parked = { chance = 1, cooldown = 2, mood = "Smug" },
	LoopDrop = { chance = 0.8, cooldown = 5, mood = "Grumpy" },
	Hung = { chance = 0.9, cooldown = 2, mood = "Smug" },
	Gust = { chance = 0.5, cooldown = 12, mood = "Grumpy" },
	Spill = { chance = 0.6, cooldown = 6, mood = "Grumpy" },
	Cup = { chance = 0.4, cooldown = 8, mood = "Smug" },
	OldCup = { chance = 1, cooldown = 0, mood = "Puzzled" },
	Woke = { chance = 0.9, cooldown = 4, mood = "Puzzled" },
	Tucked = { chance = 1, cooldown = 0, mood = "Smug" },
	Breath = { chance = 0.3, cooldown = 15, mood = "Puzzled" },
	Yanked = { chance = 0.9, cooldown = 5, mood = "Grumpy" },
	Singed = { chance = 0.9, cooldown = 5, mood = "Grumpy" },
	Present = { chance = 1, cooldown = 0, mood = "Puzzled" },
	Pop = { chance = 0.4, cooldown = 10, mood = "Happy" },
	Topple = { chance = 1, cooldown = 30, mood = "Smug" },
	Dark = { chance = 0.9, cooldown = 3, mood = "Smug" },
	CandleOut = { chance = 0.8, cooldown = 5, mood = "Grumpy" },
	AllOut = { chance = 1, cooldown = 3, mood = "Grumpy" },
	Friend = { chance = 0.5, cooldown = 6, mood = "Smug" },
	Smash = { chance = 0.6, cooldown = 8, mood = "Grumpy" },
	Tipped = { chance = 0.7, cooldown = 12, mood = "Grumpy" },
	Floor = { chance = 0.7, cooldown = 0, mood = "Grumpy", priority = true },
	Win = { chance = 1.0, cooldown = 0, mood = "Happy", priority = true },
	Idle = { chance = 0.6, cooldown = 22, mood = "Grumpy" },
	ResetSpam = { chance = 1.0, cooldown = 20, mood = "Puzzled", priority = true },
	Returning = { chance = 1.0, cooldown = 0, mood = "Smug" },
} :: { [string]: { chance: number, cooldown: number, mood: string, priority: boolean? } }

export type Picker = typeof(setmetatable({} :: {
	lines: { [string]: { string } },
	rng: Random,
	bags: { [string]: { string } },
	last: { [string]: string },
	lastAt: { [string]: number },
	quietUntil: number,
}, Lines))

function Lines.new(lines: { [string]: { string } }, rng: Random): Picker
	return setmetatable({
		lines = lines,
		rng = rng,
		bags = {},
		last = {},
		lastAt = {},
		quietUntil = -math.huge,
	}, Lines)
end

function Lines.pick(self: Picker, cat: string): string?
	local all = self.lines[cat]
	if not all or #all == 0 then
		return nil
	end
	local bag = self.bags[cat]
	if not bag or #bag == 0 then
		bag = table.clone(all)
		for i = #bag, 2, -1 do
			local j = self.rng:NextInteger(1, i)
			bag[i], bag[j] = bag[j], bag[i]
		end
		-- a fresh bag never starts with the line that ended the last one
		if #bag > 1 and bag[#bag] == self.last[cat] then
			bag[#bag], bag[1] = bag[1], bag[#bag]
		end
		self.bags[cat] = bag
	end
	local line = table.remove(bag) :: string
	self.last[cat] = line
	return line
end

function Lines.want(self: Picker, cat: string, now: number, force: boolean?): (string?, string)
	local rule = Lines.Rules[cat] or { chance = 0.5, cooldown = 5, mood = "Grumpy" }
	if now < self.quietUntil and not rule.priority then
		return nil, rule.mood
	end
	if not force then
		local at = self.lastAt[cat]
		if at and now - at < rule.cooldown then
			return nil, rule.mood
		end
		if self.rng:NextNumber() >= rule.chance then
			-- staying quiet also uses up the moment: the next try of this category waits its cooldown too
			self.lastAt[cat] = now
			return nil, rule.mood
		end
	end
	local line = self:pick(cat)
	if line then
		self.lastAt[cat] = now
	end
	return line, rule.mood
end

function Lines.spoke(self: Picker, now: number, dur: number)
	self.quietUntil = now + dur + Lines.Gap
end

return Lines
