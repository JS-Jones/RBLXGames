--!strict
--[[
	Lib.Sfx: plays uploaded audio by name. It's silent-safe: an ID of 0 or nil just does nothing.

	Sfx.Init(AudioIds)                     -- call once, on the client and/or the server:
	                                         AudioIds = { Music = { Main = 123 }, Sfx = { Coin = 456 } }
	Sfx.Play("Coin", { volume = 0.6, pitch = 1, parent = somePart })  -- one-shot; parent a part for 3D sound
	Sfx.PlayMusic("Main", { volume = 0.35, fade = 1.5 })   -- loops; cross-fades from the current track
	Sfx.StopMusic(fade?)
	Sfx.Has("Coin"): boolean

	Sounds are cached and pre-created under SoundService.
]]

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sfx = {}

type Ids = { Music: { [string]: number }?, Sfx: { [string]: number }? }

local ids: Ids = {}
local folder: Folder? = nil
local currentMusic: Sound? = nil

local function getFolder(): Folder
	local f = folder
	if f then
		return f
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "LibSfx"
	newFolder.Parent = SoundService
	folder = newFolder
	return newFolder
end

local function makeSound(id: number, name: string): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. tostring(id)
	return s
end

function Sfx.Init(audioIds: Ids)
	ids = audioIds
end

function Sfx.Has(name: string): boolean
	local id = ids.Sfx and ids.Sfx[name]
	return type(id) == "number" and id > 0
end

function Sfx.Play(name: string, opts: { volume: number?, pitch: number?, parent: Instance? }?)
	local id = ids.Sfx and ids.Sfx[name]
	if type(id) ~= "number" or id <= 0 then
		return
	end
	local o = opts or {}
	local s = makeSound(id, name)
	s.Volume = o.volume or 0.6
	s.PlaybackSpeed = o.pitch or 1
	s.Parent = o.parent or getFolder()
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(15, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

function Sfx.StopMusic(fade: number?)
	local old = currentMusic
	currentMusic = nil
	if not old then
		return
	end
	local t = fade or 1
	if t <= 0 then
		old:Destroy()
		return
	end
	local tween = TweenService:Create(old, TweenInfo.new(t), { Volume = 0 })
	tween.Completed:Once(function()
		old:Destroy()
	end)
	tween:Play()
end

function Sfx.PlayMusic(name: string, opts: { volume: number?, fade: number? }?)
	local id = ids.Music and ids.Music[name]
	if type(id) ~= "number" or id <= 0 then
		return
	end
	if currentMusic and currentMusic.Name == "Music_" .. name then
		return
	end
	local o = opts or {}
	local fade = o.fade or 1.5
	Sfx.StopMusic(fade)
	local s = makeSound(id, "Music_" .. name)
	s.Looped = true
	s.Volume = 0
	s.Parent = getFolder()
	s:Play()
	TweenService:Create(s, TweenInfo.new(fade), { Volume = o.volume or 0.35 }):Play()
	currentMusic = s
end

return Sfx
