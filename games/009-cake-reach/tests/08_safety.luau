--!strict
-- 08_safety: the safety net. If the cake falls before the player has touched anything, the room is put back
-- quietly (no drop, a note for the playtest report); once the player has touched something, a fall is a drop.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Props = require(RS.Shared.Sim.Props)
local Session = require(RS.Shared.Sim.Session)

test("untouched fall is put back quietly; touched fall is a drop", function()
	local s = Session.new(workspace, Config)
	local events = {}
	s.onEvent = function(k: string)
		table.insert(events, k)
	end
	s:Step(1 / 60)
	;(s:Find("Cake") :: Model):PivotTo(CFrame.new(2, 0, 3.5))
	s:Step(1 / 60)
	expect(s.autoFixes == 1 and s.drops == 0 and s.state == "play", "auto-fixed: " .. table.concat(events, ","))
	expect(#s.notes == 1, "noted")
	expect(not s:CakeOnFloor(), "cake back on the table")
	s.touched = true
	;(s:Find("Cake") :: Model):PivotTo(CFrame.new(2, 0, 3.5))
	s:Step(1 / 60)
	expect(s.state == "lost" and s.drops == 1 and s.autoFixes == 1, "a touched fall is a drop")
	s:Destroy()
end)

test("a grab marks the room as touched; a reset clears it", function()
	local s = Session.new(workspace, Config)
	local book = (s:Find("Book") or Props.Build("Book", CFrame.new(4.5, 0.02, Config.PlaneZ), s.folder)) :: Model
	s.rig.hand.CFrame = CFrame.new((book.PrimaryPart :: BasePart).Position + Vector3.new(0, 0.5, 0))
	expect(s.rig:Grab(), "grabbed")
	expect(s.touched, "touched")
	s:Reset()
	expect(not s.touched, "cleared by the reset")
	s:Destroy()
end)
