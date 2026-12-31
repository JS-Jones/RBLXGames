--!strict
--[[
	Proofs: scripted hands that try to win (gameplay engineer). They need real physics, which headless test servers
	don't run, so they're started from the Studio tune panel ("Run proofs") in Play mode, on the live session.
	Each proof resets the room, plays, and reports whether the cake reached the mouth within its time limit.

	Proofs.List: { string }                                    "rug", "hook", "spear"
	Proofs.Run(driver, name): (boolean, string)                 won?, a short note
	Proofs.RunAll(driver): { { name, ok, note } }
]]

local Proofs = {}

Proofs.List = { "rug", "hook", "spear" }

local V = Vector3.new

local function cakePos(s: any): Vector3
	local c = s:Cake()
	return if c then c.Position else Vector3.zero
end

-- Take the cake in the hand once it's within reach and lift it to the mouth.
local function eat(d: any): boolean
	local s = d.session
	local c = cakePos(s)
	d:moveTo(c + V(0.4, 0.9, 0), 10, 5)
	d:moveTo(c + V(0.3, 0.2, 0), 4, 3)
	if not d:grab() then
		return false
	end
	d:moveTo(c + V(1.5, 1.5, 0), 5, 4)
	d:moveTo(s:Mouth() + V(-0.6, 0, 0), 5, 6)
	return d:waitUntil(function()
		return s.state == "won"
	end, 3)
end

local function within(s: any): boolean
	local c = cakePos(s)
	local t = s.rig:Target()
	s.rig:SetTarget(c)
	local ok = (s.rig:Target() - c).Magnitude < 0.8
	s.rig:SetTarget(t)
	return ok
end

-- 1. Pull the rug: grab its near edge on the floor, drag it under the chair, reach out again, until the trolley
--    (standing on the rug's far end) brings the cake within reach.
local function rug(d: any): (boolean, string)
	local s = d.session
	for stroke = 1, 4 do
		local r = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
		local edge = r.CFrame:PointToWorldSpace(V(r.Size.X / 2 - 0.4, 0.1, 0))
		d:moveTo(V(edge.X + 1, 2.5, edge.Z), 14, 4)
		d:moveTo(V(edge.X, 0.3, edge.Z), 6, 3)
		if not d:grab() then
			return false, "couldn't grab the rug on stroke " .. stroke
		end
		d:moveTo(V(edge.X + 4.2, 0.4, edge.Z), 3.5, 5)
		d:release()
		d:wait(0.4)
		if s.state ~= "play" then
			return false, "dropped the cake on stroke " .. stroke
		end
		if within(s) then
			break
		end
	end
	if not within(s) then
		return false, "the cake is still out of reach"
	end
	return eat(d), "rug"
end

local function grabFork(d: any): boolean
	local s = d.session
	local f = s:Find("Fork") :: Model
	local grip = f:FindFirstChild("Grip") :: BasePart
	local p = grip.CFrame:PointToWorldSpace(V(0.4, 0, 0))
	d:moveTo(V(p.X, 2.5, p.Z), 14, 4)
	d:moveTo(p + V(0, 0.2, 0), 6, 3)
	return d:grab()
end

-- 2. Hook the trolley's far handle with the fork and draw it in.
local function hook(d: any): (boolean, string)
	local s = d.session
	if not grabFork(d) then
		return false, "couldn't grab the fork"
	end
	d:moveTo(V(6.5, 7, 0.4), 8, 4)
	d:moveTo(V(2.6, 6.6, 0.3), 6, 4)
	d:moveTo(V(2.0, 4.9, 0.3), 3, 4)
	for _ = 1, 3 do
		d:moveTo(V(6.5, 4.4, 0.4), 2.5, 6)
		if within(s) or s.state ~= "play" then
			break
		end
		d:moveTo(V(2.4, 6.4, 0.3), 5, 4)
		d:moveTo(V(2.0, 4.9, 0.3), 3, 4)
	end
	d:release()
	d:wait(0.5)
	if s.state ~= "play" then
		return false, "dropped the cake"
	end
	if not within(s) then
		return false, "the cake is still out of reach"
	end
	return eat(d), "hook"
end

-- 3. Spear the cake with the fork, lift it high, and flick the fork back toward the face: the cake tears off the
--    tines and flies at the mouth (a trick shot).
local function spear(d: any): (boolean, string)
	local s = d.session
	if not grabFork(d) then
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
	local c = cakePos(s)
	d:moveTo(V(5.5, 7, 0.4), 8, 4)
	d:moveTo(V(3.0, c.Y + 1.6, c.Z), 6, 4)
	d:moveTo(V(1.6, c.Y + 1.2, c.Z), 14, 2)
	s.onEvent = old
	if not speared then
		return false, "the tines didn't stick"
	end
	d:moveTo(V(2.6, 5.2, 0.4), 3, 4)
	d:moveTo(V(4.0, 6.5, 0.6), 3, 4)
	d:moveTo(V(8.4, 8.6, 1.3), 45, 1)
	d:release()
	local won = d:waitUntil(function()
		return s.state ~= "play"
	end, 4)
	return won and s.state == "won", "spear: " .. s.state
end

local RUN: { [string]: (any) -> (boolean, string) } = { rug = rug, hook = hook, spear = spear }

function Proofs.Run(d: any, name: string): (boolean, string)
	d.session:Reset()
	d:wait(1.5)
	local ok, won, note = pcall(RUN[name], d)
	if not ok then
		return false, "error: " .. tostring(won)
	end
	d:release()
	return won == true, note
end

function Proofs.RunAll(d: any): { { name: string, ok: boolean, note: string } }
	local out = {}
	for _, n in Proofs.List do
		local ok, note = Proofs.Run(d, n)
		table.insert(out, { name = n, ok = ok, note = note })
	end
	return out
end

return Proofs
