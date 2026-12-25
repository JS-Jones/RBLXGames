--!strict
-- 131 soak (qa-playtester, final QA): a long session with 12 fakes on the real systems (Bots.session: trader and
-- mixed bots, the high sky, NPC Postbirds, hawks, Market Flash, Big Orders on the Kit Events schedule), sampled
-- every 5 simulated minutes: Lua heap, instances in Workspace / ReplicatedStorage, loose crates, hawks, game and Net
-- errors. Counts every replicated attribute write (player attrs via Kit.Handles.setAttr, workspace attrs) and every
-- remote send by kind, and the saved blob size per player at the end. PRINTS all of it; the expectations are on
-- errors, unbounded growth and spam. SOAK_MINUTES / SOAK_SEED at the top (about 30 s of CPU
-- for 60 simulated minutes).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local SOAK_MINUTES = 60
local SOAK_SEED = 1311

local Game = require(SSS.Server.Game) :: any
local Ctx = require(SSS.Server.Game.Ctx) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

test(string.format("soak: 12 fakes, %d simulated minutes, seed %d", SOAK_MINUTES, SOAK_SEED), function()
	local attrCount: { [string]: number } = {}
	local wattrCount: { [string]: number } = {}
	local sendCount: { [string]: number } = {}
	local origSetAttr = Kit.Handles.setAttr
	local origFire = Kit.Net.fire
	local origFireAll = Kit.Net.fireAll
	local origTick = Game.tick
	Kit.Handles.setAttr = function(h: any, key: string, value: any)
		if h.attrs[key] ~= value then
			attrCount[key] = (attrCount[key] or 0) + 1
		end
		return origSetAttr(h, key, value)
	end
	Kit.Net.fire = function(h: any, name: string, ...: any)
		local k = if name == "GameEvent" then "GameEvent:" .. tostring((...)) else name
		sendCount[k] = (sendCount[k] or 0) + 1
		return origFire(h, name, ...)
	end
	Kit.Net.fireAll = function(name: string, ...: any)
		local k = if name == "GameEvent" then "all:" .. tostring((...)) else "all:" .. name
		sendCount[k] = (sendCount[k] or 0) + 1
		return origFireAll(name, ...)
	end
	local wconn = workspace.AttributeChanged:Connect(function(key: string)
		wattrCount[key] = (wattrCount[key] or 0) + 1
	end)
	local samples = {}
	local nextSample = 0
	local t00: number? = nil
	local function sample()
		local ws = #workspace:GetDescendants()
		local rs = #RS:GetDescendants()
		table.insert(samples, {
			t = math.floor((T.now() - (t00 or T.now())) / 60 + 0.5),
			kb = math.floor(gcinfo()),
			ws = ws,
			rs = rs,
			loose = #T.loose(),
			hawks = #T.hawks(),
			errors = T.stats().errors,
			net = Kit.Net.stats().errors,
		})
		for _, h in Ctx.handles() do
			T.clear(h) -- the fakes' outbox is a test artifact: keep the heap about the game
		end
	end
	Game.tick = function(dt: number)
		origTick(dt)
		local now = T.now()
		t00 = t00 or now
		if now - (t00 :: number) >= nextSample then
			nextSample += 300
			sample()
		end
	end
	local names = {}
	for i = 1, 12 do
		table.insert(names, "Soak" .. i)
	end
	local ok, res = pcall(function()
		-- Bots.session boots; the first sample is taken at its first tick
		return T.simulateSession(names, SOAK_SEED, { minutes = SOAK_MINUTES, policy = "mixed", sky = "auto", dodge = 0.5, fledged = true })
	end)
	sample()
	local blobs = {}
	for _, h in Ctx.handles() do
		local d = Kit.Store.get(h)
		if d then
			table.insert(blobs, #HttpService:JSONEncode(d))
		end
	end
	table.sort(blobs)
	Game.tick = origTick
	Kit.Handles.setAttr = origSetAttr
	Kit.Net.fire = origFire
	Kit.Net.fireAll = origFireAll
	wconn:Disconnect()
	expect(ok, "session errored: " .. tostring(res))
	local r = res :: any
	print(string.format("[131] cpu %.1f s for %d simulated minutes", r.cpu, SOAK_MINUTES))
	for _, s in samples do
		print(string.format("[131] t=%3d min heap %6d KB ws %6d rs %5d loose %3d hawks %d errors %d net %d", s.t, s.kb, s.ws, s.rs, s.loose, s.hawks, s.errors, s.net))
	end
	local secs = SOAK_MINUTES * 60
	local function dump(label: string, t: { [string]: number }, per: number)
		local keys = {}
		for k in t do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return t[a] > t[b]
		end)
		for i, k in keys do
			if i > 25 then
				break
			end
			print(string.format("[131] %s %-28s %7d  (%.2f /s%s)", label, k, t[k], t[k] / secs / per, if per > 1 then " per player" else ""))
		end
	end
	dump("attr", attrCount, 12)
	dump("wattr", wattrCount, 1)
	dump("send", sendCount, 1)
	print("[131] blob bytes min/median/max", blobs[1], blobs[math.max(1, #blobs // 2)], blobs[#blobs])
	print("[131] orders", r.orders.started, "filled", r.orders.filled, "guard flags", r.flags.guard)
	local coins = {}
	for name, p in r.players do
		table.insert(coins, string.format("%s %.0f/min sat@%s", name, p.coinsPerMin, tostring(p.tierAt.satchel3)))
	end
	print("[131] players", table.concat(coins, "; "))
	local first, last = samples[2] or samples[1], samples[#samples]
	expect(last.errors == 0, "game tick errors: " .. last.errors)
	expect(last.net == 0, "Net handler errors: " .. last.net)
	expect(r.flags.guard == 0, "Guard flagged honest bots " .. r.flags.guard .. " times")
	expect(last.ws - first.ws < 400, "workspace grew by " .. (last.ws - first.ws) .. " instances")
	expect(last.loose < 60, "loose crates pile up: " .. last.loose)
	for k, n in attrCount do
		expect(n / secs / 12 < 5, "attr " .. k .. " spams " .. string.format("%.1f/s per player", n / secs / 12))
	end
	for k, n in wattrCount do
		expect(n / secs < 5, "workspace attr " .. k .. " spams " .. string.format("%.1f/s", n / secs))
	end
	expect(blobs[#blobs] < 60000, "saved blob " .. blobs[#blobs] .. " bytes")
end)

T.boot(1319)

-- all 12 fakes in the air AT ONCE (Bots.session is round-robin: one bot flies at a time), random-walking the high
-- sky between towns with crates (hawks dive on them, they try to snatch each other, crates pop and fall), and
-- every simulated minute one of them leaves and comes back (T.remove / T.rejoin). Same samples and counters.
test(string.format("churn: 12 fakes flying together, one leaves and rejoins every minute, %d minutes", SOAK_MINUTES), function()
	T.boot(SOAK_SEED + 7)
	T.enable("npcs")
	T.enable("hawks")
	T.enable("orders")
	T.enable("stream")
	local rng = Random.new(SOAK_SEED)
	local Layout = require(RS.Shared.Layout) :: any
	local hs: { any } = {}
	local ids: { number } = {}
	local vel: { Vector3 } = {}
	local function spawnAt(i: number)
		local c = Layout.Towns[Layout.TownOrder[rng:NextInteger(1, 5)]].center
		local p = Vector3.new(c.X + rng:NextNumber(-300, 300), 230, c.Z + rng:NextNumber(-300, 300))
		T.place(hs[i], p, Vector3.zero)
		T.seedCargo(hs[i], { { g = "Crusts", n = rng:NextInteger(3, 8) } })
		vel[i] = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * 50
	end
	for i = 1, 12 do
		hs[i] = T.add("Churn" .. i, { satchel = 3, fledged = true })
		ids[i] = hs[i].id
		spawnAt(i)
	end
	local origTick = Game.tick
	local samples = {}
	local function sample(t: number)
		table.insert(samples, { t = t, kb = math.floor(gcinfo()), ws = #workspace:GetDescendants(), loose = #T.loose(), hawks = #T.hawks(), errors = T.stats().errors, net = Kit.Net.stats().errors, handles = #Ctx.handles() })
		for _, h in Ctx.handles() do
			T.clear(h)
		end
	end
	sample(0)
	local dt = 0.25
	local steps = math.floor(SOAK_MINUTES * 60 / dt)
	local snatchTries, leaves = 0, 0
	local clock0 = os.clock()
	for s = 1, steps do
		for i, h in hs do
			local p = T.pos(h) or Vector3.new(0, 230, 0)
			local np = p + vel[i] * dt
			if math.abs(np.X) > 1300 or math.abs(np.Z) > 1300 or rng:NextNumber() < 0.01 then
				vel[i] = Vector3.new(-np.X + rng:NextNumber(-200, 200), 0, -np.Z + rng:NextNumber(-200, 200)).Unit * 50
				np = p + vel[i] * dt
			end
			T.move(h, Vector3.new(np.X, 230, np.Z), vel[i])
			if rng:NextNumber() < 0.004 then
				T.dash(h)
			end
			if rng:NextNumber() < 0.004 then
				local j = rng:NextInteger(1, 12)
				if j ~= i then
					snatchTries += 1
					T.snatch(h, T.key(hs[j]))
				end
			end
			if T.state(h).load == 0 and rng:NextNumber() < 0.02 then
				T.seedCargo(h, { { g = "Seeds", n = rng:NextInteger(3, 8) } })
			end
		end
		T.run(dt, dt)
		if s % math.floor(60 / dt) == 0 then
			local i = rng:NextInteger(1, 12)
			T.remove(hs[i])
			T.run(0.5, 0.25)
			hs[i] = T.rejoin(ids[i], "Churn" .. i)
			spawnAt(i)
			leaves += 1
		end
		if s % math.floor(300 / dt) == 0 then
			sample(s * dt / 60)
			task.wait()
		end
	end
	Game.tick = origTick
	print(string.format("[131c] cpu %.1f s, %d leaves, %d snatch tries, %d dives logged", os.clock() - clock0, leaves, snatchTries, #T.diveLog()))
	for _, x in samples do
		print(string.format("[131c] t=%3d min heap %6d KB ws %6d loose %3d hawks %d handles %d errors %d net %d", x.t, x.kb, x.ws, x.loose, x.hawks, x.handles, x.errors, x.net))
	end
	local first, last = samples[2] or samples[1], samples[#samples]
	expect(last.errors == 0, "game tick errors: " .. last.errors)
	expect(last.net == 0, "Net handler errors: " .. last.net)
	expect(last.handles == 12, "handles " .. last.handles)
	expect(last.ws - first.ws < 400, "workspace grew by " .. (last.ws - first.ws))
	expect(last.loose < 80, "loose crates pile up: " .. last.loose)
	for _, h in hs do
		T.remove(h)
	end
end)

T.boot(1318)
