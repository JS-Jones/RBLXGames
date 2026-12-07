--!strict
--[[
	Hunt/Tutorial: the scripted first game (GDD 18.2; design/contract.md 4.4). Runs only while the Player attribute
	Game1 is true and the running game is game 1. Every beat has its GDD fallback timer; no beat waits forever.
	  1 Launch    prompt "Launch" at the first BallReady
	  2 Flip      prompt "Flip" when the ball first comes down near a flipper; first-flip assist (0.5x up to 2 s)
	  3 Twist     a private Bone Raptor (warm prints; reveals at 30; never flees or fades; drifts toward the ball's x);
	              its catch -> Play("TutorialCatch", gx, gy, x, y, t). Fallback: after 15 s it moves to waypoint 2.
	  4 GROW      a private GROW flask 30 ahead of the ball with a magnet; its touch -> Play("TutorialGrow", x, y, t).
	              Fallback: re-spawns after 10 s.
	  5 Rex Echo  rumble ramp 1.5 s, then the Echo charges at 26/s; its bonk -> Play("EchoBonk", ex, ey, x, y, t).
	              Fallback: with < 3 s of GROW left it homes in at 60/s.
	Bus events fired: TutorialPrompt {id}, TutorialPromptDone {id} (addition), GhostReveal {..., private = true},
	RexEchoAppear {x, y}, RexEchoBonk {x, y}, RexRumble {c}.
]]
local Tutorial = {}

local ctx: any = nil
local Config: any = nil
local O: any = nil

local S = {
	active = false,
	launched = false,
	launchT = 0,
	flipPrompted = false,
	slowUntil = 0,
	firstFlipT = 0,
	twist = nil :: any,
	catchT = 0,
	flask = nil :: any,
	growT = 0,
	echo = nil :: any,
	lastTwist = nil :: any, -- where the Raptor was caught (re-armed there if the server rejects the catch)
	notGiantSince = 0,
	done = false,
	lastRumbleAt = 0,
	promptShown = {} :: { [string]: boolean },
}

local folder: Folder? = nil

local function prompt(id: string)
	if S.promptShown[id] then
		return
	end
	S.promptShown[id] = true
	ctx.fire("TutorialPrompt", { id = id })
end

local function promptDone(id: string)
	ctx.fire("TutorialPromptDone", { id = id })
end

local function waypoint(i: number): (number, number)
	local L = ctx.Layout
	local w = L and L.Default and L.Default.waypoints and L.Default.waypoints[i]
	if typeof(w) == "Vector2" then
		return w.X, w.Y
	end
	local fallback = { [2] = { 0, 96 }, [8] = { -36, 158 }, [9] = { 0, 160 }, [10] = { 36, 158 } }
	local f = fallback[i] or { 0, 160 }
	return f[1], f[2]
end

local function allWaypoints(): { Vector2 }
	local L = ctx.Layout
	local w = L and L.Default and L.Default.waypoints
	if type(w) == "table" and #w > 0 then
		return w
	end
	return { Vector2.new(-36, 158), Vector2.new(0, 160), Vector2.new(36, 158), Vector2.new(-60, 236), Vector2.new(60, 236) }
end

local function clearModel(m: any)
	if typeof(m) == "Instance" then
		m:Destroy()
	end
end

local function rumble(c: number)
	ctx.rumbleOwner = if c > 0 then "Tutorial" else ""
	ctx.tableCall("SetRumble", c)
	ctx.fire("RexRumble", { c = c })
end

local function stopAll()
	if S.twist then
		clearModel(S.twist.model)
	end
	if S.flask then
		clearModel(S.flask.model)
		ctx.tableCall("ClearAttractor")
	end
	if S.echo then
		clearModel(S.echo.model)
	end
	if ctx.rumbleOwner == "Tutorial" then
		rumble(0)
	end
	if S.slowUntil > 0 then
		ctx.tableCall("SetTimeScale", 1)
		S.slowUntil = 0
	end
	ctx.extras.tut = nil
	ctx.extras.echo = nil
	S.twist, S.flask, S.echo = nil, nil, nil
	S.active = false
end

local function reset()
	stopAll()
	S.launched = false
	S.launchT = 0
	S.flipPrompted = false
	S.firstFlipT = 0
	S.catchT = 0
	S.growT = 0
	S.lastTwist = nil
	S.notGiantSince = 0
	S.done = false
	S.promptShown = {}
end

---------------------------------------------------------------------------------------------------------------------
-- Beat 3: the private Bone Raptor
---------------------------------------------------------------------------------------------------------------------
local function spawnTwist(ball: any)
	local best, bestD = 9, math.huge
	for _, i in O.TutorialGhostWaypoints do
		local x = waypoint(i)
		local d = math.abs(x - ball.x)
		if d < bestD then
			best, bestD = i, d
		end
	end
	local gx, gy = waypoint(best)
	S.twist = { x = gx, y = gy, spawnT = os.clock(), revealed = false, moved = false, model = nil, heading = 0, claimed = false }
	ctx.extras.tut = { x = gx, y = gy, warm = true, heading = 0 }
	prompt("Footprints")
end

local function stepTwist(ball: any, dt: number, now: number)
	local g = S.twist
	if not g then
		return
	end
	-- Fallback: not caught in 15 s -> waypoint 2, just above the flippers.
	if not g.moved and now - g.spawnT >= O.TutorialGhostRescueTime then
		g.moved = true
		g.x, g.y = waypoint(O.TutorialGhostRescueWaypoint)
	end
	-- Drift toward the ball's x along the row (never flees).
	if ball then
		local dx = ball.x - g.x
		local step = math.clamp(dx, -O.TutorialGhostDrift * dt, O.TutorialGhostDrift * dt)
		g.x = math.clamp(g.x + step, -60, 60)
		if math.abs(dx) > 0.5 then
			g.heading = if dx > 0 then 0 else math.pi
		end
	end
	ctx.extras.tut = { x = g.x, y = g.y, warm = true, heading = g.heading }
	local r = ctx.radius()
	local d = if ball then math.sqrt((ball.x - g.x) ^ 2 + (ball.y - g.y) ^ 2) else math.huge
	if not g.revealed and d - r <= O.TutorialGhostReveal then
		g.revealed = true
		ctx.fire("RevealAnticipation", { id = 0 })
		ctx.fire("GhostReveal", {
			id = 0,
			species = "Raptor",
			tier = 3,
			by = ctx.player.UserId,
			x = g.x,
			y = g.y,
			witness = "full",
			private = true,
		})
		local m = ctx.models("GhostRaptor")
		if typeof(m) == "Instance" and m:IsA("Model") then
			ctx.prep(m)
			local look = ctx.Theme and ctx.Theme.TiersByIndex and ctx.Theme.TiersByIndex[3]
			local apply = ctx.modelFn("ApplyGhostLook")
			if look and apply then
				pcall(apply, m, look)
			end
		else
			m = ctx.fallbackModel("TutorialGhost", Vector3.new(10, 9, 14), Color3.fromRGB(190, 220, 255), 0.4)
		end
		m.Parent = folder
		g.model = m
	end
	if g.model then
		g.model:PivotTo(ctx.dinoCFrame(g.x, g.y, 1 + math.sin(now * 8.8) * 0.6, g.heading))
	end
	if g.revealed and not g.claimed and ball and d <= r + O.TutorialGhostBody then
		g.claimed = true
		S.lastTwist = { x = g.x, y = g.y, moved = g.moved, heading = g.heading }
		ctx.play("TutorialCatch", g.x, g.y, ball.x, ball.y, ctx.serverNow())
		clearModel(g.model)
		ctx.extras.tut = nil
		S.twist = nil
		S.catchT = now
		promptDone("Footprints")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Beat 4: the private GROW flask
---------------------------------------------------------------------------------------------------------------------
local function flaskSpot(ball: any): (number, number)
	local vx, vy = ball.vx or 0, ball.vy or 0
	local m = math.sqrt(vx * vx + vy * vy)
	local nx, ny = if m > 1 then vx / m else 0, if m > 1 then vy / m else 1
	local x = math.clamp(ball.x + nx * O.GrowAhead, -50, 50)
	local y = math.clamp(ball.y + ny * O.GrowAhead, 90, 230)
	local L = ctx.Layout
	if not (L and L.distanceToSolid and L.Default) then
		return x, y
	end
	local function clear(px: number, py: number): boolean
		local ok, d = pcall(L.distanceToSolid, L.Default, px, py)
		return ok and type(d) == "number" and d >= 14
	end
	if clear(x, y) then
		return x, y
	end
	for ring = 1, 6 do
		for k = 0, 11 do
			local a = k * math.pi / 6
			local px = math.clamp(x + math.cos(a) * ring * 6, -50, 50)
			local py = math.clamp(y + math.sin(a) * ring * 6, 90, 230)
			if clear(px, py) then
				return px, py
			end
		end
	end
	return 0, 160
end

local function spawnFlask(ball: any)
	if S.flask then
		clearModel(S.flask.model)
	end
	local x, y = flaskSpot(ball)
	local m = ctx.models("Flask", "Grow")
	if not (typeof(m) == "Instance" and m:IsA("Model")) then
		m = ctx.fallbackModel("TutorialFlask", Vector3.new(3, 4, 3), Color3.fromRGB(255, 90, 90), 0.2)
	end
	ctx.prep(m)
	m.Parent = folder
	S.flask = { x = x, y = y, spawnT = os.clock(), model = m, claimed = false }
	ctx.tableCall("SetAttractor", x, y, O.GrowMagnetRange, O.GrowMagnetAccel)
	prompt("Potion")
end

local function stepFlask(ball: any, now: number)
	local f = S.flask
	if not f then
		return
	end
	f.model:PivotTo(ctx.dinoCFrame(f.x, f.y, math.sin(now * 2) * 0.6, now * math.rad(45)))
	if not f.claimed and ball then
		local d = math.sqrt((ball.x - f.x) ^ 2 + (ball.y - f.y) ^ 2)
		if d <= ctx.radius() + Config.Potion.TouchRadius then
			f.claimed = true
			ctx.play("TutorialGrow", ball.x, ball.y, ctx.serverNow())
			ctx.tableCall("ClearAttractor")
			clearModel(f.model)
			S.flask = nil
			S.growT = now
			promptDone("Potion")
			prompt("Giant")
			return
		end
	end
	if now - f.spawnT >= O.GrowRespawn and ball then
		spawnFlask(ball)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Beat 5: the Rex Echo
---------------------------------------------------------------------------------------------------------------------
local function spawnEcho(ball: any)
	local best: Vector2? = nil
	local bestScore = -math.huge
	for _, w in allWaypoints() do
		local d = math.sqrt((w.X - ball.x) ^ 2 + (w.Y - ball.y) ^ 2)
		if d >= O.EchoMinDist then
			local score = (if w.Y >= 160 then 1000 else 0) - d -- upper half preferred, then the nearest qualifying
			if score > bestScore then
				best, bestScore = w, score
			end
		end
	end
	local p = best or Vector2.new(0, 220)
	local m = ctx.models("GhostRex")
	if typeof(m) == "Instance" and m:IsA("Model") then
		ctx.prep(m)
		local look = ctx.Theme and ctx.Theme.RexEcho
		local apply = ctx.modelFn("ApplyGhostLook")
		if look and apply then
			pcall(apply, m, look)
		end
		local flicker = ctx.modelFn("FlickerOutline")
		if flicker then
			pcall(flicker, m)
		end
	else
		m = ctx.fallbackModel("RexEcho", Vector3.new(16, 16, 22), Color3.fromRGB(120, 255, 190), 0.55)
	end
	m.Parent = folder
	S.echo = { x = p.X, y = p.Y, spawnT = os.clock(), model = m, heading = 0, claimed = false, bonkT = 0 }
	ctx.extras.echo = { x = p.X, y = p.Y, warm = true, heading = 0 }
	ctx.fire("RexEchoAppear", { x = p.X, y = p.Y })
end

local function stepEcho(ball: any, dt: number, now: number)
	local e = S.echo
	if not e then
		return
	end
	if e.claimed then
		-- the bonk: jaw, stars, fade out
		local t = now - e.bonkT
		local setStars = ctx.modelFn("SetRexStars")
		if setStars then
			pcall(setStars, e.model, if t < 1.2 then t else nil)
		end
		local setJaw = ctx.modelFn("SetJaw")
		if setJaw then
			pcall(setJaw, e.model, math.max(0, 1 - t * 2))
		end
		ctx.setLocalTransparency(e.model, math.clamp((t - 0.6) / 0.6, 0, 1))
		if t >= 1.3 then
			clearModel(e.model)
			S.echo = nil
			S.done = true
		end
		return
	end
	local age = now - e.spawnT
	ctx.setLocalTransparency(e.model, math.clamp(1 - age / 0.4, 0, 1))
	-- Fallback: GIANT is gone (the server's pause ran out) -> the Echo can't be bonked; it fades away quietly and the
	-- server's Echo fallback (Onboarding.EchoFallbackAfter) lets game 1 end normally.
	if ctx.player:GetAttribute("Size") ~= "Giant" then
		if S.notGiantSince == 0 then
			S.notGiantSince = now
		elseif now - S.notGiantSince >= 4 then
			clearModel(e.model)
			S.echo = nil
			ctx.extras.echo = nil
			rumble(0)
			promptDone("Giant")
			S.done = true
			return
		end
	else
		S.notGiantSince = 0
	end
	if ball then
		local endsAt = ctx.player:GetAttribute("SizeEndsAt")
		local left = if type(endsAt) == "number" and endsAt > 0 then endsAt - ctx.serverNow() else math.huge
		local speed = if left < O.EchoRescueGrowLeft then O.EchoHomingSpeed else O.EchoSpeed
		local dx, dy = ball.x - e.x, ball.y - e.y
		local d = math.sqrt(dx * dx + dy * dy)
		if d > 1e-3 then
			e.heading = math.atan2(dy, dx)
			local step = math.min(d, speed * dt)
			e.x = math.clamp(e.x + dx / d * step, -80, 80)
			e.y = math.clamp(e.y + dy / d * step, 20, 300)
		end
		local setJaw = ctx.modelFn("SetJaw")
		if setJaw then
			pcall(setJaw, e.model, 0.4 + 0.4 * math.sin(now * 6))
		end
		-- rumble by closeness
		if now - S.lastRumbleAt >= 0.1 then
			S.lastRumbleAt = now
			rumble(math.clamp(1 - (d - ctx.radius()) / Config.Rex.RumbleRising, 0.15, 1))
		end
		if d <= Config.Ball.GiantRadius + O.EchoBonkBody and ctx.player:GetAttribute("Size") == "Giant" then
			e.claimed = true
			e.bonkT = now
			ctx.play("EchoBonk", e.x, e.y, ball.x, ball.y, ctx.serverNow())
			ctx.fire("RexEchoBonk", { x = e.x, y = e.y })
			ctx.extras.echo = nil
			promptDone("Giant")
			rumble(0)
		end
	end
	e.model:PivotTo(ctx.dinoCFrame(e.x, e.y, 0, e.heading))
	if not e.claimed then
		ctx.extras.echo = { x = e.x, y = e.y, warm = true, heading = e.heading }
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The director
---------------------------------------------------------------------------------------------------------------------
local function nearFlipper(ball: any): boolean
	for _, side in { -1, 1 } do
		local px, py = 31 * side, 46
		local tx, ty = 8 * side, 34
		-- distance to the resting flipper segment
		local ax, ay = tx - px, ty - py
		local len2 = ax * ax + ay * ay
		local u = math.clamp(((ball.x - px) * ax + (ball.y - py) * ay) / len2, 0, 1)
		local cx, cy = px + ax * u, py + ay * u
		if math.sqrt((ball.x - cx) ^ 2 + (ball.y - cy) ^ 2) <= O.FlipPromptDist then
			return true
		end
	end
	return false
end

function Tutorial.Step(dt: number)
	if not S.active or S.done then
		return
	end
	if not ctx.isGame1() then
		stopAll()
		return
	end
	local now = os.clock()
	local ball = ctx.liveBall()
	if S.slowUntil > 0 and now >= S.slowUntil then
		S.slowUntil = 0
		ctx.tableCall("SetTimeScale", 1)
	end
	-- Beat 2: the first flip.
	if S.launched and not S.flipPrompted and ball and ball.y < O.FlipPromptY and (ball.vy or 0) <= 0 and nearFlipper(ball) then
		S.flipPrompted = true
		prompt("Flip")
		if S.firstFlipT == 0 then
			S.slowUntil = now + O.FirstFlipSlowMax
			ctx.tableCall("SetTimeScale", O.FirstFlipSlowScale, O.FirstFlipSlowMax)
		end
	end
	-- Beat 3: the twist.
	if S.launched and S.twist == nil and S.catchT == 0 and ball then
		local due = (S.firstFlipT > 0 and now >= S.firstFlipT + O.TwistAfterFlip) or now >= S.launchT + O.TwistFallbackTime
		if due then
			spawnTwist(ball)
		end
	end
	stepTwist(ball, dt, now)
	-- Beat 4: GROW.
	if S.catchT > 0 and S.growT == 0 and S.flask == nil and ball and now >= S.catchT + O.GrowAfterCatch then
		spawnFlask(ball)
	end
	stepFlask(ball, now)
	-- Beat 5: the Echo (rumble ramp first).
	if S.growT > 0 and S.echo == nil then
		local t = now - S.growT
		if t >= O.EchoAfterGrow and t < O.EchoAfterGrow + O.EchoRumbleRamp then
			if now - S.lastRumbleAt >= 0.1 then
				S.lastRumbleAt = now
				rumble(math.clamp((t - O.EchoAfterGrow) / O.EchoRumbleRamp, 0.05, 1) * 0.8)
			end
		elseif t >= O.EchoAfterGrow + O.EchoRumbleRamp and ball then
			spawnEcho(ball)
		end
	end
	stepEcho(ball, dt, now)
end

function Tutorial.Start(c: any)
	ctx = c
	Config = c.Config
	O = c.Config.Onboarding
	folder = c.fxFolder("Ghosts")
	c.on("GameStart", function(p)
		reset()
		S.active = p.game1 == true or c.isGame1()
	end)
	c.on("BallReady", function(p)
		if S.active and (p.ballNumber == 1 or p.ballNumber == nil) and not S.launched then
			prompt("Launch")
		end
	end)
	c.on("Launch", function()
		if S.active and not S.launched then
			S.launched = true
			S.launchT = os.clock()
			promptDone("Launch")
		end
	end)
	c.on("FlipHit", function()
		if S.active and S.firstFlipT == 0 and S.launched then
			S.firstFlipT = os.clock()
			if S.flipPrompted then
				promptDone("Flip")
			end
			if S.slowUntil > 0 then
				S.slowUntil = 0
				c.tableCall("SetTimeScale", 1)
			end
		end
	end)
	-- Beats never wait for an ack (QA-15): each claim advances at once; only a refusal (ok = false) re-arms a beat.
	-- The server answers "Done" (already done, or out of order) with no ack at all.
	c.on("TutorialAck", function(p)
		if not S.active then
			return
		end
		if p.ok then
			if p.step == "Echo" and S.echo == nil then
				S.done = true
			end
			return
		end
		-- The server refused a beat (lag, a far position): re-arm that beat instead of moving on to a step the
		-- server would refuse too. Every beat keeps its fallback timer.
		if p.step == "Catch" and S.growT == 0 then
			-- F09: the re-armed Raptor prompts again (and a GROW prompt from the optimistic next beat goes away).
			if S.promptShown.Potion then
				promptDone("Potion")
			end
			S.promptShown.Footprints = nil
			S.promptShown.Potion = nil
			prompt("Footprints")
			if S.flask then
				clearModel(S.flask.model)
				c.tableCall("ClearAttractor")
				S.flask = nil
			end
			local lt = S.lastTwist or {}
			local gx, gy = lt.x, lt.y
			if type(gx) ~= "number" or type(gy) ~= "number" then
				gx, gy = waypoint(O.TutorialGhostRescueWaypoint)
			end
			S.catchT = 0
			S.twist = {
				x = gx,
				y = gy,
				spawnT = os.clock(),
				revealed = false,
				moved = lt.moved == true,
				model = nil,
				heading = lt.heading or 0,
				claimed = false,
			}
			c.extras.tut = { x = gx, y = gy, warm = true, heading = lt.heading or 0 }
		elseif p.step == "Grow" and S.catchT > 0 then
			-- F09: drop the stale "GIANT! Now BONK..." and let the re-armed flask prompt "Potion" again.
			promptDone("Giant")
			S.promptShown.Potion = nil
			S.promptShown.Giant = nil
			-- back to beat 4: the director spawns a fresh flask
			if S.echo then
				clearModel(S.echo.model)
				S.echo = nil
				c.extras.echo = nil
			end
			if c.rumbleOwner == "Tutorial" then
				rumble(0)
			end
			S.growT = 0
			S.done = false
		elseif p.step == "Echo" and S.growT > 0 then
			local e = S.echo
			if e and e.claimed then
				e.claimed = false
				c.setLocalTransparency(e.model, 0)
			elseif not e then
				S.done = false -- the director re-spawns the Echo at once
			end
		end
	end)
	c.on("GameOver", function()
		stopAll()
	end)
end

return Tutorial
