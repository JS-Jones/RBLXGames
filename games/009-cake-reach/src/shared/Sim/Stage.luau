--!strict
--[[
	Stage: how the day hangs together (gameplay engineer; design/acts.md, "The chain"). One room, one day: what was used stays
	lying about, and every scene is set up, in view, by the end of the one before.

	Stage.Left                     what lies about: { kind, variant?, cf, from, to }   in scenes from..to (Session.Build puts them in)
	Stage.Bridges[n]               the way from scene n to n + 1: { time, moves, cues, cam, say? }
	  move = { kind, variant?, nth?, live?, from?, to, at?, dur?, arc?, spin?, gone?, pose? }
	         live = take the prop that is already in the room (the nth of its kind), otherwise a new one comes from `from`;
	         arc = how high it hops on the way; gone = it's out of sight at the end; pose = the cat's (DayProps.PoseCat)
	  cue  = { t, sfx?, volume?, speed?, shake?, face?, secs?, lines? }
	  cam  = { { t, to, push, shift?, hold? } }     for Show/Travel: it only ever leans, it never dives
	Stage.Make(kind, variant): Model       a visual-only, anchored prop: DayProps, or a plain prop with its look
	A bridge ends exactly where the next scene begins (tests/21_chain checks every prop), so the change can't be seen.
]]
local Shared = script.Parent.Parent
local Config: any = require(Shared.Config)
local Props = require(script.Parent.Props)
local Looks = require(script.Parent.Looks)
local Z = Config.PlaneZ

local Stage = {}

local function at(x: number, y: number, z: number, turn: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(turn or 0))
end
Stage.At = at

local HX = Config.HipX
local BACK = -3.7 -- the row along the back wall where the day piles up
local HOOK = at(Config.PhoneX - 0.1, Config.PhoneY - 0.1, Z, 90)
local POCKET = at(HX + 0.9, 3.4, -2.6) -- behind him, out of sight
local BLOWER = at(11.9, 0.75, -2.9)
local SILL = CFrame.new(-1.2, 5.65, -4.5)
local LEFT, RIGHT = -15, 20
local STAND = at(Config.ForkStandX, 0, Z)
local FORK = CFrame.new(Config.ForkStandX, Config.ForkStandY + Config.ForkLen, Z) * CFrame.Angles(0, 0, math.rad(-90))
local PARK = Vector3.new(1.3, 0, BACK - Z) -- the fork and its stand, moved to the back wall
Stage.Seats = { [3] = { x = Config.ChairStop, face = 1 } } :: { [number]: { x: number, face: number } }

-- where the four socks dry on the mantel, and where they lie in the basket at the end
local function mantel(i: number): CFrame
	return at(13.6 + i * 1.0, 5.5, -4.35)
end
local function inBasket(i: number, x: number, z: number): CFrame
	return at(x - 0.9 + (i - 1) * 0.6, 0.9, z - 0.3, i * 1.3 * 57.3)
end

local CUPS = { -1.7, -0.95, -0.2, 0.55 }
local TRAY = at(12.4, 2.2, BACK)

Stage.Left = {
	{ kind = "Hatch", cf = at(32.85, 3.3, Z), from = 1, to = 15 },
	{ kind = "Photo", cf = SILL, from = 1, to = 15 },
	{ kind = "Scuttle", cf = at(20.6, 0, -3.8), from = 1, to = 14 },
	{ kind = "Candlestick", cf = at(19.0, 0, -3.3), from = 1, to = 11 },
	{ kind = "Handset", cf = HOOK, from = 3, to = 15 },
	-- the table, where the cake left it, until the wind takes it
	{ kind = "Table", cf = at(-1.2, 0.02, Z), from = 3, to = 4 },
	{ kind = "ForkStand", cf = STAND + PARK, from = 3, to = 8 },
	{ kind = "Fork", cf = FORK + PARK, from = 3, to = 8 },
	{ kind = "ForkStand", cf = STAND + PARK, from = 10, to = 14 },
	{ kind = "Fork", cf = FORK + PARK, from = 10, to = 14 },
	{ kind = "Stool", cf = at(2.0, 0, BACK), from = 1, to = 4 },
	{ kind = "Stool", cf = at(2.0, 0, BACK), from = 6, to = 8 },
	{ kind = "Stool", cf = at(2.0, 0, BACK), from = 10, to = 14 },
	{ kind = "LinenBasket", cf = at(-6.1, 0, BACK), from = 1, to = 4 },
	{ kind = "LinenBasket", cf = at(-6.1, 0, BACK), from = 6, to = 14 },
	{ kind = "ToyBox", cf = at(12.4, 0, BACK), from = 1, to = 5 },
	{ kind = "ToyBox", cf = at(12.4, 0, BACK), from = 7, to = 14 },
	{ kind = "Parcel", cf = at(30.7, 0.4, -3.3), from = 4, to = 14 },
	{ kind = "Castors", cf = at(HX, 0, Config.HipZ), from = 5, to = 14, except = 11 },
	{ kind = "Blower", cf = BLOWER, from = 5, to = 14, except = 11 },
	{ kind = "Cat", cf = at(21, 0.02, Z), from = 3, to = 3 },
	{ kind = "Book", cf = at(14.5, 0.02, Z), from = 3, to = 3 },
	{ kind = "Book", cf = at(14.7, 0.02, -4.0), from = 4, to = 14 },
	{ kind = "Biscuit", cf = at(-6.1, 0.3, BACK + 0.2), from = 4, to = 4, pose = "nap" },
	{ kind = "Biscuit", cf = at(Config.TubX, 0.3, Z - 0.2), from = 5, to = 5, pose = "nap" },
	{ kind = "Biscuit", cf = at(0.2, 0, BACK), from = 7, to = 12, pose = "nap" },
	{ kind = "Hamper", cf = at(-3.8, 1.4, BACK), from = 9, to = 14 },
	{ kind = "Hamper", cf = at(-1.8, 1.4, BACK), from = 9, to = 14 },
	{ kind = "Tray", cf = TRAY, from = 11, to = 14 },
	{ kind = "Cup", variant = 2, cf = TRAY + Vector3.new(1.6, 0, 0), from = 11, to = 14 },
	{ kind = "Mat", cf = at(16, 0.05, -2.4), from = 12, to = 14 },
	{ kind = "Beanbag", cf = at(16, 0.1, -2.4), from = 12, to = 14 },
	{ kind = "Gift", cf = at(20.4, 2.2, -1.6), from = 13, to = 14 },
} :: { any }
for i = 1, 4 do
	table.insert(Stage.Left, { kind = "Sock", variant = i, cf = mantel(i), from = 1, to = 4 })
	table.insert(Stage.Left, { kind = "Sock", variant = i, cf = inBasket(i, -6.1, BACK), from = 6, to = 14 })
	table.insert(Stage.Left, { kind = "Cup", variant = 1, cf = TRAY + Vector3.new(CUPS[i], 0, 0), from = 11, to = 14 })
end
table.insert(Stage.Left, { kind = "TinySock", cf = mantel(5), from = 1, to = 4 })

local function here(n: number, l: any): boolean
	return n >= l.from and n <= l.to and n ~= l.except
end
function Stage.LeftAt(n: number): { any }
	local out = {}
	for _, l in Stage.Left do
		if here(n, l) then
			table.insert(out, l)
		end
	end
	return out
end

-- the socks' places on the stool (Sim/Levels)
local STOOL = { Vector2.new(-0.41, 0), Vector2.new(0.41, 0), Vector2.new(-0.41, 0.6), Vector2.new(0.41, 0.6), Vector2.new(0, 1.25) }
Stage.Stool = STOOL

local function put(kind: string, t: number): any -- what was in his hand goes behind the chair
	return { kind = kind, live = true, to = POCKET, at = t, dur = 0.5, gone = true }
end
local V = Vector3.new

Stage.Bridges = {
	-- Ring Ring Ring -> Special Delivery: he hangs up, and the hatch under the phone bangs open
	[2] = {
		time = 4.6, say = true,
		moves = { { kind = "Handset", live = true, to = HOOK, at = 2.9, dur = 0.5 } },
		cues = { { t = 3.0, sfx = "PhonePickup" }, { t = 3.8, sfx = "BookThud", speed = 1.6 }, { t = 4.05, sfx = "BookThud", speed = 1.7, face = "NearMiss", secs = 1, shake = 0.05 } },
		cam = { { t = 1.6, to = V(29.5, 6.4, 1.6), push = 0.24, hold = 1.9 }, { t = 1.0, to = V(29.5, 6.4, 1.6), push = 0 } },
	},
	-- Special Delivery -> Full Blast: the last parcel bursts: wheels, and a leaf blower
	[3] = {
		time = 5.2, say = true,
		moves = {
			-- the cat has had enough of this end of the room
			{ kind = "Cat", live = true, left = true, to = at(6, 0.02, 0), at = 0.9, dur = 2.4, arc = 0.7, gone = true },
			{ kind = "Book", live = true, left = true, to = at(14.7, 0.02, -4.0), at = 1.9, dur = 0.8 },
			{ kind = "Parcel", live = true, to = at(30.7, 0.4, -3.3), at = 0.3, dur = 0.7, arc = 0.6 },
			{ kind = "Castors", from = at(30.7, 0.6, -2.6), to = at(Config.ChairStop, 0, Config.HipZ), at = 1.1, dur = 0.8, arc = 2.2, spin = 1 },
			{ kind = "Blower", from = CFrame.new(30.7, 0.8, -2.8) * CFrame.Angles(0, math.pi, 0), to = CFrame.new(Config.ChairStop + 2.6, 4.7, Z) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, 0.12), at = 2.2, dur = 0.8, arc = 1.6 },
		},
		cues = { { t = 1.0, sfx = "CorkPop", shake = 0.06 }, { t = 1.9, sfx = "HookSet", face = "NearMiss", secs = 1.2, shake = 0.08 }, { t = 3.0, sfx = "ForkPickup", face = "Win", secs = 1.4 } },
		cam = { { t = 1.2, to = V(28.5, 3.4, 0), push = 0.22, hold = 2.2 }, { t = 1.4, to = V(28.5, 3.4, 0), push = 0 } },
	},
	-- Full Blast -> Laundry Basketball: he blew the socks off the mantel as he went by. They land on the stool
	[4] = {
		time = 5.6,
		moves = {
			{ kind = "Blower", live = true, to = BLOWER, at = 0.2, dur = 0.7 },
			{ kind = "Table", live = true, left = true, to = at(LEFT, 0.02, Z), at = 0.3, dur = 1.5, gone = true },
			{ kind = "Stool", live = true, left = true, to = at(3, 0, Z), at = 1.3, dur = 1.0 },
			{ kind = "LinenBasket", live = true, left = true, to = at(Config.TubX, 0, Z), at = 1.7, dur = 1.0 },
			{ kind = "Biscuit", live = true, left = true, to = at(Config.TubX, 0.3, Z - 0.2), at = 1.7, dur = 1.0, pose = "nap" },
		} :: { any },
		cues = { { t = 0.3, sfx = "WindWhoosh" }, { t = 2.5, sfx = "ToyIn" }, { t = 2.8, sfx = "ToyIn" }, { t = 3.1, sfx = "ToyIn" }, { t = 3.4, sfx = "ToyIn", face = "Bored", secs = 1.4 }, { t = 3.9, sfx = "HatSqueak", speed = 1.7, volume = 0.5 } },
		cam = { { t = 1.5, to = V(10, 6, -2), push = 0.1, hold = 0.2 }, { t = 1.5, to = V(1, 4, 0), push = 0.16, shift = 0, hold = 0.6 }, { t = 1.3, to = V(1, 4, 0), push = 0, shift = 0 } },
	},
	-- Laundry Basketball -> Biscuit Tidies Up: the last sock wakes the cat, and he takes the bookcase with him
	[5] = {
		time = 6.2,
		moves = {
			{ kind = "Biscuit", live = true, left = true, to = at(-7.4, 5.6, -2.6), at = 0.3, dur = 0.7, arc = 2.0, pose = "leap" },
			{ kind = "LinenBasket", live = true, to = at(-6.1, 0, BACK), at = 1.5, dur = 1.0 },
			{ kind = "Stool", live = true, to = at(2.0, 0, BACK), at = 1.9, dur = 1.0 },
			{ kind = "TinySock", live = true, to = POCKET, at = 1.6, dur = 0.6, gone = true },
			{ kind = "Toy", variant = 4, from = at(-8.4, 7.6, -3.9), to = at(-7.0, 0, Z), at = 0.95, dur = 0.8, arc = 1.0, spin = -1 },
			{ kind = "Toy", variant = 3, from = at(-7.8, 5.8, -3.9), to = at(-5.2, 0, Z), at = 1.15, dur = 0.8, arc = 1.4, spin = 1 },
			{ kind = "Toy", variant = 2, from = at(-7.2, 4.0, -3.9), to = at(-3.3, 0, Z), at = 1.35, dur = 0.8, arc = 1.6, spin = 1 },
			{ kind = "Toy", variant = 1, from = at(-7.0, 2.4, -3.9), to = at(-1.3, 0, Z), at = 1.55, dur = 1.0, arc = 1.6, spin = 2 },
			{ kind = "Biscuit", live = true, left = true, to = at(0.2, 0, Z), at = 2.2, dur = 0.9, arc = 1.6, pose = "leap" },
			{ kind = "ToyBox", live = true, left = true, to = at(3.0, 0, Z - 0.2), at = 2.9, dur = 1.2 },
		} :: { any },
		cues = { { t = 0.25, sfx = "CatMew", speed = 1.2 }, { t = 0.95, sfx = "CatPounce", shake = 0.1 }, { t = 1.7, sfx = "BookThud", shake = 0.08 }, { t = 1.95, sfx = "HatSqueak" }, { t = 2.1, sfx = "BookThud", face = "Tipped", secs = 1.6 }, { t = 3.1, sfx = "CatPounce" }, { t = 4.1, sfx = "CupSetDown" } },
		cam = { { t = 1.0, to = V(-5.5, 4.6, 0), push = 0.24, hold = 1.6 }, { t = 1.6, to = V(-3, 4, 0), push = 0 } },
	},
	-- Biscuit Tidies Up -> Let the Light In: he goes for the dot one last time, and brings the curtains with him
	[6] = {
		time = 5.0,
		moves = {
			put("LaserPen", 1.5), { kind = "LaserDot", live = true, to = at(-3, 7.2, -4.2), at = 0.1, dur = 0.5, gone = true },
			{ kind = "Biscuit", live = true, to = at(-3.0, 6.2, -3.6), at = 0.5, dur = 0.7, arc = 1.2, pose = "leap" },
			{ kind = "Biscuit", live = true, to = at(0.2, 0, BACK), at = 1.5, dur = 0.8, arc = 0.6, pose = "nap" },
			{ kind = "Lamp", from = at(-1.6, 18, Z), to = at(-1.6, 11, Z), at = 2.4, dur = 1.2 },
			{ kind = "Drape", from = at(-4.45, 14, -4.42), to = at(-4.45, 9.55, -4.42), at = 1.2, dur = 0.35 },
			{ kind = "Drape", nth = 2, from = at(-1.55, 14, -4.42), to = at(-1.55, 9.55, -4.42), at = 1.3, dur = 0.35 },
			{ kind = "ToyBox", live = true, to = at(12.4, 0, BACK), at = 2.1, dur = 1.3 },
		} :: { any },
		dark = { at = 1.3, to = 0.15 },
		cues = { { t = 0.5, sfx = "CatMew", speed = 1.3 }, { t = 1.3, sfx = "CurtainSwish", shake = 0.08 }, { t = 1.9, face = "Tipped", secs = 1.6 }, { t = 2.4, sfx = "CatPurr", volume = 0.3 } },
		cam = { { t = 1.0, to = V(-3, 7, -4), push = 0.26, hold = 1.3 }, { t = 1.6, to = V(-3, 7, -4), push = 0 } },
	},
	-- Let the Light In -> The Washing Line: the window flies open with them, and something is out there on a string
	[7] = {
		time = 4.0, say = true,
		moves = { { kind = "Lamp", live = true, to = at(-1.6, 18, Z), at = 0.4, dur = 1.2, gone = true } },
		cues = { { t = 0.5, sfx = "WindWhoosh", shake = 0.05 }, { t = 1.3, sfx = "RopeCreak", face = "NearMiss", secs = 1.4 } },
		cam = { { t = 1.2, to = V(-3, 7.4, -4), push = 0.22, hold = 1.1 }, { t = 1.3, to = V(-3, 7.4, -4), push = 0 } },
	},
	-- The Washing Line -> Up the Bunting: lunch, and under the sandwiches, the bunting
	[8] = {
		time = 5.4,
		moves = {
			put("Rod", 0.3), { kind = "Hook", live = true, to = POCKET, at = 0.3, dur = 0.5, gone = true },
			{ kind = "Stool", live = true, left = true, to = at(-3.2, 0, Z), at = 0.9, dur = 1.1 },
			{ kind = "Loop", from = at(0.5, 1.2, 0), to = at(-3.75, 2.65, Z), at = 2.1, dur = 0.6, arc = 2 },
			{ kind = "Loop", nth = 2, from = at(0.5, 1.2, 0), to = at(-3.2, 2.65, Z), at = 2.35, dur = 0.6, arc = 2 },
			{ kind = "Loop", nth = 3, from = at(0.5, 1.2, 0), to = at(-2.65, 2.65, Z), at = 2.6, dur = 0.6, arc = 2 },
			{ kind = "Hamper", live = true, to = at(-3.8, 1.4, BACK), at = 3.0, dur = 1.1, arc = 0.4 },
			{ kind = "Hamper", nth = 2, live = true, to = at(-1.8, 1.4, BACK), at = 3.2, dur = 1.1, arc = 0.4 },
			{ kind = "ForkStand", live = true, left = true, to = STAND, at = 3.4, dur = 1.0 },
			{ kind = "Fork", live = true, left = true, to = FORK, at = 3.4, dur = 1.0 },
		} :: { any },
		cues = { { t = 0.5, sfx = "Chomp", face = "Win", secs = 1.4 }, { t = 2.1, sfx = "HatSqueak" }, { t = 2.35, sfx = "HatSqueak", speed = 1.15 }, { t = 2.6, sfx = "HatSqueak", speed = 1.3, face = "Bored", secs = 1.6 }, { t = 4.3, sfx = "ForkTap" } },
		cam = { { t = 1.1, to = V(0, 2.4, 1.6), push = 0.24, hold = 1.7 }, { t = 1.8, to = V(0, 3.4, 1.6), push = 0 } },
	},
	-- Up the Bunting -> Tea Train: the last tug goes all along the string, up to the shelf, and wakes a train
	[9] = {
		time = 5.2, say = true,
		moves = {
			{ kind = "Fork", live = true, to = FORK + PARK, at = 1.2, dur = 1.0 },
			{ kind = "ForkStand", live = true, to = STAND + PARK, at = 1.2, dur = 1.0 },
			{ kind = "Stool", live = true, to = at(2.0, 0, BACK), at = 1.5, dur = 1.1 },
			{ kind = "Tray", from = at(-3.8, 1.3, BACK), to = at(3, 3.9, Z), at = 2.6, dur = 1.0, arc = 1.4 },
			{ kind = "Cup", variant = 2, from = at(-2.05, 1.3, BACK), to = at(4.75, 3.9, Z), at = 2.6, dur = 1.0, arc = 1.4 },
		} :: { any },
		cues = { { t = 0.3, sfx = "RopeCreak" }, { t = 1.0, sfx = "TrainToot", speed = 1.1, face = "NearMiss", secs = 1.2 }, { t = 3.5, sfx = "CupSetDown", face = "Grab", secs = 1 } },
		cam = { { t = 1.2, to = V(-3, 9, 0), push = 0.22, hold = 1.0 }, { t = 1.8, to = V(0, 6, 0), push = 0 } },
	},
	-- Tea Train -> Yuzu's Nap: she smelled the tea. She nearly made it
	[10] = {
		time = 5.8, say = true,
		moves = {
			{ kind = "Tray", live = true, to = TRAY, at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", live = true, old = true, to = TRAY + V(1.6, 0, 0), at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", nth = 1, live = true, to = TRAY + V(CUPS[1], 0, 0), at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", nth = 2, live = true, to = TRAY + V(CUPS[2], 0, 0), at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", nth = 3, live = true, to = TRAY + V(CUPS[3], 0, 0), at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", nth = 4, live = true, to = TRAY + V(CUPS[4], 0, 0), at = 0.5, dur = 1.1, arc = 1.0 },
			{ kind = "Cup", nth = 5, live = true, to = POCKET, at = 0.5, dur = 0.7, gone = true },
			{ kind = "Beanbag", from = at(LEFT, 0, Z), to = at(1.2, 0, Z), at = 1.3, dur = 2.3 },
			{ kind = "Mat", from = at(LEFT, 0.05, Z), to = at(-5, 0.05, Z), at = 2.0, dur = 1.6 },
			{ kind = "Blower", live = true, left = true, to = at(HX - 2.6, 4.7, Z, 6.8), at = 3.9, dur = 0.8, arc = 1.2 },
		} :: { any },
		cues = { { t = 1.5, sfx = "RugSlide", volume = 0.4 }, { t = 3.5, sfx = "Snore", volume = 0.5, face = "Bored", secs = 1.6 }, { t = 4.6, sfx = "ForkPickup" } },
		cam = { { t = 1.5, to = V(-4, 2.6, 1.6), push = 0.2, hold = 1.9 }, { t = 1.6, to = V(-2, 3, 1.6), push = 0 } },
	},
	-- Yuzu's Nap -> Dolores's Present: one puff too many goes up through the ceiling, and the ceiling answers
	[11] = {
		time = 6.0, say = true,
		moves = {
			{ kind = "Beanbag", live = true, to = at(16, 0.1, -2.4), at = 1.9, dur = 2.4 },
			{ kind = "Mat", live = true, to = at(16, 0.05, -2.4), at = 1.9, dur = 2.4 },
			{ kind = "Blower", live = true, to = BLOWER, at = 1.0, dur = 0.8 },
			{ kind = "Candlestick", live = true, left = true, to = at(-1.6, 0, Z), at = 3.3, dur = 1.5 },
		} :: { any },
		cues = { { t = 0.2, sfx = "WindWhoosh", speed = 1.2 }, { t = 1.0, sfx = "HighNote", shake = 0.12, face = "Bend", secs = 1.4 }, { t = 2.0, sfx = "RugSlide", volume = 0.35 }, { t = 4.8, sfx = "CupSetDown" } },
		cam = { { t = 1.1, to = V(2.5, 10.4, 0), push = 0.2, hold = 1.6 }, { t = 1.8, to = V(2, 7, 0), push = 0 } },
	},
	-- Dolores's Present -> Bartleby's Crown: it lands, the lid jumps, and a crown goes where crowns go
	[12] = {
		time = 6.4, say = true,
		moves = {
			{ kind = "Gift", live = true, to = at(2.5, 2.2, Z), at = 0.2, dur = 0.5 },
			{ kind = "Candlestick", live = true, to = at(LEFT, 0, Z), at = 0.9, dur = 1.2, gone = true },
			{ kind = "Sofa", from = at(LEFT, 0, Z - 1.2), to = at(-4.8, 0, Z - 1.2), at = 0.7, dur = 1.6 },
			{ kind = "Crown", from = at(2.5, 1.2, Z), to = at(-5.4, 0, Z), at = 2.4, dur = 1.5, arc = 2.2, spin = 2 },
			{ kind = "Pouffe", from = at(2.5, 1.0, Z), to = at(-0.4, 0, Z), at = 2.9, dur = 0.8, arc = 1.6 },
			{ kind = "Toy", variant = 4, from = at(2.5, 1.2, Z + 0.4), to = at(1.0, 0, Z + 0.9), at = 3.2, dur = 0.8, arc = 1.4, spin = 1 },
			{ kind = "Gift", live = true, to = at(20.4, 2.2, -1.6), at = 3.7, dur = 1.5 },
			{ kind = "Mat", from = at(LEFT, 0.08, Z + 0.4), to = at(2.8, 0.08, Z), at = 3.9, dur = 1.5 },
			{ kind = "Biscuit", live = true, left = true, to = at(0.4, 0, Z), at = 4.6, dur = 0.9, arc = 0.8, pose = "run" },
		} :: { any },
		cues = { { t = 0.7, sfx = "TableThud", speed = 1.3, shake = 0.1 }, { t = 2.35, sfx = "CorkPop", shake = 0.06 }, { t = 3.0, sfx = "CupSetDown" }, { t = 3.5, sfx = "CupSetDown", speed = 1.2, face = "Tipped", secs = 1.5 }, { t = 4.6, sfx = "CatMew" } },
		cam = { { t = 1.0, to = V(1, 2.6, 1.6), push = 0.2, hold = 1.5 }, { t = 1.2, to = V(-4, 1.6, 1.6), push = 0.22, hold = 0.5 }, { t = 1.7, to = V(-2, 3, 1.6), push = 0 } },
	},
	-- Bartleby's Crown -> Lights Down: everyone's on the way. Books off the sofa, a bottle from the box, and aim
	[13] = {
		time = 5.8,
		moves = {
			put("LaserPen", 0.3), { kind = "LaserDot", live = true, to = POCKET, at = 0.1, dur = 0.3, gone = true },
			{ kind = "Crown", live = true, to = at(RIGHT, 0.4, 3), at = 0.6, dur = 1.5, arc = 1.4, gone = true },
			{ kind = "Pouffe", live = true, to = at(RIGHT, 0, 3), at = 0.8, dur = 1.5, gone = true },
			{ kind = "Mat", live = true, to = at(RIGHT, 0.05, 3), at = 0.9, dur = 1.5, gone = true },
			{ kind = "Toy", live = true, to = at(LEFT, 0, Z + 0.9), at = 0.9, dur = 1.5, spin = 3, gone = true },
			{ kind = "Sofa", live = true, to = at(LEFT, 0, Z - 1.2), at = 1.2, dur = 1.6, gone = true },
			{ kind = "Biscuit", live = true, to = at(-1.2, 0, Z + 0.9), at = 3.6, dur = 0.8, pose = "run" },
			{ kind = "Switch", nth = 1, from = at(1.3, 14, Z), to = at(1.3, 8.9, Z), at = 2.0, dur = 0.6 },
			{ kind = "Switch", nth = 2, from = at(-14, 6.2, Z), to = at(-8.9, 6.2, Z), at = 2.3, dur = 0.6 },
			{ kind = "Switch", nth = 3, from = at(-14, 1.2, Z), to = at(-9.2, 1.2, Z), at = 2.6, dur = 0.6 },
		} :: { any },
		cues = { { t = 0.8, sfx = "PartyBlower", volume = 0.5 }, { t = 1.3, sfx = "RugSlide", volume = 0.4 }, { t = 3.0, sfx = "BookThud", speed = 1.3 }, { t = 3.5, sfx = "BookThud", speed = 1.4 }, { t = 4.2, sfx = "BookThud", speed = 1.5, face = "Bored", secs = 1.4 } },
		cam = { { t = 1.4, to = V(-4, 4, 0), push = 0.12, hold = 1.8 }, { t = 1.8, to = V(-4, 4, 0), push = 0 } },
	},
	-- Lights Down -> Many Happy Returns: dark. Shuffling. Somebody lights a match
	[14] = {
		time = 4.2,
		moves = {},
		dark = { at = 0.1, to = 0.0 },
		cues = { { t = 0.8, sfx = "PartyBlower", volume = 0.2 }, { t = 1.3, sfx = "CupRattle", volume = 0.3 }, { t = 1.9, sfx = "HatSqueak", volume = 0.3 }, { t = 3.4, sfx = "CandlePuff", speed = 0.7, volume = 0.4 } },
		cam = { { t = 1.4, to = V(5, 5, 0), push = 0.14, hold = 1.0 }, { t = 1.6, to = V(5, 5, 0), push = 0 } },
	},
} :: { [number]: any }

-- four socks and the tiny one, off the mantel and onto the stool; the same four into the basket by the wall
for i = 1, 5 do
	local k = STOOL[i]
	table.insert(Stage.Bridges[4].moves, {
		kind = if i == 5 then "TinySock" else "Sock", nth = if i == 5 then 1 else i, live = true, left = true,
		to = at(3 + k.X, 2.22 + k.Y, Z), at = 1.9 + i * 0.3, dur = 0.7, arc = 2.2, spin = 1,
	})
	if i < 5 then
		table.insert(Stage.Bridges[5].moves, { kind = "Sock", nth = i, live = true, to = inBasket(i, -6.1, BACK), at = 1.5, dur = 1.0 })
	end
end
-- the toys go where the box goes
for i = 1, 4 do
	local d = V(-0.4 + (i % 3) * 0.5, 0.7, -0.1)
	table.insert(Stage.Left, { kind = "Toy", variant = i, cf = at(12.4, 0, BACK) + d, from = 7, to = 14 })
	table.insert(Stage.Bridges[6].moves, { kind = "Toy", nth = i, live = true, to = at(12.4, 0, BACK) + d, at = 2.1, dur = 1.3 })
end
-- the row of books: they hop off the sofa as it goes
for i = 1, 6 do
	table.insert(Stage.Bridges[13].moves, {
		kind = "Domino", nth = i, variant = (i - 1) % 5 + 1, from = at(-8.4, 4 + i * 0.8, -3.9), to = at(-2.4 - (i - 1) * 1.12, 0, Z), at = 2.2 + i * 0.3, dur = 0.7, arc = 1.2,
	})
end

-- a visual-only copy of a prop: DayProps if it's one of those, otherwise the plain prop, dressed and held still
function Stage.Make(kind: string, variant: number?): Model
	local mod = Shared.Models:FindFirstChild("DayProps")
	local m: Model
	if mod and table.find((require(mod) :: any).Kinds, kind) and kind ~= "Stool" then
		m = (require(mod) :: any).Build(kind, variant)
	else
		m = Props.Build(kind, CFrame.new(0, 0, 0), workspace)
		Looks.Dress(m, CFrame.new(0, 0, 0))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m:SetAttribute("Grab", nil)
	m:SetAttribute("Breakable", nil)
	m.Parent = nil
	return m
end

-- the cat's pose (DayProps.PoseCat), if the art is there
function Stage.Pose(m: Model, state: string, t: number, dir: number)
	local mod = Shared.Models:FindFirstChild("DayProps")
	if mod then
		(require(mod) :: any).PoseCat(m, state, t, dir)
	end
end

return Stage
