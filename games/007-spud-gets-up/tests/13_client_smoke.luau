--!strict
-- 13_client_smoke (ui-engineer): the real client modules on a headless server (after 006's tests/120).
-- 1. Loop: segments cut from jittery frames, frame drops and the step cap all verify on the server's Verify.submit;
--    a false claim is corrected (the run stays verified); tuning makes the run local ("unverified") and nothing is sent or corrected.
-- 2. App: Start (with the Studio TunePanel) and run frames with RECORDED input (the bot's route up the table),
--    every feedback event kind, live tuning and every obstacle jump; no errors or warnings; the drawn fork moves
--    right on screen when the aim moves right (projected through the real Camera's CFrame).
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

test("13 App starts with a stand-in screen and camera, TunePanel included", function()
	logConn = LogService.MessageOut:Connect(function(m: string, t: Enum.MessageType)
		if t == Enum.MessageType.MessageWarning or t == Enum.MessageType.MessageError then
			table.insert(logBad, m)
		end
	end)
	local parent = Instance.new("Folder")
	parent.Name = "ClientSmoke"
	parent.Parent = workspace
	local gui = Instance.new("Folder")
	gui.Name = "Gui"
	gui.Parent = parent
	local cam = Instance.new("Camera")
	cam.Parent = parent
	-- load our mesh packs first (as the real server does when it requires Models), so the mesh rig path is tested
	local Models = require(RS.Shared.Models) :: any
	local secs, okPacks = Models.Mesh.loadAll()
	local allMesh = true
	for _, v in okPacks do
		allMesh = allMesh and v
	end
	print(string.format("[13] mesh packs loaded in %.1f s, all ok: %s", secs, tostring(allMesh)))
	App = require(Client.App) :: any
	app = App.Start({ parent = parent, gui = gui, camera = cam, studio = true, remotes = false, bindRender = false })
	expect(app.loop and app.avatar and app.fx, "App built its parts")
	local view = parent:FindFirstChild("SpudView")
	expect(view and view:FindFirstChild("Course") and view:FindFirstChild("SpudRig"), "course and rig drawn")
	local hud = gui:FindFirstChild("SpudHud")
	expect(hud and hud:FindFirstChild("Try") and hud:FindFirstChild("Controls") and hud:FindFirstChild("Hold"), "HUD built")
	expect(hud:FindFirstChild("TunePanel", true) ~= nil, "the Studio TunePanel is built")
	expect(app.avatar.source ~= "standin", "the world-builder's Models are used (source " .. tostring(app.avatar.source) .. ")")
	expect(app.avatar.source == "mesh" or not allMesh, "the packs loaded, so the rig should be the mesh rig")
	print("[13] avatar source: " .. tostring(app.avatar.source))
end)

test("13 App runs the recorded route and a wander: the sim steps, digs, and the camera follows", function()
	frames(900, scripted)
	local ev = app.events
	expect(app.loop.sim.stepN >= 900 * Tuning.InputEvery - 8, "the sim stepped every frame (" .. app.loop.sim.stepN .. ")")
	expect((ev.Plant or 0) >= 1, "the route dug in at least once")
	local cf = app.camera.CFrame
	local rs = app.rs
	local rel = cf:PointToObjectSpace(Vector3.new(-rs.chairX, rs.chairY, 0))
	expect(rel.Z < 0, "the chair is in front of the camera")
	expect(app.camera.FieldOfView == app.cam.cfg.fov, "the camera FOV is set")
	local seen = {}
	for k, v in ev do
		table.insert(seen, k .. "=" .. v)
	end
	table.sort(seen)
	print("[13] events: " .. table.concat(seen, ", "))
end)

test("13 the drawn fork moves right on screen when the aim moves right", function()
	local function headX(): number
		local cf = app.camera.CFrame
		local fork = app.avatar.rig:FindFirstChild("Fork")
		local sum, n = Vector3.zero, 0
		if fork then
			for _, d in fork:GetDescendants() do
				if d:IsA("BasePart") and (d:GetAttribute("Node") == "Head" or d.Name == "Head") then
					sum += d.Position
					n += 1
				end
			end
		end
		expect(n > 0, "found the fork head")
		return cf:PointToObjectSpace(sum / n).X
	end
	App.jump(app, "cake") -- pinned chair: only the fork moves
	frames(60, function()
		return -3, 5, false
	end)
	task.wait()
	local x0 = headX()
	frames(60, function()
		return 3, 5, false
	end)
	task.wait()
	local x1 = headX()
	expect(x1 > x0 + 1, string.format("aim +x moved the drawn fork %.2f on screen (want right)", x1 - x0))
end)

test("13 every feedback event, live tuning and every obstacle jump run without errors", function()
	local rs = app.rs
	local x, y = rs.tipX, rs.tipY
	for _, ev in {
		{ kind = "Plant", x = x, y = y, poly = 1, mat = "wood" },
		{ kind = "Creak", load = 0.85 },
		{ kind = "Unplant", x = x, y = y, reason = "force" },
		{ kind = "Unplant", x = x, y = y, reason = "jerk" },
		{ kind = "Unplant", x = x, y = y, reason = "rot" },
		{ kind = "Unplant", x = x, y = y, reason = "release" },
		{ kind = "Slip", x = x, y = y, mat = "glass" },
		{ kind = "Crumble", x = x, y = y },
		{ kind = "Land", speed = 8, x = rs.chairX, y = rs.chairY - 2 },
		{ kind = "Land", speed = 69, x = rs.chairX, y = rs.chairY - 2 },
		{ kind = "CakeEaten", cake = 1 },
		{ kind = "CakeDropped", cake = 1 },
		{ kind = "CakeRespawn", cake = 1 },
	} do
		ev.step = app.loop.sim.stepN
		App.handle(app, ev)
		frames(3)
	end
	app.apexY = app.rs.chairY + 60
	App.handle(app, { kind = "Land", speed = 69, x = rs.chairX, y = rs.chairY - 2, step = 0 })
	frames(30)
	expect(app.cam.shakeLen > 0, "a 60-stud fall shook the camera")
	Loop.tune(app.loop, { HingeTorque = 3 })
	for _, o in app.course.obstacles do
		App.jump(app, o.id)
		frames(20, scripted)
	end
	App.jump(app, nil)
	frames(20)
	expect(Loop.status(app.loop) == "unverified", "a tuned / jumped run is unverified")
	local hud = app.avatar.parent.Parent:FindFirstChild("Gui"):FindFirstChild("SpudHud")
	local status = hud and hud:FindFirstChild("Status")
	local label = status and status:FindFirstChild("Text")
	expect(label and label.Text == Content.Hud.Unverified and status.Visible, "the HUD says unverified")
	expect(require(Client.Fx).count(app.fx) <= require(Client.Fx).MaxPieces, "Fx stays under its cap")
	task.wait(0.3)
	if logConn then
		logConn:Disconnect()
	end
	local mine = {}
	for _, m in logBad do
		if string.find(m, "[App]", 1, true) or string.find(m, "[Avatar]", 1, true) or string.find(m, "[Hud]", 1, true) or string.find(m, "[UiKit]", 1, true) or string.find(m, "[CourseView]", 1, true) or string.find(m, "Client", 1, true) then
			table.insert(mine, m)
		end
	end
	expect(#mine == 0, "client warnings/errors: " .. table.concat(mine, " | "))
	if #logBad > 0 then
		print("[13] other log warnings (not the client's): " .. table.concat(logBad, " | "))
	end
end)
