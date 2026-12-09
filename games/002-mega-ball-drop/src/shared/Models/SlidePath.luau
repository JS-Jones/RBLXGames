--!strict
--[[
	Models/SlidePath: the ONE shared slide helix every deck rides (owner: world-builder). Pure (needs only Config),
	so Shared/Layout can use it for Layout.Slides and the visual trough (Models/Climb) follows the same points.

	SlidePath.build(riderHeight: number = 3): { { Vector3 } }   per deck: rider HRP points (trough floor = riderHeight below)
	SlidePath.Center, SlidePath.Radius, SlidePath.Turns            the helix: centre (76, -50), radius 8

	Why one helix: three separate helices on the same column cross each other. Here every deck's entrance joins the
	same spiral at its WEST point (x 68, z -50), because each deck gap is a whole number of turns:
	  Top -> Mid 2 turns, Mid -> Low 2 turns, Low -> ground 1.75 turns (ending at the SOUTH point heading west, straight
	  into the run-out). The angle INCREASES (counter-clockwise seen from above): west -> north -> east -> south.
	Points every pi/8 (16 per turn). Then the run-out west along z -43 and south along x = SlideExit.X to Anchors.SlideExit (beside the Pile).
]]

local Shared = script.Parent.Parent
local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)
local Anchors = require(script.Parent.Anchors)

local SlidePath = {}

SlidePath.Center = Vector3.new(76, 0, -50)
SlidePath.Radius = 8
SlidePath.Turns = { 1.75, 2, 2 } -- [k] = turns from deck k's level down to the level below (k = 1: to the ground)
SlidePath.EndY = 3.5 -- HRP height at the helix end
SlidePath.Exit = Anchors.SlideExit

local STEP = math.pi / 8

function SlidePath.build(riderHeight: number?): { { Vector3 } }
	local rh = riderHeight or 3
	local c, r = SlidePath.Center, SlidePath.Radius
	-- helix levels at the west point: deck top + rider height - 1 (just below the entry), and the end
	local levels = { SlidePath.EndY }
	for d = 1, 3 do
		levels[d + 1] = Config.Decks[d].Y + rh - 1
	end
	local function at(a: number, y: number): Vector3
		return Vector3.new(c.X + math.cos(a) * r, y, c.Z + math.sin(a) * r)
	end
	local out: { { Vector3 } } = {}
	for d = 1, 3 do
		local top = Config.Decks[d].Y + rh
		local pts: { Vector3 } = {
			Vector3.new(56, top, -53),
			Vector3.new(62, top - 0.5, -53),
		}
		local a = math.pi
		for k = d, 1, -1 do
			local y0, y1 = levels[k + 1], levels[k]
			local span = SlidePath.Turns[k] * 2 * math.pi
			local n = math.floor(span / STEP + 0.5)
			for s = 0, n do
				if not (s == 0 and k ~= d) then
					local f = s / n
					table.insert(pts, at(a + span * f, y0 + (y1 - y0) * f))
				end
			end
			a += span
		end
		-- the helix ends at the south point (76, 3.5, -42) heading west: the run-out
		local e = SlidePath.Exit
		table.insert(pts, Vector3.new(66, rh + 0.4, -43))
		table.insert(pts, Vector3.new(e.X + 8, rh + 0.2, -43))
		table.insert(pts, Vector3.new(e.X, rh + 0.1, -35))
		table.insert(pts, e + Vector3.new(0, rh, 0))
		out[d] = pts
	end
	return out
end

return SlidePath
