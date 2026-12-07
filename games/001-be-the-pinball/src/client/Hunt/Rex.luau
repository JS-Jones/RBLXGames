--!strict
-- Hunt/Rex: the shared Ghost Rex on this client (GDD 10.6; design/contract.md 4.4). The rumble
-- (c = 1 - dist / GameState.RumbleRange, <= 10 Hz), the model while Revealed or RexVisible, the jaw and bonk stars,
-- and the own GIANT ball's bonk claim. Game-1 clients never get a Rex entity from the server.
local Rex = {}

local ctx: any = nil
local Config: any = nil
local F: any = nil

local model: Model? = nil
local folder: Folder? = nil
local lastRumbleAt = 0
local lastC = 0
local jawUntil = 0
local jawStart = 0
local starsAt = -100
local bonkClaimAt = -10
local shownId = 0
local fadeIn = 0
local BONK_RANGE = 24
local JAW_TIME = 0.7

local function getModel(): Model
	local m = model
	if m then
		return m
	end
	local built = ctx.models("GhostRex")
	if typeof(built) == "Instance" and built:IsA("Model") then
		ctx.prep(built)
		local look = ctx.Theme and ctx.Theme.Rex
		local apply = ctx.modelFn("ApplyGhostLook")
		if look and apply then
			pcall(apply, built, look)
		end
		model = built
		return built
	end
	local fb = ctx.fallbackModel("GhostRex", Vector3.new(16, 16, 22), Color3.fromRGB(120, 255, 190), 0.45)
	model = fb
	return fb
end

local function rexEntity(): any
	for _, e in ctx.entities do
		if ctx.has(e, F.Rex) then
			return e
		end
	end
	return nil
end

local function openJaw()
	jawStart = os.clock()
	jawUntil = jawStart + JAW_TIME
end

function Rex.Step(_dt: number)
	local now = os.clock()
	local e = rexEntity()
	local ball = ctx.ball()
	-- Rumble (unless the tutorial drives it).
	if ctx.rumbleOwner == "" and now - lastRumbleAt >= 0.1 then
		lastRumbleAt = now
		local c = 0
		if e and ball and ball.inGame ~= false then
			local range = ctx.gameState("RumbleRange")
			range = if type(range) == "number" and range > 0 then range else Config.Rex.RumbleCalm
			local d = math.sqrt((e.x - ball.x) ^ 2 + (e.y - ball.y) ^ 2) - ctx.radius()
			c = math.clamp(1 - d / range, 0, 1)
		end
		if c > 0 or lastC > 0 then
			ctx.tableCall("SetRumble", c)
			ctx.fire("RexRumble", { c = c })
		end
		lastC = c
	end
	-- Model.
	local visible = e ~= nil and (ctx.has(e, F.Revealed) or ctx.has(e, F.RexVisible))
	local lantern = e ~= nil and ctx.serverNow() < ctx.lanternUntil
	if visible or lantern then
		local m = getModel()
		if shownId ~= e.id then
			shownId = e.id
			fadeIn = now
		end
		m.Parent = folder
		m:PivotTo(ctx.dinoCFrame(e.x, e.y, 0, e.heading))
		ctx.setLocalTransparency(m, math.clamp(1 - (now - fadeIn) / 0.4, 0, 1))
		local open = 0
		if now < jawUntil then
			local u = (now - jawStart) / JAW_TIME
			open = math.sin(u * math.pi)
		end
		local setJaw = ctx.modelFn("SetJaw")
		if setJaw then
			pcall(setJaw, m, open)
		end
		local setArms = ctx.modelFn("SetRexArms")
		if setArms and ctx.has(e, F.RexVisible) then
			pcall(setArms, m, math.sin(now * 8))
		end
		local setStars = ctx.modelFn("SetRexStars")
		if setStars then
			pcall(setStars, m, if now - starsAt < 1.2 then now - starsAt else nil)
		end
	elseif model then
		if now - starsAt < 1.2 then
			local setStars = ctx.modelFn("SetRexStars")
			if setStars then
				pcall(setStars, model, now - starsAt)
			end
		else
			model.Parent = nil
			shownId = 0
		end
	end
	-- The GIANT bonk claim (the server also checks the tracks).
	if e and ball and ctx.player:GetAttribute("Size") == "Giant" and not ctx.isGame1() then
		local lb = ctx.liveBall()
		if lb then
			local d = math.sqrt((e.nx - lb.x) ^ 2 + (e.ny - lb.y) ^ 2)
			if d <= BONK_RANGE and now - bonkClaimAt > 1 then
				bonkClaimAt = now
				ctx.play("RexBonk", lb.x, lb.y, ctx.serverNow())
			end
		end
	end
end

function Rex.Start(c: any)
	ctx = c
	Config = c.Config
	F = c.Flag
	folder = c.fxFolder("Ghosts")
	c.on("Gulp", openJaw)
	c.on("RexReveal", openJaw)
	c.on("RexLunge", openJaw)
	c.on("GulpSpit", openJaw)
	c.on("RexBonk", function()
		openJaw()
		starsAt = os.clock()
	end)
	c.on("GameOver", function()
		if lastC > 0 then
			lastC = 0
			c.tableCall("SetRumble", 0)
		end
	end)
end

return Rex
