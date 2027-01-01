--!strict
--[[
	Ending: the secret ending (ui-engineer; design/lore.md, "The secret ending"). Every True Lazy stamp, and the telephone
	rings before the cake does. Once a visit.
	Ending.Ready(progress): boolean          every scene's Sneaky stamp is there
	Ending.Play(ctx)                         ctx = { session, after(sec, fn), hint(text?, sec?), strip(name, text, sec), load(n), house() }
	Ending.played: boolean
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content: any = require(Shared:WaitForChild("Content"))
local Levels = require(Shared:WaitForChild("Sim"):WaitForChild("Levels"))

local Travel = require(script.Parent.Travel)
local Mood = require(script.Parent.Mood)
local Sound = require(script.Parent.Sound)

local Ending = {}
Ending.played = false
Ending.running = false

local V = Vector3.new

function Ending.Ready(progress: any): boolean
	local levels = progress and progress.levels or {}
	for n = 1, Levels.Count do
		local l = levels[tostring(n)]
		if not (type(l) == "table" and l.sneaky == true) then
			return false
		end
	end
	return true
end

function Ending.Play(ctx: any)
	if Ending.running then
		return
	end
	Ending.played, Ending.running = true, true
	local s = ctx.session
	local after = ctx.after
	local lore = Content.Lore
	Travel.Start(0)
	Sound.Play("OldRing")
	local old = s.onEvent
	local function stood()
		s.onEvent = old
		ctx.hint(nil)
		Sound.Play("Dawn")
		local act = s.act
		local function rise(n: number): () -> ()
			return function()
				act.friendsUp = n
				Sound.Play("StandUp", { volume = 0.3, speed = 1 + n * 0.06 })
			end
		end
		Travel.Go({
			{ t = 0.1, to = V(26, 8.6, 0), push = 0.5, hold = 1.6, fn = rise(1) },
			{ t = 2.2, to = V(20, 7, -1), push = 0.45, shift = 14, hold = 0.2, fn = rise(2) },
			{ t = 1.8, to = V(15, 7, -1), push = 0.45, shift = 9, hold = 0.2, fn = rise(3) },
			{ t = 1.8, to = V(10, 7, -1), push = 0.45, shift = 5, hold = 0.2, fn = rise(4) },
			{ t = 1.8, to = V(5, 7, -1), push = 0.45, shift = 0, hold = 0.4, fn = function()
				rise(5)()
				Sound.Play("DoorOpen")
				Mood.Fog(0) -- it rolls back
				Mood.Calendar(lore.Next, lore.NextNumber)
			end },
			{ t = 3.5, to = V(-2.6, 7.1, -5), push = 0.72, shift = 0, hold = 1.2, fn = function()
				Mood.Lamp(true)
				Sound.Play("Foghorn", { volume = 0.3 })
			end },
			{ t = 0.1, to = V(-2.6, 7.1, -5), push = 0.72, shift = 0, hold = 6, fn = function() end },
			{ t = 2.4, to = V(10.9, 8.3, -4.8), push = 0.78, shift = 0, hold = 3, fn = function() end },
			{ t = 1.2, to = V(10.9, 8.3, -4.8), push = 0.94, shift = 0, dark = 1, fn = function()
				Ending.running = false
				Mood.Boat(nil)
				ctx.load(1)
				ctx.house()
				ctx.hint(lore.GotUp, 5)
			end },
			{ t = 2, to = V(10.9, 8.3, -4.8), push = 0, shift = 0 },
		}, true)
		for i = 0, 80 do -- a small boat with a light on it goes by, and somebody waves
			after(12.5 + i * 0.1, function()
				Mood.Boat(-5.2 + i * 0.05)
			end)
		end
	end
	Travel.Go({
		{ t = 1.3, to = V(4, 11.6, 1.6), push = 0.93, shift = 0, dark = 1, fn = function()
			s:Stage("Rise", {
				x = 26.6,
				friends = { { who = "Prudence", x = 21.6 }, { who = "Pip", x = 17.2 }, { who = "Yuzu", x = 12.8 }, { who = "Bartleby", x = 8.4 }, { who = "Dolores", x = 4 } },
			})
			ctx.house()
			s.onEvent = function(k: string, d: any)
				if k == "act" and d.kind == "stood" then
					stood()
					return
				end
				old(k, d)
			end
		end },
		{ t = 0.1, to = V(26, 7.4, 0), push = 0.9, shift = 21, dark = 1, fn = function()
			Sound.Play("PhonePickup")
			Sound.Play("Crackle")
		end },
		{ t = 2.4, to = V(26, 7.4, 0), push = 0.5, shift = 21, hold = 1.5, fn = function()
			Sound.Play("Marigold")
			ctx.strip("...", lore.Marigold, 5)
			after(4.5, function()
				local act = s.act
				if act then
					act.ready = true
					ctx.hint(lore.HoldUp, 30)
				end
			end)
		end },
		-- it waits here for him, for as long as he likes
		{ t = 0.1, to = V(26, 7.4, 0), push = 0.5, shift = 21, hold = 600 },
	}, true)
end

return Ending
