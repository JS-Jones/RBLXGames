--!strict
--[[
	Guide (client): the first-time "where are the Mega Balls?" path (owner 2026-12-11). Only for players who have
	never picked up a ball:
	- a trail of big neon chevrons on the ground from your character to the Ball Pile (Layout.Pile.Center), flowing
	  toward the Pile, alternating Gold / Pink; it follows a walkable path (PathfindingService, recomputed every
	  0.8 s, straight-line fallback) and updates as you move
	- the Tutorial's floating arrow + "Grab a Mega Ball!" sign over the Pile stays (owner: keep it); this adds to it
	- gone for good on your first pick-up (Carry > 0). Saved: GameState.firstPickup (server flag) when present;
	  until then the fallback is "tutorial step 0 and no drops yet".
	Cheap: one pool of 2 x MAX anchored, non-colliding, non-querying parts, moved with BulkMoveTo.

	Guide.Start()
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local Theme = Ctx.Theme
local C = Theme.Colors
local LocalPlayer = Players.LocalPlayer

local Guide = {}

local MAX = 24 -- chevrons
local SPACING = 5 -- studs between chevrons
local SPEED = 7 -- studs/s of flow toward the Pile
local NEAR = 9 -- stop drawing within this many studs of the Pile's edge

local folder: Folder? = nil
local arms: { BasePart } = {}
local points: { Vector3 } = {}
local done = false
local phase = 0
local pathAt = 0
local computing = false

local function pileCenter(): Vector3?
	local pile = Ctx.Layout and Ctx.Layout.Pile
	local c = pile and pile.Center
	return if typeof(c) == "Vector3" then c else nil
end

local function hrp(): BasePart?
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

-- Never picked up a ball? (the server flag when present, else the tutorial's first step with no drops)
local function newPlayer(): boolean?
	local s = Ctx.state
	if type(s) ~= "table" then
		return nil -- not known yet
	end
	if s.firstPickup ~= nil then
		return s.firstPickup ~= true
	end
	local drops = type(s.stats) == "table" and tonumber(s.stats.drops) or 0
	return (tonumber(s.tutorial) or 0) == 0 and drops == 0
end

local function finish()
	if done then
		return
	end
	done = true
	RunService:UnbindFromRenderStep("MBDGuide")
	local f = folder
	if f then
		f:Destroy()
	end
	folder = nil
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "MBDGuide"
	f.Parent = workspace
	folder = f
	for i = 1, MAX * 2 do
		local p = Instance.new("Part")
		p.Name = "Chevron" .. i
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Size = Vector3.new(0.7, 0.3, 3)
		p.Color = if ((i - 1) // 2) % 2 == 0 then C.Gold else C.Pink
		p.Transparency = 1
		p.CFrame = CFrame.new(0, -500, 0)
		p.Parent = f
		arms[i] = p
	end
end

local function straight(from: Vector3, to: Vector3)
	table.clear(points)
	table.insert(points, from)
	table.insert(points, to)
end

local function recompute(from: Vector3, to: Vector3)
	if computing then
		return
	end
	computing = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
		local ok = pcall(function()
			path:ComputeAsync(from, to)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local wps = path:GetWaypoints()
			table.clear(points)
			for _, w in wps do
				table.insert(points, w.Position)
			end
		else
			straight(from - Vector3.new(0, 2.8, 0), Vector3.new(to.X, from.Y - 2.8, to.Z))
		end
		computing = false
	end)
end

-- The point `d` studs along the polyline (and its direction), or nil past the end.
local function along(d: number): (Vector3?, Vector3?)
	local acc = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local seg = (b - a).Magnitude
		if seg > 1e-3 and acc + seg >= d then
			local u = (d - acc) / seg
			return a:Lerp(b, u), (b - a).Unit
		end
		acc += seg
	end
	return nil, nil
end

local LEFT = CFrame.new(-0.9, 0, 0) * CFrame.Angles(0, math.rad(-45), 0)
local RIGHT = CFrame.new(0.9, 0, 0) * CFrame.Angles(0, math.rad(45), 0)
local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}

local function step(dt: number)
	local root = hrp()
	local target = pileCenter()
	if not root or not target then
		return
	end
	local carry = LocalPlayer:GetAttribute("Carry")
	if type(carry) == "number" and carry > 0 then
		finish() -- the first pick-up: gone for good
		return
	end
	local now = os.clock()
	if now - pathAt > 0.8 then
		pathAt = now
		if #points < 2 then
			straight(root.Position - Vector3.new(0, 2.8, 0), Vector3.new(target.X, root.Position.Y - 2.8, target.Z))
		end
		recompute(root.Position, target)
	end
	-- start the path at the character (the first waypoint lags while walking)
	if #points >= 1 then
		points[1] = root.Position - Vector3.new(0, 2.8, 0)
	end
	local total = 0
	for i = 1, #points - 1 do
		total += (points[i + 1] - points[i]).Magnitude
	end
	local stopAt = total - NEAR
	phase = (phase + dt * SPEED) % SPACING
	table.clear(moveParts)
	table.clear(moveCFs)
	local pulse = 0.15 + 0.15 * math.sin(now * 6)
	for i = 1, MAX do
		local d = 3 + (i - 1) * SPACING + phase
		local l, r = arms[2 * i - 1], arms[2 * i]
		local pos, dir = nil, nil
		if d < stopAt then
			pos, dir = along(d)
		end
		if pos and dir then
			local flat = Vector3.new(dir.X, 0, dir.Z)
			if flat.Magnitude < 0.05 then
				flat = Vector3.new(0, 0, -1)
			end
			local base = CFrame.lookAt(pos + Vector3.new(0, 0.25, 0), pos + Vector3.new(0, 0.25, 0) + flat.Unit)
			table.insert(moveParts, l)
			table.insert(moveCFs, base * LEFT)
			table.insert(moveParts, r)
			table.insert(moveCFs, base * RIGHT)
			-- fade in near you, fade out near the Pile
			local fade = math.clamp(math.min((d - 3) / 6, (stopAt - d) / 6), 0, 1)
			local t = 1 - (1 - pulse) * fade
			l.Transparency = t
			r.Transparency = t
		else
			l.Transparency = 1
			r.Transparency = 1
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Guide.Start()
	task.spawn(function()
		-- wait for the first GameState to know whether this player has ever picked up a ball
		local t0 = os.clock()
		while Ctx.state == nil and os.clock() - t0 < 30 do
			task.wait(0.25)
		end
		if newPlayer() ~= true or done then
			return
		end
		build()
		RunService:BindToRenderStep("MBDGuide", Enum.RenderPriority.Camera.Value + 5, step)
		Ctx.on("State", function()
			if not done and newPlayer() == false then
				finish()
			end
		end)
	end)
end

return Guide
