--!strict
--[[
	UI/Hud: the always-on HUD panels for U1 (style.md "UI look"; every one a HudSlots slot):
	  Coins      coin glyph + FredokaOne number (attr KitCoins); counts up, pops and floats "+n" on a gain
	  Tubes      the leg-tube slots (attr Tubes "10"): a Cream envelope with a SealRed seal when a letter is inside
	  Load       mini tower glyph + "12/22" + a fill bar (attrs Load, Cap); FULL when full; pops on change
	  Stamina    the climb bar over the flight buttons (Control's Pilot.stamina); PUFFED! when empty; fades when full
	  Status     the chips row: SAFE / HIGH SKY / LOW SKY (from your real position via Shared/Sky, instant), the letter's
	             par ("On time: 23s" / "Late: no tip"), PUFFED!, DIZZY, RUFFLED, FLEDGLING (high sky only, where it
	             matters), ON THE WAY + (from the Compass) or SAME TOWN: x2! (UI/Full: your letter's town buys your
	             goods), Homing... (HomingUntil). The row shrinks its text to fit (phones). Under it ONE short line:
	             the Market Flash countdown while one runs (CoinGold), else what to do next (Content.Hints via
	             HudMath.objective + UI/Full: FULL DELIVERY steps, "FILL Crusts FOR Millwhistle!", deliver / sell / buy).
	             Hidden while perched: the Perch panel (UI/Trade) takes the same spot.
	  The coin counter waits for a delivery's coins to land at your bird (DeliveryView "deliveryLanded", max 7 s).
	Hud.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	Hud.setOnTheWay(on: boolean)        the Compass lights the ON THE WAY + chip
	Hud.setPerched(on: boolean)         UI/Trade hides Status while its panel shows
	Hud.setLineProvider(fn)             UI/Mail: fn() -> ("Par" | "ParMissed" | nil, secs?) for the par chip
	Hud.envelopes: { Frame }            the tube envelopes (UI/Mail decorates them)
]]
local Players = (require(script.Parent.Ctx) :: any).Players
local RunService = (require(script.Parent.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)
local TradeMath = require(script.Parent.TradeMath)

local Hud = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors
local H = UI.Hud

local onTheWay = false
function Hud.setOnTheWay(on: boolean)
	onTheWay = on
end

local perched = false
function Hud.setPerched(on: boolean)
	perched = on
end

-- UI/Mail: the par chip while you carry a letter ("On time: 23s" / "Late: no tip")
local lineFn: (() -> (string?, number?))? = nil
function Hud.setLineProvider(fn: () -> (string?, number?))
	lineFn = fn
end

-- the tube envelopes (UI/Mail adds the destination stripes and taps)
Hud.envelopes = {} :: { Frame }

local SkyMod: any = false
local function sky(): any
	if SkyMod == false then
		local ok, m = pcall(function()
			return require(Ctx.Shared:WaitForChild("Sky", 5) :: any)
		end)
		SkyMod = if ok and type(m) == "table" then m else nil
	end
	return SkyMod
end

local function myRoot(): BasePart?
	local Pilot = Ctx.control("Pilot")
	local r = if Pilot then Ctx.ctl("Pilot", "root") else nil
	if r and r:IsA("BasePart") then
		return r
	end
	local ch = Players.LocalPlayer.Character
	local h = ch and ch:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

-- the chip colours: safety chips SproutGreen, HIGH SKY white with an Ink edge (danger language), LOW SKY Cream
local CHIP: { [string]: { bg: Color3, text: Color3 } } = {
	Safe = { bg = H.Chips.Safe, text = H.Chips.Text },
	HighSky = { bg = C.White, text = C.Ink },
	LowSky = { bg = C.Cream, text = C.Ink },
	Puffed = { bg = C.White, text = C.Ink },
	Dizzy = { bg = C.Cheese, text = C.Ink },
	Ruffled = { bg = H.Chips.Ruffled, text = H.Chips.Text },
	Fledgling = { bg = H.Chips.Fledgling, text = H.Chips.Text },
	OnTheWay = { bg = Theme.Markers.OnTheWay.Color, text = Theme.Markers.OnTheWay.Text },
	OnTheWayFull = { bg = H.Coins, text = C.Ink },
	Par = { bg = C.Cream, text = C.Ink },
	ParMissed = { bg = C.Cream, text = UI.TextDim },
	Homing = { bg = Theme.UI.HomeButton.Stroke, text = C.Ink },
}

local function envelope(parent: Instance, i: number): Frame
	local e = Instance.new("Frame")
	e.Name = "Tube" .. i
	e.BackgroundColor3 = Theme.Mail.Envelope
	e.Size = UDim2.fromScale(0.26, 0.78)
	e.Position = UDim2.fromScale(0.04 + (i - 1) * 0.31, 0.5)
	e.AnchorPoint = Vector2.new(0, 0.5)
	e.ZIndex = 3
	Style.round(e, 0.18)
	Style.stroke(e, C.Ink, 2)
	-- the flap: a V of two thin Ink bars
	for _, s in { -1, 1 } do
		local f = Instance.new("Frame")
		f.Name = "Flap"
		f.BackgroundColor3 = C.Ink
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.new(0.56, 0, 0, 2)
		f.Position = UDim2.fromScale(0.5 + s * 0.22, 0.32)
		f.Rotation = s * 28
		f.ZIndex = 4
		f.Parent = e
	end
	local seal = Instance.new("Frame")
	seal.Name = "Seal"
	seal.BackgroundColor3 = Theme.Mail.Seal
	seal.AnchorPoint = Vector2.new(0.5, 0.5)
	seal.Position = UDim2.fromScale(0.5, 0.55)
	seal.Size = UDim2.fromScale(0.34, 0.34)
	seal.ZIndex = 5
	Style.round(seal, 0.5)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = seal
	seal.Parent = e
	e.Parent = parent
	return e
end

local function bar(parent: Instance, name: string, color: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Name = name
	back.BackgroundColor3 = C.Ink
	back.BackgroundTransparency = 0.55
	back.BorderSizePixel = 0
	back.ZIndex = 2
	Style.round(back, 0.5)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 3
	Style.round(fill, 0.5)
	fill.Parent = back
	back.Parent = parent
	return back, fill
end

function Hud.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	local player = Players.LocalPlayer

	------------------------------------------------------------------ Coins
	local coins = Style.panel(gui, "Coins")
	bind(coins, "Coins")
	Style.coin(coins, UDim2.fromScale(0, 0.7), UDim2.new(0, 8, 0.5, 0))
	local coinText = Style.text(coins, "Amount", "0", {
		size = UDim2.new(1, -60, 0.8, 0),
		pos = UDim2.new(0, 52, 0.1, 0),
		align = Enum.TextXAlignment.Left,
		color = C.Ink,
		max = H.CoinsSize,
	})
	local shown = Ctx.num("KitCoins", 0)
	local wanted = shown
	coinText.Text = HudMath.coins(shown)
	-- a delivery's coins fly from the window to your bird first: the counter waits for them (max 7 s)
	local holdUntil = 0
	local held = 0
	local function gain(n: number)
		Style.pop(coins, 1.12)
		local ok, Feedback = pcall(function()
			return require(Ctx.Lib.Kit.UI.Feedback) :: any
		end)
		if ok and Feedback and Feedback.screen then
			pcall(Feedback.floatAt, coinText, "+" .. HudMath.coins(n), H.Coins, 30)
		end
	end
	local function release()
		holdUntil = 0
		if held > 0 then
			gain(held)
			held = 0
		end
	end
	local function onCoins()
		local v = Ctx.num("KitCoins", 0)
		if v > wanted then
			if os.clock() < holdUntil then
				held += v - wanted
			else
				gain(v - wanted)
			end
		end
		wanted = v
	end
	player:GetAttributeChangedSignal("KitCoins"):Connect(onCoins)
	Ctx.on("delivered", function(d: any)
		if (tonumber(d.coins) or 0) > 0 then
			holdUntil = os.clock() + 7
		end
	end)
	Ctx.on("deliveryLanded", function()
		release()
	end)

	------------------------------------------------------------------ Tubes
	local tubes = Instance.new("Frame")
	tubes.Name = "Tubes"
	tubes.BackgroundTransparency = 1
	tubes.Parent = gui
	bind(tubes, "Tubes")
	local envs: { Frame } = {}
	for i = 1, 3 do
		envs[i] = envelope(tubes, i)
	end
	Hud.envelopes = envs
	local lastTubes = "?"
	local function onTubes()
		local s = Ctx.str("Tubes")
		if s == lastTubes then
			return
		end
		local before = HudMath.tubes(lastTubes)
		lastTubes = s
		local t = HudMath.tubes(s)
		for i, e in envs do
			e.Visible = i <= math.max(1, #t)
			local full = t[i] == true
			local seal = e:FindFirstChild("Seal") :: Frame?
			if seal then
				seal.Visible = full
			end
			e.BackgroundTransparency = if full then 0 else 0.55
			if full and before[i] ~= true then
				Style.pop(e, 1.3)
			end
		end
	end
	player:GetAttributeChangedSignal("Tubes"):Connect(onTubes)
	onTubes()

	------------------------------------------------------------------ Load
	local load = Style.panel(gui, "Load")
	bind(load, "Load")
	-- mini tower glyph: 3 stacked crates
	local glyph = Instance.new("Frame")
	glyph.Name = "TowerGlyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.new(0, 26, 0.8, 0)
	glyph.Position = UDim2.new(0, 10, 0.1, 0)
	glyph.ZIndex = 3
	glyph.Parent = load
	for i = 1, 3 do
		local b = Instance.new("Frame")
		b.Name = "Crate" .. i
		b.BackgroundColor3 = (Theme.Goods[Theme.GoodsOrder[i]] or Theme.Goods.Crusts).Crate
		b.Size = UDim2.fromScale(0.86, 0.3)
		b.Position = UDim2.fromScale(0.07 + (if i == 2 then 0.06 else 0), 1 - i * 0.32)
		b.ZIndex = 3
		Style.round(b, 0.15)
		Style.stroke(b, C.Ink, 1.5)
		b.Parent = glyph
	end
	local loadText = Style.text(load, "Amount", "0/0", {
		size = UDim2.new(1, -52, 0.6, 0),
		pos = UDim2.new(0, 44, 0.04, 0),
		align = Enum.TextXAlignment.Left,
		max = 28,
	})
	local loadBack, loadFill = bar(load, "Bar", H.Load.Fill)
	loadBack.Size = UDim2.new(1, -56, 0.2, 0)
	loadBack.Position = UDim2.new(0, 44, 0.68, 0)
	local lastLoad = -1
	local function onLoad()
		local n, cap = Ctx.num("Load", 0), Ctx.num("Cap", 0)
		local f = HudMath.fill(n, cap)
		local full = cap > 0 and n >= cap
		loadText.Text = if full then Content.Hud.Full .. " " .. Ctx.fmt(Content.Hud.Load, { n = n, cap = cap })
			else Ctx.fmt(Content.Hud.Load, { n = n, cap = cap })
		TweenService:Create(loadFill, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromScale(math.max(f, 0.001), 1) }):Play()
		loadFill.BackgroundColor3 = if full then H.Load.Full else H.Load.Fill
		if lastLoad >= 0 and n ~= lastLoad then
			Style.pop(load, if n > lastLoad then 1.1 else 0.9)
		end
		lastLoad = n
	end
	player:GetAttributeChangedSignal("Load"):Connect(onLoad)
	player:GetAttributeChangedSignal("Cap"):Connect(onLoad)
	onLoad()

	------------------------------------------------------------------ Stamina
	local stam = Instance.new("Frame")
	stam.Name = "Stamina"
	stam.BackgroundTransparency = 1
	stam.Parent = gui
	bind(stam, "Stamina")
	local stBack, stFill = bar(stam, "Bar", C.DashCyan)
	stBack.Size = UDim2.fromScale(1, 1)
	Style.stroke(stBack, C.Ink, 2)
	local stLabel = Style.text(stBack, "Label", Content.Hud.Stamina, { body = true, max = 14, z = 4 })
	Style.worldText(stLabel)
	local stAlpha = 0

	------------------------------------------------------------------ Chips
	local status = Instance.new("Frame")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Parent = gui
	bind(status, "Status")
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.fromScale(1, 0.48)
	chips.Parent = status
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = chips
	local chipFrames: { [string]: Frame } = {}
	local function chip(key: string): Frame
		local f = chipFrames[key]
		if f then
			return f
		end
		local col = CHIP[key] or CHIP.LowSky
		local n = Style.panel(chips, key, { color = col.bg, transparency = 0, round = 0.5, thick = 2, shadow = false })
		n.AutomaticSize = Enum.AutomaticSize.X
		n.Size = UDim2.fromScale(0, 1)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = n
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.BackgroundTransparency = 1
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.Font = UI.Font
		l.TextColor3 = col.text
		l.TextSize = UI.TextSizes.Small
		l.Text = Content.Hud[key] or key
		l.ZIndex = 3
		l.Parent = n
		n.Visible = false
		chipFrames[key] = n
		return n
	end
	local shownChips: { [string]: boolean } = {}

	------------------------------------------------------------------ Objective
	local obj = Instance.new("Frame")
	obj.Name = "Objective"
	obj.BackgroundTransparency = 1
	obj.Position = UDim2.fromScale(0, 0.56)
	obj.Size = UDim2.fromScale(1, 0.44)
	obj.Parent = status
	local objText = Style.text(obj, "Text", "", { max = 22 })
	Style.worldText(objText)
	local lastObj = ""
	local chipSize = UI.TextSizes.Small
	local fullHinted = false
	local FullMod: any = false
	local function fullHud(): { [string]: any }
		if FullMod == false then
			local okF, m = pcall(function()
				return require(script.Parent.Full) :: any
			end)
			FullMod = if okF and type(m) == "table" then m else nil
		end
		if FullMod then
			local okH, r = pcall(FullMod.hud)
			if okH and type(r) == "table" then
				return r
			end
		end
		return {}
	end

	------------------------------------------------------------------ per frame (cheap: text only on change)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(function()
			-- coins count up toward the server value
			if holdUntil > 0 and os.clock() >= holdUntil then
				release()
			end
			if shown ~= wanted and os.clock() >= holdUntil then
				local step = math.max(1, math.abs(wanted - shown) * math.min(1, dt * 8))
				shown = if shown < wanted then math.min(wanted, shown + step) else math.max(wanted, shown - step)
				coinText.Text = HudMath.coins(shown)
			end
			-- stamina every frame (smooth)
			local Pilot = Ctx.control("Pilot")
			-- pcall: a Control error must never stop the whole HUD loop (the smoke test caught this)
			local st: any = nil
			if Pilot and type(Pilot.stamina) == "function" then
				local okS, v = pcall(Pilot.stamina)
				st = if okS then v else nil
			end
			local frac, puffed = 1, false
			if type(st) == "table" then
				frac = math.clamp((tonumber(st.value) or 0) / math.max(1, tonumber(st.max) or 1), 0, 1)
				puffed = st.puffed == true
			end
			stFill.Size = UDim2.fromScale(math.max(frac, 0.001), 1)
			stFill.BackgroundColor3 = if puffed then C.White else C.DashCyan
			stLabel.Text = if puffed then Content.Hud.Puffed else Content.Hud.Stamina
			local wantA = if frac >= 0.999 and not puffed then 0.7 else 0
			stAlpha += (wantA - stAlpha) * math.min(1, dt * 4)
			stBack.BackgroundTransparency = 0.55 + stAlpha * 0.45
			stFill.BackgroundTransparency = stAlpha
			stLabel.TextTransparency = stAlpha
			stLabel.TextStrokeTransparency = stAlpha
			-- chips + objective at 10 Hz
			acc += dt
			if acc < 0.1 then
				return
			end
			acc = 0
			local now = Ctx.now()
			local zone = Ctx.str("Zone")
			local root = myRoot()
			local S = sky()
			if root and S and type(S.zone) == "function" then
				local okZ, z = pcall(S.zone, root.Position)
				if okZ and type(z) == "string" then
					zone = z
				end
			end
			local parKey, parSecs = nil, nil
			if lineFn then
				local okL, k2, s2 = pcall(lineFn :: any)
				if okL and (k2 == "Par" or k2 == "ParMissed") then
					parKey, parSecs = k2, tonumber(s2)
				end
			end
			local fh = fullHud()
			local keys = HudMath.chips({
				zone = zone,
				par = parKey,
				full = fh.match ~= nil,
				puffed = puffed,
				dizzy = Ctx.num("DizzyUntil", 0) > now,
				ruffled = Ctx.num("RuffledUntil", 0) > now,
				fledgling = Ctx.attr("Fledgling") == true,
				onTheWay = onTheWay,
				homing = Ctx.num("HomingUntil", 0) > now,
			})
			local want: { [string]: number } = {}
			for i, k in keys do
				want[k] = i
			end
			for k in CHIP do
				local f = chip(k)
				local on = want[k] ~= nil
				if on then
					f.LayoutOrder = want[k]
				end
				if on ~= (shownChips[k] == true) then
					shownChips[k] = on
					f.Visible = on
					if on then
						Style.pop(f, 1.25)
					end
				end
			end
			-- the par chip's live text; the last 10 s tick with a pop
			local pf = chipFrames.Par
			local pl = pf and pf:FindFirstChild("Text") :: TextLabel?
			if pf and pl and parKey == "Par" and parSecs then
				local t = Ctx.fmt(Content.Hud.Par, { secs = parSecs })
				if pl.Text ~= t then
					pl.Text = t
					if parSecs <= 10 then
						Style.pop(pf, 1.12)
					end
				end
			end
			-- the first SAME TOWN: x2! explains FULL DELIVERY once (Guide shows it as a hint card)
			if fh.match and not fullHinted then
				fullHinted = true
				Ctx.emit("hint", { id = "Full" })
			end
			-- phones: the row shrinks its text until it fits (then drops the plain LOW SKY chip)
			local cw, aw = list.AbsoluteContentSize.X, chips.AbsoluteSize.X
			if aw > 0 then
				local want2 = chipSize
				if cw > aw and chipSize > 13 then
					want2 = chipSize - 1
				elseif cw < aw * 0.85 and chipSize < UI.TextSizes.Small then
					want2 = chipSize + 1
				end
				if want2 ~= chipSize then
					chipSize = want2
					for _, f in chipFrames do
						local tl = f:FindFirstChild("Text")
						if tl and tl:IsA("TextLabel") then
							tl.TextSize = chipSize
						end
					end
				end
				local low = chipFrames.LowSky
				if low and shownChips.LowSky and cw > aw and chipSize <= 13 then
					low.Visible = false
				end
			end
			status.Visible = not perched
			-- the Market Flash countdown wins the line while it runs
			local fl = TradeMath.flash(function(k: string): any
				return workspace:GetAttribute(k)
			end, now)
			local key: string
			local text: string
			if fl then
				key = "flash:" .. fl.id
				local tn = (Content.Towns[fl.town] and Content.Towns[fl.town].Name) or fl.town
				local gn = (Content.Goods[fl.good] and Content.Goods[fl.good].Name) or fl.good
				text = Ctx.fmt(Content.Toasts.FlashStart, { town = tn, good = gn }) .. "  " .. TradeMath.clock(fl.left)
			else
				local params: any
				key, params = HudMath.objective({
					tubes = Ctx.str("Tubes"),
					load = Ctx.num("Load", 0),
					perch = Ctx.str("PerchAt"),
					full = fh.full,
					stock = fh.stock,
				})
				local UIS = game:GetService("UserInputService")
				local keyboard = UIS.KeyboardEnabled and not UIS.TouchEnabled
				local tpl = (if keyboard and key == "Buy" then Content.Hints.BuyKeyboard else nil) or Content.Hints[key] or ""
				if type(params) == "table" then
					text = Ctx.fmt(tpl, {
						good = (Content.Goods[params.good] and Content.Goods[params.good].Name) or tostring(params.good),
						town = (Content.Towns[params.town] and Content.Towns[params.town].Name) or tostring(params.town),
					})
					key = key .. ":" .. tostring(params.good) .. tostring(params.town)
				else
					text = tpl
				end
			end
			objText.Text = text
			local fullLine = key == "FullSell" or key == "FullMail"
			objText.TextColor3 = if fl or fullLine then H.Coins else UI.TextOnWorld
			if key ~= lastObj then
				lastObj = key
				Style.pop(obj, 1.1)
			end
		end)
		if not ok then
			Ctx.warnOnce("Hud", err)
		end
	end)
end

return Hud
