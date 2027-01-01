--!strict
--[[
	Proofs: the Studio physics check (gameplay engineer). Headless test servers never step physics, so the owner's
	Studio is the only place real Roblox physics can be seen. One button runs every check below on the live room
	with scripted hands (the same moves the offline mirror in tools/ runs), in about seven minutes, and returns one
	short text block to copy back: for each check where and why it failed (positions on the play plane, speeds, how
	long a catch held, the cake's biggest jerk, anything that left the plane), the fork's length and the frame rate,
	then a note of the player's own attempts before the check.

	Proofs.Checks: { string }                               "settle", "holds", "rug", "hook", "spear"
	Proofs.Run(driver, name): (boolean, string)              passed?, a short plain note
	Proofs.RunAll(driver, onLine?): { Result }               Result = { name, ok, note, seconds }
	Proofs.Report(results, session, extra, play?): string    the copy-out text block (play = Proofs.PlayNote(...))
	Proofs.PlayNote(stats, now): string                      the player's own attempts, one line
	Every check resets the room first, and every wait inside has a time limit, so a stuck check fails and the next
	one still runs.
]]

local IK = require(script.Parent.IK)

local Proofs = {}

Proofs.Checks = { "settle", "holds", "rug", "hook", "spear", "phone", "china", "tall", "castors", "basket", "best", "cat", "train", "window", "returns" }
Proofs.Titles = {
	settle = "Room settles (cake stays on its plate)",
	holds = "Hand holds a cup, and picks up the fork anywhere",
	rug = "Way to win: pull the rug",
	hook = "Way to win: hook the table's low rail and drag",
	spear = "Way to win: spear the cake and bring it in on the fork",
	phone = "Ring Ring: haul the table, the handset to his ear",
	china = "The Good China: haul the table past the cup towers",
	tall = "Tall Order: haul the table with the cake stand",
	castors = "On Castors: haul the rolling table",
	basket = "Hanging Basket: push it, catch the cake on the swing",
	best = "Sunday Best: the stand on the rolling table",
	cat = "Biscuit: poke the cat along, then haul the table",
	train = "The Birthday Express: spear the cake off the train",
	window = "The Open Window: haul the table between gusts",
	returns = "Many Happy Returns: cat, gusts, castors and stand",
}

local V = Vector3.new

local function xy(p: Vector3): string
	return string.format("(%.1f, %.1f)", p.X, p.Y)
end

local function cakePos(s: any): Vector3
	local c = s:Cake()
	return if c then c.Position else Vector3.zero
end

local function tableX(s: any): number
	local t = s:Find("Table")
	return if t and t.PrimaryPart then (t.PrimaryPart :: BasePart).Position.X else 0
end

local function within(s: any): boolean
	local c = cakePos(s)
	return (IK.clampTarget(s.rig.ik, c) - c).Magnitude < 0.8
end

local function part(s: any, kind: string, name: string): BasePart?
	local m = s:Find(kind)
	return if m then m:FindFirstChild(name) :: BasePart? else nil
end

local function plane(s: any, p: Vector3): Vector3
	return V(p.X, p.Y, s.cfg.PlaneZ)
end

-- What's near the hand (for "no grab" notes): the three nearest grabbable parts and their distances.
local function nearby(s: any): string
	local hp = s.rig.hand.Position
	local list = {}
	for _, m in s.folder:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Grab") ~= nil then
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					local lp = p.CFrame:PointToObjectSpace(hp)
					local h = p.Size / 2
					local q = V(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
					table.insert(list, { n = tostring(m:GetAttribute("Kind")) .. "." .. p.Name, d = (lp - q).Magnitude })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(3, #list) do
		table.insert(out, string.format("%s %.2f", list[i].n, list[i].d))
	end
	return "hand " .. xy(hp) .. ", nearest " .. table.concat(out, ", ")
end

-- Take the cake (lift clear first), raise it, then bring it to the mouth (which moves as he leans).
local function eat(d: any): (boolean, string)
	local s = d.session
	local hp = s.rig.hand.Position
	d:moveTo(plane(s, V(math.min(hp.X, 6.5), 6.2, 0)), 8, 3)
	local c = cakePos(s)
	d:moveTo(plane(s, c + V(0.4, 1.4, 0)), 8, 5)
	c = cakePos(s)
	d:moveTo(plane(s, c + V(0.3, 0.35, 0)), 3, 3)
	if not d:grab() then
		return false, "couldn't take the cake: " .. nearby(s)
	end
	if s.rig:Held() ~= (s:Cake() :: BasePart).Parent then
		return false, "took the " .. tostring((s.rig:Held() :: Model):GetAttribute("Kind")) .. " instead of the cake"
	end
	hp = s.rig.hand.Position
	d:moveTo(V(hp.X, hp.Y + 2, hp.Z), 4, 3)
	local t0 = os.clock()
	local best = math.huge
	while os.clock() - t0 < 6 and s.state == "play" do
		d:moveTo(s:GoalSpot() + V(-0.4, 0.2, 0), 5, 0.3)
		best = math.min(best, (cakePos(s) - s:GoalSpot()).Magnitude)
	end
	if s.state == "won" then
		return true, "ate it"
	end
	return false, string.format("cake came within %.2f of the mouth (needs %.2f), %s", best, s.cfg.MouthReach, s.state)
end

-- Pick the fork up at a point `along` studs from its handle end (along the fork's own axis), hand just above it.
local function grabFork(d: any, along: number): (boolean, string)
	local s = d.session
	local fork = s:Find("Fork")
	local grip = part(s, "Fork", "Grip")
	if not fork or not grip then
		return false, "no fork"
	end
	-- the first point from `along` toward the tines that the hand can reach (the fork may lie under the chair)
	local p = grip.CFrame:PointToWorldSpace(V(-grip.Size.X / 2 + along, 0, 0))
	for k = 0, 40 do
		local q = grip.CFrame:PointToWorldSpace(V(-grip.Size.X / 2 + along + 0.2 * k, 0, 0))
		local want = plane(s, q + V(0, 0.55, 0))
		if (IK.clampTarget(s.rig.ik, want) - want).Magnitude < 0.1 then
			p = q
			break
		end
	end
	d:moveTo(plane(s, p + V(0, 2, 0)), 12, 4)
	d:moveTo(plane(s, p + V(0, 0.55, 0)), 5, 3)
	if not d:grab() then
		return false, "nothing grabbed: " .. nearby(s)
	end
	local held = s.rig:Held()
	if held ~= fork then
		local what = if held then tostring(held:GetAttribute("Kind")) else "?"
		d:release()
		return false, "grabbed the " .. what .. " instead: " .. nearby(s)
	end
	return true, ""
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
	local ok = s.state == "play" and moved < 0.3 and smashes == 0 and s.autoFixes == 0 and s.diag.offPlane < 0.1
	return ok, string.format("cake moved %.2f in 5 s, %d smashes, off plane %.2f (%s), %s", moved, smashes, s.diag.offPlane, s.diag.offWho, s.state)
end

local function holdStill(d: any, pp: BasePart): (number, number)
	d:wait(0.6)
	local p0 = pp.Position
	local shake, drift = 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < 0.8 do
		task.wait()
		shake = math.max(shake, pp.AssemblyLinearVelocity.Magnitude)
		drift = math.max(drift, (pp.Position - p0).Magnitude)
	end
	return shake, drift
end

local function holds(d: any): (boolean, string)
	local s = d.session
	local notes = {}
	local allOk = true
	-- the cup: lift it off the crate, hold it still, set it down gently on the floor in front of him
	local cup = s:Find("Teacup")
	if cup and cup.PrimaryPart then
		local p = (cup.PrimaryPart :: BasePart).Position
		d:moveTo(plane(s, p + V(0, 1.5, 0)), 10, 4)
		d:moveTo(plane(s, p + V(0, 0.6, 0)), 4, 3)
		if d:grab() and s.rig:Held() == cup then
			d:moveTo(plane(s, V(4.5, 5.0, 0)), 6, 4)
			local sh, dr = holdStill(d, cup.PrimaryPart :: BasePart)
			local ok = sh < 1.5 and dr < 0.3
			allOk = allOk and ok
			table.insert(notes, string.format("cup shake %.2f drift %.2f", sh, dr))
			d:moveTo(plane(s, V(4.5, 0.9, 0)), 5, 3)
			d:release()
		else
			allOk = false
			table.insert(notes, "cup: no grab, " .. nearby(s))
			d:release()
		end
	end
	-- the fork, picked up at the handle end, the middle and by the head (wherever it lies now)
	local L = s.cfg.ForkLen
	for _, along in { 1.0, L * 0.5, L - s.cfg.ForkHeadL - 0.3 } do
		local ok, why = grabFork(d, along)
		if ok then
			d:moveTo(plane(s, s.rig.hand.Position + V(-0.5, 2.5, 0)), 5, 3)
			local pp = (s:Find("Fork") :: Model).PrimaryPart :: BasePart
			local sh = holdStill(d, pp)
			local tip = s.rig:TipPosition() or Vector3.zero
			table.insert(notes, string.format("fork@%.1f ok, shake %.2f, tip %s", along, sh, xy(tip)))
			d:moveTo(plane(s, s.rig.hand.Position + V(0, -2.3, 0)), 5, 3)
			d:release()
			d:wait(0.5)
		else
			allOk = false
			table.insert(notes, string.format("fork@%.1f %s", along, why))
		end
	end
	return allOk, table.concat(notes, "; ")
end

local function rug(d: any): (boolean, string)
	local s = d.session
	local lines = {}
	for stroke = 1, 4 do
		local r = part(s, "Rug", "Rug")
		if not r then
			return false, "no rug"
		end
		-- the farthest point of the rug the hand can reach, down its middle
		local edge = r.CFrame:PointToWorldSpace(V(r.Size.X / 2 - 0.2, 0.1, 0))
		local x = nil
		for k = 0, 50 do
			local p = V(edge.X - 0.25 * k, 0.47, s.cfg.PlaneZ)
			if (IK.clampTarget(s.rig.ik, p) - p).Magnitude < 0.12 then
				x = p.X
			end
		end
		if not x then
			table.insert(lines, "rug end at x " .. string.format("%.1f", edge.X) .. " out of reach")
			return false, table.concat(lines, "; ")
		end
		d:moveTo(plane(s, V(x + 1, 2.5, 0)), 14, 4)
		d:moveTo(plane(s, V(x, 0.3, 0)), 6, 3)
		-- once the table has come over the rug's end the hand may take the table itself: that will do
		if not d:grab() or (s.rig:Held() ~= s:Find("Rug") and s.rig:Held() ~= s:Find("Table")) then
			table.insert(lines, string.format("s%d no rug grab at x %.1f: %s", stroke, x, nearby(s)))
			d:release()
			return false, table.concat(lines, "; ")
		end
		local r0, t0, c0 = r.Position.X, tableX(s), cakePos(s).X
		-- the rug theory (v169): the table slips on the rug when a stroke starts hard. Watch the rug's peak
		-- acceleration, the table's slip on the rug, and how far its far feet stand from the rug's far end.
		local peakA, lastV = 0, r.AssemblyLinearVelocity
		local watch = game:GetService("RunService").Heartbeat:Connect(function(dt: number)
			local v = r.AssemblyLinearVelocity
			peakA = math.max(peakA, (v - lastV).Magnitude / math.max(dt, 1 / 240))
			lastV = v
		end)
		d:moveTo(plane(s, V(x + 4.2, 0.4, 0)), 3.5, 5)
		d:release()
		d:wait(0.4)
		watch:Disconnect()
		local rugMove, tableMove = r.Position.X - r0, tableX(s) - t0
		local farEnd = r.Position.X - r.Size.X / 2
		local farFeet = tableX(s) - s.cfg.TableW / 2 + s.cfg.LipInset
		table.insert(lines, string.format("s%d@%.1f rug +%.1f table +%.1f (slip %.1f, rug peak %.0f/s2, far feet %.1f in from the rug end) cake +%.1f",
			stroke, x, rugMove, tableMove, rugMove - tableMove, peakA, farFeet - farEnd, cakePos(s).X - c0))
		if s.state ~= "play" then
			return false, table.concat(lines, "; ") .. "; lost: " .. s.diag.lossCause
		end
		if within(s) then
			break
		end
	end
	if not within(s) then
		local reachX = IK.clampTarget(s.rig.ik, V(-20, cakePos(s).Y, s.cfg.PlaneZ)).X
		table.insert(lines, string.format("cake at x %.1f, hand reaches x %.1f", cakePos(s).X, reachX))
		return false, table.concat(lines, "; ")
	end
	local won, why = eat(d)
	table.insert(lines, why)
	return won, table.concat(lines, "; ")
end

-- One hook, aimed like the player's cursor (the scripted hand steers the fork's tip): tines over the near low rail,
-- down inside it, then draw the table in. Returns a short note and whether a catch happened.
local function hookOnce(d: any, n: number): (string, boolean)
	local s = d.session
	local function near(): Vector3
		local p = part(s, "Table", "RailNear")
		return if p then p.Position else Vector3.zero
	end
	local ok, why = grabFork(d, 1.5)
	if not ok then
		return string.format("p%d fork: %s", n, why), false
	end
	d:moveTo(plane(s, V(5.5, 5.6, 0)), 6, 4)
	local x0, c0 = tableX(s), cakePos(s).X
	local latch0 = s.diag.latchCount
	local rail = near()
	local inner = rail.X - s.cfg.RailThick / 2
	d:tipTo(function()
		return plane(s, near() + V(0.6, 1.2, 0))
	end, 5, 3)
	d:tipTo(function()
		return plane(s, near() + V(-0.7, 1.0, 0))
	end, 2.5, 2.5)
	d:tipTo(function()
		return plane(s, V(near().X - 0.6, 0.25, 0))
	end, 2.5, 2.5)
	local tip = s.rig:TipPosition() or Vector3.zero
	-- draw it in, steadily, until the cake is within reach (or the catch is lost for long)
	d:tipTo(function()
		return plane(s, V(near().X + 3.5, 0.3, 0))
	end, 1.8, 8, 0.01, function()
		return within(s)
	end)
	local caught = s.diag.latchCount > latch0
	d:release()
	d:wait(0.4)
	local note
	if caught then
		note = string.format("p%d caught %.1fs, table +%.1f cake +%.1f, let go: %s", n, s.diag.lastHold, tableX(s) - x0, cakePos(s).X - c0, s.diag.lastRelease)
	else
		note = string.format("p%d no catch: tines got to %s, rail inner face x %.1f, table +%.1f", n, xy(tip), inner, tableX(s) - x0)
	end
	return note, caught
end

local function hook(d: any): (boolean, string)
	local s = d.session
	local lines = {}
	for i = 1, 4 do
		local note = hookOnce(d, i)
		table.insert(lines, note)
		if s.state ~= "play" then
			table.insert(lines, "lost: " .. s.diag.lossCause)
			return false, table.concat(lines, "; ")
		end
		if within(s) then
			break
		end
	end
	table.insert(lines, string.format("jerk max %.0f, tilt max %.0f deg", s.diag.cakeJerkMax, s.diag.tiltMax))
	if not within(s) then
		table.insert(lines, string.format("cake still at x %.1f", cakePos(s).X))
		return false, table.concat(lines, "; ")
	end
	local won, why = eat(d)
	table.insert(lines, why)
	return won, table.concat(lines, "; ")
end

-- Stage: everything on the rug moves `dx` toward him (as if the table had been dragged), the fork in the hand.
local function stage(s: any, dx: number)
	for _, kind in { "Rug", "Table", "Plate", "Cake", "Crate", "Saucer", "Teacup", "Book" } do
		for _, m in s:FindAll(kind) do
			m:PivotTo(m:GetPivot() + V(dx, 0, 0))
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
	end
end

-- Spear: the table as if dragged once, then a quick poke of the tines, lift, and flick it off at the face.
local function spear(d: any): (boolean, string)
	local s = d.session
	local ok, why = grabFork(d, 1.0)
	if not ok then
		return false, "fork: " .. why
	end
	d:moveTo(plane(s, V(5.5, 5.8, 0)), 6, 4)
	stage(s, 4.5)
	d:wait(0.8)
	local speared = false
	local old = s.onEvent
	s.onEvent = function(k: string, x: any)
		if k == "spear" then
			speared = true
		end
		old(k, x)
	end
	s.diag.spearAlong = 0
	d:tipTo(function()
		return plane(s, cakePos(s) + V(1.6, 0.5, 0))
	end, 3, 4)
	local at = s.rig:TipPosition() or Vector3.zero
	d:tipTo(function()
		return plane(s, cakePos(s) + V(-0.5, 0.1, 0))
	end, 14, 1)
	s.onEvent = old
	if not speared then
		return false, string.format("no stick: tip from %s to cake %s, fastest poke %.1f (needs %.1f)", xy(at), xy(cakePos(s)), s.diag.spearAlong or 0, s.cfg.SpearSpeed)
	end
	d:tipTo(function()
		return plane(s, cakePos(s) + V(0.5, 3.5, 0))
	end, 2, 3)
	if not s.spearJoint then
		return false, "fell off the fork while lifting"
	end
	-- bring the tines in toward his face: the grip slides down the shaft and he bites the cake off the fork
	local best = math.huge
	local t0 = os.clock()
	while os.clock() - t0 < 12 and s.state == "play" and s.spearJoint do
		d:tipTo(function()
			return s:PlaneMouth() + V(-1.5, 0.3, 0)
		end, 3, 0.5)
		best = math.min(best, (cakePos(s) - s:PlaneMouth()).Magnitude)
	end
	return s.state == "won", string.format("bite: %s, closest to mouth %.2f", s.state, best)
end

-- Level 5: push the basket with the tines, let the fork go, take the cake in the hand as it swings in.
local function basket(d: any): (boolean, string)
	local s = d.session
	local ok, why = grabFork(d, 1.0)
	if not ok then
		return false, "fork: " .. why
	end
	local base = part(s, "Basket", "Base") :: BasePart
	d:moveTo(plane(s, V(5.5, 5.0, 0)), 6, 4)
	local b0 = base.Position
	local sway = 0
	d:tipTo(function()
		return plane(s, b0 + V(1.8, 0.3, 0))
	end, 5, 4)
	d:tipTo(function()
		return plane(s, b0 + V(-3.0, 0.8, 0))
	end, 6, 3)
	d:tipTo(function()
		return V(4, 2, s.cfg.PlaneZ)
	end, 30, 0.4)
	local pushed = base.Position.X - b0.X
	d:release()
	local far, near = -math.huge, math.huge
	local t0 = os.clock()
	while os.clock() - t0 < 8 and s.state == "play" do
		local c = cakePos(s)
		far = math.max(far, c.X)
		sway = math.max(sway, base.AssemblyLinearVelocity.Magnitude)
		d:moveTo(IK.clampTarget(s.rig.ik, plane(s, c + V(0.2, 0.3, 0))), 20, 0.05)
		local dist = (s.rig.hand.Position - cakePos(s)).Magnitude
		near = math.min(near, dist)
		if dist < 1.2 and d:grab() then
			if s.rig:Held() == s:Find("Cake") then
				break
			end
			d:release()
		end
	end
	local note = string.format("pushed %.1f, cake swung to x %.1f (fastest %.1f/s), hand got within %.1f", pushed, far, sway, near)
	if s.rig:Held() ~= s:Find("Cake") then
		return false, note .. ", no cake, " .. s.state
	end
	d:moveTo(plane(s, s.rig.hand.Position + V(0, 1.5, 0)), 5, 2)
	t0 = os.clock()
	while os.clock() - t0 < 6 and s.state == "play" do
		d:moveTo(s:PlaneMouth() + V(-0.4, 0.2, 0), 5, 0.3)
	end
	return s.state == "won", note .. ", " .. s.state
end

-- Levels 7 and 10: poke the cat until it has hopped out of the way, then haul the table.
local function cat(d: any): (boolean, string)
	local s = d.session
	local ok, why = grabFork(d, 1.0)
	if not ok then
		return false, "fork: " .. why
	end
	local body = (s:Find("Cat") :: Model).PrimaryPart :: BasePart
	d:moveTo(plane(s, V(5.5, 5.6, 0)), 6, 4)
	for _ = 1, 8 do
		if body.Position.X > 2 or s.state ~= "play" or not s.rig:Held() then
			break
		end
		local n0 = s.attempt.catPokes
		d:tipTo(function()
			return plane(s, body.Position + V(-0.2, 2.0, 0))
		end, 7, 2)
		d:tipTo(function()
			return plane(s, body.Position + V(-0.2, 0.2, 0))
		end, 6, 1, nil, function()
			return s.attempt.catPokes > n0
		end)
		d:tipTo(function()
			return plane(s, body.Position + V(0, 2.4, 0))
		end, 7, 0.6)
	end
	d:release()
	d:wait(0.5)
	local note = string.format("%d pokes, cat at x %.1f, %s", s.attempt.catPokes, body.Position.X, s.state)
	if s.state ~= "play" then
		return false, note
	end
	local won, rest = hook(d)
	return won, note .. "; " .. rest
end

-- Level 8: wait over the near end of the track, poke the cake as the wagon arrives, lift it, bring it in.
local function train(d: any): (boolean, string)
	local s = d.session
	local ok, why = grabFork(d, 1.0)
	if not ok then
		return false, "fork: " .. why
	end
	local wagon = (s:Find("Train") :: Model).PrimaryPart :: BasePart
	d:moveTo(plane(s, V(5.5, 5.8, 0)), 6, 4)
	local near = s.cfg.TrainNear
	local far = -math.huge
	for _ = 1, 3 do
		d:tipTo(function()
			return plane(s, V(near + 2.2, 2.0, 0))
		end, 4, 4)
		d:waitUntil(function()
			far = math.max(far, wagon.Position.X)
			return wagon.Position.X > near - 0.6 or s.state ~= "play"
		end, 14)
		d:tipTo(function()
			return plane(s, cakePos(s) + V(-0.5, 0.1, 0))
		end, 14, 1)
		if s.spearJoint or s.state ~= "play" then
			break
		end
	end
	local note = string.format("train got to x %.1f, fastest poke %.1f, arrivals %d", far, s.diag.spearAlong, s.attempt.trips)
	if not s.spearJoint then
		return false, note .. ", no stick, " .. s.state
	end
	d:tipTo(function()
		return plane(s, cakePos(s) + V(0.5, 3.0, 0))
	end, 2, 3)
	local t0 = os.clock()
	while os.clock() - t0 < 12 and s.state == "play" and s.spearJoint do
		d:tipTo(function()
			return s:PlaneMouth() + V(-1.5, 0.3, 0)
		end, 3, 0.5)
	end
	return s.state == "won", note .. ", " .. s.state
end

-- the level each check runs on (1 unless listed)
local Levels = require(script.Parent.Levels)
local ON_LEVEL: { [string]: number } = {
	phone = Levels.Find("Ring Ring"), china = Levels.Find("The Good China"), tall = Levels.Find("Tall Order"), castors = Levels.Find("On Castors"),
	basket = Levels.Find("Hanging Basket"), best = Levels.Find("Sunday Best"), cat = Levels.Find("Biscuit"), train = Levels.Find("The Birthday Express"),
	window = Levels.Find("The Open Window"), returns = Levels.Find("Many Happy Returns"),
}

local RUN: { [string]: (any) -> (boolean, string) } = { settle = settle, holds = holds, rug = rug, hook = hook, spear = spear, phone = hook, china = hook, tall = hook, castors = hook, basket = basket, best = hook, cat = cat, train = train, window = hook, returns = cat }

export type Result = { name: string, ok: boolean, note: string, seconds: number, offPlane: number, offWho: string }

function Proofs.Run(d: any, name: string): (boolean, string)
	d.session.level = ON_LEVEL[name] or 1 -- each check has its own level, whatever level is open
	d.session:Reset()
	d:wait(1.0)
	d.session:ResetDiag()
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
		local diag = d.session.diag
		local r = { name = n, ok = ok, note = note, seconds = os.clock() - t0, offPlane = diag.offPlane, offWho = diag.offWho }
		table.insert(out, r)
		if onLine then
			onLine(r)
		end
	end
	return out
end

local function mmss(t: number): string
	return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60))
end

function Proofs.PlayNote(st: any, now: number): string
	if st.forkGrabs == 0 and st.rugGrabs == 0 and st.rooms <= 1 then
		return "your play: none yet"
	end
	local causes: { [string]: number } = {}
	for _, c in st.losses do
		local k = string.gsub(c, " %(.*%)", "")
		causes[k] = (causes[k] or 0) + 1
	end
	local cl = {}
	for k, n in causes do
		table.insert(cl, string.format("%s x%d", k, n))
	end
	table.sort(cl)
	return string.format("your play: %s played, %d rooms, first hook %s, %d pulls, fork grabs %d, rug grabs %d, wins %d%s, lost: %s",
		mmss(now - st.startedAt), st.rooms, if st.firstHookAt then mmss(st.firstHookAt) else "never", st.pulls, st.forkGrabs,
		st.rugGrabs, st.wins, if st.firstWinAt then " (first at " .. mmss(st.firstWinAt) .. ")" else "",
		if #cl > 0 then table.concat(cl, ", ") else "nothing")
end

function Proofs.Report(results: { Result }, s: any, extra: string, play: string?): string
	local lines = { "Cake Too Far physics check " .. extra }
	local passed = 0
	local off, who = 0, ""
	for _, r in results do
		if r.ok then
			passed += 1
		end
		if r.offPlane > off then
			off, who = r.offPlane, r.offWho
		end
		table.insert(lines, string.format("%s %s (%.0fs): %s", if r.ok then "PASS" else "FAIL", r.name, r.seconds, r.note))
	end
	table.insert(lines, string.format("%d/%d passed; plane: farthest off %.2f (%s); safety-net fixes %d", passed, #results, off, if who ~= "" then who else "-", s.autoFixes))
	for _, n in s.notes do
		table.insert(lines, "note: " .. n)
	end
	if play then
		table.insert(lines, play)
	end
	return table.concat(lines, "\n")
end

return Proofs
