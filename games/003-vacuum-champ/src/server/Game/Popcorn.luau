--!strict
--[[
	Game/Popcorn: popcorn piles (GDD 10.4; EAT and the golden kernel are M2).
	Den.PopcornSpots.Spot01..10 (Parts, attribute Gate). The server builds a pile Model "Pile" under a live spot
	(Models.PopcornPile when the world-builder's Models exist) and sets the spot attribute Live.

	Popcorn.load()  Popcorn.reset()  Popcorn.step(dt)
	Popcorn.live(): { string }   Popcorn.take(h, spotName): boolean   Popcorn.spawnAt(spotName): boolean
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local P = Config.Popcorn

local Popcorn = {}

type Spot = { part: BasePart, gate: string, live: boolean, respawnAt: number }
local spots: { [string]: Spot } = {}
local order: { string } = {}

local function buildPile(s: Spot)
	local old = s.part:FindFirstChild("Pile")
	if old then
		old:Destroy()
	end
	local model: Model? = nil
	local ok, Models = pcall(function()
		return require(ReplicatedStorage.Shared:FindFirstChild("Models") :: any) :: any
	end)
	if ok and Models and type(Models.PopcornPile) == "function" then
		local ok2, m = pcall(Models.PopcornPile)
		if ok2 and typeof(m) == "Instance" and m:IsA("Model") then
			model = m
		end
	end
	if not model then
		local m = Instance.new("Model")
		local k = Instance.new("Part")
		k.Shape = Enum.PartType.Ball
		k.Size = Vector3.new(1.4, 1.4, 1.4)
		k.Color = Color3.fromRGB(246, 232, 200)
		k.Material = Enum.Material.SmoothPlastic
		k.Anchored = true
		k.CanCollide = false
		k.CanQuery = false
		k.Parent = m
		m.PrimaryPart = k
		model = m
	end
	assert(model, "pile")
	model.Name = "Pile"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	local base = s.part.Position
	pcall(function()
		(model :: Model):PivotTo(CFrame.new(base.X, base.Y - s.part.Size.Y / 2, base.Z))
	end)
	model.Parent = s.part
end

local function setLive(s: Spot, on: boolean)
	s.live = on
	Ctx.attr(s.part, "Live", on)
	if on then
		buildPile(s)
	else
		local old = s.part:FindFirstChild("Pile")
		if old then
			old:Destroy()
		end
		s.respawnAt = Ctx.now() + P.Respawn
	end
end

function Popcorn.load()
	table.clear(spots)
	table.clear(order)
	local folder = Ctx.anchor("PopcornSpots")
	if not folder then
		return
	end
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") then
			local g = c:GetAttribute("Gate")
			spots[c.Name] = { part = c, gate = if type(g) == "string" then g else "", live = false, respawnAt = 0 }
			table.insert(order, c.Name)
		end
	end
	table.sort(order)
end

function Popcorn.reset()
	for _, s in spots do
		setLive(s, false)
		s.respawnAt = 0
	end
end

function Popcorn.live(): { string }
	local out = {}
	for _, name in order do
		if spots[name].live then
			table.insert(out, name)
		end
	end
	return out
end

function Popcorn.spawnAt(name: string): boolean
	local s = spots[name]
	if not s or s.live then
		return false
	end
	setLive(s, true)
	return true
end

function Popcorn.take(h: any, name: string): boolean
	local s = spots[name]
	local a = Ctx.S.Actors.get(h)
	if not s or not s.live or not a or not Ctx.S.Actors.isFree(a) or not Rules.fits(a.size, s.gate) then
		return false
	end
	setLive(s, false)
	Ctx.S.Scoring.add(h, "Kernel", P.Kernels * Config.Score.Kernel)
	Ctx.S.Scoring.count(h, "kernels", P.Kernels)
	return true
end

function Popcorn.step(_dt: number)
	local now = Ctx.now()
	local live = 0
	for _, s in spots do
		if s.live then
			live += 1
		end
	end
	if live < P.Live then
		local ready = {}
		for _, name in order do
			local s = spots[name]
			if not s.live and now >= s.respawnAt then
				table.insert(ready, name)
			end
		end
		while live < P.Live and #ready > 0 do
			local i = Ctx.rng:NextInteger(1, #ready)
			setLive(spots[ready[i]], true)
			table.remove(ready, i)
			live += 1
		end
	end
	-- players walk over piles; Nozzle vacuums piles near his floor head
	local mouth = Ctx.S.Nozzle.Attacks.mouth(Ctx.S.Nozzle.cf()).Position
	for _, name in order do
		local s = spots[name]
		if s.live then
			local sp = s.part.Position
			if Rules.flat(sp - mouth).Magnitude <= Config.Nozzle.PileEat then
				setLive(s, false)
			else
				for _, a in Ctx.S.Actors.free() do
					local p = Ctx.S.Actors.pos(a)
					if p and Rules.flat(p - sp).Magnitude <= P.PickRange and math.abs(p.Y - sp.Y) < 6 then
						if Popcorn.take(a.h, name) then
							break
						end
					end
				end
			end
		end
	end
end

return Popcorn
