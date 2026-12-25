--!strict
-- 060 hawks (contract §5.6; gdd §9; decision 17; advice 2 and 4): count, per-bird rate x load, MinGap, empty birds,
-- Safe Roofs and fresh Fledglings ignored, the re-entry behind and above, the dodge window at 0 / 50 / 150 / 250 ms
-- one-way lag (only the late edge moves), hit effects (top crate, 2 at 24+ weight, knock 20 down, never letters),
-- DODGE! coins, Postbirds as targets.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local MR = require(RS.Shared.MailRules) :: any
local T = Game.Test

local H = Config.Hawks
local OPEN = Vector3.new(-300, 250, 400)
local FWD = Vector3.new(0, 0, -1)

local function runTo(t: number)
	while T.now() < t - 1e-6 do
		local d = math.min(0.02, t - T.now())
		T.run(d, d)
	end
end

local function bird(name: string, opts: any?): any
	local o = opts or {}
	local h = T.add(name, { satchel = o.satchel or 4, fledged = o.fledged ~= false, cargo = o.cargo or { { g = "Fish", n = 15 } } })
	T.place(h, o.pos or OPEN, Vector3.zero, FWD)
	T.run(0.1)
	return h
end

local function diveEnds(h: any): { any }
	local out = {}
	for _, e in T.events(h, "diveEnd") do
		table.insert(out, e[2])
	end
	return out
end

test("count: 2 + 1 per 3 high birds, max 6", function()
	T.boot(601)
	bird("A")
	T.run(0.2)
	expect(#T.hawks() == 2 and workspace:GetAttribute("HawkCount") == 2, "2 hawks")
	bird("B", { pos = OPEN + Vector3.new(50, 0, 0) })
	bird("C", { pos = OPEN + Vector3.new(100, 0, 0) })
	T.run(0.2)
	expect(#T.hawks() == 3, "3 high birds = 3 hawks: " .. #T.hawks())
end)

test("rate: about 1 dive per Gap / (1 + load / 30) of high-sky time, never inside MinGap", function()
	T.boot(602)
	T.enable("hawks")
	local h = bird("Hauler")
	local times = {}
	local t0 = T.now()
	while T.now() < t0 + 400 do
		T.run(1, 0.1)
		T.seedCargo(h, { { g = "Fish", n = 15 } })
		T.place(h, OPEN, Vector3.zero, FWD)
	end
	for _, e in T.diveLog() do
		if e.target == T.key(h) then
			table.insert(times, e.impactAt)
		end
	end
	local want = 400 / (H.Gap / (1 + 15 / H.LoadRef))
	print(string.format("[060] dives in 400 s at load 15: %d (expected ~%.1f)", #times, want))
	expect(#times >= want * 0.7 and #times <= want * 1.3, "rate " .. #times)
	for i = 2, #times do
		expect(times[i] - times[i - 1] >= H.MinGap - 1e-6, "MinGap")
	end
end)

test("ignored: empty birds, Safe Roofs, the low sky and fresh Fledglings", function()
	T.boot(603)
	T.enable("hawks")
	local empty = bird("Empty", { cargo = {} })
	local roof = bird("Roof", { pos = Vector3.new(0, 250, 850) })
	local low = bird("Low", { pos = OPEN + Vector3.new(0, -150, 200) })
	local fresh = bird("Fresh", { fledged = false, satchel = 1, cargo = { { g = "Crusts", n = 6 } }, pos = OPEN + Vector3.new(200, 0, 0) })
	T.run(H.FledgeSafe - 10, 0.1)
	for _, h in { empty, roof, low, fresh } do
		local n = 0
		for _, e in T.diveLog() do
			if e.target == T.key(h) then
				n += 1
			end
		end
		expect(n == 0, T.key(h) .. " got " .. n .. " dives")
	end
end)

test("re-entry: the hawk appears behind and above the bird, then a fixed 1.5 s telegraph", function()
	T.boot(604)
	local h = bird("Target")
	local t = T.now()
	local impactAt = T.forceDive(T.key(h))
	expect(impactAt and math.abs(impactAt - (t + H.Telegraph)) < 1e-6, "telegraph 1.5 s")
	local d = T.events(h, "dive")[1][2]
	local rel = d.from - OPEN
	expect(rel:Dot(FWD) < -100 and rel.Y >= H.ReentryBack.Y - 1, "behind and above: " .. tostring(rel))
end)

test("dodge window at 0 / 50 / 150 / 250 ms lag: the client's last 0.6 s always counts, early never", function()
	for li, lag in { 0, 0.05, 0.15, 0.25 } do
		-- { client press time relative to impactAt (its clock is synced), expected, arrival fixed? }
		-- the client's DASH window is the last 0.6 s; a dash ARRIVING before impact - 0.7 never counts (early edge fixed)
		for ci, case in { { -0.55, "dodge" }, { -0.3, "dodge" }, { 0, "dodge" }, { -0.75, "hit", true }, { 0.3, "hit" } } do
			T.boot(605 + li * 10 + ci)
			local h = bird("Lag" .. li .. "_" .. ci)
			T.setLag(h, lag)
			local impactAt = T.forceDive(T.key(h)) :: number
			local arrive = impactAt + case[1] + (if case[3] then 0 else lag)
			runTo(arrive)
			T.dash(h, FWD)
			runTo(impactAt + H.DodgeWindow[2] + math.min(lag, H.LagCap) + 0.05)
			local e = diveEnds(h)
			expect(#e == 1 and e[1].result == case[2], string.format("lag %.2f press %.2f: %s (want %s)", lag, case[1], tostring(e[1] and e[1].result), case[2]))
		end
	end
end)

test("hit: top crate pops sideways, 2 crates at 24+ weight, knocked 20 down, letters and coins kept; DODGE pays 5", function()
	T.boot(620)
	local h = bird("Bonk", { satchel = 5, cargo = { { g = "Crusts", n = 10 }, { g = "Fish", n = 15 } } })
	local spec = MR.arcSpec("Whistle", 2, OPEN, { rank = 1, wings = 1 })
	T.give(h, spec)
	local coins = T.state(h).coins
	local y0 = T.pos(h).Y
	local impactAt = T.forceDive(T.key(h)) :: number
	runTo(impactAt + 0.5)
	local e = diveEnds(h)
	expect(e[1] and e[1].result == "hit", "hit")
	expect(T.state(h).load == 25 - 6, "2 crates (6 weight) popped from a 25 tower: " .. T.state(h).load)
	expect(#T.loose() == 2, "2 loose crates")
	for _, it in T.loose() do
		expect(math.abs(it.v0.Z) < 8, "thrown sideways, not along the heading")
	end
	expect(y0 - T.pos(h).Y >= H.KnockDown - 0.5, "knocked down")
	expect(T.tube(h)[1] ~= false and T.state(h).coins == coins, "letter and coins kept")
	expect(#T.events(h, "knock") >= 1, "knock event")
	T.boot(621)
	local d = bird("Dodger")
	local c0 = T.state(d).coins
	local t = T.forceDive(T.key(d)) :: number
	runTo(t - 0.2)
	T.dash(d, FWD)
	runTo(t + 0.5)
	expect(diveEnds(d)[1].result == "dodge" and T.state(d).coins - c0 == H.DodgeCoins, "DODGE! +5")
	expect(T.state(d).stats.dodges == 1 and T.state(d).load == 15, "dodge stat, cargo kept")
end)

test("a bird that flies into a Safe Roof during the telegraph is safe", function()
	T.boot(630)
	local h = bird("Runner")
	local t = T.forceDive(T.key(h)) :: number
	T.place(h, Vector3.new(0, 250, 850), Vector3.zero)
	runTo(t + 0.5)
	expect(diveEnds(h)[1].result == "safe" and T.state(h).load == 15, "safe inside the roof")
end)
