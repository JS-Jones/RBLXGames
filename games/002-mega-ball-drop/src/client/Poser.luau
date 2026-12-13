--!strict
--[[
	Poser (client): code-driven character animation for EVERY player this client can see (owner request 2026-12-13:
	"an animation from the weight lifting, treadmill and going down slides").
	- Station poses (Shared/StationPose) while a player's Station attribute is "Run" or "Lift"; the ride pose
	  (Shared/RidePose) while SlideDeck > 0, leaning into the turns from the rider's yaw rate.
	- Joints are found by name as Motor6D OR AnimationConstraint (Shared/PoseProps): Roblox's avatar joint upgrade
	  makes R15 joints AnimationConstraints, so a Motor6D-only search poses nothing on R15 (the old station pose bug).
	- Transforms are written in RunService.PreSimulation (after the Animator steps, before physics solves the joints),
	  every frame, for every joint the pose names; when a pose ends those joints are reset once so the Animator takes
	  back over cleanly (a stuck Root offset would leave the character sunk).
	- Lift: a client-side barbell (PoseProps.buildBarbell, Strength pink) held between the hands (PreRender); the
	  station's racked bar and weights are hidden (LocalTransparencyModifier) while it is in use. A sparkle at each
	  lockout (the strain beat), and a big burst on a Strength level-up (GE:LevelUp).
	- Run: each treadmill belt gets light slats that scroll backward while someone runs on it.
	- Cheap: per-player records and output tables are reused, the player list is cached, and characters farther than
	  Poser.Cull studs from the camera are not posed.
	- Emits Ctx "PoseBeat"(kind) for the local player on each footfall (Run) and lockout (Lift); Stations plays the tick.

	Poser.Start()      Poser.Cull = 150      Poser.power(plr): play the Supersize power-up pose (Shared/PowerPose)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationPose = require(Shared:WaitForChild("StationPose") :: ModuleScript) :: any
local RidePose = require(Shared:WaitForChild("RidePose") :: ModuleScript) :: any
local PowerPose = require(Shared:WaitForChild("PowerPose") :: ModuleScript) :: any
local PoseProps = require(Shared:WaitForChild("PoseProps") :: ModuleScript) :: any

local Theme = Ctx.Theme
local LocalPlayer = Players.LocalPlayer

local Poser = {}
Poser.Cull = 150

local TAU = 2 * math.pi
local BELT_SPEED = 9 -- studs/s
local SLATS = 7

type Rec = {
	char: Model?,
	hrp: BasePart?,
	rig: string,
	joints: { [string]: Instance },
	count: number,
	scanAt: number,
	out: { [string]: CFrame },
	touched: { [string]: boolean },
	mode: string,
	offset: number,
	yaw: number,
	bank: number,
	phase: number,
	near: boolean,
	bar: Model?,
	sparkle: ParticleEmitter?,
	hidden: { BasePart },
}

type Belt = { stand: BasePart, slats: { BasePart }, off: number, busy: boolean }

local recs: { [Player]: Rec } = {}
local list: { Player } = {}
local belts: { [number]: Belt } = {}
local folder: Folder? = nil

local function getRec(plr: Player): Rec
	local r = recs[plr]
	if not r then
		r = {
			char = nil,
			hrp = nil,
			rig = "R15",
			joints = {},
			count = 0,
			scanAt = 0,
			out = {},
			touched = {},
			mode = "",
			offset = (plr.UserId % 7) * 0.137,
			yaw = 0,
			bank = 0,
			phase = 0,
			near = false,
			bar = nil,
			sparkle = nil,
			hidden = {},
		}
		recs[plr] = r
	end
	return r
end

-- Supersize power-ups in progress: player -> os.clock() at the Supersize (Poser.power; SupersizeFx calls it)
local powerAt: { [Player]: number } = {}
function Poser.power(plr: Player)
	powerAt[plr] = os.clock()
end

local function modeOf(plr: Player): string
	local pa = powerAt[plr]
	if pa then
		if os.clock() - pa < PowerPose.Length then
			return "Power"
		end
		powerAt[plr] = nil
	end
	local st = plr:GetAttribute("Station")
	if st == "Run" or st == "Lift" then
		return st
	end
	local sd = plr:GetAttribute("SlideDeck")
	if type(sd) == "number" and sd > 0 then
		return "Ride"
	end
	return ""
end

local function scan(r: Rec, char: Model)
	r.char = char
	local _, n = PoseProps.joints(char, r.joints)
	r.count = n
	r.scanAt = os.clock()
	r.rig = PoseProps.rigOf(char)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	r.hrp = if hrp and hrp:IsA("BasePart") then hrp else nil
	local look = if r.hrp then r.hrp.CFrame.LookVector else Vector3.new(0, 0, -1)
	r.yaw = math.atan2(-look.X, -look.Z)
	r.bank = 0
end

-- hand the joints back to the Animator: anything we posed goes to identity once
local function release(r: Rec)
	for name in r.touched do
		local j = r.joints[name]
		if j and j.Parent then
			(j :: any).Transform = CFrame.identity
		end
	end
	table.clear(r.touched)
end

local function stationModel(plr: Player): Instance?
	local id = plr:GetAttribute("StationId")
	local world = workspace:FindFirstChild("World")
	local gym = world and world:FindFirstChild("Gym")
	return if gym and type(id) == "number" then gym:FindFirstChild("Station_" .. id) else nil
end

local function dropBar(r: Rec)
	local b = r.bar
	if b then
		b:Destroy()
	end
	r.bar = nil
	r.sparkle = nil
	for _, p in r.hidden do
		p.LocalTransparencyModifier = 0
	end
	table.clear(r.hidden)
end

local function takeBar(plr: Player, r: Rec)
	dropBar(r)
	local b = PoseProps.buildBarbell(Theme.Stats.Strength)
	local hrp = r.hrp
	if hrp then
		b:PivotTo(hrp.CFrame * CFrame.new(0, 1.5, -0.8))
	end
	b.Parent = folder
	r.bar = b
	local bar = b.PrimaryPart
	local fx = bar and bar:FindFirstChild("Fx")
	local e = fx and fx:FindFirstChild("Sparkle")
	r.sparkle = if e and e:IsA("ParticleEmitter") then e else nil
	-- the lifter took the bar off the rack
	local m = stationModel(plr)
	if m then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Bar" or d.Name == "Weight") then
				d.LocalTransparencyModifier = 1
				table.insert(r.hidden, d)
			end
		end
	end
end

local function setMode(plr: Player, r: Rec, mode: string)
	if r.mode == "Lift" then
		dropBar(r)
	end
	release(r)
	r.mode = mode
	r.phase = 0
	r.bank = 0
	if mode == "Lift" then
		takeBar(plr, r)
	end
end

local function beat(kind: string)
	Ctx.emit("PoseBeat", kind)
end

local function pose(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local t = os.clock()
	for _, b in belts do
		b.busy = false
	end
	for _, plr in list do
		local r = getRec(plr)
		local mode = modeOf(plr)
		local char = plr.Character
		if mode ~= r.mode then
			setMode(plr, r, mode)
		end
		if mode == "" or not char then
			continue
		end
		if r.char ~= char then
			scan(r, char)
			if mode == "Lift" then
				takeBar(plr, r)
			end
		elseif r.count < 6 and t - r.scanAt > 1 then
			scan(r, char) -- the character was still loading its joints
		end
		local hrp = r.hrp
		if not hrp or not hrp.Parent then
			continue
		end
		r.near = (hrp.Position - camPos).Magnitude <= Poser.Cull
		if mode == "Run" then
			local id = plr:GetAttribute("StationId")
			local belt = if type(id) == "number" then belts[id] else nil
			if belt then
				belt.busy = true
			end
		end
		if not r.near then
			continue
		end
		local out = r.out
		table.clear(out)
		if mode == "Power" then
			PowerPose.fill(out, r.rig, t - (powerAt[plr] or t))
		elseif mode == "Ride" then
			local look = hrp.CFrame.LookVector
			local yaw = math.atan2(-look.X, -look.Z)
			local d = (yaw - r.yaw + math.pi) % TAU - math.pi
			r.yaw = yaw
			local target = if dt > 0 then RidePose.bank(d / dt) else 0
			r.bank += (target - r.bank) * math.min(1, dt * 5)
			RidePose.fill(out, r.rig, t, r.bank)
		else
			local tt = t + r.offset
			StationPose.fill(out, r.rig, mode, tt)
			local p = StationPose.phase(mode, tt)
			local prev = r.phase
			r.phase = p
			if mode == "Lift" then
				local s = StationPose.StrainAt
				if prev < s and p >= s then
					local e = r.sparkle
					if e and not Ctx.reducedMotion() then
						e:Emit(6)
					end
					if plr == LocalPlayer then
						beat(mode)
					end
				end
			elseif plr == LocalPlayer and (prev * 2) % 1 > (p * 2) % 1 then
				beat(mode) -- a footfall: twice per stride
			end
		end
		for name, cf in out do
			local j = r.joints[name]
			if j then
				(j :: any).Transform = cf
				r.touched[name] = true
			end
		end
	end
	-- treadmill belts: slats scroll backward under the runner
	for _, b in belts do
		if not b.busy then
			continue
		end
		local stand = b.stand
		local len = stand.Size.Z
		b.off = (b.off + dt * BELT_SPEED / len) % 1
		local top = stand.Size.Y * 0.5 + 0.02
		for i, s in b.slats do
			local f = ((i - 1) / SLATS + b.off) % 1
			s.CFrame = stand.CFrame * CFrame.new(0, top, (f - 0.5) * len * 0.96)
		end
	end
end

-- the barbell follows the hands after physics has solved this frame's joints
local function props()
	for _, plr in list do
		local r = recs[plr]
		local b = r and r.bar
		if not r or not b then
			continue
		end
		local char = r.char
		if not r.near or not char then
			if b.Parent then
				b.Parent = nil
			end
			continue
		end
		if b.Parent ~= folder then
			b.Parent = folder
		end
		local right, left = PoseProps.hands(char)
		local hrp = r.hrp
		if right and left and hrp then
			b:PivotTo(PoseProps.barbellCFrame(right, left, hrp.CFrame.UpVector))
		end
	end
end

local function addBelt(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Kind") ~= "Run" then
		return
	end
	local id = m:GetAttribute("StationId")
	local stand = m.PrimaryPart or m:FindFirstChild("Stand")
	if type(id) ~= "number" or belts[id] or not stand or not stand:IsA("BasePart") then
		return
	end
	local slats = {}
	local color = stand.Color:Lerp(Color3.new(1, 1, 1), 0.25)
	for i = 1, SLATS do
		local s = Instance.new("Part")
		s.Name = "BeltSlat"
		s.Size = Vector3.new(math.max(0.5, stand.Size.X - 0.3), 0.04, 0.4)
		s.Color = color
		s.Material = Enum.Material.SmoothPlastic
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.CFrame = stand.CFrame * CFrame.new(0, stand.Size.Y * 0.5 + 0.02, ((i - 1) / SLATS - 0.5) * stand.Size.Z * 0.96)
		s.Parent = folder
		slats[i] = s
	end
	belts[id] = { stand = stand, slats = slats, off = 0, busy = false }
end

local function watchBelts()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		local gym = world and world:WaitForChild("Gym", 60)
		if not gym then
			return
		end
		for _, m in gym:GetChildren() do
			addBelt(m)
		end
		gym.ChildAdded:Connect(function(m: Instance)
			task.defer(addBelt, m)
		end)
	end)
end

local function onLevelUp(p: any)
	if type(p) ~= "table" or p.stat ~= "strength" then
		return
	end
	local r = recs[LocalPlayer]
	local e = r and r.sparkle
	if e then
		e:Emit(40)
	end
end

function Poser.Start()
	local f = Instance.new("Folder")
	f.Name = "ClientPoseProps"
	f.Parent = workspace
	folder = f
	local function add(plr: Player)
		if not table.find(list, plr) then
			table.insert(list, plr)
		end
	end
	for _, plr in Players:GetPlayers() do
		add(plr)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(plr: Player)
		local i = table.find(list, plr)
		if i then
			table.remove(list, i)
		end
		local r = recs[plr]
		if r then
			dropBar(r)
			recs[plr] = nil
		end
		powerAt[plr] = nil
	end)
	watchBelts()
	Ctx.on("GE:LevelUp", onLevelUp)
	RunService.PreSimulation:Connect(pose)
	RunService.PreRender:Connect(props)
end

return Poser
