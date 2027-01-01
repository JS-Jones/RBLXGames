--!strict
--[[
	Show: everything Cake Too Far says, sounds and shows around the physics (ui-engineer). It only listens: it reads
	the session's events and state and never moves a physical body, so pokes, faces and sounds can't change a level.
	  Sound      effects from the events, the drag loop following the table's speed, music and room underneath
	  Talk       every subtitle spoken as gibberish syllables in the line's mood, muzzle and brows along
	  Poke       taps on Mortimer that grab nothing: a wobble, a noise, a face; huffs, then the raspberry
	  Subtitles  lines from Content.Lines at the right moments, with silence between them
	  Faces      strain, near miss, smash, cake on the floor, win, boredom, a glance when the cake comes close
	  Hud        try tag, scene tag, Reset, sound on / off, hints
	  Travel     the camera leaning in as a scene sets up the next one, and the end of the day
	  Mood       how bright the room is, and the things nobody explains

	Show.Start(app)   app = { session, gui, reset: () -> (), busy: (() -> boolean)?, App?, seed? }  (after App sets
	                  onEvent). App = LoadLevel / progress / onProgress for the level picker (default: the App module)
	Show.nextLevel(): number?   the next open level (the win card's Next level); Show.picker() for tests
	Show.step(dt)     every Heartbeat right after session:Step
	  Bridges     Sim/Stage: each scene sets up the next one in view; the camera only leans (Travel)
	Show.event(kind, data)   what the session's onEvent also calls (tests call it directly)
	Show.deed(kind, data)    an act's own event (Deeds)
	Show.winHold      App's auto-reset delay after a win: never (the win card's button resets)
	Show.state        for tests: { tries, pulls, face, lines, events, win }
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content: any = require(Shared:WaitForChild("Content"))
local AudioIds: any = require(Shared:WaitForChild("AudioIds"))
local Config: any = require(Shared:WaitForChild("Config"))
local Theme: any = require(Shared:WaitForChild("Theme"))

local Sound = require(script.Sound)
local Talk = require(script.Talk)
local Lines = require(script.Lines)
local Poke = require(script.Poke)
local Subtitles = require(script.Subtitles)
local Hud = require(script.Hud)
local Picker = require(script.Picker)
local Weather = require(script.Weather)
local StoryCard = require(script.StoryCard)
local Travel = require(script.Travel)
local Mood = require(script.Mood)
local Deeds = require(script.Deeds)
local Ending = require(script.Ending)
local Stage = require(Shared:WaitForChild("Sim"):WaitForChild("Stage")) :: any
local HudSlots = require(script.Parent:WaitForChild("HudSlots"))

local Show = {}

Show.winHold = math.huge
Show.camera = 0 -- where the camera stands along the room (App)
Show.state = { tries = 1, pulls = 0, face = "Idle", lines = 0, events = 0, win = false, level = 1 }

local app: any = nil
local rng = Random.new()
local now = 0
local schedule: { { at: number, fn: () -> () } } = {}
local talker: Talk.Talker = nil :: any
local picker: Lines.Picker = nil :: any
local poker: Poke.Poker = Poke.new()
local strip: Subtitles.Strip = nil :: any
local hud: Hud.Hud = nil :: any
local picker2: Picker.Picker? = nil
local card: StoryCard.Card? = nil
-- set below, used by the events above them
local setSpeaker: (string) -> ()
local storyIntro: (number) -> ()
local storyHook: (number) -> ()
local secret: () -> ()
local journey: (number) -> ()
local onward: (number) -> ()
local howTo: (number) -> ()
local finale: () -> ()
local storyOf: (number) -> any
local levelsApi: any = nil -- App (LoadLevel, progress, onProgress)
local levelCount = #Content.Levels
local glint: Highlight? = nil
local flash: Frame? = nil

-- face
local faceOverride: string? = nil
local faceUntil = 0
local faceShown: string? = nil

-- voice one-shots
local lastVoice = -10
local winDuckUntil = 0

-- session-wide
local lastInput = 0
local sighed = false
local firstGrab = false
local forkEverHeld = false
local everHooked = false
local everGrabbed = false
local hinted = false
local resetTimes: { number } = {}
local skipReset = false
local lostAt = -10

-- per try
local try = {
	pullsBase = 0,
	tipArmed = true,
	tippedSaid = false,
	ooh = false,
	nearArmed = false,
	longDrag = false,
	strainT = 0,
	strainCd = 0,
	tableVy = 0,
	lands = {} :: { [Model]: number },
	landCd = {} :: { [Model]: number },
	thudCd = 0,
	stretch = 0,
}

-- drag loop
local drag: Sound? = nil
local dragVol = 0
local dragSpeed = 0.7

-- the acts' loops (Deeds.Loops): reel, blower, castors, paws
local loops: { [string]: Sound } = {}

-- fork taps
local tapFork: Model? = nil
local tapConns: { RBXScriptConnection } = {}
local tapCd = 0
local wasLatched = false

-- wobbles: { parts, pivot, t, amp }
local wobbles: { { parts: { BasePart }, pivot: Vector3, t: number, amp: number } } = {}
local applied: { [BasePart]: { base: CFrame, set: CFrame } } = {}

local function after(sec: number, fn: () -> ())
	table.insert(schedule, { at = now + sec, fn = fn })
end

local function session(): any
	return app and app.session
end

local function body(): any
	local s = session()
	return s and s.body
end

local function isBusy(): boolean
	return app ~= nil and app.busy ~= nil and app.busy()
end

local function setFace(name: string, secs: number)
	faceOverride = name
	faceUntil = now + secs
end

local function voice(name: string, force: boolean?, opts: { volume: number?, speed: number? }?)
	if talker:Busy() and not force then
		return
	end
	if now - lastVoice < 0.6 and not force then
		return
	end
	lastVoice = now
	Sound.Play(name, opts)
end

local function speak(line: string, mood: string, interrupt: boolean?): boolean
	local dur = talker:Say(line, mood, interrupt)
	if not dur then
		return false
	end
	picker:spoke(now, dur)
	strip:Show(line, math.max((Theme.UI and Theme.UI.SubtitleSeconds) or 3, dur + 0.9))
	Show.state.lines += 1
	return true
end

local function say(cat: string, force: boolean?): boolean
	if isBusy() then
		return false
	end
	local rule = Lines.Rules[cat]
	if talker:Busy() and not (rule and rule.priority) then
		return false
	end
	local line, mood = picker:want(cat, now, force)
	if not line then
		return false
	end
	return speak(line, mood, rule and rule.priority)
end

local function shake(amount: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local t0 = os.clock()
	local name = "CakeShowShake"
	if not RunService:IsClient() then
		return
	end
	pcall(function()
		RunService:UnbindFromRenderStep(name)
	end)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 5, function()
		local k = os.clock() - t0
		if k > 0.3 then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local a = amount * (1 - k / 0.3)
		cam.CFrame *= CFrame.new(math.noise(k * 40, 1) * a, math.noise(k * 40, 2) * a, 0)
	end)
end

local function screenFlash(alpha: number)
	local f = flash
	if not f then
		return
	end
	f.BackgroundTransparency = 1 - alpha
	f.Visible = true
end

-- the poked body part(s) and their neighbours wobble together (pure visuals, put back by the next Pose)
local GROUPS: { [string]: { string } } = {
	Belly = { "Body", "Jumper", "Torso", "Belly" },
	Hat = { "Hat", "Bobble" },
	Head = { "Hat", "Bobble" },
	Muzzle = { "Moustache", "Snout" },
}

local function wobble(kind: string, pos: Vector3?, amp: number)
	local b = body()
	if not b or not b.parts then
		return
	end
	local list: { BasePart } = {}
	local names = GROUPS[kind]
	if names then
		for _, n in names do
			local p = b.parts[n]
			if p then
				table.insert(list, p)
			end
		end
	else
		-- a tusk or a foot: the nearest part of that kind
		local best, bd = nil, math.huge
		for n, p in b.parts do
			if Poke.kindOf(n) == kind then
				local d = if pos then (p.Position - pos).Magnitude else 0
				if d < bd then
					best, bd = p, d
				end
			end
		end
		if best then
			table.insert(list, best)
		end
	end
	if #list == 0 then
		return
	end
	table.insert(wobbles, { parts = list, pivot = pos or list[1].Position, t = 0, amp = amp })
end

local function stepWobbles(dt: number)
	-- undo last frame's offset if nothing re-posed the part
	for p, a in applied do
		if p.Parent and p.CFrame == a.set then
			p.CFrame = a.base
		end
	end
	table.clear(applied)
	for i = #wobbles, 1, -1 do
		local w = wobbles[i]
		w.t += dt
		if w.t > 0.9 then
			table.remove(wobbles, i)
			continue
		end
		local e = math.exp(-5 * w.t) * math.sin(w.t * 2 * math.pi * 7)
		local rot = CFrame.new(w.pivot) * CFrame.Angles(0, 0, math.rad(7 * w.amp * e)) * CFrame.new(-w.pivot)
		local bob = Vector3.new(0, 0.12 * w.amp * e, 0)
		for _, p in w.parts do
			if p.Parent then
				local base = p.CFrame
				local set = rot * base + bob
				p.CFrame = set
				applied[p] = { base = base, set = set }
			end
		end
	end
end

local function onPoke(data: any)
	local name = if type(data) == "table" then data.part else nil
	if type(name) ~= "string" then
		return
	end
	local r = poker:hit(name, now)
	if not r then
		return
	end
	wobble(r.kind, data.pos, r.wobble)
	if r.ignored then
		return
	end
	if r.raspberry then
		talker:Stop()
		Sound.Play("Raspberry")
		talker.flap = 1
		after(Poke.RaspberryLen, function()
			talker.flap = 0
		end)
	else
		if r.sound then
			Sound.Play(r.sound)
		end
		if r.voice then
			voice(r.voice, true)
		end
		if r.huff then
			after(0.25, function()
				Sound.Play("Huff" .. r.huff)
			end)
		end
	end
	setFace(r.face, r.faceFor)
end

local function newTry()
	local s = session()
	try.pullsBase = if s and s.stats then s.stats.pulls else 0
	try.tipArmed = true
	try.tippedSaid = false
	try.ooh = false
	try.nearArmed = false
	try.longDrag = false
	try.strainT = 0
	try.lands = {}
	try.landCd = {}
	wobbles = {}
	table.clear(applied)
end

function Show.event(kind: string, data: any)
	Show.state.events += 1
	if isBusy() then
		return
	end
	if kind == "poke" then
		onPoke(data)
	elseif kind == "wobble" then
		-- the player's warning: every time, a high china rattle and a worried face
		Sound.Play("CupSetDown", { volume = 0.45, speed = 1.35 + rng:NextNumber(0, 0.15) })
		after(0.09, function()
			Sound.Play("CupSetDown", { volume = 0.35, speed = 1.5 + rng:NextNumber(0, 0.15) })
		end)
		if faceOverride ~= "NearMiss" then
			setFace("Bend", 0.8)
		end
	elseif kind == "fling" then
		Sound.Play("RugSlide", { volume = 0.7, speed = 1.6 })
		voice("Ooh", true, { speed = 1.25 })
		setFace("NearMiss", 1.8)
		shake(0.12)
		after(0.9, function()
			say("Fling")
		end)
	elseif kind == "hook" then
		Sound.Play("HookCatch")
		voice("Grunt" .. rng:NextInteger(1, 3))
		setFace("Grab", 0.8)
		shake(0.05)
		if not everHooked then
			everHooked = true
			say("Hooked", true)
			hud:Hint(Content.Intro[3], 3.5)
		else
			say("Hooked")
		end
	elseif kind == "grab" then
		everGrabbed = true
		local k = if typeof(data) == "Instance" then data:GetAttribute("Kind") else nil
		if k == "Fork" then
			forkEverHeld = true
			Sound.Play("ForkPickup")
		elseif k == "Rug" then
			Sound.Play("RugSlide")
		elseif k == "Cake" then
			voice("Ooh")
		end
		if hinted then
			hud:Hint(nil)
		end
		if not firstGrab then
			firstGrab = true
			after(0.3, function()
				say("FirstGrab", true)
			end)
		end
	elseif kind == "smash" then
		Sound.Play("ChinaSmash")
		setFace("Smash", 1.3)
		shake(0.25)
		screenFlash(0.18)
		after(0.45, function()
			voice("Hmph")
		end)
		after(0.8, function()
			say("Smash")
		end)
	elseif kind == "spear" then
		Sound.Play("CakeSquish")
		after(0.2, function()
			voice("Ooh")
		end)
	elseif kind == "lost" then
		lostAt = now
		Sound.Play("CakeSplat")
		shake(0.2)
		setFace("Floor", 2.5)
		after(0.45, function()
			voice("Grumble")
		end)
		after(0.9, function()
			say("Floor")
		end)
	elseif kind == "won" then
		local goal = if session() and session().Goal then session():Goal() else "mouth"
		Sound.Play(if goal == "ear" then "PhonePickup" elseif goal == "mouth" then "Chomp" else "KeepsakeChime")
		setFace("Win", 30)
		after(0.6, function()
			Sound.Play("WinFanfare")
			winDuckUntil = now + 4
		end)
		after(1.0, function()
			say("Win", true)
		end)
		after(1.5, function()
			local ss = session()
			if not ss then
				return
			end
			local n = ss.attempt.pulls
			local m = ss.medals or {}
			local cushions = (if m.served then 1 else 0) + (if m.tidy then 1 else 0) + (if m.steady then 1 else 0)
			Show.state.pulls = n
			hud:Hint(string.format(Content.Hud.Result, cushions, n) .. (if m.sneaky then "  " .. Content.Results.StampNew else ""), 3.2)
		end)
		-- no card, no button: the day carries straight on
		after(if Show.state.level == 1 then 3.4 else 2.4, function()
			local ss = session()
			if ss and ss.state == "won" then
				journey(Show.state.level)
			end
		end)
	elseif kind == "bridged" then
		onward(data)
	elseif kind == "act" then
		if type(data) == "table" then
			Show.deed(data.kind, data.data)
		end
	elseif kind == "ring" then
		-- the first ring of the day is another bell, from another line (lore)
		if data == 1 then
			Sound.Play("OldRing")
			strip:Show(Content.Lore.Crackle, 2)
			Sound.Play("Crackle", { volume = 0.25 })
		else
			Sound.Play("PhoneRing")
		end
		local ph = session() and session():Find("Handset")
		local look = ph and ph:FindFirstChild("Look")
		if look and data == 1 then
			setFace("Bored", 1.2)
		end
	elseif kind == "windup" then
		Sound.Play("HatSqueak", { speed = 1.3, volume = 0.5 })
		hud:Hint(Content.Hud.Incoming, 1.2)
	elseif kind == "thrown" then
		Sound.Play("ResetWhoosh", { speed = 1.3, volume = 0.4 })
		local ss = session()
		if ss and ss.attempt.thrown == 3 and typeof(data) == "Instance" and data.PrimaryPart then
			-- this one was sent before, and came back (lore)
			local root = data.PrimaryPart :: BasePart
			local tag = Instance.new("Part")
			tag.Name = "Stamp"
			tag.Size = Vector3.new(0.84, 0.5, 0.04)
			tag.Color = Color3.fromRGB(246, 238, 220)
			tag.CanCollide, tag.CanQuery, tag.CanTouch, tag.Massless = false, false, false, true
			tag.CFrame = root.CFrame * CFrame.new(0, 0, root.Size.Z / 2 + 0.06) * CFrame.Angles(0, 0, math.rad(-8))
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, tag
			w.Parent = tag
			local sg = Instance.new("SurfaceGui")
			sg.Face = Enum.NormalId.Back
			sg.CanvasSize = Vector2.new(210, 125)
			sg.Parent = tag
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, 1)
			l.BackgroundTransparency = 1
			l.Font = Enum.Font.SpecialElite
			l.TextScaled = true
			l.TextColor3 = Color3.fromRGB(176, 44, 44)
			l.Text = Content.Lore.Returned
			l.Parent = sg
			tag.Parent = data
		end
	elseif kind == "caught" then
		Sound.Play("KeepsakeChime")
		hud:Hint(string.format(Content.Hud.Caught, data, Config.CatchCount), 1.6)
		setFace("Grab", 0.8)
		say("Caught")
	elseif kind == "dropped" then
		Sound.Play("BookThud", { speed = 1.5, volume = 0.5 })
		setFace("NearMiss", 1)
		say("Dropped")
	elseif kind == "shimmy" then
		if data == "turn" then
			voice("Sigh")
			for i = 0, 2 do
				after(i * 0.36, function()
					Sound.Play("HookCatch", { speed = 0.7, volume = 0.5 })
				end)
			end
		elseif data == "go" then
			hud:Hint(Content.Hud.Shimmy, 7)
		elseif data == "lift" then
			Sound.Play("HatSqueak", { speed = 0.8, volume = 0.3 })
			setFace("Strain", 0.7)
		elseif data == "land" then
			Sound.Play("HookCatch", { speed = 0.8 + math.random() * 0.15, volume = 0.6 })
			shake(0.06)
		elseif data == "bonk" then
			Sound.Play("BookThud", { speed = 1.2, volume = 0.6 })
			setFace("NearMiss", 0.8)
			say("Bonk")
		elseif data == "save" then
			voice("Ooh")
			setFace("NearMiss", 1)
			hud:Hint(Content.Hud.Save, 1)
			say("Saved")
		elseif data == "fell" then
			Sound.Play("TableThud")
			Sound.Play("CakeFall", { speed = 1.4, volume = 0.5 })
			shake(0.3)
			setFace("Floor", 2)
			after(0.4, function()
				say("Fell")
			end)
		elseif data == "up" then
			Sound.Play("ResetWhoosh", { speed = 1.3, volume = 0.5 })
			say("Upright")
		elseif data == "arrived" then
			Sound.Play("KeepsakeChime")
			setFace("Win", 1.5)
			say("Arrived", true)
		end
	elseif kind == "splash" then
		Sound.Play("ToyIn")
		hud:Hint(string.format(Content.Hud.Splash, data, Config.TossCount), 1.6)
		setFace("Grab", 0.8)
	elseif kind == "bookback" then
		Sound.Play("CupSetDown", { speed = 0.8, volume = 0.4 })
	elseif kind == "missed" then
		say("Missed", true)
	elseif kind == "gust" then
		if data == "warn" then
			Sound.Play("WindWhoosh", { speed = 1.3, volume = 0.25 })
		elseif data == "blow" then
			Sound.Play("WindWhoosh")
			say("Gust")
		end
	elseif kind == "level" then
		local n = if type(data) == "number" then data else 1
		Show.state.tries = 1
		Show.state.level = n
		Show.state.journey = nil
		if not (Travel.keep and n == 1) then
			Travel.Stop()
		end
		hud:SetLog(1)
		hud:SetLevel(n)
		hud:HideWin()
		if talker then
			talker:Stop()
			talker.offstage = false
		end
		local sitting = session()
		if sitting and (Content.Cast :: any)[sitting.who] then
			setSpeaker(sitting.who)
		end
		storyIntro(n)
		howTo(n)
		if n == 1 and not Ending.played and levelsApi and Ending.Ready(levelsApi.progress) then
			after(4, secret)
		end
		if picker2 then
			picker2:SetCurrent(n)
			picker2:Close()
		end
	elseif kind == "autofix" then
		skipReset = true
	elseif kind == "reset" then
		hud:HideWin()
		faceOverride = nil
		if session() and session().visiting then
			newTry()
			return
		end
		if skipReset then
			skipReset = false
			newTry()
			return
		end
		Show.state.tries += 1
		hud:SetLog(Show.state.tries)
		Sound.Play("ResetWhoosh")
		newTry()
		-- three player resets in a row, each within a second of the last
		if now - lostAt > 3 then
			table.insert(resetTimes, now)
			while #resetTimes > 3 do
				table.remove(resetTimes, 1)
			end
			if #resetTimes == 3 and resetTimes[3] - resetTimes[1] <= 2 then
				table.clear(resetTimes)
				say("ResetSpam", true)
			end
		elseif rng:NextNumber() < 0.3 then
			after(0.8, function()
				voice("Sigh")
			end)
		end
	end
end

-- an act's own events: a sound, a face, a line, a shake (Deeds), and the few that need more
function Show.deed(kind: string, data: any)
	local d = Deeds.Map[kind]
	if kind == "miss" and data == "snap" then
		d = { sfx = "LineSnap", face = "Smash", secs = 1.2, say = "Snap", shake = 0.1 }
	elseif kind == "miss" and data == "decoy" then
		d = { sfx = "HookSet", speed = 0.8, face = "NearMiss", secs = 1.2, say = "Decoy" }
	elseif kind == "yanked" and rng:NextNumber() < 0.5 then
		Sound.Play("Foghorn", { volume = 0.2 })
	end
	if not d then
		return
	end
	if d.sfx then
		Sound.Play(if kind == "note" then "HighNote" .. ((data or 0) % 3 + 1) else d.sfx, { volume = d.volume, speed = d.speed })
	end
	if d.voice then
		voice(d.voice)
	end
	if d.face then
		setFace(d.face, d.secs or 1)
	end
	if d.shake then
		shake(d.shake)
	end
	if d.say then
		after(0.35, function()
			say(d.say, d.force)
		end)
	end
	local act = session() and session().act
	if kind == "toyin" then
		hud:Hint(string.format(Content.Hud.Toys, data), 1.2)
	elseif kind == "cup" and act then
		hud:Hint(string.format(Content.Hud.Cups, data, act.o.need), 1.2)
	elseif kind == "friend" then
		hud:Hint(string.format(Content.Hud.Friend, (Content.Cast :: any)[data].Name), 1.2)
	elseif kind == "topple" then
		Sound.Play("BookTopple", { speed = 0.9 + 0.06 * data })
	elseif kind == "note" then
		-- her high note: the fog outside flinches
		Mood.Fog(0.05)
		after(1.2, function()
			Mood.Fog(nil)
		end)
	elseif kind == "tucked" then
		after(1.6, function()
			strip:SetSpeaker(Content.Cast.Yuzu.Name)
			strip:Show(Content.Lore.YuzuAsleep, 2.6)
			after(2.7, function()
				strip:SetSpeaker((Content.Cast :: any)[Show.state.character or "Mortimer"].Name)
			end)
		end)
	end
end

-- tines brushing the table without catching: a light tick
local function bindForkTaps(s: any)
	local fork = s:Find("Fork")
	if fork == tapFork then
		return
	end
	for _, c in tapConns do
		c:Disconnect()
	end
	table.clear(tapConns)
	tapFork = fork
	if not fork then
		return
	end
	for _, t in fork:GetChildren() do
		if t:IsA("BasePart") and t.Name == "Tines" then
			table.insert(tapConns, t.Touched:Connect(function(o: BasePart)
				local m = o:FindFirstAncestorOfClass("Model")
				local ss = session()
				if m and m:GetAttribute("Kind") == "Table" and ss and not ss.hooked and now > tapCd then
					tapCd = now + 0.25
					Sound.Play("ForkTap")
				end
			end))
		end
	end
end

local LANDS: { [string]: string } = { Plate = "CupSetDown", Saucer = "CupSetDown", Teacup = "CupSetDown", Book = "BookThud" }

local function watch(dt: number)
	local s = session()
	if not s or not s.rig then
		return
	end
	bindForkTaps(s)
	-- one stroke done: the tines slip off by themselves after a full pull (reach out and catch again)
	local latched = s.latch ~= nil
	if wasLatched and not latched and s.diag and s.diag.lastRelease == "stroke done" and s.state == "play" then
		Sound.Play("ForkTap", { volume = 0.35, speed = 0.8 })
		after(0.08, function()
			voice("Grunt" .. rng:NextInteger(1, 3), false, { volume = 0.45, speed = 1.12 })
		end)
		if not faceOverride then
			setFace("Grab", 0.6)
		end
	end
	wasLatched = latched
	local tblM = s:Find("Table")
	local tbl = tblM and tblM.PrimaryPart
	-- the drag loop follows the table's speed
	local speed = 0
	if tbl then
		local v = tbl.AssemblyLinearVelocity
		speed = Vector2.new(v.X, v.Z).Magnitude
		-- tips and thuds
		local tilt = math.deg(math.acos(math.clamp(tbl.CFrame.UpVector.Y, -1, 1)))
		if tilt > 12 and try.tipArmed then
			try.tipArmed = false
			Sound.Play("TableTip")
		elseif tilt < 6 then
			try.tipArmed = true
		end
		if tilt > 60 and not try.tippedSaid and s.state == "play" then
			try.tippedSaid = true
			setFace("Tipped", 1.6)
			after(0.6, function()
				say("Tipped")
			end)
		end
		if try.tableVy < -5 and v.Y > -1.5 and now > try.thudCd then
			try.thudCd = now + 0.5
			Sound.Play("TableThud")
			shake(0.15)
		end
		try.tableVy = v.Y
	end
	local wantVol = if s.state == "play" then 0.6 * math.clamp((speed - 0.25) / 3, 0, 1) else 0
	dragVol += (wantVol - dragVol) * math.min(1, dt * 10)
	dragSpeed += ((0.7 + 0.65 * math.clamp(speed / 5, 0, 1)) - dragSpeed) * math.min(1, dt * 6)
	if drag then
		drag.Volume = if dragVol < 0.01 then 0 else dragVol
		drag.PlaybackSpeed = dragSpeed
	end
	for name, v in Deeds.Loops(if s.state == "play" then s.act else nil) do
		local l = loops[name]
		if l then
			l.Volume += (v * ((AudioIds.Volume and AudioIds.Volume[name]) or 1) - l.Volume) * math.min(1, dt * 12)
		end
	end
	-- china and books landing
	for kind, snd in LANDS do
		for _, m in s:FindAll(kind) do
			local pp = m.PrimaryPart
			if pp then
				local vy = pp.AssemblyLinearVelocity.Y
				local last = try.lands[m] or 0
				if last < -4 and vy > -1 and now > (try.landCd[m] or 0) then
					try.landCd[m] = now + 0.3
					Sound.Play(snd)
				end
				try.lands[m] = vy
			end
		end
	end
	if s.state ~= "play" then
		return
	end
	-- pulls: the long haul
	local pulls = if s.stats then s.stats.pulls - try.pullsBase else 0
	Show.state.pulls = pulls
	if pulls >= 4 and not try.longDrag then
		try.longDrag = true
		say("LongDrag")
	end
	-- the cake near his mouth: a glance when it comes close, a near miss when it gets away
	local cake = s:Cake()
	if cake then
		-- a slide whistle as the cake drops
		if cake.AssemblyLinearVelocity.Y < -9 and cake.Position.Y > 1 and s.state == "play" and not (s.rig and s.rig:Held() == cake.Parent) and now > (try.fallCd or 0) then
			try.fallCd = now + 2
			Sound.Play("CakeFall")
		end
		local d = (cake.Position - s:GoalSpot()).Magnitude
		local reach = Config.MouthReach or 1.7
		if d < 7 and not try.ooh then
			try.ooh = true
			setFace("NearMiss", 0.6)
			voice("Ooh")
		end
		if d < reach + 1.2 then
			try.nearArmed = true
		elseif try.nearArmed and d > reach + 3 then
			try.nearArmed = false
			setFace("NearMiss", 1.6)
			voice("Hmph")
			after(0.7, function()
				say("NearMiss")
			end)
		end
	end
	-- strain at full stretch
	local ok, pose = pcall(function()
		return s.rig:Pose(s.look)
	end)
	local stretch = if ok and pose and not (s.act and not s.act.rig) then pose.stretch or 0 else 0
	if stretch > 0.96 then
		try.strainT += dt
		if try.strainT > 0.5 and now > try.strainCd then
			try.strainCd = now + 5
			voice("Strain" .. rng:NextInteger(1, 2))
		end
	else
		try.strainT = 0
	end
	try.stretch = stretch
end

local function baseFace(): string
	local s = session()
	if s and s.state == "won" then
		return "Win"
	elseif s and s.state == "lost" then
		return "Floor"
	end
	if try.stretch > 0.9 then
		return "Strain"
	end
	if now - lastInput > 20 then
		return "Bored"
	end
	if s and s.rig and s.rig:Held() then
		return if try.stretch > 0.75 then "Bend" else "Grab"
	end
	return "Idle"
end

local function stepFace()
	local name = if faceOverride and now < faceUntil then faceOverride else baseFace()
	if now >= faceUntil then
		faceOverride = nil
	end
	Show.state.face = name
	local b = body()
	if name ~= faceShown and b and type(b.SetExpression) == "function" then
		faceShown = name
		pcall(b.SetExpression, b, name)
	end
end

-- the first minute: a glint on the fork until it's held, then on the table until the first catch, and a few words
-- only if nothing has been grabbed for 15 s
local function stepHints()
	local s = session()
	local g = glint
	if not s or not g then
		return
	end
	local target: Instance? = nil
	local period = 3
	local goal = if s.Goal then s:Goal() else "mouth"
	if goal == "toss" then
		-- where to throw: the basket while a sock is in the hand, the socks otherwise
		target = if s.rig and s.rig:Held() then s:Find("LinenBasket") else s:Find("Sock")
		period = 1.6
	elseif goal == "catch" then
		target = s.parcel
		period = 0.9
	elseif goal == "act" and not (s.act and s.act.rig) then
		target = nil
	elseif not forkEverHeld then
		target = s:Find("Fork")
	elseif not everHooked then
		local held = s.rig and s.rig:Held()
		if held and held:GetAttribute("Kind") == "Fork" then
			target = s:Find("Table")
			period = 4
		end
	end
	local phase = now % period
	local pulse = if phase < 0.7 then math.sin(phase / 0.7 * math.pi) else 0
	g.Adornee = target
	g.Enabled = target ~= nil and pulse > 0.01 and s.state == "play"
	g.FillTransparency = 1 - 0.45 * pulse
	g.OutlineTransparency = 1 - pulse
	if not everGrabbed and not hinted and now > 15 and now - lastInput < 60 then
		hinted = true
		hud:Hint(Content.Intro[2], 7)
	end
end

local function stepIdle()
	local idle = now - lastInput
	if idle > 8 and not sighed then
		sighed = true
		voice("Sigh")
	end
	-- idle lines after 20 s without input; they stop after a minute (AFK)
	if idle > 20 and idle < 60 then
		say("Idle")
	end
end

-- the next level if it's open (the win card then says Next level), else nil
function Show.nextLevel(): number?
	local s = session()
	local n = (if s and type(s.level) == "number" then s.level else 1) + 1
	local p = levelsApi and levelsApi.progress
	if levelsApi and n <= levelCount and p and (p.unlocked or 1) >= n then
		return n
	end
	return nil
end

-- Whose turn it is in the chair: their lines, their name on the strip, their voice's pitch.
function setSpeaker(id: string)
	local c = (Content.Cast :: any)[id] or Content.Cast.Mortimer
	local all = if c.Lines then table.clone(c.Lines) else table.clone(Content.Lines)
	if not c.Lines then
		all.Fling = Content.Lines.Fling or Content.Lines.NearMiss
	end
	picker = Lines.new(all, rng)
	if talker then
		talker.pitch = c.Pitch or 1
	end
	if strip then
		strip:SetSpeaker(c.Name)
	end
	if picker2 then
		picker2:SetCharacter(id)
	end
	Show.state.character = id
end

function Show.picker(): any
	return picker2
end

function storyOf(n: number): any
	return (Content.Story :: any)[n]
end

-- the scene's opening card
function storyIntro(n: number)
	local st = storyOf(n)
	if card and st then
		Sound.Play("CardFlip")
		card:Show(st.Time .. ", " .. st.Place, st.Intro, 6)
	end
end

-- how this scene is played, in one line, a moment after it opens
function howTo(n: number)
	local lv = Content.Levels[n] or Content.Levels[1]
	hud:Hint(string.format(Content.Hud.LevelTag, n, lv.Name), 2)
	if lv.How then
		after(2.4, function()
			if Show.state.level == n and session() and not session().visiting then
				hud:Hint(lv.How, 6)
			end
		end)
	end
end

-- while the next scene is being set up, somebody says something about it (on the telephone, through the hatch, upstairs)
function storyHook(n: number)
	local st = storyOf(n)
	if not st or st.Hook == "" then
		return
	end
	local who = (Content.Cast :: any)[st.Caller or "Mortimer"]
	strip:SetSpeaker(who.Name)
	strip:Show(st.Hook, 4.2)
	talker.pitch = who.Pitch or 1
	talker.offstage = true
	talker:Say(st.Hook, "Happy", true)
	after(4.3, function()
		local me = (Content.Cast :: any)[Show.state.character or "Mortimer"]
		strip:SetSpeaker(me.Name)
		talker.pitch = me.Pitch or 1
		talker.offstage = false
	end)
end

-- out of scene n and into the next, in view: the last thing he did sets it up (Sim/Stage.Bridges)
function journey(n: number)
	local ss = session()
	if n == 1 then
		onward(n) -- the telephone's own look along the wall does the rest
		return
	elseif n == levelCount then
		finale()
		return
	end
	if not ss:StartBridge() then
		onward(n)
		return
	end
	local b = Stage.Bridges[n]
	Show.state.journey = n
	hud:Hint(nil)
	Travel.Start(Show.camera or 0)
	Travel.Go(b.cam)
	local bridge = ss.bridge
	for _, c in b.cues do
		after(c.t, function()
			if ss.bridge ~= bridge then
				return -- he didn't wait for it
			end
			if c.sfx then
				Sound.Play(c.sfx, { volume = c.volume, speed = c.speed })
			end
			if c.shake then
				shake(c.shake)
			end
			if c.face then
				setFace(c.face, c.secs or 1)
			end
		end)
	end
	if b.say then
		after(0.3, function()
			storyHook(n)
		end)
	end
end

-- the scene after n, straight on
function onward(n: number)
	local ss = session()
	local to = if n < levelCount then n + 1 else 1
	Show.state.journey = nil
	if not (levelsApi and type(levelsApi.LoadLevel) == "function" and levelsApi.LoadLevel(to, true)) then
		ss:LoadLevel(to, true)
	end
end

-- the day he got up (Ending): every True Lazy stamp, and scene 1 again. Studio: the L key shows it
function secret()
	local ss = session()
	if not ss or ss.level ~= 1 or ss.visiting or Travel.active then
		return
	end
	card:Hide()
	Ending.Play({
		session = ss,
		after = after,
		hint = function(t: string?, sec: number?)
			hud:Hint(t, sec)
		end,
		strip = function(name: string, t: string, sec: number)
			strip:SetSpeaker(name)
			strip:Show(t, sec)
		end,
		load = function(n: number)
			ss:LoadLevel(n)
		end,
		house = function()
			if levelsApi and levelsApi.SyncHouse then
				levelsApi.SyncHouse()
			end
		end,
	})
end

-- the end of the day, and the start of the same one (design/lore.md: the quiet reveal)
function finale()
	local ss = session()
	Show.state.journey = levelCount
	hud:Hint(nil)
	Sound.Play("BirthdayTune")
	Travel.Start(Show.camera or 0)
	local function out()
		if ss.act and ss.act.Flames then
			ss.act.lit = 0
			ss.act:Flames()
		end
		Sound.Play("CandlePuff")
	end
	local V = Vector3.new
	Travel.Go({
		{ t = 2.2, to = V(24, 4.6, 0), push = 0.35, hold = 3, fn = out },
		{ t = 8, to = V(9.5, 5, 0), push = 0.35, shift = 4, hold = 0.4 } :: any, -- along every face
		{ t = 2.4, to = V(-2.4, 7.3, -5), push = 0.66, shift = 0, hold = 1.6, fn = function()
			Mood.Lamp(true) -- once, for the first time
			Sound.Play("Foghorn", { volume = 0.35 })
			after(0.5, function()
				Mood.Lamp(false)
			end)
		end },
		{ t = 0.1, to = V(-2.4, 7.3, -5), push = 0.66, shift = 0, hold = 1.6, fn = function()
			Sound.Play("ClockWind")
		end },
		{ t = 2.2, to = V(3.1, 8.9, -4.8), push = 0.9, shift = 0, hold = 0.9, dark = 1, fn = function()
			if not (levelsApi and levelsApi.LoadLevel and levelsApi.LoadLevel(1)) then
				ss:LoadLevel(1)
			end
			Show.state.days = (Show.state.days or 1) + 1
			card:Show(Content.Cast.Mortimer.Name, Content.Lore.Tomorrow, 4)
			talker:Say(Content.Lore.Tomorrow, "Happy", true)
		end },
		{ t = 2, to = V(3.1, 8.9, -4.8), push = 0, shift = 0 },
	}, true)
end

-- the "who sits in the chair" row (only characters whose model is in the game)
local function castRow(): any?
	if type(levelsApi.SetCharacter) ~= "function" then
		return nil
	end
	local Cast = require(Shared:WaitForChild("Cast")) :: any
	local list = {}
	for _, c in Cast.List do
		if Cast.Ready(c.id) then
			table.insert(list, c.id)
		end
	end
	return { list = list, can = levelsApi.CanUse, set = levelsApi.SetCharacter }
end

function Show.Start(a: any)
	app = a
	if type(a.seed) == "number" then
		rng = Random.new(a.seed)
	end
	local s = a.session
	Sound.Init(AudioIds)
	talker = Talk.new(Sound, body, rng)
	local all = table.clone(Content.Lines)
	all.Fling = Content.Lines.Fling or Content.Lines.NearMiss
	picker = Lines.new(all, rng)
	-- our own ScreenGui: below Roblox's top bar and inside the safe area (HudLayout measures this)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CakeShow"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 2
	gui.Parent = if player then player:WaitForChild("PlayerGui") else nil
	local f = Instance.new("Frame")
	f.Name = "Flash"
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Active = false
	f.Visible = false
	f.ZIndex = 0
	f.Parent = gui
	flash = f
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	strip = Subtitles.new(gui, HudSlots.slots, touch)
	hud = Hud.new(gui, HudSlots.slots, {
		onReset = function()
			a.reset()
		end,
		onAgain = function()
			local n = Show.nextLevel()
			if not (n and levelsApi.LoadLevel(n)) then
				a.reset()
			end
		end,
		onSound = function(muted: boolean)
			Sound.SetMuted(muted)
		end,
	})
	-- the level picker hangs from the luggage tag (App.LoadLevel / App.progress / App.onProgress)
	levelsApi = a.App
	if not levelsApi and RunService:IsClient() then
		local mod = script.Parent:FindFirstChild("App")
		local ok, res = pcall(require, mod :: ModuleScript)
		levelsApi = if ok then res else nil
	end
	local okL, Levels = pcall(function()
		return require(Shared:WaitForChild("Sim"):WaitForChild("Levels")) :: any
	end)
	if okL and Levels and Levels.Count then
		levelCount = Levels.Count
	end
	if levelsApi and type(levelsApi.LoadLevel) == "function" then
		local lvTag = hud.levelButton.Parent :: GuiObject
		local pk = Picker.new(lvTag, levelCount, function(n: number): boolean
			return levelsApi.LoadLevel(n)
		end, castRow())
		picker2 = pk
		pk:SetProgress(levelsApi.progress)
		local prevP = levelsApi.onProgress
		levelsApi.onProgress = function(p: any)
			if prevP then
				prevP(p)
			end
			pk:SetProgress(p)
		end
		if type(levelsApi.SetCharacter) == "function" then
			levelsApi.onCharacter = setSpeaker
			if s and s.bodyName ~= "Mortimer" and (Content.Cast :: any)[s.bodyName] then
				setSpeaker(s.bodyName)
			end
		end
		hud.levelButton.Activated:Connect(function()
			pk:Toggle()
		end)
	end
	card = StoryCard.new(gui)
	local startLevel = if s and type(s.level) == "number" then s.level else 1
	Show.state.level = startLevel
	hud:SetLevel(startLevel)
	if picker2 then
		picker2:SetCurrent(startLevel)
	end
	storyIntro(startLevel)
	howTo(startLevel)
	-- the prototype's own line and Reset button give way to these
	local proto = a.gui
	if proto then
		for _, n in { "Line", "Reset" } do
			local o = proto:FindFirstChild(n)
			if o and o:IsA("GuiObject") then
				o.Visible = false
			end
		end
	end
	local g = Instance.new("Highlight")
	g.Name = "ShowGlint"
	g.DepthMode = Enum.HighlightDepthMode.Occluded
	g.FillColor = Color3.fromRGB(255, 226, 150)
	g.OutlineColor = Color3.fromRGB(255, 240, 200)
	g.Enabled = false
	g.Parent = workspace
	glint = g
	if RunService:IsStudio() then
		UserInputService.InputBegan:Connect(function(io: InputObject, gp: boolean)
			if io.KeyCode == Enum.KeyCode.L and not gp then
				Ending.played = false
				secret()
			end
		end)
	end
	UserInputService.InputBegan:Connect(function()
		lastInput = now
		sighed = false
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch
			or io.UserInputType == Enum.UserInputType.Gamepad1 then
			lastInput = now
			sighed = false
		end
	end)
	-- chain after App's own event handler
	if s then
		local prev = s.onEvent
		s.onEvent = function(kind: string, data: any)
			prev(kind, data)
			Show.event(kind, data)
		end
		newTry()
	end
	-- the room and the music, quietly underneath
	for _, n in { "Fire", "Clock", "Sea" } do
		local l = Sound.Loop(n)
		if l then
			l.Volume = (AudioIds.Volume and AudioIds.Volume[n]) or 0.4
		end
	end
	drag = Sound.Loop("TableDrag")
	for name in Deeds.Loops(nil) do
		local l = Sound.Loop(name)
		if l then
			l.Volume = 0
			loops[name] = l
		end
	end
	Sound.PlayMusic()
	local nextGull = rng:NextNumber(25, 45)
	after(nextGull, function()
		local function gull()
			Sound.Play("Gull")
			after(rng:NextNumber(25, 45), gull)
		end
		gull()
	end)
	after(2.5, function()
		speak(Content.Moments.FirstTry, "Grumpy")
	end)
end

function Show.step(dt: number)
	if not app then
		return
	end
	now += dt
	Weather.Step(session(), dt)
	local i = 1
	while i <= #schedule do
		local e = schedule[i]
		if now >= e.at then
			table.remove(schedule, i)
			local ok, err = pcall(e.fn)
			if not ok then
				warn("Show:", err)
			end
		else
			i += 1
		end
	end
	if isBusy() then
		return
	end
	local ok, err = pcall(function()
		watch(dt)
		stepIdle()
		stepHints()
	end)
	if not ok then
		warn("Show:", err)
	end
	talker:Step(dt)
	stepFace()
	Show.state.win = hud.winOpen
	stepWobbles(dt)
	Sound.SetMusicLevel(if now < winDuckUntil then 0.2 elseif talker:Busy() then 0.25 else 0.35)
	if flash then
		flash.BackgroundTransparency = math.min(1, flash.BackgroundTransparency + dt * 3)
		flash.Visible = flash.BackgroundTransparency < 1
	end
end

return Show
