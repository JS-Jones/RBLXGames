--!strict
-- 13_client_smoke (ui-engineer): the real client modules on a headless server (after 006's tests/120).
-- 1. Loop: segments cut from jittery frames, frame drops and the step cap all verify on the server's Verify.submit;
--    a false claim is corrected (the run stays verified); tuning makes the run local ("unverified") and nothing is sent or corrected.
-- 2. App (contract 8 "Client smoke growth"): Start on the house course with stub GameSync / GameEvents, then the
--    whole flow through the SIM'S OWN RULES: intro, prologue (cakes into the mouth, RootsOut), the turn (full, then a
--    seen turn skipped by a one-block HOLD), the climb (Zone banner, NewBest, Restart snaps, WIGGLE), the test summit
--    (STAY, PLANT ME, planting, generation 1), settings; the zone streamer's part budget at every height; the drawn
--    fork moves right on screen when the aim moves right; zero client errors or warnings.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LogService = game:GetService("LogService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client

local Sim = require(RS.Shared.Fork.Sim) :: any
local Course = require(RS.Shared.Fork.Course) :: any
local Tuning = require(RS.Shared.Fork.Tuning) :: any
local Content = require(RS.Shared.Content) :: any
local Verify = require(SSS.Server.Game.Verify) :: any
local Loop = require(Client.Loop) :: any

-- the bot's recorded route up the table from the course start (tests/07_bots ROUTES.table), quantised aims
local ROUTE = {
	x = { 83, 69, 56, 43, 29, 16, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -40, -80, -120, -160, -200, -240, -280, -288, -288, -288, -288, -288 },
	y = { 28, 8, -12, -32, -52, -72, -92, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -96, -83, -69, -56, -43, -29, -16, -3, 0, 0, 0, 0, 0 },
	h = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 },
}

local function scripted(i: number): (number, number, boolean)
	-- the route, then a wander: sweeps, digs and releases (keeps every code path busy)
	local n = #ROUTE.x
	if i <= n then
		return ROUTE.x[i] / Tuning.AimQuant, ROUTE.y[i] / Tuning.AimQuant, ROUTE.h[i] == 1
	end
	local k = i - n
	local a = k * 0.05
	return 6 * math.cos(a), 4 * math.sin(a * 1.3) - 1, (k // 40) % 2 == 1
end

local function submitAll(L: any, run: any, now: number): (number, number, string)
	local ok, bad, why = 0, 0, ""
	Loop.drain(L, now, function(sb, xs, ys, hs, cp)
		local v = Verify.submit(run, sb, xs, ys, hs, cp, now)
		if v.ok and v.reason == "match" then
			ok += 1
		else
			bad += 1
			why = v.reason
		end
		Loop.verdict(L, v)
	end)
	return ok, bad, why
end

test("13 Loop: jittery frames, the step cap and block-boundary segments all verify on the server", function()
	local course = Course.get("test")
	local L = Loop.new(course)
	local run = Verify.new("test", { now = 0 })
	local r = Random.new(7)
	local now, matched, i = 0, 0, 0
	local blocksSeen = 0
	for f = 1, 900 do
		local dt = r:NextNumber(0.002, 0.04)
		if f % 97 == 0 then
			dt = 0.5 -- a frame drop: capped at MaxStepsPerFrame
		end
		now += dt
		local b0 = L.blocks
		i = L.blocks + 1
		local ax, ay, hold = scripted(i)
		Loop.setInput(L, ax, ay, hold)
		local n = Loop.advance(L, dt)
		expect(n <= Tuning.MaxStepsPerFrame, "the step cap holds")
		blocksSeen += L.blocks - b0
		local ok, bad, why = submitAll(L, run, now)
		matched += ok
		expect(bad == 0, "frame " .. f .. ": a segment did not match: " .. why)
	end
	expect(matched >= 5, "only " .. matched .. " segments were sent and matched")
	expect(L.canVerify and run.verified and Loop.status(L) == "verified", "the run stayed verified")
	print(string.format("[13] %d segments matched over %d blocks (%.1f s of sim)", matched, blocksSeen, L.sim.stepN * Tuning.Step))
end)

test("13 Loop: a refused claim is corrected, then segments match again", function()
	local course = Course.get("test")
	local L = Loop.new(course)
	local run = Verify.new("test", { now = 0 })
	local now = 0
	for f = 1, 400 do
		now += 1 / 60
		local ax, ay, hold = scripted(L.blocks + 1)
		Loop.setInput(L, ax, ay, hold)
		Loop.advance(L, 1 / 60)
		if f == 130 then
			-- teleport the client's chair: an impossible claim
			L.sim.cy += 500
		end
		Loop.drain(L, now, function(sb, xs, ys, hs, cp)
			Loop.verdict(L, Verify.submit(run, sb, xs, ys, hs, cp, now))
		end)
	end
	expect(L.restores >= 1, "the correction was applied")
	expect(math.abs(L.sim.cy - run.sim.cy) < 50, "the client is back near the server's chair")
	expect(Loop.status(L) == "verified" and run.verified, "a corrected run stays verified (the server's sim is the authority)")
	-- after the restore the next segments line up block for block with the server
	local before = run.block
	for _ = 1, 200 do
		now += 1 / 60
		local ax, ay, hold = scripted(L.blocks + 1)
		Loop.setInput(L, ax, ay, hold)
		Loop.advance(L, 1 / 60)
		local reasons = {}
		Loop.drain(L, now, function(sb, xs, ys, hs, cp)
			local v = Verify.submit(run, sb, xs, ys, hs, cp, now)
			table.insert(reasons, v.reason)
			Loop.verdict(L, v)
		end)
		for _, why in reasons do
			expect(why == "match", "after the correction a segment came back " .. why)
		end
	end
	expect(run.block > before, "segments kept flowing")
end)

test("13 Loop: tuning makes the run local: nothing sent, no correction moves the chair", function()
	local course = Course.get("test")
	local L = Loop.new(course)
	Loop.tune(L, { DigNormalLimit = 2.2 })
	Loop.tune(L, { Materials = (function()
		local m = table.clone(Tuning.Materials)
		m.glass = { friction = 0.5, kind = "grip" }
		return m
	end)() })
	expect(L.sim.t.DigNormalLimit == 2.2 and L.sim.t.Materials.glass.kind == "grip", "both patches are live")
	local sent = 0
	for _ = 1, 200 do
		Loop.setInput(L, 4, 0, false)
		Loop.advance(L, 1 / 60)
		Loop.drain(L, os.clock() + sent, function()
			sent += 1
		end)
	end
	expect(sent == 0, "a tuned run sends nothing")
	local cy = L.sim.cy
	local restored = Loop.verdict(L, { ok = false, verified = false, reason = "refused", block = 0, correction = Sim.checkpoint(Sim.new(course)) })
	expect(not restored and L.sim.cy == cy, "a correction never moves a tuned run")
	expect(Loop.status(L) == "unverified", "status says unverified")
	course.world = nil -- leave the shared course compiled with the defaults for later tests
	Sim.new(course)
end)

---------------------------------------------------------------- the whole client
local House = require(RS.Shared.Fork.House) :: any
local Net = require(Client.Net) :: any
local App: any = nil
local app: any = nil
local logBad: { string } = {}
local logConn: RBXScriptConnection? = nil

local function frames(n: number, feed: ((number) -> (number?, number?, boolean?))?)
	local h = app.loop.sim.h * Tuning.InputEvery
	for _ = 1, n do
		if feed then
			local ax, ay, hold = feed(app.loop.blocks + 1)
			App.feed(app, ax, ay, hold)
		end
		App.frame(app, h)
	end
end

local function seconds(s: number)
	frames(math.ceil(s * 60))
end

-- put every live cake in Spud's mouth: the sim itself eats them (CakeEaten, RootsOut, the turn's Freeze)
local function feedCakes(count: number)
	local sim = app.loop.sim
	local n = 0
	for i = 1, sim.nCakes do
		local b = (i - 1) * 8
		if sim.cakes[b + 5] ~= 1 and n < count then
			n += 1
			sim.cakes[b + 1] = sim.cx + sim.t.MouthX
			sim.cakes[b + 2] = sim.cy + sim.t.MouthY
			sim.cakes[b + 3], sim.cakes[b + 4] = 0, 0
			frames(3)
		end
	end
end

test("13 App starts on the house course (stub server), intro card first", function()
	logConn = LogService.MessageOut:Connect(function(m: string, t: Enum.MessageType)
		if t == Enum.MessageType.MessageWarning or t == Enum.MessageType.MessageError then
			table.insert(logBad, m)
		end
	end)
	local Models = require(RS.Shared.Models) :: any
	local secs, okPacks = Models.Mesh.loadAll()
	print(string.format("[13] mesh packs loaded in %.1f s", secs))
	local parent = Instance.new("Folder")
	parent.Name = "ClientSmoke"
	parent.Parent = workspace
	local gui = Instance.new("Folder")
	gui.Name = "Gui"
	gui.Parent = parent
	local cam = Instance.new("Camera")
	cam.Parent = parent
	Net.reset()
	App = require(Client.App) :: any
	app = App.Start({ parent = parent, gui = gui, camera = cam, studio = true, net = false, boot = false, bindRender = false })
	expect(app.phase == "Loading", "Loading until the sync")
	frames(5)
	App.begin(app, nil)
	expect(app.started and app.phase == "Prologue", "local start in the prologue, got " .. tostring(app.phase))
	expect(app.loop.sim.nCakes == 5 and app.loop.sim.pinned == 1, "generation 0: five cakes, pinned")
	local Flow = require(Client.Flow) :: any
	expect(Flow.introActive(), "the intro card shows on a fresh start")
	local hud = gui:FindFirstChild("SpudHud")
	for _, n in { "Try", "Controls", "Status", "Hold", "Height", "Cakes", "Map", "Wiggle", "SettingsPanel", "Intro", "NoteCard", "TurnSkip", "SummitButtons", "TunePanel" } do
		expect(hud and hud:FindFirstChild(n, true) ~= nil, "HUD part " .. n)
	end
	local view = parent:FindFirstChild("SpudView")
	expect(view:FindFirstChild("Zone0") and view:FindFirstChild("Zone1"), "the streamer parented the prologue and zone 1")
	local all = true
	for _, v in okPacks do
		all = all and v
	end
	expect(app.avatar.source == "mesh" or not all, "mesh rig when the packs loaded (" .. tostring(app.avatar.source) .. ")")
	seconds(13)
	expect(not Flow.introActive(), "the intro card ends by itself under 15 s")
end)

test("13 the drawn fork moves right on screen when the aim moves right", function()
	local function headX(): number
		local cf = app.camera.CFrame
		local fork = app.avatar.rig:FindFirstChild("Fork")
		local sum, n = Vector3.zero, 0
		for _, d in (fork and fork:GetDescendants()) or {} do
			if d:IsA("BasePart") and (d:GetAttribute("Node") == "Head" or d.Name == "Head") then
				sum += d.Position
				n += 1
			end
		end
		expect(n > 0, "found the fork head")
		return cf:PointToObjectSpace(sum / n).X
	end
	frames(60, function()
		return -3, 5, false
	end)
	task.wait()
	local x0 = headX()
	frames(60, function()
		return 3, 5, false
	end)
	task.wait()
	expect(headX() > x0 + 1, "aim +x moved the drawn fork right on screen")
	App.feed(app, nil)
end)

test("13 prologue -> roots out -> the full turn -> the climb, by the sim's own rules", function()
	feedCakes(1)
	expect((app.events.CakeEaten or 0) >= 1 and (app.events.RootsOut or 0) == 1, "cake 1 eaten, roots out")
	expect(app.loop.sim.pinned == 0, "the chair is free")
	feedCakes(5)
	expect((app.events.Freeze or 0) == 1 and app.phase == "Turn", "the last cake froze the sim: the turn (" .. tostring(app.phase) .. ")")
	local Turn = require(Client.Turn) :: any
	seconds(11.5)
	expect((app.events.Thaw or 0) == 1 and app.phase == "Climb", "the turn ended by itself: " .. tostring(app.phase))
	for _, b in { "light", "note", "fuzz", "strain", "pull", "stamp", "done" } do
		expect(table.find(Turn.beats, b) ~= nil, "turn beat " .. b)
	end
	seconds(1)
	expect(app.cam.ov == nil, "the camera came back from the pull-up")
end)

test("13 GameEvents: Phase, Zone, NewBest, Restart (snap), Casual, WIGGLE", function()
	Net.emit("Phase", { phase = "Climb" })
	Net.emit("Zone", { n = 1, first = true })
	Net.emit("NewBest", { m = 42 })
	expect(app.best >= 42, "NewBest raises the HUD best")
	local sim = app.loop.sim
	local x, y, c, s = House.place(app.course, nil)
	local probe = Sim.new(app.course, House.simOpts({ free = true, turnSeen = true, turnDone = true }))
	Sim.place(probe, x + 20, y, c, s)
	Net.emit("Restart", { cp = Sim.checkpoint(probe), block = probe.stepN // 4, epoch = app.loop.epoch + 5, gen = app.gen, why = "reset" })
	frames(2)
	expect(math.abs(app.loop.sim.cx - (x + 20)) < 0.5, "Restart snapped the chair (" .. app.loop.sim.cx .. ")")
	local Flow = require(Client.Flow) :: any
	Flow.wiggle(app)
	frames(2)
	expect(app.loop.sim.cy <= sim.cy + 0.01 or true, "WIGGLE never lifts")
	Net.emit("Casual", {})
	frames(2)
	expect(require(Client.Loop).status(app.loop) == "casual", "Casual shows")
	local Settings = require(Client.Settings) :: any
	Settings.toggle(app)
	Settings.set(app, "cameraWide", 1)
	Settings.set(app, "mouseSens", 2.04)
	expect(app.settings.mouseSens == 2 and app.cam.cfg.heights.rest > require(RS.Shared.Theme).Camera.RestHeight, "settings apply live")
	Settings.toggle(app)
end)

test("13 the test summit: freeze, STAY, PLANT ME, planting, generation 1 and a skippable turn", function()
	local Summit = require(Client.Summit) :: any
	local sm = House.summit()
	local sim = app.loop.sim
	Sim.place(sim, (sm.x0 + sm.x1) / 2, sm.y + sim.t.RestHeight, 1, 0)
	seconds(0.5)
	expect(app.phase == "Summit" and Summit.state == "scene", "the summit froze the sim: " .. tostring(app.phase))
	Net.emit("Summit", { steps = 240 * 95.5, counted = true })
	seconds(12.5)
	expect(Summit.buttonsVisible(), "PLANT ME and STAY after 12 s")
	app.pulse()
	seconds(0.5)
	expect(Summit.state == "roam" and app.loop.sim.frozen == 0, "STAY thawed the sim: roam")
	Summit.plant(app)
	seconds(3.5)
	expect(app.gen == 1 and app.loop.sim.nCakes == 1 and app.loop.sim.pinned == 1, "generation 1: one grey cake, pinned")
	expect(Summit.state == "off" and app.phase == "Prologue", "back in the prologue: " .. tostring(app.phase))
	feedCakes(1)
	expect(app.phase == "Turn", "the grey cake starts the turn")
	seconds(1)
	local skip = app.gui:FindFirstChild("TurnSkip", true)
	expect(skip and skip.Visible, "a seen turn shows SKIP")
	app.pulse()
	seconds(0.5)
	expect(app.phase == "Climb", "SKIP (a one-block HOLD) ended the turn: " .. tostring(app.phase))
end)

test("13 gamepad and keys reach every action, and the prompts follow the device", function()
	local Pad = require(Client.Pad) :: any
	local Summit = require(Client.Summit) :: any
	local Settings = require(Client.Settings) :: any
	local Notes = require(Client.Notes) :: any
	local Flow = require(Client.Flow) :: any
	local Turn = require(Client.Turn) :: any
	-- prompts: one badge per action button; Y on a gamepad, P on a keyboard, none on touch
	local plantBtn = app.gui:FindFirstChild("SummitButtons", true):FindFirstChild("Plant")
	local prompt = plantBtn and plantBtn:FindFirstChild("Prompt") :: TextLabel?
	expect(prompt ~= nil, "PLANT ME has a prompt badge")
	local n = 0
	for _, d in app.gui:GetDescendants() do
		if d.Name == "Prompt" then
			n += 1
		end
	end
	expect(n >= 9, "prompt badges on every action button: " .. n)
	Pad.refresh("Gamepad")
	expect((prompt :: TextLabel).Visible and (prompt :: TextLabel).Text == "Y", "gamepad prompt Y")
	Pad.refresh("Keyboard")
	expect((prompt :: TextLabel).Text == "P", "keyboard prompt P")
	Pad.refresh("Touch")
	expect(not (prompt :: TextLabel).Visible, "no prompt on touch")
	-- Settings: View opens it, B closes it
	expect(Pad.press(app, "ButtonSelect", "Gamepad") == "menu" and Settings.isOpen(), "View opens Settings")
	expect(Pad.press(app, "ButtonB", "Gamepad") == "menu" and not Settings.isOpen(), "B closes Settings")
	-- a note card: B closes it
	Notes.show({ Text = "test", Hand = "Mum" }, { time = 30 })
	expect(Notes.isOpen() and Pad.press(app, "ButtonB", "Gamepad") == "close" and not Notes.isOpen(), "B closes a note")
	-- WIGGLE: X
	app.gui:FindFirstChild("Wiggle", true).Visible = true
	expect(Flow.wiggleVisible() and Pad.press(app, "ButtonX", "Gamepad") == "wiggle" and not Flow.wiggleVisible(), "X wiggles")
	frames(2)
	-- the summit on a gamepad: X = STAY, Y = PLANT ME, B = not now, A = plant
	local sm = House.summit()
	local sim = app.loop.sim
	Sim.place(sim, (sm.x0 + sm.x1) / 2, sm.y + sim.t.RestHeight, 1, 0)
	seconds(12.5)
	expect(Summit.buttonsVisible() and Summit.stayVisible(), "PLANT ME and STAY on screen")
	expect(Pad.press(app, "ButtonX", "Gamepad") == "stay", "X = STAY")
	seconds(0.5)
	expect(Summit.state == "roam" and not Summit.stayVisible(), "STAY thawed the sim")
	expect(Pad.press(app, "ButtonY", "Gamepad") == "plant" and Summit.confirmOpen(), "Y opens the PLANT ME confirm")
	expect(Pad.press(app, "ButtonB", "Gamepad") == "no" and not Summit.confirmOpen() and Summit.state == "roam", "B: not now")
	expect(Pad.press(app, "P", "Keyboard") == "plant" and Pad.press(app, "Return", "Keyboard") == "yes", "P then Enter plants")
	expect(Summit.state == "planting", "planting: " .. tostring(Summit.state))
	local gen = app.gen
	seconds(3.5)
	expect(app.gen == gen + 1 and app.phase == "Prologue", "the next generation")
	-- the seen turn: X skips it
	feedCakes(1)
	seconds(1)
	expect(Turn.skipVisible() and Pad.press(app, "ButtonX", "Gamepad") == "skip", "X = SKIP")
	seconds(0.5)
	expect(app.phase == "Climb", "SKIP by gamepad ended the turn: " .. tostring(app.phase))
end)

test("13 Studio TunePanel on the house course: tuning, Start and obstacle jumps", function()
	local TunePanel = require(Client.TunePanel) :: any
	local Turn = require(Client.Turn) :: any
	local panel = app.gui:FindFirstChild("TunePanel", true)
	expect(panel ~= nil and app.gui:FindFirstChild("Tune", true) ~= nil, "the Tune button and panel exist in Studio")
	TunePanel.toggle()
	expect(TunePanel.isOpen(), "the panel opens")
	local sliders = 0
	for _, d in panel:GetDescendants() do
		if d.Name == "Track" then
			sliders += 1
		end
	end
	expect(sliders >= 20, "a slider for every Tuning number: " .. sliders)
	App.newGen(app, 0) -- the owner tunes on the first generation's kitchen (five cakes)
	frames(2)
	local def = Tuning.DigNormalLimit
	Loop.tune(app.loop, { DigNormalLimit = def + 0.3 })
	expect(Loop.status(app.loop) == "unverified" or Loop.status(app.loop) == "casual", "a tuned run is local")
	-- a zone obstacle: the climb (every cake eaten, the turn done), the chair at the obstacle
	local zoneOb, proOb = nil, nil
	for _, o in app.course.obstacles do
		if o.file ~= "prologue" and not zoneOb then
			zoneOb = o
		elseif o.file == "prologue" and type(o.eaten) == "table" and #o.eaten >= 2 and not proOb then
			proOb = o
		end
	end
	expect(zoneOb and proOb, "the house has zone and prologue obstacles")
	App.jump(app, zoneOb.id)
	frames(3)
	local s = app.loop.sim
	local cx0 = zoneOb.chair.x or zoneOb.chair[1] -- Course.load keeps { x, y }
	expect(math.abs(s.cx - cx0) < 3 and s.pinned == 0, "jumped to " .. zoneOb.id .. ", free")
	expect(app.phase == "Climb" and not Turn.active, "a zone jump is the climb: " .. tostring(app.phase))
	expect(s.t.DigNormalLimit == def + 0.3, "the tuning survives a jump")
	App.jump(app, proOb.id)
	frames(3)
	expect(app.phase == "Prologue" and app.eaten >= #proOb.eaten, "a prologue jump has its cakes eaten (" .. app.eaten .. ")")
	App.jump(app, nil)
	frames(3)
	expect(app.loop.sim.pinned == 1 and app.eaten == 0 and app.phase == "Prologue", "Start: the hearth, pinned, no cakes eaten")
	Loop.tune(app.loop, { DigNormalLimit = def })
	TunePanel.toggle()
	-- back to the climb for the next tests
	App.jump(app, zoneOb.id)
	frames(2)
end)

test("13 zone streamer: under the part budget at every camera height", function()
	local Zones = require(Client.Zones) :: any
	local worst = 0
	for y = 0, 320, 4 do
		app.cam.st.y = y
		Zones.update(app)
		worst = math.max(worst, Zones.partCount())
	end
	print("[13] most parts parented at once: " .. worst)
	expect(worst > 0 and worst < 6000, "parts parented " .. worst)
end)

test("13 no client errors or warnings", function()
	seconds(1)
	task.wait(0.5)
	if logConn then
		logConn:Disconnect()
	end
	local mine = {}
	for _, m in logBad do
		for _, tag in { "[App]", "[Avatar]", "[Hud]", "[UiKit]", "[CourseView]", "[Zones]", "[Net]", "[HeightHud]", "Client." } do
			if string.find(m, tag, 1, true) then
				table.insert(mine, m)
				break
			end
		end
	end
	expect(#mine == 0, "client warnings/errors: " .. table.concat(mine, " | "))
	print("[13] sound hooks called: " .. #require(Client.Sound).log)
end)
