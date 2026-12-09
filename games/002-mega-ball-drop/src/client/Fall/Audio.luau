--!strict
--[[
	Fall/Audio: every fall sound, through lib/Sfx by AudioIds.Sfx name. Silent-safe: a missing ID plays nothing.
	The pitch logic is real now (the plink chain climbs a C-major pentatonic); the audio-composer only has to
	upload one sample per name (AudioIds.Sfx):

	Plink (one bright peg note, played at the chain's pitch), Glug (the per-ball pour "glug-pop"), Chime (combo
	rung), Whoosh + Shimmer (gold ball), Riser (last rows, held), BinSoft / BinTwo / BinTriad / BinBig (bin
	landing chords by tier), Sparkle (x25 extra), Slam ("ka-CHUNK"), CoinRoll, Fanfare (NEW BEST),
	Bell + Arpeggio + TicketRain (jackpot), SlideWhistle (near miss), Whump (ball pick-up, pitch rising),
	LevelUp (level chime), Unlock (deck unlock), Buy (upgrade bought), Deny (can't afford), Click (UI),
	WaitTick / Now (tutorial gate).

	Audio.plink()            your own peg hit: one chain step (max 12/s; resets after a 0.4 s gap)
	Audio.otherPlink(pos)    another player's peg hit: quiet 3D, no chain, max 8/s
	Audio.play(name, pitch?, volume?)
	Audio.duck(on)           music ducks 30% during your fall
	Audio.handle(name, pitch?, volume?): Sound?   a stoppable one-shot (Siren); nil (silent) when the ID is missing
	Audio.has(name): boolean          Audio.ringPass(n)   RingPass on the C-major step for the ball's n-th ring
]]

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)
local Sfx = require(Ctx.Lib:WaitForChild("Sfx")) :: any

local Audio = {}

local chainStep = 0
local lastHit = 0
local plinkTimes: { number } = {}
local otherTimes: { number } = {}
local anchors: { BasePart } = {}
local anchorIdx = 0
local ducked = false
local preDuck: number? = nil

local function underCap(list: { number }, cap: number): boolean
	local now = os.clock()
	while #list > 0 and now - list[1] > 1 do
		table.remove(list, 1)
	end
	if #list >= cap then
		return false
	end
	table.insert(list, now)
	return true
end

function Audio.play(name: string, pitch: number?, volume: number?)
	Sfx.Play(name, { pitch = pitch or 1, volume = volume or 0.6 })
end

-- A sound we can stop (Sfx one-shots can't be): the Siren is cut at the catch. nil when the ID is missing.
function Audio.handle(name: string, pitch: number?, volume: number?): Sound?
	local ids = Ctx.AudioIds
	local id = type(ids) == "table" and type(ids.Sfx) == "table" and ids.Sfx[name]
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.PlaybackSpeed = pitch or 1
	s.Volume = volume or 0.6
	s.Parent = game:GetService("SoundService")
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	game:GetService("Debris"):AddItem(s, 15)
	return s
end

function Audio.has(name: string): boolean
	local ids = Ctx.AudioIds
	local id = type(ids) == "table" and type(ids.Sfx) == "table" and ids.Sfx[name]
	return type(id) == "number" and id > 0
end

-- RingPass: one C-major step per ring this ball has threaded (audio.md): ring n plays 2^(MAJOR[n]/12).
local MAJOR = { 0, 2, 4, 5, 7, 9, 11, 12, 14, 16 }
function Audio.ringPass(n: number)
	local step = MAJOR[math.clamp(math.floor(n), 1, #MAJOR)]
	Audio.play("RingPass", 2 ^ (step / 12), 0.55)
end

function Audio.plink()
	local now = os.clock()
	if now - lastHit > 0.4 then
		chainStep = 0
	end
	lastHit = now
	if not underCap(plinkTimes, 12) then
		return
	end
	chainStep = math.min(chainStep + 1, 15)
	Sfx.Play("Plink", { pitch = FallMath.plinkPitch(chainStep), volume = 0.5 })
end

function Audio.chainStep(): number
	return chainStep
end

local function anchorAt(pos: Vector3): BasePart
	anchorIdx = anchorIdx % 8 + 1
	local a = anchors[anchorIdx]
	if not a then
		local p = Instance.new("Part")
		p.Name = "PlinkAnchor"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.Parent = workspace
		anchors[anchorIdx] = p
		a = p
	end
	a.Position = pos
	return a
end

function Audio.otherPlink(pos: Vector3?)
	if not pos or not Sfx.Has("Plink") then
		return
	end
	if not underCap(otherTimes, 8) then
		return
	end
	Sfx.Play("Plink", { pitch = FallMath.plinkPitch(math.random(1, 10)), volume = 0.15, parent = anchorAt(pos), rollMax = 160 })
end

function Audio.duck(on: boolean)
	if on == ducked then
		return
	end
	ducked = on
	local m = Sfx.GetMusic()
	if on then
		if m then
			preDuck = m.volume
			Sfx.SetMusic({ volume = m.volume * 0.7, fade = 0.4 })
		end
	elseif preDuck then
		Sfx.SetMusic({ volume = preDuck, fade = 0.8 })
		preDuck = nil
	end
end

function Audio.binChord(tier: number)
	local kind = FallMath.binChord(tier)
	Sfx.Play("Bin" .. kind, { volume = 0.55 })
	if kind == "Big" then
		Sfx.Play("Sparkle", { volume = 0.5 })
	end
end

return Audio
