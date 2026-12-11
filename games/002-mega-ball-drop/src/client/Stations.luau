--!strict
--[[
	Stations (client): the AFK training yard (contract §1.8). The world's TrainPrompt (or the TRAIN button here) starts
	it on the server; this module shows the training card while your Station attribute is set: "Training Speed +N XP/s"
	(Formula.afkXp), live "+N" XP ticks over your head each second with the station's tick sound per rep (Treadmill /
	Lift / JumpingJack, audio.md), and a STOP button. Moving (any move or jump input) sends Train(0); the server also
	stops you if you walk 3 studs off. Shared/StationPose poses every training character (PreSimulation).

	Stations.Start()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Stations = {}

-- kind -> stat, tick sound, seconds per rep
local KINDS: { [string]: { stat: string, sound: string, rep: number } } = {
	Run = { stat = "speed", sound = "Treadmill", rep = 0.36 },
	Lift = { stat = "strength", sound = "Lift", rep = 1.1 },
}

local card: Frame? = nil
local cardText: TextLabel? = nil
local trainRemote: RemoteEvent? = nil
local kind = ""
local startedAt = 0
local tickAcc = 0
local repAcc = 0
local stopSent = 0
local pose: any = nil

local function statName(stat: string): string
	local fmt = if stat == "strength" then Content.Hud.Strength else Content.Hud.Speed
	return (string.gsub(fmt, "%s*%%d", ""))
end

local function rate(): number
	local s = Ctx.state
	local F = Ctx.Formula
	local top = if type(s) == "table" then tonumber(s.topFloor) or 1 else 1
	local S = if type(s) == "table" then tonumber(s.supersize) or 0 else 0
	local topY = Ctx.deckTop(top)
	if F and type(F.afkXp) == "function" then
		local ok, v = pcall(F.afkXp, topY, S)
		if ok and type(v) == "number" then
			return v
		end
	end
	return math.max(Ctx.cfg("Stations.XpMin", 2), topY / Ctx.cfg("Stations.XpDiv", 40)) * (1 + 0.5 * S)
end

local function sendTrain(id: number)
	local r = trainRemote
	if r then
		r:FireServer(id)
	end
end

local function stop()
	if os.clock() - stopSent < 1 then
		return
	end
	stopSent = os.clock()
	sendTrain(0)
end

local function head(): Vector3?
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("Head")
	return if h and h:IsA("BasePart") then h.Position + Vector3.new(0, 2, 0) else nil
end

local function refreshCard()
	local c = card
	local t = cardText
	if not c or not t then
		return
	end
	local k = KINDS[kind]
	c.Visible = k ~= nil
	if k then
		t.Text = FallMath.fill(Content.Hud.Training, { statName(k.stat), FallMath.mult(rate()) })
		t.TextColor3 = (Theme.Stats :: any)[string.upper(string.sub(k.stat, 1, 1)) .. string.sub(k.stat, 2)] or Theme.Colors.Flash
	end
end

local function onStation()
	local v = LocalPlayer:GetAttribute("Station")
	local nk = if type(v) == "string" then v else ""
	if nk == kind then
		return
	end
	kind = nk
	startedAt = os.clock()
	tickAcc = 0
	repAcc = 0
	refreshCard()
	if KINDS[nk] then
		local c = card
		if c then
			HudKit.pop(c, 1.15)
		end
		Audio.play(KINDS[nk].sound, 1, 0.4)
	end
end

-- Poses for everyone training (only if the shared StationPose module exists).
local function poseAll()
	local P = pose
	if not P or type(P.transforms) ~= "function" then
		return
	end
	local t = os.clock()
	for _, plr in Players:GetPlayers() do
		local st = plr:GetAttribute("Station")
		local char = plr.Character
		if type(st) ~= "string" or st == "" or not char then
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local rig = if hum and hum.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15"
		local ok, map = pcall(P.transforms, rig, st, t)
		if ok and type(map) == "table" then
			for _, m in char:GetDescendants() do
				if m:IsA("Motor6D") then
					local cf = map[m.Name]
					if typeof(cf) == "CFrame" then
						m.Transform = cf
					end
				end
			end
		end
	end
end

local function step(dt: number)
	poseAll()
	local k = KINDS[kind]
	if not k then
		return
	end
	-- Moving off the station stops it (input-based, so standing still never stops you).
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and os.clock() - startedAt > 0.8 and (hum.MoveDirection.Magnitude > 0.2 or hum.Jump) then
		stop()
	end
	-- One tick per rep, in step with the pose (StationPose.Rate), else the fallback rhythm.
	local per = if pose and pose.Rate and pose.Rate[kind] then 1 / pose.Rate[kind] else k.rep
	repAcc += dt
	if repAcc >= per then
		repAcc -= per
		Audio.play(k.sound, 0.97 + math.random() * 0.06, 0.28)
	end
	tickAcc += dt
	if tickAcc >= 1 then
		tickAcc -= 1
		local p = head()
		if p then
			local color = (Theme.Stats :: any)[string.upper(string.sub(k.stat, 1, 1)) .. string.sub(k.stat, 2)] or Theme.Colors.Flash
			Feedback.float(p, "+" .. Format.short(math.floor(rate() + 0.5)) .. " XP", color)
		end
	end
end

-- rev 8 (owner playtest #2): Jump is gone. Until the world drops them, the Jumping Jacks stations' prompts and any
-- Jump Pad prompts are switched off on this client, so no Jump UI ever shows.
local function muteJump(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
	if inst:IsA("ProximityPrompt") then
		inst.Enabled = false
	end
end

local function isJumpThing(inst: Instance): boolean
	if inst:GetAttribute("Kind") == "Jacks" then
		return true
	end
	local n = inst.Name
	return string.sub(n, 1, 4) == "Pad_" or string.sub(n, 1, 9) == "JumpSign_"
end

local function hideJumpPrompts()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if not world then
			return
		end
		local function scan(root: Instance)
			for _, d in root:GetDescendants() do
				if (d:IsA("Model") or d:IsA("BasePart")) and isJumpThing(d) then
					muteJump(d)
				end
			end
		end
		scan(world)
		world.DescendantAdded:Connect(function(d: Instance)
			if d:IsA("ProximityPrompt") then
				local a: Instance? = d.Parent
				while a and a ~= world do
					if isJumpThing(a) then
						d.Enabled = false
						return
					end
					a = a.Parent
				end
			end
		end)
	end)
end

function Stations.Start()
	local gui = Widgets.screen("MBDStations", 7, false)
	local c = Widgets.panel(gui, {
		Name = "Training",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(380, 72),
	})
	c.BackgroundColor3 = UI.PanelColor
	c.BackgroundTransparency = UI.PanelTransparency
	c.Visible = false
	local t = Widgets.text(c, "", {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -150, 1, -16),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { max = UI.TextSizes.Body })
	t.Font = UI.Font
	cardText = t
	Widgets.button(c, Content.Prompts.StopTrain, stop, "Dark", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(120, 56),
	})
	card = c
	HudLayout.bind(c, "stations")

	task.spawn(function()
		local r = Ctx.remote("Train")
		if r and r:IsA("RemoteEvent") then
			trainRemote = r
		end
	end)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local sp = shared and shared:FindFirstChild("StationPose")
	if sp and sp:IsA("ModuleScript") then
		local ok, m = pcall(require, sp)
		pose = if ok then m else nil
	end
	LocalPlayer:GetAttributeChangedSignal("Station"):Connect(onStation)
	onStation()
	Ctx.on("State", refreshCard)
	Ctx.on("GE:Station", function(p: any)
		if type(p) == "table" and p.on == false then
			kind = ""
			refreshCard()
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		if KINDS[kind] and os.clock() - startedAt > 0.8 then
			stop()
		end
	end)
	RunService.PreSimulation:Connect(step)
	hideJumpPrompts()
end

return Stations
