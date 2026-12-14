--!strict
--[[
	PoopView: the Poop Bomb lob (contract §6.3; style.md "Poop splat"). `poopDrop { id, from, t0, eta }`: a SplatWhite
	ball with a white trail flies a lob arc from `from` to the turret dome (World.Tower.Pivot), landing at t0 + eta
	(server time). `splat { by }`: a white puff on the dome for everyone (the turret's window splat is UI/TurretHud).
	PoopView.Start()
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local Fx = require(script.Parent.Fx)

local PoopView = {}

type Drop = { part: BasePart, from: Vector3, t0: number, eta: number }

local Theme = Ctx.Theme
local P = Theme.Fx.PoopDrop

local drops: { Drop } = {}

local function make(): BasePart
	local b = Instance.new("Part")
	b.Name = "Poop"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * (P.Diameter or 0.8) * 1.5
	b.Color = P.Color
	b.Material = Enum.Material.SmoothPlastic
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = b
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.3, 0)
	a1.Parent = b
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(P.Color)
	tr.Lifetime = 0.3
	tr.Transparency = NumberSequence.new(0.2, 1)
	tr.FaceCamera = true
	tr.Parent = b
	return b
end

function PoopView.Start()
	Ctx.on("GE:poopDrop", function(d: any)
		local from = d.from
		if typeof(from) ~= "Vector3" then
			return
		end
		local part = make()
		part.Position = from
		part.Parent = Fx.folder()
		table.insert(drops, {
			part = part,
			from = from,
			t0 = tonumber(d.t0) or Ctx.now(),
			eta = math.max(0.2, tonumber(d.eta) or 1),
		})
		Ctx.sound("PoopThrow", { volume = 0.5, parent = part })
	end)
	Ctx.on("GE:splat", function()
		local p = Ctx.pivot()
		Fx.puff(p, P.Color, 6, 0.3)
		Fx.feathers(p, 8, { P.Color }, 6)
		Ctx.sound("Splat", { volume = 0.7 })
	end)
	RunService.RenderStepped:Connect(function()
		if #drops == 0 then
			return
		end
		local now = Ctx.now()
		local target = Ctx.pivot()
		for i = #drops, 1, -1 do
			local d = drops[i]
			local k = (now - d.t0) / d.eta
			if k >= 1 or not d.part.Parent then
				d.part:Destroy()
				table.remove(drops, i)
			else
				local a = math.clamp(k, 0, 1)
				local pos = d.from:Lerp(target, a) + Vector3.new(0, math.sin(a * math.pi) * 18, 0)
				d.part.Position = pos
			end
		end
	end)
end

return PoopView
