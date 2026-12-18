--!strict
--[[
	Mining (client, Rock Tycoon): input and feedback for mining (contract §2.5; the server owns the swing clock).
	- Input: click/tap and HOLD on a vein (Vein_<id> under World.Veins), hold E / R2 near one (Hud's "ActionKey"), or
	  hold the MINE button (HudSlots "mine", shown whenever a vein is within reach). While held the client sends
	  Mine(veinId) every 0.5 s; release (or walking away) sends Mine("").
	- Looks: the nearest vein in reach gets a gold outline; a hit bar over the vein you mine (MineHits / MineNeed);
	  a pickaxe in your right hand (head colour = Theme.Pickaxes[Pickaxe]) that swings on every server hit; chip
	  cubes and the "Mine" tick per hit; on RockMined the rock pops out of the vein and arcs onto your back with
	  "+1 STONE", RockBreak and a small shake.

	Mining.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Carry = require(script.Parent.Carry)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Mining = {}

local REACH = 10
local RESEND = 0.5

local held: string? = nil -- the vein id being held
local holdSource = "" -- "mouse" | "key" | "button"
local lastSend = 0
local near: Model? = nil
local highlight: Highlight? = nil
local barGui: BillboardGui? = nil
local barFill: Frame? = nil
local pick: { BasePart } = {}
local pickLevel = -1
local swingAt = 0
local lastHits = 0
local mineBtn: Frame? = nil

local function hrp(): BasePart?
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

local function veinsFolder(): Instance?
	return Ctx.find("Veins")
end

local function veinId(m: Model): string
	local id = m:GetAttribute("VeinId")
	if type(id) == "string" and id ~= "" then
		return id
	end
	return (string.gsub(m.Name, "^Vein_", ""))
end

local function veinOf(inst: Instance?): Model?
	local f = veinsFolder()
	local cur = inst
	while cur and f and cur ~= f do
		if cur:IsA("Model") and cur.Parent == f then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function radiusOf(m: Model): number
	local ok, _cf, size = pcall(function()
		return m:GetBoundingBox()
	end)
	if ok and typeof(size) == "Vector3" then
		return math.max(size.X, size.Z) / 2
	end
	return 3
end

local function veinPos(m: Model): Vector3
	local core = m.PrimaryPart or m:FindFirstChild("Core")
	if core and core:IsA("BasePart") then
		return core.Position
	end
	return m:GetPivot().Position
end

local function rocksLeft(m: Model): number
	local v = m:GetAttribute("Rocks")
	return if type(v) == "number" then v else 1
end

-- The server's reach (contract §2.5; QA m-3): flat distance from the vein's Anchors floor spot <= Config.Mine.Reach +
-- Small/BigRadius, |dy| <= 12. The client keeps 0.5 studs inside it so a shown MINE is always accepted.
local MARGIN = 0.5
local anchorOf: { [string]: { pos: Vector3, big: boolean } } = {}
do
	local mod = Ctx.Shared:FindFirstChild("Anchors")
	local ok, A = pcall(function()
		return if mod and mod:IsA("ModuleScript") then (require(mod) :: any) else nil
	end)
	if ok and type(A) == "table" and type(A.Veins) == "table" then
		for _, list in A.Veins do
			for _, e in list do
				if type(e) == "table" and type(e.id) == "string" and typeof(e.pos) == "Vector3" then
					anchorOf[e.id] = { pos = e.pos, big = e.big == true }
				end
			end
		end
	end
end

local function inReach(m: Model, root: BasePart): boolean
	local a = anchorOf[veinId(m)]
	local p = if a then a.pos else veinPos(m)
	local r = if a and a.big then Ctx.cfg("Mine.BigRadius", 4.5) elseif a then Ctx.cfg("Mine.SmallRadius", 3) else radiusOf(m)
	local flat = Vector3.new(p.X - root.Position.X, 0, p.Z - root.Position.Z).Magnitude
	return flat <= Ctx.cfg("Mine.Reach", REACH) + r - MARGIN and math.abs(p.Y - root.Position.Y) <= 12
end

local function nearestVein(): Model?
	local root = hrp()
	local f = veinsFolder()
	if not root or not f then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, m in f:GetChildren() do
		if m:IsA("Model") and rocksLeft(m) > 0 then
			local p = veinPos(m)
			local d = (p - root.Position).Magnitude
			if d < bestD and inReach(m, root) then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function findVein(id: string): Model?
	local f = veinsFolder()
	if not f then
		return nil
	end
	local m = f:FindFirstChild("Vein_" .. id)
	if m and m:IsA("Model") then
		return m
	end
	for _, c in f:GetChildren() do
		if c:IsA("Model") and veinId(c) == id then
			return c
		end
	end
	return nil
end

local function stop()
	if held then
		held = nil
		holdSource = ""
		Ctx.send("Mine", "")
	end
end

local function start(m: Model?, source: string)
	if not m then
		return
	end
	local id = veinId(m)
	if held == id then
		return
	end
	held = id
	holdSource = source
	lastSend = os.clock()
	Ctx.send("Mine", id)
end

-- Input -------------------------------------------------------------------------------------------------------------
local function rayVein(pos: Vector2): Model?
	local cam = workspace.CurrentCamera
	local f = veinsFolder()
	if not cam or not f then
		return nil
	end
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { f }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	return if hit then veinOf(hit.Instance) else nil
end

local function bindInput()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local m = rayVein(Vector2.new(input.Position.X, input.Position.Y))
			if m then
				local root = hrp()
				if root and not inReach(m, root) then
					Feedback.toast(Content.Mining.TooFar, "bad")
					return
				end
				start(m, "mouse")
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if holdSource == "mouse" and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			stop()
		end
	end)
	Ctx.on("ActionKey", function(on: boolean)
		if on then
			start(nearestVein(), "key")
		elseif holdSource == "key" then
			stop()
		end
	end)
end

local function buildButton()
	local holder = Instance.new("Frame")
	holder.Name = "MineSlot"
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = Hud.screen
	Hud.slot(holder, "mine")
	local b = Instance.new("TextButton")
	b.Name = "Mine"
	b.Size = UDim2.fromScale(1, 1)
	b.BackgroundColor3 = C.Forge
	b.AutoButtonColor = false
	b.Text = ""
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = b
	local st = Instance.new("UIStroke")
	st.Color = C.Flash
	st.Thickness = 4
	st.Transparency = 0.2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	b.Parent = holder
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.1, 0.22)
	l.Size = UDim2.fromScale(0.8, 0.36)
	l.Font = UI.Font
	l.TextScaled = true
	l.TextColor3 = C.Flash
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.Text = Content.Buttons.Mine
	l.Parent = b
	local sub = l:Clone()
	sub.Font = UI.FontBody
	sub.Position = UDim2.fromScale(0.15, 0.6)
	sub.Size = UDim2.fromScale(0.7, 0.2)
	sub.Text = ""
	sub.Parent = b
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			start(nearestVein(), "button")
			TweenService:Create(b, TweenInfo.new(0.08), { Size = UDim2.fromScale(0.9, 0.9), Position = UDim2.fromScale(0.05, 0.05) }):Play()
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if holdSource == "button" then
				stop()
			end
			TweenService:Create(b, TweenInfo.new(0.08), { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 0) }):Play()
		end
	end)
	mineBtn = holder
	RunService.Heartbeat:Connect(function()
		sub.Text = Hud.inputLabel("Mine")
	end)
end

-- Looks -------------------------------------------------------------------------------------------------------------
local function setHighlight(m: Model?)
	local h = highlight
	if not h then
		local nh = Instance.new("Highlight")
		nh.Name = "RTVeinOutline"
		nh.FillTransparency = 1
		nh.OutlineColor = C.Gold
		nh.OutlineTransparency = 0.2
		nh.DepthMode = Enum.HighlightDepthMode.Occluded
		nh.Parent = workspace
		highlight = nh
		h = nh
	end
	(h :: Highlight).Adornee = m
	;(h :: Highlight).Enabled = m ~= nil
end

local function buildBar()
	local bb = Instance.new("BillboardGui")
	bb.Name = "RTMineBar"
	bb.Size = UDim2.fromOffset(120, 18)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	bb.AlwaysOnTop = true
	bb.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = C.Board
	back.BackgroundTransparency = 0.15
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = back
	local st = Instance.new("UIStroke")
	st.Color = C.Flash
	st.Thickness = 2
	st.Parent = back
	back.Parent = bb
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.Gold
	local cr2 = cr:Clone()
	cr2.Parent = fill
	fill.Parent = back
	bb.Parent = LocalPlayer:WaitForChild("PlayerGui")
	barGui, barFill = bb, fill
end

local function chips(pos: Vector3, color: Color3, n: number)
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Size = Vector3.one * ((Theme.MineFx and Theme.MineFx.ChipSize) or 0.5)
		p.Color = color
		p.Material = Enum.Material.Slate
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.Parent = workspace
		p.AssemblyLinearVelocity = Vector3.new(math.random(-12, 12), math.random(10, 22), math.random(-12, 12))
		Debris:AddItem(p, 0.7)
		TweenService:Create(p, TweenInfo.new(0.7), { Transparency = 1 }):Play()
	end
end

local function hitFx()
	local id = LocalPlayer:GetAttribute("Mining")
	if type(id) ~= "string" or id == "" then
		return
	end
	local m = findVein(id)
	if not m then
		return
	end
	local root = hrp()
	local p = veinPos(m)
	local toward = if root then (root.Position - p) * Vector3.new(1, 0, 1) else Vector3.zero
	local face = p + (if toward.Magnitude > 0.1 then toward.Unit * radiusOf(m) * 0.8 else Vector3.zero) + Vector3.new(0, 1, 0)
	local look = Ctx.oreLook(tostring(m:GetAttribute("Tier") or "stone"))
	chips(face, look.Rock or C.Cliff, (Theme.MineFx and Theme.MineFx.ChipCubes) or 3)
	Audio.play("Mine", 0.9 + math.random() * 0.2, 0.55) -- AudioIds.Sfx.Mine (silent while 0)
	if not Audio.has("Mine") then
		Audio.play("Click", 0.6 + math.random() * 0.1, 0.35) -- fallback tick until Mine is uploaded
	end
	swingAt = os.clock()
	local core = m.PrimaryPart
	if core then
		local base = core.CFrame
		core.CFrame = base * CFrame.new(math.random(-1, 1) * 0.15, 0, math.random(-1, 1) * 0.15)
		task.delay(0.06, function()
			if core.Parent then
				core.CFrame = base
			end
		end)
	end
end

local function rockFly(p: any)
	if type(p) ~= "table" then
		return
	end
	local m = findVein(tostring(p.vein or ""))
	local from = if m then veinPos(m) + Vector3.new(0, 2, 0) else nil
	local tier = tostring(p.tier or "stone")
	local look = Ctx.oreLook(tier)
	Audio.play("RockBreak", 1, 0.7) -- AudioIds.Sfx.RockBreak (silent while 0)
	Audio.play("MineCrit", 1, 0.5) -- the critical swing: the hit that breaks a rock loose
	Audio.play("Whump", if Audio.has("RockBreak") then 1.1 else 0.8, if Audio.has("RockBreak") then 0.4 else 0.6)
	HudKit.shake(0.12, 0.15)
	if from then
		chips(from, look.Ore or C.Marble, (Theme.MineFx and Theme.MineFx.BreakCubes) or 8)
		local rock = Instance.new("Part")
		rock.Size = Vector3.one * ((Theme.Ball and Theme.Ball.RockSize) or 2)
		rock.Color = look.Ore or C.Marble
		rock.Material = look.OreMaterial or Enum.Material.Slate
		rock.Anchored = true
		rock.CanCollide = false
		rock.CanQuery = false
		rock.CanTouch = false
		rock.CFrame = CFrame.new(from)
		rock.Parent = workspace
		local t0 = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function()
			local u = math.clamp((os.clock() - t0) / 0.45, 0, 1)
			local to = Carry.rockAnchor() or from
			local pos = from:Lerp(to, u) + Vector3.new(0, math.sin(u * math.pi) * 6, 0)
			rock.CFrame = CFrame.new(pos) * CFrame.Angles(u * 8, u * 5, 0)
			rock.Size = Vector3.one * ((Theme.Ball and Theme.Ball.RockSize) or 2) * (1 - 0.5 * u)
			if u >= 1 then
				if conn then
					conn:Disconnect()
				end
				rock:Destroy()
			end
		end)
		pcall(Feedback.float, from + Vector3.new(0, 3, 0), FallMath.fill(Content.Mining.RockPop, string.upper(Ctx.rockName(tier))), look.Ore or C.Flash)
	end
	if (tonumber(p.left) or 1) <= 0 then
		Feedback.toast(Content.Mining.MinedOut, "info", 3)
	end
end

-- The pickaxe in your hand ---------------------------------------------------------------------------------------------
local pickSkin = ""
local function buildPick(level: number)
	for _, q in pick do
		q:Destroy()
	end
	table.clear(pick)
	pickLevel = level
	if level <= 0 then
		return
	end
	local spec = Theme.Pickaxes[math.clamp(level, 1, #Theme.Pickaxes)] or {}
	local function mk(name: string, size: Vector3, color: Color3, mat: Enum.Material): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = workspace
		table.insert(pick, p)
		return p
	end
	mk("PickHandle", Vector3.new(0.3, 3.2, 0.3), Theme.PickaxeHandle or C.Wood, Enum.Material.Wood)
	-- a Shop pickaxe skin (PickSkin) recolours the head; looks only
	local skin = Ctx.shopLook("PickSkin")
	local headColor = if skin and typeof(skin.color) == "Color3" then skin.color else (spec.Head or C.Steel)
	local headMat = if skin and skin.neon then Enum.Material.Neon elseif skin then Enum.Material.Metal else (spec.Material or Enum.Material.Metal)
	local head = mk("PickHead", Vector3.new(2.6, 0.45, 0.45), headColor, headMat)
	if skin and typeof(skin.color2) == "Color3" then
		local hl = Instance.new("SelectionBox")
		hl.Adornee = head
		hl.Color3 = skin.color2
		hl.LineThickness = 0.04
		hl.SurfaceTransparency = 1
		hl.Parent = head
	end
end

local function pickStep()
	local level = tonumber(LocalPlayer:GetAttribute("Pickaxe")) or 0
	local skinId = tostring(LocalPlayer:GetAttribute("PickSkin") or "")
	if level ~= pickLevel or skinId ~= pickSkin then
		pickSkin = skinId
		buildPick(level)
	end
	if #pick < 2 then
		return
	end
	local char = LocalPlayer.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
	local carrying = (tonumber(LocalPlayer:GetAttribute("Carry")) or 0) > 0
	if not hand or not hand:IsA("BasePart") or carrying then
		for _, q in pick do
			q.CFrame = CFrame.new(0, -500, 0)
		end
		return
	end
	local u = math.clamp((os.clock() - swingAt) / 0.25, 0, 1)
	local swing = math.sin(u * math.pi) * math.rad(-80)
	local grip = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.5, 0) * CFrame.Angles(math.rad(-90) + swing, 0, 0)
	pick[1].CFrame = grip * CFrame.new(0, 1.2, 0)
	pick[2].CFrame = grip * CFrame.new(0, 2.7, 0)
end

local function step()
	local root = hrp()
	local onLedge = LocalPlayer:GetAttribute("OnLedge") == true
	local n = if root and not onLedge then nearestVein() else nil
	if n ~= near then
		near = n
		setHighlight(n)
	end
	local btn = mineBtn
	if btn then
		local want = n ~= nil or held ~= nil
		if want ~= btn.Visible then
			btn.Visible = want
		end
	end
	-- keep the server's hold alive; drop it when out of reach or mined out
	if held then
		local m = findVein(held)
		if not m or not root or not inReach(m, root) or rocksLeft(m) <= 0 then
			stop()
		elseif os.clock() - lastSend >= RESEND then
			lastSend = os.clock()
			Ctx.send("Mine", held)
		end
	end
	-- hit bar
	local bb, fill = barGui, barFill
	local mining = LocalPlayer:GetAttribute("Mining")
	if bb and fill then
		local m = if type(mining) == "string" and mining ~= "" then findVein(mining) else nil
		if m then
			bb.Adornee = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
			bb.Enabled = true
			local need = math.max(1, tonumber(LocalPlayer:GetAttribute("MineNeed")) or 1)
			local hits = tonumber(LocalPlayer:GetAttribute("MineHits")) or 0
			fill.Size = UDim2.fromScale(math.clamp(hits / need, 0, 1), 1)
		else
			bb.Enabled = false
		end
	end
	pickStep()
end

function Mining.Start()
	bindInput()
	buildButton()
	buildBar()
	LocalPlayer:GetAttributeChangedSignal("MineHits"):Connect(function()
		local h = tonumber(LocalPlayer:GetAttribute("MineHits")) or 0
		if h > lastHits then
			hitFx()
		end
		lastHits = h
	end)
	Ctx.on("GE:RockMined", rockFly)
	LocalPlayer.CharacterAdded:Connect(function()
		stop()
	end)
	RunService.RenderStepped:Connect(step)
end

return Mining
