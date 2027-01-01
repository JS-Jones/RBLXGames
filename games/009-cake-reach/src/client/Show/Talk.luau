--!strict
--[[
	Talk: Mortimer speaking a subtitle as gibberish (decision 11a), syllable by syllable, with his muzzle and brows
	moving along (body:SetTalk). One line at a time: he never talks over himself.

	Talk.new(sound, getBody, rng): Talker
	talker:Say(line, mood, interrupt?): number?   starts the line, returns its spoken length (nil = busy; interrupt
	                                              cuts the current line instead)
	talker:Busy(): boolean
	talker:Stop()
	talker:Step(dt)                               every frame: plays due syllables and moves the muzzle
	talker.flap: number                           extra muzzle flap (0..1) the caller may set, e.g. a raspberry
]]

local TalkPlan = require(script.Parent.TalkPlan)

local Talk = {}
Talk.__index = Talk

export type Talker = typeof(setmetatable({} :: {
	sound: any,
	getBody: () -> any,
	rng: Random,
	plan: TalkPlan.Plan?,
	t: number,
	nextSyl: number,
	tailDone: boolean,
	flap: number,
	shown: number,
	pitch: number,
	offstage: boolean, -- a voice on the telephone: the one in the chair keeps his mouth shut
}, Talk))

function Talk.new(sound: any, getBody: () -> any, rng: Random): Talker
	return setmetatable({
		sound = sound,
		getBody = getBody,
		rng = rng,
		plan = nil,
		t = 0,
		nextSyl = 1,
		tailDone = false,
		flap = 0,
		shown = 0,
		pitch = 1,
		offstage = false,
	}, Talk)
end

function Talk.Busy(self: Talker): boolean
	return self.plan ~= nil
end

function Talk.Stop(self: Talker)
	self.plan = nil
end

function Talk.Say(self: Talker, line: string, mood: string, interrupt: boolean?): number?
	if self.plan and not interrupt then
		return nil
	end
	-- grumpy lines trail off into a mumble only now and then; puzzled and smug lines always get their ending
	local tail = mood ~= "Grumpy" or self.rng:NextNumber() < 0.4
	local plan = TalkPlan.plan(line, mood, self.sound.voice, self.rng, tail)
	self.plan = plan
	self.t = 0
	self.nextSyl = 1
	self.tailDone = false
	return plan.total
end

function Talk.Step(self: Talker, dt: number)
	local plan = self.plan
	local open = 0
	if plan then
		self.t += dt
		while self.nextSyl <= #plan.syl and plan.syl[self.nextSyl].t <= self.t do
			local s = plan.syl[self.nextSyl]
			self.sound.Syllable(s.index, s.speed * self.pitch)
			self.nextSyl += 1
		end
		if plan.tail and not self.tailDone and self.t >= plan.tailAt then
			self.tailDone = true
			self.sound.Play(plan.tail)
		end
		open = TalkPlan.mouth(plan, self.t)
		if self.t >= plan.total then
			self.plan = nil
		end
	end
	open = math.max(open, self.flap)
	-- ease the muzzle so it flaps rather than snaps
	self.shown += (open - self.shown) * math.min(1, dt * 30)
	local body = self.getBody()
	if body and type(body.SetTalk) == "function" then
		pcall(body.SetTalk, body, if self.offstage then 0 else self.shown)
	end
end

return Talk
