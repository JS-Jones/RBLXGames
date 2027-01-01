--!strict
--[[
	Deeds: what each act event looks and sounds like (Sim/Acts tell them: onEvent("act", { kind, data })). PURE data.
	Deeds[kind] = { sfx, volume, speed, face, secs, say, voice, shake, force }      every field optional
	Deeds.Loops(act): { [string]: number }      loop name -> volume now (the reel, the blower, the castors, the cat's feet)
]]
local Deeds = {} :: any

Deeds.Map = {
	-- the line
	cast = { sfx = "LineCast", face = "Strain", secs = 0.6, say = "Cast" },
	miss = { sfx = "ForkTap", volume = 0.4, face = "NearMiss", secs = 0.9, say = "Missed2" },
	hooked = { sfx = "HookSet", face = "Grab", secs = 1, shake = 0.04 },
	reeled = { sfx = "CurtainSwish", face = "Win", secs = 1.3, say = "Reeled" },
	-- the cat
	leap = { sfx = "HatSqueak", speed = 1.5, volume = 0.3 },
	pounce = { sfx = "CatPounce", shake = 0.05 },
	nap = { sfx = "CatMew", volume = 0.4, speed = 0.8, face = "Bored", secs = 1.5, say = "CatNap" },
	catwake = { sfx = "CatMew", volume = 0.5 },
	stare = { face = "Tipped", secs = 3, say = "CatStare", force = true },
	stuck = { sfx = "CatMew", speed = 1.2, volume = 0.5, say = "CatStuck" },
	tempted = { sfx = "CatMew", speed = 1.3, volume = 0.5 },
	catbonk = { sfx = "BookThud", speed = 1.5, volume = 0.5, face = "NearMiss", secs = 0.8, say = "CatBonk" },
	toyin = { sfx = "ToyIn", face = "Win", secs = 1, say = "ToyIn" },
	tinysock = { sfx = "HatSqueak", speed = 1.7, volume = 0.5, face = "Bored", secs = 1.2, say = "TinySock" },
	-- the chair on wheels
	puff = { face = "Strain", secs = 0.5, say = "Puff" },
	bump = { sfx = "TableThud", shake = 0.18, face = "NearMiss", secs = 1, say = "Bump" },
	fell = { sfx = "TableThud", shake = 0.3, face = "Floor", secs = 2, say = "Fell" },
	up = { sfx = "ResetWhoosh", speed = 1.3, volume = 0.5, say = "Upright" },
	stop = { sfx = "KeepsakeChime", face = "Win", secs = 1.2, say = "Parked" },
	woke = { sfx = "HatSqueak", speed = 0.7, face = "NearMiss", secs = 1.4, say = "Woke" },
	tucked = { sfx = "KeepsakeChime", volume = 0.4, say = "Tucked" },
	-- the bunting
	loop = { sfx = "HookSet", volume = 0.5 },
	loopdrop = { sfx = "HatSqueak", face = "NearMiss", secs = 0.9, say = "LoopDrop" },
	loopback = { sfx = "CupSetDown", volume = 0.3 },
	hung = { sfx = "KeepsakeChime", face = "Win", secs = 1, say = "Hung" },
	-- the tea
	drop = { sfx = "CupRattle", volume = 0.4 },
	cup = { sfx = "CupSetDown", face = "Grab", secs = 0.7, say = "Cup" },
	spill = { sfx = "ChinaSmash", volume = 0.6, shake = 0.08, face = "Smash", secs = 1, say = "Spill" },
	tea = { sfx = "TrainToot", volume = 0.5 },
	-- the present
	breath = { sfx = "HatSqueak", speed = 0.6, volume = 0.35, say = "Breath" },
	note = { sfx = "HighNote", shake = 0.12, face = "Bend", secs = 0.8 },
	steady = { sfx = "RopeCreak", volume = 0.5, face = "Grab", secs = 0.8 },
	tired = { voice = "Strain1", face = "Strain", secs = 1 },
	yanked = { sfx = "RopeCreak", speed = 1.5, shake = 0.2, face = "Smash", secs = 1.4, say = "Yanked" },
	singed = { sfx = "CandlePuff", face = "Smash", secs = 1.4, say = "Singed" },
	boop = { sfx = "HatSqueak", face = "NearMiss", secs = 0.9 },
	present = { sfx = "TableThud", speed = 1.3, volume = 0.5, face = "Win", secs = 1.5, say = "Present" },
	-- the corks
	pop = { sfx = "CorkPop", shake = 0.05, face = "Win", secs = 0.5, say = "Pop" },
	bounce = { sfx = "ForkTap", volume = 0.25 },
	switch = { sfx = "SwitchClick", say = "Dark", shake = 0.03 },
	topple = { sfx = "BookTopple" },
	-- the candles
	candle = { sfx = "CandlePuff", face = "NearMiss", secs = 1, say = "CandleOut" },
	out = { sfx = "CandlePuff", face = "Floor", secs = 1.5, say = "AllOut" },
	friend = { sfx = "PartyBlower", volume = 0.5, face = "Win", secs = 1, say = "Friend" },
}

function Deeds.Loops(act: any): { [string]: number }
	local out = { LineReel = 0, Blower = 0, CastorRoll = 0, CatPatter = 0, CatPurr = 0, Snore = 0 }
	if not act then
		return out
	end
	if act.mode == "reel" and act.tension and act.tension > 0.05 then
		out.LineReel = 0.25 + 0.35 * act.tension
	end
	local c = act.castor
	if c then
		out.Blower = if c.blowing ~= 0 then 0.6 else 0
		out.CastorRoll = math.clamp(math.abs(c.v) / 9, 0, 0.6)
	end
	local cat = act.cat
	if type(cat) == "table" and cat.state then
		out.CatPatter = if cat.state == "run" then 0.5 else 0
		out.CatPurr = if cat.state == "nap" then 0.5 else 0
	end
	if act.wake then
		out.Snore = 0.5 * (1 - act.wake)
	end
	return out
end

return Deeds
