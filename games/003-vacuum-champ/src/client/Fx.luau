--!strict
--[[
	Fx: the feedback layer (ui-engineer). Turns GameEvent kinds (contract §4), boss state changes, tells and impacts
	into juice: stamps (style.md: tilted Bangers slabs, red = bad, gold = good), flashes, camera shake, FOV kicks,
	the KO coin burst from his bin, the FINAL BLOW / MVP banners, announcer lines (Content.Announcer) and sounds.
	All words from Content; every sound through Sfx (silent until AudioIds has ids).
	Every GameEvent is re-emitted on the Ctx bus as "GE:<kind>" (Onboarding and others listen there).

	Fx.Start()                      listens to GameEvent, KitPhase and the Ctx bus
	Fx.stamp(text, good, seconds?)  a stamp slab (one at a time; a new one replaces the old)
	Fx.say(list)                    a random announcer line from a Content.Announcer list (throttled)
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local Fx = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local stampScreen: ScreenGui? = nil
local currentStamp: Frame? = nil
local lastSay = 0
local rng = Random.new()
local lastOwned = 1
local startedAt = os.clock()

local function fovKick(add: number, hold: number)
	local cam = workspace.CurrentCamera
	if not cam or Ctx.reducedMotion() then
		return
	end
	local base = 70
	TweenService:Create(cam, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = base + add }):Play()
	task.delay(hold, function()
		TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { FieldOfView = base }):Play()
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
	cons.MinSize = Vector2.new(260, 64)
	cons.MaxSize = Vector2.new(900, 150)
	cons.Parent = slab
	local sc = Instance.new("UIScale")
	sc.Scale = UI.PopScale
	sc.Parent = slab
	currentStamp = slab
	TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds or 1.3, function()
		if not slab.Parent then
			return
		end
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
	Ctx.toast(list[rng:NextInteger(1, #list)], "info")
end

local function lightPulse(spec: Map?)
	if not spec or Ctx.reducedMotion() then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KOVPulse"
	cc.Parent = Lighting
	local props = spec.ColorCorrection or {}
	for k, v in props do
		(cc :: any)[k] = v
	end
	task.delay(spec.Hold or 0.1, function()
		local tw = TweenService:Create(cc, TweenInfo.new(spec.Tween or 0.4), { Brightness = 0, Saturation = 0 })
		tw.Completed:Once(function()
			cc:Destroy()
		end)
		tw:Play()
	end)
end

local function playerName(v: any): string
	if type(v) == "number" then
		local p = Players:GetPlayerByUserId(v)
		return if p then p.DisplayName else ""
	end
	return if type(v) == "string" then v else ""
end

-- the KO cash burst: gold coins spray out of his bin and fly to the screen (client visuals; the server pays)
local function coinBurst()
	local boss = Ctx.boss
	if not (boss and boss.pivot) then
		return
	end
	local folder = workspace:FindFirstChild("KOVClient")
	if not folder then
		return
	end
	local origin = (boss.pivot :: CFrame) * Vector3.new(0, 10, -3)
	local CF = Theme.Fx.Coin
	local M = Ctx.models()
	local hrp = Ctx.hrp()
	local n = if Ctx.reducedMotion() then 16 else math.min(CF.Count or 60, 48)
	for i = 1, n do
		local coin: BasePart? = nil
		if M and M.Coin then
			local ok, res = pcall(M.Coin)
			if ok and typeof(res) == "Instance" then
				if res:IsA("BasePart") then
					coin = res
				elseif res:IsA("Model") and res.PrimaryPart then
					coin = res.PrimaryPart
					res.Parent = folder
				end
			end
		end
		if not coin then
			local p = Instance.new("Part")
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(CF.Size.Y, CF.Size.X, CF.Size.Z)
			p.Color = CF.Color
			p.Material = CF.Material
			coin = p
		end
		local c = coin :: BasePart
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		if c.Parent == nil then
			c.Parent = folder
		end
		local ang = rng:NextNumber(0, math.pi * 2)
		local speed = rng:NextNumber(25, 40)
		local up = math.rad(rng:NextNumber(30, 50))
		local vel = Vector3.new(math.cos(ang) * math.cos(up), math.sin(up), math.sin(ang) * math.cos(up)) * speed
		local start = os.clock() + i * 0.01
		task.spawn(function()
			local pos = origin
			local spin = rng:NextNumber(4, 10)
			while c.Parent do
				local t = os.clock() - start
				if t > 1.6 then
					break
				end
				local dt = 1 / 60
				if t > 0.7 and hrp and hrp.Parent then
					-- magnet to the local player
					pos = pos:Lerp(hrp.Position + Vector3.new(0, 2, 0), 0.12)
				else
					vel += Vector3.new(0, -workspace.Gravity * 0.5 * dt, 0)
					pos += vel * dt
					if pos.Y < 0.4 then
						pos = Vector3.new(pos.X, 0.4, pos.Z)
						vel = Vector3.new(vel.X * 0.5, math.abs(vel.Y) * 0.35, vel.Z * 0.5)
					end
				end
				c.CFrame = CFrame.new(pos) * CFrame.Angles(t * spin, 0, math.pi / 2)
				task.wait()
			end
			local model = c.Parent
			if model and model:IsA("Model") then
				model:Destroy()
			else
				c:Destroy()
			end
		end)
	end
	task.delay(1.2, function()
		Ctx.sound("Coin", { volume = 0.6 })
	end)
end

local function distToBoss(): number
	local boss = Ctx.boss
	local hrp = Ctx.hrp()
	if not (boss and boss.pivot and hrp) then
		return math.huge
	end
	return ((boss.pivot :: CFrame).Position - hrp.Position).Magnitude
end

local A = Content.Announcer
local S = Content.Stamps

local handlers: { [string]: (Map) -> () } = {
	ko = function(d: Map)
		Fx.stamp(S.KO, true, 2.2)
		lightPulse(Theme.Fx.KoFlash)
		Ctx.shake(1.2, 0.5)
		fovKick(-8, 0.6)
		Ctx.sound("KO", { volume = 0.8 })
		coinBurst()
		local f = Ctx.fx()
		if f then
			pcall(f.confetti, 70)
		end
		local fb = playerName(d.fbId) ~= "" and playerName(d.fbId) or playerName(d.fb)
		local mvp = playerName(d.mvpId) ~= "" and playerName(d.mvpId) or playerName(d.mvp)
		task.delay(1.4, function()
			if fb ~= "" and f then
				pcall(f.banner, string.format(S.FinalBlow, fb), C.ChampGold, 2.2)
			end
		end)
		task.delay(3.8, function()
			if mvp ~= "" and f then
				pcall(f.banner, string.format(S.Mvp, mvp), C.ChampGold, 2.2)
			end
		end)
		Fx.say(A.KO, true)
	end,
	retain = function(_d: Map)
		Fx.stamp(S.ChampRetains, false, 2.4)
		Ctx.sound("Bell", { volume = 0.7 })
		Fx.say(A.ChampRetains, true)
	end,
	gassed = function(_d: Map)
		Fx.stamp(S.Gassed, true, 1.4)
		Ctx.sound("Gassed", { volume = 0.6 })
		Fx.say(A.Gassed)
	end,
	oneMoreHit = function(_d: Map)
		Fx.stamp(S.OneMoreHit, true, 1.4)
		Fx.say(A.OneMoreHit)
	end,
	koPlayer = function(d: Map)
		local bagged = d.cause == "bagged"
		Fx.stamp(if bagged then S.Bagged else S.KOd, false, 1.6)
		Ctx.flash(C.FightRed, 0.35)
		Ctx.shake(1.0, 0.4)
		Ctx.sound(if bagged then "Bagged" else "KOd", { volume = 0.7 })
		if bagged then
			Fx.say(A.Bagged)
		end
	end,
	bonked = function(_d: Map)
		Ctx.shake(0.7, 0.3)
		Ctx.flash(C.Cream, 0.2)
		Ctx.sound("Bonk", { volume = 0.6 })
	end,
	ragdolled = function(_d: Map)
		Ctx.toast(Content.Toasts.Ragdolled, "bad")
		Ctx.shake(0.6, 0.3)
		Ctx.sound("Bonk", { volume = 0.6 })
	end,
	jumped = function(_d: Map)
		local f = Ctx.fx()
		local hrp = Ctx.hrp()
		if f and hrp then
			pcall(f.float, hrp.Position + Vector3.new(0, 3, 0), Content.Pops.Jumped, C.ChampGold)
		end
		Ctx.sound("Jumped", { volume = 0.6 })
	end,
	respawn = function(_d: Map)
		Ctx.flash(C.Cream, 0.25)
		Ctx.sound("Respawn", { volume = 0.5 })
	end,
	everyoneDown = function(_d: Map)
		Ctx.toast(Content.Toasts.EveryoneDown, "bad")
		Fx.say(A.EveryoneDown, true)
	end,
	afk = function(_d: Map)
		Ctx.toast(Content.Toasts.AfkCorner, "info")
	end,
	gun = function(d: Map)
		local tier = tonumber(d.tier) or Ctx.gunTier()
		local name = Ctx.gunName(tier)
		local owned = tonumber(d.owned) or 0
		local bought = owned > lastOwned
		lastOwned = math.max(lastOwned, owned)
		if os.clock() - startedAt < 4 then
			return
		end
		if bought then
			Ctx.toast(string.format(Content.Toasts.Bought, name), "gold")
			Ctx.sound("Unlock", { volume = 0.7 })
			local f = Ctx.fx()
			if f then
				pcall(f.confetti, 30)
			end
		else
			Ctx.toast(string.format(Content.Toasts.Equipped, name), "good")
		end
	end,
	fightResult = function(d: Map)
		-- { reason, earned, dmg, mvp: boolean, fb: boolean, kod, seconds }
		local f = Ctx.fx()
		if not f then
			return
		end
		local R = Content.ResultsExtra
		local dmg = tonumber(d.dmg) or 0
		if dmg > 0 then
			pcall(f.toast, string.format(R.YourDamage, HudMath.money(dmg)), "gold", 4)
		end
		local earned = tonumber(d.earned) or 0
		if earned > 0 then
			pcall(f.toast, R.LineLive .. ": " .. string.format(Content.Pops.Hit, HudMath.money(earned)), "good", 4)
		end
		local me = Ctx.player.DisplayName
		if d.mvp == true then
			pcall(f.toast, string.format(R.Mvp, me), "gold", 4)
		end
		if d.fb == true then
			pcall(f.toast, string.format(R.FinalBlow, me), "gold", 4)
		end
		local kod = tonumber(d.kod) or 0
		if kod > 0 then
			pcall(f.toast, string.format(R.TimesKOd, kod), "info", 4)
		end
	end,
	target = function(d: Map)
		-- { id }: he just switched to this player (the vignette itself follows the BossRoot Target attribute)
		if tonumber(d.id) == Ctx.player.UserId or d.id == nil then
			Ctx.sound("Target", { volume = 0.6 })
			Ctx.shake(0.3, 0.2)
			Ctx.emit("Targeted")
		end
	end,
	joinedMid = function(_d: Map)
		Ctx.toast(Content.Toasts.JoinedMid, "info")
	end,
	stagger = function(_d: Map)
		Ctx.toast(Content.Pops.Staggered, "good")
	end,
	secondWind = function(_d: Map)
		Fx.stamp(S.SecondWind, false, 1.6)
		Fx.say(A.SecondWind, true)
	end,
}

local function onEvent(kind: any, data: any)
	if type(kind) ~= "string" then
		return
	end
	local d = if type(data) == "table" then data else {}
	local h = handlers[kind]
	if h then
		local ok, err = pcall(h, d)
		if not ok then
			Ctx.warnOnce("Fx." .. kind, err)
		end
	end
	Ctx.emit("GE:" .. kind, d)
end

-- tells and impacts (from BossView, on server time)
local function onTell(attack: string)
	Ctx.sound("Tell" .. attack, { volume = 0.7 })
	if attack == "Haymaker" then
		Fx.say(A.Haymaker)
	elseif attack == "Suction" then
		Fx.say(A.Suction)
	elseif attack == "Slam" then
		Fx.say(A.Slam)
	end
end

local function onImpact(attack: string)
	local d = distToBoss()
	if attack == "Haymaker" then
		Ctx.sound("Punch", { volume = 0.8 })
		if d < 30 then
			Ctx.shake(0.9, 0.3)
		end
	elseif attack == "Slam" then
		Ctx.sound("Slam", { volume = 0.9 })
		Ctx.shake(if d < 40 then 1.4 else 0.6, 0.45)
		fovKick(4, 0.15)
	elseif attack == "Suction" then
		Ctx.sound("Suction", { volume = 0.7 })
	end
end

function Fx.Start()
	stampScreen = Style.screen("KOVStamps", 12, true)
	startedAt = os.clock()
	lastOwned = Ctx.gunsOwned()
	Ctx.on("Tell", function(attack: any)
		pcall(onTell, tostring(attack))
	end)
	Ctx.on("Impact", function(attack: any)
		pcall(onImpact, tostring(attack))
	end)
	Ctx.on("Bonked", function()
		Ctx.shake(0.5, 0.25)
	end)

	local lastPhase = Ctx.phase()
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(function()
		local p = Ctx.phase()
		if p == "Playing" and lastPhase ~= "Playing" then
			Fx.stamp(S.Bell, true, 1.4)
			Ctx.sound("Bell", { volume = 0.8 })
			Fx.say(A.FightStart, true)
		end
		lastPhase = p
	end)

	task.spawn(function()
		local r = Ctx.remote("GameEvent")
		if r and (r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent")) then
			(r :: any).OnClientEvent:Connect(onEvent)
		else
			Ctx.warnOnce("Fx.GameEvent", "remote not found")
		end
	end)
end

return Fx
