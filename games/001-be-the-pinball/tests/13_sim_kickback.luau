--!strict
-- 13_sim_kickback: a kickback shot must return the ball to the playfield (QA round 1). With game 1's unlimited
-- kickback, a shot that falls back into its own outlane loops forever with no score and no drain.
local RS = game:GetService("ReplicatedStorage")
local Sim = require(RS.Shared.Sim)

for _, side in { "L", "R" } do
	test("kickback " .. side .. " (unlimited): no loop; the ball reaches the playfield or drains", function()
		local loops = {}
		for trial = 1, 10 do
			local sim = Sim.new({ seed = trial })
			Sim.setRules(sim, { kickbackL = true, kickbackR = true, kickbackUnlimited = true })
			local x = if side == "L" then -83 else 83
			Sim.release(sim, x + (trial % 3 - 1), 50 + trial * 3, (trial % 5 - 2) * 4, -40 - trial * 5)
			local kicks, scoring = 0, 0
			for _ = 1, 240 * 60 do
				Sim.step(sim)
				for _, ev in Sim.takeEvents(sim) do
					if ev.kind == "KickbackFire" then
						kicks += 1
					elseif ev.kind == "BumperHit" or ev.kind == "SlingHit" or ev.kind == "LaneRoll" or ev.kind == "FlipHit" then
						scoring += 1
					end
				end
				if sim.state ~= "Play" then
					break
				end
			end
			if kicks > 4 and scoring == 0 then
				table.insert(loops, string.format("trial %d: %d kicks, 0 scoring events in %.0f s", trial, kicks, sim.t))
			end
		end
		print("[kickback] " .. side .. ": " .. #loops .. "/10 loops " .. table.concat(loops, "; "))
		expect(#loops == 0, #loops .. "/10 trials loop: " .. table.concat(loops, "; "))
	end)
end
