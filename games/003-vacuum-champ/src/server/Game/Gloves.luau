--!strict
--[[
	Game/Gloves: Spring Glove cranks, armed strike zones, knockdowns and the team win (GDD 9).
	Den.Gloves.Glove<i> (Model): Zone (Part), a descendant Part named CrankPoint, attribute Gate ("" | "Small" | "Tiny").
	Attributes written on each glove model: State ("idle" | "armed" | "dented"), Progress (0..1).

	Gloves.load()   Gloves.reset()   Gloves.step(dt)
	Gloves.nearCrank(a): number?          the glove id whose crank is within reach and fits a's size
	Gloves.crankable(id): boolean         Gloves.state(id): string   Gloves.progress(id): number
	Gloves.inArmedZone(p): boolean        (patrol avoids armed zones)
	Gloves.knockdowns(): number   Gloves.knockdown(id)   Gloves.zoneCenter(id): Vector3?
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local G = Config.Gloves

local Gloves = {}

type Glove = {
	id: number,
	model: Instance,
	zone: BasePart?,
	crank: BasePart?,
	gate: string,
	state: string,
	progress: number,
	lastCrank: number,
	contrib: { [number]: number },
}

local gloves: { [number]: Glove } = {}
local knocks = 0

local function publish(g: Glove)
	Ctx.attr(g.model, "State", g.state)
	Ctx.attr(g.model, "Progress", math.floor(g.progress * 100 + 0.5) / 100)
end

function Gloves.load()
	table.clear(gloves)
	local folder = Ctx.anchor("Gloves")
	if not folder then
		return
	end
	for _, id in G.Active do
		local m = folder:FindFirstChild("Glove" .. id)
		if m then
			local zone = m:FindFirstChild("Zone", true)
			local crank = m:FindFirstChild("CrankPoint", true)
			local gate = m:GetAttribute("Gate")
			gloves[id] = {
				id = id,
				model = m,
				zone = if zone and zone:IsA("BasePart") then zone else nil,
				crank = if crank and crank:IsA("BasePart") then crank else nil,
				gate = if type(gate) == "string" then gate else "",
				state = "idle",
				progress = 0,
				lastCrank = 0,
				contrib = {},
			}
		end
	end
end

function Gloves.reset()
	knocks = 0
	workspace:SetAttribute("Knockdowns", 0)
	workspace:SetAttribute("KnockdownsToWin", Config.KnockdownsToWin)
	for _, g in gloves do
		g.state = "idle"
		g.progress = 0
		g.lastCrank = 0
		g.contrib = {}
		publish(g)
	end
end

function Gloves.state(id: number): string
	local g = gloves[id]
	return if g then g.state else "none"
end

function Gloves.progress(id: number): number
	local g = gloves[id]
	return if g then g.progress else 0
end

function Gloves.crankable(id: number): boolean
	local g = gloves[id]
	return g ~= nil and g.state == "idle"
end

function Gloves.knockdowns(): number
	return knocks
end

function Gloves.zoneCenter(id: number): Vector3?
	local g = gloves[id]
	return if g and g.zone then g.zone.Position else nil
end

function Gloves.crankPos(id: number): Vector3?
	local g = gloves[id]
	return if g and g.crank then g.crank.Position else nil
end

function Gloves.nearCrank(a: any): number?
	local p = Ctx.S.Actors.pos(a)
	if not p then
		return nil
	end
	for id, g in gloves do
		local c = g.crank
		if c and Rules.flat(c.Position - p).Magnitude <= G.CrankReach and Rules.fits(a.size, g.gate) then
			return id
		end
	end
	return nil
end

local function inZone(g: Glove, p: Vector3): boolean
	local z = g.zone
	if not z then
		return false
	end
	local rel = z.CFrame:PointToObjectSpace(p)
	local half = G.ZoneSize / 2
	return math.abs(rel.X) <= half and math.abs(rel.Z) <= half
end

function Gloves.inArmedZone(p: Vector3): boolean
	for _, g in gloves do
		if g.state == "armed" and inZone(g, p) then
			return true
		end
	end
	return false
end

local function arm(g: Glove)
	g.state = "armed"
	g.progress = 1
	publish(g)
	Kit.Announce.all("GloveArmed", { glove = g.id }, { cooldown = 1 })
	Ctx.emitAll("armed", { glove = g.id })
	for uid, amt in g.contrib do
		local h = Kit.Handles.get(uid)
		if h and amt >= G.ArmedShare then
			Ctx.S.Scoring.add(h, "GloveArmed", Config.Score.Armed)
		end
	end
end

function Gloves.knockdown(id: number)
	local g = gloves[id]
	if g then
		g.state = "dented"
		publish(g)
	end
	local lurer = Ctx.S.Nozzle.target()
	Ctx.S.Nozzle.knockDown()
	knocks += 1
	workspace:SetAttribute("Knockdowns", knocks)
	for _, h in Kit.Rounds.entered() do
		Ctx.S.Scoring.add(h, "Knockdown", Config.Score.Knockdown)
	end
	if lurer and lurer.h.present then
		Ctx.S.Scoring.add(lurer.h, "Lured", Config.Score.Lured)
	end
	Ctx.S.Bin.openAll("knockdown", nil)
	Kit.Announce.all("Knockdown", { n = knocks }, { cooldown = 1 })
	Ctx.emitAll("knockdown", { n = knocks, glove = id, lurer = if lurer then lurer.h.name else nil })
	if knocks >= Config.KnockdownsToWin then
		Ctx.S.Scoring.teamWin()
		Kit.Rounds.endNow("teamWin")
	end
end

function Gloves.step(dt: number)
	local now = Ctx.now()
	local scaling = Ctx.S.Bells.scaling()
	-- cranking
	local crankers: { [number]: { any } } = {}
	for _, a in Ctx.S.Actors.all() do
		if a.holding and a.ctx == "crank" and Ctx.S.Actors.isFree(a) and not Ctx.S.Ragdoll.isDown(a) then
			local id = Gloves.nearCrank(a)
			if id and gloves[id].state == "idle" then
				local list = crankers[id] or {}
				if #list < G.MaxCrankers then
					table.insert(list, a)
				end
				crankers[id] = list
			end
		end
	end
	for id, g in gloves do
		if g.state == "idle" then
			local list = crankers[id]
			if list and #list > 0 then
				local rate = (1 / scaling.crank) * (if #list >= 2 then 1 + G.CoopBonus else 1)
				local add = rate * dt
				g.progress = math.min(1, g.progress + add)
				g.lastCrank = now
				for _, a in list do
					g.contrib[a.h.id] = (g.contrib[a.h.id] or 0) + add / #list
					Ctx.S.Scoring.tip(a.h, "FirstCrank")
				end
				if g.progress >= 1 then
					arm(g)
				end
			elseif g.progress > 0 and now - g.lastCrank > G.DecayAfter then
				g.progress = math.max(0, g.progress - G.Decay * dt)
			end
			publish(g)
		elseif g.state == "armed" then
			local s = Ctx.S.Nozzle.state()
			if s ~= "BELL" and s ~= "KNOCKED_DOWN" and s ~= "FLEX" and inZone(g, Ctx.S.Nozzle.cf().Position) then
				Gloves.knockdown(id)
				if not Kit.Rounds.isPlaying() then
					return
				end
			end
		end
	end
end

function Gloves.list(): { number }
	local out = {}
	for id in gloves do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

return Gloves
