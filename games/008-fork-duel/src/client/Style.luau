--!strict
--[[
	Style: the client's UI look (ui-engineer). Shared.Theme.UI (world-builder) wins key by key when it exists;
	these are the fallbacks so the HUD never breaks while Theme is still landing. Colours are a warm cake-cafe set:
	cream panels, cocoa ink; a player is always their side's colour (1 blue, 2 red), never a you/them colour.
	Style.side(side): Color3   that side's accent (Theme.Side[n].Accent), matching its fork
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Style: { [string]: any } = {
	Font = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	Panel = Color3.fromRGB(255, 246, 232),
	PanelTransparency = 0.05,
	Ink = Color3.fromRGB(74, 44, 34),
	TextDim = Color3.fromRGB(140, 110, 96),
	White = Color3.fromRGB(255, 255, 255),
	Gold = Color3.fromRGB(255, 196, 64),
	Good = Color3.fromRGB(96, 206, 110),
	Warn = Color3.fromRGB(255, 170, 60),
	Bad = Color3.fromRGB(235, 64, 64),
	Spark = Color3.fromRGB(255, 236, 140),
	Cream = Color3.fromRGB(255, 240, 220),
	Frosting = Color3.fromRGB(255, 180, 200),
	Sponge = Color3.fromRGB(240, 196, 130),
	Radius = 14,
	Stroke = 3,
	MinTouch = 44,
	SideColor = { Color3.fromRGB(48, 96, 232), Color3.fromRGB(228, 36, 64) }, -- side 1 blue, side 2 red (Theme.Side)
}

pcall(function()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild("Theme")
	if mod and mod:IsA("ModuleScript") then
		local T: any = require(mod :: ModuleScript)
		local U = type(T) == "table" and T.UI
		if type(U) == "table" then
			for _, k in { "Font", "FontBody", "Radius", "MinTouch" } do
				if U[k] ~= nil and typeof(U[k]) == typeof(Style[k]) then
					Style[k] = U[k]
				end
			end
			if typeof(U.PanelColor) == "Color3" then
				Style.Panel = U.PanelColor
			end
			if typeof(U.Text) == "Color3" then
				Style.Ink = U.Text
			end
		end
		-- the two sides' accents (fork grips, names, score dots)
		if type(T) == "table" and type(T.Side) == "table" then
			for i = 1, 2 do
				local sd = T.Side[i]
				if type(sd) == "table" and typeof(sd.Accent) == "Color3" then
					Style.SideColor[i] = sd.Accent
				end
			end
		end
	end
end)

-- a side's colour (its fork's accent), the same for everyone at the table
function Style.side(side: number): Color3
	return Style.SideColor[side] or Style.Ink
end

return Style
