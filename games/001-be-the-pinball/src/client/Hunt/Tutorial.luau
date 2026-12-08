--!strict
--[[
	Hunt/Tutorial (rev 4, gdd 26.11): one-time contextual prompts on the account's first round only (Player attribute
	Game1 = true, or GameStart.game1). No private ghost, flask or Rex Echo any more; nothing waits on the server.
	  Launch     at the first BallReady                          -> done on Launch (or Onboarding.PromptTime)
	  Flip       the first time the ball comes down near a flipper -> done on the first FlipHit (or PromptTime)
	  Footprints the first FootprintsNear                         -> done on the first GhostCatch (or PromptTime)
	  Giant      the first own PotionGrow / PotionMegaGrow        -> done on RexBonk by us (or PromptTime)
	Bus events fired: TutorialPrompt {id}, TutorialPromptDone {id}.
]]
local Tutorial = {}

local ctx: any = nil
local O: any = nil

local S = {
	active = false,
	launched = false,
	shown = {} :: { [string]: number }, -- id -> os.clock() when shown
	done = {} :: { [string]: boolean },
}

local function prompt(id: string)
	if not S.active or S.shown[id] or S.done[id] then
		return
	end
	S.shown[id] = os.clock()
	ctx.fire("TutorialPrompt", { id = id })
end

local function finish(id: string)
	if S.done[id] then
		return
	end
	S.done[id] = true
	if S.shown[id] then
		ctx.fire("TutorialPromptDone", { id = id })
	end
end

local function nearFlipper(ball: any): boolean
	for _, side in { -1, 1 } do
		local px, py = 31 * side, 46
		local tx, ty = 8 * side, 34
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

function Tutorial.Step(_dt: number)
	if not S.active then
		return
	end
	local now = os.clock()
	-- every prompt leaves after its beat or PromptTime
	for id, at in S.shown do
		if not S.done[id] and now - at >= (O.PromptTime or 6) then
			finish(id)
		end
	end
	if S.launched and not S.shown.Flip then
		local ball = ctx.liveBall()
		if ball and ball.y < O.FlipPromptY and (ball.vy or 0) <= 0 and nearFlipper(ball) then
			prompt("Flip")
		end
	end
end

function Tutorial.Start(c: any)
	ctx = c
	O = c.Config.Onboarding
	c.on("GameStart", function(p)
		S.active = p.game1 == true or c.isGame1()
		S.launched = false
	end)
	c.on("BallReady", function(p)
		if S.active and (p.ballNumber == 1 or p.ballNumber == nil) then
			prompt("Launch")
		end
	end)
	c.on("Launch", function()
		S.launched = true
		finish("Launch")
	end)
	c.on("FlipHit", function()
		finish("Flip")
	end)
	c.on("FootprintsNear", function()
		prompt("Footprints")
	end)
	c.on("GhostCatch", function()
		finish("Footprints")
	end)
	local function grew(p: any)
		if type(p) == "table" and p.player == c.player.UserId then
			prompt("Giant")
		end
	end
	c.on("PotionGrow", grew)
	c.on("PotionMegaGrow", grew)
	c.on("RexBonk", function(p)
		if type(p) == "table" and p.player == c.player.UserId then
			finish("Giant")
		end
	end)
	c.on("GameOver", function()
		-- the first round's prompts never come back
		for id in S.shown do
			finish(id)
		end
		S.active = false
	end)
end

return Tutorial
