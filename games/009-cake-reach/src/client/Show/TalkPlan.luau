--!strict
--[[
	TalkPlan: turns a subtitle into gibberish syllables (design/audio.md "Talking", decision 11a). PURE: no services,
	no Instances, so QA tests it headlessly.

	TalkPlan.plan(line, moodName, voice, rng): Plan
		voice = AudioIds.Voice.<Name> (uses SyllableNames, Talk.Base, Talk.Moods); rng = Random
		Plan = { syl = { { t, index, speed, dur } }, total, mood, tail: string?, tailAt: number }
		t = start time (s), index = 1..20 into voice.Syllables, speed = PlaybackSpeed, dur = clip length / speed.
		The same line picks the same syllables every time (pitch wobble is random).
	TalkPlan.mouth(plan, t): number   0..1 how open the muzzle is at time t (open on each syllable, shut by 60%)
	TalkPlan.Lengths                  clip length in seconds per syllable name (from audio/manifest.json)
	TalkPlan.TailLen                  length of the tail clips (HmQuestion, MumbleTrail, MmHm)
]]

local TalkPlan = {}

TalkPlan.Lengths = {
	Buh = 0.09, Muh = 0.1, Hrm = 0.18, Woh = 0.12, Nuh = 0.09, Blub = 0.17, Wup = 0.13, Fweh = 0.175, Bah = 0.08,
	Mop = 0.14, Hub = 0.17, Nnh = 0.12, Gluh = 0.124, Pff = 0.122, Wom = 0.15, Dah = 0.08, Bwa = 0.12, Mumf = 0.18,
	Oof = 0.16, Hnn = 0.14,
} :: { [string]: number }

TalkPlan.TailLen = 0.6
TalkPlan.MaxSyl = 24
TalkPlan.Breath = 0.1

-- the clip that ends a line of each mood (nil = none); Grumpy trails off only sometimes (the caller decides)
TalkPlan.Tails = { Puzzled = "HmQuestion", Smug = "MmHm", Grumpy = "MumbleTrail" } :: { [string]: string }

export type Syl = { t: number, index: number, speed: number, dur: number }
export type Plan = { syl: { Syl }, total: number, mood: string, tail: string?, tailAt: number }

function TalkPlan.letters(line: string): string
	return (string.gsub(string.lower(line), "[^a-z]", ""))
end

function TalkPlan.plan(line: string, moodName: string, voice: any, rng: Random, withTail: boolean?): Plan
	local talk = voice.Talk or {}
	local moods = talk.Moods or {}
	local mood = moods[moodName] or moods.Grumpy or { Speed = 1, Spread = 2, Gap = 0.045, EndFall = 1 }
	local base = talk.Base or 1
	local names: { string } = voice.SyllableNames or {}
	local nNames = math.max(#names, 1)
	local letters = TalkPlan.letters(line)
	local n = #letters
	local count = math.clamp(math.max(2, math.floor(n / 2 + 0.5)), 2, TalkPlan.MaxSyl)
	-- breaths: after each comma or full stop inside the line, and at the middle of lines over 14 letters
	local breaths: { [number]: boolean } = {}
	local seen = 0
	local trimmed = string.gsub(line, "[%s%p]+$", "")
	for i = 1, #trimmed do
		local ch = string.sub(trimmed, i, i)
		if string.match(ch, "%a") then
			seen += 1
		elseif string.match(ch, "[,%.;:!%?]") and seen > 0 then
			breaths[math.clamp(math.floor(seen / 2 + 0.5), 1, count - 1)] = true
		end
	end
	if n > 14 then
		local mid = math.floor(count / 2)
		if not (breaths[mid - 1] or breaths[mid] or breaths[mid + 1]) then
			breaths[mid] = true
		end
	end
	local syl: { Syl } = {}
	local t = 0
	for i = 1, count do
		local pos = math.clamp(2 * i, 1, math.max(n, 1))
		local b = if n > 0 then string.byte(letters, pos) else 98
		local index = (b * 7 + i) % nNames + 1
		local semis = rng:NextNumber(-mood.Spread / 2, mood.Spread / 2) - 1.5 * i / count
		if i == count then
			semis -= mood.EndFall or 0
		end
		local speed = base * mood.Speed * 2 ^ (semis / 12)
		local len = TalkPlan.Lengths[names[index] or ""] or 0.13
		local dur = len / speed
		table.insert(syl, { t = t, index = index, speed = speed, dur = dur })
		t += dur
		if i < count then
			t += mood.Gap * rng:NextNumber(0.5, 1.5) + (if breaths[i] then TalkPlan.Breath else 0)
		end
	end
	local tail = if withTail then TalkPlan.Tails[moodName] else nil
	local total = t
	local tailAt = t + 0.08
	if tail then
		total = tailAt + TalkPlan.TailLen
	end
	return { syl = syl, total = total, mood = moodName, tail = tail, tailAt = tailAt }
end

function TalkPlan.mouth(plan: Plan, t: number): number
	for _, s in plan.syl do
		if t >= s.t and t < s.t + s.dur then
			local k = (t - s.t) / s.dur
			if k < 0.6 then
				return 1 - 0.25 * (k / 0.6)
			end
			return 0.75 * (1 - (k - 0.6) / 0.4)
		end
	end
	if plan.tail and t >= plan.tailAt and t < plan.tailAt + TalkPlan.TailLen then
		return 0.35
	end
	return 0
end

return TalkPlan
