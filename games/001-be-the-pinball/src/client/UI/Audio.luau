--!strict
--[[
	UI.Audio: the ONLY module that plays sound (contract 2.1, 4.5; design/audio.md).

	Audio.Start()                 -- Sfx.Init(AudioIds), Calm music, every Bus event -> sound
	Audio.Ui(cue, value?)         -- UI-originated cues: "Tap", "CountTick" (value 0..1), "CountLine", "Bonus",
	                                 "Equip", "SquadEquip", "Buy", "IndexNew", "ShopUnlocked", "IndexSkin"
	Audio.SetHub(inHub)           -- the hub music dip (0.2) and back

	Rules from audio.md: per-sound overlap caps (Ding 3, Flip 2, Reveal 2, Rumble 2), a 50 ms minimum gap per name
	(Flip 60 ms; the ratchet and the count-up are exempt), at most 16 voices (new sounds are dropped, never old ones),
	Sfx.Has fallbacks, the RexRumble trigger rule, ducking, and the game-1 filter (Calm music only; no Rex rows except
	the Rex Echo). Silent-safe: an id of 0 plays nothing and nothing here waits on a sound.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local Sfx = require(Lib:WaitForChild("Sfx"))
local AudioIds = require(Shared:WaitForChild("AudioIds"))

local Ctx = require(script.Parent.Ctx)

local Audio = {}

-- Lengths in seconds at pitch 1 (audio.md asset table); used for the overlap caps.
local LENGTH: { [string]: number } = {
	Reveal = 0.9,
	Anticipate = 0.35,
	Ding = 0.4,
	Flip = 0.2,
	Catch = 0.7,
	Drain = 1.1,
	Roar = 1.4,
	Potion = 1.0,
	Sting = 1.6,
	Rumble = 1.6,
	Whoosh = 0.9,
	Chime = 0.6,
	Podium = 5.5,
	GameOver = 2.0,
	SurgeRiser = 2.0,
	NewBest = 2.2,
	EggCrack = 0.35,
	Lantern = 1.2,
}
local CAP: { [string]: number } = { Ding = 3, Flip = 2, Reveal = 2, Rumble = 2 }
local GAP: { [string]: number } = { Flip = 0.06 }
local DEFAULT_GAP = 0.05
local MAX_VOICES = 16

type Voice = { name: string, endAt: number }
local voices: { Voice } = {}
local lastAt: { [string]: number } = {}

local function has(name: string): boolean
	return Sfx.Has(name)
end

local function hasMusic(name: string): boolean
	local m = (AudioIds :: any).Music
	local id = m and m[name]
	return type(id) == "number" and id > 0
end

local function prune(now: number)
	local i = 1
	while i <= #voices do
		if voices[i].endAt <= now then
			table.remove(voices, i)
		else
			i += 1
		end
	end
end

type PlayOpts = { parent: Instance?, exempt: boolean? }

-- Plays one sound if the caps allow it. exempt = skip the minimum gap (scheduled layers, the ratchet, the count-up).
local function play(name: string, pitch: number, volume: number, opts: PlayOpts?): boolean
	if not has(name) then
		return false
	end
	local now = os.clock()
	prune(now)
	if #voices >= MAX_VOICES then
		return false
	end
	local cap = CAP[name]
	if cap then
		local n = 0
		for _, v in voices do
			if v.name == name then
				n += 1
			end
		end
		if n >= cap then
			return false
		end
	end
	local o = opts or {}
	if not o.exempt then
		local gap = GAP[name] or DEFAULT_GAP
		local last = lastAt[name]
		if last and now - last < gap then
			return false
		end
	end
	lastAt[name] = now
	local p = math.max(0.05, pitch)
	table.insert(voices, { name = name, endAt = now + (LENGTH[name] or 1) / p })
	Sfx.Play(name, { pitch = p, volume = volume, parent = o.parent })
	return true
end

-- A delayed layer of the same cue (exempt from the gap; still capped).
local function later(dt: number, name: string, pitch: number, volume: number, parent: Instance?)
	task.delay(dt, function()
		play(name, pitch, volume, { exempt = true, parent = parent })
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- 3D emitters: a small pool of invisible anchored parts under workspace.ClientFX (contract 14)
---------------------------------------------------------------------------------------------------------------------
local emitters: { BasePart } = {}
local emitterIndex = 0
local function emitterAt(world: Vector3?): BasePart?
	if not world then
		return nil
	end
	local fx = Workspace:FindFirstChild("ClientFX")
	if not fx then
		return nil
	end
	if #emitters < 8 then
		local folder = fx:FindFirstChild("UiSound")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "UiSound"
			folder.Parent = fx
		end
		local p = Instance.new("Part")
		p.Name = "Emitter"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.Parent = folder
		table.insert(emitters, p)
	end
	emitterIndex = emitterIndex % #emitters + 1
	local part = emitters[emitterIndex]
	part.Position = world
	return part
end

local function atTable(x: any, y: any, h: number?): BasePart?
	if type(x) ~= "number" or type(y) ~= "number" then
		return nil
	end
	return emitterAt(Ctx.toWorld(x, y, h or 4))
end

local function onOrb(userId: any): BasePart?
	if type(userId) ~= "number" then
		return nil
	end
	return Ctx.orbPart(userId)
end

---------------------------------------------------------------------------------------------------------------------
-- Music (audio.md "How the music follows the game")
---------------------------------------------------------------------------------------------------------------------
local track = "Calm" -- the track we asked for ("Calm" or "Rampage")
local inHub = false
local overDuck = false
local duckToken = 0

local function baseVolume(): number
	if inHub then
		return 0.2
	end
	local v = if track == "Rampage" and hasMusic("Rampage") then 0.38 else 0.3
	if overDuck then
		v *= 0.5
	end
	return v
end

local function applyBase(fade: number)
	Sfx.SetMusic({ volume = baseVolume(), fade = fade })
end

local function startCalm()
	track = "Calm"
	Sfx.PlayMusic("Calm", { volume = baseVolume(), fade = 1.5 })
	Sfx.SetMusic({ speed = 1.0, fade = 0 })
end

local function duck()
	if not Sfx.GetMusic() then
		return
	end
	duckToken += 1
	local token = duckToken
	Sfx.SetMusic({ volume = 0.4 * baseVolume(), fade = 0.1 })
	task.delay(1.5, function()
		if token == duckToken then
			applyBase(0.5)
		end
	end)
end

function Audio.SetHub(hub: boolean)
	if hub == inHub then
		return
	end
	inHub = hub
	overDuck = false
	applyBase(0.5)
end

---------------------------------------------------------------------------------------------------------------------
-- UI cues
---------------------------------------------------------------------------------------------------------------------
local lastCountTick = 0
function Audio.Ui(cue: string, value: number?)
	if cue == "Tap" then
		play("Flip", 1.8, 0.3)
	elseif cue == "CountTick" then
		local now = os.clock()
		if now - lastCountTick < 0.05 then
			return
		end
		lastCountTick = now
		play("Ding", 2.0 + math.clamp(value or 0, 0, 1), 0.15, { exempt = true })
	elseif cue == "CountLine" then
		play("Flip", 1.2, 0.3, { exempt = true })
	elseif cue == "Bonus" then
		play("Catch", 1.0, 0.6)
	elseif cue == "Equip" then
		play("Flip", 1.5, 0.35)
		play("Ding", 2.0, 0.25)
	elseif cue == "SquadEquip" then
		play("Catch", 2.0, 0.3)
	elseif cue == "Buy" then
		play("Catch", 0.841, 0.7)
		later(0.1, "Ding", 2.0, 0.4)
	elseif cue == "IndexNew" then
		play("Catch", 1.335, 0.6)
		later(0.1, "Ding", 2.0, 0.35)
	elseif cue == "ShopUnlocked" then
		play("Catch", 1.122, 0.7)
		later(0.1, "Ding", 2.52, 0.35)
	elseif cue == "IndexSkin" then
		play("Sting", 1.26, 0.6)
	elseif cue == "Tick" then
		-- the round's last 10 s, once a second
		play("Ding", 2.0, 0.35, { exempt = true })
	elseif cue == "Error" then
		play("Drain", 2.0, 0.3)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The charge ratchet (ChargeStart, then every 0.1 s while charging; audio.md)
---------------------------------------------------------------------------------------------------------------------
local chargeToken = 0
local chargeTime = 1.0
local function stopCharge()
	chargeToken += 1
end
local function startCharge()
	chargeToken += 1
	local token = chargeToken
	local t0 = os.clock()
	task.spawn(function()
		while token == chargeToken do
			-- a release below MinCharge fires no event: stop as soon as the sim says it isn't charging
			local pl = Ctx.plunger()
			if os.clock() - t0 > 0.05 and not pl.charging then
				return
			end
			local charge = if pl.charging
				then math.clamp(pl.charge, 0, 1)
				else math.clamp((os.clock() - t0) / math.max(0.2, chargeTime), 0, 1)
			play("Flip", 0.6 + 0.6 * charge, 0.3, { exempt = true })
			if charge >= 1 then
				return
			end
			task.wait(0.1)
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- The rumble trigger rule (audio.md)
---------------------------------------------------------------------------------------------------------------------
local rumbleActive = false
local rumbleLast = -math.huge
local rumbleLastC = 0
local function rumble(c: number)
	if c <= 0 then
		rumbleActive = false
		return
	end
	local now = os.clock()
	local real = has("Rumble")
	local period = if real then 1.0 else 2.0
	local trigger = (not rumbleActive)
		or (now - rumbleLast >= period)
		or (c - rumbleLastC >= 0.35 and now - rumbleLast >= 0.25)
	rumbleActive = true
	if not trigger then
		return
	end
	rumbleLast = now
	rumbleLastC = c
	if real then
		play("Rumble", 0.9 + 0.2 * c, 0.35 + 0.55 * c, { exempt = true })
	else
		play("Roar", 0.45, 0.1 + 0.35 * c, { exempt = true })
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Event table
---------------------------------------------------------------------------------------------------------------------
local REVEAL = {
	{ pitch = 0.841, volume = 0.45 },
	{ pitch = 0.944, volume = 0.5 },
	{ pitch = 1.0, volume = 0.6 },
	{ pitch = 1.122, volume = 0.7 },
	{ pitch = 1.26, volume = 0.8 },
	{ pitch = 1.498, volume = 0.9 },
	{ pitch = 0.667, volume = 1.0 },
}
local CATCH_PITCH = { 0.891, 0.944, 1.0, 1.06, 1.122, 1.26, 1.335 }
local BUMPER_PITCH = { L = 1.0, Nest = 1.189, R = 1.498 }
local LANE_CHIME = { 1.0, 1.122, 1.189, 1.335 }
local LANE_DING = { 2.0, 2.245, 2.378, 2.997 }
local MULT_PITCH = { [2] = 1.0, [3] = 1.122, [4] = 1.26, [5] = 1.335 }
local MEDAL_PITCH = { Bronze = 0.841, Silver = 1.0, Gold = 1.26 }
local MEDAL_IDS = { "Bronze", "Silver", "Gold" }

local function num(v: any, default: number): number
	return if type(v) == "number" and v == v then v else default
end

local function bonkSound(rampage: boolean)
	play("Ding", 0.5, 1.0)
	play("Roar", 1.4, 0.7)
	later(0.15, "Sting", 1.0, 1.0)
	if rampage then
		later(0.5, "Sting", 1.498, 0.7)
	end
	duck()
end

local function wire()
	local g1 = Ctx.isGame1

	-- Table and ball
	Ctx.on("IntroSwoop", function()
		play("Whoosh", 0.6, 0.6)
		later(1.8, "Reveal", 1.0, 0.5)
	end)
	Ctx.on("BallReady", function(p)
		chargeTime = num(p.chargeTime, 1.0)
	end)
	Ctx.on("ChargeStart", function()
		startCharge()
	end)
	Ctx.on("ChargeInWindow", function()
		play("Ding", 2.0, 0.4)
	end)
	Ctx.on("FlipRelease", function()
		stopCharge()
	end)
	Ctx.on("Launch", function()
		stopCharge()
		play("Flip", 0.7, 0.8, { exempt = true })
		play("Whoosh", 1.335, 0.5)
	end)
	Ctx.on("SkillShot", function()
		if has("Chime") then
			play("Chime", 1.498, 0.8)
		else
			play("Ding", 2.0, 0.5)
			later(0.06, "Ding", 2.378, 0.5)
			later(0.12, "Ding", 2.997, 0.5)
		end
		later(0.1, "Catch", 1.335, 0.6)
	end)
	Ctx.on("BumperHit", function(p)
		local base = BUMPER_PITCH[p.bumperId] or 1.0
		if p.giant then
			play("Ding", base * 0.749, 0.8)
			play("Flip", 0.6, 0.4)
		elseif p.tiny then
			play("Ding", base * 1.498, 0.4)
		else
			play("Ding", base, 0.55)
		end
	end)
	-- a rival-orb bump: a bonk scaled by impact speed, deeper and louder while GIANT
	Ctx.on("RivalBump", function(p)
		local k = math.clamp(num(p.speed, 0) / 150, 0.2, 1)
		if p.giant then
			play("Ding", 0.5, 0.5 + 0.4 * k)
			play("Flip", 0.6, 0.4)
		else
			play("Ding", 0.62, 0.3 + 0.35 * k)
		end
	end)
	Ctx.on("PostHit", function(p)
		local vol = if p.giant then 0.5 elseif p.tiny then 0.3 else 0.4
		play("Ding", 1.3, vol)
	end)
	Ctx.on("SlingHit", function()
		play("Flip", 1.3, 0.5)
		play("Ding", 0.667, 0.35)
	end)
	Ctx.on("Flip", function()
		play("Flip", 0.97 + math.random() * 0.06, 0.5)
	end)
	Ctx.on("PerfectFlip", function(p)
		play("Flip", 1.0, 0.6, { exempt = true })
		play("Ding", 2.0, 0.45)
		later(0.05, "Ding", 2.997, 0.35)
		if num(p.streak, 0) == 3 then
			if has("Chime") then
				later(0.1, "Chime", 1.498, 0.5)
			else
				later(0.1, "Ding", 4.0, 0.3)
			end
		end
	end)
	Ctx.on("LaneLit", function(p)
		local i = math.clamp(math.floor(num(p.letterIndex, 1)), 1, 4)
		if has("Chime") then
			play("Chime", LANE_CHIME[i], 0.55)
		else
			play("Ding", LANE_DING[i], 0.45)
		end
	end)
	Ctx.on("ScoreUpdate", function(p)
		-- an already-lit lane (+100 relit) plays a soft tick
		if p.source == "LaneRelit" or p.source == "Relit" then
			play("Ding", 2.0, 0.25)
		end
	end)
	Ctx.on("RoarComplete", function(p)
		if has("Chime") then
			play("Chime", 1.0, 0.7)
			later(0.12, "Chime", 1.498, 0.7)
		else
			play("Ding", 2.0, 0.5)
			later(0.07, "Ding", 2.378, 0.5)
			later(0.14, "Ding", 2.997, 0.5)
			later(0.21, "Ding", 4.0, 0.5)
		end
		later(0.25, "Catch", MULT_PITCH[num(p.newMultiplier, 2)] or 1.0, 0.7)
	end)
	Ctx.on("RampEnter", function()
		if has("Whoosh") then
			play("Whoosh", 1.0, 0.75)
		else
			play("Potion", 1.122, 0.3)
		end
	end)
	Ctx.on("RampRun", function(p)
		play("Ding", 1.498, 0.5)
		if p.combo then
			if has("Chime") then
				play("Chime", 1.335, 0.6)
			else
				later(0.05, "Ding", 2.0, 0.4)
			end
		end
	end)
	Ctx.on("KickbackFire", function(p)
		play("Flip", 0.6, 0.7)
		if not p.silent and not g1() then
			play("Ding", 1.0, 0.3)
		end
	end)
	Ctx.on("BallSave", function()
		if has("Chime") then
			play("Chime", 0.749, 0.6)
		else
			play("Ding", 1.498, 0.45)
			later(0.08, "Ding", 2.0, 0.45)
		end
		play("Flip", 0.6, 0.5)
		-- the ball-save auto-launch thunk 0.8 s later
		later(0.8, "Flip", 0.7, 0.8)
	end)
	Ctx.on("StuckKick", function()
		play("Flip", 0.8, 0.4)
	end)
	-- audio.md "Phase 4B event audit": the teleport to the plunger gets the same thunk
	Ctx.on("BallRescue", function()
		play("Flip", 0.8, 0.4)
	end)
	Ctx.on("BallReset", function()
		play("Flip", 0.8, 0.4)
	end)
	-- KickbackArmed is silent on purpose (round-1 F14: it also fires on flag flips the player can't see)
	Ctx.on("NestDenied", function()
		play("Drain", 2.0, 0.3)
		play("Flip", 0.7, 0.5)
	end)
	Ctx.on("Drain", function()
		stopCharge()
		play("Drain", 1.0, 0.8)
	end)
	Ctx.on("ExtraBall", function()
		play("Catch", 1.26, 0.7)
		later(0.1, "Ding", 2.0, 0.4)
	end)
	Ctx.on("GameStart", function()
		overDuck = false
		Audio.SetHub(false)
		applyBase(0.5)
	end)
	Ctx.on("GameOver", function()
		stopCharge()
		play("Drain", 0.749, 0.8, { exempt = true })
		later(0.3, "GameOver", 1.0, 0.7)
		overDuck = true
		applyBase(0.3)
	end)
	Ctx.on("NewBest", function()
		if has("NewBest") then
			play("NewBest", 1.0, 0.85)
		else
			play("Sting", 1.122, 0.85)
			duck()
		end
	end)

	-- Ghosts: hint ladder and reveals
	Ctx.on("FootprintsNear", function(p)
		local pitch = if p.warm then 0.841 else 0.667
		local parent = atTable(p.x, p.y, 1)
		play("Anticipate", pitch, 0.2, { parent = parent })
	end)
	Ctx.on("RexRumble", function(p)
		rumble(math.clamp(num(p.c, 0), 0, 1))
	end)
	Ctx.on("RevealAnticipation", function()
		play("Anticipate", 1.0, 0.5)
	end)
	Ctx.on("GhostReveal", function(p)
		local tier = math.clamp(math.floor(num(p.tier, 1)), 1, 7)
		local r = REVEAL[tier]
		local witness = p.witness
		if p.private then
			witness = "full"
		end
		if witness == "full" then
			play("Reveal", r.pitch, r.volume)
			if tier == 3 then
				later(0.05, "Ding", 2.0, 0.3)
			elseif tier == 4 or tier == 5 then
				later(0.05, "Ding", 2.0, 0.35)
				later(0.1, "Ding", 2.52, 0.35)
				if tier == 5 then
					later(0.15, "Ding", 2.997, 0.4)
				end
			elseif tier == 6 then
				later(0.12, "Sting", 1.0, 0.9)
			elseif tier == 7 then
				later(0.12, "Sting", 0.749, 1.0)
				play("Roar", 0.6, 0.35)
			end
			if tier >= 4 then
				duck()
			end
		elseif witness == "lite" then
			play("Reveal", r.pitch, r.volume * 0.5, { parent = atTable(p.x, p.y, 4) })
		end
	end)
	-- ghosts I revealed (for the flee whoosh and the got-away bloop)
	local mine: { [number]: boolean } = {}
	Ctx.on("GhostReveal", function(p)
		if type(p.id) == "number" then
			-- ids are reused by the server, so every reveal overwrites the flag
			mine[p.id] = if Ctx.isMe(p.by) or p.private == true then true else nil
		end
	end)
	Ctx.on("GhostFlee", function(p)
		if type(p.id) ~= "number" or not mine[p.id] then
			return
		end
		local parent: BasePart? = nil
		local vis = Ctx.huntCall("GetVisible")
		if type(vis) == "table" then
			for _, g in vis do
				if type(g) == "table" and g.id == p.id then
					parent = atTable(g.x, g.y, 6)
					break
				end
			end
		end
		play("Whoosh", 1.6, 0.3, { parent = parent })
	end)
	Ctx.on("GhostFade", function(p)
		if type(p.id) == "number" and mine[p.id] then
			mine[p.id] = nil
			play("Drain", 1.8, 0.25)
		end
	end)
	Ctx.on("GhostGone", function(p)
		local id = p.id
		if type(id) ~= "number" then
			return
		end
		if p.reason == "Fade" then
			-- GhostFade may arrive just after; let it play its bloop first
			task.delay(1, function()
				mine[id] = nil
			end)
		else
			mine[id] = nil
		end
	end)
	Ctx.on("GhostCatch", function(p)
		if type(p.id) == "number" then
			mine[p.id] = nil
		end
		local tier = math.clamp(math.floor(num(p.tier, 1)), 1, 7)
		play("Catch", CATCH_PITCH[tier], 0.7)
	end)
	Ctx.on("Assist", function()
		play("Catch", 1.498, 0.4)
	end)
	local chirpEvent = 0
	local chirpAt = 0
	Ctx.on("CompanionChirp", function(p)
		if not Ctx.isMe(p.player) then
			return
		end
		local now = os.clock()
		if now - chirpAt > 0.05 then
			chirpEvent = 0
		end
		chirpAt = now
		chirpEvent += 1
		local pitches = { 2.0, 2.378, 2.997 }
		local i = math.min(chirpEvent, 3)
		later(0.08 * (i - 1), "Catch", pitches[i], 0.25)
	end)
	Ctx.on("SquadMatch", function(p)
		if not Ctx.isMe(p.player) then
			return
		end
		play("Catch", 2.0, 0.4)
		if has("Chime") then
			later(0.1, "Chime", 1.498, 0.6)
		else
			later(0.1, "Ding", 2.0, 0.4)
			later(0.15, "Ding", 2.997, 0.4)
		end
	end)
	Ctx.on("MasteryStar", function()
		play("Catch", 1.26, 0.6)
	end)
	Ctx.on("IndexNew", function()
		if not g1() then
			Audio.Ui("IndexNew")
		end
	end)
	Ctx.on("LureSpawn", function()
		play("Anticipate", 1.26, 0.5)
		later(0.15, "Ding", 2.52, 0.3)
	end)
	Ctx.on("ServerBanner", function(p)
		if g1() then
			return
		end
		if p.kind == "Golden" then
			play("Sting", 1.0, 0.45)
		elseif p.kind == "Shadow" then
			play("Sting", 0.749, 0.45)
		else
			play("Sting", 1.0, 0.4)
		end
	end)
	Ctx.on("LanternUse", function()
		if has("Lantern") then
			play("Lantern", 1.0, 0.7)
		else
			play("Potion", 1.0, 0.4)
			play("Ding", 1.498, 0.4)
		end
	end)
	Ctx.on("LanternGain", function()
		if g1() then
			return
		end
		play("Ding", 1.498, 0.4)
		later(0.08, "Ding", 2.0, 0.4)
	end)

	-- The Ghost Rex (never for game-1 clients, except the Echo rows)
	local function nearMe(x: any, y: any, range: number): boolean
		local ball = Ctx.tableCall("GetBall")
		if type(ball) ~= "table" or type(x) ~= "number" or type(y) ~= "number" then
			return false
		end
		local dx, dy = ball.x - x, ball.y - y
		return math.sqrt(dx * dx + dy * dy) - num(ball.radius, 4) <= range
	end
	Ctx.on("RexReveal", function(p)
		if g1() then
			return
		end
		if nearMe(p.x, p.y, 25) then
			play("Roar", 1.0, 0.9)
		else
			play("Roar", 1.0, 0.4, { parent = atTable(p.x, p.y, 10) })
		end
	end)
	Ctx.on("Gulp", function(p)
		if g1() then
			return
		end
		if Ctx.isMe(p.victim) then
			play("Drain", 1.498, 0.6)
		else
			play("Drain", 1.498, 0.3, { parent = atTable(p.x, p.y, 10) })
		end
	end)
	Ctx.on("GulpSpit", function(p)
		if g1() or not Ctx.isMe(p.victim) then
			return
		end
		if has("Whoosh") then
			play("Whoosh", 0.749, 0.7)
		else
			play("Potion", 1.335, 0.4)
		end
		play("Flip", 0.6, 0.5)
	end)
	Ctx.on("RexBonk", function(p)
		if g1() then
			return
		end
		if Ctx.isMe(p.player) then
			bonkSound(p.rampage == true)
		else
			local rex = Ctx.last("RexReveal")
			play("Ding", 0.5, 0.5, { parent = if rex then atTable(rex.x, rex.y, 10) else nil })
		end
	end)
	Ctx.on("RexRescue", function(p)
		if g1() or not Ctx.isMe(p.rescued) then
			return
		end
		play("Ding", 1.498, 0.5)
		later(0.1, "Catch", 1.335, 0.6)
	end)
	Ctx.on("RexEchoAppear", function()
		play("Roar", 1.0, 0.9)
	end)
	Ctx.on("RexEchoBonk", function()
		bonkSound(false)
	end)

	-- Potions and the Nest
	Ctx.on("PotionSpawn", function(p)
		local pad = nil
		local world = Workspace:FindFirstChild("World")
		local tableModel = world and world:FindFirstChild("Table")
		if tableModel and type(p.pedestal) == "string" then
			local m = tableModel:FindFirstChild("PotionPad_" .. p.pedestal)
			if m and m:IsA("Model") then
				pad = m.PrimaryPart
			end
		end
		play("Potion", 2.0, 0.2, { parent = pad })
	end)
	-- the touch plays at once on the client (GDD 11.1); the server confirm then skips the repeat
	local touchedAt = -math.huge
	Ctx.on("PotionTouch", function(p)
		touchedAt = os.clock()
		if p.kind == "Shrink" then
			play("Potion", 1.498, 0.7)
		else
			play("Potion", 0.749, 0.85)
		end
	end)
	local function potion(p: { [string]: any }, pitch: number, volume: number, extra: (() -> ())?)
		if Ctx.isMe(p.player) then
			if os.clock() - touchedAt > 1.0 or extra then
				play("Potion", pitch, volume, { exempt = true })
			end
			if extra then
				extra()
			end
		else
			play("Potion", pitch, 0.3, { parent = onOrb(p.player) })
		end
	end
	Ctx.on("PotionGrow", function(p)
		potion(p, 0.749, 0.85)
	end)
	Ctx.on("PotionShrink", function(p)
		potion(p, 1.498, 0.7)
	end)
	Ctx.on("PotionMegaGrow", function(p)
		potion(p, 0.6, 1.0, function()
			play("Ding", 0.749, 0.5)
		end)
	end)
	Ctx.on("PotionDenied", function()
		play("Drain", 2.0, 0.3)
	end)
	Ctx.on("SizeWarning", function()
		for i = 0, 3 do
			later(0.5 * i, "Ding", 2.0, 0.25)
		end
	end)
	Ctx.on("SizeEnd", function(p)
		if p.player == nil or Ctx.isMe(p.player) then
			play("Flip", 0.6, 0.4)
		end
	end)
	Ctx.on("GiantShove", function(p)
		if Ctx.isMe(p.giant) then
			play("Ding", 0.5, 0.5)
		elseif Ctx.isMe(p.target) then
			play("Ding", 0.5, 0.6)
		else
			play("Ding", 0.5, 0.3, { parent = onOrb(p.target) })
		end
	end)
	Ctx.on("Shoved", function(p)
		if Ctx.isMe(p.target) and not Ctx.isMe(p.giant) then
			play("Ding", 0.5, 0.6)
		end
	end)
	Ctx.on("EyeEnter", function()
		if has("Whoosh") then
			play("Whoosh", 1.5, 0.5)
		else
			play("Potion", 1.6, 0.4)
		end
	end)
	Ctx.on("EggCrack", function(p)
		if has("EggCrack") then
			play("EggCrack", 0.95 + math.random() * 0.1, 0.7)
		else
			play("Flip", 1.6, 0.6, { exempt = true })
			later(0.06, "Flip", 1.3, 0.6)
		end
		local reward = p.reward
		local silent = g1() and (reward == "Fossils" or reward == "Lantern")
		if silent then
			return
		end
		if reward == "Fossils" then
			later(0.2, "Catch", 1.0, 0.7)
		elseif reward == "Lantern" then
			later(0.2, "Ding", 1.498, 0.7)
			later(0.28, "Ding", 2.0, 0.7)
		elseif reward == "MegaGrow" then
			later(0.2, "Potion", 0.6, 0.7)
		elseif reward == "ExtraBall" then
			later(0.2, "Catch", 1.26, 0.7)
			later(0.2, "Ding", 2.0, 0.7)
		end
	end)
	Ctx.on("NestExit", function()
		play("Flip", 0.7, 0.6)
		play("Whoosh", 1.2, 0.5)
	end)

	-- Cycle and social
	Ctx.on("CyclePhase", function(p)
		if p.phase == "Calm" or p.phase == "Intermission" then
			startCalm()
		end
	end)
	Ctx.on("SurgeStart", function()
		Sfx.SetMusic({ speed = 1.122, fade = 0.6 })
		if has("SurgeRiser") then
			play("SurgeRiser", 1.0, 0.7)
		else
			play("Reveal", 0.749, 0.6)
			play("Whoosh", 0.6, 0.6)
		end
	end)
	Ctx.on("SurgeEnd", function()
		Sfx.SetMusic({ speed = 1.0, fade = 1.0 })
	end)
	Ctx.on("RampageWarning", function()
		if g1() then
			return
		end
		if has("Rumble") then
			play("Rumble", 0.8, 0.6, { exempt = true })
		else
			play("Roar", 0.6, 0.4)
		end
	end)
	Ctx.on("RampageStart", function()
		if g1() then
			return
		end
		play("Roar", 0.85, 1.0)
		if hasMusic("Rampage") then
			track = "Rampage"
			Sfx.PlayMusic("Rampage", { volume = baseVolume(), fade = 0.3 })
		else
			Sfx.SetMusic({ speed = 1.189, fade = 0.3 })
		end
	end)
	-- rev 4: the round end replaces CycleEnd (retired); the same music stop and fanfare
	local function roundEndMusic()
		Sfx.StopMusic(0.4)
		if has("Podium") then
			play("Podium", 1.0, 0.8)
		else
			play("Sting", 1.0, 0.7)
			later(0.6, "Sting", 1.335, 0.7)
		end
	end
	Ctx.on("RoundEnd", roundEndMusic)
	Ctx.on("RexLoss", function(p)
		if Ctx.isMe(p.victim) then
			play("Drain", 1.0, 0.8)
		end
	end)
	Ctx.on("Knockout", function(p)
		if Ctx.isMe(p.bumper) then
			play("Ding", 0.5, 0.9)
			later(0.1, "Sting", 1.122, 0.8)
			duck()
		elseif Ctx.isMe(p.victim) then
			play("Drain", 1.335, 0.5)
		end
	end)
	Ctx.on("GhostCallout", function()
		play("Anticipate", 1.26, 0.5)
		later(0.15, "Ding", 2.52, 0.3)
	end)
	Ctx.on("CycleEnd", function()
		if g1() then
			return
		end
		Sfx.StopMusic(0.4)
		if has("Podium") then
			play("Podium", 1.0, 0.8)
		else
			play("Sting", 1.0, 0.7)
			later(0.6, "Sting", 1.335, 0.7)
		end
	end)
	Ctx.on("MedalEarned", function(p)
		if g1() then
			return
		end
		local id = p.tier
		if type(id) == "number" then
			id = MEDAL_IDS[id]
		end
		local pitch = MEDAL_PITCH[id] or 1.0
		if has("Chime") then
			play("Chime", pitch, 0.75)
		else
			play("Catch", pitch, 0.75)
		end
		if id == "Gold" then
			play("Sting", 1.26, 0.6)
			duck()
		end
	end)
	Ctx.on("CrownAppear", function()
		if g1() then
			return
		end
		play("Ding", 1.0, 0.35)
		later(0.08, "Ding", 1.498, 0.35)
	end)
	Ctx.on("CrownGain", function(p)
		if not Ctx.isMe(p.holder) then
			return
		end
		play("Ding", 1.0, 0.4)
		later(0.08, "Ding", 1.498, 0.4)
		later(0.16, "Ding", 2.0, 0.4)
	end)
	Ctx.on("CrownLost", function(p)
		-- the server sends the new holder; we only hear it if we held it (UI.Events tracks that and fires CrownLostMine)
		local _ = p
	end)
	Ctx.listen("CrownLostMine", function()
		play("Ding", 1.498, 0.3)
		later(0.08, "Ding", 1.0, 0.3)
	end)
	Ctx.on("CrownSteal", function(p)
		if Ctx.isMe(p.thief) then
			play("Ding", 0.5, 0.9)
			later(0.1, "Sting", 0.891, 0.9)
			duck()
		elseif Ctx.isMe(p.victim) then
			play("Drain", 1.335, 0.5)
		else
			play("Ding", 0.5, 0.5, { parent = onOrb(p.victim) })
		end
	end)
	Ctx.on("CrownShield", function(p)
		if Ctx.isMe(p.victim) then
			play("Ding", 1.498, 0.3)
		end
	end)
	Ctx.on("FriendBoost", function()
		if not g1() then
			play("Catch", 1.122, 0.4)
		end
	end)

	-- Hub and meta
	Ctx.on("ShopUnlocked", function()
		Audio.Ui("ShopUnlocked")
	end)
	Ctx.on("IndexSkinUnlocked", function()
		Audio.Ui("IndexSkin")
	end)
	Ctx.on("StreakClaim", function()
		play("Flip", 0.7, 0.6)
		later(0.15, "Catch", 1.0, 0.7)
	end)
	Ctx.on("ChallengeTick", function()
		if not g1() then
			play("Ding", 2.378, 0.3)
		end
	end)
	Ctx.on("ChallengeDone", function()
		if not g1() then
			play("Catch", 1.122, 0.6)
		end
	end)
	Ctx.on("ChallengesAllDone", function()
		if not g1() then
			play("Sting", 1.122, 0.7)
			duck()
		end
	end)
	Ctx.on("TutorialPrompt", function()
		play("Ding", 2.0, 0.3)
	end)
end

function Audio.Start()
	Sfx.Init(AudioIds :: any)
	wire()
	startCalm()
	-- a late joiner who arrives during the Rampage hears the Rampage (never in game 1)
	task.delay(3, function()
		local ph = Ctx.gameState("CyclePhase")
		if ph == "Surge" then
			Sfx.SetMusic({ speed = 1.122, fade = 1.0 })
		end
		if ph == "Rampage" and track ~= "Rampage" and not Ctx.isGame1() then
			if hasMusic("Rampage") then
				track = "Rampage"
				Sfx.PlayMusic("Rampage", { volume = baseVolume(), fade = 1.0 })
			else
				Sfx.SetMusic({ speed = 1.189, fade = 1.0 })
			end
		end
	end)
end

return Audio
