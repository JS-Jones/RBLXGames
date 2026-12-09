--!strict
--[[
	Home (client): the trip back to the Ball Pile (contract §1.6). The server PivotTos your character to
	Layout.Pile.Home after the drop and sets the HomeAt attribute (and sends GameEvent Home { at }). This module hides
	the jump behind a 0.15 s Backboard fade (Theme.Teleport) and plays a white ring burst on arrival.

	Home.Start()
	Home.wrap(fn)        run fn (the Fall Cam hand-back) behind the fade if a teleport is pending, else run it now
	Home.fade(fn?)       fade out, run fn, fade back in, then the arrival burst
	Home.skip(send)      the slide's SKIP: fade out, send the intent, fade in when HomeAt arrives
	Home.pending(): boolean
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local LocalPlayer = Players.LocalPlayer

local Home = {}

local cover: Frame? = nil
local pendingAt: number? = nil
local lastHandled: number? = nil
local fadeToken = 0
local fallActive = false
local skipAt = 0

local function T(): any
	return Theme.Teleport or { Fade = 0.15, FadeColor = Theme.UI.PanelColor, Burst = Theme.Colors.Flash }
end

function Home.pending(): boolean
	return pendingAt ~= nil
end

local function burst()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end
	local pos = hrp.Position - Vector3.new(0, 2.8, 0)
	for i = 1, 2 do
		local r = Instance.new("Part")
		r.Name = "HomeBurst"
		r.Shape = Enum.PartType.Cylinder
		r.Anchored = true
		r.CanCollide = false
		r.CanQuery = false
		r.CanTouch = false
		r.CastShadow = false
		r.Material = Enum.Material.Neon
		r.Color = T().Burst
		r.Transparency = 0.1
		r.Size = Vector3.new(0.3, 3, 3)
		r.CFrame = CFrame.new(pos + Vector3.new(0, 0.2 * i, 0)) * CFrame.Angles(0, 0, math.rad(90))
		r.Parent = workspace
		TweenService:Create(r, TweenInfo.new(0.45 + 0.15 * i, Enum.EasingStyle.Quad), {
			Size = Vector3.new(0.3, 18 + 6 * i, 18 + 6 * i),
			Transparency = 1,
		}):Play()
		Debris:AddItem(r, 0.8)
	end
	Audio.play("Whump", 1.3, 0.5)
end

function Home.fade(fn: (() -> ())?)
	fadeToken += 1
	local token = fadeToken
	local c = cover
	local t = T()
	if not c then
		if fn then
			fn()
		end
		return
	end
	c.BackgroundColor3 = t.FadeColor
	c.Visible = true
	local out = TweenService:Create(c, TweenInfo.new(t.Fade, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	out.Completed:Once(function()
		if fn then
			local ok, err = pcall(fn)
			if not ok then
				warn("[MBD] Home.fade: " .. tostring(err))
			end
		end
		task.delay(0.08, function()
			if token ~= fadeToken then
				return
			end
			local back = TweenService:Create(c, TweenInfo.new(t.Fade, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
			back.Completed:Once(function()
				if token == fadeToken then
					c.Visible = false
				end
			end)
			back:Play()
			burst()
		end)
	end)
	out:Play()
end

-- SKIP on the slide: cover the screen first, then send the intent (the teleport lands behind the fade).
function Home.skip(send: () -> ())
	skipAt = os.clock()
	fadeToken += 1
	local token = fadeToken
	local c = cover
	if not c then
		send()
		return
	end
	c.BackgroundColor3 = T().FadeColor
	c.Visible = true
	local out = TweenService:Create(c, TweenInfo.new(T().Fade, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	out.Completed:Once(function()
		send()
		-- hold until the teleport arrives (HomeAt), at most 0.8 s
		task.delay(0.8, function()
			if token == fadeToken and c.BackgroundTransparency < 0.01 then
				local back = TweenService:Create(c, TweenInfo.new(T().Fade), { BackgroundTransparency = 1 })
				back:Play()
			end
		end)
	end)
	out:Play()
end

function Home.wrap(fn: () -> ())
	if pendingAt then
		lastHandled = pendingAt
		pendingAt = nil
		Home.fade(fn)
		Feedback.toast(Content.Fall.Teleport, "info", 1.6)
	else
		fn()
	end
end

local function onHome(at: number?)
	if type(at) ~= "number" or at == lastHandled or at == pendingAt then
		return
	end
	if Ctx.now() - at > 6 then
		return -- a stale value (e.g. on join)
	end
	if fallActive then
		pendingAt = at -- Drop.finish hands the camera back behind the fade
		return
	end
	lastHandled = at
	if os.clock() - skipAt < 2 and cover then
		-- SKIP: the screen is already covered; fade back in on arrival.
		fadeToken += 1
		local c = cover :: Frame
		local back = TweenService:Create(c, TweenInfo.new(T().Fade, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
		back.Completed:Once(function()
			c.Visible = false
		end)
		back:Play()
		burst()
		return
	end
	-- Not in a fall (e.g. the HomeMax path): the move already happened, so cover it and fade back in.
	local c = cover
	if c then
		fadeToken += 1
		local token = fadeToken
		c.BackgroundColor3 = T().FadeColor
		c.BackgroundTransparency = 0
		c.Visible = true
		local back = TweenService:Create(c, TweenInfo.new(T().Fade + 0.1, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
		back.Completed:Once(function()
			if token == fadeToken then
				c.Visible = false
			end
		end)
		back:Play()
	end
	burst()
	Feedback.toast(Content.Fall.Teleport, "info", 1.6)
end

function Home.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MBDHome"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	local f = Instance.new("Frame")
	f.Name = "Fade"
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = T().FadeColor
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = gui
	cover = f

	lastHandled = LocalPlayer:GetAttribute("HomeAt") :: number?
	LocalPlayer:GetAttributeChangedSignal("HomeAt"):Connect(function()
		-- Give GameEvent Home (which says whether this was the slide's end) a moment to arrive first.
		local at = LocalPlayer:GetAttribute("HomeAt") :: number?
		task.delay(0.15, function()
			onHome(at)
		end)
	end)
	Ctx.on("GE:Home", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local at = tonumber(p.at)
		if p.slide == true and at then
			-- The slide's natural end: you're already at the exit, so no fade; just the arrival burst.
			if at ~= lastHandled then
				lastHandled = at
				burst()
			end
			return
		end
		onHome(at)
	end)
	Ctx.on("FallActive", function(on: boolean)
		fallActive = on
	end)
end

return Home
