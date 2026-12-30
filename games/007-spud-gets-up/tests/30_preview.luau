--!strict
-- 30_preview: the preview upload (draft kitchen + zones 1-2) starts, runs and stays in sync with the server.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LogService = game:GetService("LogService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Sim = require(RS.Shared.Fork.Sim) :: any
local Course = require(RS.Shared.Fork.Course) :: any
local Verify = require(SSS.Server.Game.Verify) :: any
local Loop = require(Client.Loop) :: any

test("30 preview: Spud rests at the start and every jump spot is clear and stable", function()
	local base = Course.get("preview")
	expect(#base.cakes == 5, "5 cakes, got " .. #base.cakes)
	local bad = {}
	for _, o in base.obstacles do
		local c = Course.start(base, o.id)
		local sim = Sim.new(c, {})
		local x0, y0 = sim.cx, sim.cy
		for _ = 1, 720 do
			Sim.step(sim)
		end
		local d = math.sqrt((sim.cx - x0) ^ 2 + (sim.cy - y0) ^ 2)
		if d > 2.5 or sim.cy ~= sim.cy then
			table.insert(bad, string.format("%s moved %.1f to (%.1f, %.1f)", o.id, d, sim.cx, sim.cy))
		end
	end
	print("[30] unstable starts: " .. (if #bad == 0 then "none" else table.concat(bad, "; ")))
	expect(#bad == 0, table.concat(bad, "; "))
end)

test("30 preview: 60 s of random play matches the server's check", function()
	local L = Loop.new(Course.get("preview"))
	local run = Verify.new("preview")
	local r = Random.new(3)
	local ok, bad, now = 0, 0, 0
	local ax, ay, h = 3, 1, false
	for f = 1, 3600 do
		if f % 12 == 0 then
			ax, ay, h = r:NextNumber(-9, 9), r:NextNumber(-9, 9), r:NextNumber() < 0.6
		end
		now += 1 / 60
		Loop.setInput(L, ax, ay, h)
		Loop.advance(L, 1 / 60)
		Loop.drain(L, now, function(sb, xs, ys, hs, cp)
			local v = Verify.submit(run, sb, xs, ys, hs, cp)
			if v.ok and v.reason == "match" then ok += 1 else bad += 1 end
			Loop.verdict(L, v)
		end)
	end
	print(string.format("[30] %d matched, %d not; ended at (%.1f, %.1f)", ok, bad, L.sim.cx, L.sim.cy))
	expect(ok > 20 and bad == 0, "mismatches: " .. bad)
end)

test("30 preview: the client starts on the draft house, jumps everywhere, no errors", function()
	local errs = {}
	local con = LogService.MessageOut:Connect(function(m, t)
		if t == Enum.MessageType.MessageError or (t == Enum.MessageType.MessageWarning and string.find(m, "[App]", 1, true)) then
			table.insert(errs, m)
		end
	end)
	local App = require(Client.App) :: any
	App.CourseName = "preview"
	local world = Instance.new("Folder")
	world.Parent = workspace
	local cam = Instance.new("Camera")
	cam.Parent = world
	local t0 = os.clock()
	local app = App.Start({ parent = world, gui = world, camera = cam, studio = true, remotes = false, bindRender = false })
	print(string.format("[30] start %.0f ms, %d parts", (os.clock() - t0) * 1000, (function() local n = 0 for _, d in world:GetDescendants() do if d:IsA("BasePart") then n += 1 end end return n end)()))
	for _, o in app.course.obstacles do
		App.jump(app, o.id)
		for i = 1, 20 do
			App.feed(app, 5 * math.cos(i), 5 * math.sin(i), i % 5 > 2)
			App.frame(app, 1 / 60)
		end
	end
	App.jump(app, nil)
	task.wait(0.2)
	con:Disconnect()
	App.CourseName = "test"
	expect(#errs == 0, table.concat(errs, " | "))
end)
