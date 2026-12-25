--!strict
--[[
	View/SnatchView: the Snatch from the client's RENDERED positions (advice 3; contract §5.7; gdd §10).
	The server pushes only non-geometric eligibility: GameEvent snatchable { ids } (birds YOU may snatch, within
	EyeRange + 60) and eyes { ids } (birds that may snatch YOU). This module does the geometry on what you see:
	  SNATCH    the nearest eligible bird inside Snatch.LockRange (30) and LockCone (35°) ahead turns DASH into
	            SNATCH (Control/Buttons.setSnatch) and gets a CoinGold lock-on bracket + "SNATCH!" over it.
	            Press: Control's Pilot.snatch(id) when it exists (it starts the lunge locally), else the Snatch
	            remote. The server re-checks with rewind; a refusal comes back as snatchEnd { result = "refused" }.
	  eyes      a shifty eye over every bird in `eyes` within Snatch.EyeRange (40): a white eyeball with an Ink
	            pupil glancing side to side (danger language: white + Ink, never red).
	Your own gates are checked too (not Dizzy, not a Fledgling, carrying MinCarry), so the button never lies, and
	while a hawk dives on you or a glint is on you the button stays DASH (TelegraphView.threat).
	SnatchView.Start()
	SnatchView.target(): string?     the locked target id ("p123" / "n2"), for the keyboard path in Control/Input
	SnatchView.press(): boolean      snatch the locked target now (the button and the keyboard both call this)
	SnatchView.set(kind, ids)        "snatchable" | "eyes" (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService

local Ctx = require(script.Parent.Parent.UI.Ctx)
local DangerMath = require(script.Parent.DangerMath)
local Who = require(script.Parent.Who)
local TelegraphView = require(script.Parent.TelegraphView)

local SnatchView = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local Config = Ctx.Config
local C = Theme.Colors
local SN = Config.Snatch or {}
local LOCK = SN.LockRange or 30
local CONE = SN.LockCone or 35
local EYE = SN.EyeRange or 40

local snatchable: { string } = {}
local eyes: { string } = {}
local target: string? = nil
local buttonOn = false
local reticle: BillboardGui? = nil
local eyeGuis: { [string]: BillboardGui } = {}
local remote: RemoteEvent? = nil
local lastPress = 0

local function clean(ids: any): { string }
	local out = {}
	if type(ids) == "table" then
		for _, v in ids do
			if type(v) == "number" then
				table.insert(out, "p" .. tostring(v))
			elseif type(v) == "string" and v ~= "" then
				table.insert(out, v)
			end
		end
	end
	return out
end

function SnatchView.set(kind: string, ids: any)
	if kind == "snatchable" then
		snatchable = clean(ids)
	elseif kind == "eyes" then
		eyes = clean(ids)
	end
end

function SnatchView.target(): string?
	return target
end

function SnatchView.press(): boolean
	local id = target
	if not id or os.clock() - lastPress < 0.3 then
		return false
	end
	lastPress = os.clock()
	local Pilot = Ctx.control("Pilot")
	if Pilot and type(Pilot.snatch) == "function" then
		local ok = pcall(Pilot.snatch, id, Who.pos(id))
		if ok then
			return true
		end
	end
	local r = remote
	if r then
		r:FireServer(id)
		return true
	end
	return false
end

local function myGates(now: number): boolean
	if Ctx.attr("Fledgling") == true then
		return false
	end
	if Ctx.num("DizzyUntil", 0) > now then
		return false
	end
	if Ctx.num("Load", 0) < (SN.MinCarry or 3) then
		return false
	end
	return Ctx.str("PerchAt") == ""
end

local function buildReticle(): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooSnatchLock"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(7, 7)
	bb.ClipsDescendants = false
	-- four CoinGold corner brackets with an Ink edge
	for i, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		for _, horiz in { true, false } do
			local f = Instance.new("Frame")
			f.Name = "B" .. i .. (if horiz then "h" else "v")
			f.AnchorPoint = Vector2.new(c[1], c[2])
			f.Position = UDim2.fromScale(c[1], c[2])
			f.Size = if horiz then UDim2.fromScale(0.34, 0.09) else UDim2.fromScale(0.09, 0.34)
			f.BackgroundColor3 = C.CoinGold
			f.BorderSizePixel = 0
			local s = Instance.new("UIStroke")
			s.Color = C.Ink
			s.Thickness = 2
			s.Parent = f
			f.Parent = bb
		end
	end
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.fromScale(0.5, -0.05)
	l.Size = UDim2.fromScale(1.6, 0.36)
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.Text = Content.Snatch.Ready
	l.TextColor3 = C.CoinGold
	l.TextStrokeColor3 = C.Ink
	l.TextStrokeTransparency = 0
	l.Parent = bb
	bb.Parent = workspace:FindFirstChild("CooClientFx") or workspace
	return bb
end

local function buildEye(): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "CooShiftyEye"
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(46, 30)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.MaxDistance = EYE + 40
	local ball = Instance.new("Frame")
	ball.Name = "Ball"
	ball.Size = UDim2.fromScale(1, 1)
	ball.BackgroundColor3 = C.White
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.5, 0)
	bc.Parent = ball
	local bs = Instance.new("UIStroke")
	bs.Color = C.Ink
	bs.Thickness = 3
	bs.Parent = ball
	local pupil = Instance.new("Frame")
	pupil.Name = "Pupil"
	pupil.AnchorPoint = Vector2.new(0.5, 0.5)
	pupil.Position = UDim2.fromScale(0.5, 0.55)
	pupil.Size = UDim2.fromScale(0.36, 0.56)
	pupil.BackgroundColor3 = C.Ink
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pupil
	pupil.Parent = ball
	-- a heavy Ink brow slanted down: shifty
	local brow = Instance.new("Frame")
	brow.Name = "Brow"
	brow.AnchorPoint = Vector2.new(0.5, 0.5)
	brow.Position = UDim2.fromScale(0.5, 0.08)
	brow.Size = UDim2.fromScale(1.05, 0.18)
	brow.Rotation = -10
	brow.BackgroundColor3 = C.Ink
	brow.BorderSizePixel = 0
	brow.Parent = ball
	ball.Parent = bb
	bb.Parent = workspace:FindFirstChild("CooClientFx") or workspace
	return bb
end

local function setButton(on: boolean)
	if on == buttonOn then
		return
	end
	local B = Ctx.control("Buttons")
	if B and type(B.setSnatch) == "function" then
		buttonOn = on
		pcall(B.setSnatch, on)
	end
end

local function step()
	local now = Ctx.now()
	local me = Who.root()
	local t: string? = nil
	-- a hawk or a glint on YOU: the button stays DASH (dodging beats snatching)
	if me and #snatchable > 0 and myGates(now) and not TelegraphView.threat() then
		local cands = {}
		for _, id in snatchable do
			local p = Who.pos(id)
			if p then
				table.insert(cands, { id = id, pos = p })
			end
		end
		local look = me.CFrame.LookVector
		local v = me.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude > 8 then
			look = v -- the way you are flying wins over the body's facing
		end
		t = DangerMath.pick(me.Position, look, cands, LOCK, CONE)
	end
	target = t
	setButton(t ~= nil)
	-- the lock-on bracket
	if t then
		local part = Who.part(t)
		if part then
			local r = reticle
			if not (r and r.Parent) then
				r = buildReticle()
				reticle = r
			end
			local rr = r :: BillboardGui
			rr.Adornee = part
			rr.Enabled = true
			local s = 7 + math.sin(os.clock() * 10) * 0.5
			rr.Size = UDim2.fromScale(s, s)
		end
	elseif reticle then
		(reticle :: BillboardGui).Enabled = false
	end
	-- shifty eyes over the birds that could snatch you
	local want: { [string]: boolean } = {}
	if me then
		for _, id in eyes do
			local p = Who.pos(id)
			if p and DangerMath.within(p, me.Position, EYE) then
				want[id] = true
			end
		end
	end
	for id, g in eyeGuis do
		if not want[id] then
			g:Destroy()
			eyeGuis[id] = nil
		end
	end
	local glance = math.sin(os.clock() * 2.6)
	for id in want do
		local g = eyeGuis[id]
		local part = Who.part(id)
		if not g and part then
			g = buildEye()
			eyeGuis[id] = g
			Ctx.emit("shiftyEye", { id = id })
		end
		if g and part then
			g.Adornee = part
			local ball = g:FindFirstChild("Ball")
			local pupil = ball and ball:FindFirstChild("Pupil")
			if pupil and pupil:IsA("Frame") then
				pupil.Position = UDim2.fromScale(0.5 + 0.22 * (if glance > 0.3 then 1 elseif glance < -0.3 then -1 else glance / 0.3), 0.55)
			end
		end
	end
end

local started = false
function SnatchView.Start()
	if started then
		return
	end
	started = true
	Ctx.on("snatchable", function(d: any)
		SnatchView.set("snatchable", if type(d) == "table" then d.ids else nil)
	end)
	Ctx.on("eyes", function(d: any)
		SnatchView.set("eyes", if type(d) == "table" then d.ids else nil)
	end)
	-- a refused or finished snatch: drop the lock for a moment (the server's lists follow)
	Ctx.on("snatchEnd", function(d: any)
		if type(d) == "table" and Who.isMe(d.a) then
			lastPress = os.clock() + 0.5
		end
	end)
	task.spawn(function()
		if not RunService:IsClient() then
			return
		end
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		local ev = remotes and remotes:WaitForChild("Snatch", 120)
		if ev and ev:IsA("RemoteEvent") then
			remote = ev
		end
	end)
	-- the SNATCH touch button: wire it unless Control already did
	task.spawn(function()
		for _ = 1, 30 do
			local B = Ctx.control("Buttons")
			if B then
				if B.onSnatch == nil then
					B.onSnatch = function()
						SnatchView.press()
					end
				end
				return
			end
			task.wait(1)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			Ctx.warnOnce("SnatchView", err)
		end
	end)
end

return SnatchView
