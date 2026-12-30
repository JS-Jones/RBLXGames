--!strict
-- 05_cake: cakes and the pinned chair (advisor step 5): drag to the mouth, drop and respawn, never speared.
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)

local function run(s: any, ax: number, ay: number, hold: boolean, blocks: number, evs: { any })
	for _ = 1, blocks do
		Sim.setInput(s, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(s)
		end
		for _, e in Sim.takeEvents(s) do
			table.insert(evs, e)
		end
	end
end

local function has(evs: { any }, kind: string): boolean
	for _, e in evs do
		if e.kind == kind then
			return true
		end
	end
	return false
end

test("pinned chair: press on the cake and drag it to Spud's mouth; the chair never moves until it is eaten (roots out)", function()
	local c = Course.get("test")
	local s = Sim.new(c, { mode = "pinned" })
	local evs = {}
	local x0, y0 = s.cx, s.cy
	run(s, 6, 2, false, 30, evs)
	run(s, 6.2, 0.3, false, 30, evs) -- press down on top of the cake (frosting grip)
	for i = 1, 40 do
		run(s, 6.2 - i * 0.12, 0.3, false, 1, evs)
		expect(s.pinned == 0 or (s.cx == x0 and s.cy == y0), "the pinned chair moved")
	end
	run(s, 1.5, 0.3, false, 30, evs)
	print(string.format("[cake] cake state %d at (%.2f, %.2f)", s.cakes[5], s.cakes[1], s.cakes[2]))
	expect(has(evs, "CakeEaten"), "the cake wasn't eaten")
	expect(s.cakes[5] == 1, "cake state not eaten")
	expect(s.pinned == 0 and has(evs, "RootsOut"), "eating the first cake didn't free the chair")
end)

test("a cake knocked off the table is dropped and respawns on its table", function()
	local c = Course.get("test")
	local s = Sim.new(c, { mode = "pinned" })
	local evs = {}
	-- reach behind... the cake can't be hooked from behind (the shaft rides on it), so push it away off the far edge
	run(s, 4, 0.5, false, 20, evs)
	for i = 1, 60 do
		run(s, 4 + i * 0.1, 0.25, false, 1, evs)
	end
	run(s, 9, 0.25, false, 120, evs)
	print(string.format("[cake] pushed to (%.2f, %.2f), tip (%.2f, %.2f)", s.cakes[1], s.cakes[2], s.tx, s.ty))
	expect(has(evs, "CakeDropped"), "no drop")
	run(s, 9, 0.25, false, math.ceil(Tuning.CakeRespawnSteps / 4) + 2, evs)
	expect(not has(evs, "CakeRespawn"), "respawned into the fork")
	run(s, 3, 4, false, 30, evs) -- lift the fork clear
	expect(has(evs, "CakeRespawn"), "no respawn")
	print(string.format("[cake] respawned: state %d at (%.2f, %.2f)", s.cakes[5], s.cakes[1], s.cakes[2]))
	expect(s.cakes[5] == 0 and math.abs(s.cakes[1] - 6) < 0.05 and math.abs(s.cakes[2] - 3.1) < 0.05, "respawn not at the spawn point")
end)

test("never speared: HOLD on a cake doesn't plant", function()
	local c = Course.get("test")
	local s = Sim.new(c, { mode = "pinned" })
	local evs = {}
	run(s, 6, 2, true, 30, evs)
	run(s, 6.2, 0.3, true, 60, evs)
	expect(not has(evs, "Plant"), "planted into the cake")
	expect(s.dug == 0, "dug into a cake")
end)
