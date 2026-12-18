--!strict
--[[
	WorldFx (client, Rock Tycoon M2): the world-builder's client-side motion, all read from the world (Models/*):
	- the Cliff Belt chute hopper (World...Chute, attributes MinX / MaxX; Hopper model) slides to
	  Motion.chuteX(workspace ChuteT0, now), clamped to MinX..MaxX: the same x the server pours from.
	- `Spin` attributes (deg/s) outside the board (the board's elements are Elements.luau's): a Model with Spin turns
	  its "Disc" / "Rim" (Void Rift, about the disc axis) or its "Orb" (Rebirth Altar); a BasePart with Spin turns
	  about its own axis (Cylinder: X, else Y).
	- the Lightning bay's zap points (Attachments ZapA / ZapB): a flickering Neon-yellow Beam between them.
	- Board.Cup (15 bins, attribute Drift): the x100 cup glides every frame at Layout.cupX(server time) (the server
	  moves it at 10 Hz and stays authoritative for hits; this only smooths the look). Fallback: a ping-pong
	  from its XMin / XMax / Speed attributes.
	- the Rebirth Altar's "Count" sign: "$X / $1T" (Content.Signs.RebirthCount).
	30 Hz, BulkMoveTo, only within 220 studs of the camera; every step pcall-guarded.

	WorldFx.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local LocalPlayer = Players.LocalPlayer

local WorldFx = {}

type Spinner = { part: BasePart, base: CFrame, rate: number, axis: string }

local spinners: { [BasePart]: Spinner } = {}
local chutes: { Model } = {}
local zaps: { [Attachment]: Beam } = {}
local counts: { TextLabel } = {}

local function underBoard(inst: Instance): boolean
	local cur = inst.Parent
	while cur and cur ~= workspace do
		if cur.Name == "Board" then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function addSpin(p: BasePart, rate: number)
	if spinners[p] then
		return
	end
	local axis = if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then "X" else "Y"
	spinners[p] = { part = p, base = p.CFrame, rate = rate, axis = axis }
end

local function zap(a: Attachment)
	if zaps[a] then
		return
	end
	local b = a.Parent and a.Parent:FindFirstChild("ZapB")
	if not b or not b:IsA("Attachment") then
		return
	end
	local L = Theme.Elementals and Theme.Elementals.Lightning or {}
	local beam = Instance.new("Beam")
	beam.Name = "RTZap"
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Color = ColorSequence.new(L.Zap or Theme.Colors.Flash, L.Accent or Theme.Colors.Gold)
	beam.LightEmission = 1
	beam.Width0 = 0.5
	beam.Width1 = 0.3
	beam.Segments = 12
	beam.FaceCamera = true
	beam.Enabled = false
	beam.Parent = a.Parent
	zaps[a] = beam
end

local function consider(d: Instance)
	local spin = d:GetAttribute("Spin")
	if type(spin) == "number" and spin ~= 0 and not underBoard(d) then
		if d:IsA("Model") then
			for _, n in { "Disc", "Rim", "Orb" } do
				local c = d:FindFirstChild(n)
				if c and c:IsA("BasePart") then
					addSpin(c, spin)
				end
			end
		elseif d:IsA("BasePart") then
			addSpin(d, spin)
		end
	end
	if d:IsA("Model") and d.Name == "Chute" and d:GetAttribute("MinX") ~= nil and not table.find(chutes, d) then
		table.insert(chutes, d)
	end
	if d:IsA("Attachment") and d.Name == "ZapA" then
		zap(d)
	end
	if d:IsA("SurfaceGui") and d.Name == "Count" and d.Parent and d.Parent.Name == "Count" then
		local l = d:FindFirstChild("Line1")
		if l and l:IsA("TextLabel") and not table.find(counts, l) then
			table.insert(counts, l)
		end
	end
end

local function near(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < 220
end

local acc = 0
local parts: { BasePart } = {}
local cfs: { CFrame } = {}
local function step(dt: number)
	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	local now = Ctx.now()
	local t = os.clock()
	table.clear(parts)
	table.clear(cfs)
	for p, s in spinners do
		if not p.Parent then
			spinners[p] = nil
		elseif near(s.base.Position) then
			local a = math.rad(s.rate * t)
			table.insert(parts, p)
			table.insert(cfs, if s.axis == "X" then s.base * CFrame.Angles(a, 0, 0) else s.base * CFrame.Angles(0, a, 0))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- the chute hopper
	local M = Ctx.Motion
	local t0 = workspace:GetAttribute("ChuteT0")
	for i = #chutes, 1, -1 do
		local m = chutes[i]
		if not m.Parent then
			table.remove(chutes, i)
			continue
		end
		local hopper = m:FindFirstChild("Hopper")
		if hopper and hopper:IsA("Model") and type(t0) == "number" and M and type(M.chuteX) == "function" then
			local ok, x = pcall(M.chuteX, t0, now)
			if ok and type(x) == "number" then
				local lo = tonumber(m:GetAttribute("MinX")) or -56
				local hi = tonumber(m:GetAttribute("MaxX")) or 56
				local cur = hopper:GetPivot()
				local tx = math.clamp(x, lo, hi)
				if math.abs(cur.X - tx) > 0.01 then
					hopper:PivotTo(CFrame.new(tx, cur.Y, cur.Z) * cur.Rotation)
				end
			end
		end
	end
	-- lightning zaps flicker
	for a, beam in zaps do
		if not a.Parent then
			zaps[a] = nil
		elseif near(a.WorldPosition) then
			local on = math.random() < 0.55
			beam.Enabled = on
			if on then
				beam.CurveSize0 = math.random(-30, 30) / 10
				beam.CurveSize1 = math.random(-30, 30) / 10
			end
		else
			beam.Enabled = false
		end
	end
end

-- the drifting cup, every frame
local cupModel: Model? = nil
local function cupStep()
	local cup = cupModel
	if not cup or not cup.Parent then
		local c = Ctx.find("Board.Cup")
		cup = if c and c:IsA("Model") and c:GetAttribute("Drift") == true then c else nil
		cupModel = cup
	end
	if not cup then
		return
	end
	local now = Ctx.now()
	local x: number? = nil
	local L = Ctx.Layout
	if type(L) == "table" and type(L.cupX) == "function" then
		local ok, v = pcall(L.cupX, now)
		if ok and type(v) == "number" then
			x = v
		end
	end
	if not x then
		local lo = tonumber(cup:GetAttribute("XMin")) or -20
		local hi = tonumber(cup:GetAttribute("XMax")) or 20
		local sp = tonumber(cup:GetAttribute("Speed")) or 2.4
		local span = math.max(hi - lo, 0.01)
		local d = (sp * now) % (2 * span)
		x = if d <= span then lo + d else hi - (d - span)
	end
	local cur = cup:GetPivot()
	if math.abs(cur.X - (x :: number)) > 0.005 then
		cup:PivotTo(CFrame.new(x :: number, cur.Y, cur.Z) * cur.Rotation)
	end
end

local function refreshCounts()
	if #counts == 0 then
		return
	end
	local s = Ctx.state
	local rb = type(s) == "table" and s.rebirth
	local cost = (type(rb) == "table" and tonumber(rb.cost)) or 1e12
	local have = tonumber(LocalPlayer:GetAttribute("KitCoins")) or 0
	local text = if have >= cost then Content.Hud.RebirthReady else FallMath.fill(Content.Signs.RebirthCount, { Format.short(have), Format.short(cost) })
	for i = #counts, 1, -1 do
		local l = counts[i]
		if not l.Parent then
			table.remove(counts, i)
		else
			l.Text = text
		end
	end
end

function WorldFx.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if not world then
			return
		end
		for _, d in world:GetDescendants() do
			pcall(consider, d)
		end
		world.DescendantAdded:Connect(function(d)
			-- models fill their children after parenting: look again a moment later
			task.delay(0.5, function()
				if d.Parent then
					pcall(consider, d)
					if d:IsA("Model") then
						for _, c in d:GetDescendants() do
							pcall(consider, c)
						end
					end
				end
			end)
		end)
		refreshCounts()
	end)
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			Ctx.report("WorldFx.step", err)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(cupStep)
		if not ok then
			Ctx.report("WorldFx.cup", err)
		end
	end)
	Ctx.on("State", refreshCounts)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(refreshCounts)
end

return WorldFx
