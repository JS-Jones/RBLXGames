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

test("120 FULL DELIVERY: teach (objective, chip, board badge), both orders of the moment; first-minute tips", function()
	local FullMath = require(SP.UI.FullMath) :: any
	local HudMath = require(SP.UI.HudMath) :: any
	local HudSlots = require(SP.UI.HudSlots) :: any
	local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
	local Market = require(RS.Shared.Market) :: any
	local Full = require(SP.UI.Full) :: any
	local Guide = require(SP.UI.Guide) :: any
	-- pure
	local towns = { { id = "Crumbsby", center = Vector3.new(0, 0, 850), safe = 220 } }
	expect(FullMath.area(Vector3.new(0, 50, 1100), towns, 80) == "Crumbsby" and FullMath.area(Vector3.new(0, 50, 1200), towns, 80) == nil, "area = Safe Roof + margin")
	local v = FullMath.newVisit("Millwhistle")
	table.insert(v.letters, { uid = 1, t = 100, paid = false })
	expect(FullMath.state({ visit = v, now = 110, window = 60, minWeight = 3, tubeTowns = {}, sellable = true }) == "sell", "letter here + goods = sell")
	expect(FullMath.state({ visit = v, now = 170, window = 60, minWeight = 3, tubeTowns = {}, sellable = true }) == nil, "window over")
	local v2 = FullMath.newVisit("Millwhistle")
	table.insert(v2.sales, { t = 100, w = 2 })
	expect(FullMath.state({ visit = v2, now = 101, window = 60, minWeight = 3, tubeTowns = { "Millwhistle" } }) == nil, "under MinWeight")
	table.insert(v2.sales, { t = 101, w = 1 })
	expect(FullMath.state({ visit = v2, now = 102, window = 60, minWeight = 3, tubeTowns = { "Millwhistle" } }) == "mail", "sold here + letter here = mail")
	local st = FullMath.stock({ here = "Crumbsby", tubeTowns = { "Millwhistle" }, cargoGoods = {}, makes = Market.makes, wants = Market.wants, room = 6 })
	expect(st and st.good == "Crusts" and st.town == "Millwhistle", "stock: Crusts for Millwhistle")
	expect(FullMath.stock({ here = "Crumbsby", tubeTowns = { "Millwhistle" }, cargoGoods = { "Crusts" }, makes = Market.makes, wants = Market.wants, room = 6 }) == nil, "already carrying")
	expect(FullMath.match({ "Millwhistle" }, { "Crusts" }, Market.wants) == "Millwhistle" and FullMath.match({ "Gullhaven" }, { "Crusts" }, Market.wants) == nil, "match")
	local k, p = HudMath.objective({ tubes = "1", load = 0, stock = { good = "Crusts", town = "Millwhistle" } })
	expect(k == "Stock" and p.good == "Crusts", "objective Stock")
	expect(HudMath.objective({ tubes = "1", load = 3, full = "sell" }) == "FullSell" and HudMath.objective({ tubes = "1", full = "mail" }) == "FullMail", "objective full steps")
	local lowChips = HudMath.chips({ zone = "low", fledgling = true, par = "Par", full = true, onTheWay = true })
	expect(not table.find(lowChips, "Fledgling") and table.find(lowChips, "Par") and table.find(lowChips, "OnTheWayFull") and not table.find(lowChips, "OnTheWay"), "chips: " .. table.concat(lowChips, ","))
	for _, key in lowChips do
		expect(Content.Hud[key] ~= nil, "Content.Hud." .. key)
	end
	for _, key in { "Full", "Stock", "FullSell", "FullMail", "Dive", "DiveKeyboard", "DivePad", "DiveRelease", "Glide", "FlapKeyboard" } do
		expect(type(Content.Hints[key]) == "string", "Content.Hints." .. key)
	end
	-- the docked toasts never cover a slot (a small phone may reach over the compass's right end only)
	for _, d in HudLayout.Devices do
		local L = HudLayout.compute(HudSlots.slots, d.w, d.h, { touch = d.touch, small = d.small, exclusive = HudSlots.opts.exclusive })
		local r = HudMath.toastRect(L)
		expect(r.x >= 0 and r.x + r.w <= d.w and r.w >= 200, d.name .. " toasts on screen " .. r.x .. "+" .. r.w)
		for n, sr in L.rects do
			if not (d.name == "smallPhone" and n == "Compass") then
				expect(not HudLayout.hits(r, sr), d.name .. ": toasts x " .. n)
			end
		end
		for z, zr in L.zones do
			expect(not HudLayout.hits(r, zr), d.name .. ": toasts x " .. z)
		end
	end
	-- the client: Pip delivered, Barnaby's reply in the tube, empty bag in Crumbsby
	local root = lp.Character.HumanoidRootPart
	local hud = lp:FindFirstChildOfClass("PlayerGui"):FindFirstChild("CooHud")
	local objective = hud:FindFirstChild("Objective", true):FindFirstChild("Text")
	-- the recorded session's Market Flash (server test clock) would own the objective line
	for _, k in { "FlashTown", "FlashGood", "FlashUntil" } do
		workspace:SetAttribute(k, nil)
	end
	lp:SetAttribute("PerchAt", "")
	lp:SetAttribute("Zone", "safe")
	lp:SetAttribute("Diving", false)
	root.CFrame = CFrame.new(0, 40, 850)
	local letter = { uid = 501, kind = "oneoff", from = "GrannyPip", to = "Barnaby", town = "Millwhistle", postage = 16, tip = 10, text = "Hi", say = "Oh!", react = "Cheer" }
	Ctx.emit("mail", { tube = { letter }, offers = { letter, { uid = 502, kind = "oneoff", from = "GrannyPip", to = "Bess", town = "Saucerton", postage = 20, tip = 12 } } })
	Ctx.emit("cargo", { cargo = {} })
	lp:SetAttribute("Tubes", "100")
	lp:SetAttribute("Load", 0)
	lp:SetAttribute("Cap", 15)
	run(0.6)
	local stock = Full.hud().stock
	expect(stock and stock.good == "Crusts" and stock.town == "Millwhistle", "stock objective state")
	expect(string.find(objective.Text, "Crusts", 1, true) ~= nil and string.find(objective.Text, "Millwhistle", 1, true) ~= nil, "objective says what to fill: " .. objective.Text)
	-- the board: the Millwhistle letter wears the x2 badge, the Saucerton one doesn't; its card has the x2 line
	lp:SetAttribute("PerchAt", "Crumbsby.Board")
	run(0.5)
	local board = hud:FindFirstChild("Board", true)
	expect(board and board.Card1.X2.Visible and not board.Card2.X2.Visible, "x2 badge on the matching letter only")
	expect(board.Card1.Town.Text == "Millwhistle", "the card names the town: " .. board.Card1.Town.Text)
	local Mail = require(SP.UI.Mail) :: any
	Mail.open(letter, { take = 1 })
	local lc = hud:FindFirstChild("LetterCard")
	expect(string.find(lc.Pay.Text, "Crusts", 1, true) ~= nil, "letter card: bring Crusts too: " .. lc.Pay.Text)
	Mail.close()
	lp:SetAttribute("PerchAt", "")
	-- fill up: SAME TOWN: x2! lights and the Full hint explains it once
	Ctx.emit("cargo", { cargo = { { g = "Crusts", n = 6, npc = false } } })
	lp:SetAttribute("Load", 6)
	run(0.8)
	local chip = hud:FindFirstChild("OnTheWayFull", true)
	expect(chip and chip.Visible, "SAME TOWN: x2! chip")
	local guide = hud:FindFirstChild("Guide")
	expect((guide.Visible and guide.Text.Text == Content.Hints.Full) or Guide.seen("Full"), "the Full hint is shown, queued or done: " .. guide.Text.Text)
	-- letter first: deliver at Millwhistle, then the objective says sell, then the sale + fullDelivery -> the stamp
	root.CFrame = CFrame.new(-1000, 40, 250)
	run(0.4)
	Ctx.emit("delivered", { uid = 501, to = "Barnaby", town = "Millwhistle", text = "Hi", say = "Oh!", react = "Cheer", coins = 26, lines = { { key = "Postage", amount = 16 }, { key = "Tip", amount = 10 } } })
	Ctx.emit("mail", { tube = {}, offers = {} })
	lp:SetAttribute("Tubes", "000")
	run(0.5)
	expect(Full.hud().full == "sell", "after the letter: sell here too")
	expect(objective.Text == Content.Hints.FullSell, "objective: " .. objective.Text)
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	lp:SetAttribute("PerchAt", "Millwhistle.Chute")
	local banners0 = 0
	for _, c in fbCalls do
		if c[1] == "banner" then
			banners0 += 1
		end
	end
	for i = 1, 3 do
		Ctx.emit("sold", { good = "Crusts", coins = 9, total = 9 * i, left = 3 - i })
		run(0.1)
	end
	Ctx.emit("fullDelivery", { uid = 501, to = "Barnaby", town = "Millwhistle", coins = 26 })
	run(0.2)
	Ctx.emit("soldDone", { units = 3, total = 27 })
	run(1.2)
	local fg = pg:FindFirstChild("CooFull")
	expect(fg and fg:FindFirstChild("FullStamp") ~= nil, "letter first: the FULL DELIVERY stamp plays after the sale")
	local banners1 = 0
	for _, c in fbCalls do
		if c[1] == "banner" then
			banners1 += 1
		end
	end
	expect(banners1 == banners0, "no SOLD banner on top of the stamp")
	run(2.5)
	expect(fg:FindFirstChild("FullStamp") == nil, "the stamp flew into the coins")
	-- goods first: sold, then the letter with a Full line -> the stamp waits for its coins to land
	lp:SetAttribute("PerchAt", "")
	Ctx.emit("fullDelivery", { uid = 503, to = "BakerDough", town = "Millwhistle", coins = 30 })
	Ctx.emit("delivered", { uid = 503, to = "BakerDough", town = "Millwhistle", text = "Bread!", say = "Hmph.", react = "Stomp", coins = 60, lines = { { key = "Postage", amount = 18 }, { key = "Tip", amount = 12 }, { key = "Full", amount = 30 } } })
	run(1)
	expect(fg:FindFirstChild("FullStamp") == nil, "goods first: waits for the window's coins")
	local t0 = os.clock()
	while fg:FindFirstChild("FullStamp") == nil and os.clock() - t0 < 9 do
		run(0.2)
	end
	expect(fg:FindFirstChild("FullStamp") ~= nil, "goods first: the stamp after the coins land")
	run(3)
	-- the Dive tip: 3 s in the high sky without diving, gone on the first dive
	lp:SetAttribute("Zone", "high")
	root.CFrame = CFrame.new(0, 260, 300)
	run(3.8)
	local tip = hud:FindFirstChild("CooTip", true)
	-- (the earlier Dive test already dived: then the tip has been shown before and stays away)
	expect(tip and (tip.Text.Text == Content.Hints.DiveKeyboard or tip.Text.Text == Content.Hints.Dive), "dive tip: " .. tostring(tip and tip.Text.Text))
	expect(tip.Visible or Guide.seen("Dive"), "dive tip shows until the first dive")
	lp:SetAttribute("Diving", true)
	run(0.6)
	expect(not tip.Visible or tip.Text.Text == Content.Hints.DiveRelease, "dive tip gone on the first dive")
	lp:SetAttribute("Diving", false)
	run(0.5)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 letter stealing: the paper plane, the victim's two seconds, the thief's crooked letter, the sniff, the Second Copy", function()
	local MailMath = require(SP.UI.MailMath) :: any
	local AudioView = require(SP.View.AudioView) :: any
	local LooseView = require(SP.View.LooseView) :: any
	local FullMath = require(SP.UI.FullMath) :: any
	local Mail = require(SP.UI.Mail) :: any
	-- pure: the sniff pause is long, its sound sits inside it; keyboard Buy; the Full stamp shrinks with use
	local sc = MailMath.script("Sniff", 40, 40, 3)
	local at = AudioView.stingerAt("Sniff", sc)
	expect(sc.react - sc.readEnd >= 1.5 and at > sc.readEnd and at < sc.react, "sniff pause")
	expect(MailMath.hint("Buy", true) == "BuyKeyboard" and Content.Hints.BuyKeyboard ~= nil, "keyboard Buy hint")
	expect(FullMath.style(1).hold > FullMath.style(5).hold and FullMath.style(5).hold > FullMath.style(12).hold and FullMath.style(12).confetti == 0, "Full stamp shortens")
	expect(MailMath.stolen({ stolen = true }) and MailMath.stolen({ state = "STOLEN" }) and not MailMath.stolen({}), "stolen")
	local names = { recipient = function(i) return i end, town = function(i) return i end, good = function(i) return i end, spot = function() return "" end, fmt = Ctx.fmt, Board = Content.Board }
	local cv = MailMath.card({ to = "GrannyPip", from = "Barnaby", town = "Crumbsby", postage = 16, stolen = true, parcel = { good = "Fish", qty = 2, price = 9 } }, names)
	expect(cv.tag == Content.Board.Stolen and string.find(cv.pay, "postage only", 1, true) and cv.parcel == nil, "stolen card: " .. cv.pay)
	for _, k in { "LetterOut", "Nicked", "LetterStolen", "LetterLost", "LetterBack", "SecondCopy", "StolenDelivered" } do
		expect(type(Content.Toasts[k]) == "string", "Content.Toasts." .. k)
	end
	-- the client: my story letter is knocked out
	local root = lp.Character.HumanoidRootPart
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	local hud = pg:FindFirstChild("CooHud")
	lp:SetAttribute("PerchAt", "")
	lp:SetAttribute("Zone", "high")
	root.CFrame = CFrame.new(0, 260, 300)
	local mine = { uid = 601, kind = "arc", story = true, from = "GrannyPip", to = "Barnaby", town = "Millwhistle", postage = 16, tip = 10 }
	Ctx.emit("mail", { tube = { mine }, offers = {} })
	lp:SetAttribute("Tubes", "100")
	run(0.3)
	local function letterItem(id: number, uid: number): any
		local t = now()
		return { id = id, kind = "letter", g = "", n = 0, p0 = root.Position + Vector3.new(6, 2, 0), v0 = Vector3.new(20, 3, 0), t0 = t, victim = myKey, head = myKey, headUntil = t + 1, expireAt = t + 8,
			letter = { uid = uid, to = "Barnaby", town = "Millwhistle", story = true, second = false, stolen = false } }
	end
	Ctx.emit("loose", { item = letterItem(950, 601) })
	Ctx.emit("mail", { tube = {}, offers = {} })
	lp:SetAttribute("Tubes", "000")
	run(0.5)
	local stamp = pg:FindFirstChild("CooStamps") and pg.CooStamps:FindFirstChild("Stamp")
	expect(stamp and stamp.Text == Content.Toasts.LetterOut, "CATCH YOUR LETTER! stamp")
	expect(LooseView.myLetter() ~= nil, "my falling letter is tracked")
	local folder = workspace:FindFirstChild("CooLoose")
	local trail = folder and folder:FindFirstChildWhichIsA("Trail", true)
	expect(trail ~= nil, "white paper trail")
	local cl = hud:FindFirstChild("Compass"):FindFirstChild("letter")
	expect(cl and cl.Visible and string.find(cl.Label.Text, Content.Hud.CatchIt, 1, true) ~= nil, "red target on the falling letter: " .. tostring(cl and cl.Label.Text))
	-- someone else catches it: one line names them, then where the Second Copy waits
	Ctx.emit("looseEnd", { id = 950, how = "caught", by = otherKey })
	run(2.2)
	expect(fbHas("toast", "grabbed your letter"), "the thief is named")
	expect(fbHas("toast", Ctx.fmt(Content.Toasts.SecondCopy, { town = "Crumbsby" })), "Second Copy waits in Crumbsby")
	expect(LooseView.myLetter() == nil, "no target after the catch")
	-- another one lands: lost
	Ctx.emit("loose", { item = letterItem(951, 601) })
	run(0.3)
	Ctx.emit("looseEnd", { id = 951, how = "ground" })
	run(0.3)
	expect(fbHas("toast", Content.Toasts.LetterLost), "letter lost")
	-- the thief's side: a stolen letter in MY tube is crooked, crumpled, postage only
	local loot = { uid = 602, kind = "oneoff", stolen = true, from = "Barnaby", to = "GrannyPip", town = "Crumbsby", postage = 16, tip = 10 }
	Ctx.emit("mail", { tube = { loot }, offers = {} })
	lp:SetAttribute("Tubes", "100")
	run(0.6)
	expect(fbHas("toast", Content.Board.Stolen), "NOT YOURS toast")
	local env = hud:FindFirstChild("Tube1", true)
	expect(env and env.Rotation ~= 0 and env:FindFirstChild("Crumple") ~= nil, "crooked crumpled envelope")
	Mail.open(loot, { tube = 1 })
	local lc = hud:FindFirstChild("LetterCard")
	expect(lc.Tag.Text == Content.Board.Stolen and string.find(lc.Pay.Text, "postage only", 1, true) ~= nil, "card: " .. lc.Tag.Text .. " / " .. lc.Pay.Text)
	Mail.close()
	-- the delivery: the reading stops, sniff... sniff, then the line
	local d = { uid = 602, to = "GrannyPip", town = "Crumbsby", text = "Dear Pip, the hens are fine.", say = Content.StolenBy.deadpan, react = "Grumble", stolen = true, coins = 16, lines = { { key = "Postage", amount = 16 } } }
	Ctx.emit("delivered", d)
	run(0.5)
	expect(fbHas("toast", "not yours"), "Delivered (not yours) toast")
	run(8)
	Ctx.emit("mail", { tube = {}, offers = {} })
	lp:SetAttribute("Tubes", "000")
	-- the Second Copy on the board: battered card, crosser stamp
	lp:SetAttribute("PerchAt", "Crumbsby.Board")
	Ctx.emit("mail", { tube = {}, offers = { { uid = 603, kind = "second", second = true, story = true, from = "GrannyPip", to = "Barnaby", town = "Millwhistle", postage = 0, tip = 20 } } })
	run(0.5)
	local board = hud:FindFirstChild("Board", true)
	expect(board.Card1.SecondStamp.Visible and board.Card1.Rotation ~= 0, "battered Second Copy card")
	lp:SetAttribute("PerchAt", "")
	-- a Second Copy read out crossly (no errors)
	local DeliveryView = require(SP.View.DeliveryView) :: any
	DeliveryView.play({ uid = 603, to = "Barnaby", text = "SECOND COPY. Be more CAREFUL.", say = "Took you long enough!", react = "Stomp", second = true, coins = 20 }, true)
	run(7)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 world targets: beams, pills, near ring + glow, the gold chute inside its town, faded under danger", function()
	local TargetView = require(SP.View.TargetView) :: any
	local Mail = require(SP.UI.Mail) :: any
	local L = require(RS.Shared.Layout) :: any
	local root = lp.Character.HumanoidRootPart
	lp:SetAttribute("PerchAt", "")
	for _, k in { "FlashTown", "FlashGood", "FlashUntil" } do
		workspace:SetAttribute(k, nil)
	end
	local a = { uid = 701, kind = "oneoff", from = "GrannyPip", to = "Barnaby", town = "Millwhistle", postage = 16, tip = 10 }
	local b = { uid = 702, kind = "oneoff", from = "GrannyPip", to = "Bess", town = "Saucerton", postage = 20, tip = 12 }
	Ctx.emit("mail", { tube = { a, b }, offers = {} })
	lp:SetAttribute("Tubes", "110")
	root.CFrame = CFrame.new(0, 120, 600)
	run(0.8)
	local st = TargetView.state()
	expect(st.letters == 2 and st.strong ~= nil, "two letter beams, one strong: " .. tostring(st.strong))
	local folder = workspace:FindFirstChild("CooTargets")
	expect(folder and #folder:GetChildren() >= 2, "beams built")
	local strongShell = 1
	for _, m in folder:GetChildren() do
		if m.Name == "Target_letter" and m.Shell.Transparency < strongShell then
			strongShell = m.Shell.Transparency
		end
	end
	expect(strongShell < 0.6, "the strong beam is bright: " .. strongShell)
	-- tap Bess's envelope: she becomes the strong one
	Mail.choose(702)
	run(0.6)
	expect(TargetView.state().strong == Content.Recipients.Bess.Name, "chosen letter is strong: " .. tostring(TargetView.state().strong))
	-- fly to her window: the ring and the glow
	local sill = L.Recipients.Bess.sill
	root.CFrame = CFrame.new(sill + Vector3.new(30, 6, 0))
	run(0.6)
	expect(TargetView.state().near, "near the window: ring")
	-- the gold chute only inside the buyer's town
	Ctx.emit("cargo", { cargo = { { g = "Teacups", n = 4, npc = false } } })
	lp:SetAttribute("Load", 4)
	root.CFrame = CFrame.new(0, 120, 600)
	run(1)
	expect(not TargetView.state().buyer, "no gold beam outside the town")
	local bt = TargetView.buyerTown()
	expect(bt ~= nil, "Trade feeds the best buyer")
	root.CFrame = CFrame.new(L.Towns[bt].center + Vector3.new(0, 60, 0))
	run(0.5)
	expect(TargetView.state().buyer, "gold beam at the chute inside the town")
	-- danger: a falling crate fades everything
	local t = now()
	Ctx.emit("loose", { item = { id = 990, kind = "crate", g = "Fish", n = 1, npc = false, p0 = root.Position + Vector3.new(0, 3, 4), v0 = Vector3.new(5, 0, 0), t0 = t, victim = otherKey, head = otherKey, headUntil = t, expireAt = t + 4 } })
	run(0.3)
	expect(TargetView.state().faded, "faded while a crate falls")
	Ctx.emit("looseEnd", { id = 990, how = "ground" })
	Mail.choose(nil)
	Ctx.emit("mail", { tube = {}, offers = {} })
	Ctx.emit("cargo", { cargo = {} })
	lp:SetAttribute("Tubes", "000")
	lp:SetAttribute("Load", 0)
	run(0.6)
	expect(TargetView.state().letters == 0, "beams go with the letters")
	-- decision 49: a parcel card never also says "Bring ... too"
	lp:SetAttribute("PerchAt", "Crumbsby.Board")
	local parcel = { uid = 704, kind = "oneoff", from = "GrannyPip", to = "Barnaby", town = "Millwhistle", postage = 16, tip = 10, parcel = { good = "Crusts", qty = 4, price = 9 } }
	Mail.open(parcel, { take = 1 })
	local lc = lp:FindFirstChildOfClass("PlayerGui").CooHud:FindFirstChild("LetterCard")
	expect(string.find(lc.Pay.Text, "too", 1, true) == nil, "parcel card: " .. lc.Pay.Text)
	Mail.close()
	lp:SetAttribute("PerchAt", "")
	expect(lp:FindFirstChildOfClass("PlayerGui").CooHud:FindFirstChild("OnTheWay", true) == nil or not lp:FindFirstChildOfClass("PlayerGui").CooHud:FindFirstChild("OnTheWay", true).Visible, "no ON THE WAY + chip")
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 sky: crumbs drawn near you and picked up with a streak, thermals, the Big Order lane, unstuck, silent hint", function()
	local SkyView = require(SP.View.SkyView) :: any
	local Sky = require(RS.Shared.Sky) :: any
	local root = lp.Character.HumanoidRootPart
	lp:SetAttribute("PerchAt", "")
	local trails = Sky.crumbs()
	expect(#trails >= 10, "10 crumb trails: " .. #trails)
	local p5 = trails[1].pts[5]
	root.CFrame = CFrame.new(p5 + Vector3.new(0, 4, 0))
	run(0.6)
	local st = SkyView.state()
	expect(st.crumbs >= 10, "crumbs drawn near you: " .. st.crumbs)
	local sky = workspace:FindFirstChild("CooSky")
	expect(sky ~= nil, "the CooSky folder")
	local visible = 0
	for _, c in sky:GetChildren() do
		if string.sub(c.Name, 1, 5) == "Crumb" and c:IsA("BasePart") and c.Transparency < 1 then
			visible += 1
			expect(c.Material == Enum.Material.Neon and c.Size.X >= 1.8, "a bright crumb, big enough")
		end
	end
	expect(visible == st.crumbs, "pool shows exactly the drawn ones: " .. visible .. " vs " .. st.crumbs)
	-- three pick-ups in a row: hidden, a streak that counts up, a pop each
	local t = now()
	for i = 5, 7 do
		Ctx.emit("crumb", { id = 100 + i, n = i - 4, back = t + 90 })
		run(0.1)
	end
	st = SkyView.state()
	expect(st.streak == 3 and st.taken >= 3, "streak 3, 3 taken: " .. st.streak .. " " .. st.taken)
	local gui = sky:FindFirstChild("CooCrumbStreak")
	expect(gui and gui.Text.Text == "+3", "the +3 over your bird: " .. tostring(gui and gui.Text.Text))
	run(0.4)
	expect(SkyView.state().crumbs <= visible - 3 + 1, "taken crumbs stay hidden")
	-- GameSync's taken list (string keys after the remote)
	SkyView.setTaken({ ["108"] = t + 90, ["109"] = t + 90 })
	run(0.4)
	expect(SkyView.state().taken >= 5, "synced taken: " .. SkyView.state().taken)
	-- a crumb comes back after its time
	SkyView.setTaken({ ["110"] = t - 1 })
	-- thermals: on near one, off far away
	local th = Sky.thermals()
	expect(#th >= 1, "thermals from Layout: " .. #th)
	root.CFrame = CFrame.new(th[1] + Vector3.new(60, 80, 0))
	run(0.6)
	expect(SkyView.state().thermals >= 1, "a thermal spiral near you")
	local beam: any = nil
	for _, d in sky:GetDescendants() do
		if d:IsA("Beam") and d.Enabled and d.Parent.Name == "Thermal" then
			beam = d
			break
		end
	end
	expect(beam ~= nil and beam.Transparency.Keypoints[1].Value >= 0.5, "the spiral is see-through (never hides a hawk)")
	root.CFrame = CFrame.new(0, 3000, 0)
	run(0.5)
	-- the Big Order lane: haze + one toast on entering it
	local town = "Crumbsby"
	local c = Sky.center(town)
	workspace:SetAttribute("OrderTown", town)
	workspace:SetAttribute("OrderUntil", now() + 120)
	root.CFrame = CFrame.new(c + Vector3.new(0, 150, 600))
	run(0.5)
	st = SkyView.state()
	expect(st.lane and not st.laneToasted, "lane haze, no toast outside it")
	root.CFrame = CFrame.new(c + Vector3.new(0, 150, 330))
	run(0.5)
	expect(SkyView.state().laneToasted and fbHas("toast", "Snatching allowed"), "the lane line once inside it")
	local n = 0
	for _, cl in fbCalls do
		if cl[1] == "toast" and type(cl[2]) == "string" and string.find(cl[2], "Snatching allowed", 1, true) then
			n += 1
		end
	end
	root.CFrame = CFrame.new(c + Vector3.new(0, 150, 600))
	run(0.4)
	root.CFrame = CFrame.new(c + Vector3.new(0, 150, 330))
	run(0.4)
	local n2 = 0
	for _, cl in fbCalls do
		if cl[1] == "toast" and type(cl[2]) == "string" and string.find(cl[2], "Snatching allowed", 1, true) then
			n2 += 1
		end
	end
	expect(n == 1 and n2 == 1, "one lane toast per order: " .. n .. " " .. n2)
	workspace:SetAttribute("OrderUntil", now() - 1)
	run(0.4)
	expect(not SkyView.state().lane, "the lane goes with the order")
	workspace:SetAttribute("OrderTown", nil)
	workspace:SetAttribute("OrderUntil", nil)
	-- unstuck: the success toast and every refusal
	local Home = require(SP.UI.Home) :: any
	Ctx.emit("unstuck", { ok = true, pos = c, nextAt = now() + 60 })
	expect(fbHas("toast", Home.unstuckText("ok")), "unstuck ok toast")
	for _, r in { "hawk", "glint", "intro" } do
		Ctx.emit("unstuck", { ok = false, reason = r, nextAt = 0 })
		expect(fbHas("toast", Home.unstuckText(r)), "unstuck refusal toast: " .. r)
	end
	Ctx.emit("unstuck", { ok = false, reason = "cooldown", nextAt = now() + 41.5 })
	expect(fbHas("toast", "42"), "cooldown toast says the seconds")
	-- the server's OnTheWay hint: acknowledged, never shown
	local Guide = require(SP.UI.Guide) :: any
	local before = Guide.queued()
	Ctx.emit("hint", { id = "OnTheWay" })
	run(0.3)
	expect(Guide.seen("OnTheWay") and Guide.queued() == before, "OnTheWay acknowledged silently")
	expect(not fbHas("toast", Content.Hints.OnTheWay) and not fbHas("banner", Content.Hints.OnTheWay), "OnTheWay never on screen")
	local hudGui = lp:FindFirstChildOfClass("PlayerGui").CooHud
	for _, d in hudGui:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			expect(d.Text ~= Content.Hints.OnTheWay, "OnTheWay text in " .. d:GetFullName())
		end
	end
	root.CFrame = CFrame.new(0, 120, 600)
	local errs, warns = Ctx.Test.report()
	expect(#errs == 0 and #warns == 0 and #logBad == 0, table.concat(errs, " | ") .. table.concat(warns, " | ") .. table.concat(logBad, " | "))
end)

test("120 nothing half-finished on screen: no SOON, TODO or coming-soon labels in the HUD", function()
	local hudGui = lp:FindFirstChildOfClass("PlayerGui").CooHud
	local bad = {}
	for _, d in hudGui:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			local u = string.upper(d.Text)
			-- the board's empty slot ("New letters soon!") is real game text: the board refills
			if d.Text ~= Content.Board.Empty and string.find(u, "SOON", 1, true) or string.find(u, "TODO", 1, true) or string.find(u, "COMING", 1, true) then
				table.insert(bad, d:GetFullName() .. " = " .. d.Text)
			end
		end
	end
	expect(#bad == 0, table.concat(bad, "; "))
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
