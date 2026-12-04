--!strict
-- Shared tuning values for Prism Drop. Read by both server and client.

local Config = {}

Config.GRID = 9 -- tiles per side
Config.TILE = 10 -- studs per tile (including gap)
Config.GAP = 0.6 -- gap between tiles
Config.ARENA_ORIGIN = Vector3.new(0, 30, 0)
Config.LOBBY_POSITION = Vector3.new(0, 1.5, -150)

Config.INTERMISSION = 15 -- seconds between rounds
Config.READY_TIME = 3 -- seconds after teleport before the first call
Config.MAX_BEATS = 30 -- survive this many calls and you win outright
Config.START_CALL_TIME = 4.0 -- seconds to reach the called colour on beat 1
Config.MIN_CALL_TIME = 1.4
Config.CALL_DECAY = 0.15 -- call time shrinks by this much every beat
Config.DROP_TIME = 2.0 -- how long the wrong tiles stay gone
Config.BETWEEN_BEATS = 0.75

export type PrismColor = { Name: string, Color: Color3 }

Config.COLORS = {
	{ Name = "Ruby", Color = Color3.fromRGB(230, 57, 70) },
	{ Name = "Amber", Color = Color3.fromRGB(255, 183, 3) },
	{ Name = "Lime", Color = Color3.fromRGB(128, 237, 153) },
	{ Name = "Sky", Color = Color3.fromRGB(72, 202, 228) },
	{ Name = "Violet", Color = Color3.fromRGB(157, 78, 221) },
	{ Name = "Rose", Color = Color3.fromRGB(255, 133, 194) },
} :: { PrismColor }

return Config
