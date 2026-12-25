--!strict
--[[
	UI: the HUD and screens (ui-engineer; contract §2). U1: one ScreenGui "CooHud" (ResetOnSpawn false) with the
	always-on HUD, every element placed by Lib.Kit.UI.HudLayout.bind from UI/HudSlots:
	  Hud (Coins, Tubes, Load, Stamina, Chips, Objective), Compass (towns + red letter / gold buyer targets),
	  Altimeter (Cloud Line, ribbon band, your bird); U2: Trade (the Perch panel: stall FILL / +1, chute total,
	  upgrade tiles; the gold compass target; Flash banner) and Upgrades (Gus's card, Kit Shop Buy). Kit Feedback (toasts, floats, flashes) starts here if nobody
	  started it. Later packages add the trade panel, board cards, letter card, banners, hints and the shop.
	Main.client.luau calls UI.Start() after Control and View; each part starts under its own pcall.

	UI.Start()
	UI.Compass.set(kind, target?)   UI.Hud    UI.HudSlots    UI.Trade    UI.Upgrades
]]
local Players = game:GetService("Players")

local Ctx = require(script.Ctx)
local HudSlots = require(script.HudSlots)
local Hud = require(script.Hud)
local Compass = require(script.Compass)
local Altimeter = require(script.Altimeter)
local Trade = require(script.Trade)
local Upgrades = require(script.Upgrades)

local UI = {}
UI.Hud = Hud
UI.Compass = Compass
UI.HudSlots = HudSlots
UI.Trade = Trade
UI.Upgrades = Upgrades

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
	try("KitClient", function()
		(require(Ctx.Lib.Kit.UI.Client) :: any).Start()
	end)
	try("Upgrades", function()
		Upgrades.Start(gui)
	end)
	try("Trade", function()
		Trade.Start(gui, bind, Hud, Compass, Upgrades)
	end)
end

return UI
