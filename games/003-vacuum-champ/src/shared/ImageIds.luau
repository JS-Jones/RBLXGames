--!strict
--[[
	ImageIds: our own uploaded images (owner: art-director). 0 = not uploaded or not yet approved by moderation.
	Every use MUST have a fallback that looks finished without the image:
		FaceMark        0 -> the 2-part FaceCues stroke group on Nozzle's head (style.md "The villain")
		Posters[i]      0 -> the SurfaceGui-drawn boxer poster i (style.md "Memorabilia wall")
		Logo            0 -> the text logo in Content
		CardBack        0 -> the UI-drawn Champ Card back
	Use as "rbxassetid://" .. id only when id ~= 0.
]]

return {
	FaceMark = 0,
	Posters = { 0, 0, 0, 0, 0, 0, 0, 0 },
	Logo = 0,
	CardBack = 0,
}
