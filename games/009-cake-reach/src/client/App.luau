--!strict
--[[
	App: the single-player prototype client (gameplay engineer). Builds the room locally (Shared.Sim.Session) so
	this machine owns and simulates every body, drives the hand from Input, frames the fixed film-set camera, and
	shows the bare prototype HUD: a cursor dot (touch and gamepad), a highlight on what the hand would grab, a
	Reset button, a GRAB button on touch, a win or drop line, and a fade over the reset. Studio adds the tune panel.

	App.Start()
	Depth: none. The cursor's ray meets the one play plane (Config.PlaneZ), where every playable thing lives.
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
local Looks = require(Sim:WaitForChild("Looks"))
local Sfx = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Sfx"))

local Input = require(script.Parent.Input)
local TunePanel = require(script.Parent.TunePanel)
local Show = require(script.Parent.Show)
local Travel = require(script.Parent.Show.Travel)
local Mood = require(script.Parent.Show.Mood)
local Levels = require(Sim:WaitForChild("Levels"))
local Cast = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cast"))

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
	local check = btn("Check", "Run physics check", UDim2.new(1, -206, 0, 12), UDim2.fromOffset(230, 44))
	check.Visible = RunService:IsStudio()
	check.BackgroundColor3 = Color3.fromRGB(176, 72, 60)
	return gui, dot, line, fade, reset, grab, tune, check
end

-- The artists' looks, plugged into Sim/Looks (physics never changes): the room's skins for the rug, cake and
-- plate, the chair, table and fork skins, and Mortimer as the body.
local function registerLooks()
	local models = Shared:FindFirstChild("Models")
	if not models then
		return
	end
	local function load(name: string): any
		local m = models:FindFirstChild(name)
		if not (m and m:IsA("ModuleScript")) then
			return nil
		end
		local ok, mod = pcall(require, m)
		return if ok then mod else nil
	end
	local Room = load("Room")
	if Room and Room.Skin then
		for kind, skin in { Rug = "Rug", Cake = "CakeSlice", Plate = "Plate" } do
			Looks.props[kind] = function(m: Model, pivot: CFrame): Instance?
				-- a level can have a shorter rug: the skin takes the real rug's length
				local root = m.PrimaryPart
				return Room.Skin(skin, pivot, if kind == "Rug" and root then root.Size.X else nil)
			end
		end
	end
	for _, kind in { "Chair", "Table", "Fork" } do
		local mod = load(kind)
		if mod and mod.Skin then
			Looks.props[kind] = function(m: Model, _pivot: CFrame): Instance?
				return mod.Skin(m)
			end
		end
	end
	local China = load("China")
	if China and China.Skin then
		for _, kind in China.Kinds do
			Looks.props[kind] = function(_m: Model, pivot: CFrame): Instance?
				return China.Skin(kind, pivot)
			end
		end
	end
	local DayProps = load("DayProps")
	if DayProps then
		for _, kind in { "Sock", "TinySock", "LinenBasket" } do
			Looks.props[kind] = function(m: Model, pivot: CFrame): Instance?
				local skin = DayProps.Build(kind, m:GetAttribute("Variant"))
				skin:PivotTo(pivot)
				return skin
			end
		end
	end
	local Mortimer = load("Mortimer")
	if Mortimer and Mortimer.Build then
		Looks.body = function(name: string, parent: Instance): any
			local who = if name ~= "Mortimer" and Cast.Ready(name) then load(name) else nil
			return if who and who.Build then who.Build(parent) else Mortimer.Build(parent)
		end
	end
end

-- Level progress as the server saved it ({ unlocked, levels = { ["n"] = { served, tidy, steady, sneaky, bestPulls } } })
-- and the level picker's hooks (the UI engineer's picker calls App.LoadLevel).
-- In Studio every level is open, so the owner can try any of them (the saved progress itself isn't touched).
local TRY_ALL = RunService:IsStudio()
App.progress = { unlocked = if TRY_ALL then Levels.Count else 1, levels = {} } :: any
App.session = nil :: any
App.onProgress = nil :: ((any) -> ())?

function App.LoadLevel(n: number, carry: boolean?): boolean
	local s = App.session
	if not s or n < 1 or n > Levels.Count or n > App.progress.unlocked then
		return false
	end
	s:LoadLevel(n, carry)
	return true
end

-- Sit another character in the chair (a fresh room; the server checks and remembers the pick).
App.onCharacter = nil :: ((string) -> ())?
function App.CanUse(id: string): boolean
	return Cast.Ready(id) and (TRY_ALL or Cast.Open(id, App.progress))
end
function App.SetCharacter(id: string): boolean
	local s = App.session
	if not s or not App.CanUse(id) then
		return false
	end
	if s.bodyName ~= id then
		s.bodyName = id
		s:LoadLevel(s.level)
		if App.onCharacter then
			App.onCharacter(id)
		end
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("Character")
	if ev and ev:IsA("RemoteEvent") then
		ev:FireServer(id)
	end
	return true
end

function App.Start()
	local player = Players.LocalPlayer
	registerLooks()
	hideDefaults()
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable

	-- the room, built and simulated on this machine
	local old = workspace:FindFirstChild("Play")
	if old then
		old:Destroy()
	end
	local session = Session.new(workspace, Config, "Mortimer")
	local gui, dot, line, fade, resetBtn, grabBtn, tuneBtn, checkBtn = makeGui(player)
	App.session = session
	-- saved progress: on join, open the highest level reached (only if nothing has been touched yet)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		local ev = remotes and remotes:WaitForChild("Progress", 10)
		if not (ev and ev:IsA("RemoteEvent")) then
			return
		end
		local first = true
		ev.OnClientEvent:Connect(function(p: any)
			if type(p) ~= "table" or type(p.unlocked) ~= "number" then
				return
			end
			local reached = math.clamp(math.floor(p.unlocked), 1, Levels.Count)
			App.progress = { unlocked = if TRY_ALL then Levels.Count else reached, levels = if type(p.levels) == "table" then p.levels else {}, smashes = p.smashes, drops = p.drops }
			local who = Cast.Of(p)
			if first and not session.touched and session.state == "play" and (reached > 1 or who ~= session.bodyName) then
				local changed = who ~= session.bodyName
				session.bodyName = who
				session:LoadLevel(reached)
				if changed and App.onCharacter then
					App.onCharacter(who)
				end
			end
			first = false
			if App.onProgress then
				App.onProgress(App.progress)
			end
		end)
		ev:FireServer()
	end)

	-- whose house it is, and the keepsakes on Mortimer's shelf (App.SyncHouse: now, as a visit begins or ends)
	local models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
	local House = require(models:WaitForChild("House")) :: any
	function App.SyncHouse()
		local world = workspace:FindFirstChild("World")
		local scenery = world and world:FindFirstChild("Scenery")
		if scenery then
			House.Sync(scenery, session.visiting or session.bodyName, App.progress) -- played as a friend, it's their house
		end
	end
	task.spawn(function()
		while session == App.session do
			App.SyncHouse()
			task.wait(0.4)
		end
	end)

	local function pick(t: { string }): string
		return t[math.random(1, #t)]
	end
	local endAt = 0
	local proofs = false
	local hookFlash = -10
	session.onEvent = function(kind: string, _data: any)
		if (kind == "lost" or kind == "won") and not proofs then
			-- lifetime counts (china smashed, cakes dropped) open more characters
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local tally = remotes and remotes:FindFirstChild("Tally")
			if tally and tally:IsA("RemoteEvent") then
				tally:FireServer(math.min(20, session.attempt.smashes), kind == "lost")
			end
		end
		if kind == "lost" then
			line.Text = pick(LOSE_LINES)
		elseif kind == "won" then
			line.Text = pick(WIN_LINES)
			endAt = os.clock()
			-- tell the server (it checks and saves; winning opens the next level)
			if session.medals and not proofs then
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local ev = remotes and remotes:FindFirstChild("LevelResult")
				if ev and ev:IsA("RemoteEvent") then
					ev:FireServer(session.level, session.medals, session.attempt.pulls)
				end
				App.progress.unlocked = math.max(App.progress.unlocked, math.min(session.level + 1, Levels.Count))
			end
		elseif kind == "reset" then
			line.Text = ""
		elseif kind == "hook" then
			-- the fork caught the table: a click (silent until the sound is in AudioIds) and the table glows green
			hookFlash = os.clock()
			Sfx.Play("Hook", { volume = 0.5 })
		end
	end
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
	-- Studio only: the physics check. One button, about 1.5 minutes, plain results and a text block to copy.
	local checkPanel = Instance.new("Frame")
	checkPanel.Name = "CheckPanel"
	checkPanel.Visible = false
	checkPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	checkPanel.Position = UDim2.fromScale(0.5, 0.5)
	checkPanel.Size = UDim2.new(0.62, 0, 0.7, 0)
	checkPanel.BackgroundColor3 = Color3.fromRGB(246, 238, 222)
	checkPanel.BackgroundTransparency = 0.05
	checkPanel.ZIndex = 6
	checkPanel.Parent = gui
	local cpc = Instance.new("UICorner")
	cpc.CornerRadius = UDim.new(0, 12)
	cpc.Parent = checkPanel
	local checkText = Instance.new("TextBox")
	checkText.Name = "Report"
	checkText.ClearTextOnFocus = false
	checkText.TextEditable = false
	checkText.MultiLine = true
	checkText.TextWrapped = true
	checkText.TextXAlignment = Enum.TextXAlignment.Left
	checkText.TextYAlignment = Enum.TextYAlignment.Top
	checkText.Font = Enum.Font.Code
	checkText.TextSize = 16
	checkText.TextColor3 = Color3.fromRGB(40, 34, 30)
	checkText.BackgroundColor3 = Color3.new(1, 1, 1)
	checkText.Position = UDim2.new(0, 14, 0, 14)
	checkText.Size = UDim2.new(1, -28, 1, -80)
	checkText.ZIndex = 7
	checkText.Text = ""
	checkText.Parent = checkPanel
	local closeBtn = Instance.new("TextButton")
	closeBtn.Text = "Close"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 18
	closeBtn.TextColor3 = Color3.fromRGB(246, 238, 222)
	closeBtn.BackgroundColor3 = Color3.fromRGB(40, 34, 30)
	closeBtn.AnchorPoint = Vector2.new(1, 1)
	closeBtn.Position = UDim2.new(1, -14, 1, -14)
	closeBtn.Size = UDim2.fromOffset(120, 44)
	closeBtn.ZIndex = 7
	closeBtn.Parent = checkPanel
	closeBtn.Activated:Connect(function()
		if not proofs then
			checkPanel.Visible = false
		end
	end)
	local buildId = "?"
	local bid = Shared:FindFirstChild("BuildId")
	if bid and bid:IsA("ModuleScript") then
		buildId = tostring(require(bid) :: any)
	end
	local function runChecks()
		if proofs then
			return
		end
		proofs = true
		checkPanel.Visible = true
		local header = "Running the physics check (about 7 minutes). Please don't touch anything...\n"
		checkText.Text = header
		-- the player's own attempts so far (the check's scripted hands don't count toward them)
		local play = Proofs.PlayNote(session.stats, session.now)
		local saved = session.stats
		session.stats = table.clone(saved)
		session.stats.losses = table.clone(saved.losses)
		local fpsN, fpsT = 0, 0
		local fpsConn = RunService.Heartbeat:Connect(function(dt: number)
			fpsN += 1
			fpsT += dt
		end)
		local levelBefore = session.level
		local d = Driver.new(session)
		local results = Proofs.RunAll(d, function(r)
			checkText.Text ..= string.format("%s  %s\n      %s\n", if r.ok then "PASS" else "FAIL", Proofs.Titles[r.name] or r.name, r.note)
		end)
		d:stop()
		fpsConn:Disconnect()
		session.stats = saved
		session:LoadLevel(levelBefore)
		local extra = string.format("(build %s, config %s, fork %.1f, plane z %.1f, %.0f fps)", buildId, tostring(Config.Id), Config.ForkLen, Config.PlaneZ, fpsN / math.max(fpsT, 1e-3))
		local report = Proofs.Report(results, session, extra, play)
		checkText.Text = report .. "\n\nSelect this text (click it, Ctrl+A, Ctrl+C) and send it to the studio."
		proofs = false
	end
	checkBtn.Activated:Connect(function()
		task.spawn(runChecks)
	end)
	TunePanel.Start({
		parent = gui,
		studio = RunService:IsStudio(),
		onResetRoom = resetRoom,
		onProofs = function(_report: (string) -> ())
			task.spawn(runChecks)
		end,
	})
	tuneBtn.Activated:Connect(TunePanel.toggle)
	Show.Start({ session = session, gui = gui, reset = resetRoom, busy = function(): boolean
		return proofs
	end })

	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.75
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Name = "GrabHighlight"
	hl.Parent = workspace

	local tipOffset: Vector3? = nil
	local wasGrabbing = false
	local pushT = 0
	local shift = 0 -- the camera along the long room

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
		if session.shimmy and session.going == "look" then
			-- the look from the left of the room to the ringing telephone on the far right wall, and back to him
			want = 0
			shift = CamMath.look(Config.ShimmyIntro - (session.goAt - session.now), CamMath.farShift())
		else
			local act = session.act
			local to = 0
			if session.shimmy then
				to = CamMath.roomShift(session.shimmy.x, Config.HipX)
			elseif act and act.sh then
				to = CamMath.roomShift(act.sh.x, Config.HipX)
			elseif act and act.seat then
				-- all the way right at the telephone, and back to the usual place by the time he is home
				to = math.clamp((act.seat.x - Config.HipX - 1.5) * 1.2, 0, CamMath.farShift())
			elseif session.seat then
				to = CamMath.roomShift(session.seat.x, Config.HipX)
			end
			shift += (to - shift) * (1 - math.exp(-(if session.shimmy or act then 2.6 else 1.6) * dt))
		end
		local home = cf
		if Travel.active then
			Travel.hurry = input:Grabbing() and not (session.visiting and session.act)
			session.hurry = Travel.hurry
			Travel.Step(dt)
			shift = Travel.Shift()
		end
		cf += Vector3.new(shift, 0, 0)
		pushT += (want - pushT) * (1 - math.exp(-1.2 * dt))
		cam.CFrame = if Travel.active then Travel.Camera(home) else CamMath.pushIn(cf, session:Mouth(), pushT)
		cam.FieldOfView = fov
		-- the reset fade: dark over the end of the beat, clearing as the room is back
		if Travel.dark > 0.01 then
			fade.BackgroundTransparency = 1 - math.clamp(Travel.dark * 1.6 - 0.6, 0, 1)
		elseif session.state == "lost" then
			local t = (session.now - session.stateAt) / Config.LoseBeat
			fade.BackgroundTransparency = 1 - math.clamp((t - 0.6) / 0.4, 0, 1)
		else
			fade.BackgroundTransparency = math.min(1, fade.BackgroundTransparency + dt * 2.5)
		end
		if proofs then
			return
		end
		Show.camera = shift
		local act = session.act
		input.direct = act ~= nil and not act.rig or session:Travelling()
		grabBtn.Visible = UserInputService.TouchEnabled and not input.direct and session.visiting == nil
		input:Update(dt)
		local pr = cam:ViewportPointToRay(input.cursor.X, input.cursor.Y)
		local vp2 = InputMap.rayPlaneZ(pr.Origin, pr.Direction, Config.PlaneZ)
		if session.visiting and session.act and vp2 then
			-- the secret ending: hold anywhere (or up) to get up
			session:SetInput(vp2, input:Grabbing() or UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
				or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.DPadUp))
		end
		if session.visiting or Travel.active or session.bridge then
			dot.Visible = false
			hl.Enabled = false
			session.leanInput = 0
			wasGrabbing = input:Grabbing()
			return
		end
		dot.Visible = input.device ~= "mouse" and not (input.direct and input.device == "touch")
		dot.Position = UDim2.fromOffset(input.cursor.X, input.cursor.Y)
		-- the hand target: the cursor's ray on the one play plane (exact aiming: nothing moves in depth)
		local ray = cam:ViewportPointToRay(input.cursor.X, input.cursor.Y)
		local held = session.rig:Held()
		local p = InputMap.rayPlaneZ(ray.Origin, ray.Direction, Config.PlaneZ)
		local tip = session.rig:TipPosition()
		if session:Travelling() then
			-- in the chair: hold right or left of him to lean that way; A / D, the arrows or a stick do the same
			tipOffset = nil
			local at = cam:WorldToViewportPoint(session.rig.ik.hip)
			local lean = 0
			if input:Grabbing() then
				lean = if input.cursor.X >= at.X then 1 else -1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				lean = 1
			elseif UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				lean = -1
			end
			for _, io in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if io.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(io.Position.X) > 0.3 then
					lean = math.sign(io.Position.X)
				end
			end
			session.leanInput = lean
			session.rig.hand.Anchored = true
			hl.Enabled = false
			wasGrabbing = input:Grabbing()
			return
		end
		if act and p then
			session:SetInput(p, input:Grabbing() and session.state == "play")
			if not act.rig then
				-- the act has the hand; a tap on him is still a poke
				tipOffset = nil
				hl.Enabled = false
				wasGrabbing = input:Grabbing()
				return
			end
		end
		if p and tip then
			-- holding the fork: the cursor steers its tines (relative to where they were at the grab, so it
			-- never jumps); the arm and body follow
			if not tipOffset then
				tipOffset = Vector3.new(tip.X - p.X, tip.Y - p.Y, 0)
			end
			session.rig:SetTipTarget(p + (tipOffset :: Vector3))
		elseif p then
			tipOffset = nil
			session.rig:SetTarget(p)
		end
		-- grab while held (sweep into something to catch it), release when let go
		if session.state == "play" then
			local grabbing = input:Grabbing()
			if grabbing then
				if not held then
					local got = session.rig:Grab()
					if not got and not wasGrabbing then
						-- a tap that grabbed nothing: did it land on him? (a poke: noises and faces, no physics)
						local bp = RaycastParams.new()
						bp.FilterType = Enum.RaycastFilterType.Include
						bp.FilterDescendantsInstances = { session.body.model }
						local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, bp)
						if hit then
							local pokeAt = hit.Instance:GetAttribute("Poke")
							session:Poke(if type(pokeAt) == "string" then pokeAt else hit.Instance.Name, hit.Position)
						end
					end
				end
			elseif held then
				session.rig:Release()
			end
			wasGrabbing = grabbing
		end
		local target = session.rig:Held() or (session.rig:Candidate())
		if session.hooked then
			-- while the fork has caught the table, the table glows green
			target = session:Find("Table")
		end
		hl.Adornee = target
		hl.Enabled = target ~= nil
		hl.OutlineColor = if session.hooked then Color3.fromRGB(120, 230, 140) elseif session.rig:Held() then Color3.fromRGB(255, 214, 90) else Color3.new(1, 1, 1)
		hl.FillColor = hl.OutlineColor
		hl.FillTransparency = if session.hooked and os.clock() - hookFlash < 0.3 then 0.35 else 0.75
		grabBtn.BackgroundColor3 = if session.rig:Held() then Color3.fromRGB(150, 110, 40) else Color3.fromRGB(40, 34, 30)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		if proofs then
			return
		end
		session:Step(math.min(dt, 0.1))
		Show.step(dt)
		Mood.Step(session, dt)
		if session.state == "won" and os.clock() - endAt > Show.winHold then
			-- a win opens the next level and goes straight on to it
			if session.level < Levels.Count and App.progress.unlocked > session.level then
				session:LoadLevel(session.level + 1)
			else
				session:Reset()
			end
		end
	end)
end

return App
