--!strict
--[[
	UI: every screen-space UI, the cliff boards, screen juice, lighting phases and all sound (contract 4.5).

	UI.Start()   -- returns quickly; waits happen in tasks with timeouts. Each submodule starts in a pcall, so one
	                failure never takes the rest of the UI down.

	Modules: Ctx (state, remotes, Bus), Format (pure text), Kit (themed widgets), Audio (the only Sfx caller),
	Juice (shake/punch/slow-mo, flashes, pops), Feed (banners, toasts, prompts), Hud (score, balls, cycle bar,
	LANTERN, crown arrow, potion ring), Reveal (nameplates by tier), Events (event -> text), Intro (title card),
	Hub (results hub) with Index, Shop and Streak panels, Boards (cliff SurfaceGuis), LightingFx (cycle phases),
	Ambient (ambient ghosts, chase lamps, attract trail), Round (countdown, OUT card, lobby buttons),
	Board (the live round mini-board).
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
	for _, name in { "Audio", "Juice", "Feed", "Hud", "Reveal", "Events", "Intro", "Hub", "LightingFx", "Boards", "Ambient", "Round", "Board" } do
		startModule(name)
	end

	local Feed = require(script.Feed) :: any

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

	-- rev 4 (GDD 26.3): players start on the terrace; UI.Round's lobby column (PLAY, SHOP, SQUAD) replaces the old
	-- Welcome hub, so there is no hub fallback here any more.
end

return UI
