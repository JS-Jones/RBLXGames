--!strict
-- 40_show: the client show (ui-engineer). Line picking and silence, gibberish syllable timing, poke streaks, the HUD
-- on five screens, and a scripted session of every event through Show with a real room and Mortimer: no errors,
-- the right faces, the win card, no physics touched.
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Content = require(RS.Shared.Content)
local AudioIds = require(RS.Shared.AudioIds)
local Config = require(RS.Shared.Config)
local HudLayout = require(RS.Lib.Kit.UI.HudLayout)
local TalkPlan = require(Client.Show.TalkPlan)
local Lines = require(Client.Show.Lines)
local Poke = require(Client.Show.Poke)
local HudSlots = require(Client.HudSlots)

local VOICE = AudioIds.Voice.Mortimer

test("lines: shuffled bags, never twice in a row, every line before a repeat", function()
	local p = Lines.new(Content.Lines, Random.new(3))
	local n = #Content.Lines.Smash
	local seen: { [string]: boolean } = {}
	local last = ""
	for i = 1, n * 6 do
		local l = p:pick("Smash") :: string
		expect(l ~= last, "same line twice in a row: " .. l)
		last = l
		if i <= n then
			expect(not seen[l], "repeat before the bag emptied: " .. l)
			seen[l] = true
		end
	end
	expect(p:pick("NoSuchCategory") == nil, "unknown category gives nil")
end)

test("lines: about half of all events get no line, with silence between lines", function()
	local p = Lines.new(Content.Lines, Random.new(11))
	local rng = Random.new(5)
	local cats = { "Hooked", "Smash", "Tipped", "NearMiss", "LongDrag", "Floor", "Idle", "Hooked", "Smash" }
	local now, events, said, lastEnd = 0, 0, 0, -100
	for _ = 1, 400 do
		now += rng:NextNumber(1.5, 9)
		local cat = cats[rng:NextInteger(1, #cats)]
		events += 1
		local line, mood = p:want(cat, now)
		expect(type(mood) == "string", "a mood")
		if line then
			said += 1
			if not (Lines.Rules[cat] and Lines.Rules[cat].priority) then
				expect(now >= lastEnd + Lines.Gap - 1e-6, "an ordinary line broke the silence gap")
			end
			p:spoke(now, 2)
			lastEnd = now + 2
		end
	end
	local share = said / events
	print(string.format("lines: %d of %d events (%.0f%%)", said, events, share * 100))
	expect(share > 0.3 and share < 0.65, string.format("share of events with a line %.2f", share))
	local q = Lines.new(Content.Lines, Random.new(1))
	expect(q:want("Win", 0, true) ~= nil, "a forced win line is said")
	q:spoke(0, 2)
	expect(q:want("Win", 1, true) ~= nil, "priority lines ignore the silence gap")
	expect(q:want("Smash", 1, true) == nil, "ordinary lines wait for silence")
end)

test("talk: syllables per audio.md (count, same line same syllables, pace, breaths, mouth)", function()
	local line = "The table panicked."
	local a = TalkPlan.plan(line, "Grumpy", VOICE, Random.new(1))
	local b = TalkPlan.plan(line, "Grumpy", VOICE, Random.new(99))
	local letters = #TalkPlan.letters(line)
	expect(#a.syl == math.max(2, math.floor(letters / 2 + 0.5)), "count = letters / 2")
	for i, s in a.syl do
		expect(s.index == b.syl[i].index, "the same line picks the same syllables")
		expect(s.index >= 1 and s.index <= #VOICE.Syllables, "index in range")
		expect(s.dur > 0.04 and s.dur < 0.3, "syllable length " .. s.dur)
		if i > 1 then
			expect(s.t >= a.syl[i - 1].t + a.syl[i - 1].dur, "syllables never overlap")
		end
	end
	-- pace: about 5.5 syllables a second (4 to 7.5 across moods)
	for mood in VOICE.Talk.Moods do
		local p = TalkPlan.plan("Forty years of waiting. I can wait.", mood, VOICE, Random.new(4))
		local last = p.syl[#p.syl]
		local rate = #p.syl / (last.t + last.dur)
		expect(rate > 4 and rate < 7.5, string.format("%s pace %.2f syllables/s", mood, rate))
	end
	-- long lines are capped; a comma or full stop adds a breath
	local long = TalkPlan.plan(string.rep("abcdefgh ", 12), "Happy", VOICE, Random.new(2))
	expect(#long.syl == TalkPlan.MaxSyl, "max 24 syllables")
	local plain = TalkPlan.plan("Crash moving on", "Smug", VOICE, Random.new(7))
	local comma = TalkPlan.plan("Crash. Moving on", "Smug", VOICE, Random.new(7))
	local pl, cl = plain.syl[#plain.syl], comma.syl[#comma.syl]
	expect(cl.t + cl.dur > pl.t + pl.dur + 0.06, "the full stop adds a breath")
	-- the muzzle opens on each syllable and shuts between them
	local s1 = a.syl[1]
	expect(TalkPlan.mouth(a, s1.t + 0.01) > 0.8, "open at a syllable's start")
	expect(TalkPlan.mouth(a, s1.t + s1.dur * 0.99) < 0.1, "shut at its end")
	expect(TalkPlan.mouth(a, a.total + 1) == 0, "shut after the line")
	-- moods: questions rise at the end, grumpy lines fall
	local up, down = 0, 0
	for seed = 1, 30 do
		local pz = TalkPlan.plan(line, "Puzzled", VOICE, Random.new(seed), true)
		local gr = TalkPlan.plan(line, "Grumpy", VOICE, Random.new(seed))
		up += pz.syl[#pz.syl].speed
		down += gr.syl[#gr.syl].speed
	end
	expect(up > down, "puzzled endings rise above grumpy ones")
	local pz = TalkPlan.plan(line, "Puzzled", VOICE, Random.new(1), true)
	expect(pz.tail == "HmQuestion" and pz.total > pz.tailAt, "puzzled lines end on HmQuestion")
end)

test("pokes: huffs on 2, 4, 6, the raspberry on 7, then he ignores pokes", function()
	local p = Poke.new()
	expect(p:hit("Chair", 0) == nil, "not a body part")
	expect(Poke.kindOf("Moustache") == "Muzzle" and Poke.kindOf("ShinL") == "Foot" and Poke.kindOf("Body") == "Belly", "names map to kinds")
	local t = 10
	local huffs = {}
	local r: any
	for i = 1, 7 do
		r = p:hit(if i % 2 == 0 then "Belly" else "Hat", t)
		expect(r and not r.ignored, "poke " .. i .. " counts")
		if r.huff then
			huffs[i] = r.huff
		end
		t += 0.5
	end
	expect(huffs[2] == 1 and huffs[4] == 2 and huffs[6] == 3 and huffs[1] == nil and huffs[3] == nil, "huffs on 2, 4, 6 in order")
	expect(r.raspberry and r.sound == nil and r.face == "Strain", "poke 7 is the raspberry")
	local ig = p:hit("Belly", t) :: any
	expect(ig.ignored and ig.sound == nil, "ignored right after the raspberry")
	local back = p:hit("Belly", t + Poke.RaspberryLen + Poke.Ignore + 0.1) :: any
	expect(not back.ignored and back.streak == 1 and back.sound == "BellyBoing", "after the sulk a new streak starts")
	local slow = Poke.new()
	for i = 1, 10 do
		local s = slow:hit("Foot", i * 1.5) :: any
		expect(s.huff == nil and not s.raspberry and s.sound == "FootGiggle", "slow pokes never huff")
	end
	for kind, info in Poke.Parts do
		expect(info.sound == nil or (AudioIds.Poke :: any)[info.sound] ~= nil, kind .. " sound exists in AudioIds")
	end
end)

test("hud: no overlaps on five screens, touch targets >= 44 px", function()
	local problems = HudLayout.check(HudSlots.slots, HudSlots.Opts)
	expect(#problems == 0, table.concat(problems, "; "))
	for _, s in HudSlots.slots do
		if s.name == "Reset" or s.name == "Sound" then
			expect(s.w >= 44 and s.h >= 44 and (not s.phone or (s.phone.w >= 44 and s.phone.h >= 44)), s.name .. " >= 44 px")
		end
	end
	-- nothing over the GRAB button (App: 120 px, 24 px from the right, 30 px from the bottom) or the middle band
	for _, d in HudLayout.Devices do
		local L = HudLayout.compute(HudSlots.slots, d.w, d.h, { touch = d.touch, small = d.small })
		local grab = { x = d.w - 144, y = d.h - 150, w = 120, h = 120 }
		for name, r in L.rects do
			expect(not HudLayout.hits(r, grab), d.name .. ": " .. name .. " covers GRAB")
			if name ~= "Subtitle" then
				expect(r.y + r.h <= d.h * 0.42, d.name .. ": " .. name .. " reaches into the action band")
			end
		end
	end
end)

test("scripted session: every event through Show with Mortimer, no errors, faces and the win card", function()
	local Session = require(RS.Shared.Sim.Session)
	local Looks = require(RS.Shared.Sim.Looks)
	local Mortimer = require(RS.Shared.Models.Mortimer)
	local Show = require(Client.Show)
	Looks.body = function(_n: string, parent: Instance): any
		return Mortimer.Build(parent)
	end
	local old = workspace:FindFirstChild("Play")
	if old then
		old:Destroy()
	end
	local s = Session.new(workspace, Config, "Mortimer")
	local events = {}
	s.onEvent = function(k: string)
		table.insert(events, k)
	end
	local gui = Instance.new("ScreenGui")
	local resets = 0
	local loaded = {}
	local AppStub: any = { progress = { unlocked = 1, levels = {} }, onProgress = nil }
	AppStub.LoadLevel = function(n: number): boolean
		if n > AppStub.progress.unlocked then
			return false
		end
		table.insert(loaded, n)
		s:LoadLevel(n)
		return true
	end
	Show.Start({ session = s, gui = gui, seed = 7, App = AppStub, reset = function()
		resets += 1
		s:Reset()
	end })
	local pk = Show.picker()
	expect(pk ~= nil, "the level picker is built")
	expect(#pk.rows == math.max(1, require(RS.Shared.Sim.Levels).Count), "one row per level")
	expect(Show.winHold == math.huge, "App never auto-resets a win")
	local function run(sec: number)
		for _ = 1, math.floor(sec * 30) do
			Show.step(1 / 30)
		end
	end
	local cakeCF = (s:Cake() :: BasePart).CFrame
	run(3)
	local fork = s:Find("Fork") :: Model
	s.onEvent("grab", fork)
	run(0.5)
	s.onEvent("hook", "rail")
	run(1)
	s.onEvent("smash", { kind = "Teacup", pos = Vector3.zero })
	run(0.2)
	expect(Show.state.face == "Smash", "smash face, got " .. Show.state.face)
	run(2)
	s.onEvent("spear", s:Cake())
	run(1)
	for _ = 1, 3 do
		s.onEvent("wobble", 9)
		run(0.1)
		expect(Show.state.face == "Bend", "wobble: worried face every time, got " .. Show.state.face)
		run(0.5)
	end
	s.onEvent("fling", 20)
	run(0.2)
	expect(Show.state.face == "NearMiss", "fling: horrified face, got " .. Show.state.face)
	run(2)
	-- pokes: every part, then a fast streak to the raspberry
	local parts = { "Belly", "Muzzle", "Hat", "Tusk", "Foot", "Head" }
	for i, n in parts do
		s:Poke(n, s.body.model:GetPivot().Position)
		run(if i < #parts then 1.5 else 0.2)
	end
	for _ = 1, 7 do
		s:Poke("Belly", s.body.model:GetPivot().Position)
		run(0.3)
	end
	expect(Show.state.face == "Strain", "raspberry face, got " .. Show.state.face)
	run(3)
	expect(((s:Cake() :: BasePart).CFrame.Position - cakeCF.Position).Magnitude < 0.5, "pokes and faces never move the cake")
	s.onEvent("lost", nil)
	run(0.3)
	expect(Show.state.face == "Floor", "floor face, got " .. Show.state.face)
	run(2)
	local tries = Show.state.tries
	s:Reset()
	run(1)
	expect(Show.state.tries == tries + 1, "a reset adds a try to the log")
	s.onEvent("autofix", nil)
	s:Reset()
	run(0.5)
	expect(Show.state.tries == tries + 1, "a quiet safety-net reset is not a try")
	-- the first scene flows straight into the next one, no card
	AppStub.progress.unlocked = 3
	s.state = "won"
	s.onEvent("won", nil)
	run(2.5)
	expect(Show.state.face == "Win" and Show.state.win ~= true, "win face, no card")
	run(1.5)
	expect(s.level == 2, "on to the telephone by itself")
	-- every other scene leads on by itself too: the camera travels, by way of a friend if the story says so
	local Travel = require(Client.Show.Travel)
	AppStub.progress.unlocked = 15
	local function travel(limit: number, until_: () -> boolean): number
		for i = 1, limit * 30 do
			Show.step(1 / 30)
			Travel.Step(1 / 30)
			if until_() then
				return i / 30
			end
		end
		return limit
	end
	for n = 2, 14 do
		if s.level ~= n then
			s:LoadLevel(n)
		end
		s.medals = { served = true, tidy = true, steady = false, sneaky = false }
		s.state = "won"
		s.onEvent("won", nil)
		local visited: string? = nil
		local dark = 0
		local took = travel(30, function()
			visited = visited or s.visiting
			dark = math.max(dark, Travel.dark)
			return s.level == n + 1 and not Travel.active
		end)
		local st = Content.Story[n]
		expect(s.level == n + 1 and s.state == "play", "scene " .. n .. " leads on")
		expect(visited == (if st.Visit then st.Caller else nil), "scene " .. n .. " visits " .. tostring(visited))
		expect(took < 22, string.format("scene %d: %.0f s", n, took))
		expect(Show.state.win ~= true, "no card")
	end
	-- the end of the day is the start of the same one
	s.medals = { served = true, tidy = false, steady = false, sneaky = false }
	s.state = "won"
	s.onEvent("won", nil)
	travel(50, function()
		return s.level == 1 and not Travel.active
	end)
	expect(s.level == 1, "same time tomorrow")
	-- the secret ending: every True Lazy stamp, and scene 1 rings before the cake
	local Ending = require(Client.Show.Ending)
	expect(not Ending.Ready({ levels = { ["1"] = { sneaky = true } } }), "one stamp isn't enough")
	local all: any = { unlocked = 15, levels = {} }
	for n = 1, 15 do
		all.levels[tostring(n)] = { served = true, sneaky = true }
	end
	expect(Ending.Ready(all), "all of them are")
	AppStub.progress = all
	s:LoadLevel(1)
	travel(30, function()
		if s.act then
			s:SetInput(Vector3.zero, true)
			s:StepAct(1 / 30)
			s:PoseBody()
		end
		return s.act ~= nil and s.act.up >= 1
	end)
	expect(s.act and s.act.up >= 1 and #s.guests == 5, "he got up")
	local head = s.body.mouth.Y
	travel(60, function()
		if s.act then
			s:StepAct(1 / 30)
		end
		return s.level == 1 and s.visiting == nil and not Travel.active
	end)
	expect(s.visiting == nil and s.state == "play" and s.body.mouth.Y < head - 1.5, "and sat down again, because he likes it")
	AppStub.progress = { unlocked = 15, levels = {} }
	-- an act's events through the show
	for kind in require(Client.Show.Deeds).Map do
		Show.event("act", { kind = kind, data = if kind == "friend" then "Pip" else 1 })
		run(0.1)
	end
	local deeds = require(Client.Show.Deeds)
	local Sound = require(Client.Show.Sound)
	for kind, d in deeds.Map do
		expect(d.sfx == nil or Sound.Has(d.sfx), kind .. ": sound " .. tostring(d.sfx))
		expect(d.say == nil or (Content.Lines :: any)[d.say] ~= nil and Lines.Rules[d.say] ~= nil, kind .. ": lines " .. tostring(d.say))
	end
	for name in deeds.Loops(nil) do
		expect(Sound.Has(name), "loop " .. name)
	end
	-- idle: bored after 20 s without input
	s.state = "play"
	run(22)
	expect(Show.state.face == "Bored" or Show.state.face == "Win", "bored or still in the win moment, got " .. Show.state.face)
	expect(Show.state.lines >= 2, "some lines were said (seed 7): " .. Show.state.lines)
	-- the picker: progress arrives, padlocks open, medals show, loading closes it and names the level
	AppStub.progress = { unlocked = 2, levels = { ["1"] = { served = true, tidy = false, steady = true, sneaky = false } } }
	if AppStub.onProgress then
		AppStub.onProgress(AppStub.progress)
	end
	if #pk.rows >= 2 then
		expect(not pk.rows[2].lock.Visible, "level 2 unlocked")
		expect(pk.rows[1].dots[1].BackgroundTransparency == 0 and pk.rows[1].dots[2].BackgroundTransparency > 0.5, "medals earned show, others faint")
	end
	if #pk.rows >= 3 then
		expect(pk.rows[3].lock.Visible, "level 3 padlocked")
	end
	pk:Toggle()
	expect(pk.open, "the picker opens")
	s:LoadLevel(1)
	expect(Show.nextLevel() == 2, "the win card offers the next open level")
	expect(AppStub.LoadLevel(2), "level 2 loads")
	run(0.3)
	expect(not pk.open and Show.state.level == 2 and Show.state.tries == 1, "a load closes the picker, a fresh log")
	expect(table.find(events, "poke") ~= nil, "App's own handler still gets the events")
	print(string.format("show: %d events, %d lines, tries %d", Show.state.events, Show.state.lines, Show.state.tries))
	s:Destroy()
	Looks.body = nil
end)
