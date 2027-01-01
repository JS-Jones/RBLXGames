--!strict
--[[
	Journeys: how each scene leads to the next, as data (design/story.md, "Transition to the next scene"). PURE.
	Journeys.Out[n] = { Shot }     after scene n: where the camera goes; the last shot dives into something
	Journeys.In[n] = Shot?         where scene n's camera comes out of (default: what it dived into)
	Journeys.Visit[who] = { into: Shot, out: Shot }     at a friend's house: what it comes out of, and dives into to leave
	Shot = { t, to, push, shift, dark, hold? }
	Journeys.Steps(n, visit, swap, arrive, home): { Step }      for Travel.Go: out of scene n, maybe a visit, into the next
]]
local Journeys = {}

local V = Vector3.new

export type Shot = { t: number, to: Vector3, push: number, shift: number?, dark: number?, hold: number? }

local WINDOW = V(-3, 7.4, -5)
local PHONE = V(31.9, 6.6, 1.6)

Journeys.Out = {
	[2] = { { t = 1.5, to = PHONE, push = 0.95, shift = 21, dark = 1 } }, -- down the wire
	[3] = { { t = 2.2, to = WINDOW, push = 0.55, shift = 0, hold = 0.5 }, { t = 0.9, to = V(-3, 8.4, -5), push = 0.9, shift = 0 } }, -- out into the daylight
	[4] = { { t = 1.6, to = V(-4.6, 1.2, 1.6), push = 0.93, shift = 0, dark = 1 } }, -- into the linen basket, where the cat was asleep
	[5] = { { t = 0.7, to = WINDOW, push = 0.5, shift = 0, hold = 0.35 }, { t = 0.7, to = V(-3, 8.4, -5), push = 0.9, shift = 0 } }, -- a knock: whip round
	[6] = { { t = 1.5, to = V(2, 4, 1.6), push = 0.94, shift = 0, dark = 1 } }, -- into a parcel
	[7] = { { t = 1.3, to = V(16, 1.6, -5), push = 0.6, hold = 0.3 }, { t = 0.9, to = V(16, 11, -5), push = 0.92, dark = 1 } }, -- up the chimney
	[8] = { { t = 2.0, to = V(-4.6, 7.4, 1.6), push = 0.4, shift = 0, hold = 0.9 }, { t = 0.9, to = WINDOW, push = 0.9, shift = 0 } }, -- along the bunting, past one flag too many
	[9] = { { t = 1.6, to = V(0.8, 0.6, 0), push = 0.93, shift = 0, dark = 1 } }, -- into the hamper
	[10] = { { t = 1.6, to = V(3, 4.2, 1.6), push = 0.95, shift = 0, dark = 1 } }, -- into a cup of tea
	[11] = { { t = 1.2, to = V(-5, 1.6, 1.6), push = 0.45, shift = 0, hold = 0.9 }, { t = 1.0, to = V(2, 11.6, 1.6), push = 0.92, shift = 0, dark = 1 } }, -- up through the ceiling
	[12] = { { t = 1.5, to = V(1.6, 3.6, 1.6), push = 0.94, shift = 0, dark = 1 } }, -- into the present
	[13] = { { t = 1.5, to = V(3.2, 0.6, 1.6), push = 0.94, shift = 0, dark = 1 } }, -- into the crown
	[14] = { { t = 1.8, to = V(-9.2, 1.2, 1.6), push = 0.6, shift = 0, dark = 1 } }, -- the dark
} :: { [number]: { Shot } }

Journeys.Visit = {
	Prudence = { into = { t = 1.5, to = V(5.2, 5.4, 1.6), push = 0.5 }, out = { t = 1.2, to = WINDOW, push = 0.93, dark = 1 } },
	Pip = { into = { t = 1.5, to = V(6, 4.6, 0), push = 0.4 }, out = { t = 1.2, to = V(6.4, 5.4, 0), push = 0.94, dark = 1 } },
	Yuzu = { into = { t = 2, to = V(6, 4.6, 0), push = 0.35 }, out = { t = 1.5, to = WINDOW, push = 0.93, dark = 1 } },
	Dolores = { into = { t = 1.4, to = V(6, 5, 0), push = 0.4 }, out = { t = 1.1, to = V(2, -0.5, 1.6), push = 0.94, dark = 1 } },
	Bartleby = { into = { t = 1.6, to = V(6, 4.8, 0), push = 0.4 }, out = { t = 1.2, to = V(-5, 0.8, 1.6), push = 0.94, dark = 1 } },
} :: { [string]: { into: Shot, out: Shot } }

local function step(s: Shot, fn: (() -> ())?): any
	return { t = s.t, to = s.to, push = s.push, shift = s.shift, dark = s.dark, hold = s.hold, fn = fn }
end

-- swap(): load the next scene; arrive(): it has the player's attention again; visit(): load the friend's house; words():
-- the friend speaks; talk = how long they get
function Journeys.Steps(n: number, who: string?, talk: number, fns: { visit: () -> (), words: () -> (), swap: () -> (), arrive: () -> () }): { any }
	local out = {}
	local shots = Journeys.Out[n] or { { t = 1.2, to = V(1.3, 5, 0), push = 0.9, shift = 0, dark = 1 } }
	for i, s in shots do
		table.insert(out, step(s, if i == #shots then (if who then fns.visit else fns.swap) else nil))
	end
	local at = shots[#shots].to
	if who then
		local v = Journeys.Visit[who]
		table.insert(out, { t = 0.05, to = V(6, 5, 0), push = 0.9, shift = 0, dark = 1 })
		table.insert(out, step({ t = v.into.t, to = v.into.to, push = v.into.push, shift = 0 }, fns.words))
		table.insert(out, { t = talk, to = v.into.to, push = v.into.push + 0.06, shift = 0 })
		table.insert(out, step({ t = v.out.t, to = v.out.to, push = v.out.push, shift = 0, dark = 1 }, fns.swap))
		at = v.out.to
	end
	table.insert(out, { t = 1.7, to = at, push = 0, shift = 0, dark = 0, fn = fns.arrive })
	return out
end

return Journeys
