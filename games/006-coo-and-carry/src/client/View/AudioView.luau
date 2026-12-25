--!strict
--[[
	View/AudioView: music and sound effects on this client through lib/Sfx (silent-safe: a missing or 0 id plays
	nothing). Waits for Shared/AudioIds (audio-composer) and calls Sfx.Init(AudioIds) once it exists; until then
	every call is a no-op.
	Music (crossfades, Sfx.PlayMusic fade): BigOrder while a Big Order runs (workspace OrderTown / OrderUntil),
	else HighSky above the Cloud Line (View/Mood.high), else LowSky. A track the ids don't have falls back to Main.
	Sounds: every module plays its own names through AudioView.play(name, part?) (or Lib.Sfx.Play): this module
	maps our names onto the audio table's names (MAP) so the wiring lives in ONE place.
	AudioView.Start()
	AudioView.play(name, parent?)      a one-shot (3D when parent is a BasePart)
	AudioView.track(): string          the music track the rules want now (tests)
	AudioView.want(order, high): string   PURE: "BigOrder" | "HighSky" | "LowSky"
]]
local Ctx = require(script.Parent.Parent.UI.Ctx)
local Mood = require(script.Parent.Mood)

local AudioView = {}

-- our sound names -> the audio table's names (identity until design/audio.md says otherwise)
AudioView.MAP = {
	HawkScreech = "HawkScreech",
	Ting = "Ting",
	Dodge = "Dodge",
	Bonk = "Bonk",
	Bell = "Bell",
	Fanfare = "Fanfare",
	Caught = "Caught",
	Crash = "Crash",
	Splash = "Splash",
	Snatch = "Snatch",
	DiveWind = "DiveWind",
	Swoop = "Swoop",
	Home = "Home",
}
AudioView.TRACKS = { BigOrder = "BigOrder", HighSky = "HighSky", LowSky = "LowSky" }

local Sfx: any = nil
local ids: any = nil
local current = ""

local function sfx(): any
	if Sfx == nil then
		local ok, m = pcall(function()
			return require(Ctx.Lib:WaitForChild("Sfx", 2) :: any)
		end)
		Sfx = if ok and type(m) == "table" then m else false
	end
	return if Sfx then Sfx else nil
end

function AudioView.want(order: boolean, high: boolean): string
	return if order then "BigOrder" elseif high then "HighSky" else "LowSky"
end

function AudioView.track(): string
	local town = Ctx.wattr("OrderTown")
	local untilAt = Ctx.wattr("OrderUntil")
	local order = type(town) == "string" and town ~= "" and type(untilAt) == "number" and untilAt > Ctx.now()
	return AudioView.want(order, Mood.high())
end

function AudioView.play(name: string, parent: Instance?)
	local S = sfx()
	if S and ids and type(S.Play) == "function" then
		pcall(S.Play, AudioView.MAP[name] or name, { parent = parent })
	end
end

local function music()
	local S = sfx()
	if not (S and ids and type(S.PlayMusic) == "function") then
		return
	end
	local want = AudioView.track()
	if want == current then
		return
	end
	current = want
	local name = AudioView.TRACKS[want] or want
	local M = type(ids.Music) == "table" and ids.Music or {}
	if not (type(M[name]) == "number" and M[name] > 0) then
		name = "Main"
	end
	pcall(S.PlayMusic, name, { volume = 0.35, fade = if want == "BigOrder" then 0.8 else 2 })
end

local started = false
function AudioView.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local mod = Ctx.Shared:FindFirstChild("AudioIds") or Ctx.Shared:WaitForChild("AudioIds", 60)
		if not (mod and mod:IsA("ModuleScript")) then
			return
		end
		local ok, t = pcall(require, mod)
		local S = sfx()
		if ok and type(t) == "table" and S and type(S.Init) == "function" then
			pcall(S.Init, t)
			ids = t
		end
		while true do
			local okM, err = pcall(music)
			if not okM then
				Ctx.warnOnce("AudioView", err)
			end
			task.wait(0.5)
		end
	end)
end

return AudioView
