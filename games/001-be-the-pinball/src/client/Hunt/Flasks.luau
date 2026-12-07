--!strict
-- Hunt/Flasks: the flasks on the potion pedestals (GDD 11.1; design/contract.md 4.4), built from the GameState
-- attributes Potion_<pedestal>. Bob, spin, a GROW/SHRINK label, the pad ring colour, and the own ball's touch claim
-- (centre within r + Potion.TouchRadius), once per flask instance until it's denied or taken.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flasks = {}

local ctx: any = nil
local Config: any = nil

type Slot = { kind: string, model: Model, instance: number, claimed: boolean, x: number, y: number }
local slots: { [string]: Slot } = {}
local instanceCounter = 0
local folder: Folder? = nil
local IDS = { "P1", "P2", "P3", "RP1", "RP2", "RP3" }

local function padPos(id: string): (number?, number?)
	local L = ctx.Layout
	local p = L and L.Default and L.Default.pedestals and L.Default.pedestals[id]
	if p then
		return p.x, p.y
	end
	local fallback = {
		P1 = { -40, 130 },
		P2 = { 44, 150 },
		P3 = { 0, 120 },
		RP1 = { -20, 170 },
		RP2 = { 60, 236 },
		RP3 = { -62, 240 },
	}
	local f = fallback[id]
	if f then
		return f[1], f[2]
	end
	return nil, nil
end

local function potionLook(kind: string): any
	local P = ctx.Theme and ctx.Theme.Potions
	return P and P[kind]
end

local function label(model: Model, kind: string)
	local Content = ctx.Content
	local text = if kind == "Shrink"
		then (Content and Content.Signs and Content.Signs.PotionShrink and Content.Signs.PotionShrink[1])
		else (Content and Content.Signs and Content.Signs.PotionGrow and Content.Signs.PotionGrow[1])
	if type(text) ~= "string" then
		return
	end
	local adornee = model.PrimaryPart
	if not adornee then
		return
	end
	local UI = ctx.Theme and ctx.Theme.UI
	local size = (UI and UI.TextSize and UI.TextSize.FlaskTag) or 20
	local look = potionLook(kind)
	local gui = Instance.new("BillboardGui")
	gui.Name = "FlaskTag"
	gui.Size = UDim2.fromOffset(size * 5, size * 1.6)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = (UI and UI.Font) or Enum.Font.FredokaOne
	t.TextSize = size
	t.Text = text
	t.TextColor3 = (look and look.Liquid) or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	local stroke = UI and UI.Colors and UI.Colors.TextStroke
	t.TextStrokeColor3 = stroke or Color3.new(0, 0, 0)
	t.Parent = gui
	gui.Parent = model
end

local function setRing(id: string, kind: string?)
	local world = workspace:FindFirstChild("World")
	local tbl = world and world:FindFirstChild("Table")
	local pad = tbl and tbl:FindFirstChild("PotionPad_" .. id)
	local ring = pad and pad:FindFirstChild("Ring", true)
	if not (ring and ring:IsA("BasePart")) then
		return
	end
	local P = ctx.Theme and ctx.Theme.Potions
	if kind and potionLook(kind) then
		ring.Color = potionLook(kind).Liquid
		ring.Transparency = 0 -- the filled pad glows fully (Models.PotionPad default)
	else
		if P and P.PedestalEmpty then
			ring.Color = P.PedestalEmpty
		end
		ring.Transparency = if P and type(P.PedestalEmptyTransparency) == "number" then P.PedestalEmptyTransparency else 0.3
	end
end

local function build(kind: string): Model
	local m = ctx.models("Flask", kind)
	if typeof(m) == "Instance" and m:IsA("Model") then
		ctx.prep(m)
		return m
	end
	local look = potionLook(kind)
	local color = (look and look.Liquid) or (if kind == "Shrink" then Color3.fromRGB(80, 200, 255) else Color3.fromRGB(255, 90, 90))
	local fb = ctx.fallbackModel("Flask", Vector3.new(3, 4, 3), color, 0.2)
	local body = fb.PrimaryPart
	if body then
		body.Material = Enum.Material.Neon
		body.CFrame = CFrame.new(0, 7, 0)
	end
	return fb
end

local function refresh(id: string)
	local kind = ctx.gameState("Potion_" .. id)
	local cur = slots[id]
	if type(kind) ~= "string" or kind == "" then
		if cur then
			cur.model:Destroy()
			slots[id] = nil
		end
		setRing(id, nil)
		return
	end
	if cur and cur.kind == kind then
		return
	end
	if cur then
		cur.model:Destroy()
	end
	local x, y = padPos(id)
	if not x or not y then
		return
	end
	local m = build(kind)
	label(m, kind)
	m.Parent = folder
	instanceCounter += 1
	slots[id] = { kind = kind, model = m, instance = instanceCounter, claimed = false, x = x, y = y }
	setRing(id, kind)
end

function Flasks.Step(_dt: number)
	local now = os.clock()
	local P = ctx.Theme and ctx.Theme.Potions
	local amp = (P and P.BobAmplitude) or 0.6
	local spin = math.rad((P and P.SpinDegPerSec) or 45)
	local ball = ctx.liveBall()
	local r = ctx.radius()
	for id, s in slots do
		s.model:PivotTo(ctx.dinoCFrame(s.x, s.y, math.sin(now * 2) * amp, now * spin))
		if ball and not s.claimed then
			local d = math.sqrt((ball.x - s.x) ^ 2 + (ball.y - s.y) ^ 2)
			if d <= r + Config.Potion.TouchRadius then
				s.claimed = true
				ctx.fire("PotionTouch", { pedestal = id, kind = s.kind })
				ctx.play("PotionTouch", id, ball.x, ball.y, ctx.serverNow())
			end
		end
	end
end

function Flasks.Start(c: any)
	ctx = c
	Config = c.Config
	folder = c.fxFolder("Flasks")
	task.spawn(function()
		local gs = ReplicatedStorage:WaitForChild("GameState", Config.Net.RemotesTimeout)
		while not gs do
			c.warnOnce("gamestate", "GameState not found yet; retrying every 5 s")
			gs = ReplicatedStorage:WaitForChild("GameState", 5)
		end
		local folderGs = gs :: Instance
		for _, id in IDS do
			refresh(id)
			folderGs:GetAttributeChangedSignal("Potion_" .. id):Connect(function()
				refresh(id)
			end)
		end
	end)
	c.on("PotionDenied", function(p)
		local s = type(p.pedestal) == "string" and slots[p.pedestal]
		if s then
			-- denied: someone else got it first; the attribute clears it shortly
			s.claimed = true
		end
	end)
end

return Flasks
