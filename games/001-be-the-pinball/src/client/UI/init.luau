--!strict
--[[
	UI: every screen-space UI, the cliff boards, screen juice, lighting phases and all sound (contract 4.5).

	UI.Start()   -- returns quickly; waits happen in tasks with timeouts. Each submodule starts in a pcall, so one
	                failure never takes the rest of the UI down.

	Modules: Ctx (state, remotes, Bus), Format (pure text), Kit (themed widgets), Audio (the only Sfx caller),
	Juice (shake/punch/slow-mo, flashes, pops), Feed (banners, toasts, prompts), Hud (score, balls, cycle bar,
	LANTERN, crown arrow, potion ring), Reveal (nameplates by tier), Events (event -> text), Intro (title card),
	Hub (results hub) with Index, Shop and Streak panels, Boards (cliff SurfaceGuis), LightingFx (cycle phases),
	Ambient (the bobbing ambient ghosts, hidden in the Rampage).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local HudKit = require(Lib:WaitForChild("HudKit"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Ctx)

local UI = {}
local started = false

local function startModule(name: string)
	local mod = script:FindFirstChild(name)
	if not mod then
		Ctx.warnOnce("start:" .. name, "UI module missing: " .. name)
		return
	end
	local ok, err = pcall(function()
		local m = require(mod) :: any
		m.Start()
	end)
	if not ok then
		Ctx.warnOnce("start:" .. name, "UI." .. name .. ".Start failed: " .. tostring(err))
	end
end

local function disableResetButton()
	task.spawn(function()
		for _ = 1, 20 do
			local ok = pcall(function()
				StarterGui:SetCore("ResetButtonCallback", false)
			end)
			if ok then
				return
			end
			task.wait(1)
		end
	end)
end

function UI.Start()
	if started then
		return
	end
	started = true
	HudKit.SetTheme(Theme.UI.HudKit)

	local busMod = Ctx.Client:FindFirstChild("Bus")
	if busMod then
		local ok, bus = pcall(require, busMod)
		if ok then
			Ctx.Bus = bus
		else
			Ctx.warnOnce("bus", "Bus unavailable: " .. tostring(bus))
		end
	end
	Ctx.startDevice()
	disableResetButton()

	-- order matters: Audio before anything that plays cues; Juice and Feed before the layers that use them
	for _, name in { "Audio", "Juice", "Feed", "Hud", "Reveal", "Events", "Intro", "Hub", "LightingFx", "Boards", "Ambient" } do
		startModule(name)
	end

	local Feed = require(script.Feed) :: any
	local Hub = require(script.Hub) :: any

	-- the profile: pushed by the server (Profile event) and pulled once at start
	Ctx.on("Profile", function(p)
		Ctx.setProfile(p.profile)
	end)
	local last = Ctx.last("Profile")
	if last then
		Ctx.setProfile(last.profile)
	end
	task.spawn(function()
		local res = Ctx.hub("Profile")
		if not res.ok then
			task.wait(3)
			Ctx.hub("Profile")
		end
	end)

	-- data loss is never hidden: a notice now, and a line on the hub
	local warnedData = false
	local function checkData()
		if warnedData then
			return
		end
		if Ctx.attr("DataReady") == true and Ctx.attr("DataSaves") == false then
			warnedData = true
			Feed.toast(Content.Errors.DataNotSaved, Theme.UI.Colors.Danger, { force = true, time = 6 })
		end
	end
	Ctx.Player:GetAttributeChangedSignal("DataSaves"):Connect(checkData)
	Ctx.Player:GetAttributeChangedSignal("DataReady"):Connect(checkData)
	checkData()

	-- late subscribers, and a fallback so a player is never stuck without a PLAY button
	if Ctx.last("ShowHub") and Ctx.attr("InGame") ~= true then
		Hub.show("Welcome")
	end
	task.spawn(function()
		local deadline = os.clock() + 25
		while os.clock() < deadline do
			if Ctx.attr("DataReady") == true then
				break
			end
			task.wait(0.5)
		end
		-- Table/Intro normally starts game 1 or fires ShowHub within a few seconds of DataReady
		task.wait(12)
		if Ctx.attr("InGame") ~= true and not Ctx.hubVisible and not Ctx.inGame then
			Hub.show("Welcome")
		end
	end)
end

return UI
