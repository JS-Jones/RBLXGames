--!strict
--[[
	Alerts: the pigeon's danger reads (GDD §6 "Crosshair warning", style.md colour jobs). Centre overlays, not slots.
	- Shot-ready edge glow: while you fly in the Crossing, the turret's shot is ready (now >= TurretReadyAt) and its aim
	  ray (World.Tower.Pivot along TurretYaw / TurretPitch) passes within warnRadius (Config.Turret.WarnRadius, 10) of
	  you, the screen edges glow LaserRed, strongest on the side the turret is on, + a soft tick on entering.
	  First time: the hint "RED GLOW = YOU'RE IN ITS SIGHTS!".
	- Sweep pulse: a thin LaserRed pulse on every edge in the last 10 s of the Crossing while you're still out there.
	- Radar ping (RadarPingAt changes) while you're invisible: "PINGED!".
	Alerts.Start()
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local Alerts = {}

local Content = Ctx.Content
local Theme = Ctx.Theme
local C = Theme.Colors

local function aimDir(yaw: number, pitch: number): Vector3
	local R = Ctx.Rules
	if R and type(R.aimDir) == "function" then
		local ok, d = pcall(R.aimDir, yaw, pitch)
		if ok and typeof(d) == "Vector3" then
			return d
		end
	end
	return HudMath.aimDir(yaw, pitch)
end

function Alerts.Start()
	local screen = Style.screen("DSPAlerts", 3, true)
	local edges: { [string]: Frame } = {}
	local function edge(name: string, anchor: Vector2, pos: UDim2, size: UDim2, rot: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = anchor
		f.Position = pos
		f.Size = size
		f.BackgroundColor3 = C.LaserRed
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1
		local g = Instance.new("UIGradient")
		g.Rotation = rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = screen
		edges[name] = f
	end
	edge("Left", Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.14, 1), 0)
	edge("Right", Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.14, 1), 180)
	edge("Top", Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.16), 90)
	edge("Bottom", Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.16), 270)

	local wasTargeted = false
	local lastPing = tonumber(Ctx.wattr("RadarPingAt")) or 0
	workspace:GetAttributeChangedSignal("RadarPingAt"):Connect(function()
		local at = tonumber(Ctx.wattr("RadarPingAt")) or 0
		if at > lastPing then
			lastPing = at
			if (tonumber(Ctx.attr("InvisUntil")) or 0) > Ctx.now() and Ctx.state() == "fly" then
				local fx = Ctx.kit.fx
				if fx then
					pcall(fx.toast, Content.Pops.Pinged, "bad", 1.4)
				end
				Ctx.sound("Ping", { volume = 0.6 })
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local now = Ctx.now()
			local flying = Ctx.phase() == "Crossing" and Ctx.state() == "fly" and not Ctx.isTurret()
			local hrp = Ctx.hrp()
			local cam = workspace.CurrentCamera
			local strength = 0
			local l, r, t, b = 0, 0, 0, 0
			if flying and hrp and cam then
				local readyAt = tonumber(Ctx.wattr("TurretReadyAt")) or 0
				local radius = tonumber(Ctx.cfg("Turret.WarnRadius", 10)) or 10
				if radius > 0 and now >= readyAt then
					local origin = Ctx.pivot()
					local dir = aimDir(tonumber(Ctx.wattr("TurretYaw")) or 0, tonumber(Ctx.wattr("TurretPitch")) or 0)
					local d = HudMath.rayDistance(origin, dir, hrp.Position)
					if d <= radius then
						strength = 1 - (d / radius) * 0.5
						local rel = cam.CFrame:PointToObjectSpace(origin)
						l, r, t, b = HudMath.edgeWeights(rel)
					end
				end
			end
			local targeted = strength > 0
			if targeted and not wasTargeted then
				Ctx.sound("Targeted", { volume = 0.35 })
				Ctx.emit("Hint", "Targeted")
			end
			wasTargeted = targeted
			-- sweep pulse
			local sweep = 0
			if flying then
				local at = tonumber(Ctx.wattr("SweepAt")) or 0
				if at > 0 and now >= at then
					sweep = 0.35 + 0.25 * math.sin(os.clock() * math.pi * 2)
				end
			end
			local pulse = 0.85 + 0.15 * math.sin(os.clock() * 18)
			local function set(name: string, w: number)
				local a = math.max(strength * w * pulse, sweep * 0.6)
				edges[name].BackgroundTransparency = 1 - math.clamp(a, 0, 0.85)
			end
			set("Left", l)
			set("Right", r)
			set("Top", t)
			set("Bottom", b)
		end)
		if not ok then
			Ctx.warnOnce("Alerts.step", err)
		end
	end)
end

return Alerts
