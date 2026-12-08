--!strict
-- Hunt/Prints: the footprint trails (GDD 10.3; design/contract.md 4.4). Every entity leaves the same prints: the last
-- 6, one every 0.5 s, each fading over 3 s. Within 60 of the own ball's surface they're tinted plain or warm (warm =
-- Rare+ or the Rex), with Bus "FootprintsNear" once per entity. Pooled (at most 120 parts' worth of prints).
local Prints = {}

local ctx: any = nil
local Config: any = nil
local F: any = nil

type Print = { model: Model, x: number, y: number, born: number, warm: boolean, tier: number, key: string, parts: { BasePart } }
type Trail = { lastAt: number, lastX: number, lastY: number, side: number, prints: { Print } }

local trails: { [string]: Trail } = {}
local pool: { Print } = {}
local live = 0
local MAX_PRINTS = 30 -- 4 parts each = 120 parts
local near: { [string]: boolean } = {}
local folder: Folder? = nil

local function colors(): (Color3, Color3, number, number)
	local fp = ctx.Theme and ctx.Theme.Footprint
	local plain = (fp and fp.Plain) or Color3.fromRGB(175, 205, 185)
	local warm = (fp and fp.Warm) or Color3.fromRGB(255, 222, 140)
	local far = (fp and fp.FarTransparency) or 0.65
	local mid = (fp and fp.MidTransparency) or 0.25
	return plain, warm, far, mid
end

local function newPrint(): Print
	local m = ctx.models("Footprint")
	if not (typeof(m) == "Instance" and m:IsA("Model")) then
		local plain = colors()
		m = ctx.fallbackModel("Footprint", Vector3.new(3, 0.12, 4), plain, 0.5)
		local body = (m :: Model).PrimaryPart
		if body then
			body.Material = Enum.Material.Neon
			body.CFrame = CFrame.new(0, 0.06, 0)
		end
	end
	local model = m :: Model
	ctx.prep(model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
			table.insert(parts, d)
		end
	end
	return { model = model, x = 0, y = 0, born = 0, warm = false, tier = 0, key = "", parts = parts }
end

local function acquire(): Print?
	if live >= MAX_PRINTS then
		-- recycle the oldest print anywhere
		local oldest: Print? = nil
		local oldestTrail: Trail? = nil
		for _, tr in trails do
			local p = tr.prints[1]
			if p and (oldest == nil or p.born < oldest.born) then
				oldest, oldestTrail = p, tr
			end
		end
		if oldest and oldestTrail then
			table.remove(oldestTrail.prints, 1)
			return oldest
		end
		return nil
	end
	live += 1
	return table.remove(pool) or newPrint()
end

local function releasePrint(p: Print)
	p.model.Parent = nil
	live -= 1
	table.insert(pool, p)
end

local function stamp(key: string, tr: Trail, x: number, y: number, heading: number, tier: number, now: number)
	local p = acquire()
	if not p then
		return
	end
	tr.side = -tr.side
	local off = 1.2 * tr.side
	local px, py = x + math.cos(heading + math.pi / 2) * off, y + math.sin(heading + math.pi / 2) * off
	p.x, p.y, p.born, p.tier, p.warm, p.key = px, py, now, tier, tier >= 3, key
	p.model:PivotTo(ctx.dinoCFrame(px, py, 0.06, heading))
	p.model.Parent = folder
	table.insert(tr.prints, p)
	while #tr.prints > Config.Ghost.PrintCount do
		releasePrint(table.remove(tr.prints, 1) :: Print)
	end
end

local function track(key: string, x: number, y: number, heading: number, tier: number, now: number)
	local tr = trails[key]
	if not tr then
		tr = { lastAt = -100, lastX = x, lastY = y, side = 1, prints = {} }
		trails[key] = tr
	end
	local t = tr :: Trail
	local moved = (x - t.lastX) ^ 2 + (y - t.lastY) ^ 2
	if now - t.lastAt >= Config.Ghost.PrintInterval and moved > 1 then
		t.lastAt = now
		t.lastX, t.lastY = x, y
		stamp(key, t, x, y, heading, tier, now)
	end
end

function Prints.Step(_dt: number)
	local now = os.clock()
	local active: { [string]: boolean } = {}
	for id, e in ctx.entities do
		-- rev 4: the Rex is always visible and leaves no prints
		if ctx.has(e, F.Rex) then
			continue
		end
		local key = tostring(id)
		active[key] = true
		-- rev 4 (gdd 26.7): the server sends the tier for Rare+ at any range, and for the rest inside the tint range
		track(key, e.x, e.y, e.heading, if type(e.tier) == "number" then e.tier else 0, now)
	end
	for key, x in ctx.extras do
		active[key] = true
		track(key, x.x, x.y, x.heading, 0, now)
	end
	-- Colour and fade every print by the own ball's distance.
	local plain, _warmC, farT, midT = colors()
	local tiers = ctx.Theme and ctx.Theme.TiersByIndex
	local ball = ctx.ball()
	local r = ctx.radius()
	local fade = Config.Ghost.PrintFade
	for key, tr in trails do
		local nearNow = false
		for i = #tr.prints, 1, -1 do
			local p = tr.prints[i]
			local age = now - p.born
			if age >= fade then
				table.remove(tr.prints, i)
				releasePrint(p)
				continue
			end
			local d = if ball then math.sqrt((p.x - ball.x) ^ 2 + (p.y - ball.y) ^ 2) - r else math.huge
			local inTint = d <= Config.Ghost.TintRange
			if inTint then
				nearNow = true
			end
			local base = if inTint or p.tier >= 3 then midT else farT
			local look = if p.tier > 0 and tiers then tiers[p.tier] else nil
			local color = if look then look.HighlightOutline else plain
			local tr2 = base + (1 - base) * (age / fade)
			for _, part in p.parts do
				part.Color = color
				part.Transparency = tr2
			end
		end
		if nearNow and not near[key] and ball then
			near[key] = true
			local id = tonumber(key)
			local warm = false
			local last = tr.prints[#tr.prints]
			local px, py = tr.lastX, tr.lastY
			if last then
				warm = last.warm
				px, py = last.x, last.y
			end
			-- x, y: the newest print (table coordinates), for the 3D whisper.
			ctx.fire("FootprintsNear", { id = id or key, warm = warm, tier = if last then last.tier else 0, x = px, y = py })
		end
		if not active[key] and #tr.prints == 0 then
			trails[key] = nil
			near[key] = nil
		end
	end
end

function Prints.Start(c: any)
	ctx = c
	Config = c.Config
	F = c.Flag
	folder = c.fxFolder("Prints")
	c.on("GameStart", function()
		table.clear(near)
	end)
end

return Prints
