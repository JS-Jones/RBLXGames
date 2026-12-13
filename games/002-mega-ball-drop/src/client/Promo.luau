--!strict
--[[
	Promo (client, owner patch 4): a game-pass card that slides down from the top every 3-5 minutes (owner 2026-12-13;
	was 5 / 10). After your Supersize: the Starter Bundle 30 s later (while its offer is open), Flying Carpet 2 min after.
	- The clock counts only time when you're NOT ball-dropping (none of your balls falling, not on a deck / pouring,
	  not holding DROP); a due card waits until you stop.
	- The FIRST card is always Flying Carpet, then a random pass you don't own (never the same one twice in a row).
	  Owned passes are skipped (Store.owns); if you own them all, nothing shows.
	- Contents: the pass icon (ImageIds; its tile colour + initial underneath until moderation approves it), the name
	  and a short description (Content.Promo.Passes[key]), the price in R$ (Config.Monetization.Passes[key].robux), a
	  BUY NOW button (Store.buy -> MarketplaceService:PromptGamePassPurchase) and an X. It hides itself after 15 s.
	- Phone-friendly: a short card at the top centre (over the Tickets counter for a moment), never the screen centre.

	Promo.Start()     Promo.show(key?)   (show now; nil = the next pick)     Promo.pick(): string?
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Store = require(script.Parent.Store)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors
local W = Ctx.Content.Promo or { Title = "", BuyNow = "BUY NOW", Close = "X", Passes = {} }
local LocalPlayer = Players.LocalPlayer

local Promo = {}

-- owner 2026-12-13: a card every 3-5 min of non-dropping time, always (unless every pass is owned); after YOUR
-- Supersize: the Starter Bundle 30 s later (if the offer is still open), then Flying Carpet 2 min after that
local GAP_MIN, GAP_MAX = 180, 300
local AFTER_SS = { { key = "StarterBundle", delay = 30 }, { key = "FlyingCarpet", delay = 150 } }
local SHOW_FOR = 15 -- s before an ignored card hides itself
local ORDER = { "FlyingCarpet", "DoubleTickets", "DoubleBalls", "SpeedCoil", "JumpCoil", "Vip", "AllFloors" }

local shownCount = 0
local lastKey: string? = nil
local gui: ScreenGui? = nil
local card: Frame? = nil
local token = 0
local fallActive = false
local holding = false

local function passes(): { [string]: any }
	local M = Ctx.Config.Monetization
	return if type(M) == "table" and type(M.Passes) == "table" then M.Passes else {}
end

local function product(key: string): any
	local M = Ctx.Config.Monetization
	return if type(M) == "table" and type(M.Products) == "table" then M.Products[key] else nil
end

local function sellable(key: string): boolean
	if key == "StarterBundle" then
		local d = product(key)
		return type(d) == "table" and type(d.id) == "number" and d.id > 0 and W.Passes[key] ~= nil
			and type((Store :: any).starterOpen) == "function" and (Store :: any).starterOpen()
	end
	local d = passes()[key]
	return type(d) == "table" and type(d.id) == "number" and d.id > 0 and not Store.owns(key) and W.Passes[key] ~= nil
end

-- The next pass to show: Flying Carpet first, then a random one you don't own (not the last one if there's a choice).
function Promo.pick(): string?
	if shownCount == 0 and sellable("FlyingCarpet") then
		return "FlyingCarpet"
	end
	local pool = {}
	for _, key in ORDER do
		if sellable(key) and key ~= lastKey then
			table.insert(pool, key)
		end
	end
	if #pool == 0 and lastKey and sellable(lastKey) then
		return lastKey
	end
	if #pool == 0 then
		return nil
	end
	return pool[math.random(1, #pool)]
end

local function dropping(): boolean
	local deck = LocalPlayer:GetAttribute("Deck")
	return fallActive or holding or (type(deck) == "number" and deck > 0)
end

local function hide()
	token += 1
	local f = card
	card = nil
	if not f then
		return
	end
	local t = TweenService:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 0, -f.AbsoluteSize.Y - 20),
	})
	t.Completed:Once(function()
		f:Destroy()
	end)
	t:Play()
end

function Promo.show(key: string?)
	local k = key or Promo.pick()
	if not k then
		return
	end
	local words = W.Passes[k] or { name = k, desc = "" }
	local def = passes()[k] or product(k) or {}
	local g = gui or Widgets.screen("MBDPromo", 40, false)
	gui = g
	if card then
		card:Destroy()
		card = nil
	end
	token += 1
	local my = token
	shownCount += 1
	lastKey = k

	local small = Widgets.small()
	local h = if small then 92 else 118
	local iconSize = h - 20
	local _, tile = Store.icon(k)
	local f = Instance.new("Frame")
	f.Name = "PassPromo"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, -h - 20)
	f.Size = UDim2.new(if small then 0.6 else 0.42, 0, 0, h)
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = 0.05
	f.ZIndex = 40
	HudKit.corner(f, 14)
	HudKit.stroke(f, tile, 3, 0).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(if small then 360 else 440, h)
	sc.MaxSize = Vector2.new(if small then 430 else 560, h)
	sc.Parent = f

	-- the icon: a tile in the pass colour with its initial, the uploaded image on top once approved
	local iconTile = Instance.new("Frame")
	iconTile.Name = "Icon"
	iconTile.Position = UDim2.fromOffset(10, 10)
	iconTile.Size = UDim2.fromOffset(iconSize, iconSize)
	iconTile.BackgroundColor3 = tile
	iconTile.ZIndex = 41
	HudKit.corner(iconTile, 12)
	local initial = Widgets.text(iconTile, string.upper(string.sub(tostring(words.name), 1, 1)), {
		Size = UDim2.fromScale(1, 1),
		TextColor3 = C.Flash,
		ZIndex = 42,
	}, { max = 48 })
	initial.Font = UI.Font
	local imgId = Store.icon(k)
	if imgId then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxassetid://" .. imgId
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 43
		img.Parent = iconTile
	end
	iconTile.Parent = f

	local textX = iconSize + 20
	local btnW = if small then 104 else 132
	local tag = Widgets.text(f, W.Title or "", {
		Position = UDim2.fromOffset(textX, 6),
		Size = UDim2.new(1, -(textX + btnW + 54), 0, if small then 14 else 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = tile,
		ZIndex = 41,
	}, { body = true, max = if small then 13 else 16 })
	tag.Font = UI.Font
	local name = Widgets.text(f, string.upper(tostring(words.name)), {
		Position = UDim2.fromOffset(textX, if small then 20 else 24),
		Size = UDim2.new(1, -(textX + btnW + 20), 0, if small then 26 else 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Gold,
		ZIndex = 41,
	}, { max = if small then 24 else 30 })
	name.Font = UI.Font
	local desc = Widgets.text(f, tostring(words.desc or ""), {
		Position = UDim2.fromOffset(textX, if small then 48 else 60),
		Size = UDim2.new(1, -(textX + btnW + 20), 0, if small then 36 else 48),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 41,
	}, { body = true, max = if small then 15 else 18 })
	desc.TextWrapped = true

	-- price + BUY NOW (right), X (top-right corner, 44 px)
	local robux = tonumber(def.robux)
	local price = Widgets.text(f, if robux then ("R$ " .. robux) else "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -54, 0, if small then 8 else 10),
		Size = UDim2.fromOffset(btnW - 40, if small then 26 else 32),
		TextColor3 = (Theme.Products and Theme.Products.PriceTag) or C.Mint,
		ZIndex = 41,
	}, { max = if small then 22 else 26 })
	price.Font = UI.Font
	local buyBtn = Widgets.button(f, W.BuyNow or "BUY NOW", function()
		hide()
		Store.buy(k)
	end, "Gold", {
		Name = "BuyNow",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -10),
		Size = UDim2.fromOffset(btnW, if small then 44 else 50),
		ZIndex = 42,
	})
	buyBtn.ZIndex = 42
	local x = Widgets.button(f, W.Close or "X", function()
		hide()
	end, "Bad", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 42,
	})
	x.ZIndex = 42
	f.Parent = g
	card = f

	TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, if small then 4 else 8),
	}):Play()
	Audio.play("Sparkle", 1, 0.5)
	task.delay(0.5, function()
		if my == token and buyBtn.Parent then
			HudKit.pulse(buyBtn, C.Flash)
		end
	end)
	task.delay(SHOW_FOR, function()
		if my == token then
			hide()
		end
	end)
end

function Promo.Start()
	Ctx.on("FallActive", function(on: boolean)
		fallActive = on == true
	end)
	Ctx.on("DropHeld", function(on: boolean)
		holding = on == true
	end)
	local function gap(): number
		return math.random(GAP_MIN, GAP_MAX)
	end
	local nextGap = gap()
	local acc = 0
	local queued: { { key: string, at: number } } = {}
	local lastS = tonumber(LocalPlayer:GetAttribute("Supersize")) or 0
	LocalPlayer:GetAttributeChangedSignal("Supersize"):Connect(function()
		local s = tonumber(LocalPlayer:GetAttribute("Supersize")) or 0
		if s > lastS then
			local now = os.clock()
			table.clear(queued)
			for _, q in AFTER_SS do
				table.insert(queued, { key = q.key, at = now + q.delay })
			end
		end
		lastS = s
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		if card then
			return -- one card at a time; the clock restarts after it
		end
		if dropping() then
			return -- only non-dropping time counts; a due card waits until the player stops
		end
		local q = queued[1]
		if q and os.clock() >= q.at then
			table.remove(queued, 1)
			if sellable(q.key) then
				Promo.show(q.key)
				acc = 0
			end
			return
		end
		acc += dt
		if acc >= nextGap then
			acc = 0
			nextGap = gap()
			Promo.show(nil)
		end
	end)
end

return Promo
