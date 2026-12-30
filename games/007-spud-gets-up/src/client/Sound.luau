--!strict
--[[
	Sound: the client's sound hooks over Lib.Sfx (ui-engineer). Silent-safe: until the audio-composer's
	Shared.AudioIds exists (or for any id of 0) every call does nothing. The names are the hook list for the composer:
	  music:  Prologue (music box), Turn (the slowed music box), Climb, Summit
	  sfx:    Chomp, RootsOut, Thunk (dig), Squeak (skid), Creak, Rip, Land, LandBig, Splat, Plop, NoteOpen,
	          TurnFuzz, TurnStrain, TurnStamp, Banner, NewBest, Plant, Seed, Sprout, Wiggle, Click
	Volumes follow the player's settings (music 0-100, sounds 0-100).

	Sound.Start()
	Sound.play(name, volume?)       Sound.music(name, opts?)     Sound.musicSpeed(speed, fade)
	Sound.setVolumes(music, sounds) (0..100 each)
	Sound.log: { string }           every hook called (tests read it; capped)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sound = {}

Sound.log = {} :: { string }
local Sfx: any = nil
local musicVol, sfxVol = 0.6, 0.8
local current: string? = nil

local function note(s: string)
	table.insert(Sound.log, s)
	if #Sound.log > 200 then
		table.remove(Sound.log, 1)
	end
end

function Sound.Start()
	pcall(function()
		local shared = ReplicatedStorage:WaitForChild("Shared")
		local ids = shared:FindFirstChild("AudioIds")
		if ids and ids:IsA("ModuleScript") then
			local S: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Sfx") :: any)
			S.Init(require(ids) :: any)
			Sfx = S
		end
	end)
end

function Sound.play(name: string, volume: number?)
	note("sfx:" .. name)
	if Sfx and sfxVol > 0 then
		pcall(Sfx.Play, name, { volume = (volume or 0.6) * sfxVol })
	end
end

function Sound.music(name: string, opts: { fade: number?, speed: number? }?)
	note("music:" .. name)
	if current == name then
		return
	end
	current = name
	if Sfx then
		pcall(Sfx.PlayMusic, name, { volume = 0.35 * musicVol, fade = (opts and opts.fade) or 1.5, speed = opts and opts.speed })
	end
end

function Sound.musicSpeed(speed: number, fade: number)
	note("speed:" .. speed)
	if Sfx then
		pcall(Sfx.SetMusic, { speed = speed, fade = fade })
	end
end

function Sound.setVolumes(music: number, sounds: number)
	musicVol = math.clamp(music / 100, 0, 1)
	sfxVol = math.clamp(sounds / 100, 0, 1)
	if Sfx then
		pcall(Sfx.SetMusic, { volume = 0.35 * musicVol, fade = 0.3 })
	end
end

return Sound
