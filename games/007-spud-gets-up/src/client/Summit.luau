--!strict
--[[
	Summit: the M1 test summit, PLANT ME, STAY A WHILE and the planting (ui-engineer; gdd 8, contract 3).
	The sim freezes itself when the touching chair enters the summit box (frozen 2) and thaws on a HOLD press after
	SummitMin (12 s): STAY holds HOLD for one block (app.pulse). The scene runs on the sim's clock:
	  0    "You made it to the top!", the summit music; the bud (Mum's M1 stand-in) starts to open
	  2.5  tonight's cake floats from the bud to Spud: chomp
	  6    Mum's tag card; the climb time (GameEvent Summit {steps, counted}) as a toast
	  12   PLANT ME (CakePink, with a confirm) and STAY A WHILE
	Roaming after STAY: PLANT ME stays on screen (and in Settings). PLANT ME = KitAction Prestige; the server answers
	with Phase Planting, then Restart for the new generation. Planting (3 s): "<variety> is blooming.", a seed rolls
	from the summit down the shaft to the hearth (the camera follows), "Hello, <next variety>!".
	With no server (stub) the client plays the planting locally and starts generation + 1 itself (app.newGen).

	Summit.Start(app)     the bud and tonight's cake glowing at the summit (the climb's beacon from the floor up)
	Summit.begin(app) / Summit.update(app, dt) / Summit.thawed(app) / Summit.plant(app) / Summit.planting(app)
	Summit.time(app, data)   GameEvent Summit
	Summit.state: "off" | "scene" | "roam" | "planting"
	Summit.buttonsVisible() / Summit.stayVisible() / Summit.confirmOpen(): boolean
	Summit.openConfirm(): GuiObject? (the Yes button, for gamepad selection) / Summit.answer(app, yes)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Plane = require(script.Parent.Plane)
local UiKit = require(script.Parent.UiKit)
local Hud = require(script.Parent.Hud)
local Fx = require(script.Parent.Fx)
local Cam = require(script.Parent.Cam)
local Notes = require(script.Parent.Notes)
local Sound = require(script.Parent.Sound)
local Net = require(script.Parent.Net)
local FlowMath = require(script.Parent.FlowMath)
local Input = require(script.Parent.Input)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local Summit = {}

Summit.state = "off"
local fired: { [string]: boolean } = {}
local buttons: Frame? = nil
local confirm: Frame? = nil
local bud: Model? = nil
local cakeModel: Model? = nil
local plantT = 0
local seed: Part? = nil

local function part(parent: Instance, name: string, size: Vector3, color: Color3, shape: Enum.PartType?, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function summitXY(app: any): (number, number)
	local s = app.house and app.house.summit
	if s then
		return (s.x0 + s.x1) / 2, s.y
	end
	return 0, 300
end

local function buildBud(app: any)
	if bud then
		bud:Destroy()
	end
	local x, y = summitXY(app)
	local m = Instance.new("Model")
	m.Name = "SummitBud"
	local stalk = part(m, "Stalk", Vector3.new(0.5, 4, 0.5), Theme.Spud.Mum.Leaves)
	stalk.CFrame = CFrame.new(Plane.point(x + 4, y + 2, 1))
	local b = part(m, "Bud", Vector3.new(2.2, 2.6, 2.2), Theme.Spud.Mum.Petals, Enum.PartType.Ball)
	b.CFrame = CFrame.new(Plane.point(x + 4, y + 5, 1))
	for i = 1, 5 do
		local a = (i - 1) / 5 * math.pi * 2
		local petal = part(m, "Petal", Vector3.new(0.3, 1.8, 1), Theme.Spud.Mum.Petals)
		petal.CFrame = CFrame.new(Plane.point(x + 4 + math.cos(a) * 0.4, y + 5 + math.sin(a) * 0.4, 0.2)) * CFrame.Angles(0, 0, a)
		petal.Transparency = 1
	end
	local centre = part(m, "Centre", Vector3.new(0.9, 0.9, 0.9), Theme.Spud.Mum.Centres, Enum.PartType.Ball, true)
	centre.CFrame = CFrame.new(Plane.point(x + 4, y + 5, 0))
	centre.Transparency = 1
	m.Parent = app.world
	bud = m
	-- tonight's cake: the brightest CakePink in the game, visible from below as the goal
	local okM, Models = pcall(function()
		return require(Shared:WaitForChild("Models", 5) :: any) :: any
	end)
	local c: Model? = nil
	if okM and Models then
		local ok, r = pcall(Models.Cake.build, "Tonight", { anchored = true })
		if ok then
			c = r
		end
	end
	if not c then
		local cm = Instance.new("Model")
		local body = part(cm, "Body", Vector3.new(2.1, 1, 1.4), Theme.Cake.Frosting, nil, false)
		cm.PrimaryPart = body
		c = cm
	end
	local cc = c :: Model
	cc.Name = "TonightCake"
	cc:PivotTo(CFrame.new(Plane.point(x + 4, y + 7.2, 0)))
	cc.Parent = app.world
	local glow = part(cc, "Beacon", Vector3.new(3, 3, 3), Theme.Cake.GlowRing.Color, Enum.PartType.Ball, true)
	glow.Transparency = 0.75
	glow.CFrame = CFrame.new(Plane.point(x + 4, y + 7.6, 1.5))
	local light = Instance.new("PointLight")
	light.Color = Theme.Cake.Frosting
	light.Range = 16
	light.Brightness = 1.5
	light.Shadows = false
	light.Parent = glow
	cakeModel = cc
end

local function setButtons(on: boolean, plantOnly: boolean)
	if buttons then
		-- on touch the row sits above the HOLD button (bottom-left), so a tap on PLANT ME is never a HOLD
		local lift = if Input.device == "Touch" then 28 + Theme.UI.HoldButton.Size + 16 else 30
		buttons.Position = UDim2.new(0.5, 0, 1, -lift)
		buttons.Visible = on
		local stay = buttons:FindFirstChild("Stay") :: GuiObject?
		if stay then
			stay.Visible = not plantOnly
		end
	end
end

function Summit.Start(app: any)
	buildBud(app)
	local row = Instance.new("Frame")
	row.Name = "SummitButtons"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -30)
	row.Size = UDim2.fromOffset(440, Theme.UI.ButtonHeight)
	row.Visible = false
	row.ZIndex = 6
	row.Parent = app.gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 16)
	list.Parent = row
	UiKit.button(row, Content.Summit.Plant, function()
		if confirm then
			confirm.Visible = true
		end
	end, { Name = "Plant", Size = UDim2.fromOffset(200, Theme.UI.ButtonHeight), BackgroundColor3 = Theme.UI.Primary, TextColor3 = Theme.Colors.White, TextSize = Theme.UI.TextSizes.Body })
	UiKit.button(row, Content.Summit.Stay, function()
		if app.pulse then
			app.pulse()
		end
	end, { Name = "Stay", Size = UDim2.fromOffset(200, Theme.UI.ButtonHeight), TextSize = Theme.UI.TextSizes.Body })
	buttons = row
	local c = UiKit.panel(app.gui, { Name = "PlantConfirm", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 190), ZIndex = 8 })
	UiKit.label(c, Content.Summit.PlantConfirm, Theme.UI.TextSizes.Body, { Size = UDim2.new(0.9, 0, 0, 90), Position = UDim2.new(0.05, 0, 0, 10), ZIndex = 8 })
	UiKit.button(c, Content.Summit.Yes, function()
		Summit.answer(app, true)
	end, { Name = "Yes", Size = UDim2.fromOffset(150, Theme.UI.ButtonHeight), Position = UDim2.new(0.5, -160, 1, -70), BackgroundColor3 = Theme.UI.Primary, TextColor3 = Theme.Colors.White, ZIndex = 8 })
	UiKit.button(c, Content.Summit.No, function()
		Summit.answer(app, false)
	end, { Name = "No", Size = UDim2.fromOffset(150, Theme.UI.ButtonHeight), Position = UDim2.new(0.5, 10, 1, -70), ZIndex = 8 })
	confirm = c
	app.plant = function()
		Summit.plant(app)
	end
end

function Summit.begin(app: any)
	Summit.state = "scene"
	table.clear(fired)
	Sound.music("Summit", { fade = 1 })
	Hud.banner(Content.Summit.Arrive, 3)
	Hud.flash(Theme.Colors.FlowerGlow, 0.6, 0.8)
	app.faceFor("Cake", 2.5)
end

local function once(k: string): boolean
	if fired[k] then
		return false
	end
	fired[k] = true
	return true
end

function Summit.update(app: any, dt: number)
	if Summit.state == "scene" then
		local sim = app.loop.sim
		local t = math.max(0, (sim.stepN - (sim.frozenAt or sim.stepN)) * sim.t.Step)
		local b = bud
		if b and t >= 0.5 and once("open") then
			for _, p in b:GetChildren() do
				if p:IsA("BasePart") and (p.Name == "Petal" or p.Name == "Centre") then
					TweenService:Create(p, TweenInfo.new(1.5), { Transparency = 0 }):Play()
				end
			end
		end
		local cm = cakeModel
		if cm and t >= 2.5 and t < 3.5 then
			local rs = app.rs
			local k = (t - 2.5)
			local from = cm:GetPivot().Position
			local to = Plane.point(rs.chairX + 1, rs.chairY + 0.5, -1)
			cm:PivotTo(CFrame.new(from:Lerp(to, math.min(1, k * k + dt * 3))))
		end
		if t >= 3.5 and once("chomp") then
			app.faceFor("Eating", 1.2)
			Sound.play("Chomp")
			local rs = app.rs
			Fx.burst(app.fx, rs.chairX + 1, rs.chairY + 0.5, Theme.Cake.Frosting, 12, 9, 0.24, { up = 5 })
			if cm then
				cm.Parent = nil
			end
		end
		if t >= 6 and once("tag") then
			Notes.show({ Text = Content.Summit.Tag, From = Content.Summit.TagFrom, Hand = "Mum" }, { big = true, time = 6 })
			app.faceFor("Mum", 4)
		end
		if t >= (sim.t.SummitMin or 12) and once("buttons") then
			setButtons(true, false)
			Input.setCursorFree(true) -- a locked mouse can't click PLANT ME; clicking the world locks it again
		end
	elseif Summit.state == "planting" then
		plantT += dt
		local s = seed
		if s then
			-- the seed rolls from the summit down the shaft to the hearth in 3 s; the camera rides along
			local sx, sy = summitXY(app)
			local hx, hy = app.hearthX or -45, 1
			local k = math.clamp(plantT / 3, 0, 1)
			local e = k * k * (3 - 2 * k)
			local x, y = sx + (hx - sx) * e, sy + (hy - sy) * e
			s.CFrame = CFrame.new(Plane.point(x, y + 0.4, -1)) * CFrame.Angles(0, 0, plantT * 8)
			Cam.setOverride(app.cam, x, y + 6, 50, math.min(1, plantT * 2))
		end
		if plantT >= 3 and once("plantDone") then
			if Net.stub or not Net.has("KitAction") then
				app.newGen((app.gen or 0) + 1, nil)
			end
		end
	end
end

function Summit.thawed(_app: any)
	-- STAY A WHILE: roam; PLANT ME stays on screen
	Summit.state = "roam"
	setButtons(true, true)
	Input.setCursorFree(false) -- back to aiming (M frees the cursor for PLANT ME again)
	Notes.hide()
	Sound.music("Climb", { fade = 2 })
end

function Summit.time(_app: any, data: any)
	if type(data.steps) == "number" then
		local txt = FlowMath.timeText(data.steps, 240)
		Hud.toast(string.format(if data.counted then Content.Summit.Time else Content.Summit.TimeUnverified, txt), 5)
	end
end

function Summit.plant(app: any)
	if Summit.state == "planting" then
		return
	end
	setButtons(false, false)
	Sound.play("Plant")
	if not Net.stub and Net.has("KitAction") then
		-- the kit's Prestige only acts with confirm = true (without it, it only previews). The server answers with
		-- Phase Planting, then Restart. A refusal (or no answer) puts the buttons back, so the summit never sticks.
		local res = Net.action("Prestige", true)
		local ok = type(res) == "table" and res.ok == true
		if not ok and Summit.state ~= "planting" and Summit.state ~= "off" then
			setButtons(true, Summit.state == "roam")
		end
	else
		Summit.planting(app)
	end
end

function Summit.planting(app: any)
	if Summit.state == "planting" then
		return
	end
	Summit.state = "planting"
	plantT = 0
	table.clear(fired)
	setButtons(false, false)
	local gen = app.gen or 0
	local name = Content.Varieties[math.min(gen, 5)] or Content.Varieties[0]
	Hud.banner(string.format(Content.Summit.Bloom, name), 2)
	Hud.toast(Content.Summit.Seed, 3)
	Sound.play("Seed")
	local sx, sy = summitXY(app)
	if seed then
		seed:Destroy()
	end
	local s = part(app.world, "Seed", Vector3.new(1, 0.8, 0.8), Theme.Colors.RootBrown, Enum.PartType.Ball)
	s.CFrame = CFrame.new(Plane.point(sx, sy, -1))
	seed = s
end

-- a new generation started (Restart after Planting, or the local stub)
function Summit.reset(app: any)
	Summit.state = "off"
	setButtons(false, false)
	Input.setCursorFree(false)
	if seed then
		seed:Destroy()
		seed = nil
	end
	Cam.setOverride(app.cam, nil)
	buildBud(app)
	local gen = app.gen or 0
	local name = Content.Varieties[math.min(gen, 5)] or Content.Varieties[0]
	if gen > 0 then
		Hud.toast(string.format(Content.Summit.Sprout, name), 3)
		Sound.play("Sprout")
	end
end

function Summit.buttonsVisible(): boolean
	return buttons ~= nil and (buttons :: Frame).Visible
end

-- gamepad / key seams (Pad): STAY on screen, the PLANT ME confirm, and answering it
function Summit.stayVisible(): boolean
	local b = buttons
	local stay = b and b:FindFirstChild("Stay") :: GuiObject?
	return b ~= nil and b.Visible and stay ~= nil and stay.Visible
end

function Summit.confirmOpen(): boolean
	return confirm ~= nil and (confirm :: Frame).Visible
end

function Summit.openConfirm(): GuiObject?
	local c = confirm
	if c then
		c.Visible = true
		return c:FindFirstChild("Yes") :: GuiObject?
	end
	return nil
end

function Summit.answer(app: any, yes: boolean)
	if confirm then
		confirm.Visible = false
	end
	if yes then
		Summit.plant(app)
	end
end

return Summit
