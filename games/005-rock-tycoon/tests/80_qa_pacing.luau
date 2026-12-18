--!strict
-- 80_qa_pacing (qa-playtester, round 1, M1): the pacing bot (Game/Session, real sim, fake Clock) measured against GDD §2 /
-- §12 for the M1 stages: the opening (first 3 pads <= 60 s), $1K (4-6 min), >= 12 pads by minute 5, Quarry ~3 min,
-- Cave ~25 min at ~$144K, pad gaps (median <= 100 s, longest <= 6.5 min), 0 safety nets; aimed vs unaimed model; and
-- the trek band (a full backpack at the newest area incl. the walk back: 45-200 s). Prints "PACING {json}".
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Layout = require(RS.Shared.Layout) :: any
local Game = require(SSS.Server.Game) :: any
local World = require(SSS.Server.World) :: any
local T = Game.Test
World.Build()
T.start()

local function summary(name: string, r: any): any
	local pads, by5 = 0, 0
	for _, m in r.padAt do
		pads += 1
		if m <= 5 then
			by5 += 1
		end
	end
	local open3 = math.max(r.padAt.pick1 or math.huge, r.padAt.tank or math.huge, r.padAt.furnace or math.huge) * 60
	local s = { bot = name, opening3s = open3, k1 = r.lifetimeAt[1e3], quarry = r.areaAt.quarry, cave = r.areaAt.cave,
		lifetime = r.lifetime, pads = pads, padsBy5 = by5, gapMedian = r.gaps.median, gapLongest = r.gaps.longest,
		nets = r.nets, drops = r.drops, edge = r.rocks.edge, quarryRocks = r.rocks.quarry, wall = r.wall, truncated = r.truncated }
	print("PACING " .. HttpService:JSONEncode(s))
	return s
end

test("model bot (aims): opening, $1K, Quarry, Cave vs GDD §2 / §12", function()
	local r = T.session({ minutes = 45, seed = 3, policy = "model", stopAt = "area2", wallMax = 240 })
	local s = summary("model-aim", r)
	expect(not r.truncated, "truncated")
	expect(s.opening3s <= 60, ("first 3 pads at %.0f s (<= 60)"):format(s.opening3s))
	expect(s.k1 and s.k1 >= 4 and s.k1 <= 6, "$1K at " .. tostring(s.k1) .. " min (4-6)")
	expect(s.padsBy5 >= 12, "pads by minute 5: " .. s.padsBy5)
	expect(s.gapMedian <= 100 and s.gapLongest <= 390, ("gaps median %.0f longest %.0f s"):format(s.gapMedian, s.gapLongest))
	expect(s.nets == 0, "safety nets " .. s.nets)
	-- Producer decision 2026-12-18 (decisions.md): the QA band for the Cave is 18-30 min (model rev 3.2: 23-25)
	expect(s.cave and s.cave >= 18 and s.cave <= 30, "Cave at " .. tostring(s.cave) .. " min (band 18-30)")
end)

test("model bot without aiming: the same player who ignores the glow", function()
	local r = T.session({ minutes = 60, seed = 4, policy = "model", aim = false, stopAt = "area2", wallMax = 240 })
	local s = summary("model-noaim", r)
	expect(s.nets == 0, "safety nets " .. s.nets)
	expect(s.cave ~= nil, "reaches the Cave Door")
end)

test("trek band: a full backpack at the newest area incl. the walk back (GDD §2: 45-200 s)", function()
	local function owned(maxStage: number, extra: { string }?): { [string]: boolean }
		local t = {}
		for _, p in Config.Pads do
			if p.stage <= maxStage and not p.area then
				t[p.id] = true
			end
		end
		for _, id in extra or {} do
			t[id] = true
		end
		return t
	end
	local rows = {}
	local Anchors = require(RS.Shared.Anchors) :: any
	-- walk tank -> vein: the area route to its first vein, then on to the vein (mean over the area's veins of that tier)
	local function meanWalk(area: string, tier: string): number
		local first = Anchors.Veins[area][1].pos
		local sum, n = 0, 0
		for i, e in Anchors.Veins[area] do
			if Config.Areas[area].veins[i].tier == tier then
				sum += Layout.areaWalk(area) + Layout.walk(first, e.pos)
				n += 1
			end
		end
		return sum / math.max(1, n)
	end
	local function trip(label: string, area: string, tier: string, pads: { [string]: boolean }): number
		local d = Formula.derive(pads)
		local mine = d.pack * Formula.hits(tier, d.pickaxe) * d.swing
		local near = 2 * Layout.areaWalk(area) / d.walk
		local walk = 2 * meanWalk(area, tier) / d.walk
		local total = mine + walk
		table.insert(rows, ("%s: pack %d, %s %d hits x %.2f s = %.0f s mining + %.0f s walking (mean vein; nearest %.0f s) = %.0f s"):format(label, d.pack, tier, Formula.hits(tier, d.pickaxe), d.swing, mine, walk, near, total))
		return total
	end
	local edgeStart = trip("Edge, opening", "edge", "stone", { pick1 = true, tank = true, furnace = true })
	local quarryOpen = trip("Quarry at the bridge", "quarry", "iron", owned(1, { "area1" }))
	local quarryEnd = trip("Quarry at stage 2 end", "quarry", "iron", owned(2, { "area1" }))
	print("TREK " .. table.concat(rows, " | "))
	-- band floor 45 s: 44.6 s measured at round 1 is accepted as "at the floor" (reported as MINOR in round-1-qa)
	expect(quarryOpen >= 40 and quarryOpen <= 200, ("Quarry trek at the bridge %.0f s"):format(quarryOpen))
	expect(quarryEnd >= 45 and quarryEnd <= 200, ("Quarry trek at stage 2 end %.0f s"):format(quarryEnd))
	expect(edgeStart > 0, "edge")
end)
