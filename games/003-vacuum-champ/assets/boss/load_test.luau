--!strict
-- Boss mesh load probe (world-builder). Run from the repo root:
--   python3 scripts/luau_test.py games/003-vacuum-champ --slot 5 games/003-vacuum-champ/assets/boss/load_test.luau
-- Loads the uploaded boss Model and checks the 14 MeshParts, their SurfaceAppearances (Bin: TextureID instead),
-- sizes, and the facing (the Head must land at -Z of the Legs, i.e. the Z mirror + winding flip was right).
local InsertService = game:GetService("InsertService")
local BOSS_ID = 0 -- filled by build: the "003 Knock Out the Vacuum boss" Model asset

local NODES = {
	"Torso", "Legs", "Head", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "GloveL", "GloveR",
	"VacBody", "Bin", "Dust", "Wand", "Wheels",
}

test("boss mesh loads with 14 textured MeshParts", function()
	local t0 = os.clock()
	local model = InsertService:LoadAsset(BOSS_ID)
	print(("LoadAsset %.2fs"):format(os.clock() - t0))
	local parts: { [string]: MeshPart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then
			parts[d.Name] = d
		end
	end
	for _, name in NODES do
		local p = parts[name]
		expect(p ~= nil, "missing MeshPart " .. name)
		assert(p)
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		print(("%-10s size=%s pos=%s SA=%s TextureID=%s MeshId=%s"):format(name, tostring(p.Size), tostring(p.Position),
			tostring(sa ~= nil), p.TextureID, p.MeshId))
		if name == "Bin" then
			expect(p.TextureID ~= "", "Bin should carry its colour as TextureID")
		else
			expect(sa ~= nil, name .. " has no SurfaceAppearance (PBR maps lost)")
		end
	end
	local head, legs = parts.Head, parts.Legs
	expect(head.Position.Z < legs.Position.Z, "facing: Head should be at -Z of Legs")
	expect(math.abs(head.Position.Y - 14.8) < 0.8, "Head height off: " .. tostring(head.Position))
	expect(parts.Torso.Size.X > 9 and parts.Torso.Size.X < 13, "Torso width off: " .. tostring(parts.Torso.Size))
	-- his left (-X) carries the face mark side; the left arm must be at -X
	expect(parts.UpperArmL.Position.X < 0 and parts.UpperArmR.Position.X > 0, "arm sides swapped")
	model.Parent = workspace
end)
