--!strict
--[[
	App: the single-player prototype client (gameplay engineer). Builds the room locally (Shared.Sim.Session) so
	this machine owns and simulates every body, drives the hand from Input, frames the fixed film-set camera, and
	shows the bare prototype HUD: a cursor dot (touch and gamepad), a highlight on what the hand would grab, a
	Reset button, a GRAB button on touch, a win or drop line, and a fade over the reset. Studio adds the tune panel.

	App.Start()
	Depth: the hand moves on a plane facing the camera. Its depth eases to whatever prop is under the cursor, and
	stays put over the floor or walls, so the player only ever points at things.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config: any = require(Shared:WaitForChild("Config"))
local CamMath = require(Shared:WaitForChild("CamMath"))
local InputMap = require(Shared:WaitForChild("InputMap"))
local Sim = Shared:WaitForChild("Sim")
local Session = require(Sim:WaitForChild("Session"))
local Driver = require(Sim:WaitForChild("Driver"))
local Proofs = require(Sim:WaitForChild("Proofs"))

local Input = require(script.Parent.Input)
local TunePanel = require(script.Parent.TunePanel)

local App = {}

local LOSE_LINES = { "Floor cake. Not eating that.", "That floor is not clean.", "No. Absolutely not.", "The floor had it first." }
local WIN_LINES = { "Mine.", "Worth it.", "Finally." }

local function hideDefaults()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
		end)
		if ok then
			break
		end
		task.wait(0.2)
	end
	UserInputService.ModalEnabled = true -- no default touch thumbstick or jump button
end

local function makeGui(player: Player)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ProtoHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local dot = Instance.new("Frame")
	dot.Name = "Cursor"
	dot.Size = UDim2.fromOffset(14, 14)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.Visible = false
	dot.Parent = gui
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot
	local ds = Instance.new("UIStroke")
	ds.Thickness = 2
	ds.Color = Color3.fromRGB(40, 34, 30)
	ds.Parent = dot
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.new(0.5, 0, 0.94, 0)
	line.Size = UDim2.new(0.8, 0, 0, 40)
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.TextColor3 = Color3.new(1, 1, 1)
	line.TextStrokeTransparency = 0.4
	line.Text = ""
	line.Parent = gui
	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 1
	fade.Size = UDim2.fromScale(1, 1)
	fade.ZIndex = 3
	fade.Parent = gui
	local function btn(name: string, text: string, pos: UDim2, size: UDim2): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = text
		b.Font = Enum.Font.GothamBold
		b.TextScaled = true
		b.TextColor3 = Color3.fromRGB(246, 238, 222)
		b.BackgroundColor3 = Color3.fromRGB(40, 34, 30)
		b.BackgroundTransparency = 0.15
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = pos
		b.Size = size
		b.ZIndex = 4
		b.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.25, 0)
		c.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.18, 0)
		pad.PaddingBottom = UDim.new(0.18, 0)
		pad.Parent = b
		return b
	end
	local reset = btn("Reset", "Reset", UDim2.new(1, -12, 0, 12), UDim2.fromOffset(96, 44))
	local grab = btn("Grab", "GRAB", UDim2.new(1, -24, 1, -150), UDim2.fromOffset(120, 120))
	grab.AnchorPoint = Vector2.new(1, 0)
	grab.Visible = UserInputService.TouchEnabled
	local gc = grab:FindFirstChildOfClass("UICorner") :: UICorner
	gc.CornerRadius = UDim.new(1, 0)
	local tune = btn("Tune", "Tune", UDim2.new(1, -116, 0, 12), UDim2.fromOffset(80, 44))
	tune.Visible = RunService:IsStudio()
	return gui, dot, line, fade, reset, grab, tune
end

function App.Start()
	local player = Players.LocalPlayer
	hideDefaults()
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable

	-- the room, built and simulated on this machine
	local old = workspace:FindFirstChild("Play")
	if old then
		old:Destroy()
	end
	local session = Session.new(workspace, Config, "StandIn")
	local gui, dot, line, fade, resetBtn, grabBtn, tuneBtn = makeGui(player)

	local function pick(t: { string }): string
		return t[math.random(1, #t)]
	end
	local endAt = 0
	session.onEvent = function(kind: string, _data: any)
		if kind == "lost" then
			line.Text = pick(LOSE_LINES)
		elseif kind == "won" then
			line.Text = pick(WIN_LINES)
			endAt = os.clock()
		elseif kind == "reset" then
			line.Text = ""
		end
	end
	local proofs = false
	local function resetRoom()
		if not proofs then
			session:Reset()
		end
	end
	local input = Input.Start({ onReset = resetRoom })
	resetBtn.Activated:Connect(resetRoom)
	grabBtn.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			input.touchGrab = true
		end
	end)
	grabBtn.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			input.touchGrab = false
		end
	end)
	TunePanel.Start({
		parent = gui,
		studio = RunService:IsStudio(),
		onResetRoom = resetRoom,
		onProofs = function(report: (string) -> ())
			if proofs then
				return
			end
			proofs = true
			local d = Driver.new(session)
			for _, name in Proofs.List do
				local ok, note = Proofs.Run(d, name)
				report(string.format("-- proof %s: %s (%s)", name, if ok then "WON" else "failed", note))
			end
			d:stop()
			session:Reset()
			proofs = false
		end,
	})
	tuneBtn.Activated:Connect(TunePanel.toggle)

	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.75
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Name = "GrabHighlight"
	hl.Parent = workspace

	local depth = 0.4
	local wantDepth = depth
	local pushT = 0

	RunService.RenderStepped:Connect(function(dt: number)
		local vp = cam.ViewportSize
		local cf, fov = CamMath.frame(vp.X / math.max(vp.Y, 1), Config.CamFov)
		-- slow push-in when the cake is near the mouth
		local cake = session:Cake()
		local want = 0
		if cake and session.state == "play" then
			local dd = (cake.Position - session:Mouth()).Magnitude
			want = math.clamp(1 - dd / Config.CamPushDist, 0, 1) * Config.CamPushIn
		end
		pushT += (want - pushT) * (1 - math.exp(-1.2 * dt))
		cam.CFrame = CamMath.pushIn(cf, session:Mouth(), pushT)
		cam.FieldOfView = fov
		-- the reset fade: dark over the end of the beat, clearing as the room is back
		if session.state == "lost" then
			local t = (session.now - session.stateAt) / Config.LoseBeat
			fade.BackgroundTransparency = 1 - math.clamp((t - 0.6) / 0.4, 0, 1)
		else
			fade.BackgroundTransparency = math.min(1, fade.BackgroundTransparency + dt * 2.5)
		end
		if proofs then
			return
		end
		input:Update(dt)
		dot.Visible = input.device ~= "mouse"
		dot.Position = UDim2.fromOffset(input.cursor.X, input.cursor.Y)
		-- the hand target: the cursor's ray on the hand's depth plane
		local ray = cam:ViewportPointToRay(input.cursor.X, input.cursor.Y)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local ex: { Instance } = { session.rig.hand, session.body.model }
		local held = session.rig:Held()
		if held then
			table.insert(ex, held)
		end
		rp.FilterDescendantsInstances = ex
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, rp)
		if hit then
			local inst: Instance? = hit.Instance
			while inst and inst ~= workspace and not (inst:IsA("Model") and inst:GetAttribute("Grab") ~= nil) do
				inst = inst.Parent
			end
			if inst and inst ~= workspace and inst:GetAttribute("Kind") ~= "Rug" then
				-- the depth of the part under the cursor (its middle, not its front face)
				wantDepth = math.clamp(hit.Instance.Position.Z, -4.3, 3.8)
			end
		end
		depth = InputMap.depthStep(depth, wantDepth, Config.MouseDepthRate, dt)
		local p = InputMap.rayPlaneZ(ray.Origin, ray.Direction, depth)
		if p then
			session.rig:SetTarget(p)
		end
		-- grab while held (sweep into something to catch it), release when let go
		if session.state == "play" then
			if input:Grabbing() then
				if not held then
					session.rig:Grab()
				end
			elseif held then
				session.rig:Release()
			end
		end
		local target = session.rig:Held() or (session.rig:Candidate())
		hl.Adornee = target
		hl.Enabled = target ~= nil
		hl.OutlineColor = if session.rig:Held() then Color3.fromRGB(255, 214, 90) else Color3.new(1, 1, 1)
		hl.FillColor = hl.OutlineColor
		grabBtn.BackgroundColor3 = if session.rig:Held() then Color3.fromRGB(150, 110, 40) else Color3.fromRGB(40, 34, 30)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		if proofs then
			return
		end
		session:Step(math.min(dt, 0.1))
		if session.state == "won" and os.clock() - endAt > 4 then
			session:Reset()
		end
	end)
end

return App
