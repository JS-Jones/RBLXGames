--!strict
--[[
	View/Fx: client world effects (style.md "DASH", "Feather poof"; copied from game 004's Fx and trimmed). Every
	effect is a few anchored, non-colliding client parts that clean themselves up. No images, no third-party assets.

	Fx.folder(): Folder                       workspace.CooClientFx
	Fx.feathers(pos, n, colors?, speed?, bias?)   a feather burst that flutters down
	Fx.puff(pos, color, size, time?)          a ball that swells and fades
	Fx.ring(pos, color, radius, axis?)        a flat neon ring that grows and fades (axis = its normal, default up)
	Fx.stamp(pos, text, color, stroke)        a world stamp that rises and fades (DODGE!, CAUGHT! ... later packages)
	Fx.screenStamp(text, color, stroke, y?)   a big screen stamp (DODGE!, DODGED!, CAUGHT!, SNATCH!), one at a time
	Fx.shatter(pos, colors?)                  teacup shards     Fx.splash(pos)   a sea splash
	Fx.speedLines(color?, count?)             screen speed lines sweeping in from the edges (your own DASH)
	Fx.dash(character, isLocal)               wing-tip DashCyan -> white streaks for the dash, feathers shed
	                                          backwards, a cyan wind ring; isLocal adds the speed lines and a soft
	                                          camera kick (the FOV kick is Control/Cam's)
	Fx.Start()                                wires Control's Pilot.dashed (instant) and every other bird's DashAt
]]

local Debris = game:GetService("Debris")
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local Fx = {}

type Map = { [string]: any }

local Theme = Ctx.Theme
local C = Theme.Colors
local F = Theme.Fx
local D = F.Dash
local DASH_T = (Ctx.Config.Dash and Ctx.Config.Dash.Time) or 0.3

local folder: Folder? = nil
function Fx.folder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "CooClientFx"
	n.Parent = workspace
	folder = n
	return n
end

local function part(shape: Enum.PartType?, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function tween(inst: Instance, t: number, props: Map, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function randUnit(): Vector3
	local v = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	return if v.Magnitude < 1e-3 then Vector3.yAxis else v.Unit
end

function Fx.feathers(pos: Vector3, n: number, colors: { Color3 }?, speed: number?, bias: Vector3?)
	local cols = colors or F.Poof.Colors
	local life = F.Poof.Lifetime or 1.2
	local f = Fx.folder()
	for i = 1, n do
		local feather = part(Enum.PartType.Block, Vector3.new(0.12, 0.9, 0.42), cols[(i % #cols) + 1])
		local dir = randUnit() + (bias or Vector3.zero)
		dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.yAxis
		local burst = (speed or 6) * (0.6 + math.random() * 0.6)
		feather.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, 0)
		feather.Parent = f
		local mid = pos + dir * burst
		local rot = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		local t1 = tween(feather, 0.25, { CFrame = CFrame.new(mid) * rot })
		t1.Completed:Once(function()
			if not feather.Parent then
				return
			end
			local fall = mid + Vector3.new((math.random() - 0.5) * 3, -2.5 - math.random() * 2, (math.random() - 0.5) * 3)
			tween(feather, life, {
				CFrame = CFrame.new(fall) * rot * CFrame.Angles(math.random() * 3, 0, math.random() * 3),
				Transparency = 1,
			}, Enum.EasingStyle.Sine)
		end)
		Debris:AddItem(feather, life + 0.4)
	end
end

function Fx.puff(pos: Vector3, color: Color3, size: number, time: number?)
	local t = time or 0.3
	local b = part(Enum.PartType.Ball, Vector3.one * 0.4, color)
	b.Transparency = 0.15
	b.CFrame = CFrame.new(pos)
	b.Parent = Fx.folder()
	tween(b, t, { Size = Vector3.one * size * 2 })
	tween(b, t + 0.15, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Debris:AddItem(b, t + 0.3)
end

function Fx.ring(pos: Vector3, color: Color3, radius: number, axis: Vector3?)
	local r = part(Enum.PartType.Cylinder, Vector3.new(0.3, 1, 1), color, Enum.Material.Neon)
	-- a Cylinder's axis is its X: point X along the normal
	local cf = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	if axis and axis.Magnitude > 1e-3 and math.abs(axis.Unit.Y) < 0.98 then
		cf = CFrame.lookAt(pos, pos + axis.Unit) * CFrame.Angles(0, math.rad(90), 0)
	end
	r.CFrame = cf
	r.Transparency = 0.2
	r.Parent = Fx.folder()
	tween(r, 0.45, { Size = Vector3.new(0.2, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(r, 0.6)
end

function Fx.stamp(pos: Vector3, text: string, color: Color3, stroke: Color3)
	local a = part(Enum.PartType.Block, Vector3.one * 0.2, C.White)
	a.Transparency = 1
	a.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
	a.Parent = Fx.folder()
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 64)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	bb.Adornee = a
	bb.Parent = a
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeColor3 = stroke
	l.TextStrokeTransparency = 0
	l.Rotation = Theme.UI.Stamp.Rotation
	l.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = Theme.UI.Stamp.PopFrom
	sc.Parent = l
	tween(sc, Theme.UI.Stamp.PopTime, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(a, 1.1, { CFrame = a.CFrame + Vector3.new(0, 4, 0) })
	task.delay(Theme.UI.Stamp.Hold, function()
		tween(l, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	Debris:AddItem(a, Theme.UI.Stamp.Hold + 0.5)
end

-- a big screen stamp (style.md "Stamps": FredokaOne, -6 degrees, pop 0.6 -> 1.15 -> 1, hold 0.8 s), above the bird
local stampGui: ScreenGui? = nil
function Fx.screenStamp(text: string, color: Color3, stroke: Color3, y: number?)
	local gui = stampGui
	if not gui or not gui.Parent then
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "CooStamps"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 8
		g.Parent = pg
		stampGui = g
		gui = g
	end
	local g = gui :: ScreenGui
	for _, ch in g:GetChildren() do
		if ch.Name == "Stamp" then
			ch:Destroy() -- one stamp at a time: the newest wins
		end
	end
	local S = Theme.UI.Stamp
	local l = Instance.new("TextLabel")
	l.Name = "Stamp"
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, y or 0.3)
	l.Size = UDim2.fromScale(0.6, 0.16)
	l.Font = Theme.UI.Font
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.Rotation = S.Rotation
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = Theme.UI.TextSizes.Stamp
	cap.MinTextSize = 28
	cap.Parent = l
	local st = Instance.new("UIStroke")
	st.Color = stroke
	st.Thickness = 4
	st.Parent = l
	local sc = Instance.new("UIScale")
	sc.Scale = S.PopFrom
	sc.Parent = l
	l.Parent = g
	tween(sc, S.PopTime * 0.6, { Scale = S.PopPeak }, Enum.EasingStyle.Quad)
	task.delay(S.PopTime * 0.6, function()
		if sc.Parent then
			tween(sc, S.PopTime * 0.4, { Scale = 1 }, Enum.EasingStyle.Quad)
		end
	end)
	task.delay(S.PopTime + S.Hold, function()
		if l.Parent then
			tween(l, 0.25, { TextTransparency = 1 })
			tween(st, 0.25, { Transparency = 1 })
		end
	end)
	Debris:AddItem(l, S.PopTime + S.Hold + 0.4)
end

-- teacups shatter: white and pink shards that bounce out and fall (style.md "Loose crate")
function Fx.shatter(pos: Vector3, colors: { Color3 }?)
	local cols = colors or { C.White, (Theme.Goods and Theme.Goods.Teacups and Theme.Goods.Teacups.Crate) or C.White }
	for i = 1, 14 do
		local s = part(Enum.PartType.Block, Vector3.new(0.35, 0.08, 0.25) * (0.7 + math.random() * 0.8), cols[(i % #cols) + 1], Enum.Material.SmoothPlastic)
		s.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		s.Parent = Fx.folder()
		local d = randUnit()
		local goal = pos + Vector3.new(d.X * 4, math.abs(d.Y) * 2.5 + 0.5, d.Z * 4)
		tween(s, 0.25, { CFrame = CFrame.new(goal) * CFrame.Angles(math.random() * 6, math.random() * 6, 0) }, Enum.EasingStyle.Quad)
		task.delay(0.25, function()
			if s.Parent then
				tween(s, 0.45, { CFrame = CFrame.new(goal - Vector3.new(0, 3, 0)), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		Debris:AddItem(s, 0.8)
	end
	Fx.puff(pos, C.White, 2.5, 0.4)
end

-- into the sea: a white splash ring and a column of droplets
function Fx.splash(pos: Vector3)
	Fx.ring(pos, C.White, 4)
	for _ = 1, 8 do
		local s = part(Enum.PartType.Ball, Vector3.one * (0.4 + math.random() * 0.4), C.White, Enum.Material.SmoothPlastic)
		s.CFrame = CFrame.new(pos)
		s.Parent = Fx.folder()
		local d = randUnit()
		tween(s, 0.35, { CFrame = CFrame.new(pos + Vector3.new(d.X * 2, 3 + math.random() * 3, d.Z * 2)) }, Enum.EasingStyle.Quad)
		task.delay(0.35, function()
			if s.Parent then
				tween(s, 0.35, { CFrame = CFrame.new(pos), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		Debris:AddItem(s, 0.8)
	end
end

-- screen speed lines ------------------------------------------------------------------------------------------------
local speedGui: ScreenGui? = nil
function Fx.speedLines(color: Color3?, count: number?)
	local gui = speedGui
	if not gui or not gui.Parent then
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "CooSpeedLines"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 2
		g.Parent = pg
		speedGui = g
		gui = g
	end
	local g = gui :: ScreenGui
	local n = count or 18
	for i = 1, n do
		local ang = (i / n) * math.pi * 2 + (math.random() - 0.5) * 0.3
		local dir = Vector2.new(math.cos(ang), math.sin(ang))
		local len = 90 + math.random() * 120
		local l = Instance.new("Frame")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.BackgroundColor3 = if i % 3 == 0 then C.White else (color or C.DashCyan)
		l.BackgroundTransparency = 0.25
		l.BorderSizePixel = 0
		l.Size = UDim2.fromOffset(len, 3)
		l.Rotation = math.deg(ang)
		l.Position = UDim2.fromScale(0.5 + dir.X * 0.62, 0.5 + dir.Y * 0.62)
		l.Parent = g
		tween(l, 0.35, {
			Position = UDim2.fromScale(0.5 + dir.X * 0.36, 0.5 + dir.Y * 0.36),
			BackgroundTransparency = 1,
		})
		Debris:AddItem(l, 0.4)
	end
end

-- DASH ----------------------------------------------------------------------------------------------------------------------
local function tipAttachments(root: BasePart, look: Instance?): (Attachment, Attachment)
	local function find(name: string): Attachment?
		local a = if look then look:FindFirstChild(name, true) else nil
		return if a and a:IsA("Attachment") then a else nil
	end
	local half = (Theme.Pigeon.Wingspan or 7.2) / 2
	local function own(name: string, x: number): Attachment
		local a = root:FindFirstChild(name)
		if a and a:IsA("Attachment") then
			return a
		end
		local n = Instance.new("Attachment")
		n.Name = name
		n.Position = Vector3.new(x, 0, 0.6)
		n.Parent = root
		return n
	end
	local l = find("TipL0") or find("WingTipL") or own("CooTipL", -half)
	local r = find("TipR0") or find("WingTipR") or own("CooTipR", half)
	return l, r
end

local function streak(tip: Attachment, secs: number)
	local parent = tip.Parent
	if not parent then
		return
	end
	local a1 = Instance.new("Attachment")
	a1.Name = "CooStreakTop"
	a1.CFrame = tip.CFrame * CFrame.new(0, 0.55, 0)
	a1.Parent = parent
	local tr = Instance.new("Trail")
	tr.Name = "CooDashStreak"
	tr.Attachment0 = tip
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(D.TrailStart, D.TrailEnd)
	tr.Lifetime = D.TrailLifetime
	tr.LightEmission = 0.6
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.WidthScale = NumberSequence.new(1, 0)
	tr.FaceCamera = true
	tr.Parent = parent
	task.delay(secs, function()
		tr.Enabled = false
		task.delay(D.TrailLifetime + 0.05, function()
			tr:Destroy()
			a1:Destroy()
		end)
	end)
end

function Fx.dash(character: Model?, isLocal: boolean)
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local look = character:FindFirstChild("Look")
	local l, r = tipAttachments(root, look)
	streak(l, DASH_T + 0.1)
	streak(r, DASH_T + 0.1)
	local back = -root.CFrame.LookVector
	Fx.feathers(root.Position + back * 1.5, D.FeatherBurst or 6, { C.White, C.PigeonSlate }, 4, back * 1.2)
	Fx.ring(root.Position + back * 2, C.DashCyan, 5, root.CFrame.LookVector)
	if isLocal then
		Fx.speedLines(C.DashCyan, 18)
	end
end

local lastLocalDash = 0
local function watchDash(p: Player)
	p:GetAttributeChangedSignal("DashAt"):Connect(function()
		if p == Players.LocalPlayer and os.clock() - lastLocalDash < 0.6 then
			return -- already played instantly from Pilot.dashed
		end
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		local cam = workspace.CurrentCamera
		-- others' dashes only when near enough to see (phones: no streaks for a bird 900 studs away)
		if root and root:IsA("BasePart") and cam and (root.Position - cam.CFrame.Position).Magnitude < 300 then
			pcall(Fx.dash, ch, p == Players.LocalPlayer)
		end
	end)
end

local started = false
function Fx.Start()
	if started then
		return
	end
	started = true
	Fx.folder()
	for _, p in Players:GetPlayers() do
		watchDash(p)
	end
	Players.PlayerAdded:Connect(watchDash)
	task.spawn(function()
		for _ = 1, 30 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					lastLocalDash = os.clock()
					pcall(Fx.dash, Players.LocalPlayer.Character, true)
				end)
				return
			end
			task.wait(2)
		end
	end)
end

return Fx
