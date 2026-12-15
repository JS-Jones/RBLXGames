--!strict
--[[
	SnowballView: draws the server's paint shells (contract §6.3; style.md "Shot + trail"). The server owns and hit-tests
	every shell; clients only draw them from the `Snowballs` remote: spawns { {id, o, d, speed, r, t0} }, ends
	{ {id, p, kind} }.
	- A shell = a SplatWhite ball (radius r) with a white Neon core and a LaserRed -> white Trail.
	- It starts at the muzzle and eases its time offset to the true GetServerTimeNow() - t0 over 0.15 s (A1.6).
	- ends: snap to p and puff by kind (wall / expire = Tarmac dust, dome = magenta, shield = cyan, pigeon = none:
	  the poof / pop events draw those). Anything past range / life is removed locally.
	SnowballView.Start()
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local HudMath = require(script.Parent.Parent.UI.HudMath)
local Fx = require(script.Parent.Fx)

local SnowballView = {}

type Shell = {
	part: BasePart,
	o: Vector3,
	d: Vector3,
	speed: number,
	lag: number,
	born: number,
	life: number,
	skin: Model?,
	spin: number?,
	splat: Color3?,
}

local Theme = Ctx.Theme
local S = Theme.Turret.Shot
local C = Theme.Colors

local shells: { [any]: Shell } = {}
local count = 0
local MAX = 80

local function make(r: number): BasePart
	local b = Instance.new("Part")
	b.Name = "Shell"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * math.max(0.4, r * 2)
	b.Color = S.Color
	b.Material = Enum.Material.SmoothPlastic
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = Enum.PartType.Ball
	core.Size = b.Size * 0.5
	core.Color = S.Core
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = b
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, r * 0.6, 0)
	a0.Parent = b
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -r * 0.6, 0)
	a1.Parent = b
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(S.Trail, S.TrailEnd)
	tr.Lifetime = S.TrailLifetime
	tr.LightEmission = 0.5
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.WidthScale = NumberSequence.new(1, 0.2)
	tr.FaceCamera = true
	tr.Parent = b
	return b
end

-- shell skins (Models.Shells, workspace ShellSkin locked at match start): drawn around the base ball, tumbling at
-- the skin's "Spin" deg/s; impacts puff in its "Splat" colour. Missing module / key = the plain paint shell.
local ShellsModel: any = nil
local function skinModel(r: number): (Model?, number, Color3?)
	local key = workspace:GetAttribute("ShellSkin")
	if type(key) ~= "string" or key == "" or key == "PaintShell" then
		return nil, 0, nil
	end
	if ShellsModel == nil then
		ShellsModel = false
		local ok, M = pcall(function()
			return require(Ctx.Shared:WaitForChild("Models", 2) :: any)
		end)
		if ok and type(M) == "table" and type(M.Shells) == "table" then
			ShellsModel = M.Shells
		end
	end
	if not ShellsModel then
		return nil, 0, nil
	end
	local base = tonumber(ShellsModel.Radius) or 1.5
	local ok, m = pcall(ShellsModel.build, key, { anchored = true, scale = math.max(0.2, r / base) })
	if not (ok and typeof(m) == "Instance" and m:IsA("Model")) then
		return nil, 0, nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	local splat = m:GetAttribute("Splat")
	return m, tonumber(m:GetAttribute("Spin")) or 0, if typeof(splat) == "Color3" then splat else nil
end

local lastFire = 0
local barrelPart: BasePart? = nil
local function barrel(): BasePart?
	local b = barrelPart
	if b and b.Parent then
		return b
	end
	local world = workspace:FindFirstChild("World")
	local tower = world and world:FindFirstChild("Tower")
	local found = tower and tower:FindFirstChild("Barrel", true)
	barrelPart = if found and found:IsA("BasePart") then found else nil
	return barrelPart
end

local function remove(id: any)
	local s = shells[id]
	if s then
		shells[id] = nil
		count -= 1
		s.part:Destroy()
		if s.skin then
			s.skin:Destroy()
		end
	end
end

local function onSpawn(sp: any)
	if type(sp) ~= "table" then
		return
	end
	local o, d = sp.o, sp.d
	if typeof(o) ~= "Vector3" or typeof(d) ~= "Vector3" or d.Magnitude < 1e-3 then
		return
	end
	if count >= MAX then
		return
	end
	local speed = tonumber(sp.speed) or Ctx.cfg("Shell.Speed", 150)
	local r = tonumber(sp.r) or Ctx.cfg("Shell.Radius", 1.5)
	local t0 = tonumber(sp.t0) or Ctx.now()
	local range = tonumber(Ctx.cfg("Shell.Range", 300)) or 300
	-- a continuation (Ricochet bounce, Homing re-aim): the same ball flies on from the old one, no new spawn
	local prev = sp.from ~= nil and shells[sp.from] or nil
	if prev then
		shells[sp.from] = nil
		prev.o = o
		prev.d = d.Unit
		prev.speed = speed
		prev.lag = math.max(0, Ctx.now() - t0)
		prev.born = os.clock()
		prev.life = range / math.max(speed, 1)
		shells[sp.id or prev.part] = prev
		return
	end
	local part = make(r)
	part.CFrame = CFrame.lookAt(o, o + d)
	part.Parent = Fx.folder()
	if sp.confetti then
		part.Color = C.BrainMagenta
	elseif sp.net then
		part.Color = C.KeyCyan
	end
	local skin, spin, splat = skinModel(r)
	if sp.confetti or sp.net then
		skin, spin = nil, 0
	end
	if skin then
		part.Transparency = 1
		local core = part:FindFirstChild("Core")
		if core and core:IsA("BasePart") then
			core.Transparency = 1
		end
		skin.Parent = Fx.folder()
	end
	remove(sp.id)
	shells[sp.id or part] = {
		part = part,
		o = o,
		d = d.Unit,
		speed = speed,
		lag = math.max(0, Ctx.now() - t0),
		born = os.clock(),
		life = range / math.max(speed, 1),
		skin = skin,
		spin = spin,
		splat = splat,
	}
	count += 1
	Ctx.sound("ShellWhoosh", { volume = 0.35, parent = part })
	-- the THOOMP at the barrel (once per volley tick)
	if os.clock() - lastFire > 0.08 then
		lastFire = os.clock()
		Ctx.sound("Fire", { volume = 0.6, parent = barrel() })
	end
end

local function onEnd(e: any)
	if type(e) ~= "table" then
		return
	end
	local s = shells[e.id]
	local p = if typeof(e.p) == "Vector3" then e.p elseif s then s.part.Position else nil
	local splat: Color3? = s and s.splat
	remove(e.id)
	if not p then
		return
	end
	local kind = e.kind
	if kind == "wall" or kind == "expire" then
		Fx.puff(p, splat or S.MissPuff, S.HitPuff * 0.5, S.HitPuffTime)
		Ctx.sound("Thud", { volume = 0.4 })
	elseif kind == "dome" then
		Fx.puff(p, Theme.Nest.Dome, S.HitPuff * 0.5, S.HitPuffTime)
		Ctx.sound("DomeBonk", { volume = 0.5 })
	elseif kind == "flak" then
		Fx.puff(p, splat or C.LoafGold, S.HitPuff, S.HitPuffTime)
		Fx.ring(p, C.LoafGold, tonumber(Ctx.wattr("FlakRadius")) or 8)
		Ctx.sound("Thud", { volume = 0.6 })
	elseif kind == "net" then
		Fx.puff(p, C.KeyCyan, S.HitPuff * 0.6, S.HitPuffTime)
		Fx.ring(p, C.KeyCyan, 4)
	elseif kind == "confetti" then
		Fx.feathers(p, 18, { C.BrainMagenta, C.KeyCyan, C.LoafGold, C.White }, 6)
		Ctx.sound("PartyHorn", { volume = 0.5 })
	elseif kind == "shield" then
		Fx.puff(p, Theme.Fx.Shield.Color, S.HitPuff * 0.4, S.HitPuffTime)
	elseif kind ~= "pigeon" then
		Fx.puff(p, splat or C.White, S.HitPuff * 0.3, S.HitPuffTime)
	end
end

function SnowballView.Start()
	task.spawn(function()
		local f = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 60)
		local r = f and f:WaitForChild("Snowballs", 60)
		if not (r and r:IsA("RemoteEvent")) then
			return
		end
		r.OnClientEvent:Connect(function(spawns: any, ends: any)
			if type(spawns) == "table" then
				for _, sp in spawns do
					pcall(onSpawn, sp)
				end
			end
			if type(ends) == "table" then
				for _, e in ends do
					pcall(onEnd, e)
				end
			end
		end)
	end)
	-- shells never outlive the Crossing
	workspace:GetAttributeChangedSignal("MatchPhase"):Connect(function()
		if workspace:GetAttribute("MatchPhase") ~= "Crossing" then
			for id in table.clone(shells) do
				remove(id)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for id, s in table.clone(shells) do
			local age = HudMath.viewAge(now - s.born, s.lag, 0.15)
			if age > s.life then
				remove(id)
			else
				local pos = s.o + s.d * s.speed * age
				s.part.CFrame = CFrame.lookAt(pos, pos + s.d)
				if s.skin then
					s.skin:PivotTo(s.part.CFrame * CFrame.Angles(math.rad((s.spin or 0) * age), 0, 0))
				end
				local core = s.part:FindFirstChild("Core")
				if core and core:IsA("BasePart") then
					core.CFrame = s.part.CFrame
				end
			end
		end
	end)
end

return SnowballView
