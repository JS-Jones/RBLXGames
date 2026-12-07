--!strict
-- Podium: the top-3 avatars on the cliff podium (GDD 12.3; design/contract.md 5.3). They stay until the next Podium.
-- Avatars come from Players:CreateHumanoidModelFromUserId (pcall, in a task); the fallback is Models.Mannequin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Registry = require(script.Parent.Registry)
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)

type PState = Registry.PState

local Podium = {}

local SCALE = 3
local generation = 0

local function folder(): Folder
	local f = workspace:FindFirstChild("PodiumAvatars")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "PodiumAvatars"
	nf.Parent = workspace
	return nf
end

local function models(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local m = shared and shared:FindFirstChild("Models")
	if m and m:IsA("ModuleScript") then
		local ok, mod = pcall(require, m)
		if ok then
			return mod
		end
	end
	return nil
end

local function spot(i: number): CFrame
	local world = workspace:FindFirstChild("World")
	local anchors = world and world:FindFirstChild("Anchors")
	local a = anchors and anchors:FindFirstChild("PodiumSpot" .. i)
	if a and a:IsA("BasePart") then
		return a.CFrame
	end
	return CFrame.new((i - 2) * 16, 60, -220)
end

local function freeze(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

local function nameTag(model: Model, name: string)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 400
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Theme.Colors.White
	label.TextStrokeTransparency = 0.3
	label.Text = string.sub(name, 1, 20)
	label.Parent = gui
	gui.Parent = head
end

local function build(i: number, userId: number, name: string, gen: number)
	local model: Model? = nil
	if userId > 0 then
		local ok, res = pcall(function()
			return Players:CreateHumanoidModelFromUserId(userId)
		end)
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
		end
	end
	if gen ~= generation then
		if model then
			model:Destroy()
		end
		return
	end
	local M = models()
	if not model and M and M.Mannequin then
		local ok, res = pcall(M.Mannequin, "Cheer", "Statue")
		if ok and typeof(res) == "Instance" and res:IsA("Model") then
			model = res
		end
	end
	if not model then
		return
	end
	local m = model :: Model
	m.Name = "Podium" .. i
	freeze(m)
	pcall(function()
		m:ScaleTo(SCALE)
	end)
	local cf = spot(i)
	local _, size = m:GetBoundingBox()
	m:PivotTo(cf + Vector3.new(0, size.Y / 2, 0))
	if M and M.Crown then
		local ok, crown = pcall(M.Crown, SCALE)
		if ok and typeof(crown) == "Instance" and crown:IsA("Model") then
			local head = m:FindFirstChild("Head")
			local top = if head and head:IsA("BasePart") then head.Position + Vector3.new(0, head.Size.Y / 2 + 1.5, 0) else cf.Position + Vector3.new(0, size.Y + 1, 0)
			crown:PivotTo(CFrame.new(top))
			for _, d in crown:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
			crown.Parent = m
		end
	end
	nameTag(m, name)
	m.Parent = folder()
end

function Podium.show(top3: { PState })
	Podium.clear()
	generation += 1
	local gen = generation
	for i, ps in top3 do
		task.spawn(build, i, ps.id, ps.name, gen)
	end
end

function Podium.clear()
	generation += 1
	local f = workspace:FindFirstChild("PodiumAvatars")
	if f then
		f:ClearAllChildren()
	end
end

return Podium
