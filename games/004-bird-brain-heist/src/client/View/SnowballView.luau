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

type Shell = { part: BasePart, o: Vector3, d: Vector3, speed: number, lag: number, born: number, life: number }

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

local function remove(id: any)
	local s = shells[id]
	if s then
		shells[id] = nil
		count -= 1
		s.part:Destroy()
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
	local part = make(r)
	part.CFrame = CFrame.lookAt(o, o + d)
	part.Parent = Fx.folder()
	remove(sp.id)
	shells[sp.id or part] = {
		part = part,
		o = o,
		d = d.Unit,
		speed = speed,
		lag = math.max(0, Ctx.now() - t0),
		born = os.clock(),
		life = range / math.max(speed, 1),
	}
	count += 1
	Ctx.sound("ShellWhoosh", { volume = 0.35, parent = part })
end

local function onEnd(e: any)
	if type(e) ~= "table" then
		return
	end
	local s = shells[e.id]
	local p = if typeof(e.p) == "Vector3" then e.p elseif s then s.part.Position else nil
	remove(e.id)
	if not p then
		return
	end
	local kind = e.kind
	if kind == "wall" or kind == "expire" then
		Fx.puff(p, S.MissPuff, S.HitPuff * 0.5, S.HitPuffTime)
		Ctx.sound("Thud", { volume = 0.4 })
	elseif kind == "dome" then
		Fx.puff(p, Theme.Nest.Dome, S.HitPuff * 0.5, S.HitPuffTime)
		Ctx.sound("DomeBonk", { volume = 0.5 })
	elseif kind == "shield" then
		Fx.puff(p, Theme.Fx.Shield.Color, S.HitPuff * 0.4, S.HitPuffTime)
	elseif kind ~= "pigeon" then
		Fx.puff(p, C.White, S.HitPuff * 0.3, S.HitPuffTime)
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
				local core = s.part:FindFirstChild("Core")
				if core and core:IsA("BasePart") then
					core.CFrame = s.part.CFrame
				end
			end
		end
	end)
end

return SnowballView
