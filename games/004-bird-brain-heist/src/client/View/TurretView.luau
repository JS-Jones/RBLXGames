--!strict
--[[
	TurretView: poses World.Tower.Turret every frame (contract §6, style.md "Poses: Turret") with
	Models.Turret.aim(model, dir, recoil) (Motor6D Transforms, client-local) and spins its radar dish.
	- dir: the turret player's own camera look while seated in a match (instant feel), else TurretYaw / TurretPitch
	  (degrees, CFrame.fromOrientation convention; HudMath.aimDir), eased at <= Theme.Turret.Turn.MaxYawDegPerSec.
	- recoil: when TurretReadyAt jumps (a shot), the barrel kicks back over Recoil.KickOut and returns over KickBack.
	- The model is re-found whenever World.Tower gains a child (the mesh replaces the part-built fallback after load).
	- The status lights are server-side (Models.Turret.setLight); this module never touches them.
	TurretView.Start()
]]

local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local HudMath = require(script.Parent.Parent.UI.HudMath)

local TurretView = {}
local lastServo = 0

local Theme = Ctx.Theme

function TurretView.Start()
	local okM, Models = pcall(function()
		return require(Ctx.Shared:WaitForChild("Models", 10) :: any)
	end)
	local TurretModel = if okM and type(Models) == "table" then Models.Turret else nil
	if not TurretModel then
		warn("[DSP] TurretView: Shared.Models.Turret missing")
		return
	end

	local model: Model? = nil
	local function find()
		local world = workspace:FindFirstChild("World")
		local tower = world and world:FindFirstChild("Tower")
		local m = tower and tower:FindFirstChild("Turret")
		model = if m and m:IsA("Model") then m else nil
	end
	local hooked: Instance? = nil
	local function hook()
		local world = workspace:FindFirstChild("World")
		local tower = world and world:FindFirstChild("Tower")
		if tower and tower ~= hooked then
			hooked = tower
			tower.ChildAdded:Connect(function()
				task.defer(find)
			end)
			tower.ChildRemoved:Connect(function()
				task.defer(find)
			end)
		end
		find()
	end
	workspace.ChildAdded:Connect(function(c)
		if c.Name == "World" then
			task.delay(1, hook)
		end
	end)
	hook()

	local cur = Vector3.new(0, 0, 1)
	local lastReady = tonumber(Ctx.wattr("TurretReadyAt")) or 0
	local shotAt = -10
	local radar = 0
	local R = Theme.Turret.Recoil
	local maxTurn = math.rad(Theme.Turret.Turn.MaxYawDegPerSec or 180) * 2

	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(function()
			local m = model
			if not m or not m.Parent then
				hook()
				m = model
				if not m then
					return
				end
			end
			local target: Vector3
			local cam = workspace.CurrentCamera
			if Ctx.isTurret() and Ctx.inMatch() and cam then
				target = cam.CFrame.LookVector
			else
				local y = tonumber(Ctx.wattr("TurretYaw"))
				local p = tonumber(Ctx.wattr("TurretPitch"))
				if y and p then
					target = HudMath.aimDir(y, p)
				else
					target = cur
				end
			end
			-- ease toward the target, capped turn rate
			local ang = math.acos(math.clamp(cur:Dot(target), -1, 1))
			-- a short servo whirr when the aim swings fast (rate-limit 0.6 s)
			if ang > math.rad(25) and os.clock() - lastServo > 0.6 and dt > 0 then
				lastServo = os.clock()
				local base = m:FindFirstChild("Head") or m.PrimaryPart
				Ctx.sound("Servo", { volume = 0.4, parent = if base and base:IsA("BasePart") then base else nil })
			end
			if ang > 1e-4 then
				local step = math.min(ang, maxTurn * dt, ang * math.min(1, dt * 14))
				local k = step / ang
				cur = (cur:Lerp(target, k)).Unit
			end
			-- recoil on a shot
			local ra = tonumber(Ctx.wattr("TurretReadyAt")) or 0
			if ra > lastReady + 0.05 then
				shotAt = os.clock()
			end
			lastReady = ra
			local t = os.clock() - shotAt
			local recoil = 0
			if t < R.KickOut then
				recoil = t / R.KickOut
			elseif t < R.KickOut + R.KickBack then
				recoil = 1 - (t - R.KickOut) / R.KickBack
			end
			TurretModel.aim(m, cur, recoil * R.KickStuds)
			radar = (radar + dt * 90) % 360
			pcall(TurretModel.spinRadar, m, radar)
		end)
		if not ok then
			Ctx.warnOnce("TurretView.step", err)
		end
	end)
end

return TurretView
