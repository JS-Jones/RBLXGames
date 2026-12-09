--!strict
--[[
	Kit.Shared.Theme: the DEFAULT kit look (bright, toy-like, never grey). A game passes its own Theme table to the
	kit UI/World builders; missing keys fall back to these. Server modules use it only for the Podium colours/font.
	Theme.Colors: Accent, Accent2, Text, TextDim, Panel, PanelDark, Good, Bad, Warn, Gold, Silver, Bronze, Coin
	Theme.Rarity: { [tierId]: Color3 } for the default tier names (Common, Uncommon, Rare, Epic, Legendary, Mythic)
	Theme.Phase: { [phase]: Color3 } (Lobby, Countdown, Playing, Results)
	Theme.Font, Theme.FontBody, Theme.Radius
	Theme.merge(override?): Theme     a copy of the defaults with override's keys merged (one level deep per table)
]]
local Theme = {}

Theme.Colors = {
	Accent = Color3.fromRGB(255, 196, 46),
	Accent2 = Color3.fromRGB(64, 200, 255),
	Text = Color3.fromRGB(250, 250, 255),
	TextDim = Color3.fromRGB(190, 200, 225),
	Panel = Color3.fromRGB(34, 38, 74),
	PanelDark = Color3.fromRGB(20, 22, 46),
	Good = Color3.fromRGB(88, 226, 120),
	Bad = Color3.fromRGB(255, 84, 104),
	Warn = Color3.fromRGB(255, 150, 60),
	Gold = Color3.fromRGB(255, 205, 60),
	Silver = Color3.fromRGB(205, 218, 235),
	Bronze = Color3.fromRGB(214, 138, 82),
	Coin = Color3.fromRGB(255, 214, 64),
}

Theme.Rarity = {
	Common = Color3.fromRGB(170, 220, 255),
	Uncommon = Color3.fromRGB(110, 230, 120),
	Rare = Color3.fromRGB(70, 150, 255),
	Epic = Color3.fromRGB(190, 90, 255),
	Legendary = Color3.fromRGB(255, 185, 40),
	Mythic = Color3.fromRGB(255, 70, 150),
}

Theme.Phase = {
	Lobby = Color3.fromRGB(64, 200, 255),
	Countdown = Color3.fromRGB(255, 196, 46),
	Playing = Color3.fromRGB(88, 226, 120),
	Results = Color3.fromRGB(190, 90, 255),
}

Theme.Font = Enum.Font.FredokaOne
Theme.FontBody = Enum.Font.GothamBold
Theme.Radius = 12

function Theme.merge(override: { [string]: any }?): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in Theme :: any do
		if type(v) == "table" then
			out[k] = table.clone(v)
		elseif type(v) ~= "function" then
			out[k] = v
		end
	end
	if override then
		for k, v in override do
			if type(v) == "table" and type(out[k]) == "table" then
				for k2, v2 in v do
					out[k][k2] = v2
				end
			else
				out[k] = v
			end
		end
	end
	return out
end

return Theme
