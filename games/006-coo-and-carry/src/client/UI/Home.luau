--!strict
--[[
	UI/Home: the HOME button's states (gdd §13; style.md "Buttons": HOME 64 px, white, SproutGreen stroke, house
	glyph; desaturated with a lock while carrying anything). The button itself is Control/Buttons' HomeBtn (slot
	"HomeBtn"); this module only dresses it, every 0.1 s, from HudMath.home:
	  ready      white face, SproutGreen ring, the HOME label
	  locked     greyed (Theme HomeButton.LockedSaturation) with an Ink padlock: your bag or tube isn't empty
	  cooldown   greyed with the seconds left ("HOME in 12s" is the toast)
	  homing     a SproutGreen wipe fills the button over the 3 s channel; the status chip says "Homing..."
	  intro      hidden (no HOME before the intro letter)
	Press (Buttons.onHome, unless Control wired its own): ready -> the Home remote; locked / cooldown -> the reason
	toast. Homing starts the Home mood; arriving says "Home sweet nest!" + "Rest well, {name}!".
	The cooldown comes from the player attr HomeNextAt when the server sets it, else from the last HOME + Home.Cooldown.
	Home.Start()
	Home.state(): (string, number)     the current HudMath.home state
	Home.press()
	Home.unstuckText(reason, secs?): string   the toast for GameEvent unstuck { ok, reason?, nextAt? }
]]
local Players = (require(script.Parent.Ctx) :: any).Players
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local HudMath = require(script.Parent.HudMath)

local Home = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local HB = Theme.UI.HomeButton
local C = Theme.Colors
local COOL = (Config.Home and Config.Home.Cooldown) or 30
local CHANNEL = (Config.Home and Config.Home.Channel) or 3

local introOn = false
local localNext = 0
local lastHomingUntil = 0

local function toast(text: string, kind: string?)
	local ok, f = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	if ok and f and f.screen then
		pcall(f.toast, text, kind or "info")
	end
end

function Home.state(): (string, number)
	local now = Ctx.now()
	local na = Ctx.attr("HomeNextAt")
	return HudMath.home({
		load = Ctx.num("Load", 0),
		tubes = Ctx.str("Tubes"),
		now = now,
		nextAt = if type(na) == "number" then na else localNext,
		homingUntil = Ctx.num("HomingUntil", 0),
		intro = introOn,
	})
end

function Home.press()
	local st, secs = Home.state()
	if st == "locked" then
		toast(Content.Hud.HomeNeedsEmpty)
	elseif st == "cooldown" then
		toast(Ctx.fmt(Content.Hud.HomeCooldown, { secs = math.ceil(secs) }))
	elseif st == "ready" then
		local r = ReplicatedStorage:FindFirstChild("Remotes")
		local e = r and r:FindFirstChild("Home")
		if e and e:IsA("RemoteEvent") then
			e:FireServer()
		end
	end
end

type Deco = { lock: Frame, wipe: Frame, secs: TextLabel, label: TextLabel?, stroke: UIStroke? }
local deco: Deco? = nil

local function dress(btn: Frame): Deco
	local wipe = Instance.new("Frame")
	wipe.Name = "HomingWipe"
	wipe.AnchorPoint = Vector2.new(0, 1)
	wipe.Position = UDim2.fromScale(0, 1)
	wipe.Size = UDim2.fromScale(1, 0)
	wipe.BackgroundColor3 = HB.Stroke
	wipe.BackgroundTransparency = 0.35
	wipe.ZIndex = 2
	local wc = Instance.new("UICorner")
	wc.CornerRadius = UDim.new(0.5, 0)
	wc.Parent = wipe
	wipe.Parent = btn
	-- the padlock: an Ink shackle (a ring) over an Ink body
	local lock = Instance.new("Frame")
	lock.Name = "Lock"
	lock.BackgroundTransparency = 1
	lock.AnchorPoint = Vector2.new(1, 0)
	lock.Position = UDim2.fromScale(1.02, -0.04)
	lock.Size = UDim2.fromScale(0.42, 0.42)
	lock.ZIndex = 5
	local sh = Instance.new("Frame")
	sh.Name = "Shackle"
	sh.BackgroundTransparency = 1
	sh.AnchorPoint = Vector2.new(0.5, 0)
	sh.Position = UDim2.fromScale(0.5, 0)
	sh.Size = UDim2.fromScale(0.62, 0.6)
	sh.ZIndex = 5
	local shc = Instance.new("UICorner")
	shc.CornerRadius = UDim.new(0.5, 0)
	shc.Parent = sh
	local shs = Instance.new("UIStroke")
	shs.Color = C.Ink
	shs.Thickness = 3
	shs.Parent = sh
	sh.Parent = lock
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	body.Size = UDim2.fromScale(0.9, 0.58)
	body.BackgroundColor3 = C.Ink
	body.ZIndex = 6
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.2, 0)
	bc.Parent = body
	local bs = Instance.new("UIStroke")
	bs.Color = C.White
	bs.Thickness = 1.5
	bs.Parent = body
	body.Parent = lock
	lock.Parent = btn
	local secs = Instance.new("TextLabel")
	secs.Name = "Secs"
	secs.BackgroundTransparency = 1
	secs.Size = UDim2.fromScale(1, 1)
	secs.Font = Theme.UI.Font
	secs.TextScaled = true
	secs.TextColor3 = C.Ink
	secs.ZIndex = 6
	secs.Visible = false
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.22, 0)
	pad.PaddingBottom = UDim.new(0.22, 0)
	pad.Parent = secs
	secs.Parent = btn
	local label = btn:FindFirstChild("Label")
	return {
		lock = lock,
		wipe = wipe,
		secs = secs,
		label = if label and label:IsA("TextLabel") then label else nil,
		stroke = btn:FindFirstChildOfClass("UIStroke"),
	}
end

local function grey(c: Color3, sat: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s * sat, v * 0.85)
end

local function step()
	local B = Ctx.control("Buttons")
	local btn = B and B.home
	if not (btn and typeof(btn) == "Instance" and btn:IsA("Frame")) then
		return
	end
	local d = deco
	if not d or not d.wipe.Parent then
		d = dress(btn :: Frame)
		deco = d
	end
	local dd = d :: Deco
	local st, secs = Home.state()
	if Ctx.attr("Ready") == true and type(B.setHome) == "function" then
		pcall(B.setHome, st ~= "intro")
	end
	local dim = st == "locked" or st == "cooldown"
	local sat = HB.LockedSaturation or 0.2
	if dd.stroke then
		dd.stroke.Color = if dim then grey(HB.Stroke, sat) else HB.Stroke
	end
	if dd.label then
		dd.label.TextColor3 = if dim then grey(HB.Glyph, sat) else HB.Glyph
		dd.label.Visible = st ~= "cooldown"
	end
	dd.lock.Visible = st == "locked"
	dd.secs.Visible = st == "cooldown"
	if st == "cooldown" then
		dd.secs.Text = tostring(math.ceil(secs))
	end
	local k = if st == "homing" then math.clamp(1 - secs / CHANNEL, 0, 1) else 0
	dd.wipe.Size = UDim2.fromScale(1, k)
end

local started = false
-- the Unstuck toast for a server answer ("ok" or a refusal reason). Words: Content.Unstuck when the game-designer
-- adds it (REQUEST), else these lines
local UNSTUCK = {
	ok = "Unstuck! Back on a perch",
	hawk = "Not now: a hawk is diving!",
	glint = "Not now: dash away first!",
	cooldown = "Unstuck again in {secs}s",
	intro = "Finish Gus's first letter first!",
}
function Home.unstuckText(reason: string, secs: number?): string
	local W = (Content :: any).Unstuck
	local t = (type(W) == "table" and W[reason]) or UNSTUCK[reason] or UNSTUCK.cooldown
	return Ctx.fmt(t, { secs = secs or 0 })
end

function Home.Start()
	if started then
		return
	end
	started = true
	Ctx.on("intro", function()
		introOn = true
	end)
	Ctx.on("introEnd", function()
		introOn = false
	end)
	-- Roblox's Reset button = Unstuck (Game/Home.unstuck): one toast says what happened
	Ctx.on("unstuck", function(d: any)
		if d.ok == true then
			toast(Home.unstuckText("ok"), "good")
		else
			local secs = math.max(1, math.ceil((tonumber(d.nextAt) or 0) - Ctx.now()))
			toast(Home.unstuckText(tostring(d.reason or ""), secs), "bad")
		end
	end)
	-- the Home mood under the channel, and the arrival line
	local function onHoming()
		local hu = Ctx.num("HomingUntil", 0)
		local now = Ctx.now()
		if hu > now and hu ~= lastHomingUntil then
			lastHomingUntil = hu
			localNext = now + COOL
			local ok, Mood = pcall(function()
				return require(script.Parent.Parent.View.Mood) :: any
			end)
			if ok and Mood and type(Mood.push) == "function" then
				pcall(Mood.push, "Home", hu - now + 0.8)
			end
			task.delay(hu - now + 0.3, function()
				-- arrived only if the channel wasn't cancelled (a hit resets HomingUntil)
				if Ctx.num("HomingUntil", 0) == hu then
					toast(Content.Misc.HomeArrive, "good")
					pcall(function()
						(require(script.Parent.Parent.View.AudioView) :: any).play("Home")
					end)
					toast(Ctx.fmt(Content.Toasts.Rest, { name = Players.LocalPlayer.DisplayName }), "good")
				end
			end)
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("HomingUntil"):Connect(onHoming)
	Ctx.on("homing", function()
		task.defer(onHoming)
	end)
	task.spawn(function()
		for _ = 1, 30 do
			local B = Ctx.control("Buttons")
			if B then
				if B.onHome == nil then
					B.onHome = Home.press
				end
				break
			end
			task.wait(1)
		end
		while true do
			task.wait(0.1)
			local ok, err = pcall(step)
			if not ok then
				Ctx.warnOnce("Home", err)
			end
		end
	end)
end

return Home
