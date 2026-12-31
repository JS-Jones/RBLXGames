--!strict
--[[
	Proofs: the Studio physics check (gameplay engineer). Headless test servers never step physics, so the owner's
	Studio is the only place real Roblox physics can be seen. One button runs every check below on the live room
	with scripted hands (the same hand moves the offline mirror in tools/ was tuned with), in about 1.5 minutes,
	and returns plain results plus a text block to copy and send back.

	Proofs.Checks: { string }                               "settle", "holds", "rug", "hook", "spear"
	Proofs.Run(driver, name): (boolean, string)              passed?, a short plain note
	Proofs.RunAll(driver, onLine?): { Result }               Result = { name, ok, note, seconds }
	Proofs.Report(results, session, extra): string           the copy-out text block
	Every check resets the room first, and every wait inside has a time limit, so a stuck check fails and the next
	one still runs.
]]

local IK = require(script.Parent.IK)

local Proofs = {}

Proofs.Checks = { "settle", "holds", "rug", "hook", "spear" }
Proofs.Titles = {
	settle = "Room settles (cake stays on its plate)",
	holds = "Hand holds a cup, a book and the fork",
	rug = "Way to win: pull the rug",
	hook = "Way to win: hook the table's low rail and drag",
	spear = "Way to win: spear the cake and flick it",
}


local V = Vector3.new

local function cakePos(s: any): Vector3
	local c = s:Cake()
	return if c then c.Position else Vector3.zero
end

local function within(s: any): boolean
	local c = cakePos(s)
	return (IK.clampTarget(s.rig.ik, c) - c).Magnitude < 0.8
end

local function part(s: any, kind: string, name: string): BasePart?
	local m = s:Find(kind)
	return if m then m:FindFirstChild(name) :: BasePart? else nil
end

-- Take the cake (lift clear first), raise it straight up, then bring it to the mouth (which moves as he leans).
local function eat(d: any): boolean
	local s = d.session
	local hp = s.rig.hand.Position
	d:moveTo(V(math.min(hp.X, 6.5), 6.2, hp.Z), 8, 3)
	local c = cakePos(s)
	d:moveTo(c + V(0.4, 1.4, 0), 8, 5)
	c = cakePos(s)
	d:moveTo(c + V(0.3, 0.35, 0), 3, 3)
	if not d:grab() then
		return false
	end
	hp = s.rig.hand.Position
	d:moveTo(V(hp.X, hp.Y + 2, hp.Z), 4, 3)
	local t0 = os.clock()
	while os.clock() - t0 < 6 and s.state == "play" do
		d:moveTo(s:Mouth() + V(-0.4, 0.2, 0), 5, 0.3)
	end
	return s.state == "won"
end

local function grabFork(d: any, along: number): boolean
	local s = d.session
	local grip = part(s, "Fork", "Grip")
	if not grip then
		return false
	end
	local p = grip.CFrame:PointToWorldSpace(V(-grip.Size.X / 2 + along, 0, 0))
	d:moveTo(p + V(0, 2, 0), 12, 4)
	d:moveTo(p + V(0, 0.3, 0), 5, 3)
	return d:grab() and s.rig:Held() == s:Find("Fork")
end

local function settle(d: any): (boolean, string)
	local s = d.session
	local c0 = cakePos(s)
	local smashes = 0
	local old = s.onEvent
	s.onEvent = function(k: string, x: any)
		if k == "smash" then
			smashes += 1
		end
		old(k, x)
	end
	d:wait(5)
	s.onEvent = old
	local moved = (cakePos(s) - c0).Magnitude
	local ok = s.state == "play" and moved < 0.3 and smashes == 0 and s.autoFixes == 0
	return ok, string.format("cake moved %.2f studs in 5 s, %d smashes, %s", moved, smashes, s.state)
end

local function holdOne(d: any, kind: string): (string, boolean)
	local s = d.session
	local ok = false
	if kind == "Fork" then
		ok = grabFork(d, 3.5)
	else
		local m = s:Find(kind)
		if m and m.PrimaryPart then
			local p = (m.PrimaryPart :: BasePart).Position
			d:moveTo(p + V(0, 1.5, 0), 10, 4)
			d:moveTo(p + V(0, 0.6, 0), 4, 3)
			ok = d:grab()
		end
	end
	if not ok then
		return kind .. ": no grab", false
	end
	local held = s.rig:Held() :: Model
	d:moveTo(V(4.5, 5.0, 0.6), 6, 4)
	d:wait(0.8)
	local pp = held.PrimaryPart :: BasePart
	local p0 = pp.Position
	local shake, drift = 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < 1.2 do
		task.wait()
		shake = math.max(shake, pp.AssemblyLinearVelocity.Magnitude)
		drift = math.max(drift, (pp.Position - p0).Magnitude)
	end
	local extra = ""
	if kind == "Fork" then
		local ax = pp.CFrame.XVector * s.rig.longSign
		extra = string.format(", sags %.0f deg", math.deg(math.acos(math.clamp(ax:Dot(s.rig:LongDir()), -1, 1))))
	end
	d:release()
	d:wait(0.4)
	return string.format("%s: shake %.2f, drift %.2f%s", kind, shake, drift, extra), shake < 1.5 and drift < 0.3
end

local function holds(d: any): (boolean, string)
	local notes = {}
	local allOk = true
	for _, k in { "Teacup", "Book", "Fork" } do
		local line, ok = holdOne(d, k)
		table.insert(notes, line)
		allOk = allOk and ok == true
	end
	return allOk, table.concat(notes, "; ")
end

local function rug(d: any): (boolean, string)
	local s = d.session
	for stroke = 1, 4 do
		local r = part(s, "Rug", "Rug")
		if not r then
			return false, "no rug"
		end
		-- the farthest point of the rug the hand can reach, down its middle
		local edge = r.CFrame:PointToWorldSpace(V(r.Size.X / 2 - 0.4, 0.1, 0))
		local x = edge.X
		for k = 0, 39 do
			local p = V(edge.X - 0.25 * k, 0.47, edge.Z)
			if (IK.clampTarget(s.rig.ik, p) - p).Magnitude < 0.15 then
				x = p.X
			end
		end
		d:moveTo(V(x + 1, 2.5, edge.Z), 14, 4)
		d:moveTo(V(x, 0.3, edge.Z), 6, 3)
		if not d:grab() then
			return false, "couldn't grab the rug (pull " .. stroke .. ")"
		end
		d:moveTo(V(x + 4.2, 0.4, edge.Z), 3.5, 5)
		d:release()
		d:wait(0.4)
		if s.state ~= "play" then
			return false, "dropped the cake on pull " .. stroke
		end
		if within(s) then
			break
		end
	end
	if not within(s) then
		return false, "the cake is still out of reach"
	end
	local won = eat(d)
	return won, if won then "ate it" else "cake in reach, but didn't reach the mouth"
end

-- One hook (aim mode: the scripted hand steers the fork's tip, as the player's cursor does): tines over the near
-- low rail, all the way in, down onto the rug, then draw the table in; the tine tips catch the rail's inside face.
local function hookOnce(d: any): number
	local s = d.session
	local function near(): Vector3
		local p = part(s, "Table", "RailNear")
		return if p then p.Position else Vector3.zero
	end
	-- the farther the table, the longer the grip (and the closer, the shorter: a long fork can't put its tip
	-- near the body)
	if not grabFork(d, math.clamp(3.5 + (near().X + 1.5), 0.8, 6.5)) then
		return -9
	end
	local tbl = (s:Find("Table") :: Model).PrimaryPart :: BasePart
	local z0 = s.rig.hand.Position.Z
	d:moveTo(V(6, 5.8, z0), 6, 4)
	local zt = near().Z
	d:moveTo(V(6, 5.8, zt), 3, 4)
	local x0 = tbl.Position.X
	d:tipTo(function()
		return near() + V(0.5, 1.2, 0)
	end, 3, 4)
	d:tipTo(function()
		return near() + V(-1.8, 1.0, 0)
	end, 1.5, 4)
	d:tipTo(function()
		return V(near().X - 1.8, 0.25, zt)
	end, 1.5, 4)
	d:tipTo(function()
		return V(near().X + 0.3, 0.25, zt)
	end, 1.5, 8)
	d:release()
	d:wait(0.5)
	return tbl.Position.X - x0
end

local function hook(d: any): (boolean, string)
	local s = d.session
	local hooks0 = s.hooks
	local pulls = 0
	for i = 1, 5 do
		pulls = i
		hookOnce(d)
		if s.state ~= "play" then
			return false, "dropped the cake on pull " .. i
		end
		if within(s) then
			break
		end
	end
	if not within(s) then
		return false, string.format("the cake is still out of reach after %d pulls (%d catches)", pulls, s.hooks - hooks0)
	end
	local won = eat(d)
	return won, string.format("%s after %d pulls (%d catches)", if won then "ate it" else "in reach but missed the mouth", pulls, s.hooks - hooks0)
end

-- Spear the cake with a quick poke, lift it, flick it off the tines at the face.
local function spear(d: any): (boolean, string)
	local s = d.session
	if not grabFork(d, 1.0) then
		return false, "couldn't grab the fork"
	end
	local speared = false
	local old = s.onEvent
	s.onEvent = function(k: string, x: any)
		if k == "spear" then
			speared = true
		end
		old(k, x)
	end
	d:moveTo(V(6, 5.8, s.rig.hand.Position.Z), 6, 4)
	d:moveTo(V(6, 5.8, cakePos(s).Z), 3, 4)
	d:tipTo(function()
		return cakePos(s) + V(1.6, 0.5, 0)
	end, 3, 4)
	d:tipTo(function()
		return cakePos(s) + V(-0.5, 0.1, 0)
	end, 14, 1)
	s.onEvent = old
	if not speared then
		return false, "the tines didn't stick"
	end
	d:tipTo(function()
		return cakePos(s) + V(0.5, 2, 0)
	end, 2, 3)
	d:moveTo(V(8.4, 8.6, 1.3), 45, 1)
	d:release()
	d:waitUntil(function()
		return s.state ~= "play"
	end, 4)
	return s.state == "won", "flick: " .. s.state
end

local RUN: { [string]: (any) -> (boolean, string) } = { settle = settle, holds = holds, rug = rug, hook = hook, spear = spear }

export type Result = { name: string, ok: boolean, note: string, seconds: number }

function Proofs.Run(d: any, name: string): (boolean, string)
	d.session:Reset()
	d:wait(1.2)
	local ok, passed, note = pcall(RUN[name], d)
	d:release()
	if not ok then
		return false, "error: " .. tostring(passed)
	end
	return passed == true, tostring(note)
end

function Proofs.RunAll(d: any, onLine: ((Result) -> ())?): { Result }
	local out: { Result } = {}
	for _, n in Proofs.Checks do
		local t0 = os.clock()
		local ok, note = Proofs.Run(d, n)
		local r = { name = n, ok = ok, note = note, seconds = os.clock() - t0 }
		table.insert(out, r)
		if onLine then
			onLine(r)
		end
	end
	return out
end

function Proofs.Report(results: { Result }, s: any, extra: string): string
	local lines = { "Cake Too Far physics check " .. extra }
	local passed = 0
	for _, r in results do
		if r.ok then
			passed += 1
		end
		table.insert(lines, string.format("%s %s: %s (%.0fs)", if r.ok then "PASS" else "FAIL", r.name, r.note, r.seconds))
	end
	table.insert(lines, string.format("%d/%d passed; safety-net fixes %d", passed, #results, s.autoFixes))
	for _, n in s.notes do
		table.insert(lines, "note: " .. n)
	end
	return table.concat(lines, "\n")
end

return Proofs
