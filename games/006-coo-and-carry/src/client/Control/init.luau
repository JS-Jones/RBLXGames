--!strict
--[[
	Control: the local player's controls (owner: gameplay-engineer; contract §2, §4). Input (keys, pad, touch), Pilot
	(flight + DASH + stamina), Cam (chase camera), Buttons (FLAP / DASH / SNATCH / HOME touch buttons), Snatcher (the
	client half of the Snatch: SNATCH from rendered positions, the local lunge, the glint counter) and the server's GameEvent
	"snap" / "knock" that reset or shove the flight body. Each part starts in its own pcall.

	Control.Start()
	Control.Input, Control.Pilot, Control.Cam, Control.Buttons   (UI / View read Pilot.dashed, Pilot.stamina ...)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)

local Input = require(script.Input)
local Pilot = require(script.Pilot)
local Cam = require(script.Cam)
local Buttons = require(script.Buttons)
local Snatcher = require(script.Snatcher)

local Control = {}
Control.Input = Input
Control.Pilot = Pilot
Control.Cam = Cam
Control.Buttons = Buttons
Control.Snatcher = Snatcher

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
	try("Cam", Cam.Start)
	try("Buttons", Buttons.Start)
	try("Snatcher", Snatcher.Start)
	-- Roblox's Reset button = Unstuck (the server teleports to the nearest plaza pad, cargo kept; never a death)
	task.spawn(function()
		if not Players.LocalPlayer then
			return
		end
		local reset = Instance.new("BindableEvent")
		reset.Event:Connect(function()
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local e = remotes and remotes:FindFirstChild("Unstuck")
			if e and e:IsA("RemoteEvent") then
				e:FireServer()
			end
		end)
		for _ = 1, 20 do
			if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", reset) then
				return
			end
			task.wait(1)
		end
	end)
	-- H / gamepad Y = the HOME button (UI/Home sets Buttons.onHome to its press: toasts for locked / cooldown)
	Input.home.Event:Connect(function()
		local fn = Buttons.onHome
		if fn then
			pcall(fn)
			return
		end
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local e = remotes and remotes:FindFirstChild("Home")
		if e and e:IsA("RemoteEvent") then
			e:FireServer()
		end
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
		local ev = remotes and remotes:WaitForChild("GameEvent", 30)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(kind: any, data: any)
				if kind == "dive" and type(data) == "table" and type(data.impactAt) == "number" then
					-- a hawk telegraph on me: a DASH press until the window closes is always the dodge
					local me = Players.LocalPlayer
					if me and data.target == "p" .. tostring(me.UserId) then
						local H = Config.Hawks
						Pilot.warn(data.impactAt + H.DodgeWindow[2] + H.LagCap)
					end
				elseif kind == "snap" then
					Pilot.snap(if type(data) == "table" then data.pos else nil)
				elseif kind == "knock" and type(data) == "table" and typeof(data.dir) == "Vector3" then
					Pilot.knock(data.dir, data.dist)
				end
			end)
		end
	end)
end

return Control
