--!strict
--[[
	View/DeliveryView: the delivery moment (style.md "The delivery moment"; gdd §7), one of the game's two best jokes.
	It never locks the player: everything happens at the window while you keep flying.
	  0.0  the shutters swing open (Townsfolk.open, else the spot's ShutterL/R swing on their "Hinge")
	  0.3  the recipient leans out          0.5  a big speech bubble: the letter, typed out, 2 lines a page
	  then the BEAT (a full second for Deadpan: that silence is the joke), then the whole-body reaction
	  (Townsfolk.pose / face, else the figure itself hops, gasps, stomps, faints, shakes, sways), a text-free glyph
	  (confetti, "!", steam, spirals, notes, tears, "...", "?") and their one-line Say; gold coins arc from the window
	  to YOUR bird, "+coins" pops on arrival, DELIVERED! stamps at the window. Shutters close ~2.6 s later.
	Others near the sill (GameEvent "reading") see the same scene without the coins. Two letters for one recipient
	queue. Positions from Shared/Layout (Recipients[id].spot); spot / figure instances only when streamed in.

	DeliveryView.Start()
	DeliveryView.play(d, mine)   d = { uid?, to, town?, text, say, react, coins?, lines? }   (tests / the intro can call it)
	Local event "deliveryLanded" { uid, to } when your coins reach your bird (the HUD counter and UI/Full wait for it);
	a FULL DELIVERY letter (a "Full" pay line) throws twice the coins.
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local AudioView = require(script.Parent.AudioView)
local MailMath = require(script.Parent.Parent.UI.MailMath)
local Fx = require(script.Parent.Fx)
local Mood = require(script.Parent.Mood)

local DeliveryView = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local SB = Theme.UI.SpeechBubble
local RX = Theme.Reactions
local READ = (Ctx.Config.Letters and Ctx.Config.Letters.ReadSeconds) or 4

local Townsfolk: any = false
local function folk(): any
	if Townsfolk == false then
		local ok, M = pcall(function()
			return require(Ctx.Shared:WaitForChild("Models", 5) :: any)
		end)
		Townsfolk = if ok and type(M) == "table" and type(M.Townsfolk) == "table" then M.Townsfolk else nil
	end
	return Townsfolk
end

local function call(name: string, ...: any): boolean
	local T = folk()
	local fn = T and T[name]
	if type(fn) == "function" then
		local ok = pcall(fn, ...)
		return ok
	end
	return false
end

local function spotCF(to: string): CFrame?
	local L = Ctx.layout()
	local r = L and L.Recipients and L.Recipients[to]
	return if r and typeof(r.spot) == "CFrame" then r.spot else nil
end

local function findSpot(to: string): (Instance?, Instance?)
	local world = workspace:FindFirstChild("World")
	if not world then
		return nil, nil
	end
	local spot = world:FindFirstChild("Spot_" .. to, true)
	local fig = (spot and (spot:FindFirstChild("Figure") or spot:FindFirstChild("Folk")))
		or world:FindFirstChild("Folk_" .. to, true)
	return spot, fig
end

-- fallback shutters: swing each "ShutterL"/"ShutterR" part about its hinge (attr Hinge = x offset in the spot frame)
local function swing(spot: Instance?, open: boolean)
	if not spot then
		return
	end
	if call(if open then "open" else "close", spot) then
		return
	end
	for _, n in { "ShutterL", "ShutterR" } do
		local p = spot:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local home = p:GetAttribute("CooHome")
			if typeof(home) ~= "CFrame" then
				home = p.CFrame
				p:SetAttribute("CooHome", home)
			end
			local h = home :: CFrame
			local side = if n == "ShutterL" then -1 else 1
			-- the hinge is the shutter's outer edge; it swings out of the window (-Z = out)
			local hingeCF = h * CFrame.new(side * p.Size.X / 2, 0, 0)
			local target = if open then hingeCF * CFrame.Angles(0, math.rad(side * -110), 0) * CFrame.new(-side * p.Size.X / 2, 0, 0) else h
			TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = target }):Play()
		end
	end
end

-- fallback whole-body reaction on the figure model (the toy figure's own pivot)
local function bodyReact(fig: Instance?, react: string)
	if not (fig and fig:IsA("Model")) then
		return
	end
	local m = fig :: Model
	if call("pose", m, react) then
		pcall(function()
			local spec = RX[react]
			if spec and spec.Face then
				call("face", m, spec.Face)
			end
		end)
		return
	end
	local home = m:GetPivot()
	local spec = RX[react] or {}
	task.spawn(function()
		local t0 = os.clock()
		local dur = if react == "Faint" then 2.2 elseif react == "Deadpan" then 0.1 else 1.6
		while os.clock() - t0 < dur and m.Parent do
			local t = os.clock() - t0
			local cf = home
			if react == "Cheer" then
				cf = home + Vector3.new(0, math.abs(math.sin(t * math.pi * 2 * ((spec.Hops or 2) / 1.2))) * 1.4, 0)
			elseif react == "Gasp" then
				cf = home * CFrame.Angles(math.rad(-(spec.LeanBack or 15) * math.min(1, t * 6)), 0, 0)
			elseif react == "Stomp" then
				cf = home + Vector3.new(0, -math.abs(math.sin(t * math.pi * 2 * ((spec.Stomps or 3) / 1.4))) * 0.5, 0)
			elseif react == "Faint" then
				local k = math.min(1, t / (spec.TiltTime or 0.4))
				cf = home * CFrame.Angles(math.rad(-(spec.TiltBack or 70) * k * k), 0, 0)
			elseif react == "Laugh" then
				cf = home * CFrame.Angles(0, 0, math.rad(math.sin(t * math.pi * 2 * (spec.ShakeHz or 6)) * 6))
			elseif react == "HappyCry" then
				cf = home * CFrame.Angles(0, 0, math.rad(math.sin(t * 5) * 4))
			elseif react == "Sniff" then
				cf = home * CFrame.new(0, 0, -0.6 * math.min(1, t * 4))
			end
			pcall(m.PivotTo, m, cf)
			RunService.RenderStepped:Wait()
		end
		if m.Parent then
			pcall(m.PivotTo, m, home)
		end
	end)
end

local function anchorPart(cf: CFrame): BasePart
	local a = Instance.new("Part")
	a.Name = "CooDeliveryAnchor"
	a.Size = Vector3.one * 0.2
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.CFrame = cf
	a.Parent = Fx.folder()
	return a
end

local function bubble(anchor: BasePart): (BillboardGui, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Speech"
	bb.Size = UDim2.fromOffset(380, 116)
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 260
	bb.Adornee = anchor
	local f = Instance.new("Frame")
	f.BackgroundColor3 = SB.Back
	f.Size = UDim2.new(1, 0, 1, -18)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 22)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = SB.Stroke
	s.Thickness = SB.StrokeThickness
	s.Parent = f
	f.Parent = bb
	local tail = Instance.new("Frame")
	tail.BackgroundColor3 = SB.Back
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, -20)
	tail.Size = UDim2.fromOffset(22, 22)
	tail.Rotation = 45
	local ts = Instance.new("UIStroke")
	ts.Color = SB.Stroke
	ts.Thickness = SB.StrokeThickness
	ts.Parent = tail
	tail.ZIndex = 0
	tail.Parent = bb
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.05, 0.08)
	l.Size = UDim2.fromScale(0.9, 0.84)
	l.Font = Theme.UI.Font
	l.TextColor3 = SB.Text
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = ""
	l.ZIndex = 2
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = SB.TextSize
	cap.Parent = l
	l.Parent = f
	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	bb.Parent = anchor
	return bb, l
end

-- the text-free reaction glyph above the head
local function glyph(anchor: BasePart, react: string)
	local spec = RX[react] or {}
	local kind = spec.Glyph or "Dots"
	local bb = Instance.new("BillboardGui")
	bb.Name = "Glyph"
	bb.Size = UDim2.fromOffset(130, 130)
	bb.StudsOffset = Vector3.new(3.5, 5.5, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 260
	bb.Adornee = anchor
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = bb
	local function text(t: string, color: Color3?)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.Text = t
		l.TextColor3 = color or RX.GlyphColor
		l.TextStrokeColor3 = RX.GlyphStroke
		l.TextStrokeTransparency = 0
		l.Parent = root
		return l
	end
	local function dot(x: number, y: number, s: number, color: Color3, delay: number?)
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(x, y)
		d.Size = UDim2.fromScale(s, s)
		d.BackgroundColor3 = color
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0.5, 0)
		cc.Parent = d
		local st = Instance.new("UIStroke")
		st.Color = RX.GlyphStroke
		st.Thickness = 2
		st.Parent = d
		d.Visible = delay == nil
		d.Parent = root
		if delay then
			task.delay(delay, function()
				d.Visible = true
			end)
		end
		return d
	end
	if kind == "Question" then
		text("?")
	elseif kind == "Dots" then
		for i = 1, 3 do
			dot(0.22 + (i - 1) * 0.28, 0.6, 0.18, C.Ink, (i - 1) * 0.35)
		end
	elseif kind == "Confetti" then
		for i = 1, 14 do
			local col = Theme.Fx.Confetti[(i % #Theme.Fx.Confetti) + 1]
			local p = Instance.new("Frame")
			p.BackgroundColor3 = col
			p.BorderSizePixel = 0
			p.AnchorPoint = Vector2.new(0.5, 0.5)
			p.Position = UDim2.fromScale(0.5, 0.6)
			p.Size = UDim2.fromScale(0.08, 0.12)
			p.Rotation = math.random(0, 360)
			p.Parent = root
			TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad), {
				Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 1.1, 0.1 + math.random() * 0.9),
				Rotation = p.Rotation + 360,
			}):Play()
		end
	elseif kind == "Steam" then
		for i = 1, 3 do
			local d = dot(0.25 + (i - 1) * 0.25, 0.8, 0.22, C.White)
			TweenService:Create(d, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.2 + (i - 1) * 0.3, 0.1), Size = UDim2.fromScale(0.34, 0.34), BackgroundTransparency = 1 }):Play()
		end
	elseif kind == "Spirals" then
		for i = 1, 2 do
			local r = Instance.new("Frame")
			r.BackgroundTransparency = 1
			r.AnchorPoint = Vector2.new(0.5, 0.5)
			r.Position = UDim2.fromScale(0.3 + (i - 1) * 0.4, 0.55)
			r.Size = UDim2.fromScale(0.3, 0.3)
			local cc = Instance.new("UICorner")
			cc.CornerRadius = UDim.new(0.5, 0)
			cc.Parent = r
			local st = Instance.new("UIStroke")
			st.Color = C.Ink
			st.Thickness = 4
			st.Parent = r
			local notch = Instance.new("Frame")
			notch.BackgroundColor3 = C.White
			notch.Size = UDim2.fromScale(0.5, 0.5)
			notch.BorderSizePixel = 0
			notch.Parent = r
			r.Parent = root
			TweenService:Create(r, TweenInfo.new(2, Enum.EasingStyle.Linear), { Rotation = 720 }):Play()
		end
	elseif kind == "Notes" then
		for i = 1, 3 do
			local d = dot(0.2 + (i - 1) * 0.3, 0.75, 0.16, C.Ink)
			local stem = Instance.new("Frame")
			stem.BackgroundColor3 = C.Ink
			stem.BorderSizePixel = 0
			stem.Position = UDim2.fromScale(0.85, -1.6)
			stem.Size = UDim2.new(0, 3, 2, 0)
			stem.Parent = d
			TweenService:Create(d, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.15 + (i - 1) * 0.32, 0.2) }):Play()
		end
	elseif kind == "Tears" then
		for i = 1, 4 do
			local d = dot(if i % 2 == 0 then 0.3 else 0.7, 0.3, 0.14, spec.TearColor or C.Sea, (i - 1) * 0.25)
			TweenService:Create(d, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, (i - 1) * 0.25), { Position = UDim2.fromScale(if i % 2 == 0 then 0.25 else 0.75, 1) }):Play()
		end
	else -- "Bang" and anything new
		text("!")
	end
	local sc = Instance.new("UIScale")
	sc.Scale = Theme.UI.Stamp.PopFrom
	sc.Parent = root
	TweenService:Create(sc, TweenInfo.new(Theme.UI.Stamp.PopTime, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	bb.Parent = anchor
	return bb
end

-- coins arc from the window to your bird (tracking its live position)
local function coinArc(from: Vector3, coins: number, extra: boolean?, onLand: (() -> ())?)
	local CF = Theme.Fx.Coins
	-- a FULL DELIVERY letter (its pay has the "Full" line) throws twice the coins
	local n = math.clamp((CF.Count or 8) * (if extra then 2 else 1), 3, 20)
	local arcT = CF.ArcTime or 0.6
	for i = 1, n do
		task.delay((i - 1) * 0.05, function()
			local coin = Instance.new("Part")
			coin.Shape = Enum.PartType.Cylinder
			coin.Size = Vector3.new(0.25, 1.1, 1.1)
			coin.Color = CF.Color
			coin.Material = Enum.Material.Neon
			coin.Anchored = true
			coin.CanCollide = false
			coin.CanQuery = false
			coin.CanTouch = false
			coin.CastShadow = false
			coin.CFrame = CFrame.new(from)
			coin.Parent = Fx.folder()
			local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 6
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local k = (os.clock() - t0) / arcT
				local ch = Players.LocalPlayer.Character
				local root = ch and ch:FindFirstChild("HumanoidRootPart")
				local to = if root and root:IsA("BasePart") then root.Position else from + Vector3.new(0, 10, 0)
				if k >= 1 or not coin.Parent then
					conn:Disconnect()
					coin:Destroy()
					if i == n then
						local ok, F = pcall(function()
							return require(Ctx.Lib.Kit.UI.Feedback) :: any
						end)
						if ok and F and F.screen then
							pcall(F.float, to + Vector3.new(0, 3, 0), "+" .. tostring(coins), CF.Color)
						end
						Fx.puff(to, CF.Color, 1.4, 0.2)
						if onLand then
							pcall(onLand)
						end
					end
					return
				end
				local mid = (from + to) / 2 + Vector3.new(0, 10, 0) + side
				local a = from:Lerp(mid, k)
				local b = mid:Lerp(to, k)
				coin.CFrame = CFrame.new(a:Lerp(b, k)) * CFrame.Angles(0, os.clock() * 12, math.rad(90))
			end)
		end)
	end
end

local busy: { [string]: boolean } = {}
local queue: { [string]: { any } } = {}

local function run(d: any, mine: boolean)
	local to = tostring(d.to)
	local cf = spotCF(to)
	local function landed()
		Ctx.emit("deliveryLanded", { uid = d.uid, to = to })
	end
	if not cf then
		if mine then
			landed()
		end
		return
	end
	local react = if d.stolen == true then "Sniff" elseif type(d.react) == "string" and RX[d.react] then d.react else "Cheer"
	local text = if type(d.text) == "string" then d.text else ""
	local sc = MailMath.script(react, #text, SB.CharsPerSecond, READ)
	local spot, fig = findSpot(to)
	local t0 = os.clock()
	local function at(t: number)
		local w = t0 + t - os.clock()
		if w > 0 then
			task.wait(w)
		end
	end
	swing(spot, true)
	AudioView.play("Shutters", { at = cf.Position, pitch = 1 })
	local head = anchorPart(cf * CFrame.new(0, 7, -1.5))
	-- the reaction stinger, timed to the pose (Deadpan: one lonely tick INSIDE its long pause)
	task.delay(math.max(0, t0 + AudioView.stingerAt(react, sc) - os.clock()), function()
		AudioView.react(react, head, mine)
	end)
	at(sc.lean)
	if fig and fig:IsA("Model") and not call("lean", fig, true) then
		local m = fig :: Model
		local home = m:GetPivot()
		pcall(m.PivotTo, m, home * CFrame.new(0, 0, -((Theme.Folk.Spot and Theme.Folk.Spot.LeanOut) or 1.5)))
		task.delay(sc.close - sc.lean, function()
			if m.Parent then
				pcall(m.PivotTo, m, home)
			end
		end)
	end
	at(sc.bubble)
	local bb, label = bubble(head)
	-- a Second Copy is read out crossly: a SealRed bubble edge and the SECOND COPY stamp over the window
	if d.second or d.kind == "second" then
		local f = label.Parent
		local st = f and f:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = Theme.Mail.Seal
			st.Thickness = SB.StrokeThickness + 2
		end
		local SC = Content.SecondCopy
		if SC and SC.Stamp then
			Fx.stamp(head.Position + Vector3.new(0, 5, 0), SC.Stamp, Theme.Mail.Seal, C.White)
		end
	end
	-- type the letter out, page by page
	local pages = MailMath.wrap(text, SB.MaxChars or 28)
	local per = (sc.readEnd - sc.bubble) / math.max(1, #pages)
	for pi, page in pages do
		local pStart = os.clock()
		AudioView.voice(to, head, mine) -- one gibberish clip per bubble page
		for ci = 1, #page do
			label.Text = string.sub(page, 1, ci)
			if ci % 2 == 0 then
				RunService.RenderStepped:Wait()
			end
			if os.clock() - pStart > per * 0.7 then
				label.Text = page
				break
			end
		end
		at(sc.bubble + per * pi)
	end
	-- a stolen letter: the reading STOPS, the recipient leans out further and sniffs, sniffs (the pause is the
	-- joke, like Pip's Deadpan); then the side-eye "?" and their StolenBy line
	if react == "Sniff" then
		label.Text = Content.Misc.Sniff or "..."
		if fig and fig:IsA("Model") then
			local m = fig :: Model
			local home = m:GetPivot()
			pcall(m.PivotTo, m, home * CFrame.new(0, 0, -0.8))
			task.delay(sc.react - sc.readEnd, function()
				if m.Parent then
					pcall(m.PivotTo, m, home)
				end
			end)
		end
		for k = 0, 2 do
			task.delay(0.15 + k * 0.42, function()
				if head.Parent then
					Fx.puff(head.Position + head.CFrame.LookVector * -1.6 + Vector3.new(0, 0.4, 0), C.White, 0.6, 0.25)
					local sc2 = label.Parent and label.Parent:FindFirstChildOfClass("UIScale")
					if sc2 then
						sc2.Scale = 1.06
						TweenService:Create(sc2, TweenInfo.new(0.18), { Scale = 1 }):Play()
					end
				end
			end)
		end
	end
	-- the beat, then the reaction with the whole body
	at(sc.react)
	bodyReact(fig, react)
	glyph(head, react)
	if react == "Cheer" then
		Fx.feathers(head.Position, 12, Theme.Fx.Confetti, 6)
	elseif react == "Stomp" then
		Fx.puff(head.Position + Vector3.new(0, 1, 0), C.White, 2, 0.4)
	end
	if mine and (tonumber(d.coins) or 0) > 0 then
		at(sc.coins)
		local full = false
		for _, ln in (if type(d.lines) == "table" then d.lines else {}) do
			if type(ln) == "table" and ln.key == "Full" then
				full = true
			end
		end
		coinArc(head.Position, tonumber(d.coins) or 0, full, landed)
		AudioView.play("Delivered")
		task.delay((Theme.Fx.Coins and Theme.Fx.Coins.ArcTime) or 0.6, function()
			AudioView.play("Coins")
		end)
		local S = Theme.Fx.Stamps.Delivered
		Fx.stamp(head.Position + Vector3.new(0, 3, 0), S.Text, S.Color, S.Stroke)
		Mood.push("Delivery", (Theme.Lighting.Delivery and Theme.Lighting.Delivery.Hold) or 1)
	end
	at(sc.say)
	if type(d.say) == "string" and d.say ~= "" then
		label.Text = d.say
		local f = label.Parent
		if f and f:IsA("GuiObject") then
			local s2 = f:FindFirstChildOfClass("UIScale")
			if s2 then
				s2.Scale = 0.8
				TweenService:Create(s2, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end
	end
	at(sc.close)
	swing(spot, false)
	AudioView.play("Shutters", { at = cf.Position, pitch = 0.85 })
	bb:Destroy()
	Debris:AddItem(head, 0.5)
end

function DeliveryView.play(d: any, mine: boolean)
	if type(d) ~= "table" or type(d.to) ~= "string" then
		return
	end
	local to = d.to
	if busy[to] then
		queue[to] = queue[to] or {}
		table.insert(queue[to], { d = d, mine = mine })
		return
	end
	busy[to] = true
	task.spawn(function()
		local item: any = { d = d, mine = mine }
		while item do
			local ok, err = pcall(run, item.d, item.mine)
			if not ok then
				Ctx.warnOnce("DeliveryView", err)
			end
			local q = queue[to]
			item = if q and #q > 0 then table.remove(q, 1) else nil
		end
		busy[to] = nil
	end)
end

local started = false
function DeliveryView.Start()
	if started then
		return
	end
	started = true
	Ctx.on("delivered", function(d: any)
		DeliveryView.play(d, true)
		if d.finale then
			local ok, F = pcall(function()
				return require(Ctx.Lib.Kit.UI.Feedback) :: any
			end)
			if ok and F and F.screen then
				task.delay(3, function()
					pcall(F.banner, Ctx.fmt(Content.Toasts.Finale, { coins = d.coins or 0 }), Theme.UI.Hud.Coins, 3)
					pcall(F.confetti, 60)
				end)
			end
		end
	end)
	Ctx.on("reading", function(d: any)
		DeliveryView.play(d, false)
	end)
end

return DeliveryView
