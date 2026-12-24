--!strict
--[[
	Models/Looks: bird look data (owner: world-builder). Trimmed copy of game 004's Looks (the owner-approved pigeon):
	the player's Classic pigeon and the 3 NPC Postbird looks (style.md "NPC Postbirds": Dove, Sparrow, Crow).
	Pure data, no instances.

	Looks.Birds[key] = { tex: "Classic" | "Plain", body, head, wings, tail: Color3 }   keys: CityPigeon (= "Classic"),
	                   Dove, Sparrow, Crow
	Looks.Parts        the part-fallback colours (004 Theme.Pigeon.Parts; the 004 mesh look)
	Looks.Poses        004 code poses (degrees) + 006 Perch (Theme.Pigeon.Poses.Perch)
]]

local Theme = require(script.Parent.Parent.Theme)

local rgb = Color3.fromRGB
local C = Theme.Colors

local Looks = {}

-- 004's approved pigeon palette (feather colours show through the mesh texture; fallback parts use them directly)
Looks.Parts = {
	Body = C.PigeonSlate,
	Chest = rgb(146, 158, 188),
	WingBar = rgb(64, 72, 98),
	TailTip = rgb(64, 72, 98),
	NeckTeal = rgb(60, 170, 150),
	EyeRim = rgb(255, 150, 60),
	Pupil = C.Ink,
	Beak = rgb(70, 66, 74),
	Feet = rgb(240, 150, 150),
}

local function bird(tex: string, body: Color3, head: Color3?, wings: Color3?, tail: Color3?)
	return { tex = tex, body = body, head = head or body, wings = wings or body, tail = tail or body }
end

Looks.Birds = {
	CityPigeon = bird("Classic", C.PigeonSlate),
	Dove = bird("Plain", rgb(246, 246, 240)),
	Sparrow = bird("Plain", rgb(158, 110, 70), rgb(116, 82, 56), rgb(132, 92, 60), rgb(116, 82, 56)),
	Crow = bird("Plain", rgb(44, 46, 64), rgb(44, 46, 64), rgb(64, 62, 96), rgb(44, 46, 64)),
}

local TP = Theme.Pigeon.Poses
Looks.Poses = {
	Glide = { WingRoll = 8 },
	Flap = { WingRollUp = 55, WingRollDown = -35, Hz = 4, BodyBob = 0.3, TailPitch = -10 },
	Dash = { WingYaw = 70, WingRoll = -20, HeadPitch = -10 },
	Dive = { WingYaw = 55, WingRoll = 20 },
	Idle = { WingRoll = -30, WingYaw = 80, HeadBobHz = 2 },
	Perch = { WingRoll = TP.Perch.WingRoll, WingYaw = TP.Perch.WingYaw, HeadBobHz = TP.Perch.HeadBobHz },
}

return Looks
