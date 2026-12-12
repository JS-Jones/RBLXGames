--!strict
--[[
	Fx: the feedback layer (ui-engineer). Turns GameEvent kinds (contract §4), Nozzle state changes and body hits into
	juice: stamps (style.md: tilted Bangers slabs, red = bad, gold = good), floating numbers, flashes, camera shake,
	FOV kicks, the staged SHRINK moment (GDD §10.2), the knockdown ref count, announcer lines and sounds.
	All words from Content; every sound through Sfx (silent until AudioIds has ids).

	Fx.Start()                      listens to GameEvent and the Ctx bus
	Fx.stamp(text, good, seconds?)  a stamp slab (one at a time; a new one replaces the old)
	Fx.say(list)                    a random announcer line from a Content.Announcer list (throttled)
	Fx.shrink(size)                 the staged shrink (deduped: the event and the Size attribute may both fire)
]]

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Fx = {}

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local stampScreen: ScreenGui? = nil
local currentStamp: Frame? = nil
local lastSay = 0
local lastShrink = 0
local refOverlay: Frame? = nil
local rng = Random.new()

local function fx(): any
	return Ctx.kit.fx
end

local function shake(a: number, s: number)
	local f = fx()
	if f and not Ctx.reducedMotion() then
		f.shake(a, s)
	end
end

local function flash(color: Color3, s: number)
	local f = fx()
	if f then
		f.flash(color, s)
	end
end

local function toast(text: string, kind: string?)
	local f = fx()
	if f then
		f.toast(text, kind or "info")
	end
end

local function fovKick(add: number, hold: number)
	local cam = workspace.CurrentCamera
	if not cam or Ctx.reducedMotion() then
		return
	end
	local base = 70
	TweenService:Create(cam, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base + add }):Play()
	task.delay(hold, function()
		TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { FieldOfView = base }):Play()
	end)
end

function Fx.stamp(text: string, good: boolean, seconds: number?)
	local g = stampScreen
	if not g then
		return
	end
	if currentStamp then
		currentStamp:Destroy()
		currentStamp = nil
	end
	local slab = Style.slab(g, text, good, {
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromScale(0.5, 0.15),
	})
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(280, 70)
	cons.MaxSize = Vector2.new(900, 160)
	cons.Parent = slab
	local sc = Instance.new("UIScale")
	sc.Scale = UI.PopScale
	sc.Parent = slab
	currentStamp = slab
	TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds or 1.3, function()
		if slab.Parent then
			TweenService:Create(sc, TweenInfo.new(0.25), { Scale = 0.6 }):Play()
			TweenService:Create(slab, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			local l = slab:FindFirstChild("Label") :: TextLabel?
			if l then
				TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
			end
			local st = slab:FindFirstChildOfClass("UIStroke")
			if st then
				TweenService:Create(st, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
			task.delay(0.3, function()
				slab:Destroy()
				if currentStamp == slab then
					currentStamp = nil
				end
			end)
		end
	end)
end

function Fx.say(list: { string }?, force: boolean?)
	if type(list) ~= "table" or #list == 0 then
		return
	end
	if not force and os.clock() - lastSay < 3.5 then
		return
	end
	lastSay = os.clock()
	toast(list[rng:NextInteger(1, #list)], "info")
end

local function lightPulse()
	local p = Theme.Lighting.Knockdown
	local cc = Lighting:FindFirstChild("VCPulse")
	if not cc then
		local n = Instance.new("ColorCorrectionEffect")
		n.Name = "VCPulse"
		n.Parent = Lighting
		cc = n
	end
	local e = cc :: ColorCorrectionEffect
	e.Brightness = p.ColorCorrection.Brightness
	e.Saturation = p.ColorCorrection.Saturation
	task.delay(p.Hold or 0.12, function()
		TweenService:Create(e, TweenInfo.new(p.Tween or 0.4), { Brightness = 0, Saturation = 0 }):Play()
	end)
end

-- the ref's striped count overlay: "1... 2... 3..."
local function refCount()
	local g = stampScreen
	if not g then
		return
	end
	if refOverlay then
		refOverlay:Destroy()
	end
	local f = Instance.new("Frame")
	f.Name = "RefCount"
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.fromScale(0.5, 0.52)
	f.Size = UDim2.fromScale(0.22, 0.09)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel = 0
	Style.corner(f, UI.CardRadius)
	Style.stroke(f, C.Ink, UI.StrokeThickness)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(180, 48)
	cons.MaxSize = Vector2.new(420, 90)
	cons.Parent = f
	-- referee stripes (hard-stop gradient, black / white)
	local grad = Instance.new("UIGradient")
	local kp = {}
	local n = 8
	for i = 0, n - 1 do
		local a, b = i / n, (i + 1) / n
		local col = if i % 2 == 0 then C.Ink else Color3.new(1, 1, 1)
		table.insert(kp, ColorSequenceKeypoint.new(a, col))
		table.insert(kp, ColorSequenceKeypoint.new(math.max(a, b - 0.001), col))
	end
	grad.Color = ColorSequence.new(kp)
	grad.Parent = f
	local label = Style.text(f, "", {
		Size = UDim2.fromScale(0.9, 0.9),
		Position = UDim2.fromScale(0.05, 0.05),
		TextColor3 = C.ChampGold,
		TextStrokeTransparency = 0,
	}, UI.Font)
	f.Parent = g
	refOverlay = f
	local lines = Content.Announcer.RefCount
	task.spawn(function()
		for i, line in lines do
			if f.Parent == nil then
				return
			end
			label.Text = line
			local sc = Instance.new("UIScale")
			sc.Scale = 1.4
			sc.Parent = label
			TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			Ctx.sound("RefCount", { volume = 0.6, pitch = 1 + i * 0.05 })
			task.wait(1.1)
			sc:Destroy()
		end
		task.wait(0.6)
		f:Destroy()
	end)
end

function Fx.shrink(size: string?)
	if os.clock() - lastShrink < 3 then
		return
	end
	lastShrink = os.clock()
	local p = Theme.Lighting.Shrink
	Fx.stamp(Content.Stamps.Shrink, false, 1.6)
	fovKick(p.FovAdd or 10, p.FovTime or 1.5)
	flash(p.Vignette or C.Ink, 0.6)
	shake(0.5, 0.6)
	Ctx.sound("Shrink", { volume = 0.8, pitch = 0.8 })
	local Sfx = Ctx.SfxModule
	if Sfx then
		pcall(Sfx.SetMusic, { speed = 0.82, fade = 0.3 })
		task.delay(1.6, function()
			pcall(Sfx.SetMusic, { speed = 1, fade = 0.8 })
		end)
	end
	Ctx.emit("Tip", "FirstShrink")
	local _ = size
end

-- Hud.setObjective, set on Ctx by App (avoids a require cycle)
local function setObjective(text: string?)
	local fn = Ctx.setObjective
	if fn then
		pcall(fn, text)
	end
end

-- GameEvent kinds --------------------------------------------------------------------------------------------------
local handlers: { [string]: (any) -> () } = {}

handlers.pop = function(d: any)
	local key = type(d) == "table" and tostring(d.key) or ""
	local pts = type(d) == "table" and tonumber(d.pts) or 0
	local f = fx()
	if not f then
		return
	end
	local tpl = Content.Pops[key]
	if key == "Kernel" then
		local hrp = Ctx.hrp()
		if hrp then
			f.float(hrp.Position + Vector3.new(0, 3, 0), string.format(tpl or "+%d", pts), C.ChampGold)
		end
		Ctx.sound("Kernel", { volume = 0.4, pitch = 0.9 + rng:NextNumber() * 0.3 })
		return
	end
	local text = if tpl then (if string.find(tpl, "%%d") then string.format(tpl, pts) else tpl) else ("+" .. pts)
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	f.floatScreen(Vector2.new(vp.X / 2, vp.Y * 0.5), text, if pts >= 0 then C.ChampGold else C.FightRed, 36)
	Ctx.sound("Score", { volume = 0.5 })
end

handlers.stamp = function(d: any)
	local id = type(d) == "table" and tostring(d.id) or ""
	local text = Content.Stamps[id]
	if text then
		local good = id == "Knockdown" or id == "NewChampion" or id == "Slipped" or id == "Bell" or id == "Gassed"
		Fx.stamp(text, good)
	end
end

handlers.tip = function(d: any)
	local id = type(d) == "table" and d.id
	if type(id) == "string" then
		Ctx.emit("Tip", id)
	end
end

handlers.slip = function()
	Fx.stamp(Content.Stamps.Slipped, true, 1)
	fovKick(6, 0.25)
	Ctx.sound("Slip", { volume = 0.7 })
	Fx.say(Content.Announcer.Slip)
end

handlers.binned = function()
	Fx.stamp(Content.Stamps.Binned, false, 1.4)
	flash(C.SuctionBlue, 0.4)
	shake(0.9, 0.4)
	Ctx.sound("Binned", { volume = 0.8 })
	Ctx.emit("Tip", "FirstBinned")
end

handlers.freed = function(d: any)
	local by = type(d) == "table" and d.by
	local name: string? = nil
	if type(by) == "number" then
		local p = game:GetService("Players"):GetPlayerByUserId(by)
		name = p and p.DisplayName
	elseif type(by) == "string" then
		name = by
	end
	if name and name ~= Ctx.player.DisplayName then
		toast(string.format(Content.Toasts.FreedBy, Ctx.Format.name(name, 12)), "good")
	else
		toast(Content.Toasts.Freed, "good")
	end
	flash(C.ChampGold, 0.3)
	Ctx.sound("Freed", { volume = 0.7 })
end

handlers.emptied = function()
	toast(Content.Toasts.Emptied, "bad")
	flash(C.Ink, 0.5)
	Ctx.sound("Emptied", { volume = 0.8 })
	task.delay(0.6, function()
		local lives = tonumber(Ctx.player:GetAttribute("KitLives")) or 0
		if lives == 1 then
			toast(Content.Toasts.LastLife, "bad")
		end
	end)
end

handlers.shrink = function(d: any)
	Fx.shrink(type(d) == "table" and d.size or nil)
end

handlers.bell = function(d: any)
	local n = type(d) == "table" and tonumber(d.n) or 0
	Fx.stamp(Content.Stamps.Bell, true, 1.1)
	Ctx.sound("Bell", { volume = 0.9 })
	if n == 2 then
		Fx.say(Content.Announcer.Bell2, true)
	elseif n >= 3 then
		Fx.say(Content.Announcer.Bell3, true)
	end
end

handlers.knockdown = function(d: any)
	Fx.stamp(Content.Stamps.Knockdown, true, 1.6)
	flash(C.ChampGold, 0.35)
	shake(1.4, 0.6)
	lightPulse()
	refCount()
	Ctx.sound("Knockdown", { volume = 1 })
	local f = fx()
	if f then
		f.confetti(40)
	end
	setObjective(nil)
	local _ = d
end

handlers.armed = function(d: any)
	local glove = type(d) == "table" and tonumber(d.glove) or 1
	toast(string.format(Content.Toasts.GloveArmedAll, glove), "gold")
	Ctx.sound("Armed", { volume = 0.8 })
	Ctx.emit("Tip", "FirstArmed")
	setObjective(Content.Tips.FirstArmed)
end

handlers.teamWin = function()
	Fx.stamp(Content.Stamps.NewChampion, true, 2.4)
	flash(C.ChampGold, 0.5)
	local f = fx()
	if f then
		f.confetti(120)
	end
	Ctx.sound("NewChampion", { volume = 1 })
end

handlers.payoutExtra = function(d: any)
	local lines = type(d) == "table" and d.lines
	if type(lines) ~= "table" then
		return
	end
	task.spawn(function()
		task.wait(2.5) -- after the kit Results card has counted its own lines
		for _, line in lines do
			local amt = tonumber(line.amount) or 0
			if amt ~= 0 then
				local label = Content.Kit.CoinLines[tostring(line.key)] or tostring(line.key)
				toast(label .. "  " .. (if amt > 0 then "+" else "") .. Ctx.Format.commas(amt), "gold")
				Ctx.sound("Coin", { volume = 0.5 })
				task.wait(0.5)
			end
		end
	end)
end

handlers.toast = function(d: any)
	local id = type(d) == "table" and tostring(d.id) or ""
	local text = Content.Toasts[id]
	if text then
		local bad = id ~= "JoinedMid"
		toast(text, if bad then "bad" else "good")
	end
end

handlers.hit = function()
	shake(1, 0.4)
	flash(C.JabFlash, 0.18)
	Ctx.sound("Bonk", { volume = 0.8 })
end

handlers.whiff = function()
	if Ctx.inRound() then
		Fx.say(Content.Announcer.Whiff, true)
	end
end

handlers.bump = function()
	toast(Content.Pops.Bump, "good")
	Ctx.sound("Bump", { volume = 0.7 })
end

handlers.bumped = function()
	toast(Content.Pops.Bump, "bad")
	shake(0.5, 0.25)
	Ctx.sound("Bump", { volume = 0.7 })
end

handlers.binFull = function()
	toast(Content.Toasts.BinFull, "gold")
	Fx.say(Content.Announcer.BinFull, true)
end

handlers.sniffing = function()
	if Ctx.inRound() then
		Fx.say(Content.Announcer.Sniff)
	end
end

handlers.sniff = function()
	toast(Content.Toasts.Sniffed, "bad")
	shake(0.4, 0.4)
	Fx.say(Content.Announcer.Sniff)
	Ctx.emit("Tip", "FirstSniff")
end

-- Nozzle state reactions (client-side, from replicated attributes) ------------------------------------------------
local function distToNozzle(): number
	local n = Ctx.nozzle
	local hrp = Ctx.hrp()
	if not (n and hrp) then
		return math.huge
	end
	return (n.cf.Position - hrp.Position).Magnitude
end

local function onNozzleState(state: string, _prev: string, attack: any)
	if Ctx.phase() ~= "Playing" then
		return
	end
	local near = distToNozzle() < 34 and Ctx.free()
	if state == "WINDUP" then
		if attack == "Suction" or attack == "Sweep" then
			if near then
				Ctx.emit("Tip", "FirstSuction")
			end
			Fx.say(Content.Announcer.Suction)
		else
			if near then
				Ctx.emit("Tip", "FirstRearUp")
				fovKick(4, 0.3)
			end
			Fx.say(Content.Announcer.RearUp)
		end
	elseif state == "ATTACK" then
		local d = distToNozzle()
		if attack == "Haymaker" and d < 24 then
			shake(0.9, 0.35)
			Ctx.sound("Haymaker", { volume = 0.8 })
		elseif attack == "Jab" and d < 18 then
			shake(0.4, 0.2)
			Ctx.sound("Jab", { volume = 0.7 })
		elseif attack == "Suction" then
			Ctx.sound("Suction", { volume = 0.7 })
		end
	elseif state == "GASSED" then
		if near then
			Ctx.emit("Tip", "FirstGassed")
		end
		Fx.say(Content.Announcer.Gassed)
		Ctx.sound("Gassed", { volume = 0.6 })
	elseif state == "SNIFF" then
		Fx.say(Content.Announcer.Sniff)
	elseif state == "HUNT" and _prev == "KNOCKED_DOWN" then
		Fx.say(Content.Announcer.GetUp, true)
	elseif state == "FLEX" then
		Fx.stamp(Content.Stamps.ChampWins, false, 2.2)
		Fx.say(Content.Announcer.ChampWins, true)
	end
end

function Fx.Start()
	stampScreen = Style.screen("VCStamps", 15, true)

	Ctx.on("NozzleState", function(state: string, prev: string, attack: any)
		local ok, err = pcall(onNozzleState, state, prev, attack)
		if not ok then
			Ctx.warnOnce("Fx.nozzle", err)
		end
	end)
	Ctx.on("Bonked", function()
		shake(0.9, 0.35)
		flash(C.JabFlash, 0.15)
		Ctx.sound("Bonk", { volume = 0.8 })
	end)
	Ctx.on("Pulled", function()
		flash(C.SuctionBlue, 0.25)
		Ctx.sound("Pulled", { volume = 0.6 })
	end)

	-- the Size attribute is a fallback trigger for the staged shrink (the GameEvent may arrive first)
	local order = { Normal = 3, Small = 2, Tiny = 1 }
	local lastSize = Ctx.size()
	Ctx.player:GetAttributeChangedSignal("Size"):Connect(function()
		local s = Ctx.size()
		if (order[s] or 3) < (order[lastSize] or 3) and Ctx.inRound() then
			Fx.shrink(s)
		end
		lastSize = s
	end)

	task.spawn(function()
		local ge = Ctx.remote("GameEvent")
		if ge and ge:IsA("RemoteEvent") then
			(ge :: RemoteEvent).OnClientEvent:Connect(function(kind: any, data: any)
				if type(kind) ~= "string" then
					return
				end
				local h = handlers[kind]
				if h then
					local ok, err = pcall(h, data)
					if not ok then
						Ctx.warnOnce("Fx." .. kind, err)
					end
				end
				Ctx.emit("GE:" .. kind, data)
			end)
		else
			Ctx.warnOnce("GameEvent", "remote missing")
		end
	end)
end

return Fx
