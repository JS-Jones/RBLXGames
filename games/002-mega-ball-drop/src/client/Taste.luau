--!strict
--[[
	Taste (client, owner 2026-12-17): the tutorial's free "taste of the top". After Strength 5 (guide step "taste") a big
	gold button "FREE RIDE TO THE TOP!" appears while you're on the ground. It calls the TasteTop remote: the server
	picks up your stack if needed and flies you (the Flying Carpet's ride) to the top floor for ONE drop.
	GameEvent TasteDone -> a banner: "That was STAR SUMMIT x60! Unlock floors to climb back up!".

	Taste.Start()   Taste.button: TextButton?   (the tutorial pointer targets it)
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local GW = Ctx.Content.Guide or {}
local LocalPlayer = Players.LocalPlayer

local Taste = {}
Taste.button = nil :: TextButton?

local busy = false

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function shouldShow(): boolean
	local s = Ctx.state
	if type(s) ~= "table" or s.guide ~= "taste" then
		return false
	end
	local st = LocalPlayer:GetAttribute("Station")
	local atStation = type(st) == "string" and st ~= ""
	return num("Deck") == 0 and num("SlideDeck") == 0 and num("CarpetT0") == 0 and not atStation
end

local function ride()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local r = Ctx.remote("TasteTop")
		local ok, res = false, nil
		if r and r:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (r :: RemoteFunction):InvokeServer()
			end)
		end
		busy = false
		if ok and type(res) == "table" and res.ok then
			Audio.play("Whoosh", 1, 0.8)
		else
			Audio.play("Deny", 1, 0.5)
		end
	end)
end

function Taste.Start()
	local gui = Widgets.screen("MBDTaste", 30, false)
	local b = Widgets.button(gui, GW.TasteButton or "FREE RIDE TO THE TOP!", ride, "Gold", {
		Name = "TasteButton",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -130),
		Size = UDim2.fromOffset(if Widgets.small() then 240 else 320, if Widgets.small() then 52 else 64),
		Visible = false,
	})
	Taste.button = b
	local function update()
		b.Visible = shouldShow()
	end
	Ctx.on("State", update)
	for _, a in { "Deck", "SlideDeck", "CarpetT0", "Station" } do
		LocalPlayer:GetAttributeChangedSignal(a):Connect(update)
	end
	update()
	Ctx.on("GE:TasteDone", function()
		Feedback.banner(GW.TasteDone or "", Theme.Colors.Gold, 5)
		Audio.play("Fanfare", 1, 0.7)
	end)
end

return Taste
