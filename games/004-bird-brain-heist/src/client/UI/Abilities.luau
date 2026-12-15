--!strict
--[[
	Abilities: the card ability buttons (style.md "Buttons"; contract §4.3; cards.md "at most 3 ability cards per side").
	One row in HudSlots "Abilities" for BOTH sides: up to 3 80 px round buttons (pigeon: white face, KeyCyan stroke;
	turret: LaserRed face), the card icon, the button word (Content.Buttons), uses left as a badge, key hint 1/2/3.
	Slots come from HudMath.abilities (M1 attrs: PoopBomb, Invisibility / Barrage via StormSecs; B2 generic attrs
	`Abilities` = "Id,Id", `AbLeft_<Id>`, `AbMax_<Id>`, `AbUntil_<Id>`). Buttons only send intents:
	  Control/Input.ability(slot) (keys 1/2/3, E = 1, X/Y/LB, and these buttons) fires Input.abilityRequested; this
	  module listens and sends `PigeonAbility(id)` (pigeon) or `TurretAbility(id)` (turret). Without Control/Input the
	  buttons send the remote directly. The StormBtn slot stays in HudSlots (same spot) but BARRAGE now lives in the row.
	"INVISIBLE 4" counts down over the buttons while InvisUntil > now; an active ability (AbUntil_ > now) glows gold.
	Abilities.Start()   Abilities.ids(): { string }   (the ability id per slot right now)
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)
local CardArt = require(script.Parent.CardArt)

local Abilities = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local AB = UI.AbilityButton
local C = Theme.Colors

local HudLayout: any = nil

-- design/audio.md ability categories (anything else plays "Ability")
local ABILITY_SOUND: { [string]: string } = {
	Blink = "AbilityMove",
	BulletTime = "AbilityMove",
	Invisibility = "AbilitySneak",
	SmokeCloud = "AbilitySneak",
	CrateDisguise = "AbilitySneak",
	DecoyPigeon = "AbilitySneak",
	MindSwap = "AbilitySneak",
	FlockShield = "AbilityShield",
	DiscoPigeon = "AbilityParty",
	ShowOff = "AbilityParty",
	Barrage = "AbilityTurret",
	MegaShell = "AbilityTurret",
	Mortar = "AbilityTurret",
	AirStrike = "AbilityTurret",
	EmpPulse = "AbilityJam",
	Lockdown = "AbilityJam",
	PoopBomb = "", -- PoopView plays PoopThrow on the drop
}

local WATTRS = { "StormSecs", "StormLeft", "StormUntil" }

local function side(): string
	return if Ctx.isTurret() then "turret" else "pigeon"
end

local function list(): { Map }
	local w = {}
	for _, k in WATTRS do
		w[k] = workspace:GetAttribute(k)
	end
	return HudMath.abilities(Ctx.player:GetAttributes(), side(), w)
end

function Abilities.ids(): { string }
	local out = {}
	for _, a in list() do
		table.insert(out, a.id)
	end
	return out
end

local function usable(a: Map): boolean
	if a.left <= 0 then
		return false
	end
	if side() == "turret" then
		return Ctx.phase() == "Crossing"
	end
	return Ctx.state() == "fly"
end

local function fireAbility(slot: number)
	local a = list()[slot]
	if not a or not usable(a) then
		return
	end
	local snd = ABILITY_SOUND[a.id] or "Ability"
	if snd ~= "" then
		Ctx.sound(snd, { volume = 0.65 })
	end
	if side() == "turret" then
		Ctx.fire("TurretAbility", a.id)
	else
		Ctx.fire("PigeonAbility", a.id)
	end
end

-- one path for keys and buttons: Control/Input.ability(slot) fires Input.abilityRequested, which this module turns
-- into the remote; without Control/Input the button fires the remote itself
local wired = false
local function use(slot: number)
	local Input = Ctx.control("Input")
	if wired and Input and type(Input.ability) == "function" then
		local ok = pcall(Input.ability, slot)
		if ok then
			return
		end
	end
	fireAbility(slot)
end

local function wireInput()
	task.spawn(function()
		for _ = 1, 20 do
			local Input = Ctx.control("Input")
			local ev = Input and Input.abilityRequested
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function(slot: any)
					local n = tonumber(slot)
					if n then
						fireAbility(n)
					end
				end)
				wired = true
				return
			end
			task.wait(6)
		end
	end)
end

local function roundButton(parent: Instance, color: Color3, stroke: Color3, props: Map?): TextButton
	local b = Style.button(parent, props)
	b.BackgroundColor3 = color
	Style.round(b)
	local s = Style.stroke(b, stroke, 4)
	s.Name = "Ring"
	return b
end

local function badge(parent: Instance, color: Color3): TextLabel
	local f = Instance.new("Frame")
	f.Name = "Badge"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.86, 0.14)
	f.Size = UDim2.fromScale(0.38, 0.38)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = 4
	Style.round(f)
	Style.stroke(f, C.Ink, 2)
	f.Parent = parent
	local t = Style.text(f, "", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), ZIndex = 5 }, UI.Font, 22)
	t.ZIndex = 5
	return t
end

local function message(text: string)
	local fx = Ctx.kit.fx
	if fx then
		pcall(fx.toast, text, "info", 1.4)
	end
end

function Abilities.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	wireInput()
	local screen = Style.screen("DSPAbilities", 7, false)

	local row = Instance.new("Frame")
	row.Name = "Abilities"
	row.BackgroundTransparency = 1
	row.Visible = false
	row.Parent = screen
	HudLayout.bind(row, "Abilities", HudSlots.slots, HudSlots.opts)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	-- "INVISIBLE 4" sits just above the button row (its own frame on the same slot, outside the list layout)
	local invisHolder = Instance.new("Frame")
	invisHolder.Name = "InvisHolder"
	invisHolder.BackgroundTransparency = 1
	invisHolder.Parent = screen
	HudLayout.bind(invisHolder, "Abilities", HudSlots.slots, HudSlots.opts)
	local invisLabel = Style.text(invisHolder, "", {
		Name = "Invisible",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 0, -4),
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = C.KeyCyan,
		Visible = false,
	}, UI.Font, 26)

	type Btn = { button: TextButton, id: string, badge: TextLabel, icon: Frame }
	local buttons: { Btn } = {}
	local currentKey = ""

	local function rebuild(items: { Map }, turret: boolean)
		for _, b in buttons do
			b.button:Destroy()
		end
		table.clear(buttons)
		local face = if turret then UI.FireButton.Color else AB.Color
		local ring = if turret then C.Ink else AB.Stroke
		local ink = if turret then C.White else C.Ink
		for i, a in items do
			if i > AB.Max then
				break
			end
			local b = roundButton(row, face, ring, {
				Name = "Ability" .. i,
				LayoutOrder = i,
				Size = UDim2.fromScale(1, 1),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
			})
			local icon = CardArt.icon(b, a.id, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.62, 0.62),
			})
			local label = Style.text(b, HudMath.abilityLabel(Content, a.id), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.96),
				Size = UDim2.fromScale(0.9, 0.24),
				TextColor3 = ink,
				TextStrokeTransparency = 1,
				ZIndex = 3,
			}, UI.Font, 18)
			label.ZIndex = 3
			local keyText = Content.Input["Ability" .. i]
			local key = Style.text(b, if Ctx.keyboard() and keyText then keyText.Keyboard else "", {
				Position = UDim2.fromScale(0.02, 0.02),
				Size = UDim2.fromScale(0.3, 0.3),
				TextColor3 = ink,
				TextStrokeTransparency = 1,
				ZIndex = 3,
			}, UI.FontBody, 18)
			key.ZIndex = 3
			local bt = badge(b, if turret then C.Ink else AB.Badge)
			table.insert(buttons, { button = b, id = a.id, badge = bt, icon = icon })
			b.Activated:Connect(function()
				Style.press(b)
				local me = list()[i]
				if not me then
					return
				end
				if me.left <= 0 then
					message(Content.Pops.AbilityUsed)
					return
				end
				if not usable(me) then
					if side() == "turret" then
						message(Content.Pops.Loading)
					end
					return
				end
				Style.pop(b, 1.2)
				use(i)
			end)
		end
	end

	local lastInvis = -1
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local inMatch = Ctx.inMatch()
			local turret = Ctx.isTurret()
			local st = Ctx.state()
			local items = list()
			local key = (if turret then "T:" else "P:")
			for _, a in items do
				key ..= a.id .. ","
			end
			if key ~= currentKey then
				currentKey = key
				rebuild(items, turret)
			end
			local showRow = inMatch and #items > 0 and (turret or st == "nest" or st == "fly")
			row.Visible = showRow
			local now = Ctx.now()
			for i, b in buttons do
				local a = items[i]
				if a then
					b.badge.Text = tostring(a.left)
					local active = (tonumber(a.untilT) or 0) > now
					local can = usable(a) or active
					b.button.BackgroundTransparency = if can then 0 else 0.45
					b.icon.BackgroundTransparency = if can then 0 else 0.5
					local ring = b.button:FindFirstChild("Ring")
					if ring and ring:IsA("UIStroke") then
						ring.Color = if active then C.LoafGold elseif can then (if turret then C.Ink else AB.Stroke) else AB.Cooldown
						ring.Thickness = if active then 6 else 4
					end
				end
			end
			local iu = tonumber(Ctx.attr("InvisUntil")) or 0
			local invis = showRow and not turret and iu > now
			invisLabel.Visible = invis
			if invis then
				local n = math.ceil(iu - now)
				if n ~= lastInvis then
					lastInvis = n
					invisLabel.Text = string.format(Content.Pops.Invisible, n)
					Style.pop(invisLabel)
				end
			elseif lastInvis > 0 then
				lastInvis = -1
				if showRow then
					message(Content.Pops.Visible)
				end
			end
		end)
		if not ok then
			Ctx.warnOnce("Abilities.step", err)
		end
	end)
end

return Abilities
