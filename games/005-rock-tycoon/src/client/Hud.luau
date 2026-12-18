--!strict
--[[
	Hud (client, Rock Tycoon): the always-on HUD. Every element is a Kit HudLayout slot (HudSlots, one table).
	- money      the Cash pill (KitCoins; rolls up, pops and flashes green when cash lands; coins from the slam fly in)
	- objective  the guide step (Content.Guide, "3/15  Buy the ROCK TANK!") or, after the guide, the next goal
	             (GameState.goal -> Content.NextGoal); tapping it re-points the guide arrow
	- stats      three rows with colour icons: rock tank x/N, ball platform x/N, balls carried (tooltips on tap)
	- map        Kit ProgressMap: the 6 areas (locked ones show their gate price), YOU = areas opened
	- drop       DROP: hold = Pour(true), release = Pour(false); hold E / R2 too. Shown on the ledge with balls.
	- skip       SKIP CAM while the Fall Cam is on
	(pack = Backpack, mine = Mining; both bind their own slots through Hud.slot)
	Toasts: GameEvent Toast { key, params } (Content path) and PadDenied / Grabbed / SafetyNet lines.

	Hud.Start()
	Hud.screen: ScreenGui            Hud.slot(gui, name)   place a frame in a HudSlots slot
	Hud.objective: TextButton?       Hud.dropButton: GuiObject?
	Hud.inputLabel(kind): string     Content.Input[kind] for the last input type (Touch / Keyboard / Gamepad)
	Hud.guideStep(s): string?        the step shown: GameState.guide, but "grab2" stays "wait" (mine while it smelts)
	                                 until the platform holds 3 balls (or its cap) or nothing more is coming
	Hud.effectiveStep(guide, platform, cap, busy): string?   PURE (QA)
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Belt = require(script.Parent.Belt)
local HudSlots = require(script.Parent.HudSlots)
local Drop = require(script.Parent.Fall.Drop)
local Audio = require(script.Parent.Fall.Audio)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
local ProgressMap = require(KitUI:WaitForChild("ProgressMap")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Hud = {}
Hud.screen = nil :: ScreenGui?
Hud.objective = nil :: TextButton?
Hud.dropButton = nil :: GuiObject?

function Hud.slot(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local lastInput = "Keyboard"
function Hud.inputLabel(kind: string): string
	local t = Content.Input[kind]
	if type(t) ~= "table" then
		return ""
	end
	return t[lastInput] or t.Keyboard or ""
end

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UI.Radius)
	c.Parent = f
end

local function stroke(f: GuiObject, color: Color3?, th: number?, tr: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or UI.StrokeColor
	s.Thickness = th or UI.StrokeThickness
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

local function label(parent: Instance, text: string, max: number, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or UI.Font
	l.Text = text
	l.TextColor3 = color or C.Flash
	l.TextScaled = true
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = max
	c.Parent = l
	l.Parent = parent
	return l
end

local function panel(name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency
	f.BorderSizePixel = 0
	corner(f)
	stroke(f)
	f.Parent = Hud.screen
	return f
end

-- Money ---------------------------------------------------------------------------------------------------------------
local moneyShown = 0
local moneyTarget = 0

local function coins(): number
	local v = LocalPlayer:GetAttribute("KitCoins")
	return if type(v) == "number" then v else 0
end

local function buildMoney()
	local f = panel("Money")
	f.BackgroundColor3 = C.Board
	local s = f:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color = UI.ValueStroke
	end
	local icon = Instance.new("Frame")
	icon.Name = "Coin"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 10, 0.5, 0)
	icon.Size = UDim2.new(0.62, 0, 0.62, 0)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.BackgroundColor3 = C.Gold
	corner(icon, 999)
	stroke(icon, C.Flash, 2, 0.3)
	icon.Parent = f
	local d = label(icon, "$", 30, C.Board)
	d.TextStrokeTransparency = 1
	d.Size = UDim2.fromScale(1, 1)
	local l = label(f, "$0", 44, C.Gold)
	l.Name = "Value"
	l.Position = UDim2.new(0, 0, 0, 2)
	l.Size = UDim2.new(1, -8, 1, -4)
	l.TextXAlignment = Enum.TextXAlignment.Right
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 56)
	pad.Parent = l
	Ctx.moneyGui = f
	Hud.slot(f, "money")
	Tooltip.attach(f, function()
		return Content.Kit.Currency, FallMath.fill(Content.Hud.RebirthBar, Format.short(coins()))
	end)
	moneyTarget = coins()
	moneyShown = moneyTarget
	l.Text = FallMath.fill(Content.Hud.Money, Format.short(moneyShown))
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		local v = coins()
		if v > moneyTarget then
			HudKit.pop(f, 1.08)
			local flash = l.TextColor3
			l.TextColor3 = C.Buy
			task.delay(0.35, function()
				l.TextColor3 = flash
			end)
		end
		moneyTarget = v
	end)
	RunService.RenderStepped:Connect(function(dt)
		if moneyShown ~= moneyTarget then
			local diff = moneyTarget - moneyShown
			local stepAmt = math.max(math.abs(diff) * math.min(1, dt * 8), 1)
			if math.abs(diff) <= stepAmt then
				moneyShown = moneyTarget
			else
				moneyShown += math.sign(diff) * stepAmt
			end
			l.Text = FallMath.fill(Content.Hud.Money, Format.short(math.floor(moneyShown + 0.5)))
		end
	end)
	Ctx.on("CashArrive", function()
		HudKit.pop(f, 1.2)
		Audio.play("CoinRoll", 1.2, 0.4)
	end)
end

-- Objective -----------------------------------------------------------------------------------------------------------
local GUIDE_ORDER = { "grab", "drop", "pick1", "tank", "furnace", "mine", "load", "wait", "grab2", "drop2", "gate1", "fill", "pack5", "next", "area1", "mineIron" }
local GUIDE_TEXT = {
	grab = "GrabBalls", drop = "Drop", pick1 = "BuyPickaxe", tank = "BuyTank", furnace = "BuyFurnace", mine = "Mine",
	load = "Load", wait = "Wait", grab2 = "Grab", drop2 = "DropAgain", gate1 = "BuyGate", fill = "FillPack",
	pack5 = "BuyBackpack", next = "BuyNext", area1 = "BuyBridge", mineIron = "MineIron", done = "Done",
}
Hud.GuideOrder = GUIDE_ORDER

-- review F3: keep the player mining while the furnace works; "grab" only once there are 3 balls worth the walk
local GRAB_AT = 3

function Hud.effectiveStep(guide: string?, platform: number, cap: number, busy: boolean): string?
	local need = if cap > 0 then math.min(GRAB_AT, cap) else GRAB_AT
	if guide == "grab2" and busy and platform < need then
		return "wait"
	end
	return guide
end

function Hud.guideStep(s: any): string?
	if type(s) ~= "table" or type(s.guide) ~= "string" then
		return nil
	end
	if s.guide ~= "grab2" then
		return s.guide
	end
	local platform = tonumber(workspace:GetAttribute("PlatformCount")) or 0
	local cap = tonumber(workspace:GetAttribute("PlatformCap"))
		or (type(s.derived) == "table" and tonumber(s.derived.platform))
		or GRAB_AT
	local tank = tonumber(workspace:GetAttribute("TankCount")) or (type(s.tank) == "table" and #s.tank or 0)
	local ok, belt = pcall(Belt.count)
	local busy = tank > 0 or (ok and type(belt) == "number" and belt > 0)
	return Hud.effectiveStep(s.guide, platform, cap, busy)
end

local function padName(id: string?): string
	local p = id and Content.Pads[id]
	return if type(p) == "table" and type(p.Name) == "string" then p.Name else tostring(id or "")
end

local function areaName(id: string?): string
	local a = id and Content.Areas[id]
	return if type(a) == "table" and type(a.Name) == "string" then a.Name else tostring(id or "")
end

function Hud.goalText(goal: any): string?
	if type(goal) ~= "table" then
		return nil
	end
	local kind = string.lower(tostring(goal.kind or ""))
	local NG = Content.NextGoal
	local target = tonumber(goal.target) or 0
	local progress = tonumber(goal.progress) or 0
	if kind == "buynow" or kind == "buy" or kind == "afford" then
		return FallMath.fill(NG.BuyNow, string.upper(padName(goal.id)))
	elseif kind == "save" or kind == "pad" then
		return FallMath.fill(NG.Save, { Format.short(math.max(0, target - progress)), padName(goal.id) })
	elseif kind == "area" then
		local pad = Content.Pads[goal.id or ""]
		local name = if type(pad) == "table" then pad.Name else areaName(goal.id)
		return FallMath.fill(NG.Area, { Format.short(target), name })
	elseif kind == "mine" then
		return FallMath.fill(NG.Mine, padName(goal.id))
	elseif kind == "rebirth" then
		return FallMath.fill(NG.Rebirth, { Format.short(progress), Format.short(target) })
	elseif kind == "best" then
		return FallMath.fill(NG.Best, Format.short(target))
	end
	return nil
end

function Hud.guideText(step: string?): string?
	if type(step) ~= "string" or step == "" or step == "done" then
		return nil
	end
	local key = GUIDE_TEXT[step]
	local line = key and Content.Guide[key]
	if type(line) ~= "string" then
		return nil
	end
	local i = table.find(GUIDE_ORDER, step)
	if i then
		return FallMath.fill(Content.Guide.Progress, { i, #GUIDE_ORDER, line })
	end
	return line
end

local objLabel: TextLabel? = nil
local lastObj = ""

local function refreshObjective()
	local b = Hud.objective
	local l = objLabel
	if not b or not l then
		return
	end
	local s = Ctx.state
	local text: string? = nil
	if type(s) == "table" then
		text = Hud.guideText(Hud.guideStep(s)) or Hud.goalText(s.goal)
	end
	b.Visible = text ~= nil
	if text and text ~= lastObj then
		lastObj = text
		l.Text = text
		HudKit.pop(b, 1.06)
	end
end

local function buildObjective()
	local b = Instance.new("TextButton")
	b.Name = "Objective"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = C.Board
	b.BackgroundTransparency = 0.2
	corner(b, 22)
	stroke(b, C.Gold, 2, 0.2)
	b.Visible = false
	b.Parent = Hud.screen
	local l = label(b, "", 26, C.Flash)
	l.Size = UDim2.new(1, -16, 1, -6)
	l.Position = UDim2.fromOffset(8, 3)
	objLabel = l
	Hud.objective = b
	Hud.slot(b, "objective")
	b.Activated:Connect(function()
		Ctx.emit("ObjectiveTapped")
	end)
	Ctx.on("State", refreshObjective)
	-- the wait -> grab switch follows the platform count between State pushes
	workspace:GetAttributeChangedSignal("PlatformCount"):Connect(refreshObjective)
	workspace:GetAttributeChangedSignal("TankCount"):Connect(refreshObjective)
end

-- Areas: totals, rocks left, the area in focus ------------------------------------------------------------------------
local AREA_ORDER = { "edge", "quarry", "cave", "magma", "diamond" }
local zoneArea = "core"

function Hud.areaTotal(area: string): number
	local a = Ctx.Config.Areas and Ctx.Config.Areas[area]
	local n = 0
	if type(a) == "table" and type(a.veins) == "table" then
		for _, v in a.veins do
			n += tonumber(v.rocks) or 0
		end
	end
	return n
end

function Hud.areaLeft(area: string): number?
	local s = Ctx.state
	local l = type(s) == "table" and type(s.areasLeft) == "table" and s.areasLeft[area]
	return if type(l) == "number" then l else nil
end

-- the best tier still in the area (its icon colour)
function Hud.areaTier(area: string): string
	local a = Ctx.Config.Areas and Ctx.Config.Areas[area]
	local tier = "stone"
	if type(a) == "table" and type(a.veins) == "table" then
		for _, v in a.veins do
			if type(v.tier) == "string" then
				tier = v.tier
			end
		end
	end
	return tier
end

local function isOpen(area: string): boolean
	if area == "edge" then
		return true
	end
	local s = Ctx.state
	local d = type(s) == "table" and s.derived
	return type(d) == "table" and type(d.areas) == "table" and d.areas[area] == true
end

-- the area you stand in; on the plot, your newest open area that still has rocks (else the newest open one)
function Hud.focusArea(): string
	if zoneArea ~= "core" and table.find(AREA_ORDER, zoneArea) then
		return zoneArea
	end
	local newest, withRocks = "edge", nil
	for _, a in AREA_ORDER do
		if isOpen(a) then
			newest = a
			if (Hud.areaLeft(a) or 1) > 0 then
				withRocks = a
			end
		end
	end
	return withRocks or newest
end

-- "QUARRY: 200 rocks left" toasts at 25% and 10% left (once per area and threshold per session)
local warnedAt: { [string]: number } = {}
local function rockWarnings()
	for _, a in AREA_ORDER do
		local left = Hud.areaLeft(a)
		local total = Hud.areaTotal(a)
		if left and total > 0 and isOpen(a) then
			local frac = left / total
			local level = if left <= 0 then 3 elseif frac <= 0.10 then 2 elseif frac <= 0.25 then 1 else 0
			local prev = warnedAt[a]
			if prev == nil then
				warnedAt[a] = level -- the first State: no toast for what was already true
			elseif level > prev then
				warnedAt[a] = level
				local nm = Content.Areas[a]
				if type(nm) == "table" then
					local line = if level == 3
						then FallMath.fill(Content.Mining.AreaEmpty, nm.Name)
						else FallMath.fill(Content.Hud.AreaRocks, { string.upper(nm.Short), left })
					Feedback.toast(line, if level == 3 then "bad" else "gold", 4)
					Audio.play("Deny", 0.8, 0.3)
				end
			end
		end
	end
end

-- Stats (tank, platform, carry) ---------------------------------------------------------------------------------------
local function buildStats()
	local f = panel("Stats")
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 2)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = f
	local function row(order: number, color: Color3, round: boolean, tipTitle: string, tipBody: string): TextLabel
		local r = Instance.new("Frame")
		r.Name = "Row" .. order
		r.LayoutOrder = order
		r.BackgroundTransparency = 1
		r.Size = UDim2.new(1, 0, 0.24, 0)
		r.Parent = f
		local ic = Instance.new("Frame")
		ic.Name = "Icon"
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.fromScale(0, 0.5)
		ic.Size = UDim2.fromScale(0.8, 0.8)
		ic.SizeConstraint = Enum.SizeConstraint.RelativeYY
		ic.BackgroundColor3 = color
		corner(ic, if round then 999 else 4)
		stroke(ic, C.Flash, 1.5, 0.4)
		ic.Parent = r
		local l = label(r, "", 26, C.Flash)
		l.AnchorPoint = Vector2.new(1, 0)
		l.Position = UDim2.fromScale(1, 0)
		l.Size = UDim2.new(1, -34, 1, 0)
		l.TextXAlignment = Enum.TextXAlignment.Left
		Tooltip.attach(r, function()
			return tipTitle, tipBody
		end)
		return l
	end
	local tankL = row(1, Theme.Factory.Tank.Body, false, padName("tank"), Content.Tooltip.Tank)
	local platL = row(2, Theme.Platform.Rim, true, (string.split(Content.Signs.Platform, "\n"))[1], Content.Tooltip.Platform)
	local carryL = row(3, Theme.Balls.Starter.Color, true, Content.Buttons.Drop, Content.Guide.Drop)
	-- M1 gate #2: rocks left in the area you're in (or your newest open area while on the plot)
	local rocksL = row(4, Theme.Ores.Stone and Theme.Ores.Stone.Ore or C.Marble, false, Content.Areas.edge.Name, Content.Tooltip.Veins)
	local rocksIcon = (rocksL.Parent :: Instance):FindFirstChild("Icon") :: Frame?
	local function refreshRocks()
		local area = Hud.focusArea()
		local nm = Content.Areas[area]
		local left = Hud.areaLeft(area)
		if type(nm) ~= "table" or left == nil then
			rocksL.Text = ""
			return
		end
		local ok, line = pcall(string.format, Content.Hud.AreaRocks, nm.Short, left)
		rocksL.Text = if ok then line else ""
		rocksL.TextColor3 = if left <= 0 then C.Unaffordable elseif left <= Hud.areaTotal(area) * 0.1 then C.Gold else C.Flash
		local tier = Hud.areaTier(area)
		local look = Ctx.oreLook(tier)
		if rocksIcon then
			rocksIcon.BackgroundColor3 = look.Ore or C.Marble
		end
	end
	Ctx.on("State", refreshRocks)
	Ctx.on("Zone", refreshRocks)
	Hud.slot(f, "stats")
	local last = { t = -1, p = -1, c = -1 }
	local function refresh()
		local tc = tonumber(workspace:GetAttribute("TankCount")) or 0
		local tcap = tonumber(workspace:GetAttribute("TankCap")) or 0
		local pc = tonumber(workspace:GetAttribute("PlatformCount")) or 0
		local pcap = tonumber(workspace:GetAttribute("PlatformCap")) or 0
		local cc = tonumber(LocalPlayer:GetAttribute("Carry")) or 0
		tankL.Text = if tcap > 0 then FallMath.fill(Content.Signs.TankCount, { tc, tcap }) else "-"
		tankL.TextColor3 = if tcap > 0 and tc >= tcap then C.Unaffordable else C.Flash
		platL.Text = if pcap > 0 then FallMath.fill(Content.Signs.TankCount, { pc, pcap }) else tostring(pc)
		platL.TextColor3 = if pcap > 0 and pc >= pcap then C.Unaffordable else C.Flash
		carryL.Text = FallMath.fill(Content.Hud.Carry, cc)
		if tc ~= last.t and last.t >= 0 then
			HudKit.pop(tankL, 1.15)
		end
		if pc ~= last.p and last.p >= 0 then
			HudKit.pop(platL, 1.15)
		end
		if cc ~= last.c and last.c >= 0 then
			HudKit.pop(carryL, 1.15)
		end
		last.t, last.p, last.c = tc, pc, cc
	end
	for _, n in { "TankCount", "TankCap", "PlatformCount", "PlatformCap" } do
		workspace:GetAttributeChangedSignal(n):Connect(refresh)
	end
	LocalPlayer:GetAttributeChangedSignal("Carry"):Connect(refresh)
	refresh()
end

-- Progress map --------------------------------------------------------------------------------------------------------
local AREAS = { { "edge", nil }, { "quarry", "area1" }, { "cave", "area2" }, { "magma", "area3" }, { "diamond", "area4" }, { "elemental", "area5" } }

local function padPrice(id: string): number?
	for _, p in (Ctx.Config.Pads or {}) :: { any } do
		if type(p) == "table" and p.id == id and type(p.price) == "number" then
			return p.price
		end
	end
	return nil
end

local function areaOpen(s: any, id: string, pad: string?): boolean
	if not pad then
		return true
	end
	local d = type(s) == "table" and s.derived
	if type(d) == "table" and type(d.areas) == "table" and d.areas[id] ~= nil then
		return d.areas[id] == true
	end
	if type(s) == "table" and type(s.pads) == "table" then
		return table.find(s.pads, pad) ~= nil
	end
	return false
end

local function buildMap()
	local holder = Instance.new("Frame")
	holder.Name = "MapSlot"
	holder.BackgroundTransparency = 1
	holder.Parent = Hud.screen
	Hud.slot(holder, "map")
	local small = Widgets.small()
	local function ticks(): { any }
		local s = Ctx.state
		local out = {}
		for i, a in AREAS do
			local open = areaOpen(s, a[1], a[2])
			local price = a[2] and padPrice(a[2])
			local nm = Content.Areas[a[1]]
			local accentKey = ({ edge = "Edge", quarry = "Quarry", cave = "Crystal", magma = "Magma", diamond = "Diamond" })[a[1]]
			local acc = accentKey and Theme.Areas[accentKey] and Theme.Areas[accentKey].Accent or C.Gate
			local left = Hud.areaLeft(a[1])
			local short = if type(nm) == "table" then nm.Short else a[1]
			table.insert(out, {
				value = i,
				label = if small then "" elseif open and left and a[1] ~= "elemental" then short .. " " .. Format.short(left) else short,
				locked = not open,
				cost = if not open and price and not small then "$" .. Format.short(price) else nil,
				color = acc,
				id = a[1],
			})
		end
		return out
	end
	local okMap, map = pcall(ProgressMap.new, holder, {
		ticks = ticks(),
		min = 1,
		max = #AREAS,
		width = if small then 44 else 60,
		labelWidth = if small then 70 else 112,
		title = Content.ProgressMap.Top,
		others = false,
		value = function(_plr: Player): number?
			local s = Ctx.state
			local n = 1
			for i, a in AREAS do
				if areaOpen(s, a[1], a[2]) then
					n = i
				end
			end
			return n
		end,
		onTick = function(tk: any)
			local nm = Content.Areas[tk.id]
			if type(nm) == "table" then
				local lock = if tk.locked then FallMath.fill(Content.Areas.Locked, Format.short(padPrice(AREAS[tk.value][2] or "") or 0)) else Content.Areas.Owned
				local left = Hud.areaLeft(tk.id)
				local rocks = if left and tk.id ~= "elemental" then FallMath.fill(Content.Hud.AreaRocks, { nm.Short, left }) else nm.Tip
				Feedback.toast(nm.Name .. ": " .. lock .. "  " .. rocks, "info", 4)
			end
		end,
	}, Ctx.KitTheme)
	if not okMap or type(map) ~= "table" then
		Ctx.report("Hud.ProgressMap", map)
		return
	end
	map.frame.Size = UDim2.new(1, 0, 1, -24)
	map.frame.Position = UDim2.fromOffset(0, 22)
	local lastKey = ""
	Ctx.on("State", function()
		local t = ticks()
		local key = ""
		for _, tk in t do
			key ..= tostring(tk.locked) .. tostring(tk.label)
		end
		if key ~= lastKey then
			lastKey = key
			pcall(map.setTicks, t)
		end
		pcall(map.refresh)
	end)
end

-- Rebirth bar (from the Elemental Altar on) -------------------------------------------------------------------------
local function buildRebirthBar()
	local f = panel("RebirthBar")
	f.Visible = false
	local s0 = f:FindFirstChildOfClass("UIStroke")
	if s0 then
		s0.Thickness = 1.5
		s0.Color = Theme.Rebirth.Bar
	end
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Theme.Rebirth.Bar
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill)
	fill.Parent = f
	local l = label(f, "", 14, C.Flash)
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = 2
	Hud.slot(f, "rebirth")
	Tooltip.attach(f, function()
		return Content.Rebirth.Title, Content.Rebirth.Refills .. "\n" .. Content.Rebirth.Keeps
	end)
	local ready = false
	local function refresh()
		local s = Ctx.state
		local on = isOpen("elemental") or (type(s) == "table" and type(s.pads) == "table" and table.find(s.pads, "area5") ~= nil)
		f.Visible = on
		if not on then
			return
		end
		local rb = type(s) == "table" and s.rebirth
		local cost = (type(rb) == "table" and tonumber(rb.cost)) or 1e12
		local have = coins()
		local frac = math.clamp(have / math.max(cost, 1), 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		l.Text = if frac >= 1 then Content.Hud.RebirthReady else FallMath.fill(Content.Signs.RebirthCount, { Format.short(have), Format.short(cost) })
		if frac >= 1 and not ready then
			HudKit.pop(f, 1.3)
			Audio.play("Fanfare", 1.2, 0.4)
		end
		ready = frac >= 1
	end
	Ctx.on("State", refresh)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(refresh)
end

-- DROP ----------------------------------------------------------------------------------------------------------------
local dropHeld = false
local dropBtn: TextButton? = nil
local dropSub: TextLabel? = nil

local function onLedge(): boolean
	return LocalPlayer:GetAttribute("OnLedge") == true
end

local function carry(): number
	local v = LocalPlayer:GetAttribute("Carry")
	return if type(v) == "number" then v else 0
end

local function sendPour(on: boolean)
	if on == dropHeld then
		return
	end
	dropHeld = on
	Ctx.send("Pour", on)
	Ctx.emit("DropHeld", on)
	local b = dropBtn
	if b then
		TweenService:Create(b, TweenInfo.new(0.08), { Size = if on then UDim2.fromScale(0.9, 0.9) else UDim2.fromScale(1, 1) }):Play()
	end
end
Hud.sendPour = sendPour

local function buildDrop()
	local holder = Instance.new("Frame")
	holder.Name = "DropSlot"
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = Hud.screen
	Hud.slot(holder, "drop")
	local b = Instance.new("TextButton")
	b.Name = "Drop"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.Size = UDim2.fromScale(1, 1)
	b.BackgroundColor3 = C.Gold
	b.AutoButtonColor = false
	b.Text = ""
	corner(b, 999)
	stroke(b, C.Flash, 4, 0.2)
	b.Parent = holder
	local l = label(b, Content.Buttons.Drop, 40, C.Board)
	l.TextStrokeTransparency = 1
	l.Position = UDim2.fromScale(0.1, 0.22)
	l.Size = UDim2.fromScale(0.8, 0.36)
	local sub = label(b, "", 18, C.Board, UI.FontBody)
	sub.TextStrokeTransparency = 1
	sub.Position = UDim2.fromScale(0.15, 0.6)
	sub.Size = UDim2.fromScale(0.7, 0.2)
	dropSub = sub
	dropBtn = b
	Hud.dropButton = holder
	local stopPulse: (() -> ())? = nil
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			sendPour(true)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			sendPour(false)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local want = onLedge() and (carry() > 0 or LocalPlayer:GetAttribute("Pouring") == true or dropHeld)
		if want ~= holder.Visible then
			holder.Visible = want
			if want then
				HudKit.pop(b, 1.2)
				if not stopPulse then
					stopPulse = HudKit.pulse(b, C.Flash)
				end
			else
				if stopPulse then
					stopPulse()
					stopPulse = nil
				end
			end
		end
		if dropHeld and (not onLedge() or carry() <= 0) and LocalPlayer:GetAttribute("Pouring") ~= true then
			sendPour(false)
		end
		if dropSub then
			dropSub.Text = Hud.inputLabel("Drop")
		end
	end)
end

-- SKIP CAM ------------------------------------------------------------------------------------------------------------
local function buildSkip()
	local holder = Instance.new("Frame")
	holder.Name = "SkipSlot"
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = Hud.screen
	Hud.slot(holder, "skip")
	local b = Widgets.button(holder, Content.Buttons.SkipCam, function()
		Drop.skipCam()
	end, "Dark", { Size = UDim2.fromScale(1, 1) })
	b.Name = "SkipCam"
	Ctx.on("FallCam", function(on: boolean)
		holder.Visible = on
	end)
end

-- Toasts --------------------------------------------------------------------------------------------------------------
local function toastKind(key: string): string
	if string.find(key, "Full") or string.find(key, "Need") or string.find(key, "No") or string.find(key, "TooFar") then
		return "bad"
	end
	return "info"
end

local function listenToasts()
	Ctx.on("GE:Toast", function(p: any)
		if type(p) ~= "table" or type(p.key) ~= "string" then
			return
		end
		local text = Ctx.text(p.key, p.params)
		if text then
			Feedback.toast(text, p.kind or toastKind(p.key))
			if p.key == "Mining.PackFull" then
				Audio.play("BackpackFull", 1, 0.6)
			end
		end
	end)
	Ctx.on("GE:PadDenied", function(p: any)
		if type(p) ~= "table" then
			return
		end
		Audio.play("Deny", 1, 0.5)
		if p.reason == "funds" and tonumber(p.need) then
			Feedback.toast(FallMath.fill(Content.Pads.NotEnough, Format.short(tonumber(p.need) or 0)), "bad")
		elseif p.reason == "locked" then
			Feedback.toast(Content.Pads.Locked, "bad")
		end
	end)
	Ctx.on("GE:Grabbed", function(p: any)
		if type(p) == "table" and (tonumber(p.n) or 0) > 0 then
			Feedback.toast(FallMath.fill(Content.Mining.Grabbed, tonumber(p.n) or 0), "good")
		end
	end)
	-- TankLoaded / SafetyNet: the server sends only the events (no Toast), so the client toasts them once each
	Ctx.on("GE:TankLoaded", function(p: any)
		if type(p) ~= "table" then
			return
		end
		if (tonumber(p.n) or 0) > 0 then
			Feedback.toast(FallMath.fill(Content.Mining.TankLoaded, tonumber(p.n) or 0), "good")
			-- one TankLoad per rock going in (up to 5, staggered)
			for i = 1, math.min(5, tonumber(p.n) or 1) do
				task.delay((i - 1) * 0.09, function()
					Audio.play("TankLoad", 0.95 + i * 0.03, 0.5)
				end)
			end
		end
		if (tonumber(p.kept) or 0) > 0 then
			Feedback.toast(FallMath.fill(Content.Mining.TankFull, tonumber(p.kept) or 0), "bad")
		end
	end)
	Ctx.on("GE:SafetyNet", function()
		Feedback.toast(Content.SafetyNet.Toast, "gold", 4)
		Audio.play("Shimmer", 1, 0.6)
	end)
end

-- Input ---------------------------------------------------------------------------------------------------------------
local function trackInput()
	local function set(t: Enum.UserInputType)
		if t == Enum.UserInputType.Touch then
			lastInput = "Touch"
		elseif string.find(t.Name, "Gamepad") then
			lastInput = "Gamepad"
		elseif t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseMovement then
			lastInput = "Keyboard"
		end
	end
	set(UserInputService:GetLastInputType())
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		lastInput = "Touch"
	end
	UserInputService.LastInputTypeChanged:Connect(set)
	-- E / R2: on the ledge = DROP; elsewhere = MINE (Mining listens to "ActionKey")
	ContextActionService:BindAction("RTAction", function(_name, state, _input)
		if state ~= Enum.UserInputState.Begin and state ~= Enum.UserInputState.End and state ~= Enum.UserInputState.Cancel then
			return Enum.ContextActionResult.Pass
		end
		local on = state == Enum.UserInputState.Begin
		if onLedge() or (dropHeld and not on) then
			sendPour(on and carry() > 0)
			return Enum.ContextActionResult.Sink
		end
		Ctx.emit("ActionKey", on)
		return Enum.ContextActionResult.Pass -- ProximityPrompts (pad BuyPrompt) still get E
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
end

function Hud.Start()
	local g = Widgets.screen("RTHud", 6, false)
	Hud.screen = g
	local function safe(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			Ctx.report("Hud." .. name, err)
		end
	end
	Ctx.on("Zone", function(z: string)
		zoneArea = z
	end)
	safe("money", buildMoney)
	safe("objective", buildObjective)
	safe("stats", buildStats)
	safe("map", buildMap)
	safe("rebirth", buildRebirthBar)
	Ctx.on("State", rockWarnings)
	safe("drop", buildDrop)
	safe("skip", buildSkip)
	safe("toasts", listenToasts)
	safe("input", trackInput)
end

return Hud
