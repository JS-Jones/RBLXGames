--!strict
-- 11_sim_tunnel: no tunnelling at radius 4, 7.2 (GROW), 8.8 (MegaGrow) and 1.6 (SHRINK): 10,000 balls each, 0 failures.
local RS = game:GetService("ReplicatedStorage")
local Checks = require(RS.Shared.Sim.Checks)

for _, radius in { 4, 7.2, 8.8, 1.6 } do
	test("tunnelSweep r=" .. radius .. ": 0 failures over 10000 balls", function()
		local t0 = os.clock()
		local r = Checks.tunnelSweep({ balls = 10000, radius = radius, seed = 1, simTime = 0.5, yield = true })
		print(string.format("[tunnel] r=%s (%.1fs) failures=%d steps=%d: %s", tostring(radius), os.clock() - t0, r.failures, r.steps, tostring(r.detail)))
		if r.failures > 0 and r.examples then
			for i, e in r.examples do
				if i > 5 then
					break
				end
				print("[tunnel]   example: " .. (if type(e) == "string" then e else game:GetService("HttpService"):JSONEncode(e)))
			end
		end
		expect(r.steps > 0, "no steps simulated")
		expect(r.failures == 0, r.failures .. " tunnelling failures")
	end)
end
