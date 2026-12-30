--!strict
-- 21_routes: every recorded route (src/server/Routes/<course>.json, written by tools/routes.py) still clears its
-- obstacle on this machine. Routes recorded on another Tuning.Id fail: regenerate them (tools/offline.py + routes.py).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Course = require(Fork.Course)
local Checks = require(Fork.Checks)
local Tuning = require(Fork.Tuning)

local routes = (SSS :: any).Server:FindFirstChild("Routes")
local file = routes and routes:FindFirstChild("house")
if file then
	local data = require(file) :: any
	local c = Course.forGen(Course.merge({ "prologue", "zone1", "zone2" }, "house"), 0)
	test("routes were recorded on this Tuning.Id", function()
		expect(data.tuningId == Tuning.Id, string.format("routes are for Tuning.Id %s, the sim is %d: regenerate", tostring(data.tuningId), Tuning.Id))
	end)
	for _, o in c.obstacles do
		local r = data.obstacles[o.id]
		if r then
			test("route " .. o.id .. " (" .. tostring(r.how) .. ") clears", function()
				local ok, sim = Checks.replay(c, o, { start = 0, x = r.x, y = r.y, h = r.h })
				print(string.format("[route] %s: %s, %.2f s, chair (%.2f, %.2f)", o.id, tostring(ok), #r.x * Tuning.InputEvery * Tuning.Step, sim.cx, sim.cy))
				expect(ok, o.id .. ": the recorded route no longer clears it")
			end)
		end
	end
else
	test("no routes recorded yet (they wait for Tuning.Id 3, decisions 14)", function()
		expect(true)
	end)
end
