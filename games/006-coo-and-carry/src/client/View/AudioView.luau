--!strict
--[[
	View/AudioView: every sound on this client (design/audio.md wiring table; ids, mix and ducking from
	Shared/AudioIds). lib/Sfx gets Sfx.Init(AudioIds) for anything that calls it, but playback here is our own,
	because loops, buses, ducking, mutes and TimePosition carry-over need Sound objects we keep:
	  buses     one SoundGroup per AudioIds.Mix bus (Music, Ambience, Air, Sfx, Key, Voice, UI) under SoundService;
	            the two mutes zero Music, or every other bus
	  one-shots AudioView.play(name, opts): AudioIds.Mix volume and random pitch range, 2D or 3D (opts.parent),
	            destroyed on Ended (or after 8 s); repeats are capped per name (flaps, coins, sell ticks, clicks)
	            and at most 4 copies of one name play at once
	  music     BigOrder (an order runs; speed 1.06 in its last 30 s) > Town_<T> (inside T's Safe Roof, low sky) >
	            HighSky / LowSky. LowSky, HighSky and the towns share one 48 s grid: a switch copies TimePosition
	            so the tune carries on; 1.5 s crossfades. A track still in moderation (never loads) falls back to
	            LowSky, an ambience to AmbCountry, so nothing goes quiet by surprise
	  loops     Wind (volume and pitch by airspeed), Ribbon (in a tailwind ribbon) + RibbonEnter, ambience by place
	            (AmbHigh, AmbTown (+AmbSea in Gullhaven), AmbSea, AmbCountry; 2 s fades): each looped Sound is
	            created once and kept
	  ducking   AudioIds.Duck: a voice puts music at x0.55, HawkScreech / Ting music + ambience at x0.5 for 1 s,
	            StoryFinale x0.15 for 5.5 s, Fanfare x0.3 for 2.4 s
	  flight    flaps while FLAP is held (FlapLight, FlapHeavy above fill 0.4, lower pitch as fill grows), Dash on
	            Pilot.dashed (others' dashes 3D at 0.4), Puffed, Coo on a perch
	  events    sploosh, bought, sold (SellSteps climb the F major scale), soldDone, flash, upgraded, refusals (Deny),
	            finale, tubeIn, cardOpen, intro
	AudioView.Start()
	AudioView.play(name, opts?): Sound?    opts { parent: BasePart? | at: Vector3? (3D), pitch, volume (x Mix), rollMax }   our older names map
	                                       through AudioView.MAP (Caught -> Catch, Crash -> Shatter ...)
	AudioView.voice(recipientId, part?, mine) / AudioView.react(key, part?, mine)   a recipient's gibberish / stinger
	AudioView.setMute(bus: "music" | "sfx", on) / AudioView.muted(bus): boolean   (kept for the session)
	PURE (tests): AudioView.want(s): string   s = { order, town, high, bad: { [name]: true } }   music track
	              AudioView.amb(s): { [string]: number }   ambience targets      AudioView.sellPitch(i): number
	              AudioView.wind(speed, maxH): (volume, pitch)   AudioView.duckMul(list, now): (music, ambience)
	AudioView.NAMES   AudioView.ready(): boolean (AudioIds loaded)   AudioView.stingerAt(react, sc): number
	AudioView.loops(): { [string]: Sound }   every looped Sound made so far (tests: made once)
	AudioView.track(): string                the music the rules want now
]]
local SoundService = game:GetService("SoundService")

local Ctx = require(script.Parent.Parent.UI.Ctx)
local Mood = require(script.Parent.Mood)

local Players = Ctx.Players
local RunService = Ctx.RunService

local AudioView = {}

-- our older names -> AudioIds names ("" = no sound for it)
AudioView.MAP = {
	Caught = "Catch",
	Crash = "Shatter",
	Snatch = "Yoink",
	Home = "HomeWhoosh",
	DiveWind = "",
	Swoop = "Dash",
	Crumb = "TubeClick", -- a crumb pick-up (View/SkyView): pitch rises with the streak
}

-- every AudioIds name this client plays directly (voices, stingers and town tracks come through AudioIds' own
-- Voices / Reactions / TownMusic tables); test 120 checks each has an id and that every id is wired
AudioView.NAMES = {
	"FlapLight", "FlapHeavy", "Dash", "RibbonEnter", "Coo", "Puffed", "HomeWhoosh", "Splash", "SellCrate", "SellStamp",
	"CrateStack", "Coins", "TubeClick", "Paper", "Shutters", "Delivered", "HawkScreech", "HawkDive", "Dodge", "Bonk",
	"CrateTumble", "Catch", "Shatter", "Ting", "Dizzy", "Yoink", "FlashBell", "Bell", "Fanfare", "OrderTick",
	"OrderFizzle", "StoryFinale", "Upgrade", "Click", "Deny",
	"Wind", "Ribbon", "AmbCountry", "AmbHigh", "AmbTown", "AmbSea", "LowSky", "HighSky", "BigOrder",
}

local FAMILY = { LowSky = true, HighSky = true } -- the shared 48 s grid (+ every Town_<T>)
local GAP: { [string]: number } = { FlapLight = 0.12, FlapHeavy = 0.15, Coins = 0.12, SellCrate = 0.06, Click = 0.06, OrderTick = 0.45, CrateTumble = 0.08, Dash = 0.1 }
local MAX_COPIES = 4
local FADE_MUSIC, FADE_AMB = 1.5, 2

local ids: any = nil
local groups: { [string]: SoundGroup } = {}
local mutes = { music = false, sfx = false }
local last: { [string]: number } = {}
local copies: { [string]: number } = {}
local ducks: { { music: number, ambience: number, untilAt: number } } = {}
local loopSounds: { [string]: Sound } = {}
local loopVol: { [string]: number } = {}
local loopWant: { [string]: number } = {}
local bad: { [string]: boolean } = {}
local musicCur = ""

function AudioView.ready(): boolean
	return ids ~= nil
end

---------------------------------------------------------------- pure rules
function AudioView.want(s: { [string]: any }): string
	local b = s.bad or {}
	if s.order and not b.BigOrder then
		return "BigOrder"
	end
	if type(s.town) == "string" and s.town ~= "" and not s.high then
		local name = "Town_" .. s.town
		if not b[name] then
			return name
		end
	end
	if s.high and not b.HighSky then
		return "HighSky"
	end
	return "LowSky"
end

function AudioView.amb(s: { [string]: any }): { [string]: number }
	local b = s.bad or {}
	local out: { [string]: number } = {}
	local function vol(n: string): number
		local m = ids and ids.Mix and ids.Mix[n]
		return (m and m.volume) or 0.5
	end
	if s.high then
		out.AmbHigh = vol("AmbHigh")
	elseif type(s.town) == "string" and s.town ~= "" then
		if b.AmbTown then
			out.AmbCountry = vol("AmbCountry")
		else
			out.AmbTown = vol("AmbTown")
		end
		if s.town == "Gullhaven" then
			out.AmbSea = vol("AmbSea") * 0.7
		end
	elseif s.sea then
		out.AmbSea = vol("AmbSea")
	else
		out.AmbCountry = vol("AmbCountry")
	end
	return out
end

-- when the reaction stinger plays (seconds from the delivery start, MailMath.script times): with the pose, except
-- Deadpan, whose single tick sits inside its one-second pause (the silence is the joke)
function AudioView.stingerAt(react: string, sc: { [string]: number }): number
	if react == "Deadpan" then
		return sc.readEnd + (sc.react - sc.readEnd) * 0.45
	end
	if react == "Sniff" then
		return sc.readEnd + 0.35 -- the sniff itself, inside the pause; the side-eye lands in silence
	end
	return sc.react
end

function AudioView.sellPitch(i: number): number
	local steps = (ids and ids.SellSteps) or { 1, 1.122, 1.26, 1.335, 1.498, 1.682, 1.888, 2 }
	return steps[math.clamp(math.floor(i), 1, #steps)]
end

function AudioView.wind(speed: number, maxH: number): (number, number)
	local k = math.clamp(speed / math.max(1, maxH * 2.5), 0, 1)
	return 0.6 * k, 0.8 + 0.55 * k
end

function AudioView.duckMul(list: { any }, now: number): (number, number)
	local m, a = 1, 1
	for _, d in list do
		if d.untilAt > now then
			m = math.min(m, d.music or 1)
			a = math.min(a, d.ambience or 1)
		end
	end
	return m, a
end

---------------------------------------------------------------- buses
local function bus(name: string): SoundGroup
	local g = groups[name]
	if g and g.Parent then
		return g
	end
	local n = Instance.new("SoundGroup")
	n.Name = "Coo" .. name
	n.Volume = 1
	n.Parent = SoundService
	groups[name] = n
	return n
end

function AudioView.setMute(which: string, on: boolean)
	if which == "music" or which == "sfx" then
		mutes[which] = on
	end
end

function AudioView.muted(which: string): boolean
	return mutes[which] == true
end

local function applyBuses()
	local now = os.clock()
	for i = #ducks, 1, -1 do
		if ducks[i].untilAt <= now then
			table.remove(ducks, i)
		end
	end
	local m, a = AudioView.duckMul(ducks, now)
	for _, name in { "Music", "Ambience", "Air", "Sfx", "Key", "Voice", "UI" } do
		local g = bus(name)
		local mute = if name == "Music" then mutes.music else mutes.sfx
		local mul = if name == "Music" then m elseif name == "Ambience" then a else 1
		local want = if mute then 0 else mul
		g.Volume += (want - g.Volume) * 0.15
	end
end

local function duck(d: any, seconds: number?)
	if type(d) == "table" then
		table.insert(ducks, { music = d.music or 1, ambience = d.ambience or 1, untilAt = os.clock() + (seconds or d.seconds or 1) })
	end
end

---------------------------------------------------------------- one-shots
local function idOf(n: string): number
	if not ids then
		return 0
	end
	local v = (ids.Sfx and ids.Sfx[n]) or (ids.Music and ids.Music[n]) or (ids.Loops and ids.Loops[n])
	return if type(v) == "number" then v else 0
end

local function mixOf(n: string): any
	return (ids and ids.Mix and ids.Mix[n]) or { volume = 0.6, pitch = { 1, 1 }, bus = "Sfx" }
end

function AudioView.play(name: string, opts: { [string]: any }?): Sound?
	local o = opts or {}
	local n = AudioView.MAP[name] or name
	if n == "" then
		return nil
	end
	local id = idOf(n)
	if id <= 0 then
		return nil
	end
	local t = os.clock()
	if t - (last[n] or -1e9) < (GAP[n] or 0.04) or (copies[n] or 0) >= MAX_COPIES then
		return nil -- no spam: one flap / coin / tick per gap, <= 4 copies of a name at once
	end
	last[n] = t
	local mix = mixOf(n)
	local pr = mix.pitch or { 1, 1 }
	local s = Instance.new("Sound")
	s.Name = "Coo_" .. n
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Volume = (mix.volume or 0.6) * (o.volume or 1)
	s.PlaybackSpeed = o.pitch or (pr[1] + (pr[2] - pr[1]) * math.random())
	s.SoundGroup = bus(mix.bus or "Sfx")
	local parent = o.parent
	if typeof(o.at) == "Vector3" then
		-- a point in the world (the thing that made it may be gone already): a small anchor that cleans itself up
		local a = Instance.new("Part")
		a.Name = "CooSoundAt"
		a.Anchored = true
		a.CanCollide = false
		a.CanQuery = false
		a.CanTouch = false
		a.Transparency = 1
		a.Size = Vector3.one * 0.2
		a.CFrame = CFrame.new(o.at)
		a.Parent = workspace
		task.delay(8.5, function()
			a:Destroy()
		end)
		parent = a
	end
	if typeof(parent) == "Instance" and (parent :: Instance):IsA("BasePart") then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = o.rollMax or 120
		s.Parent = parent
	else
		s.Parent = SoundService
	end
	copies[n] = (copies[n] or 0) + 1
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		copies[n] = math.max(0, (copies[n] or 1) - 1)
		if s.Parent then
			s:Destroy()
		end
	end
	s.Ended:Connect(finish)
	task.delay(8, finish)
	s:Play()
	-- ducking (design/audio.md "Mix notes")
	local D = ids and ids.Duck
	if D then
		if mix.bus == "Voice" and string.sub(n, 1, 6) == "Voice_" then
			duck(D.Voice)
		elseif n == "HawkScreech" or n == "Ting" then
			duck(D.Key)
		elseif n == "StoryFinale" then
			duck(D.StoryFinale)
		elseif n == "Fanfare" then
			duck(D.Fanfare)
		end
	end
	return s
end

-- a recipient's gibberish (one clip per bubble page): AudioIds.Voices[id] at its pitch x 0.97..1.03
function AudioView.voice(to: string, part: Instance?, mine: boolean): Sound?
	local v = ids and ids.Voices and ids.Voices[to]
	if not v then
		return nil
	end
	return AudioView.play(v.sfx, { parent = if mine then nil else part, rollMax = 150, pitch = (v.pitch or 1) * (0.97 + 0.06 * math.random()) })
end

-- the reaction stinger on the punchline (Theme.Reactions key)
function AudioView.react(key: string, part: Instance?, mine: boolean): Sound?
	local n = ids and ids.Reactions and ids.Reactions[key]
	if type(n) ~= "string" then
		return nil
	end
	return AudioView.play(n, { parent = if mine then nil else part, rollMax = 150 })
end

---------------------------------------------------------------- loops (made once, kept)
local function loop(n: string): Sound?
	local s = loopSounds[n]
	if s and s.Parent then
		return s
	end
	local id = idOf(n)
	if id <= 0 then
		return nil
	end
	local mix = mixOf(n)
	local nw = Instance.new("Sound")
	nw.Name = "CooLoop_" .. n
	nw.SoundId = "rbxassetid://" .. tostring(id)
	nw.Looped = true
	nw.Volume = 0
	nw.SoundGroup = bus(mix.bus or "Music")
	nw.Parent = SoundService
	loopSounds[n] = nw
	loopVol[n] = 0
	nw:Play()
	-- still in moderation (it never loads): mark it bad, so the rules fall back to a track that plays
	task.delay(6, function()
		if nw.Parent and not nw.IsLoaded and nw.TimeLength <= 0 then
			bad[n] = true
		end
	end)
	return nw
end

function AudioView.loops(): { [string]: Sound }
	return loopSounds
end

local function stepLoops(dt: number)
	for n, want in loopWant do
		if want > 0 then
			loop(n)
		end
	end
	for n, s in loopSounds do
		local want = loopWant[n] or 0
		local fade = if ids and ids.Music and ids.Music[n] then FADE_MUSIC elseif n == "Ribbon" then 0.3 elseif n == "Wind" then 0.25 else FADE_AMB
		local cur = loopVol[n] or 0
		local stepV = dt / fade * math.max(want, mixOf(n).volume or 0.5)
		cur = if cur < want then math.min(want, cur + stepV) else math.max(want, cur - stepV)
		loopVol[n] = cur
		s.Volume = cur
	end
end

---------------------------------------------------------------- music + ambience state
local function myRoot(): BasePart?
	local r = Ctx.ctl("Pilot", "root")
	if typeof(r) == "Instance" and r:IsA("BasePart") then
		return r
	end
	local lp = Players.LocalPlayer
	local ch = lp and lp.Character
	local h = ch and ch:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

local function place(): (string?, boolean)
	local root = myRoot()
	local L = Ctx.layout()
	if not (root and L) then
		return nil, false
	end
	local p = root.Position
	local town: string? = nil
	if Ctx.str("Zone") == "safe" and type(L.townAt) == "function" then
		local ok, t = pcall(L.townAt, p)
		town = if ok and type(t) == "string" then t else nil
	end
	local sea = false
	if type(L.isSeaXZ) == "function" then
		local ok, v = pcall(L.isSeaXZ, p.X, p.Z)
		sea = ok and v == true
	end
	return town, sea
end

local function orderState(): (boolean, number)
	local town = Ctx.wattr("OrderTown")
	local untilAt = Ctx.wattr("OrderUntil")
	if type(town) == "string" and town ~= "" and type(untilAt) == "number" then
		local left = untilAt - Ctx.now()
		return left > 0, left
	end
	return false, 0
end

function AudioView.track(): string
	local order = orderState()
	local town = place()
	return AudioView.want({ order = order, town = town, high = Mood.high(), bad = bad })
end

local function stepMusic()
	local want = AudioView.track()
	if want ~= musicCur then
		local old = loopSounds[musicCur]
		local nw = loop(want)
		if nw then
			local fam = FAMILY[want] or string.sub(want, 1, 5) == "Town_"
			local famOld = FAMILY[musicCur] or string.sub(musicCur, 1, 5) == "Town_"
			if fam and famOld and old and old.TimePosition > 0 then
				-- one 48 s grid: the tune carries on where it was
				local len = if nw.TimeLength > 0 then nw.TimeLength else 48
				nw.TimePosition = old.TimePosition % len
			elseif not fam then
				nw.TimePosition = 0
			end
			if not nw.IsPlaying then
				nw:Play()
			end
		end
		if musicCur ~= "" then
			loopWant[musicCur] = 0
		end
		musicCur = want
	end
	loopWant[musicCur] = mixOf(musicCur).volume or 0.3
	local s = loopSounds.BigOrder
	if s then
		local on, left = orderState()
		s.PlaybackSpeed = if on and left <= 30 then 1.06 else 1
	end
	-- ambience
	local town, sea = place()
	local want2 = AudioView.amb({ high = Mood.high(), town = town, sea = sea, bad = bad })
	for _, n in { "AmbCountry", "AmbHigh", "AmbTown", "AmbSea" } do
		loopWant[n] = want2[n] or 0
	end
end

---------------------------------------------------------------- flight
local flapAcc = 0
local wasPuffed, wasRibbon, wasPerch = false, false, ""
local function stepFlight(dt: number)
	local root = myRoot()
	local perch = Ctx.str("PerchAt")
	if perch ~= "" and perch ~= wasPerch then
		AudioView.play("Coo")
	end
	wasPerch = perch
	local maxH = (Ctx.Config.Flight and Ctx.Config.Flight.MaxH) or 60
	local speed = tonumber(Ctx.ctl("Pilot", "speed")) or (if root then root.AssemblyLinearVelocity.Magnitude else 0)
	local vol, pitch = AudioView.wind(speed, maxH)
	loopWant.Wind = if root and perch == "" then vol else 0
	local w = loopSounds.Wind
	if w then
		w.PlaybackSpeed = pitch
	end
	local inRibbon = Ctx.ctl("Pilot", "inRibbon") == true
	if inRibbon and not wasRibbon then
		AudioView.play("RibbonEnter")
	end
	wasRibbon = inRibbon
	loopWant.Ribbon = if inRibbon then (mixOf("Ribbon").volume or 0.5) else 0
	local st = Ctx.ctl("Pilot", "stamina")
	local puffed = type(st) == "table" and st.puffed == true
	if puffed and not wasPuffed then
		AudioView.play("Puffed")
	end
	wasPuffed = puffed
	-- flaps while FLAP is held (and climbing is possible)
	local held = Ctx.ctl("Input", "flapHeld") == true and not puffed and perch == ""
	local fill = math.clamp(Ctx.num("Fill", 0), 0, 1)
	if held then
		flapAcc += dt
		local every = 0.25 / (1 + 0.2 * fill / 0.25)
		if flapAcc >= every then
			flapAcc = 0
			if fill > 0.4 then
				AudioView.play("FlapHeavy", { pitch = 1 - 0.15 * (fill - 0.4) / 0.6 })
			else
				AudioView.play("FlapLight")
			end
		end
	else
		flapAcc = 1
	end
end

---------------------------------------------------------------- start
local started = false
function AudioView.Start()
	if started then
		return
	end
	started = true
	local sold = 0
	Ctx.on("sploosh", function()
		AudioView.play("Splash")
	end)
	Ctx.on("bought", function()
		AudioView.play("CrateStack")
	end)
	Ctx.on("sold", function()
		sold += 1
		AudioView.play("SellCrate", { pitch = AudioView.sellPitch(sold) })
	end)
	Ctx.on("soldDone", function()
		sold = 0
		AudioView.play("SellStamp")
	end)
	Ctx.on("flash", function()
		AudioView.play("FlashBell")
	end)
	Ctx.on("upgraded", function()
		AudioView.play("Upgrade")
	end)
	for _, k in { "buyFail", "full", "missed" } do
		Ctx.on(k, function()
			AudioView.play("Deny")
		end)
	end
	Ctx.on("finale", function()
		AudioView.play("StoryFinale")
	end)
	Ctx.on("tubeIn", function()
		AudioView.play("TubeClick")
	end)
	Ctx.on("cardOpen", function()
		AudioView.play("Paper")
	end)
	Ctx.on("intro", function()
		AudioView.play("Coo")
	end)
	-- dashes: yours at once (Pilot.dashed), others' 3D at 0.4
	task.spawn(function()
		for _ = 1, 30 do
			local Pilot = Ctx.control("Pilot")
			local ev = Pilot and Pilot.dashed
			if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
				ev.Event:Connect(function()
					AudioView.play("Dash")
				end)
				return
			end
			task.wait(2)
		end
	end)
	local function watch(p: any)
		if p == Players.LocalPlayer then
			return
		end
		p:GetAttributeChangedSignal("DashAt"):Connect(function()
			local ch = p.Character
			local r = ch and ch:FindFirstChild("HumanoidRootPart")
			if r then
				AudioView.play("Dash", { parent = r, volume = 0.4 / 0.6 })
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	-- the ids: Shared/AudioIds (silent until it exists)
	task.spawn(function()
		local mod = Ctx.Shared:FindFirstChild("AudioIds") or Ctx.Shared:WaitForChild("AudioIds", 60)
		if not (mod and mod:IsA("ModuleScript")) then
			return
		end
		local ok, t = pcall(require, mod)
		if not (ok and type(t) == "table") then
			return
		end
		ids = t
		pcall(function()
			local Sfx = require(Ctx.Lib:WaitForChild("Sfx", 2) :: any) :: any
			Sfx.Init(t)
		end)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(function()
			if not ids then
				return
			end
			acc += dt
			if acc >= 0.25 then
				acc = 0
				stepMusic()
			end
			stepFlight(dt)
			stepLoops(dt)
			applyBuses()
		end)
		if not ok then
			Ctx.warnOnce("AudioView", err)
		end
	end)
end

return AudioView
