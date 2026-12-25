--!strict
--[[
	View/TargetView: the targets IN THE WORLD (advice core gate must-fix 2, decision 46), so nobody hunts for one
	window among 36 houses with only the compass. Client-side from Layout positions (streaming can't hide it).
	  letter   per tube letter: a SealRed Neon column with a white core rising from the recipient's sill, and an
	           always-on-top pill (envelope, name, distance). The STRONG one (the letter you tapped, else the nearest)
	           is bright; the others are faint and smaller. Within NEAR studs of the strong one: a pulsing SealRed ring at
	           the sill (the delivery radius) and the recipient's window glows (Highlight on Spot_<id>, when streamed in).
	  buyer    the best buyer's Post Chute, the same in CoinGold with a crate glyph, ONLY once you're inside that town
	           (Safe Roof + margin): the compass gets you there, the beam finds the chute.
	  danger   while a hawk dive or a snatch glint is on you, or a crate / letter is falling, everything fades right
	           down, so it never hides the danger (danger is white, decision 13). Near a target the pill goes (the
	           ring and the glow take over).
	UI/Mail feeds the letters (4 Hz), UI/Trade the buyer.
	TargetView.Start()
	TargetView.setLetters(list)   list = { { to, pos: Vector3, name, strong: boolean } }
	TargetView.setBuyer(b?)       b = { town, pos: Vector3, label } or nil
	TargetView.buyerTown(): string?   TargetView.state(): { letters, strong: string?, buyer: boolean, near: boolean, faded: boolean }   (tests)
	PURE: TargetView.look(dist, strong, faded): { shell, core, pill: boolean, pillT, near: boolean }   transparencies
]]
local Ctx = require(script.Parent.Parent.UI.Ctx)
local Who = require(script.Parent.Who)

local Players = Ctx.Players
local RunService = Ctx.RunService

local TargetView = {}

local Theme = Ctx.Theme
local Config = Ctx.Config
local C = Theme.Colors
local NEAR = 60
local HEIGHT = 170
local SILL_R = (Config.Letters and Config.Letters.SillRadius) or 8
local MARGIN = (Config.Full and Config.Full.Margin) or 80

type Spec = { to: string?, town: string?, pos: Vector3, name: string, strong: boolean }
type Mark = {
	kind: string,
	folder: Folder,
	shell: Part,
	core: Part,
	ring: Part,
	anchor: Part,
	pill: BillboardGui,
	frame: Frame,
	name: TextLabel,
	dist: TextLabel,
	hl: Highlight?,
	hlFor: string?,
	spec: Spec?,
}

function TargetView.look(dist: number, strong: boolean, faded: boolean): { [string]: any }
	local near = strong and dist <= NEAR
	local shell, core, pillT = 0.35, 0.15, 0
	if not strong then
		shell, core, pillT = 0.8, 0.7, 0.45
	end
	if faded then
		shell, core, pillT = 0.92, 0.9, 0.8
	end
	return { shell = shell, core = core, pill = dist > 22, pillT = pillT, near = near }
end

local root: Folder? = nil
local function folder(): Folder
	local f = root
	if f and f.Parent then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "CooTargets"
	n.Parent = workspace
	root = n
	return n
end

local function neon(name: string, color: Color3, size: Vector3, shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function makeMark(kind: string): Mark
	local col = if kind == "letter" then Theme.Mail.Seal else Theme.UI.Hud.Coins
	local f = Instance.new("Folder")
	f.Name = "Target_" .. kind
	local shell = neon("Shell", col, Vector3.new(HEIGHT, 2.4, 2.4), Enum.PartType.Cylinder)
	shell.Parent = f
	local core = neon("Core", C.White, Vector3.new(HEIGHT, 0.7, 0.7), Enum.PartType.Cylinder)
	core.Parent = f
	local ring = neon("Ring", col, Vector3.new(0.3, SILL_R * 2, SILL_R * 2), Enum.PartType.Cylinder)
	ring.Transparency = 1
	ring.Parent = f
	local anchor = neon("Anchor", col, Vector3.one * 0.2, Enum.PartType.Block)
	anchor.Transparency = 1
	anchor.Parent = f
	-- the pill: glyph + name + distance, pixel-sized so it reads from across the map
	local bb = Instance.new("BillboardGui")
	bb.Name = "Pill"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(176, 42)
	bb.MaxDistance = 4000
	bb.Adornee = anchor
	local fr = Instance.new("Frame")
	fr.Name = "Back"
	fr.BackgroundColor3 = C.White
	fr.Size = UDim2.fromScale(1, 1)
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = fr
	local st = Instance.new("UIStroke")
	st.Color = C.Ink
	st.Thickness = 3
	st.Parent = fr
	fr.Parent = bb
	local g = Instance.new("Frame")
	g.Name = "Glyph"
	g.BackgroundColor3 = col
	g.AnchorPoint = Vector2.new(0, 0.5)
	g.Position = UDim2.new(0, 6, 0.5, 0)
	g.Size = UDim2.fromOffset(30, 30)
	g.Rotation = if kind == "letter" then 45 else 0
	local gc = Instance.new("UICorner")
	gc.CornerRadius = if kind == "letter" then UDim.new(0.15, 0) else UDim.new(0.5, 0)
	gc.Parent = g
	local gs = Instance.new("UIStroke")
	gs.Color = C.Ink
	gs.Thickness = 2
	gs.Parent = g
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.BackgroundColor3 = if kind == "letter" then C.White else C.Ink
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.5, 0.36)
	inner.Rotation = if kind == "letter" then -45 else 0
	inner.Parent = g
	g.Parent = fr
	local function lab(n: string, x: number, w: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = n
		l.BackgroundTransparency = 1
		l.Position = UDim2.new(0, x, 0.1, 0)
		l.Size = UDim2.new(w, -x, 0.8, 0)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = fr
		return l
	end
	local name = lab("Name", 44, 0.72, C.Ink)
	local dist = lab("Dist", 0, 0.24, C.Ink)
	dist.Position = UDim2.fromScale(0.74, 0.18)
	dist.Size = UDim2.fromScale(0.23, 0.64)
	dist.TextXAlignment = Enum.TextXAlignment.Right
	bb.Parent = anchor
	f.Parent = folder()
	return { kind = kind, folder = f, shell = shell, core = core, ring = ring, anchor = anchor, pill = bb, frame = fr, name = name, dist = dist }
end

local letterMarks: { Mark } = {}
local buyerMark: Mark? = nil
local letters: { Spec } = {}
local buyer: Spec? = nil
local lastState = { letters = 0, strong = nil :: string?, buyer = false, near = false, faded = false }

function TargetView.setLetters(list: { any })
	local out = {}
	for _, s in list or {} do
		if type(s) == "table" and typeof(s.pos) == "Vector3" then
			table.insert(out, { to = s.to, pos = s.pos, name = tostring(s.name or ""), strong = s.strong == true })
		end
	end
	letters = out
end

function TargetView.setBuyer(b: any)
	if type(b) == "table" and typeof(b.pos) == "Vector3" then
		buyer = { town = b.town, pos = b.pos, name = tostring(b.label or ""), strong = true }
	else
		buyer = nil
	end
end

function TargetView.buyerTown(): string?
	local b = buyer
	return if b then b.town else nil
end

function TargetView.state(): { [string]: any }
	return lastState
end

local function hide(m: Mark)
	m.shell.Transparency, m.core.Transparency, m.ring.Transparency = 1, 1, 1
	m.pill.Enabled = false
	if m.hl then
		(m.hl :: Highlight):Destroy()
		m.hl, m.hlFor = nil, nil
	end
end

local function inTown(town: string?, p: Vector3): boolean
	local W = Config.World or {}
	local t = town and W.Towns and W.Towns[town]
	if not t then
		return false
	end
	local L = Ctx.layout()
	local lt = L and L.Towns and L.Towns[town]
	local c = if lt and typeof(lt.center) == "Vector3" then lt.center else t.center
	local r = (t.safe or 220) + MARGIN
	return (Vector3.new(p.X - c.X, 0, p.Z - c.Z)).Magnitude <= r
end

local function danger(): boolean
	local ok, v = pcall(function()
		local TV = require(script.Parent.TelegraphView) :: any
		local LV = require(script.Parent.LooseView) :: any
		return TV.threat() or LV.count() > 0
	end)
	return ok and v == true
end

local function draw(m: Mark, s: Spec, me: Vector3, faded: boolean, t: number): boolean
	local d = Vector3.new(s.pos.X - me.X, 0, s.pos.Z - me.Z).Magnitude
	local lk = TargetView.look(d, s.strong, faded)
	local up = CFrame.new(s.pos + Vector3.new(0, HEIGHT / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	m.shell.CFrame, m.core.CFrame = up, up
	local pulse = 0.5 + 0.5 * math.sin(t * 5)
	m.shell.Transparency = lk.shell + (if s.strong and not faded then pulse * 0.15 else 0)
	m.core.Transparency = lk.core
	m.anchor.CFrame = CFrame.new(s.pos + Vector3.new(0, 9, 0))
	m.pill.Enabled = lk.pill
	m.pill.Size = if s.strong then UDim2.fromOffset(176, 42) else UDim2.fromOffset(128, 30)
	m.frame.BackgroundTransparency = lk.pillT
	for _, l in { m.name, m.dist } do
		l.TextTransparency = lk.pillT
	end
	local st = m.frame:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = lk.pillT
	end
	m.name.Text = s.name
	m.dist.Text = tostring(math.floor(d + 0.5))
	-- near: the ring at the delivery radius, pulsing; the window glows
	m.ring.CFrame = CFrame.new(s.pos - Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	m.ring.Transparency = if lk.near and not faded then 0.35 + pulse * 0.45 else 1
	local glowId = if lk.near and m.kind == "letter" then s.to else nil
	if glowId ~= m.hlFor then
		if m.hl then
			(m.hl :: Highlight):Destroy()
			m.hl = nil
		end
		m.hlFor = nil
		local world = workspace:FindFirstChild("World")
		local spot = glowId and world and world:FindFirstChild("Spot_" .. glowId, true)
		if spot then
			local h = Instance.new("Highlight")
			h.Name = "CooWindowGlow"
			h.FillColor = Theme.Mail.Seal
			h.OutlineColor = C.White
			h.FillTransparency = 0.7
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = spot
			h.Parent = m.folder
			m.hl = h
			m.hlFor = glowId
		end
	end
	if m.hl then
		(m.hl :: Highlight).FillTransparency = if faded then 1 else 0.55 + pulse * 0.3
	end
	return lk.near
end

local function frame()
	local me = Who.root()
	local pos = me and me.Position
	if not pos then
		local ch = Players.LocalPlayer and Players.LocalPlayer.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		pos = if r and r:IsA("BasePart") then r.Position else nil
	end
	local t = os.clock()
	local faded = danger()
	local near = false
	local strong: string? = nil
	for i = 1, math.max(#letters, #letterMarks) do
		local s = letters[i]
		if s and not letterMarks[i] then
			letterMarks[i] = makeMark("letter")
		end
		local m = letterMarks[i]
		if m then
			if s and pos then
				near = draw(m, s, pos, faded, t) or near
				if s.strong then
					strong = s.name
				end
			else
				hide(m)
			end
		end
	end
	local b = buyer
	local showBuyer = b ~= nil and pos ~= nil and inTown(b.town, pos :: Vector3)
	if showBuyer and not buyerMark then
		buyerMark = makeMark("buyer")
	end
	if buyerMark then
		if showBuyer and b and pos then
			draw(buyerMark :: Mark, b, pos, faded, t)
		else
			hide(buyerMark :: Mark)
		end
	end
	lastState = { letters = #letters, strong = strong, buyer = showBuyer, near = near, faded = faded }
end

local started = false
function TargetView.Start()
	if started then
		return
	end
	started = true
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(frame)
		if not ok then
			Ctx.warnOnce("TargetView", err)
		end
	end)
end

return TargetView
