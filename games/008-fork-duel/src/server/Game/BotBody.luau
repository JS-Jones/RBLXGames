--!strict
--[[
	Game/BotBody: a bot's seated body (gameplay-engineer). A plain R15 Roblox avatar made from a HumanoidDescription
	with default parts and random body colours; if that isn't available (or takes over 4 s) it builds an R15 rig
	from Parts with the same part and joint names, so the client's Avatar.luau poses its arms around the fork.
	Its name (model, Humanoid.DisplayName) is "<Name> [BOT]". It sits in the given Seat.

	BotBody.spawn(seat: Seat, name: string, seed: number) -> Model   returns at once (a stand-in rig); the
	                                       avatar swaps in when it loads. Destroying the returned model is safe
	                                       at any time (a late avatar is discarded). model:GetAttribute("Bot") = true
	BotBody.build(name, seed) -> Model     the part rig only (tests)
]]

local Players = game:GetService("Players")

local BotBody = {}

local SKIN = {
	Color3.fromRGB(255, 204, 153),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 110, 80),
	Color3.fromRGB(124, 84, 62),
	Color3.fromRGB(255, 224, 189),
}
local SHIRT = {
	Color3.fromRGB(255, 120, 150),
	Color3.fromRGB(110, 190, 255),
	Color3.fromRGB(140, 220, 140),
	Color3.fromRGB(255, 200, 90),
	Color3.fromRGB(190, 150, 255),
	Color3.fromRGB(255, 150, 90),
}
local PANTS = {
	Color3.fromRGB(60, 70, 110),
	Color3.fromRGB(80, 60, 50),
	Color3.fromRGB(50, 50, 60),
	Color3.fromRGB(90, 110, 140),
}

-- R15 part sizes and the joints (child part, joint name, parent part, C0 offset on the parent, C1 on the child)
local PARTS: { { any } } = {
	{ "LowerTorso", Vector3.new(2, 0.4, 1), "pants" },
	{ "UpperTorso", Vector3.new(2, 1.6, 1), "shirt" },
	{ "Head", Vector3.new(1.2, 1.2, 1.2), "skin" },
	{ "RightUpperArm", Vector3.new(1, 1.2, 1), "shirt" },
	{ "RightLowerArm", Vector3.new(1, 1.1, 1), "skin" },
	{ "RightHand", Vector3.new(1, 0.3, 1), "skin" },
	{ "LeftUpperArm", Vector3.new(1, 1.2, 1), "shirt" },
	{ "LeftLowerArm", Vector3.new(1, 1.1, 1), "skin" },
	{ "LeftHand", Vector3.new(1, 0.3, 1), "skin" },
	{ "RightUpperLeg", Vector3.new(1, 1.2, 1), "pants" },
	{ "RightLowerLeg", Vector3.new(1, 1.2, 1), "pants" },
	{ "RightFoot", Vector3.new(1, 0.3, 1), "pants" },
	{ "LeftUpperLeg", Vector3.new(1, 1.2, 1), "pants" },
	{ "LeftLowerLeg", Vector3.new(1, 1.2, 1), "pants" },
	{ "LeftFoot", Vector3.new(1, 0.3, 1), "pants" },
}
local JOINTS: { { any } } = {
	{ "LowerTorso", "Root", "HumanoidRootPart", CFrame.new(0, -0.8, 0), CFrame.new(0, 0, 0) },
	{ "UpperTorso", "Waist", "LowerTorso", CFrame.new(0, 0.2, 0), CFrame.new(0, -0.8, 0) },
	{ "Head", "Neck", "UpperTorso", CFrame.new(0, 0.8, 0), CFrame.new(0, -0.6, 0) },
	{ "RightUpperArm", "RightShoulder", "UpperTorso", CFrame.new(1.5, 0.6, 0), CFrame.new(0, 0.5, 0) },
	{ "RightLowerArm", "RightElbow", "RightUpperArm", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.55, 0) },
	{ "RightHand", "RightWrist", "RightLowerArm", CFrame.new(0, -0.55, 0), CFrame.new(0, 0.15, 0) },
	{ "LeftUpperArm", "LeftShoulder", "UpperTorso", CFrame.new(-1.5, 0.6, 0), CFrame.new(0, 0.5, 0) },
	{ "LeftLowerArm", "LeftElbow", "LeftUpperArm", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.55, 0) },
	{ "LeftHand", "LeftWrist", "LeftLowerArm", CFrame.new(0, -0.55, 0), CFrame.new(0, 0.15, 0) },
	{ "RightUpperLeg", "RightHip", "LowerTorso", CFrame.new(0.5, -0.2, 0), CFrame.new(0, 0.6, 0) },
	{ "RightLowerLeg", "RightKnee", "RightUpperLeg", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.6, 0) },
	{ "RightFoot", "RightAnkle", "RightLowerLeg", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.15, 0) },
	{ "LeftUpperLeg", "LeftHip", "LowerTorso", CFrame.new(-0.5, -0.2, 0), CFrame.new(0, 0.6, 0) },
	{ "LeftLowerLeg", "LeftKnee", "LeftUpperLeg", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.6, 0) },
	{ "LeftFoot", "LeftAnkle", "LeftLowerLeg", CFrame.new(0, -0.6, 0), CFrame.new(0, 0.15, 0) },
}

local function look(seed: number): (Color3, Color3, Color3)
	local r = Random.new(seed)
	return SKIN[r:NextInteger(1, #SKIN)], SHIRT[r:NextInteger(1, #SHIRT)], PANTS[r:NextInteger(1, #PANTS)]
end

local function label(model: Model, name: string)
	model.Name = name
	model:SetAttribute("Bot", true)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = name
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.NameDisplayDistance = 60
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
		hum.RequiresNeck = false
		hum.JumpPower = 0
		hum.JumpHeight = 0
		hum.WalkSpeed = 0
	end
end

function BotBody.build(name: string, seed: number): Model
	local skin, shirt, pants = look(seed)
	local colours = { skin = skin, shirt = shirt, pants = pants }
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model
	model.PrimaryPart = root
	local parts: { [string]: BasePart } = { HumanoidRootPart = root }
	for _, def in PARTS do
		local p = Instance.new("Part")
		p.Name = def[1]
		p.Size = def[2]
		p.Color = colours[def[3]]
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.Massless = true
		p.Parent = model
		parts[def[1]] = p
	end
	parts.Head.Shape = Enum.PartType.Ball
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Parent = parts.Head
	for _, j in JOINTS do
		local m = Instance.new("Motor6D")
		m.Name = j[2]
		m.Part0 = parts[j[3]]
		m.Part1 = parts[j[1]]
		m.C0 = j[4]
		m.C1 = j[5]
		m.Parent = parts[j[1]]
	end
	-- a simple face made of parts (no decal asset): two eyes and a smile
	for _, ex in { -0.22, 0.22 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.18, 0.18, 0.18)
		eye.Color = Color3.fromRGB(30, 30, 40)
		eye.CanCollide = false
		eye.Massless = true
		eye.CFrame = parts.Head.CFrame * CFrame.new(ex, 0.12, -0.55)
		local w = Instance.new("WeldConstraint")
		w.Part0 = parts.Head
		w.Part1 = eye
		w.Parent = eye
		eye.Parent = model
	end
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.HipHeight = 2.0
	hum.Parent = model
	Instance.new("Animator").Parent = hum
	label(model, name)
	return model
end

local function avatar(seed: number): Model?
	local skin, shirt, pants = look(seed)
	local ok, model = pcall(function()
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = skin
		d.LeftArmColor = skin
		d.RightArmColor = skin
		d.TorsoColor = shirt
		d.LeftLegColor = pants
		d.RightLegColor = pants
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if ok and typeof(model) == "Instance" and model:IsA("Model") then
		return model
	end
	return nil
end

local function place(model: Model, seat: Seat)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		model.PrimaryPart = root
		model:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local old = seat:FindFirstChild("SeatWeld")
	if old and (seat.Occupant == nil or seat.Occupant ~= hum) then
		old:Destroy()
	end
	if hum and model.Parent then
		-- a seated rig needs the seat free; anything else sitting there (a previous body) was removed by the caller
		pcall(function()
			seat:Sit(hum)
		end)
	end
end

function BotBody.spawn(seat: Seat, name: string, seed: number): Model
	local holder = BotBody.build(name, seed)
	holder.Parent = seat.Parent
	place(holder, seat)
	task.spawn(function()
		local done, gaveUp = false, false
		local result: Model? = nil
		task.spawn(function()
			result = avatar(seed)
			done = true
			if gaveUp and result then
				result:Destroy()
			end
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 4 do
			task.wait(0.1)
		end
		local m = result
		if not done or not m then
			gaveUp = true
			return
		end
		if holder.Parent == nil then
			m:Destroy()
			return
		end
		-- swap: the real avatar takes the stand-in's place; the holder model stays the handle (same object)
		for _, c in holder:GetChildren() do
			c:Destroy()
		end
		for _, c in m:GetChildren() do
			c.Parent = holder
		end
		m:Destroy()
		label(holder, name)
		place(holder, seat)
	end)
	return holder
end

return BotBody
