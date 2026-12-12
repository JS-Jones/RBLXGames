--!strict
--[[
	Lib.Kit.World: world builders for every game (genre-neutral; styled by a kit Theme, texted by a Content table).

	World.Lobby     Lobby.Build(parent?, settings?, theme?, content?) -> Model "KitLobby"; Lobby.PodiumSpots(lobby)
	World.NeonSign  NeonSign.new(parent, cframe, text, settings?, theme?) -> Sign (:SetLit / :Pulse / :SetText /
	                :Destroy); NeonSign.fromModel, NeonSign.SetLitByName, NeonSign.apply
	World.Util      part / deco / wedge / cylinder / ball / neon / seg / light / label / text / prompt / placement
	                helpers and the default kit Theme (Util.DefaultTheme, Util.theme)
	World.Booth     (Kit v2) Booth.sign / Booth.stand (Robux signs and booths: KitPass / KitProduct prompts),
	                Booth.station (AFK station pads for Kit.Stations), Booth.row / ring / grid (plaza layout CFrames)
	See each module's header for the full API.
]]

return {
	Lobby = require(script.Lobby),
	NeonSign = require(script.NeonSign),
	Util = require(script.Util),
	Booth = require(script.Booth),
}
