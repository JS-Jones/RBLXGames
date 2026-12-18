--!strict
--[[
	Guide (client, Rock Tycoon; forked from 002's Guide): the first-time arrow guide for the opening (GDD §4, §11;
	contract §2.9). The server derives the step (GameState.guide); this draws it:
	  grab / grab2      the Ball Platform (World.Platform.Dais)
	  drop / drop2      the Drop Ledge at the best lane (World.Ledge.DropLine, BestLaneX); on the ledge: the on-screen
	                    pointer at DROP ("HOLD!")
	  pick1 tank furnace gate1 pack5 area1 next   the pad GameState.guidePad names (World.Pads.Pad_<id>); "next" =
	                    the cheapest visible pad (server-picked)
	  mine / fill       the nearest Edge vein with rocks; near it on touch: the pointer at MINE
	  load              the tank's step pad (World.Factory.TankPad)
	  wait              review F3 "Mine more while it smelts!": the nearest Edge vein while the Edge has rocks and the
	                    pack has room; else the furnace. Hud.guideStep keeps "grab2" as "wait" until the platform
	                    holds 3 balls (or nothing more is coming)
	  mineIron          the nearest Quarry vein
	  done              nothing (everything is hidden)
	Looks: a trail of neon chevrons on the ground from you to the target along a walkable path (PathfindingService,
	recomputed every 0.5 s, straight-line fallback, Chaikin-smoothed), flowing toward it, Gold / Ember; and a big
	bouncing world arrow over the target. Hidden during the Fall Cam. A step change plays a small "done" chime.

	Guide.Start()
	Guide.target(step): Vector3?
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Hud = require(script.Parent.Hud)
local Pointer = require(script.Parent.Pointer)
local Pads = require(script.Parent.Pads)
local Drop = require(script.Parent.Fall.Drop)
local Audio = require(script.Parent.Fall.Audio)

local Theme = Ctx.Theme
local C = Theme.Colors
local LocalPlayer = Players.LocalPlayer
local GW = Ctx.Content.Guide or {}

local Guide = {}

local MAX = 24
local SPACING = 5
local SPEED = 7
local NEAR = 9

local folder: Folder? = nil
local arms: { BasePart } = {}
local arrow: { BasePart } = {}
local points: { Vector3 } = {}
local phase = 0
local pathAt = 0
local computing = false
local shown = false
local lastTarget: Vector3? = nil
local gAlpha = 0
local armCF: { [number]: CFrame } = {}
local lastStep: string? = nil

local PAD_STEPS = { pick1 = "pick1", tank = "tank", furnace = "furnace", gate1 = "gate1", pack5 = "pack5", area1 = "area1" }

local function hrp(): BasePart?
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

local function nearestVein(area: string, from: Vector3): Vector3?
	local f = Ctx.find("Veins")
	if not f then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, m in f:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local a = m:GetAttribute("Area")
		local id = m:GetAttribute("VeinId")
		local inArea = a == area or (type(id) == "string" and string.sub(id, 1, #area) == area)
		local rocks = m:GetAttribute("Rocks")
		if inArea and (type(rocks) ~= "number" or rocks > 0) then
			local p = m:GetPivot().Position
			local d = (p - from).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best
end

function Guide.target(step: string?): Vector3?
	local root = hrp()
	local from = if root then root.Position else Vector3.zero
	if step == "grab" or step == "grab2" then
		return Ctx.posOf(Ctx.find("Platform.Dais")) or Ctx.posOf(Ctx.find("Platform"))
	elseif step == "drop" or step == "drop2" then
		local line = Ctx.find("Ledge.DropLine")
		local p = Ctx.posOf(line) or Ctx.posOf(Ctx.find("Ledge.Deck"))
		if p then
			local x = workspace:GetAttribute("BestLaneX")
			return Vector3.new(if type(x) == "number" then x else p.X, p.Y, p.Z - 3)
		end
		return nil
	elseif step and (PAD_STEPS[step] or step == "next") then
		-- GameState.guidePad names the pad the arrow targets (server v34); the step's own pad as a fallback
		local s = Ctx.state
		local gp = if type(s) == "table" and type(s.guidePad) == "string" and s.guidePad ~= "" then s.guidePad else PAD_STEPS[step]
		return if gp then Pads.spot(gp) else nil
	elseif step == "mine" or step == "fill" then
		return nearestVein("edge", from)
	elseif step == "wait" then
		local s = Ctx.state
		local cap = tonumber(LocalPlayer:GetAttribute("PackCap"))
			or (type(s) == "table" and type(s.derived) == "table" and tonumber(s.derived.pack))
			or 0
		local have = tonumber(LocalPlayer:GetAttribute("Pack"))
			or (type(s) == "table" and type(s.pack) == "table" and #s.pack)
			or 0
		local vein = if have < cap then nearestVein("edge", from) else nil
		return vein or Ctx.posOf(Ctx.find("Factory.Furnace"))
	elseif step == "load" then
		return Ctx.posOf(Ctx.find("Factory.TankPad"))
	elseif step == "mineIron" then
		return nearestVein("quarry", from)
	end
	return nil
end

-- Chevrons + world arrow ------------------------------------------------------------------------------------------------
local function mk(name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Size = size
	p.Color = color
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	return p
end

local function build()
	if folder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "RTGuide"
	f.Parent = workspace
	folder = f
	for i = 1, MAX * 2 do
		arms[i] = mk("Chevron" .. i, Vector3.new(0.7, 0.3, 3), if ((i - 1) // 2) % 2 == 0 then C.Gold else C.Ember)
	end
	-- the world arrow: a shaft and two head bars, pointing down
	arrow[1] = mk("ArrowShaft", Vector3.new(1.2, 4, 1.2), C.Gold)
	arrow[2] = mk("ArrowHeadL", Vector3.new(1.2, 3.2, 1.2), C.Gold)
	arrow[3] = mk("ArrowHeadR", Vector3.new(1.2, 3.2, 1.2), C.Gold)
end

local function hideAll()
	if not shown then
		return
	end
	shown = false
	for _, p in arms do
		p.Transparency = 1
	end
	for _, p in arrow do
		p.Transparency = 1
	end
	table.clear(points)
	lastTarget = nil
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
		if lastTarget and (lastTarget - to).Magnitude < 0.5 then
			if ok and path.Status == Enum.PathStatus.Success then
				local raw = {}
				for _, w in path:GetWaypoints() do
					table.insert(raw, w.Position)
				end
				for _ = 1, 2 do
					if #raw < 3 then
						break
					end
					local out = { raw[1] }
					for i = 1, #raw - 1 do
						local a, b = raw[i], raw[i + 1]
						table.insert(out, a:Lerp(b, 0.25))
						table.insert(out, a:Lerp(b, 0.75))
					end
					table.insert(out, raw[#raw])
					raw = out
				end
				table.clear(points)
				for _, p in raw do
					table.insert(points, p)
				end
			else
				straight(from - Vector3.new(0, 2.8, 0), Vector3.new(to.X, from.Y - 2.8, to.Z))
			end
		end
		computing = false
	end)
end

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

-- On-screen pointer (DROP on the ledge, MINE near a vein on touch) ------------------------------------------------------
local function uiTarget(step: string?): (GuiObject?, string?)
	if (step == "drop" or step == "drop2") and LocalPlayer:GetAttribute("OnLedge") == true then
		local b = Hud.dropButton
		if b and b.Visible then
			return b, GW.Drop
		end
	end
	if step == "mine" or step == "fill" or step == "mineIron" or step == "wait" then
		local hs = Hud.screen
		local slot = hs and hs:FindFirstChild("MineSlot")
		if slot and slot:IsA("GuiObject") and slot.Visible and Hud.inputLabel("Mine") == (Ctx.Content.Input.Mine.Touch or "") then
			return slot, GW.Mine
		end
	end
	return nil, nil
end

local function step(dt: number)
	local s = Ctx.state
	local g = Hud.guideStep(s)
	if lastStep ~= nil and g ~= lastStep and g ~= nil then
		Audio.play("Chime", 1.5, 0.45)
		Ctx.emit("GuideStepDone", lastStep, g)
	end
	lastStep = g
	local fall = Drop.camOn()
	local pt, ptext = uiTarget(g)
	Pointer.set(if fall then nil else pt, ptext)
	local root = hrp()
	local tgt = if root and g and g ~= "done" and not fall then Guide.target(g) else nil
	local want = if root and tgt then 1 else 0
	gAlpha += (want - gAlpha) * math.min(1, dt * 6)
	if not root or not tgt then
		if gAlpha < 0.03 then
			hideAll()
		elseif shown then
			for _, p in arms do
				if p.Transparency < 1 then
					p.Transparency = math.min(1, p.Transparency + dt * 4)
				end
			end
			for _, p in arrow do
				p.Transparency = math.min(1, p.Transparency + dt * 4)
			end
		end
		return
	end
	if not lastTarget or (lastTarget - tgt).Magnitude > 0.5 then
		lastTarget = tgt
		table.clear(points)
		pathAt = 0
	end
	local now = os.clock()
	if now - pathAt > 0.5 then
		pathAt = now
		if #points < 2 then
			straight(root.Position - Vector3.new(0, 2.8, 0), Vector3.new(tgt.X, root.Position.Y - 2.8, tgt.Z))
		end
		recompute(root.Position, tgt)
	end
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
	shown = true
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
			local lift = 0.25 + 0.12 * math.sin(now * 4 + d * 0.4)
			local base = CFrame.lookAt(pos + Vector3.new(0, lift, 0), pos + Vector3.new(0, lift, 0) + flat.Unit)
			for k, cf in { base * LEFT, base * RIGHT } do
				local idx = 2 * i - 2 + k
				local prev = armCF[idx]
				local nxt = cf
				if prev and (prev.Position - cf.Position).Magnitude < 3.5 then
					nxt = prev:Lerp(cf, math.min(1, dt * 14))
				end
				armCF[idx] = nxt
				table.insert(moveParts, if k == 1 then l else r)
				table.insert(moveCFs, nxt)
			end
			local fade = math.clamp(math.min((d - 3) / 6, (stopAt - d) / 6), 0, 1) * gAlpha
			local t = 1 - (1 - pulse) * fade
			l.Transparency = t
			r.Transparency = t
		else
			l.Transparency = 1
			r.Transparency = 1
		end
	end
	-- the world arrow bobs over the target, turned to face the camera
	local cam = workspace.CurrentCamera
	local bob = math.abs(math.sin(now * 3)) * 2
	local top = tgt + Vector3.new(0, 9 + bob, 0)
	local face = if cam then Vector3.new(cam.CFrame.Position.X, top.Y, cam.CFrame.Position.Z) else top + Vector3.new(0, 0, 1)
	local base = CFrame.lookAt(top, face)
	table.insert(moveParts, arrow[1])
	table.insert(moveCFs, base * CFrame.new(0, 1.5, 0))
	table.insert(moveParts, arrow[2])
	table.insert(moveCFs, base * CFrame.new(-0.9, -1.2, 0) * CFrame.Angles(0, 0, math.rad(40)))
	table.insert(moveParts, arrow[3])
	table.insert(moveCFs, base * CFrame.new(0.9, -1.2, 0) * CFrame.Angles(0, 0, math.rad(-40)))
	for _, p in arrow do
		p.Transparency = 1 - gAlpha * 0.9
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Guide.Start()
	build()
	RunService:BindToRenderStep("RTGuide", Enum.RenderPriority.Camera.Value + 5, step)
	Ctx.on("ObjectiveTapped", function()
		pathAt = 0
		gAlpha = 0
	end)
end

return Guide
