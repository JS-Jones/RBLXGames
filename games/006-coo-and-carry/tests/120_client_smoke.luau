-- 120 client smoke test (ui-engineer): really constructs and drives every UI and View module on the headless server,
-- with a stand-in local player, PlayerGui, characters and RenderStepped (UI/Ctx.Test; nothing changes on a real
-- client). Payloads are RECORDED from the real Game in a scripted session (intro, trade, Flash, mail, a delivery,
-- dives, loose crates, a snatch), then replayed into the client; kinds the server can't make yet (G5) are hand-made
-- from contract §9. Fails on any client error or warning (Ctx reports + LogService during the client phase).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LogService = game:GetService("LogService")
local HttpService = game:GetService("HttpService")
local SP = game:GetService("StarterPlayer").StarterPlayerScripts.Client

local Rules = require(RS.Shared.Rules) :: any
local Content = require(RS.Shared.Content) :: any
local Theme = require(RS.Shared.Theme) :: any

---------------------------------------------------------------- 1. record real payloads from the server
local recorded: { { any } } = {} -- { kind, data } for the local bird, in order
local others: { { any } } = {}
local myKey, otherKey = "p1", "p2"
local recordNotes: { string } = {}

local function record()
	local Game = require(SSS.Server.Game) :: any
	local T = Game.Test
	T.boot(120)
	local h = T.add("Smoke", { pos = Vector3.new(0, 120, 600), introDone = false, cargo = {} })
	local h2 = T.add("Other", { pos = Vector3.new(0, 260, -15), fledged = true, cargo = { { g = "Fish", n = 9, npc = false } } })
	myKey, otherKey = T.key(h), T.key(h2)
	local function step(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			table.insert(recordNotes, name .. ": " .. tostring(err))
		end
	end
	step("intro", function()
		T.intro(h)
		T.run(0.5, 0.05)
		T.introDone(h)
		T.run(0.3, 0.05)
	end)
	step("flash", function()
		T.forceFlash("Millwhistle", "Crusts", 20)
		T.run(0.2, 0.05)
	end)
	step("trade", function()
		T.setCoins(h, 500)
		T.trip(h, "Crumbsby", "Millwhistle")
		T.run(0.3, 0.05)
	end)
	step("deliver", function()
		T.deliver(h, 1)
		T.run(0.3, 0.05)
	end)
	step("dives", function()
		T.setTier(h, "satchel", 3)
		T.seedCargo(h, { { g = "Teacups", n = 6, npc = false }, { g = "Fish", n = 6, npc = false } })
		T.place(h, Vector3.new(0, 260, 0), Vector3.zero, Vector3.new(0, 0, -1))
		T.run(0.3, 0.05)
		T.forceDive(myKey, { hit = true })
		T.run(2.2, 0.05)
		T.forceDive(myKey, { hit = false })
		T.run(2.2, 0.05)
		T.run(5, 0.1)
	end)
	step("snatch", function()
		T.place(h2, Vector3.new(0, 260, 12), Vector3.zero, Vector3.new(0, 0, -1))
		T.run(0.5, 0.05)
		T.snatch(h2, myKey)
		T.run(1.5, 0.05)
	end)
	for _, p in T.events(h) do
		table.insert(recorded, p)
	end
	for _, p in T.events(h2) do
		table.insert(others, p)
	end
end

---------------------------------------------------------------- 2. the client under test
local Ctx: any = nil
local fbCalls: { { any } } = {}
local logBad: { string } = {}
local logConn: RBXScriptConnection? = nil
local hidden: Instance? = nil
local lp: any = nil

local function kinds(list: { { any } }): { [string]: boolean }
	local k = {}
	for _, p in list do
		k[p[1]] = true
	end
	return k
end

local function fbHas(fn: string, pat: string): boolean
	for _, c in fbCalls do
		if c[1] == fn and type(c[2]) == "string" and string.find(c[2], pat, 1, true) then
			return true
		end
	end
	return false
end

local function run(seconds: number, pump: (() -> ())?)
	local t = 0
	while t < seconds do
		local dt = task.wait()
		if pump then
			pump()
		end
		Ctx.Test.step(dt)
		t += dt
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
end

test("120 record real server payloads", function()
	record()
	expect(#recorded > 10, "recorded " .. #recorded .. " events; notes: " .. table.concat(recordNotes, "; "))
	local k = kinds(recorded)
	for _, need in { "intro", "dive", "diveEnd", "loose", "looseEnd" } do
		expect(k[need], "recorded a real " .. need .. " (notes: " .. table.concat(recordNotes, "; ") .. ")")
	end
end)

test("120 every UI and View module starts and runs with a stand-in local player", function()
	-- the server side must not answer: hide the remotes for the client phase (restored at the end)
	local rem = RS:FindFirstChild("Remotes")
	if rem then
		rem.Parent = nil
		hidden = rem
	end
	Ctx = require(SP.UI.Ctx) :: any
	local uid = tonumber(string.match(myKey, "^p(%-?%d+)$")) or 1
	lp = Ctx.Test.enable({ name = "Smoke", userId = uid, pos = Vector3.new(0, 120, 600) })
	for k, v in { KitCoins = 120, Load = 0, Cap = 15, Tubes = "000", Tower = "", Zone = "low", Satchel = 2, Wings = 1, Roost = 2, Plot = 3, Ready = true, Fledgling = false, SpeedMult = 1, Fill = 0, StaminaMax = 100, DashCd = 4, PerchAt = "" } do
		lp:SetAttribute(k, v)
	end
	-- the Kit Feedback layer needs a real PlayerGui: record its calls instead (and check their arguments)
	local F = require(RS.Lib.Kit.UI.Feedback) :: any
	F.screen = Instance.new("ScreenGui")
	for _, fn in { "toast", "banner", "float", "floatScreen", "floatAt", "flash", "shake", "confetti", "pop" } do
		F[fn] = function(...)
			local a = { ... }
			table.insert(fbCalls, { fn, a[1], a[2], a[3] })
			if (fn == "toast" or fn == "banner") and type(a[1]) ~= "string" then
				table.insert(logBad, "Feedback." .. fn .. " got a " .. typeof(a[1]))
			end
		end
	end
	logConn = LogService.MessageOut:Connect(function(m: string, t: Enum.MessageType)
		if (t == Enum.MessageType.MessageWarning or t == Enum.MessageType.MessageError) and not string.find(m, "[Control]", 1, true) then
			table.insert(logBad, m)
		end
	end)
	local View = require(SP.View) :: any
	local UI = require(SP.UI) :: any
	View.Start()
	UI.Start()
	run(1.5)
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	expect(pg:FindFirstChild("CooHud") ~= nil, "the HUD ScreenGui exists")
	local hud = pg:FindFirstChild("CooHud")
	for _, n in { "Coins", "Tubes", "Load", "Compass", "Status", "Order" } do
		expect(hud:FindFirstChild(n, true) ~= nil, "HUD part " .. n)
	end
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, "start: " .. table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 replay every recorded GameEvent, open and close every panel, 8 reactions", function()
	for _, p in recorded do
		Ctx.emit(p[1], p[2])
		run(0.03)
	end
	run(1)
	-- every hand-made kind the server didn't send (contract §9 shapes)
	local k = kinds(recorded)
	local t = now()
	local hand: { [string]: any } = {
		snap = { pos = Vector3.new(0, 120, 600) },
		knock = { dir = Vector3.new(1, 0, 0), dist = 20 },
		reading = { to = "GrannyPip" },
		upgraded = { id = "satchel3", kind = "satchel" },
		full = { id = 77 },
		hint = { id = "Hawks" },
		introRing = { i = 1, of = 3 },
		buyFail = { reason = "funds" },
		homing = { ["until"] = t + 3 },
		sploosh = {},
		missed = { id = 77, by = otherKey },
		finale = { arc = "Whistle" },
		bought = { good = "Crusts", n = 6, cost = 24, prices = { 4, 4, 4, 4, 4, 4 } },
		sold = { good = "Crusts", coins = 9, total = 9, left = 5 },
		soldDone = { units = 6, total = 54 },
		pay = { reason = "sale", lines = { { key = "Sale", amount = 54 } }, total = 54 },
	}
	for kind, d in hand do
		if not k[kind] then
			Ctx.emit(kind, d)
			run(0.05)
		end
	end
	-- panels: every perch pad kind opens its panel, then closes
	for _, pad in { "Crumbsby.Stall", "Crumbsby.Chute", "Crumbsby.Board", "Roost.Counter", "Roost.Board", "Millwhistle.Chute", "Rindleford.Stall" } do
		lp:SetAttribute("PerchAt", pad)
		run(0.4)
		lp:SetAttribute("PerchAt", "")
		run(0.2)
	end
	-- all 8 delivery reactions (a recorded delivery as the template when there is one)
	local DeliveryView = require(SP.View.DeliveryView) :: any
	local tmpl: any = nil
	for _, p in recorded do
		if p[1] == "delivered" then
			tmpl = p[2]
		end
	end
	local ids = {}
	for id in Content.Recipients do
		table.insert(ids, id)
	end
	table.sort(ids)
	local i = 0
	for react in Theme.Reactions do
		if type(Theme.Reactions[react]) == "table" then
			i += 1
			local d = table.clone(tmpl or { text = "Dear you", say = "Oh!", coins = 12 })
			d.react = react
			d.to = ids[((i - 1) % #ids) + 1]
			DeliveryView.play(d, i % 2 == 1)
		end
	end
	expect(i == 8, "8 reactions, got " .. i)
	run(5)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 danger: a hawk dive (hit + dodge), loose crates, the Snatch, Postbirds from the stream", function()
	local ActorView = require(SP.View.ActorView) :: any
	local SnatchView = require(SP.View.SnatchView) :: any
	local LooseView = require(SP.View.LooseView) :: any
	-- Control's buttons don't run headless: hand Buttons stand-in frames so the SNATCH / HOME dressing runs
	local Control = require(SP.Control) :: any
	local B = Control.Buttons
	for _, n in { "home", "snatch" } do
		if B[n] == nil then
			local f = Instance.new("Frame")
			local l = Instance.new("TextLabel")
			l.Name = "Label"
			l.Parent = f
			Instance.new("UIStroke").Parent = f
			f.Parent = lp:FindFirstChildOfClass("PlayerGui")
			B[n] = f
		end
	end
	local root = lp.Character.HumanoidRootPart
	root.CFrame = CFrame.new(0, 260, 0)
	lp:SetAttribute("Zone", "high")
	lp:SetAttribute("Load", 12)
	lp:SetAttribute("Tower", "TTFF")
	local me = myKey
	local function pump()
		local p = root.Position
		ActorView.ingest(Rules.packActors({
			{ id = 1, kind = 1, state = 0, pos = p + Vector3.new(0, 60, 140), yaw = 0, vy = 0 },
			{ id = 1, kind = 2, state = 0, pos = p + Vector3.new(0, 0, -15), yaw = 0, vy = 0 },
			{ id = 2, kind = 2, state = 1, pos = p + Vector3.new(40, -20, 0), yaw = 90, vy = 0 },
		}))
	end
	local npcs = Instance.new("Folder")
	npcs.Name = "Npcs"
	local n1 = Instance.new("Folder")
	n1.Name = "n1"
	n1:SetAttribute("Tower", "SSH")
	n1:SetAttribute("Name", "Pidge")
	n1:SetAttribute("DizzyUntil", now() + 1)
	n1.Parent = npcs
	npcs.Parent = workspace
	run(1, pump)
	expect(ActorView.pos("n1") ~= nil and ActorView.pos("h1") ~= nil, "actors rendered from the stream")
	-- dive: hit
	local t = now()
	Ctx.emit("dive", { key = "h1", target = me, impactAt = t + 1.5, from = root.Position + Vector3.new(0, 60, 140) })
	run(1.7, pump)
	Ctx.emit("diveEnd", { key = "h1", target = me, result = "hit" })
	t = now()
	Ctx.emit("loose", { item = { id = 901, kind = "crate", g = "Fish", n = 3, npc = false, p0 = root.Position + Vector3.new(0, 3, 0), v0 = Vector3.new(25, 3, 0), t0 = t, victim = me, head = me, headUntil = t + 1, expireAt = t + 4 } })
	Ctx.emit("loose", { item = { id = 902, kind = "crate", g = "Teacups", n = 3, npc = false, p0 = root.Position + Vector3.new(5, 3, 0), v0 = Vector3.new(-25, 3, 0), t0 = t, victim = me, head = me, headUntil = t + 1, expireAt = t + 4 } })
	Ctx.emit("loose", { item = { id = 903, kind = "crate", g = "Crusts", n = 3, npc = true, p0 = root.Position + Vector3.new(0, 3, 5), v0 = Vector3.new(0, 3, 25), t0 = t, victim = "n1", head = "n1", headUntil = t + 1, expireAt = t + 4 } })
	expect(LooseView.count() >= 3, "loose crates drawn")
	run(1, pump)
	Ctx.emit("looseEnd", { id = 901, how = "caught", by = me })
	Ctx.emit("looseEnd", { id = 902, how = "shatter" })
	Ctx.emit("missed", { id = 903, by = otherKey })
	Ctx.emit("looseEnd", { id = 903, how = "sea" })
	run(1, pump)
	expect(fbHas("toast", "BONKED"), "BONKED toast")
	-- dive: dodge
	t = now()
	Ctx.emit("dive", { key = "h1", target = me, impactAt = t + 1.5 })
	run(1.6, pump)
	Ctx.emit("diveEnd", { key = "h1", target = me, result = "dodge" })
	run(1, pump)
	expect(fbHas("toast", "DODGE"), "DODGE toast")
	-- the Snatch: lock-on from rendered positions
	Ctx.emit("snatchable", { ids = { "n1" } })
	Ctx.emit("eyes", { ids = { "n1" } })
	run(0.6, pump)
	do
		local e1, w1 = Ctx.Test.report()
		local TV = require(SP.View.TelegraphView) :: any
		local Who = require(SP.View.Who) :: any
		local r = Who.root()
		expect(SnatchView.target() == "n1", "SNATCH locks the Postbird ahead: " .. tostring(SnatchView.target()) .. " threat=" .. tostring(TV.threat())
			.. " root=" .. tostring(r and r.Position) .. " n1=" .. tostring(ActorView.pos("n1")) .. " load=" .. tostring(lp:GetAttribute("Load"))
			.. " | " .. table.concat(e1, ";") .. table.concat(w1, ";") .. table.concat(logBad, ";"))
	end
	SnatchView.press()
	for _, r in { "hit", "miss", "countered", "refused", "late" } do
		Ctx.emit("snatchEnd", { a = me, b = "n1", result = r })
		run(0.2, pump)
	end
	-- you are the target: a player snatches at you
	local p2 = Ctx.Test.addPlayer("Other", tonumber(string.match(otherKey, "^p(%-?%d+)$")) or 2, root.Position + Vector3.new(0, 0, 12))
	p2:SetAttribute("Tower", "CCF")
	p2:SetAttribute("Fledgling", true)
	p2:SetAttribute("RuffledUntil", now() + 5)
	p2:SetAttribute("LungeAt", now())
	Ctx.emit("glint", { from = otherKey, t0 = now() })
	run(0.6, pump)
	Ctx.emit("snatchEnd", { a = otherKey, b = me, result = "countered" })
	run(0.3, pump)
	Ctx.emit("glint", { from = otherKey, t0 = now() })
	run(0.3, pump)
	Ctx.emit("snatchEnd", { a = otherKey, b = me, result = "hit" })
	run(0.5, pump)
	-- replay the recorded snatch-side events of the other bird too (real shapes)
	for _, p in others do
		if p[1] == "snatchEnd" or p[1] == "lunge" or p[1] == "snatchable" then
			Ctx.emit(p[1], p[2])
		end
	end
	Ctx.emit("snatchable", { ids = {} })
	Ctx.emit("eyes", { ids = {} })
	run(0.5, pump)
	npcs:Destroy()
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 a Big Order from start to podium, HOME, respawn, a player joining and leaving", function()
	local BeaconView = require(SP.View.BeaconView) :: any
	local t = now()
	local tally = HttpService:JSONEncode({ { id = myKey, name = "Smoke", n = 4 }, { id = "n1", name = "Pidge", n = 2 } })
	for k, v in { OrderTown = "Saucerton", OrderGood = "Fish", OrderNeed = 18, OrderGot = 4, OrderUntil = t + 25, OrderTally = tally } do
		workspace:SetAttribute(k, v)
	end
	lp:SetAttribute("Tower", "FF")
	run(1)
	expect(fbHas("banner", Content.BigOrder.Title), "BIG ORDER! banner")
	expect(BeaconView.town() == "Saucerton", "beacon at the bell town")
	Ctx.emit("order", { what = "delivered", qty = 4, coins = 96, first = true })
	run(0.5)
	workspace:SetAttribute("OrderGot", 18)
	run(0.8)
	expect(fbHas("banner", Content.BigOrder.Filled), "FILLED! banner")
	workspace:SetAttribute("OrderTown", "")
	run(0.6)
	Ctx.emit("pay", { reason = "order", lines = { { key = "Podium", amount = 54 } }, total = 54 })
	run(0.5)
	expect(fbHas("toast", "1st!"), "podium toast")
	-- a fizzled one, with the last-30-s pulse
	t = now()
	for k, v in { OrderTown = "Gullhaven", OrderGood = "Seeds", OrderNeed = 30, OrderGot = 3, OrderUntil = t + 2, OrderTally = "" } do
		workspace:SetAttribute(k, v)
	end
	run(2.8)
	expect(fbHas("banner", Content.BigOrder.Fizzled), "fizzled banner")
	for _, k in { "OrderTown", "OrderGood", "OrderNeed", "OrderGot", "OrderUntil", "OrderTally" } do
		workspace:SetAttribute(k, nil)
	end
	-- HOME: locked (bag), ready, homing -> arrival
	local Home = require(SP.UI.Home) :: any
	expect((Home.state()) == "locked", "locked with crates")
	lp:SetAttribute("Load", 0)
	lp:SetAttribute("Tower", "")
	lp:SetAttribute("Tubes", "000")
	run(0.3)
	expect((Home.state()) == "ready", "ready when empty: " .. tostring((Home.state())))
	Home.press()
	lp:SetAttribute("HomingUntil", now() + 1)
	Ctx.emit("homing", { ["until"] = now() + 1 })
	run(1.8)
	expect(fbHas("toast", Content.Misc.HomeArrive), "home arrival toast")
	expect((Home.state()) == "cooldown", "cooldown after HOME")
	-- respawn and zone changes
	Ctx.Test.character(lp, Vector3.new(320, 30, 1050))
	lp:SetAttribute("Zone", "safe")
	run(0.8)
	Ctx.Test.character(lp, Vector3.new(0, 260, 0))
	lp:SetAttribute("Zone", "high")
	run(0.8)
	-- a player joins (tower, roost, tags) and leaves
	local p3 = Ctx.Test.addPlayer("Newbie", 777, Vector3.new(10, 120, 600))
	p3:SetAttribute("Tower", "SSCC")
	p3:SetAttribute("Plot", 5)
	p3:SetAttribute("Roost", 4)
	p3:SetAttribute("DizzyUntil", now() + 2)
	p3:SetAttribute("DashAt", now())
	run(1)
	Ctx.Test.removePlayer(p3)
	run(1)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 the Dive (every bird), the crate pool flush, audio rules", function()
	local DiveView = require(SP.View.DiveView) :: any
	local TowerView = require(SP.View.TowerView) :: any
	local TowerMath = require(SP.View.TowerMath) :: any
	local AudioView = require(SP.View.AudioView) :: any
	-- pure: tuck eases in, release starts the swoop, both settle
	local st = { tuck = 0, swoop = 0, on = false, swoopUntil = 0 }
	for _ = 1, 30 do
		DiveView.step(st, true, 1 / 60, 10, 1)
	end
	expect(st.tuck > 0.95 and st.swoop == 0, "tucked " .. st.tuck)
	DiveView.step(st, false, 1 / 60, 10.5, 1)
	expect(st.swoop > 0.9, "swoop on release " .. st.swoop)
	DiveView.step(st, false, 1 / 60, 11.6, 1)
	expect(st.swoop == 0, "swoop ends")
	-- the tower bends back and stays on the bird
	local ts = TowerMath.newState()
	for _ = 1, 120 do
		TowerMath.step(ts, 1 / 60, Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))
		TowerMath.dive(ts, 1 / 60, 1, math.random() - 0.5)
	end
	expect(ts.lean.Y < -0.3 and ts.lean.Magnitude <= TowerMath.LeanMax * 1.4 + 1e-6, "bent back, bounded: " .. tostring(ts.lean))
	-- a stand-in DASH button so the "hold to dive" chevron runs
	local cb = Instance.new("ScreenGui")
	cb.Name = "ControlButtons"
	local db = Instance.new("Frame")
	db.Name = "DashBtn"
	Instance.new("UIStroke").Parent = db
	db.Parent = cb
	cb.Parent = lp:FindFirstChildOfClass("PlayerGui")
	-- you and another bird dive, then let go
	local p4 = Ctx.Test.addPlayer("Diver", 4242, Vector3.new(20, 250, 0))
	p4:SetAttribute("Tower", "FFCC")
	lp:SetAttribute("Tower", "SSFF")
	run(0.3)
	lp:SetAttribute("Diving", true)
	p4:SetAttribute("Diving", now())
	run(1)
	expect(DiveView.get(lp).tuck > 0.9 and DiveView.get(p4).tuck > 0.9, "both tucked")
	expect(db:FindFirstChild("CooDiveCue") ~= nil, "DASH shows hold-to-dive")
	local look = lp.Character:FindFirstChild("Look")
	expect(look and look:FindFirstChild("CooDiveTrail", true) ~= nil, "wing-tip trails")
	lp:SetAttribute("Diving", false)
	p4:SetAttribute("Diving", 0)
	run(0.2)
	expect(DiveView.get(lp).swoop > 0.5, "release swoop")
	run(1.3)
	expect(DiveView.get(lp).tuck < 0.05 and DiveView.get(lp).swoop == 0, "settled")
	Ctx.Test.removePlayer(p4)
	-- the Gear pack arriving late: every pooled part crate goes, towers rebuild
	TowerView.flush()
	run(0.5)
	expect(TowerView.count() > 0, "towers rebuilt after the flush: " .. TowerView.count())
	-- audio: the music rules (the ids aren't in this build: every play is silent-safe)
	expect(AudioView.want({ order = true }) == "BigOrder" and AudioView.want({ high = true }) == "HighSky" and AudioView.want({}) == "LowSky", "music rules")
	AudioView.play("HawkScreech")
	workspace:SetAttribute("OrderTown", "Crumbsby")
	workspace:SetAttribute("OrderUntil", now() + 10)
	expect(AudioView.track() == "BigOrder", "Big Order music")
	workspace:SetAttribute("OrderTown", nil)
	workspace:SetAttribute("OrderUntil", nil)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 audio: real AudioIds, every name wired, loops made once, no spam, mutes, stinger timing", function()
	local AudioView = require(SP.View.AudioView) :: any
	local Ids = require(RS.Shared.AudioIds) :: any
	local SoundService = game:GetService("SoundService")
	local t0 = os.clock()
	while not AudioView.ready() and os.clock() - t0 < 5 do
		run(0.1)
	end
	expect(AudioView.ready(), "AudioIds loaded for real")
	local function has(n: string): boolean
		local v = Ids.Sfx[n] or Ids.Music[n] or Ids.Loops[n]
		return type(v) == "number" and v > 0
	end
	for _, n in AudioView.NAMES do
		expect(has(n), "id for " .. n)
	end
	for id, v in Ids.Voices do
		expect(has(v.sfx), "voice " .. id .. " -> " .. v.sfx)
	end
	for k, n in Ids.Reactions do
		expect(has(n) and Theme.Reactions[k] ~= nil, "stinger " .. k)
	end
	for t, n in Ids.TownMusic do
		expect(has(n), "town music " .. t)
	end
	-- the other way round: every id in the table is played by something
	local used: { [string]: boolean } = {}
	for _, n in AudioView.NAMES do
		used[n] = true
	end
	for _, v in Ids.Voices do
		used[v.sfx] = true
	end
	for _, n in Ids.Reactions do
		used[n] = true
	end
	for _, n in Ids.TownMusic do
		used[n] = true
	end
	for _, group in { Ids.Sfx, Ids.Music, Ids.Loops } do
		for n in group do
			expect(used[n], "wired: " .. n)
		end
	end
	for n in Ids.Mix do
		expect(has(n), "Mix entry has an id: " .. n)
	end
	-- music rules, moderation fallbacks, the Deadpan tick inside its pause
	expect(AudioView.want({ town = "Gullhaven", high = false }) == "Town_Gullhaven", "town music in the low sky")
	expect(AudioView.want({ town = "Gullhaven", high = false, bad = { Town_Gullhaven = true } }) == "LowSky", "a track in review falls back")
	expect(AudioView.want({ order = true, town = "Gullhaven" }) == "BigOrder", "Big Order wins")
	local amb = AudioView.amb({ town = "Gullhaven" })
	expect(amb.AmbTown and amb.AmbSea, "Gullhaven: town + sea ambience")
	expect(AudioView.amb({ town = "Crumbsby", bad = { AmbTown = true } }).AmbCountry, "AmbTown in review -> country")
	local MailMath = require(SP.UI.MailMath) :: any
	local sc = MailMath.script("Deadpan", 40, 40, 3)
	local at = AudioView.stingerAt("Deadpan", sc)
	expect(at > sc.readEnd and at < sc.react, "Deadpan tick inside the pause")
	expect(AudioView.stingerAt("Cheer", MailMath.script("Cheer", 40, 40, 3)) == MailMath.script("Cheer", 40, 40, 3).react, "others on the pose")
	expect(AudioView.sellPitch(1) == 1 and AudioView.sellPitch(99) == 2 and AudioView.sellPitch(3) > AudioView.sellPitch(2), "sell pitch climbs")
	-- loops: walk through every place twice; each looped Sound exists once
	local root = lp.Character.HumanoidRootPart
	for _ = 1, 2 do
		for _, spot in { { "low", Vector3.new(0, 120, 300) }, { "high", Vector3.new(0, 260, 300) }, { "safe", Vector3.new(0, 40, 850) }, { "low", Vector3.new(1300, 60, 0) } } do
			lp:SetAttribute("Zone", spot[1])
			root.CFrame = CFrame.new(spot[2])
			run(0.6)
		end
	end
	local made = 0
	for n, snd in AudioView.loops() do
		made += 1
		expect(snd.Looped and snd.Parent == SoundService, "loop " .. n)
	end
	local inService = 0
	for _, c in SoundService:GetChildren() do
		if string.sub(c.Name, 1, 8) == "CooLoop_" then
			inService += 1
		end
	end
	expect(made >= 4 and inService == made, "loops made once: " .. made .. " / " .. inService)
	-- spam: 40 flaps and coins at once -> one each; copies capped; one-shots clean up
	local n = 0
	for _ = 1, 40 do
		if AudioView.play("FlapLight") then
			n += 1
		end
		if AudioView.play("Coins") then
			n += 1
		end
	end
	expect(n == 2, "repeats capped: " .. n)
	for _ = 1, 10 do
		AudioView.play("Bell")
		run(0.05)
	end
	local live = 0
	for _, c in SoundService:GetChildren() do
		if c.Name == "Coo_Bell" then
			live += 1
		end
	end
	expect(live <= 4, "<= 4 copies of one sound: " .. live)
	AudioView.play("CrateTumble", { at = Vector3.new(0, 100, 0) })
	AudioView.voice("GrannyPip", nil, true)
	AudioView.react("Deadpan", nil, true)
	-- mutes
	AudioView.setMute("music", true)
	run(1)
	expect(SoundService.CooMusic.Volume < 0.1 and AudioView.muted("music"), "music muted")
	AudioView.setMute("music", false)
	AudioView.setMute("sfx", true)
	run(1)
	expect(SoundService.CooMusic.Volume > 0.5 and SoundService.CooSfx.Volume < 0.1, "effects muted, music back")
	AudioView.setMute("sfx", false)
	local hud = lp:FindFirstChildOfClass("PlayerGui"):FindFirstChild("CooHud")
	expect(hud and hud:FindFirstChild("Mute") and hud.Mute:FindFirstChild("Music") and hud.Mute:FindFirstChild("Effects"), "mute toggles in the HUD")
	-- one-shots are gone after their 8 s cap
	run(8.5)
	local left = 0
	for _, c in SoundService:GetChildren() do
		if string.sub(c.Name, 1, 4) == "Coo_" then
			left += 1
		end
	end
	expect(left == 0, "one-shots cleaned up: " .. left)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 Control: what runs headless (reported, never edited by the UI side)", function()
	local Control = require(SP.Control) :: any
	local notes = {}
	local conn = LogService.MessageOut:Connect(function(m: string, t: Enum.MessageType)
		if t ~= Enum.MessageType.MessageOutput and t ~= Enum.MessageType.MessageInfo then
			table.insert(notes, m)
		end
	end)
	local ok, err = pcall(Control.Start)
	task.wait(0.5)
	conn:Disconnect()
	print("[120] Control.Start ok=" .. tostring(ok) .. " " .. tostring(err) .. " | " .. table.concat(notes, " || "))
	for _, n in { "Input", "Pilot", "Cam", "Buttons" } do
		expect(type(Control[n]) == "table", "Control." .. n .. " loads")
	end
	-- Control reads the real Players.LocalPlayer (nil on a server): its getters can't run here; report, don't fail
	for _, fn in { "dashState", "stamina", "root", "speed", "inRibbon" } do
		local f = Control.Pilot[fn]
		if type(f) == "function" then
			local okF, v = pcall(f)
			print("[120] Pilot." .. fn .. " headless: " .. (if okF then "ok " .. typeof(v) else "ERR " .. tostring(v)))
		end
	end
end)

test("120 cleanup", function()
	if logConn then
		logConn:Disconnect()
	end
	if hidden then
		hidden.Parent = RS
	end
	expect(true, "")
end)
