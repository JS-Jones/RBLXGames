--!strict
--[[
	UI: wires the Don't Shoot the Pigeons! interface (ui-engineer). Main.client.luau (gameplay-engineer) calls
	Control.Start(), then View.Start(), then UI.Start(), each in a pcall.
	Order: Sfx -> kit UI ctx (Widgets, Feedback, Kit Client) -> Hud (kit RoundHud + Leaderboard in HudSlots) -> Draft
	-> Banners -> TurretHud -> Abilities -> Alerts -> Onboarding -> Shop, kit Robux, Lobby -> kit Results, Feed, Tags
	-> music.
	Every module loads and starts under pcall: one failing module never takes the rest of the client down.

	UI.Start()   UI.HudSlots (the slot table, for Control/Buttons)   UI.Ctx
]]

local Ctx = require(script.Ctx)
local HudSlots = require(script.HudSlots)

local UI = {}
UI.Ctx = Ctx
UI.HudSlots = HudSlots

local started = false

local function safeRequire(name: string): any
	local m = script:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok and type(res) == "table" then
			return res
		end
		warn("[DSP] UI." .. name .. " failed to load: " .. tostring(res))
	end
	return { Start = function() end }
end

local function safeStart(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[DSP] UI." .. name .. ".Start failed: " .. tostring(err))
	end
end

function UI.Start()
	if started then
		return
	end
	started = true
	local Lib = Ctx.Lib
	local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
	local Sfx = require(Lib:WaitForChild("Sfx")) :: any
	local KitClient = require(KitUI:WaitForChild("Client")) :: any
	local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
	local Format = Ctx.Format
	local Content = Ctx.Content

	pcall(Sfx.Init, if type(Ctx.AudioIds) == "table" then Ctx.AudioIds else {})
	Ctx.setSfx(Sfx)

	local sound = function(name: string)
		Ctx.sound(name, { volume = 0.5 })
	end
	local kitCtx = { theme = Ctx.KitTheme, sound = sound }
	safeStart("Widgets", function()
		Widgets.init(kitCtx)
	end)
	safeStart("Feedback", function()
		Feedback.Start(kitCtx, { shake = true })
	end)

	local content = Format.content(Content.Kit)
	local kit = Ctx.kit
	kit.client = KitClient
	kit.theme = Ctx.KitTheme
	kit.content = content
	kit.fx = Feedback
	kit.sound = sound

	task.spawn(function()
		local ok, err = pcall(KitClient.Start, {
			onFail = function(_action: string, reason: string)
				if reason == "busy" or reason == "limited" then
					return
				end
				local text = content.Reasons[reason] or content.Reasons.error
				if text then
					Feedback.toast(text, "bad")
				end
			end,
		})
		if not ok then
			warn("[DSP] Kit Client: " .. tostring(err))
		end
	end)

	for _, name in { "Hud", "Draft", "Banners", "TurretHud", "Abilities", "Alerts", "Onboarding" } do
		local m = safeRequire(name)
		safeStart(name, m.Start)
	end

	-- lobby: booth Shop (3D previews), kit Robux store (passes, Crumb packs, Rookie Flock, Daily Deal), lobby HUD
	local Shop = safeRequire("Shop")
	safeStart("Shop", Shop.Start)
	local Robux: any = nil
	safeStart("Robux", function()
		local R = require(KitUI:WaitForChild("Robux")) :: any
		local names, descs = {}, {}
		for key, v in Content.Store do
			if type(v) == "table" and type(v.Name) == "string" then
				names[key] = v.Name
				descs[key] = v.Desc
			end
		end
		local icons = {}
		local ids = Ctx.ImageIds
		if type(ids) == "table" then
			for key in names do
				local id = tonumber(ids[key] or ids["Store" .. key])
				if id and id > 0 then
					icons[key] = "rbxassetid://" .. tostring(id)
				end
			end
		end
		R.Start(kit, { names = names, descs = descs, icons = icons, starterKey = "RookieFlock" })
		Robux = R
	end)
	safeStart("Lobby", function()
		safeRequire("Lobby").Start(Shop, Robux)
	end)

	safeStart("Results", function()
		local Results = require(KitUI:WaitForChild("Results")) :: any
		Results.Start(kit, { autoClose = true, confetti = true })
	end)
	safeStart("Feed", function()
		local Feed = require(KitUI:WaitForChild("Feed")) :: any
		Feed.Start(kit, { chat = true })
	end)
	safeStart("Tags", function()
		local Tags = require(KitUI:WaitForChild("Tags")) :: any
		local C = Ctx.Theme.Colors
		Tags.Start(Ctx.KitTheme, {
			{
				attr = "KitPass_VIP", -- Config.Robux pass key "VIP" (the kit default chip reads KitPass_Vip)
				order = 2,
				bg = C.LoafGold,
				text = function(v: any): string?
					return if v == true then "VIP" else nil
				end,
				color = function(): Color3
					return C.Ink
				end,
			},
			{
				attr = "Role",
				order = 1,
				bg = C.LaserRed,
				text = function(v: any): string?
					return if v == "turret" then Content.TurretName else nil
				end,
				color = function(): Color3
					return C.White
				end,
			},
		})
	end)

	-- music: lobby loop, match loop (silent until AudioIds has ids)
	local current = ""
	local function music()
		local want = if Ctx.kitPhase() == "Playing" then "Match" else "Lobby"
		if want ~= current then
			current = want
			pcall(Sfx.PlayMusic, want, { volume = 0.35, fade = 1.5 })
		end
	end
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(music)
	music()
end

return UI
