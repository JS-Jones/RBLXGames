--!strict
--[[
	Table/Companions: the squad companions orbiting every orb (design/contract.md 7.1; style.md). Owner: WP-Table.
	Built from the player's `Companions` (comma-separated entry ids "Species_Tier", <= 3) and `CompanionStars`
	(matching 0..3) attributes: Models.CompanionRaptor / CompanionTrike (0.25 scale built in), Models.ApplyGhostLook with
	Theme.Tiers[tier] (isCompanion = true), Models.SetMastery(stars). They orbit at radius + Ball.CompanionOrbitExtra,
	one turn every Ball.CompanionOrbitPeriod, evenly spaced, facing along the orbit, and spin (a fast 0.6 s twirl plus a
	hop) on CompanionSparkle / CompanionChirp / SquadMatch for their player. No Highlights (budget rule).
	Table/Orbs drives them; nothing happens at require time.

	Companions.init()
	Companions.update(key, player, centre: Vector3, radius, dt, visible)   -- key = the orb visual (one set per orb)
	Companions.remove(key)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Models = require(Shared:WaitForChild("Models"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local Companions = {}

local B = Config.Ball
local SPIN_TIME = 0.6

type Set = {
	sig: string,
	models: { Model },
	spinAt: number,
	visible: boolean,
}

local sets: { [any]: Set } = {}
local spinFor: { [number]: number } = {} -- userId -> os.clock of the last reaction
local inited = false

local function parse(player: Player): ({ string }, { number }, string)
	local ids: { string } = {}
	local stars: { number } = {}
	local a = player:GetAttribute("Companions")
	local s = player:GetAttribute("CompanionStars")
	local idStr = if type(a) == "string" then a else ""
	local starStr = if type(s) == "string" then s else ""
	for id in string.gmatch(idStr, "[^,]+") do
		if #ids < Config.Index.MaxCompanions then
			table.insert(ids, (string.gsub(id, "%s", "")))
		end
	end
	local i = 0
	for st in string.gmatch(starStr, "[^,]+") do
		i += 1
		stars[i] = math.clamp(tonumber(st) or 0, 0, 3)
	end
	return ids, stars, idStr .. "|" .. starStr
end

local function build(entry: string, star: number): Model?
	local species, tierId = string.match(entry, "^(%a+)_(%a+)$")
	if not species or not tierId then
		return nil
	end
	local ok, m = pcall(function()
		local model = if species == "Trike" then Models.CompanionTrike() else Models.CompanionRaptor()
		local look = (Theme.Tiers :: any)[tierId]
		if look then
			Models.ApplyGhostLook(model, look, true)
		end
		Models.SetMastery(model, star)
		return model
	end)
	if ok and m then
		m.Name = "Companion_" .. entry
		return m
	end
	return nil
end

local function clear(set: Set)
	for _, m in set.models do
		m:Destroy()
	end
	table.clear(set.models)
end

local function folder(): Instance
	local fx = Ctx.fx
	local f = fx and fx:FindFirstChild("Fx")
	return f or workspace
end

function Companions.init()
	if inited then
		return
	end
	inited = true
	local bus = Ctx.bus
	if not bus then
		return
	end
	local function react(p: { [string]: any })
		local uid = p.player
		if type(uid) == "number" then
			spinFor[uid] = os.clock()
		end
	end
	bus.On("CompanionSparkle", react)
	bus.On("CompanionChirp", react)
	bus.On("SquadMatch", react)
end

function Companions.update(key: any, player: Player, centre: Vector3, radius: number, _dt: number, visible: boolean)
	local set = sets[key]
	if not set then
		set = { sig = "", models = {}, spinAt = -math.huge, visible = false }
		sets[key] = set
	end
	local s = set :: Set
	local ids, stars, sig = parse(player)
	if sig ~= s.sig then
		s.sig = sig
		clear(s)
		for i, id in ids do
			local m = build(id, stars[i] or 0)
			if m then
				table.insert(s.models, m)
			end
		end
		s.visible = false
	end
	local n = #s.models
	if n == 0 then
		return
	end
	if not visible then
		if s.visible then
			s.visible = false
			for _, m in s.models do
				m.Parent = nil
			end
		end
		return
	end
	if not s.visible then
		s.visible = true
		local parent = folder()
		for _, m in s.models do
			m.Parent = parent
		end
	end
	local now = os.clock()
	local spinSince = now - (spinFor[player.UserId] or -math.huge)
	local spinning = spinSince < SPIN_TIME
	local orbitR = radius + B.CompanionOrbitExtra
	local base = (now / B.CompanionOrbitPeriod) * 2 * math.pi
	for i, m in s.models do
		local a = base + (i - 1) / n * 2 * math.pi
		local offset = Vector3.new(math.cos(a) * orbitR, 0, math.sin(a) * orbitR)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		local hop = 0
		local twirl = 0
		if spinning then
			local k = spinSince / SPIN_TIME
			hop = math.sin(k * math.pi) * 1.5
			twirl = k * 4 * math.pi
		end
		-- feet slightly below the orb centre, so the little dino trots around the orb's equator
		local pos = centre + offset + Vector3.new(0, hop - 0.6, 0)
		local cf = CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, twirl, 0)
		m:PivotTo(cf)
	end
end

function Companions.remove(key: any)
	local set = sets[key]
	if set then
		clear(set)
		sets[key] = nil
	end
end

return Companions
