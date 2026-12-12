--!strict
--[[
	Game/Doors: gap volumes (Den.Gaps.<id>, invisible Parts, attribute MaxSize; NoDoor = true for volumes that
	don't score, like the Trophy Room). "Door Unlocked" +10 the first time per round you pass each gap.
	Doors.load()   Doors.inGap(p): string?   Doors.step()   Doors.list(): { string }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ctx = require(script.Parent.Ctx)

local Doors = {}

local gaps: { BasePart } = {}

function Doors.load()
	table.clear(gaps)
	local folder = Ctx.anchor("Gaps")
	if not folder then
		return
	end
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") then
			table.insert(gaps, c)
		end
	end
	table.sort(gaps, function(a, b)
		return a.Name < b.Name
	end)
end

function Doors.list(): { string }
	local out = {}
	for _, g in gaps do
		table.insert(out, g.Name)
	end
	return out
end

function Doors.inGap(p: Vector3): string?
	for _, g in gaps do
		local rel = g.CFrame:PointToObjectSpace(p)
		local h = g.Size / 2
		if math.abs(rel.X) <= h.X and math.abs(rel.Z) <= h.Z and rel.Y <= h.Y + 3 and rel.Y >= -h.Y - 3 then
			return g.Name
		end
	end
	return nil
end

function Doors.step()
	for _, a in Ctx.S.Actors.free() do
		local p = Ctx.S.Actors.pos(a)
		local id = if p then Doors.inGap(p) else nil
		if id and not a.doors[id] then
			a.doors[id] = true
			local g = Ctx.anchor("Gaps")
			local part = g and g:FindFirstChild(id)
			if not (part and part:GetAttribute("NoDoor") == true) then
				Ctx.S.Scoring.add(a.h, "Door", Config.Score.Door)
				Ctx.S.Scoring.count(a.h, "doors", 1)
			end
		end
	end
end

return Doors
