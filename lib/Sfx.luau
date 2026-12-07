--!strict
--[[
	Lib.Sfx: plays uploaded audio by name. It's silent-safe: an ID of 0 or nil just does nothing.

	Sfx.Init(AudioIds)                     -- call once, on the client and/or the server:
	                                         AudioIds = { Music = { Main = 123 }, Sfx = { Coin = 456 } }
	Sfx.Play("Coin", { volume = 0.6, pitch = 1, parent = somePart })  -- one-shot
		parent a BasePart for 3D sound: RollOffMode InverseTapered, RollOffMinDistance 15, RollOffMaxDistance 120
		(override with opts.rollMin / opts.rollMax). Any other parent (or none) plays 2D, unchanged.
	Sfx.PlayMusic("Main", { volume = 0.35, fade = 1.5, speed = 1 })   -- loops; cross-fades from the current track.
		A new track always starts at its own speed (default 1).
	Sfx.SetMusic({ speed = 1.12, volume = 0.2, fade = 0.5 })   -- tweens the current track's PlaybackSpeed and/or
		Volume over `fade` seconds (default 0.5; <= 0 = instant). Cancels any earlier SetMusic tween.
		Does nothing if no music is playing or opts is nil.
	Sfx.GetMusic(): { name, volume, speed }?   -- the current track and its TARGET volume/speed (for ducking math)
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
local currentName: string? = nil
local targetVolume = 0
local targetSpeed = 1
local fadeInTween: Tween? = nil
local setTween: Tween? = nil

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

local function cancel(t: Tween?)
	if t then
		t:Cancel()
	end
end

function Sfx.Init(audioIds: Ids)
	ids = audioIds
end

function Sfx.Has(name: string): boolean
	local id = ids.Sfx and ids.Sfx[name]
	return type(id) == "number" and id > 0
end

function Sfx.Play(
	name: string,
	opts: { volume: number?, pitch: number?, parent: Instance?, rollMin: number?, rollMax: number? }?
)
	local id = ids.Sfx and ids.Sfx[name]
	if type(id) ~= "number" or id <= 0 then
		return
	end
	local o = opts or {}
	local s = makeSound(id, name)
	s.Volume = o.volume or 0.6
	s.PlaybackSpeed = o.pitch or 1
	local parent = o.parent
	if parent and parent:IsA("BasePart") then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = o.rollMin or 15
		s.RollOffMaxDistance = o.rollMax or 120
	end
	s.Parent = parent or getFolder()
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
	currentName = nil
	cancel(fadeInTween)
	cancel(setTween)
	fadeInTween = nil
	setTween = nil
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

function Sfx.PlayMusic(name: string, opts: { volume: number?, fade: number?, speed: number? }?)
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
	s.PlaybackSpeed = o.speed or 1
	s.Parent = getFolder()
	s:Play()
	targetVolume = o.volume or 0.35
	targetSpeed = o.speed or 1
	local tween = TweenService:Create(s, TweenInfo.new(math.max(fade, 0)), { Volume = targetVolume })
	tween:Play()
	fadeInTween = tween
	currentMusic = s
	currentName = name
end

function Sfx.SetMusic(opts: { speed: number?, volume: number?, fade: number? }?)
	local s = currentMusic
	if not s or not opts then
		return
	end
	local goal: { [string]: any } = {}
	if type(opts.speed) == "number" then
		targetSpeed = opts.speed
		goal.PlaybackSpeed = opts.speed
	end
	if type(opts.volume) == "number" then
		targetVolume = opts.volume
		goal.Volume = opts.volume
		cancel(fadeInTween)
		fadeInTween = nil
	end
	if next(goal) == nil then
		return
	end
	cancel(setTween)
	setTween = nil
	local fade = opts.fade or 0.5
	if fade <= 0 then
		for k, v in goal do
			(s :: any)[k] = v
		end
		return
	end
	local tween = TweenService:Create(s, TweenInfo.new(fade), goal)
	tween:Play()
	setTween = tween
end

function Sfx.GetMusic(): { name: string, volume: number, speed: number }?
	local name = currentName
	if not currentMusic or not name then
		return nil
	end
	return { name = name, volume = targetVolume, speed = targetSpeed }
end

return Sfx
