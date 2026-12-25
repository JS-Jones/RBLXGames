--!strict
--[[
	View/MarketView: the market read from the air (style.md "The market read"; contract §2 View).
	  Piles      each town's goods pile (World.Towns.<T>.Pile) scales with its stock (Pile_<Good>):
	             Theme.Market.PileScaleMin .. PileScaleMax. Big pile = cheap.
	  Bubbles    each want bubble (World.Towns.<T>.Bubble_<Good>) grows with its level (Bubble_<T>_<Good>) and throbs
	             with its price (ThrobHz, ThrobPerMult); its "Mult" label shows "+11" per unit, "FLASH x2" in a
	             Market Flash, with a CoinGold outline.
	  Chute      selling: your crates hop off the tower and arc INTO the hopper (TowerView.popTo), a gold "+11" rises
	             from the hopper for every unit, the rim glows CoinGold while it pays, and "SOLD +44" stamps at the end.
	Only scales and moves what Models gives (the meshes may change). Streaming-safe: a town that isn't streamed in is
	skipped; positions for effects come from Shared/Layout. Base scales are read once per streamed instance.
	MarketView.Start()
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local Fx = require(script.Parent.Fx)
local TowerView = require(script.Parent.TowerView)

local MarketView = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local MK = Theme.Market
local G = Config.Goods
local RANGE = 1000

local MarketMod: any = nil
local base: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local shown: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local glow: { [Instance]: { color: Color3, mat: Enum.Material } } = setmetatable({}, { __mode = "k" }) :: any
local highlights: { [Instance]: Highlight } = setmetatable({}, { __mode = "k" }) :: any

local function scaleTo(m: Model, factor: number)
	local b = base[m]
	if not b then
		b = m:GetScale()
		base[m] = b
	end
	local want = b * factor
	local last = shown[m]
	if last and math.abs(last - want) < 0.004 * b then
		return
	end
	shown[m] = want
	pcall(m.ScaleTo, m, want)
end

local function town(id: string): Instance?
	local w = workspace:FindFirstChild("World")
	local towns = w and w:FindFirstChild("Towns")
	return towns and towns:FindFirstChild(id)
end

local function chutePos(townId: string): Vector3?
	local L = Ctx.layout()
	local t = L and L.Towns and L.Towns[townId]
	return if t and typeof(t.chute) == "CFrame" then t.chute.Position else nil
end

local function setGlow(townId: string, on: boolean)
	local tm = town(townId)
	local ch = tm and tm:FindFirstChild("Chute")
	local rim = ch and ch:FindFirstChild("Perch")
	if not (rim and rim:IsA("BasePart")) then
		return
	end
	local g = glow[rim]
	if on and not g then
		glow[rim] = { color = rim.Color, mat = rim.Material }
		rim.Color = MK.Chute.Glow
		rim.Material = Enum.Material.Neon
	elseif not on and g then
		rim.Color = g.color
		rim.Material = g.mat
		glow[rim] = nil
	end
end

local function updateTown(id: string, tm: Instance, t: number, flashTown: string?, flashGood: string?)
	-- pile
	local makes = MarketMod and MarketMod.makes(id)
	local pile = tm:FindFirstChild("Pile")
	if makes and pile and pile:IsA("Model") then
		local lv = tonumber(workspace:GetAttribute("Pile_" .. makes)) or G[makes].pileMax
		local f = math.clamp(lv / G[makes].pileMax, 0, 1)
		scaleTo(pile, MK.PileScaleMin + (MK.PileScaleMax - MK.PileScaleMin) * f)
	end
	-- bubbles
	if not MarketMod then
		return
	end
	for _, g in MarketMod.wants(id) do
		local b = tm:FindFirstChild("Bubble_" .. g)
		if b and b:IsA("Model") then
			local lv = tonumber(workspace:GetAttribute("Bubble_" .. id .. "_" .. g)) or G[g].bubbleMax
			local frac = math.clamp(lv / G[g].bubbleMax, 0, 1)
			local flash = flashTown == id and flashGood == g
			local price = MarketMod.unitPay(id, g, lv, flash, false)
			local mult = price / math.max(1, MarketMod.sellBase(id, g) or price)
			local throb = 1 + MK.Bubble.ThrobPerMult * mult * math.sin(t * MK.Bubble.ThrobHz * math.pi * 2)
			scaleTo(b, (0.65 + 0.5 * frac) * throb)
			local bb = b:FindFirstChild("Mult", true)
			local tl = bb and bb:FindFirstChild("Text")
			if tl and tl:IsA("TextLabel") then
				local txt = if flash then Content.Market.FlashRim else Ctx.fmt(Content.Market.Chute, { coins = price })
				if tl.Text ~= txt then
					tl.Text = txt
				end
			end
			local hl = highlights[b]
			if flash and not hl then
				local h = Instance.new("Highlight")
				h.Name = "CooFlash"
				h.FillTransparency = 1
				h.OutlineColor = MK.Flash.Outline
				h.OutlineTransparency = 0
				h.DepthMode = Enum.HighlightDepthMode.Occluded
				h.Adornee = b
				h.Parent = b
				highlights[b] = h
			elseif not flash and hl then
				hl:Destroy()
				highlights[b] = nil
			end
		end
	end
end

local started = false
function MarketView.Start()
	if started then
		return
	end
	started = true
	pcall(function()
		MarketMod = require(Ctx.Shared:WaitForChild("Market", 10) :: any)
	end)
	local myKey = "p" .. Players.LocalPlayer.UserId
	local payingTown: string? = nil
	local payingUntil = 0

	local function feedback(): any
		local ok, F = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		return if ok and F and F.screen then F else nil
	end

	Ctx.on("sold", function(d: any)
		local pad = Ctx.str("PerchAt")
		local tid = string.match(pad, "^(%w+)%.Chute$")
		if not tid then
			return
		end
		local pos = chutePos(tid)
		if not pos then
			return
		end
		payingTown, payingUntil = tid, os.clock() + 0.5
		setGlow(tid, true)
		TowerView.popTo(myKey, pos + Vector3.new(0, 1, 0), 0.6)
		local F = feedback()
		if F then
			pcall(F.float, pos + Vector3.new(0, 3, 0), "+" .. tostring(d.coins or 0), Theme.Colors.CoinGold)
		end
		if math.random() < 0.5 then
			Fx.puff(pos + Vector3.new(0, 1.5, 0), Theme.Colors.CoinGold, 1.2, 0.2)
		end
	end)
	Ctx.on("soldDone", function(d: any)
		local tid = payingTown
		local tot = tonumber(d.total) or 0
		if tid and tot > 0 then
			local pos = chutePos(tid)
			if pos then
				local S = Theme.Fx.Stamps.Sold
				Fx.stamp(pos + Vector3.new(0, 6, 0), S.Text .. " +" .. tostring(tot), S.Color, S.Stroke)
				Fx.feathers(pos + Vector3.new(0, 4, 0), 10, { Theme.Colors.CoinGold, Theme.Colors.White }, 6)
			end
		end
		TowerView.popTo(myKey, nil)
	end)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc < 1 / 20 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			if payingTown and os.clock() > payingUntil then
				setGlow(payingTown, false)
				payingTown = nil
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local camPos = cam.CFrame.Position
			local L = Ctx.layout()
			local ft, fg = workspace:GetAttribute("FlashTown"), workspace:GetAttribute("FlashGood")
			local fu = tonumber(workspace:GetAttribute("FlashUntil")) or 0
			local flashOn = fu > Ctx.now()
			local t = os.clock()
			for _, id in Config.World.TownOrder do
				local c = L and L.Towns and L.Towns[id] and L.Towns[id].center
				if typeof(c) == "Vector3" and (c - camPos).Magnitude <= RANGE then
					local tm = town(id)
					if tm then
						updateTown(id, tm, t, if flashOn and type(ft) == "string" then ft else nil, if flashOn and type(fg) == "string" then fg else nil)
					end
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("MarketView", err)
		end
	end)
end

return MarketView
