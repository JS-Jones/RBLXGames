--!strict
--[[
	UI/Full: FULL DELIVERY on the client (decision 42; server Game/Full sends GameEvent fullDelivery { uid, to, town, coins }).
	  Teach   mirrors your town visit (FullMath) so the HUD can say what finishes one: the objective line
	          ("SELL HERE TOO: x2 PAY!" / "DELIVER HERE TOO: x2 PAY!" / "FILL Crusts FOR Millwhistle!") and the
	          SAME TOWN: x2! chip (UI/Hud reads Full.hud()). The server alone decides and pays.
	  Moment  the proudest stamp in the game: a postage stamp "FULL DELIVERY!" slams in (screen shake, gold flash,
	          confetti, gold feathers round your bird), the x2 coin badge spins on, the bonus counts up with coin
	          sounds over a fanfare + bell, then the stamp flies into your coin counter. Goods first: it waits for the
	          letter's coins to land at the window (DeliveryView "deliveryLanded"); letter first: for the sale to end.
	Full.Start(gui)
	Full.hud(): { full: "sell" | "mail" | nil, stock: { good, town }?, match: string? }
	Full.recent(seconds): boolean       a FULL DELIVERY played in the last `seconds` (Trade skips its SOLD banner)
	Full.play(coins)                    the celebration (tests); Full.plays(): number this session
	It gets shorter after the first three (FullMath.style): a treat, not an interruption.
]]
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local FullMath = require(script.Parent.FullMath)
local TradeMath = require(script.Parent.TradeMath)
local HudMath = require(script.Parent.HudMath)
local Mail = require(script.Parent.Mail)

local Players = Ctx.Players

local Full = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local C = Theme.Colors
local FC = Config.Full or { Mult = 2, Window = 60, MinWeight = 3, Margin = 80 }

local MarketMod: any = false
local function market(): any
	if MarketMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Shared:WaitForChild("Market", 5) :: any)
		end)
		MarketMod = if ok and type(m) == "table" then m else nil
	end
	return MarketMod
end

local function wants(town: string): { string }
	local M = market()
	if M and type(M.wants) == "function" then
		local ok, l = pcall(M.wants, town)
		if ok and type(l) == "table" then
			return l
		end
	end
	return {}
end

local function makes(town: string): string?
	local M = market()
	if M and type(M.makes) == "function" then
		local ok, g = pcall(M.makes, town)
		if ok and type(g) == "string" then
			return g
		end
	end
	return nil
end

local function weightOf(g: any): number
	local G = Config.Goods and Config.Goods[g]
	return if G and type(G.weight) == "number" then G.weight else 1
end

local towns: { { id: string, center: Vector3, safe: number } }? = nil
local function townList(): { { id: string, center: Vector3, safe: number } }
	if towns then
		return towns :: any
	end
	local out = {}
	local W = Config.World or {}
	local L = Ctx.layout()
	for _, id in W.TownOrder or Theme.TownOrder or {} do
		local cfg = W.Towns and W.Towns[id]
		local lt = L and L.Towns and L.Towns[id]
		local c = if lt and typeof(lt.center) == "Vector3" then lt.center elseif cfg then cfg.center else nil
		if c and cfg then
			table.insert(out, { id = id, center = c, safe = cfg.safe or 220 })
		end
	end
	towns = out
	return out
end

local function myPos(): Vector3?
	local ch = Players.LocalPlayer and Players.LocalPlayer.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r.Position else nil
end

local visit: FullMath.Visit? = nil
local cargo: { { g: string, n: number, npc: boolean } } = {}
local lastPlay = -math.huge
local delivered: { [any]: number } = {} -- uid -> os.clock() of its delivery (goods-first chaining)
local landed: { [any]: boolean } = {}
local lastSold = -math.huge
local saleOpen = false

local function refresh(): FullMath.Visit?
	local p = myPos()
	local town = if p then FullMath.area(p, townList(), FC.Margin or 80) else nil
	if not town then
		visit = nil
	elseif not visit or (visit :: FullMath.Visit).town ~= town then
		visit = FullMath.newVisit(town)
	end
	return visit
end

local function tubeTowns(): { string }
	local out = {}
	for _, l in (Mail.state().tube or {}) do
		if type(l) == "table" and type(l.town) == "string" then
			table.insert(out, l.town)
		end
	end
	return out
end

local function cargoGoods(): { string }
	local out = {}
	for _, s in cargo do
		if s.n > 0 and not table.find(out, s.g) then
			table.insert(out, s.g)
		end
	end
	return out
end

function Full.hud(): { [string]: any }
	local v = refresh()
	local now = Ctx.now()
	local tt = tubeTowns()
	local goods = cargoGoods()
	local sellable = false
	if v then
		for _, g in goods do
			if table.find(wants(v.town), g) then
				sellable = true
			end
		end
	end
	local room = Ctx.num("Cap", 0) - Ctx.num("Load", 0)
	return {
		full = FullMath.state({ visit = v, now = now, window = FC.Window, minWeight = FC.MinWeight, tubeTowns = tt, sellable = sellable }),
		stock = FullMath.stock({ here = v and v.town, tubeTowns = tt, cargoGoods = goods, makes = makes, wants = wants, room = room }),
		match = FullMath.match(tt, goods, wants),
	}
end

function Full.recent(seconds: number): boolean
	return os.clock() - lastPlay <= seconds
end

---------------------------------------------------------------- the moment
local stampGui: ScreenGui? = nil
local hudGui: ScreenGui? = nil

local function screen(): ScreenGui?
	local g = stampGui
	if g and g.Parent then
		return g
	end
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local n = Instance.new("ScreenGui")
	n.Name = "CooFull"
	n.IgnoreGuiInset = true
	n.ResetOnSpawn = false
	n.DisplayOrder = 9
	n.Parent = pg
	stampGui = n
	return n
end

local function view(name: string): any
	local ok, m = pcall(function()
		return require(script.Parent.Parent.View[name]) :: any
	end)
	return if ok then m else nil
end

local function fb(): any
	local ok, F = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	return if ok and F and F.screen then F else nil
end

local function sound(name: string, delay: number?, opts: { [string]: any }?)
	task.delay(delay or 0, function()
		local A = view("AudioView")
		if A then
			pcall(A.play, name, opts)
		end
	end)
end

local function label(parent: Instance, name: string, text: string, color: Color3, stroke: Color3, z: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = Theme.UI.Font
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.ZIndex = z
	local s = Instance.new("UIStroke")
	s.Color = stroke
	s.Thickness = 3
	s.Parent = l
	l.Parent = parent
	return l
end

local plays = 0
function Full.plays(): number
	return plays
end

function Full.play(coins: number)
	lastPlay = os.clock()
	plays += 1
	local ST = FullMath.style(plays)
	local g = screen()
	if not g then
		return
	end
	for _, ch in g:GetChildren() do
		ch:Destroy()
	end
	local S = Theme.UI.Stamp
	-- the postage stamp: Cream paper, SealRed frame, perforation dots round the edge
	local holder = Instance.new("Frame")
	holder.Name = "FullStamp"
	holder.BackgroundColor3 = C.Cream
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.3)
	holder.Size = UDim2.fromScale(0.46, 0.2)
	holder.Rotation = S.Rotation
	holder.ZIndex = 2
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(300, 96)
	sc.MaxSize = Vector2.new(600, 190)
	sc.Parent = holder
	Style.round(holder, 0.08)
	Style.stroke(holder, Theme.Mail.Seal, 5)
	for i = 0, 13 do
		for _, y in { 0, 1 } do
			local d = Instance.new("Frame")
			d.BackgroundColor3 = C.Ink
			d.BackgroundTransparency = 0.55
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.new((i + 0.5) / 14, 0, y, if y == 0 then 7 else -7)
			d.Size = UDim2.fromOffset(6, 6)
			d.ZIndex = 3
			Style.round(d, 0.5)
			d.Parent = holder
		end
	end
	local title = label(holder, "Title", Content.Toasts.FullDelivery, Theme.Mail.Seal, C.White, 4)
	title.Position = UDim2.fromScale(0.05, 0.1)
	title.Size = UDim2.fromScale(0.72, 0.52)
	local bonus = label(holder, "Bonus", Ctx.fmt(Content.Toasts.FullBonus, { coins = 0 }), Theme.UI.Hud.Coins, C.Ink, 4)
	bonus.Position = UDim2.fromScale(0.08, 0.62)
	bonus.Size = UDim2.fromScale(0.66, 0.28)
	-- the x2 coin badge
	local badge = Instance.new("Frame")
	badge.Name = "X2"
	badge.BackgroundColor3 = Theme.UI.Hud.Coins
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.87, 0.48)
	badge.Size = UDim2.fromScale(0.8, 0.8)
	badge.SizeConstraint = Enum.SizeConstraint.RelativeYY
	badge.ZIndex = 5
	Style.round(badge, 0.5)
	Style.stroke(badge, C.Ink, 4)
	local x2 = label(badge, "Text", Content.Board.Full, C.Ink, C.White, 6)
	x2.Position = UDim2.fromScale(0.12, 0.14)
	x2.Size = UDim2.fromScale(0.76, 0.72)
	local bs = Instance.new("UIScale")
	bs.Scale = 0
	bs.Parent = badge
	badge.Parent = holder
	local hs = Instance.new("UIScale")
	hs.Scale = ST.slam
	hs.Parent = holder
	holder.Parent = g
	-- the slam
	TweenService:Create(hs, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = ST.scale }):Play()
	task.delay(0.16, function()
		local F = fb()
		if F then
			if ST.shake > 0 then
				pcall(F.shake, ST.shake, 0.35)
			end
			if ST.flash then
				pcall(F.flash, Theme.UI.Hud.Coins, 0.3)
			end
			if ST.confetti > 0 then
				pcall(F.confetti, ST.confetti)
			end
		end
		local Fx = view("Fx")
		local p = myPos()
		if Fx and p then
			pcall(Fx.feathers, p + Vector3.new(0, 2, 0), 18, { Theme.UI.Hud.Coins, C.White }, 9)
			pcall(Fx.ring, p, Theme.UI.Hud.Coins, 9)
		end
		Style.pop(holder, 1.06)
	end)
	sound("SellStamp", 0.14)
	if ST.fanfare then
		sound("Fanfare", 0.16)
		sound("Bell", 0.45)
	end
	-- the x2 badge spins on
	task.delay(0.35, function()
		badge.Rotation = 200
		TweenService:Create(bs, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		TweenService:Create(badge, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Rotation = 0 }):Play()
	end)
	-- the bonus counts up, with coins
	task.spawn(function()
		task.wait(0.45)
		local n = math.max(0, math.floor(coins))
		local t0 = os.clock()
		local ticks = 0
		while holder.Parent do
			local k = math.clamp((os.clock() - t0) / 0.8, 0, 1)
			bonus.Text = Ctx.fmt(Content.Toasts.FullBonus, { coins = HudMath.coins(n * k) })
			if k * 4 >= ticks + 1 then
				ticks += 1
				sound("Coins", 0, { pitch = 1 + ticks * 0.06 })
			end
			if k >= 1 then
				break
			end
			task.wait()
		end
	end)
	-- then it flies into the coin counter
	task.delay(ST.hold, function()
		if not holder.Parent then
			return
		end
		local target = UDim2.fromScale(0.1, 0.08)
		local hg = hudGui
		local coinsPanel = hg and hg:FindFirstChild("Coins")
		if coinsPanel and coinsPanel:IsA("GuiObject") then
			local inset = Vector2.zero
			pcall(function()
				inset = GuiService:GetGuiInset()
			end)
			local c = coinsPanel.AbsolutePosition + coinsPanel.AbsoluteSize / 2 + inset
			target = UDim2.fromOffset(c.X, c.Y)
		end
		TweenService:Create(holder, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target, Rotation = -30 }):Play()
		TweenService:Create(hs, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.12 }):Play()
		task.delay(0.36, function()
			holder:Destroy()
			if coinsPanel and coinsPanel:IsA("GuiObject") then
				Style.pop(coinsPanel, 1.3)
			end
			sound("Coins", 0, { pitch = 1.3 })
		end)
	end)
end

-- when to play: after the letter's own coins land (goods first) or after the sale ends (letter first)
local function celebrate(d: any)
	local coins = tonumber(d.coins) or 0
	local uid = d.uid
	lastPlay = os.clock() -- counts as recent from now: Trade's SOLD banner stands aside for the stamp
	local got = os.clock()
	task.spawn(function()
		task.wait(0.3) -- goods first: the server sends this BEFORE the letter's own "delivered" (same uid)
		local at = if uid ~= nil then delivered[uid] else nil
		if at and at >= got and not landed[uid] then
			local t0 = os.clock()
			while not landed[uid] and os.clock() - t0 < 7 do
				task.wait(0.1)
			end
		else
			local t0 = os.clock()
			while saleOpen and os.clock() - lastSold < 1.2 and os.clock() - t0 < 3 do
				task.wait(0.1)
			end
		end
		Full.play(coins)
	end)
end

function Full.Start(gui: ScreenGui)
	hudGui = gui
	Ctx.on("cargo", function(d: any)
		cargo = TradeMath.cargo(d.cargo)
	end)
	Ctx.on("delivered", function(d: any)
		if d.uid ~= nil then
			delivered[d.uid] = os.clock()
		end
		local v = refresh()
		if v and v.town == d.town then
			local paid = false
			for _, ln in (d.lines or {}) do
				if type(ln) == "table" and ln.key == "Full" then
					paid = true
				end
			end
			table.insert(v.letters, { uid = d.uid, t = Ctx.now(), paid = paid })
		end
	end)
	Ctx.on("deliveryLanded", function(d: any)
		if d.uid ~= nil then
			landed[d.uid] = true
		end
	end)
	local function sale(w: number)
		local v = refresh()
		local pad = Ctx.str("PerchAt")
		if v and string.sub(pad, 1, #v.town + 1) == v.town .. "." then
			table.insert(v.sales, { t = Ctx.now(), w = w })
		end
	end
	Ctx.on("sold", function(d: any)
		lastSold = os.clock()
		saleOpen = true
		sale(weightOf(d.good))
	end)
	Ctx.on("soldDone", function()
		saleOpen = false
	end)
	Ctx.on("order", function(d: any)
		if type(d) == "table" and d.what == "delivered" then
			sale((tonumber(d.qty) or 0) * weightOf(workspace:GetAttribute("OrderGood")))
		end
	end)
	Ctx.on("fullDelivery", function(d: any)
		local v = visit
		if v then
			for _, l in v.letters do
				if l.uid == d.uid then
					l.paid = true
				end
			end
		end
		celebrate(d)
	end)
end

return Full
