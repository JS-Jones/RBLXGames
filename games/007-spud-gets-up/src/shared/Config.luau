--!strict
--[[
	Config: the non-physics numbers (gdd 15; the fork's physics is Fork/Tuning). Owner: gameplay-engineer.
	Studs everywhere (1 stud = 1 m on the HUD). Times in seconds of the kit Clock unless they say blocks.
]]

local Config = {}

Config.Version = 1
Config.StoreName = "Spud_v1"

Config.SaveEvery = 5 -- the rest pose goes into the cache at most this often (and on entering a zone, and on leave)
Config.SyncWait = 10 -- GameSync waits this long for the profile, then answers { loading = true }
Config.PlantingTime = 3 -- the seed camera between PLANT ME and the next prologue
Config.ResetEvery = 5 -- ResetClimb at most once per this many seconds
Config.FallNote = { Drop = 40, Cooldown = 60 } -- M2
Config.Back = { MinHeight = 3 } -- the "Back where you left off" toast only above this (metres)

-- WIGGLE (the softlock net): under Move studs moved in the last Window seconds of blocks while the input changed in
-- at least MinInputBlocks of them; it moves the chair to the rest below it, never higher
Config.Wiggle = { Window = 90, Move = 1.5, MinInputBlocks = 600, SampleBlocks = 60 }

-- Settings (gdd 12): kind, range, step, default
Config.Settings = {
	mouseSens = { kind = "num", min = 0.2, max = 3, step = 0.1, default = 1 },
	touchSens = { kind = "num", min = 0.2, max = 3, step = 0.1, default = 1 },
	stickSens = { kind = "num", min = 0.2, max = 3, step = 0.1, default = 1 },
	invertY = { kind = "bool", default = false },
	music = { kind = "num", min = 0, max = 100, step = 1, default = 60 },
	sfx = { kind = "num", min = 0, max = 100, step = 1, default = 80 },
	notePopups = { kind = "enum", values = { "show", "notebook" }, default = "show" },
	cameraWide = { kind = "bool", default = false },
}

Config.MaxHints = 64

return Config
