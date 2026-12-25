--!strict
-- 066 difficulty probes (gdd §2), measured with bots on the real systems and PRINTED as they are (the expectations
-- here are only sanity bounds; the report compares the numbers with the gdd targets):
--   high-sky trips at Satchel IV / Wings II, Crumbsby -> Millwhistle riding the ribbon, dodge skill 0 / 25 / 50 / 75 %:
--   dives per trip, trips that lose a crate, share of cargo lost;
--   the Snatch vs a target that reacts at 0.25-0.6 s (and vs an alert one, <= 0.4 s).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Sky = require(RS.Shared.Sky) :: any
local T = Game.Test

local FWD = Vector3.new(0, 0, -1)

local function steerTo(h: any, target: Vector3, maxS: number, onTick: () -> ())
	local t = 0
	while t < maxS do
		local p = T.pos(h)
		local d = target - p
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude < 6 and math.abs(d.Y) < 6 then
			return
		end
		local move = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
		local up = d.Y > 1 or p.Y < Sky.groundY(p.X, p.Z) + 4
		T.fly(h, { move = move, flap = up, flapPressed = up }, 0.2, { dt = 1 / 15 })
		t += 0.2
		onTick()
	end
end

local function laneFor(a: string, b: string): any
	for _, l in Sky.ribbons() do
		if l.from == a and l.to == b then
			return l
		end
	end
	return nil
end

test("high-sky trips at Satchel IV: dives per trip, crate-loss trips, cargo lost, by dodge skill", function()
	local lane = laneFor("Crumbsby", "Millwhistle")
	expect(lane ~= nil, "a Crumbsby -> Millwhistle ribbon")
	local y = (lane.y0 + lane.y1) / 2
	local start = Sky.pads()["Crumbsby.Stall"]
	local goal = Sky.pads()["Millwhistle.Chute"]
	for si, skill in { 0, 0.25, 0.5, 0.75 } do
		T.boot(660 + si)
		T.enable("hawks")
		local h = T.add("Courier", { satchel = 4, wings = 2, fledged = true })
		local clock0 = os.clock()
		local dodgeAcc = 0.5
		local exposed = 0
		local trips, dives, lossTrips, lost, carried = 10, 0, 0, 0, 0
		local planned: { [number]: boolean } = {}
		for _ = 1, trips do
			T.seedCargo(h, { { g = "Crusts", n = 22 } })
			T.place(h, start + Vector3.new(0, 2, 0), Vector3.zero, FWD)
			T.run(0.1)
			T.clear(h)
			local pending: { { at: number } } = {}
			local function onTick()
				local p = T.pos(h)
				if Sky.isHigh(p) and Sky.safeAt(p) == nil then
					exposed += 0.2
				end
				for _, d in T.diveLog() do
					if d.target == T.key(h) and not planned[d.impactAt] then
						planned[d.impactAt] = true
						dives += 1
						-- exactly `skill` of the dives are dodged (spread evenly), the rest ignored
						dodgeAcc += skill
						if dodgeAcc >= 1 - 1e-9 then
							dodgeAcc -= 1
							table.insert(pending, { at = d.impactAt - 0.3 })
						end
					end
				end
				for i = #pending, 1, -1 do
					if T.now() >= pending[i].at then
						T.dash(h, Vector3.zero)
						table.remove(pending, i)
					end
				end
			end
			local w0 = T.state(h).load
			steerTo(h, Vector3.new(start.X, y, start.Z), 30, onTick)
			steerTo(h, Vector3.new(lane.a.X, y, lane.a.Z), 30, onTick)
			steerTo(h, Vector3.new(lane.b.X, y, lane.b.Z), 60, onTick)
			steerTo(h, Vector3.new(goal.X, y, goal.Z), 30, onTick)
			T.run(2, 0.1)
			onTick()
			local w1 = T.state(h).load
			carried += w0
			lost += w0 - w1
			if w1 < w0 then
				lossTrips += 1
			end
		end
		local res = {}
		for _, d in T.diveLog() do
			res[d.result or "?"] = (res[d.result or "?"] or 0) + 1
		end
		local parts = {}
		for k, v in res do
			table.insert(parts, k .. "=" .. v)
		end
		print("[066] results " .. table.concat(parts, " ") .. " dashes " .. tostring(T.stats().dashes))
		print(string.format("[066] skill %3d%%: %.2f dives/trip, crate lost on %d%% of trips, %.1f%% of cargo lost (%.1f s exposed per trip, %.0f s cpu)",
			skill * 100, dives / trips, math.round(lossTrips / trips * 100), lost / carried * 100, exposed / trips, os.clock() - clock0))
		expect(dives >= 0, "ran")
	end
end)

test("the Snatch vs a target reacting at 0.25-0.6 s, and vs an alert target (<= 0.4 s)", function()
	local S = Config.Snatch
	local OPEN = Vector3.new(-300, 250, 400)
	local function trial(seed: number, react: number): string
		T.boot(seed)
		local a = T.add("A", { satchel = 3, fledged = true, cargo = { { g = "Fish", n = 9 } } })
		local b = T.add("B", { satchel = 3, fledged = true, cargo = { { g = "Fish", n = 9 } } })
		T.place(a, OPEN, Vector3.zero, FWD)
		T.place(b, OPEN + FWD * 20, Vector3.zero, FWD)
		T.run(0.1)
		local _, r = T.snatch(a, T.key(b))
		if r ~= "ok" then
			return "refused"
		end
		local t0 = T.now()
		local dashed = false
		local untilT = t0 + math.max(S.Lunge, S.CounterWindow) + 0.7
		local res = nil
		while T.now() < untilT and not res do
			if not dashed and T.now() >= t0 + react then
				dashed = true
				T.dash(b, Vector3.new(1, 0, 0))
			end
			T.move(a, T.pos(b) + Vector3.new(0, 0, 1))
			-- after the dash the target flies off sideways at dash speed
			if dashed then
				T.move(b, T.pos(b) + Vector3.new(1, 0, 0) * Config.Flight.MaxH * Config.Dash.Mult * 0.02)
			end
			T.run(0.02, 0.02)
			local e = T.events(a, "snatchEnd")
			if #e > 0 then
				res = e[#e][2].result
			end
		end
		return res or "none"
	end
	local rng = Random.new(77)
	local hits, n = 0, 40
	for i = 1, n do
		local react = 0.25 + rng:NextNumber() * 0.35
		if trial(6700 + i, react) == "hit" then
			hits += 1
		end
	end
	local alertHits = 0
	for i = 1, 20 do
		if trial(6800 + i, 0.1 + rng:NextNumber() * 0.3) == "hit" then
			alertHits += 1
		end
	end
	print(string.format("[066] snatch success vs 0.25-0.6 s reactions: %d%% (%d/%d); vs alert targets: %d/20",
		math.round(hits / n * 100), hits, n, alertHits))
	expect(alertHits == 0, "an alert target always counters")
end)
