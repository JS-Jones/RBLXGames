--!strict
--[[
	Machine (client): moves the shared Jackpot Bin from Motion.cupX every frame (drift in machine time + the jackpot
	DASH in wall time), plays "THE CUP IS COMING!" for everyone when a dash is planned (workspace CupDash* attributes),
	writes the bin value labels from GameState.binMult (pop on Upgraded binPower), flashes pegs and bins, hides
	unlocked floors' lock bars (Lock_<k>_<W|E>), and plays the server-wide ticket fountain. The rings live in Rings.

	Machine.Start()
	Machine.flashPeg(id, color?): Vector3?   flash a peg/kicker white (or `color`); returns its world position
	Machine.pegPos(id): Vector3?
	Machine.flashBin(bin, color?)            Machine.binPos(bin): Vector3     Machine.binText(bin): string?
	Machine.cupPos(): Vector3                Machine.cupX(t?): number         Machine.dashing(): boolean
	Machine.fountain(seconds)                ticket rain from the crown (everyone)
	Machine.shatterLock(floor)               sparkle + hide that floor's lock bars (both ends)
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Machine = {}

local model: Instance? = nil
local pegs: { [number]: BasePart } = {}
local pegBase: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
local pegTweens: { [BasePart]: Tween } = {}
local bins: { [number]: BasePart } = {}
local binLabels: { [number]: { TextLabel } } = {}
local cup: Model? = nil
local cupBase: CFrame? = nil
local cupHighlight: Highlight? = nil
local cupTrail: Trail? = nil
local hiddenLocks: { [number]: boolean } = {}
local dashSeen: number? = nil
local dashUntil = 0

local function attrs(): { [string]: any }
	return workspace:GetAttributes()
end

function Machine.cupX(t: number?): number
	local Motion = Ctx.Motion
	local now = t or Ctx.now()
	if Motion then
		local ok, x = pcall(Motion.cupX, attrs(), now)
		if ok and type(x) == "number" then
			return x
		end
	end
	return 0
end

function Machine.dashing(): boolean
	return Ctx.now() < dashUntil
end

function Machine.cupPos(): Vector3
	return Vector3.new(Machine.cupX(), 9, Ctx.BoardZ)
end

function Machine.pegPos(id: number): Vector3?
	local p = pegs[id]
	if p then
		return Vector3.new(p.Position.X, p.Position.Y, Ctx.GlassZ)
	end
	local byId = Ctx.Layout.PegById
	local peg = type(byId) == "table" and byId[id]
	if type(peg) == "table" then
		return Vector3.new(peg.x, peg.y, Ctx.GlassZ)
	end
	for _, k in Ctx.Layout.Kickers or {} do
		if k.id == id then
			return Vector3.new(k.bx, k.by, Ctx.GlassZ)
		end
	end
	return nil
end

function Machine.flashPeg(id: number, color: Color3?): Vector3?
	local p = pegs[id]
	if p then
		local base = pegBase[p]
		if not base then
			base = { color = p.Color, material = p.Material }
			pegBase[p] = base
		end
		local old = pegTweens[p]
		if old then
			old:Cancel()
		end
		local f = Theme.Fall.PegFlash
		p.Color = color or f.Color
		p.Material = Enum.Material.Neon
		local tw = TweenService:Create(p, TweenInfo.new(f.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, f.Hold), { Color = base.color })
		pegTweens[p] = tw
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				p.Material = base.material
				pegTweens[p] = nil
			end
		end)
		tw:Play()
	end
	return Machine.pegPos(id)
end

function Machine.binPos(bin: number): Vector3
	local p = bins[bin]
	if p then
		return Vector3.new(p.Position.X, 4, Ctx.GlassZ)
	end
	return Vector3.new(-60 + 10 * bin, 4, Ctx.GlassZ)
end

function Machine.binText(bin: number): string?
	local list = binLabels[bin]
	if list and list[1] then
		return list[1].Text
	end
	return nil
end

-- Bin value labels -------------------------------------------------------------------------------------------------
local function binMults(state: any): { number }
	if type(state) == "table" and type(state.binMult) == "table" and #state.binMult >= 11 then
		return state.binMult
	end
	local level = if type(state) == "table" and type(state.upgrades) == "table" then tonumber(state.upgrades.binPower) or 1 else 1
	local out = {}
	for i, m in (Ctx.Config.Bins and Ctx.Config.Bins.Mult) or {} do
		out[i] = m * (1 + Ctx.cfg("Pay.BinPowerStep", 0.25) * (level - 1))
	end
	return out
end

local function popLabel(l: TextLabel, color: Color3?)
	local B = Theme.BinLabel or { Pop = 1.4, FlashColor = Theme.Colors.Gold, FlashTime = 0.4 }
	local sc = l:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = l
	sc.Scale = B.Pop
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local base = Theme.Colors.Flash
	l.TextColor3 = color or B.FlashColor
	TweenService:Create(l, TweenInfo.new(B.FlashTime), { TextColor3 = base }):Play()
end

local function applyBinLabels(state: any, pop: boolean)
	local mults = binMults(state)
	local changed = false
	for i, m in mults do
		local text = FallMath.fill(Content.Fall.Bin, FallMath.mult(m))
		for _, l in binLabels[i] or {} do
			if l.Text ~= text then
				l.Text = text
				changed = true
			end
		end
	end
	if pop and changed then
		for i in mults do
			for _, l in binLabels[i] or {} do
				task.delay(0.03 * math.abs(i - 6), function()
					popLabel(l)
				end)
			end
		end
	end
end

function Machine.flashBin(bin: number, color: Color3?)
	local p = bins[bin]
	if not p then
		return
	end
	local c = color or Theme.Bins[bin] or Theme.Colors.Flash
	local baseColor = p.Color
	local baseMat = p.Material
	p.Color = Theme.Colors.Flash
	p.Material = Enum.Material.Neon
	local tw = TweenService:Create(p, TweenInfo.new(0.35), { Color = c })
	tw.Completed:Once(function()
		p.Color = baseColor
		p.Material = baseMat
	end)
	tw:Play()
end

-- A tall neon light beam up a bin's column (the ×25 landing).
function Machine.beam(bin: number)
	local pos = Machine.binPos(bin)
	local b = Instance.new("Part")
	b.Name = "BinBeam"
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Material = Enum.Material.Neon
	b.Color = Theme.Bins[bin] or Theme.Colors.Gold
	b.Size = Vector3.new(8, 120, 1)
	b.CFrame = CFrame.new(pos.X, 60, Ctx.BoardZ + 2)
	b.Transparency = 0.25
	b.Parent = workspace
	TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(1, 120, 1) }):Play()
	Debris:AddItem(b, 1)
end

function Machine.fountain(seconds: number)
	local anchor = model and model:FindFirstChild("Fountain", true)
	local origin = if anchor and anchor:IsA("BasePart") then anchor.Position else Vector3.new(0, 128, Ctx.BoardZ)
	local colors = Theme.Fall.Tickets
	local rng = Random.new()
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			for _ = 1, 4 do
				local p = Instance.new("Part")
				p.Name = "Ticket"
				p.Size = Vector3.new(1.6, 0.15, 0.9)
				p.Material = Enum.Material.Neon
				p.Color = colors[rng:NextInteger(1, #colors)]
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.CFrame = CFrame.new(origin) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
				p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-28, 28), rng:NextNumber(45, 75), rng:NextNumber(5, 40))
				p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
				p.Parent = workspace
				Debris:AddItem(p, 3.5)
			end
			task.wait(0.06)
		end
	end)
end

local function lockModels(floor: number): { Instance }
	local out = {}
	local decks = model and model:FindFirstChild("Decks")
	if decks then
		for _, name in { "Lock_" .. floor .. "_W", "Lock_" .. floor .. "_E", "Lock_" .. floor } do
			local l = decks:FindFirstChild(name)
			if l then
				table.insert(out, l)
			end
		end
	end
	return out
end

local function hideLock(floor: number)
	if hiddenLocks[floor] then
		return
	end
	local locks = lockModels(floor)
	if #locks == 0 then
		return
	end
	hiddenLocks[floor] = true
	for _, lock in locks do
		local list = lock:GetDescendants()
		table.insert(list, lock)
		for _, d in list do
			if d:IsA("BasePart") then
				d.Transparency = 1
				d.CanCollide = false
			elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") then
				(d :: any).Enabled = false
			end
		end
	end
end

function Machine.shatterLock(floor: number)
	if hiddenLocks[floor] then
		return
	end
	local rng = Random.new()
	for _, lock in lockModels(floor) do
		local pos: Vector3? = nil
		if lock:IsA("BasePart") then
			pos = lock.Position
		elseif lock:IsA("Model") then
			pos = lock:GetPivot().Position
		end
		if pos then
			for _ = 1, 18 do
				local p = Instance.new("Part")
				p.Size = Vector3.new(0.8, 0.8, 0.8)
				p.Material = Enum.Material.Neon
				p.Color = if rng:NextNumber() < 0.5 then Theme.Colors.Pink else Ctx.gem(floor)
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CFrame = CFrame.new(pos + Vector3.new(0, rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)))
				p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-20, 20), rng:NextNumber(10, 35), rng:NextNumber(-20, 20))
				p.Parent = workspace
				Debris:AddItem(p, 1.6)
			end
		end
	end
	hideLock(floor)
end

local function applyLocks(state: any)
	if type(state) ~= "table" then
		return
	end
	local top = tonumber(state.topFloor) or 1
	for k = 2, math.min(top, Ctx.floors()) do
		hideLock(k)
	end
end

local function highlight(target: Instance?, color: Color3): Highlight?
	if not target then
		return nil
	end
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = color
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = target
	h.Parent = target
	return h
end

-- The siren cue (audio.md): a 3.0 s wail, stopped at the catch (the jackpot ball lands) or when the hold ends.
-- Silent-safe: with no Siren ID the existing Riser stands in.
local sirenSound: Sound? = nil
local function stopSiren()
	local snd = sirenSound
	sirenSound = nil
	if snd and snd.Parent then
		snd:Stop()
		snd:Destroy()
	end
end
Machine.stopSiren = stopSiren

local function siren(t0: number, hold: number)
	stopSiren()
	local snd = Audio.handle("Siren", 1, 0.7)
	if not snd then
		Audio.play("Riser", 1.15, 0.7)
		return
	end
	sirenSound = snd
	task.delay(math.clamp(hold - Ctx.now(), 0.5, 3.2), function()
		if dashSeen == t0 and sirenSound == snd then
			stopSiren()
		end
	end)
end

-- The cup dash ("THE CUP IS COMING!"): planned by the server as workspace attributes; everyone sees it.
local function checkDash(a: { [string]: any }, now: number)
	local t0, back = a.CupDashT0, a.CupDashBack
	if type(t0) ~= "number" or type(back) ~= "number" or t0 == dashSeen or now >= back then
		return
	end
	dashSeen = t0
	dashUntil = back
	local hold = if type(a.CupDashHold) == "number" then a.CupDashHold else back
	Feedback.banner(Content.Fall.CupComing, Theme.Colors.Gold, math.clamp(hold - now, 1.2, 3))
	siren(t0, hold)
	Ctx.emit("CupDash", { t0 = t0, t1 = a.CupDashT1, x = a.CupDashX, hold = hold, back = back })
end

local function step(_dt: number)
	local now = Ctx.now()
	local a = attrs()
	checkDash(a, now)
	-- The cup is drawn on the balls' replay clock so the jackpot ball lands in it on screen.
	local c = cup
	local cb = cupBase
	if c and cb then
		local x = Machine.cupX(now - Ctx.cfg("Net.RenderDelay", 0.12))
		c:PivotTo(CFrame.new(x, cb.Position.Y, cb.Position.Z) * cb.Rotation)
	end
	local busy = now < dashUntil
	local h = cupHighlight
	if h then
		h.OutlineTransparency = if busy then 0.5 - 0.5 * math.abs(math.sin(now * 9)) else 1
	end
	local tr = cupTrail
	if tr then
		tr.Enabled = busy
	end
end

local function index(m: Instance)
	local pegFolder = m:FindFirstChild("Pegs")
	if pegFolder then
		for _, p in pegFolder:GetDescendants() do
			local id = p:GetAttribute("PegId")
			if p:IsA("BasePart") and type(id) == "number" then
				pegs[id] = p
			end
		end
	end
	local kick = m:FindFirstChild("Kickers")
	if kick then
		for _, p in kick:GetDescendants() do
			local id = p:GetAttribute("PegId")
			if p:IsA("BasePart") and type(id) == "number" then
				pegs[id] = p
			end
		end
	end
	local binFolder = m:FindFirstChild("Bins")
	if binFolder then
		table.clear(binLabels)
		for _, p in binFolder:GetDescendants() do
			local b = p:GetAttribute("Bin")
			if p:IsA("BasePart") and type(b) == "number" then
				bins[b] = p
				local v = p:FindFirstChild("Value", true)
				if v and v:IsA("TextLabel") then
					binLabels[b] = binLabels[b] or {}
					table.insert(binLabels[b], v)
				end
			end
		end
		-- The plinth strip: BinLabels.Value_<i>
		local strip = binFolder:FindFirstChild("BinLabels", true) or m:FindFirstChild("BinLabels", true)
		if strip then
			for _, d in strip:GetDescendants() do
				local i = tonumber(string.match(d.Name, "^Value_(%d+)$"))
				if i and d:IsA("TextLabel") then
					binLabels[i] = binLabels[i] or {}
					table.insert(binLabels[i], d)
				end
			end
		end
	end
	local jb = m:FindFirstChild("JackpotBin")
	if jb and jb:IsA("Model") then
		cup = jb
		cupBase = jb:GetPivot()
		if not cupHighlight then
			cupHighlight = highlight(jb, Theme.Colors.Gold)
		end
		local core = jb.PrimaryPart
		if core and not cupTrail then
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, -2, 0)
			a0.Parent = core
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, 2, 0)
			a1.Parent = core
			local t = Instance.new("Trail")
			t.Attachment0 = a0
			t.Attachment1 = a1
			t.Lifetime = 0.35
			t.LightEmission = 1
			t.Color = ColorSequence.new(Theme.Colors.Gold, Theme.Colors.Flash)
			t.Transparency = NumberSequence.new(0.2, 1)
			t.Enabled = false
			t.Parent = core
			cupTrail = t
		end
	end
end

function Machine.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local m = world and world:WaitForChild("Machine", 30)
		if not m then
			warn("[MBD] workspace.World.Machine not found")
			return
		end
		model = m
		-- Pegs and bins may stream in a moment after the model; index a few times.
		for _ = 1, 3 do
			index(m)
			applyBinLabels(Ctx.state, false)
			task.wait(1)
		end
		applyLocks(Ctx.state)
	end)
	RunService:BindToRenderStep("MBDMachine", Enum.RenderPriority.Camera.Value - 30, step)
	Ctx.on("State", function(s: any)
		applyLocks(s)
		applyBinLabels(s, false)
	end)
	Ctx.on("GE:Upgraded", function(p: any)
		if type(p) == "table" and p.id == "binPower" then
			-- The pushed State carries the new binMult; pop whatever changed (or the predicted values now).
			task.delay(0.05, function()
				applyBinLabels(Ctx.state, true)
			end)
		end
	end)
	Ctx.on("GE:FloorUnlocked", function(p: any)
		if type(p) == "table" and type(p.floor) == "number" then
			Machine.shatterLock(p.floor)
		end
	end)
	Ctx.on("Fx:Jackpot", function()
		Machine.fountain(3)
	end)
end

return Machine
