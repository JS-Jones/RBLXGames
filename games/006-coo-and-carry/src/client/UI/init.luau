--!strict
--[[
	UI: the HUD and screens (ui-engineer; contract §2). U1: one ScreenGui "CooHud" (ResetOnSpawn false) with the
	always-on HUD, every element placed by Lib.Kit.UI.HudLayout.bind from UI/HudSlots:
	  Hud (Coins, Tubes, Load, Stamina, Chips, Objective), Compass (towns + red letter / gold buyer targets),
	  Altimeter (Cloud Line, ribbon band, your bird). Kit Feedback (toasts, floats, flashes) starts here if nobody
	  started it. Later packages add the trade panel, board cards, letter card, banners, hints and the shop.
	Main.client.luau calls UI.Start() after Control and View; each part starts under its own pcall.

	UI.Start()
	UI.Compass.set(kind, target?)   UI.Hud    UI.HudSlots
]]
local Players = game:GetService("Players")

local Ctx = require(script.Ctx)
local HudSlots = require(script.HudSlots)
local Hud = require(script.Hud)
local Compass = require(script.Compass)
local Altimeter = require(script.Altimeter)

local UI = {}
UI.Hud = Hud
UI.Compass = Compass
UI.HudSlots = HudSlots

local started = false

local function try(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[CooCarry] UI." .. name .. ": " .. tostring(err))
	end
end

function UI.Start()
	if started then
		return
	end
	started = true
	local HudLayout = require(Ctx.Lib.Kit.UI.HudLayout) :: any
	local gui = Instance.new("ScreenGui")
	gui.Name = "CooHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 4
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function bind(g: GuiObject, name: string)
		HudLayout.bind(g, name, HudSlots.slots, HudSlots.opts)
	end
	try("Feedback", function()
		local Feedback = require(Ctx.Lib.Kit.UI.Feedback) :: any
		if not Feedback.screen then
			Feedback.Start({ theme = Ctx.Theme })
		end
	end)
	try("Hud", function()
		Hud.Start(gui, bind)
	end)
	try("Compass", function()
		Compass.Start(gui, bind, Hud)
	end)
	try("Altimeter", function()
		Altimeter.Start(gui, bind)
	end)
end

return UI
