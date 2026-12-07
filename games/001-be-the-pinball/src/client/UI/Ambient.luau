--!strict
--[[
	UI.Ambient: the client loop for the ambient ghosts on the cliff ledges (environment-artist, round-1 F02).
	Every model tagged `AmbientGhost` bobs up and down around its base pivot (attributes BobAmplitude, default 0.5
	studs, and BobPeriod, default 3 s) and is hidden during the Rex Rampage (LocalTransparencyModifier, lights off).
	Client-only visuals; the server's models are never changed for other players.

	Ambient.Start()
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local Ambient = {}

local TAG = "AmbientGhost"

type Entry = { model: Model, base: CFrame, amp: number, period: number, phase: number }
local entries: { [Model]: Entry } = {}
local hidden = false

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

local function setHidden(model: Model, hide: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Beam") then
			local key = "BTP_WasEnabled"
			if hide then
				if d:GetAttribute(key) == nil then
					d:SetAttribute(key, (d :: any).Enabled)
				end
				(d :: any).Enabled = false
			else
				local was = d:GetAttribute(key)
				if was ~= nil then
					(d :: any).Enabled = was == true
					d:SetAttribute(key, nil)
				end
			end
		end
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or entries[inst] then
		return
	end
	local model = inst :: Model
	entries[model] = {
		model = model,
		base = model:GetPivot(),
		amp = num(model:GetAttribute("BobAmplitude"), 0.5),
		period = math.max(0.5, num(model:GetAttribute("BobPeriod"), 3)),
		phase = math.random() * math.pi * 2, -- out of step, so they don't bob as one
	}
	if hidden then
		setHidden(model, true)
	end
end

local function remove(inst: Instance)
	if inst:IsA("Model") then
		entries[inst] = nil
	end
end

local function update()
	local rampage = Ctx.gameState("CyclePhase") == "Rampage"
	if rampage ~= hidden then
		hidden = rampage
		for model in entries do
			setHidden(model, rampage)
		end
	end
	if hidden then
		return
	end
	local t = os.clock()
	for model, e in entries do
		if model.Parent then
			local y = e.amp * math.sin(t * math.pi * 2 / e.period + e.phase)
			model:PivotTo(e.base + Vector3.new(0, y, 0))
		else
			entries[model] = nil
		end
	end
end

function Ambient.Start()
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(update)
		if not ok then
			Ctx.warnOnce("ambient", "ambient ghosts: " .. tostring(err))
		end
	end)
end

return Ambient
