--!strict
-- 10_ge_golden (gameplay-engineer, 4A step 1, contract §13): the forked Sim gives BYTE-IDENTICAL paths to game 002's
-- Sim (place v154) on the same layout and seeds: 30 drops on a pegs-only cliff layout and 30 with every element
-- (Splitter children included). The hashes below were generated on 002 v154 with this exact fixture. Plus the
-- 005 Layout: slot counts, fixed element slots, the Portal / Vortex rules, cache keys.
local RS = game:GetService("ReplicatedStorage")
local Sim = require(RS.Shared.Sim) :: any
local Layout = require(RS.Shared.Layout) :: any
local Config = require(RS.Shared.Config) :: any

-- Golden fixture (identical in the 002 generator and the 005 test): a layout in 002's Layout format with 005's
-- cliff geometry, and one cfg table carrying both games' keys.
local function goldenLayout(withElements: boolean): any
	local pegs, byId = {}, {}
	for k = 1, 16 do
		local odd = k % 2 == 1
		local n = if odd then 11 else 10
		local x0 = if odd then -50 else -45
		for c = 1, n do
			local p: any = { id = k * 100 + c, row = k, col = c, x = x0 + 10 * (c - 1), y = 236 - 13 * (k - 1), r = 0.8, el = "Peg", pts = 1, shape = "circle", dir = 1 }
			table.insert(pegs, p)
			byId[p.id] = p
		end
	end
	if withElements then
		local function set(id: number, el: string, pts: number, r: number)
			local p = byId[id]
			p.el, p.pts, p.r = el, pts, r
			p.dir = if (p.row + p.col) % 2 == 0 then 1 else -1
			return p
		end
		set(405, "Bumper", 3, 1.3)
		set(507, "Spinner", 2, 2)
		local bp = set(604, "BouncePad", 2, 0.4)
		bp.shape = "capsule"
		bp.ax, bp.ay, bp.bx, bp.by = bp.x - 1.5, bp.y + bp.dir * 0.5, bp.x + 1.5, bp.y - bp.dir * 0.5
		set(703, "GoldPeg", 5, 0.8)
		set(806, "Splitter", 0, 1.0)
		set(905, "CometPeg", 3, 0.9)
		local po = set(1004, "Portal", 4, 1.6)
		po.trig = true
		po.exit = { x = byId[1307].x, y = byId[1307].y }
		byId[1307].gone = true
		local v = set(1106, "Vortex", 10, 2.5)
		v.trig = true
	end
	local kickers = {}
	for k = 2, 16, 2 do
		local y = 236 - 13 * (k - 1)
		table.insert(kickers, { id = 9000 + 2 * k - 1, ax = -60, ay = y + 3, bx = -52, by = y - 1, r = 0.6 })
		table.insert(kickers, { id = 9000 + 2 * k, ax = 60, ay = y + 3, bx = 52, by = y - 1, r = 0.6 })
	end
	local walls = {
		{ id = 9501, ax = -60, ay = -5, bx = -60, by = 262, r = 0, kind = "Wall" },
		{ id = 9502, ax = 60, ay = -5, bx = 60, by = 262, r = 0, kind = "Wall" },
		{ id = 9503, ax = -60, ay = 0, bx = 60, by = 0, r = 0, kind = "Floor" },
	}
	local w = 120 / 7
	for i = 1, 6 do
		table.insert(walls, { id = 9510 + i, ax = -60 + w * i, ay = 0, bx = -60 + w * i, by = 6, r = 0.25, kind = "Divider" })
	end
	local L: any = { Board = { XMin = -60, XMax = 60, YMin = 0, YMax = 252 }, Pegs = pegs, Kickers = kickers, Walls = walls, Rings = { { k = 1, y = -1000 } } }
	function L.binAt(x: number): number
		return math.clamp(math.floor((x + 60) / w) + 1, 1, 7)
	end
	return L
end

local GOLDEN_CFG: any = {
	Sim = {
		Step = 1 / 240, Gravity = 110,
		Restitution = { Peg = 0.3, Kicker = 0.6, Wall = 0.35, Divider = 0.3, Floor = 0.2, Cup = 0.3 },
		PegKeep = 0.8,
		Split = { MinNy = 0.45, VxMin = 8, VxMax = 14, TipCentre = 0.6, ShaftAbove = math.huge, ShaftKeep = 0.8, ShaftVxMin = 10, ShaftVxMax = 30 },
		PegJitter = 0.08, MaxSpeed = 60, MaxFall = 60, BounceMin = 4, HitCooldown = 0.2, SpawnJitter = 0.6, KeyHz = 12,
		TipNormal = 0.97, TipSpeed = 1.5, SteerHz = 10, StuckSpeed = 1.5, NudgeAt = 4, NoProgress = 2, KeySlowAfter = 60,
		NudgeSpeed = 12, SettleAt = 25, MaxEvents = 240,
	},
	Ball = { Radius = 2.5 },
	Bins = { LandY = 6 },
	Elements = {
		Bumper = { Speed = 30 }, Spinner = { Kick = 22, Up = 4 }, BouncePad = { Vx = 8, Vy = 20 },
		Vortex = { Hold = 0.8, Release = 15 }, CometPeg = { Mult = 1.5 }, MaxKicks = 3,
	},
	Split = { Enabled = true },
	Floors = { { SpawnY = 252 } },
	Rail = { XMin = -56, XMax = 56 },
	Drop = { SpawnY = 252, XMin = -56, XMax = 56 },
	Cup = { WallTop = 11 },
}

local function hashPath(path: any): string
	local parts = table.create(#path.events + 1)
	for _, e in path.events do
		table.insert(parts, string.format("%d|%d|%.17g|%.17g|%.17g|%.17g|%.17g|%.17g", e.kind, e.id, e.t, e.x, e.y, e.vx, e.vy, e.ax))
	end
	table.insert(parts, string.format("b%d|%.17g|%.17g|%d|%d|%d|%s|%s", path.bin, path.landT, path.landX, path.hits, path.pts, path.nudges, tostring(path.settled), tostring(path.comet)))
	local s = table.concat(parts, ";")
	local h = 2166136261
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = (h * 16777619) % 4294967296
	end
	return string.format("%08x:%d", h, #path.events)
end

-- rev 2 (4B, GDD §5.8): a warped ball now leaves the portal with vx 0 (GOLD PORTAL to the centre lane), so a path
-- with a Portal event is allowed to differ from 002 from the warp on; every other path stays byte-identical
local warped: { [number]: boolean } = {}

local function goldenRun(drop: (any, any, any) -> any): { string }
	local out = {}
	for v = 0, 1 do
		local L = goldenLayout(v == 1)
		for i = 1, 30 do
			local x = -56 + (i - 1) * (112 / 29)
			local path = drop(L, GOLDEN_CFG, { floor = 1, x = x, t0 = 0, seed = i * 7 + v * 1000 })
			local h = hashPath(path)
			for _, e in path.events do
				if e.kind == Sim.Kinds.Portal then
					warped[#out + 1] = true
				end
			end
			if path.split then
				local child = drop(L, GOLDEN_CFG, { floor = 1, x = x, t0 = 0, seed = i * 7 + v * 1000 + 7919, from = path.split })
				h ..= "+" .. hashPath(child)
			end
			table.insert(out, h)
		end
	end
	return out
end

local GOLDEN = { "92dc84c8:18", "4c8a4858:29", "15273870:24", "24377968:23", "809db8c8:10", "8099d570:7", "a8d982ab:29", "18695060:36", "f3b314d8:47", "c5fd5530:45", "e40e6850:49", "c6233754:36", "2fb81440:53", "2c2675c8:49", "94401bd0:50", "1220b2d0:52", "ac902f4c:48", "460a86c0:24", "cbad2cf8:19", "cb03d2b8:28", "e95ba0a0:42", "bdb47538:28", "113c7864:57", "7f7f91b4:46", "10c90048:37", "d43fc030:29", "4e39b0f8:48", "8a3f36c0:52", "b5e11c5c:52", "d0ca452f:47", "abf8d820:33", "b22acce8:65", "c0156d18:60", "a0f8c1a0:32", "00238787:30", "e2c0fdf0:48", "dbd48e40:50", "735e3480:22+8bda6ec0:16", "0e789be8:35", "1f43bd98:59", "22c172d0:51", "96212688:44", "8fcb8f88:61", "8a318a78:32", "959b1638:34", "22902a8c:54", "726637f8:48", "2fbc8df0:36", "0fc8fa18:65", "bf28aa28:36", "f65c6598:62+ec38efc0:12", "df675e78:23", "d96d3c90:52", "6491a744:35", "e4cfcf30:40", "d7b50ea8:35", "07f4f6f0:27", "8b8067b0:35", "4b27c588:40", "5d4753e0:38" }

test("golden: the fork replays 002's Sim byte for byte (pegs-only and every element)", function()
	local got = goldenRun(function(L, C, p)
		return Sim.drop(L, C, p)
	end)
	local bad = 0
	for i, h in GOLDEN do
		if got[i] ~= h and not warped[i] then
			bad += 1
			if bad <= 3 then
				print(("ball %d: 002 %s, fork %s"):format(i, h, tostring(got[i])))
			end
		end
	end
	expect(#got == #GOLDEN and bad == 0, ("%d of %d paths differ"):format(bad, #GOLDEN))
end)

test("layout: 16 rows (11 / 10 pegs), kickers on even rows, fixed element slots", function()
	local L = Layout.build({ rows = 16, bins = 15, types = {} })
	expect(#L.Pegs == 8 * 11 + 8 * 10, "slots " .. #L.Pegs)
	expect(#L.Kickers == 16, "kickers " .. #L.Kickers)
	expect(#L.Bins == 15 and L.binAt(0) == 8 and L.binAt(-60) == 1 and L.binAt(59.9) == 15, "bins")
	expect(L.Bins[8].value == 20, "15-bin centre x20 (rev 2; the x100 cup is separate)")
	local counts = {}
	for _, s in Layout.slots() do
		if s.fixed then
			counts[s.fixed] = (counts[s.fixed] or 0) + 1
			expect(s.row >= Config.Board.ElementFrom, "element above row 4: " .. s.id)
			expect(not s.edge or s.fixed == "PortalExit", "element at a row end: " .. s.id)
		end
	end
	local parts = {}
	for el, n in counts do
		table.insert(parts, el .. " " .. n)
	end
	table.sort(parts)
	print("fixed slots: " .. table.concat(parts, ", "))
	expect(counts.Bumper == 16 and counts.GoldPeg == 14 and counts.Spinner == 11, "shares")
	-- rev 2: 2 portal entries, 2 vortexes on the centre line; the legacy exit slot stays out of the deal
	expect(counts.Portal == 2 and counts.PortalExit == 1 and counts.Vortex == 2, "portal / vortex")
end)

test("layout: types show only when owned; earlier types never move; the portal needs its exit row", function()
	local a = Layout.build({ rows = 16, bins = 15, types = { Bumper = true } })
	local b = Layout.build({ rows = 16, bins = 15, types = { Bumper = true, GoldPeg = true } })
	for _, p in a.Pegs do
		if p.el == "Bumper" then
			expect(b.PegById[p.id].el == "Bumper", "bumper moved at " .. p.id)
		end
	end
	local short = Layout.build({ rows = 8, bins = 7, types = { Portal = true } })
	expect(short.PegById[Config.Elements.Portal.Entry].el == "Peg", "portal without its exit row")
	local full = Layout.build({ rows = 16, bins = 15, types = { Portal = true, Vortex = true } })
	for _, id in Config.Elements.Portal.Entries do
		expect(full.PegById[id].el == "Portal" and full.PegById[id].exit.x == 0, "portal " .. id)
	end
	expect(full.PegById[Config.Elements.Portal.Exit].el == "Peg" and not full.PegById[Config.Elements.Portal.Exit].gone, "exit slot is a peg")
	expect(full.PortalExit ~= nil and full.PortalExit.x == 0, "PortalExit point")
	for _, id in Config.Elements.Vortex.Slots do
		expect(full.PegById[id].el == "Vortex" and full.PegById[id].x == 0, "vortex " .. id)
	end
	expect(Layout.build({ rows = 16, bins = 15, types = { Bumper = true } }) == a, "cached by key")
	expect(Layout.key({ rows = 5, bins = 3, types = { GoldPeg = true, Bumper = true } }) == "r5|b3|Bumper,GoldPeg", "key")
end)
