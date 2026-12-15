--!strict
--[[
	Control: the local player's controls (owner: gameplay-engineer; contract §4.3). Input (keys, pad, touch),
	Pilot (flight + DASH), Aim (turret aim/fire), Cam (pigeon / turret / spectate cameras), Buttons (FLAP / DASH touch buttons) and the server's GameEvent
	"snap" / "knock" that reset the flight body. Each part starts in its own pcall.

	Control.Start()
	Control.Input, Control.Pilot, Control.Aim, Control.Cam, Control.Buttons   (UI / View read Pilot.dashed, Input.ability ...)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Input = require(script.Input)
local Pilot = require(script.Pilot)
local Aim = require(script.Aim)
local Cam = require(script.Cam)
local Buttons = require(script.Buttons)

local Control = {}
Control.Input = Input
Control.Pilot = Pilot
Control.Cam = Cam
Control.Aim = Aim
Control.Buttons = Buttons

local started = false

local function try(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[Control] " .. name .. ": " .. tostring(err))
	end
end

function Control.Start()
	if started then
		return
	end
	started = true
	try("Input", Input.Start)
	try("Pilot", Pilot.Start)
	try("Aim", Aim.Start)
	try("Cam", Cam.Start)
	try("Buttons", Buttons.Start)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		local ev = remotes and remotes:WaitForChild("GameEvent", 30)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(kind: any, data: any)
				if kind == "snap" then
					Pilot.snap(if type(data) == "table" then data.pos else nil)
				elseif kind == "knock" and type(data) == "table" and typeof(data.dir) == "Vector3" then
					Pilot.knock(data.dir, data.dist)
				end
			end)
		end
	end)
end

return Control
