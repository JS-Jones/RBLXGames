--!strict
--[[
	Poke: what a poke on Mortimer does (decision 11b, design/audio.md "Pokes"). PURE: no services, no Instances.
	Pokes never touch the physics: the caller only plays sounds, a face and a wobble of the poked body part.

	Poke.kindOf(name): string?           a poke category ("Belly", "Muzzle", "Hat", "Tusk", "Foot", "Head") from the
	                                     part's Poke attribute or its name (Mortimer's parts or the stand-in's)
	Poke.new(): Poker
	poker:hit(name, now): Result?        nil = not a body part. Result = {
		kind, ignored (he's sulking after a raspberry: no sound, no face, only a small wobble),
		sound: string? (AudioIds.Poke name), huff: number? (1..3, after the part sound), raspberry: boolean,
		face: string (Theme.Walrus.Expressions), faceFor: number (s), wobble: number (0..1), streak }
	A streak = pokes less than Poke.StreakGap apart. Pokes 2, 4 and 6 of a streak add Huff 1, 2, 3; poke 7 is the
	Raspberry, then the streak resets and he ignores pokes for Poke.Ignore seconds after it.
]]

local Poke = {}
Poke.__index = Poke

Poke.StreakGap = 1.2
Poke.Ignore = 3.0
Poke.RaspberryLen = 2.7

local KIND_BY_NAME: { [string]: string } = {
	Belly = "Belly", Body = "Belly", Torso = "Belly", Jumper = "Belly",
	Muzzle = "Muzzle", Moustache = "Muzzle", Snout = "Muzzle", Nose = "Muzzle",
	Hat = "Hat", Bobble = "Hat",
	Tusk = "Tusk", TuskL = "Tusk", TuskR = "Tusk",
	Foot = "Foot", ShinL = "Foot", ShinR = "Foot", FootL = "Foot", FootR = "Foot", ThighL = "Foot", ThighR = "Foot",
	Head = "Head", EyeL = "Head", EyeR = "Head",
}

-- sound and face per part (the Head has no sound of its own: he just hmphs)
Poke.Parts = {
	Belly = { sound = "BellyBoing", face = "NearMiss", wobble = 1.0 },
	Muzzle = { sound = "NoseHonk", face = "Smash", wobble = 0.8 },
	Hat = { sound = "HatSqueak", face = "Tipped", wobble = 1.0 },
	Tusk = { sound = "TuskTing", face = "Bend", wobble = 0.6 },
	Foot = { sound = "FootGiggle", face = "Win", wobble = 0.9 },
	Head = { voice = "Hmph", face = "Sulk", wobble = 0.5 },
} :: { [string]: { sound: string?, voice: string?, face: string, wobble: number } }

export type Result = {
	kind: string,
	ignored: boolean,
	sound: string?,
	voice: string?,
	huff: number?,
	raspberry: boolean,
	face: string,
	faceFor: number,
	wobble: number,
	streak: number,
}

export type Poker = typeof(setmetatable({} :: {
	streak: number,
	lastAt: number,
	ignoreUntil: number,
	total: number,
}, Poke))

function Poke.kindOf(name: string): string?
	return KIND_BY_NAME[name]
end

function Poke.new(): Poker
	return setmetatable({ streak = 0, lastAt = -math.huge, ignoreUntil = -math.huge, total = 0 }, Poke)
end

function Poke.hit(self: Poker, name: string, now: number): Result?
	local kind = Poke.kindOf(name)
	if not kind then
		return nil
	end
	local info = Poke.Parts[kind]
	if now < self.ignoreUntil then
		return {
			kind = kind, ignored = true, sound = nil, voice = nil, huff = nil, raspberry = false, face = "Sulk",
			faceFor = 0, wobble = info.wobble * 0.4, streak = self.streak,
		}
	end
	self.streak = if now - self.lastAt < Poke.StreakGap then self.streak + 1 else 1
	self.lastAt = now
	self.total += 1
	local r: Result = {
		kind = kind, ignored = false, sound = info.sound, voice = info.voice, huff = nil, raspberry = false,
		face = info.face, faceFor = 0.9, wobble = info.wobble, streak = self.streak,
	}
	if self.streak >= 7 then
		r.sound, r.voice = nil, nil
		r.raspberry = true
		r.face = "Strain"
		r.faceFor = Poke.RaspberryLen
		self.streak = 0
		self.ignoreUntil = now + Poke.RaspberryLen + Poke.Ignore
	elseif self.streak % 2 == 0 then
		r.huff = self.streak // 2
		r.face = "Sulk"
		r.faceFor = 1.2
	end
	return r
end

return Poke
