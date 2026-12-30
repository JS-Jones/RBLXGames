--!strict
--[[
	Sound: the client's named sound hooks over Lib.Sfx (ui-engineer). Silent-safe: until Shared.AudioIds exists
	(or for any id of 0) every call does nothing. The hook list for the audio-composer:
	  music:  Cafe (walking around), Duel (seated), MatchPoint (the last point's sting loop)
	  sfx:    Stab (fork down, no cake), Thunk (hooked the cake), Snap (fork popped out: grip or knock),
	          Strain (tug of war, repeated while both hooked), Knock (fork hits fork), Slide (cake sliding),
	          Splat (cake off the table), Munch (cake eaten at a plate), Point (+1 sting), Tick (last 5 s of a cake),
	          Count (3-2-1), Go (FORK!), Win, Lose, Click (any button), Sit, Stand
	Sound.Start()   Sound.play(name, volume?, pitch?)   Sound.music(name)   Sound.log (every hook called; tests)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sound = {}

Sound.log = {} :: { string }
local Sfx: any = nil
local current: string? = nil

local function note(s: string)
	table.insert(Sound.log, s)
	if #Sound.log > 300 then
		table.remove(Sound.log, 1)
	end
end

function Sound.Start()
	pcall(function()
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local ids = shared and shared:FindFirstChild("AudioIds")
		if ids and ids:IsA("ModuleScript") then
			local S: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Sfx") :: any)
			S.Init(require(ids) :: any)
			Sfx = S
		end
	end)
end

function Sound.play(name: string, volume: number?, pitch: number?)
	note("sfx:" .. name)
	if Sfx then
		pcall(Sfx.Play, name, { volume = volume or 0.6, pitch = pitch or 1 })
	end
end

function Sound.music(name: string)
	if current == name then
		return
	end
	current = name
	note("music:" .. name)
	if Sfx then
		pcall(Sfx.PlayMusic, name, { volume = 0.3, fade = 1.2 })
	end
end

return Sound
