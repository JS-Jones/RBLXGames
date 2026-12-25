--!strict
--[[
	UI: the HUD and screens (ui-engineer; contract §2). U1: one ScreenGui "CooHud" (ResetOnSpawn false) with the
	always-on HUD, every element placed by Lib.Kit.UI.HudLayout.bind from UI/HudSlots:
	  Hud (Coins, Tubes, Load, Stamina, Chips, Objective), Compass (towns + red letter / gold buyer targets),
	  Altimeter (Cloud Line, ribbon band, your bird); U2: Trade (the Perch panel: stall FILL / +1, chute total,
	  upgrade tiles; the gold compass target; Flash banner) and Upgrades (Gus's card, Kit Shop Buy); U3: Mail (tube, red target, par, Post Board cards, letter card) and
	  Guide (intro lines, hints). Kit Feedback (toasts, floats, flashes) starts here if nobody
	  started it. Later packages add the trade panel, board cards, letter card, banners, hints and the shop.
	Main.client.luau calls UI.Start() after Control and View; each part starts under its own pcall.

	UI.Start()
	U5: Order (Big Order banner, the bottom-centre pill, podium toast) and Home (HOME button states).
	Full (FULL DELIVERY: the stamp moment + what the HUD says finishes one). The Kit toasts dock in a "Toasts"
	frame top right (HudMath.toastRect, Kit Feedback.dock).
	UI.Compass.set(kind, target?)   UI.Hud    UI.HudSlots    UI.Trade    UI.Upgrades    UI.Mail    UI.Guide    UI.Order    UI.Home
]]
local Players = (require(script.Ctx) :: any).Players

local Ctx = require(script.Ctx)
local HudSlots = require(script.HudSlots)
local Hud = require(script.Hud)
local HudMath = require(script.HudMath)
local Compass = require(script.Compass)
local Altimeter = require(script.Altimeter)
local Trade = require(script.Trade)
local Upgrades = require(script.Upgrades)
local Mail = require(script.Mail)
local Guide = require(script.Guide)
local Order = require(script.Order)
local Home = require(script.Home)
local Mute = require(script.Mute)
local Full = require(script.Full)

local UI = {}
UI.Hud = Hud
UI.Compass = Compass
UI.HudSlots = HudSlots
UI.Trade = Trade
UI.Upgrades = Upgrades
UI.Mail = Mail
UI.Guide = Guide
UI.Order = Order
UI.Home = Home
UI.Full = Full

local started = false

local function try(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.warnOnce("UI." .. name, err) -- warns once and reaches the error beacon
	end
end

function UI.Start()
	if started then
		return
	end
	started = true
	try("Beacon", function()
		(require(script.Beacon) :: any).Start()
	end)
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
	-- the Kit toasts dock top right (HudMath.toastRect: right of the top-centre slots, left of the altimeter), so
	-- a toast never covers the compass, the objective, the Perch panel or a button (on phones it held them all)
	try("Toasts", function()
		local Feedback = require(Ctx.Lib.Kit.UI.Feedback) :: any
		local UIS = game:GetService("UserInputService")
		local holder = Instance.new("Frame")
		holder.Name = "Toasts"
		holder.BackgroundTransparency = 1
		holder.Parent = gui
		local function place()
			local sz = gui.AbsoluteSize
			if sz.X <= 0 then
				return
			end
			local small = math.min(sz.X, sz.Y + 58) <= 500
			local L = HudLayout.compute(HudSlots.slots, sz.X, sz.Y, { touch = UIS.TouchEnabled, small = small, exclusive = HudSlots.opts.exclusive })
			local r = HudMath.toastRect(L)
			holder.Position = UDim2.fromOffset(r.x, r.y)
			holder.Size = UDim2.fromOffset(r.w, r.h)
			if type(Feedback.dock) == "function" then
				Feedback.dock(holder, r.n)
			end
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		place()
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
	if not Ctx.Test.active() then
		-- the Kit's own client panels need a real LocalPlayer (headless smoke test: not covered)
		try("KitClient", function()
			(require(Ctx.Lib.Kit.UI.Client) :: any).Start()
		end)
	end
	try("Upgrades", function()
		Upgrades.Start(gui)
	end)
	try("Trade", function()
		Trade.Start(gui, bind, Hud, Compass, Upgrades)
	end)
	try("Mail", function()
		Mail.Start(gui, Hud, Compass, Trade, Upgrades)
	end)
	try("Guide", function()
		Guide.Start(gui, bind)
	end)
	try("Order", function()
		Order.Start(gui, bind)
	end)
	try("Home", function()
		Home.Start()
	end)
	try("Full", function()
		Full.Start(gui)
	end)
	try("Mute", function()
		Mute.Start(gui, bind)
	end)
	-- every button in the HUD clicks (View/AudioView "Click"; spam-capped there)
	try("Clicks", function()
		local function hookClick(d: Instance)
			if d:IsA("GuiButton") then
				d.Activated:Connect(function()
					local okA, A = pcall(function()
						return require(script.Parent.View.AudioView) :: any
					end)
					if okA and A then
						A.play("Click")
					end
				end)
			end
		end
		for _, d in gui:GetDescendants() do
			hookClick(d)
		end
		gui.DescendantAdded:Connect(hookClick)
	end)
end

return UI
