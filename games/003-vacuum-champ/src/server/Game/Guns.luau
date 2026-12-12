--!strict
--[[
	Game/Guns: the weapon "kind" in the game layer until the kit has one (GDD §8, contract v2 §7).
	The ladder is bought IN ORDER (data.game.gunsOwned = the highest owned tier); any owned tier can be equipped.
	One gun Tool per real player, built from the loaded mesh (ReplicatedStorage.Assets.Guns.<Key>), else
	Models.GunParts(tier) (world-builder), else a small Part stand-in made here. Holstered in the Corner.

	Guns.onJoin(h)                   publishes GunsOwned / GunTier from the save
	Guns.buy(h, tier): (ok, reason)  reasons "locked" "owned" "m2" "funds" "loading" "bad"; auto-equips
	Guns.equip(h, tier): (ok, reason)   "notOwned" "down" "bad"
	Guns.effective(a): (tier, golden)   the tier a fires right now (Hot Gun aware, M2)
	Guns.owned(h): number   Guns.equipped(h): number
	Guns.giveTool(a)                 (re)builds the Tool on the character (no-op for fakes)
	Guns.updateHolster(a, depth)     Rules.holster with 2-stud hysteresis -> EquipTool / Backpack
	Guns.costOf(h, item): number?    for Kit Offers ("gun:<tier>")
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Guns = {}

local function data(h: any): any
	local d = Kit.Store.get(h)
	return d and (d :: any).game
end

function Guns.owned(h: any): number
	local g = data(h)
	return if g and type(g.gunsOwned) == "number" then math.clamp(g.gunsOwned, 1, Rules.gunCount()) else 1
end

function Guns.equipped(h: any): number
	local g = data(h)
	local e = if g and type(g.gun) == "number" then g.gun else 1
	return math.clamp(e, 1, Guns.owned(h))
end

function Guns.effective(a: any): (number, boolean)
	local hot = a.h.attrs and a.h.attrs.HotGunUntil or 0
	return Rules.effectiveTier(Guns.equipped(a.h), if type(hot) == "number" then hot else 0, Ctx.now())
end

local function publish(h: any)
	Kit.Handles.setAttr(h, "GunsOwned", Guns.owned(h))
	local a = Ctx.S.Actors.get(h)
	local tier = if a then (Guns.effective(a)) else Guns.equipped(h)
	Kit.Handles.setAttr(h, "GunTier", tier)
end
Guns.publish = publish

function Guns.onJoin(h: any)
	publish(h)
end

-- the Tool --------------------------------------------------------------------------------------------------
local function standIn(tier: number): Model
	local m = Instance.new("Model")
	m.Name = "Gun"
	local len = 1.2 + tier * 0.35
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.35, 0.55, len)
	body.CFrame = CFrame.new(0, 0.15, -len / 2 + 0.25)
	body.Color = Color3.fromRGB(52, 50, 56)
	body.Material = Enum.Material.SmoothPlastic
	body.Parent = m
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.new(0.3, 0.7, 0.35)
	grip.CFrame = CFrame.new(0, -0.25, 0.1) * CFrame.Angles(math.rad(-15), 0, 0)
	grip.Color = Color3.fromRGB(34, 32, 34)
	grip.Material = Enum.Material.SmoothPlastic
	grip.Parent = m
	local glow = Instance.new("Part")
	glow.Name = "Glow"
	glow.Size = Vector3.new(0.38, 0.12, 0.3)
	glow.CFrame = CFrame.new(0, 0.15, -len + 0.3)
	glow.Color = Color3.fromRGB(255, 160, 60)
	glow.Material = Enum.Material.Neon
	glow.Parent = m
	local muzzle = Instance.new("Part")
	muzzle.Name = "Muzzle"
	muzzle.Size = Vector3.new(0.1, 0.1, 0.1)
	muzzle.Transparency = 1
	muzzle.CFrame = CFrame.new(0, 0.15, -len + 0.2)
	muzzle.Parent = m
	return m
end

local function gunModel(tier: number): Model
	local key = Rules.gun(tier).key
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local guns = assets and assets:FindFirstChild("Guns")
	local mesh = guns and guns:FindFirstChild(key)
	if mesh and mesh:IsA("Model") then
		return mesh:Clone()
	end
	local ok, m = pcall(function()
		local Models = require(ReplicatedStorage.Shared.Models) :: any
		if type(Models.GunParts) == "function" then
			return Models.GunParts(tier)
		end
		return nil
	end)
	if ok and typeof(m) == "Instance" and m:IsA("Model") then
		return m
	end
	return standIn(tier)
end

function Guns.buildTool(tier: number): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Gun"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.Grip = Config.GunGrip
	tool:SetAttribute("Tier", tier)
	tool:SetAttribute("Key", Rules.gun(tier).key)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = tool
	local m = gunModel(tier)
	m.Name = "Model"
	m:PivotTo(CFrame.new())
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = d
			w.Parent = d
		end
	end
	m.Parent = tool
	return tool
end

local function removeTools(player: Player, char: Model?)
	local bp = player:FindFirstChildOfClass("Backpack")
	for _, holder in { bp :: Instance?, char :: Instance? } do
		if holder then
			for _, t in holder:GetChildren() do
				if t:IsA("Tool") and t.Name == "Gun" then
					t:Destroy()
				end
			end
		end
	end
end

function Guns.giveTool(a: any)
	local player = a.h.player
	if not player then
		return
	end
	local char = Kit.Handles.character(a.h)
	removeTools(player, char)
	local tier = Guns.effective(a)
	local tool = Guns.buildTool(tier)
	local bp = player:FindFirstChildOfClass("Backpack")
	tool.Parent = bp
	a.holstered = true
	a.toolTier = tier
	local p = Ctx.S.Actors.pos(a)
	Guns.updateHolster(a, if p then Ctx.inCorner(p) else 1, true)
end

function Guns.updateHolster(a: any, depth: number, force: boolean?)
	local was = a.holstered
	local now = Rules.holster(depth, was)
	if not Kit.Rounds.isPlaying() and depth <= 0 then
		now = false -- between fights you may carry the gun around the den
	end
	if a.koUntil > 0 then
		now = true
	end
	if now == was and not force then
		return
	end
	a.holstered = now
	Kit.Handles.setAttr(a.h, "Holstered", now)
	local player = a.h.player
	local char = Kit.Handles.character(a.h)
	if not player or not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	pcall(function()
		if now then
			hum:UnequipTools()
		else
			local tool = (bp and bp:FindFirstChild("Gun")) :: Tool?
			if tool then
				hum:EquipTool(tool)
			end
		end
	end)
end

-- buy / equip --------------------------------------------------------------------------------------------------
function Guns.costOf(_h: any, item: string): number?
	local tier = tonumber(string.match(item, "^gun:(%d+)$"))
	if not tier or tier < 1 or tier > Rules.gunCount() then
		return nil
	end
	return Rules.gun(tier).price
end

local function setEquipped(h: any, tier: number)
	Kit.Store.update(h, function(d: any)
		d.game.gun = tier
	end)
	local a = Ctx.S.Actors.ensure(h)
	publish(h)
	Guns.giveTool(a)
	Ctx.emit(h, "gun", { tier = Guns.equipped(h), owned = Guns.owned(h) })
end

function Guns.buy(h: any, tier: number): (boolean, string?)
	if not Kit.Store.isLoaded(h) then
		return false, "loading"
	end
	if type(tier) ~= "number" or tier < 1 or tier > Rules.gunCount() or tier % 1 ~= 0 then
		return false, "bad"
	end
	local owned = Guns.owned(h)
	if tier <= owned then
		return false, "owned"
	end
	if tier ~= owned + 1 then
		return false, "locked"
	end
	if Config.M1 and tier > Config.M1Guns then
		return false, "m2"
	end
	local price = Rules.gun(tier).price
	if not Kit.Currency.spend(h, price) then
		if Kit.Offers and Kit.Offers.cantAfford then
			pcall(Kit.Offers.cantAfford, h, "gun:" .. tier)
		end
		return false, "funds"
	end
	Kit.Store.update(h, function(d: any)
		d.game.gunsOwned = tier
	end)
	setEquipped(h, tier)
	local key = Rules.gun(tier).key
	local okC, Content = pcall(require, ReplicatedStorage.Shared.Content)
	local info = okC and type(Content) == "table" and (Content :: any).Guns and (Content :: any).Guns[key]
	Kit.Announce.to(h, "GunBought", { name = h.name, gun = if info and info.Name then info.Name else key })
	return true, nil
end

function Guns.equip(h: any, tier: number): (boolean, string?)
	if type(tier) ~= "number" or tier < 1 or tier > Rules.gunCount() or tier % 1 ~= 0 then
		return false, "bad"
	end
	if tier > Guns.owned(h) then
		return false, "notOwned"
	end
	local a = Ctx.S.Actors.get(h)
	if a and a.koUntil > 0 then
		return false, "down"
	end
	setEquipped(h, tier)
	return true, nil
end

return Guns
