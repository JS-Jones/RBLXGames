--!strict
--[[
	Sound: every effect, voice, poke and room sound of Cake Too Far from AudioIds (ui-engineer), plus the music
	through Lib.Sfx. Silent-safe: an id of 0 (or one still in review) plays nothing and never errors.
	All sounds are 2D and go through one SoundGroup, so the sound button mutes everything at once.

	Sound.Init(AudioIds)
	Sound.Play(name, opts?): Sound?     name from Sfx / Voice.Mortimer / Poke / Room / Lore / Music (arrays: a random variant).
	                                    opts = { volume?, speed? } (defaults: AudioIds.Volume and a random pitch in
	                                    AudioIds.Pitch). Returns the playing Sound, or nil.
	Sound.Syllable(index, speed)        one talking syllable (Voice.Mortimer.Syllables[index])
	Sound.Loop(name): Sound?            a looping sound, playing at Volume 0 (the caller sets Volume / PlaybackSpeed)
	Sound.Has(name): boolean
	Sound.SetMuted(on) / Sound.muted
	Sound.SetMusicLevel(level)          the music's volume right now (ducking); 0.35 is full
	Sound.voice                         AudioIds.Voice.Mortimer (for TalkPlan)
]]

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Sfx"))

local Sound = {}

Sound.muted = false
Sound.voice = {} :: any

local ids: any = {}
local group: SoundGroup? = nil
local folder: Folder? = nil
local syllables: { Sound } = {}
local musicLevel = 0.35

local function lookup(name: string): any
	for _, t in { ids.Sfx, ids.Voice and ids.Voice.Mortimer, ids.Poke, ids.Room, ids.Lore, ids.Music } do
		if type(t) == "table" and t[name] ~= nil then
			return t[name]
		end
	end
	return nil
end

-- "Huff2" = the second entry of Huff
local function resolve(name: string): number
	local v = lookup(name)
	if v == nil then
		local base, n = string.match(name, "^(%a+)(%d+)$")
		local arr = if base then lookup(base) else nil
		if type(arr) == "table" then
			v = arr[tonumber(n) :: number]
		end
	end
	if type(v) == "table" then
		v = if #v > 0 then v[math.random(1, #v)] else 0
	end
	return if type(v) == "number" then v else 0
end

local function baseName(name: string): string
	if lookup(name) ~= nil then
		return name
	end
	return (string.match(name, "^(%a+)%d+$")) or name
end

local function make(id: number, name: string, volume: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Volume = volume
	s.SoundGroup = group
	s.Parent = folder
	return s
end

function Sound.Init(audioIds: any)
	ids = audioIds or {}
	Sound.voice = (ids.Voice and ids.Voice.Mortimer) or {}
	local g = Instance.new("SoundGroup")
	g.Name = "CakeShow"
	g.Volume = 1
	g.Parent = SoundService
	group = g
	local f = Instance.new("Folder")
	f.Name = "CakeShowSounds"
	f.Parent = SoundService
	folder = f
	for i, id in Sound.voice.Syllables or {} do
		if type(id) == "number" and id > 0 then
			syllables[i] = make(id, "Syl" .. i, (ids.Volume and ids.Volume.Syl) or 0.75)
		end
	end
	Sfx.Init({ Music = { Main = (ids.Music and ids.Music.Main) or 0 } })
	-- warm the cache so the first smash or syllable isn't late (errors and pending ids are fine)
	task.spawn(function()
		local list: { Instance } = {}
		for _, s in syllables do
			table.insert(list, s)
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

function Sound.Has(name: string): boolean
	return resolve(name) > 0
end

function Sound.Play(name: string, opts: { volume: number?, speed: number? }?): Sound?
	local id = resolve(name)
	if id <= 0 or not folder then
		return nil
	end
	local b = baseName(name)
	local o = opts or {}
	local vol = o.volume or (ids.Volume and ids.Volume[b]) or 0.6
	local speed = o.speed
	if not speed then
		local p = ids.Pitch and ids.Pitch[b]
		speed = if p then p[1] + math.random() * (p[2] - p[1]) else 1
	end
	local s = make(id, b, vol)
	s.PlaybackSpeed = speed :: number
	local ok = pcall(function()
		s:Play()
	end)
	if not ok then
		s:Destroy()
		return nil
	end
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(if name == "Dawn" then 45 else 20, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end

function Sound.Syllable(index: number, speed: number)
	local s = syllables[index]
	if not s then
		return
	end
	pcall(function()
		s.PlaybackSpeed = speed
		s.TimePosition = 0
		s:Play()
	end)
end

function Sound.Loop(name: string): Sound?
	local id = resolve(name)
	if id <= 0 or not folder then
		return nil
	end
	local s = make(id, name .. "Loop", 0)
	s.Looped = true
	pcall(function()
		s:Play()
	end)
	return s
end

function Sound.PlayMusic()
	pcall(function()
		Sfx.PlayMusic("Main", { volume = if Sound.muted then 0 else musicLevel, fade = 2 })
	end)
end

function Sound.SetMusicLevel(level: number)
	if math.abs(level - musicLevel) < 1e-3 then
		return
	end
	musicLevel = level
	pcall(function()
		Sfx.SetMusic({ volume = if Sound.muted then 0 else level, fade = 0.4 })
	end)
end

function Sound.SetMuted(on: boolean)
	Sound.muted = on
	if group then
		group.Volume = if on then 0 else 1
	end
	pcall(function()
		Sfx.SetMusic({ volume = if on then 0 else musicLevel, fade = 0.2 })
	end)
end

return Sound
